--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Ada_2022;

with A0B.Awaits;
with A0B.Callbacks.Generic_Parameterless;
with A0B.Time.Clock;
with A0B.Timer;

with uTUI.Canvases;
with uTUI.Cell_Buffers;
with uTUI.Implementation.ANSI_Input_Parsers;
with uTUI.Implementation.ANSI_Output_Encoders;
with uTUI.Implementation.Generic_Atomic_Flags_8;
with uTUI.Implementation.Render_Planners;
with uTUI.Rectangles;
with uTUI.Terminal.IO;

package body uTUI.Application is

   type Activity is
     (Terminal_Input,       --  Input available
      Terminal_Output,      --  Output completed
      Timer_Check,          --  Timer requires attention
      Sensor_Notification,  --  Server notification requested
      Redraw_Check);        --  Redraw requested

   type Activities is
     array (Activity) of Boolean with Component_Size => 1, Size => 8;

   No_Activities : constant Activities := [others => False];

   package Wakeup_Flags is
     new uTUI.Implementation.Generic_Atomic_Flags_8 (Activity, Activities);

   Input_Parser    : uTUI.Implementation.ANSI_Input_Parsers.ANSI_Input_Parser;
   Frame           : aliased uTUI.Cell_Buffers.Static_Cell_Buffer
                       (256, 256, 256);
   Canvas          : aliased uTUI.Canvases.Canvas (Frame'Access);
   Shell           : uTUI.Shells.Shell_Access;
   Buffer          : aliased uTUI.Code_Unit_Array := [1 .. 4_096 => <>];
   Planner         : uTUI.Implementation.Render_Planners.Render_Planner
                       (Frame'Access, Canvas'Access);
   Sensor          : uTUI.Events.Sensor_Identifier;
   Wakeup          : aliased Wakeup_Flags.Flags;
   Active          : aliased Activities := [others => False];
   Await           : aliased A0B.Awaits.Await;
   Wakeup_Callback : constant A0B.Callbacks.Callback :=
     A0B.Awaits.Create_Callback (Await);
   Timer_Queue     : uTUI.Implementation.Timers.Timer_Queue;
   Timer_Wakeup    : aliased A0B.Timer.Timeout_Control_Block;
   Timer_Deadline  : A0B.Time.Monotonic_Time;

   procedure On_Terminal_Input;
   --  Callback for terminal input events. This callback is called from the
   --  context of another task or from the interrupt context.

   package On_Terminal_Input_Callbacks is
     new A0B.Callbacks.Generic_Parameterless (On_Terminal_Input);

   procedure On_Terminal_Output;

   package On_Terminal_Output_Callbacks is
     new A0B.Callbacks.Generic_Parameterless (On_Terminal_Output);

   procedure On_Timer;

   package On_Timer_Callbacks is
     new A0B.Callbacks.Generic_Parameterless (On_Timer);

   procedure Update_Timer (Continue_Loop : in out Boolean);
   --  Arm the wakeup for the next deadline. Set `Continue_Loop` when a
   --  deadline has passed, preserving any existing request for another
   --  iteration.

   ------------------
   -- Cancel_Timer --
   ------------------

   procedure Cancel_Timer
     (Self : aliased in out uTUI.Implementation.Timers.Timer) is
   begin
      uTUI.Implementation.Timers.Cancel (Timer_Queue, Self);
   end Cancel_Timer;

   --------------
   -- Finalize --
   --------------

   procedure Finalize is
   begin
      --  XXX Event loop should finalize used resources before exit, including
      --  cancelling any pending timers. Move this logic to the event loop
      --  finalization.

      if A0B.Timer.Is_Set (Timer_Wakeup) then
         A0B.Timer.Cancel (Timer_Wakeup);
      end if;

      uTUI.Implementation.Timers.Internals.Clear (Timer_Queue);

      --  Finalize the terminal I/O subsystem.

      uTUI.Terminal.IO.Finalize;
   end Finalize;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
   begin
      uTUI.Terminal.IO.Initialize (On_Terminal_Input_Callbacks.Create);
   end Initialize;

   ------------
   -- Notify --
   ------------

   procedure Notify (Sensor : uTUI.Events.Sensor_Identifier) is
   begin
      Application.Sensor := Sensor;
      Wakeup_Flags.Set (Wakeup, Sensor_Notification, True);
      A0B.Callbacks.Emit (Wakeup_Callback);
   end Notify;

   -----------------------
   -- On_Terminal_Input --
   -----------------------

   procedure On_Terminal_Input is
   begin
      Wakeup_Flags.Set (Wakeup, Terminal_Input, True);
      A0B.Callbacks.Emit (Wakeup_Callback);
   end On_Terminal_Input;

   ------------------------
   -- On_Terminal_Output --
   ------------------------

   procedure On_Terminal_Output is
   begin
      Wakeup_Flags.Set (Wakeup, Terminal_Output, True);
      A0B.Callbacks.Emit (Wakeup_Callback);
   end On_Terminal_Output;

   --------------
   -- On_Timer --
   --------------

   procedure On_Timer is
   begin
      Wakeup_Flags.Set (Wakeup, Timer_Check, True);
      A0B.Callbacks.Emit (Wakeup_Callback);
   end On_Timer;

   ---------
   -- Run --
   ---------

   procedure Run is
      use type uTUI.Events.Event_Kind;

      Request  : uTUI.Shells.Request;
      Token    : uTUI.Terminal.Input_Token;
      Event    : uTUI.Events.Event;
      Last     : Natural_32;
      Success  : Boolean := True;
      Viewport : uTUI.Rectangles.Rectangle;
      Bounds   : uTUI.Rectangles.Rectangle;
      Area     : uTUI.Rectangles.Rectangle;
      Deadline : A0B.Time.Monotonic_Time;
      Callback : A0B.Callbacks.Callback;
      Output_Active    : Boolean := False;
      Rendering_Active : Boolean := False;

   begin
      loop
         --  Apply wakeup activities

         Active := @ or Wakeup_Flags.Take (Wakeup);

         --  Output has been completed, so request next output if needed

         if Active (Terminal_Output) then
            Active (Terminal_Output) := False;
            Output_Active := False;
         end if;

         if not Output_Active and not Rendering_Active then
            Shell.Need_Request (Request);

            case Request.Kind is
               when uTUI.Shells.None =>
                  null;

               when uTUI.Shells.CUP_DSR_6 =>
                  Last := Buffer'First - 1;
                  uTUI.Implementation.ANSI_Output_Encoders
                    .Encode_CUP_Cursor_Position
                       ((9_998, 9_998), Buffer, Last => Last);
                  uTUI.Implementation.ANSI_Output_Encoders
                    .Encode_DSR_Device_Status_Report
                       (6, Buffer, Last => Last);
                  uTUI.Implementation.ANSI_Input_Parsers
                    .Enable_CPR_Active_Position_Report (Input_Parser);

                  Output_Active := True;
                  uTUI.Terminal.IO.Output
                    (Buffer, Last, On_Terminal_Output_Callbacks.Create);
            end case;
         end if;

         --  Handle terminal input

         if Active (Terminal_Input) then
            Token := uTUI.Terminal.IO.Get;

            if Token.Has_Code or Token.Error or Token.Timeout then
               uTUI.Implementation.ANSI_Input_Parsers.Process
                 (Input_Parser, Token);
               Event :=
                 uTUI.Implementation.ANSI_Input_Parsers.Get_Event
                   (Input_Parser);

               if Event.Kind /= uTUI.Events.None then
                  Shell.Dispatch_Event (Event);
               end if;

            else
               Active (Terminal_Input) := False;
            end if;
         end if;

         --  Invoke at most one timer callback per iteration so that a handler
         --  repeatedly scheduling itself cannot starve terminal I/O.

         uTUI.Implementation.Timers.Internals.Next_Deadline
           (Timer_Queue, Deadline, Active (Timer_Check));

         if Active (Timer_Check) then
            uTUI.Implementation.Timers.Internals.Take_Expired
              (Timer_Queue, A0B.Time.Clock, Callback, Active (Timer_Check));

            if Active (Timer_Check) then
               A0B.Callbacks.Emit (Callback);
            end if;
         end if;

         --  Handle sensor notifications

         if Active (Sensor_Notification) then
            Event := (Kind => uTUI.Events.Sensor, Sensor => Sensor);

            Shell.Dispatch_Event (Event);

            Active (Sensor_Notification) := False;
         end if;

         --  Continue a redraw only when the output buffer is available.

         if not Output_Active then
            if not Rendering_Active then
               Shell.Query_Draw
                 (Viewport => Viewport,
                  Bounds   => Bounds);
               Active (Redraw_Check) := False;

               if not uTUI.Rectangles.Is_Empty (Bounds) then
                  --  Expand the left and right bounds to include neighbouring
                  --  columns when available. It helps to correctly render wide
                  --  characters that span multiple columns.
                  --
                  --  Encoder skip trailing half of wide characters if it is
                  --  present in first column of the output area; as well as
                  --  display wide characters when it is leading half is
                  --  present in last column of the output area.

                  Bounds.Left :=
                    (if Bounds.Left > Viewport.Left then @ - 1 else @);

                  Bounds.Right :=
                    (if Bounds.Right < Viewport.Right then @ + 1 else @);

                  Rendering_Active := True;
                  uTUI.Implementation.Render_Planners.Initialize
                    (Self     => Planner,
                     Viewport => Viewport,
                     Target   => Bounds);
               end if;
            end if;

            if Rendering_Active then
               if uTUI.Implementation.Render_Planners.Next (Planner, Area) then
                  Frame.Clear;
                  Shell.Draw (Canvas);
                  uTUI.Implementation.ANSI_Output_Encoders.Encode
                    (Cells   => Canvas.Buffer.all,
                     Area    => Area,
                     Encoded => Buffer,
                     Last    => Last);

                  if Last >= Buffer'First then
                     Output_Active := True;
                     uTUI.Terminal.IO.Output
                       (Buffer, Last, On_Terminal_Output_Callbacks.Create);
                  end if;

               else
                  Rendering_Active := False;
                  Active (Redraw_Check) := True;
               end if;
            end if;
         end if;

         --  Keep only work that can progress without another callback.

         if Output_Active then
            Active (Redraw_Check) := False;

         elsif Rendering_Active then
            Active (Redraw_Check) := True;
         end if;

         Update_Timer (Active (Timer_Check));

         if Active = No_Activities then
            A0B.Awaits.Suspend_Until_Callback (Await, Success);
         end if;
      end loop;
   end Run;

   --------------------
   -- Schedule_Timer --
   --------------------

   procedure Schedule_Timer
     (Self     : aliased in out uTUI.Implementation.Timers.Timer;
      Deadline : A0B.Time.Monotonic_Time;
      Callback : A0B.Callbacks.Callback) is
   begin
      uTUI.Implementation.Timers.Schedule
        (Timer_Queue, Self, Deadline, Callback);
   end Schedule_Timer;

   ---------------
   -- Set_Shell --
   ---------------

   procedure Set_Shell (Shell : not null uTUI.Shells.Shell_Access) is
   begin
      Application.Shell := Shell;
   end Set_Shell;

   ------------------
   -- Update_Timer --
   ------------------

   procedure Update_Timer (Continue_Loop : in out Boolean) is
      use type A0B.Time.Monotonic_Time;

      Deadline      : A0B.Time.Monotonic_Time;
      Wakeup_Needed : Boolean;

   begin
      uTUI.Implementation.Timers.Internals.Next_Deadline
        (Timer_Queue, Deadline, Wakeup_Needed);

      if Wakeup_Needed and then Deadline <= A0B.Time.Clock then
         Continue_Loop := True;
         Wakeup_Needed := False;
      end if;

      if not Wakeup_Needed then
         if A0B.Timer.Is_Set (Timer_Wakeup) then
            A0B.Timer.Cancel (Timer_Wakeup);
         end if;

      elsif not A0B.Timer.Is_Set (Timer_Wakeup)
        or else Deadline /= Timer_Deadline
      then
         if A0B.Timer.Is_Set (Timer_Wakeup) then
            A0B.Timer.Cancel (Timer_Wakeup);
         end if;

         Timer_Deadline := Deadline;
         A0B.Timer.Enqueue
           (Timer_Wakeup, On_Timer_Callbacks.Create, Deadline);
      end if;
   end Update_Timer;

end uTUI.Application;
