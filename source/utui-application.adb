--
--  Copyright (C) 2026-2027, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Ada_2022;

with A0B.Awaits;
with A0B.Callbacks.Generic_Parameterless;
with A0B.Time.Clock;

with uTUI.Implementation.ANSI_Input_Parsers;
with uTUI.Implementation.Generic_Atomic_Flags_8;
with uTUI.Terminal.IO;

package body uTUI.Application is

   type Terminal_Capabilities is record
      Supports_DSR_6 : Boolean := False;
   end record;

   type Activity is
     (Terminal_Input,       --  Input available
      Terminal_Output,      --  Output completed
      Timer_Check,          --  Timer requires attention
      Sensor_Notification,  --  Server notification requested
      Output_Check);        --  Output source can progress

   type Activities is
     array (Activity) of Boolean with Component_Size => 1, Size => 8;

   No_Activities : constant Activities := [others => False];

   package Wakeup_Flags is
     new uTUI.Implementation.Generic_Atomic_Flags_8 (Activity, Activities);

   Input_Parser    : uTUI.Implementation.ANSI_Input_Parsers.ANSI_Input_Parser;
   Shell           : uTUI.Shells.Shell_Access;
   Sensor          : uTUI.Events.Sensor_Identifier;
   Wakeup          : aliased Wakeup_Flags.Flags;
   Active          : aliased Activities := [others => False];
   Await           : aliased A0B.Awaits.Await;
   Wakeup_Callback : constant A0B.Callbacks.Callback :=
     A0B.Awaits.Create_Callback (Await);
   Timer_Manager   : aliased Timers.Manager;
   Request_Manager : aliased Requests.Manager (Timer_Manager'Access);
   Request         : array (1 .. 2) of aliased Requests.Request_Descriptor;
   Capabilities    : Terminal_Capabilities;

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

   ------------------
   -- Cancel_Timer --
   ------------------

   procedure Cancel_Timer (Self : aliased in out Timer) is
   begin
      Cancel (Timer_Manager, Self);
   end Cancel_Timer;

   -------------
   -- Drawing --
   -------------

   package body Drawing is separate;

   --------------
   -- Finalize --
   --------------

   procedure Finalize is
   begin
      --  XXX Event loop should finalize used resources before exit, including
      --  cancelling any pending timers. Move this logic to the event loop
      --  finalization.

      Requests.Finalize (Request_Manager);
      Timers.Finalize (Timer_Manager);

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

   ------------------
   -- Output_Sinks --
   ------------------

   package body Output_Sinks is separate;

   ---------
   -- Run --
   ---------

   procedure Run (Self : in out Core_Application) is
      use type uTUI.Events.Event_Kind;

      Known_Output_Sources : constant
        array (Positive range <>) of Output_Sources.Output_Source_Access :=
          [Self.Drawing_Manager'Unchecked_Access];

      Token    : uTUI.Terminal.Input_Token;
      Event    : uTUI.Events.Event;
      Last     : Natural_32;
      Success  : Boolean := True;
      Deadline : A0B.Time.Monotonic_Time;
      Callback : A0B.Callbacks.Callback;
      Request_Available : Boolean;
      Source_Active    : Boolean := False;
      Output_Active    : Boolean := False;

   begin
      Requests.Enqueue
        (Request_Manager,
         Request (1),
         Requests.DA,
         A0B.Time.Milliseconds (200));
      --  Request identifying DA from the terminal.

      Requests.Enqueue
        (Request_Manager,
         Request (2),
         Requests.CUP_DSR_6,
         A0B.Time.Milliseconds (200));
      --  Enqueue initial request for screen size using CUP_DSR_6 with a 200
      --  millisecond timeout.

      loop
         --  Apply wakeup activities

         Active := @ or Wakeup_Flags.Take (Wakeup);

         --  Continue the selected source before choosing another owner.

         Active (Output_Check) := False;

         if Source_Active then
            Source_Active := Output_Sinks.Query_Output
              (Self.Output_Manager,
               Active (Terminal_Output));

         elsif Active (Terminal_Output) then
            Output_Active := False;
            Requests.Output_Completed (Request_Manager);
         end if;

         Active (Terminal_Output) := False;

         --  Handle terminal input

         if Active (Terminal_Input) then
            Token := uTUI.Terminal.IO.Get;

            if Token.Has_Code or Token.Error or Token.Timeout then
               uTUI.Implementation.ANSI_Input_Parsers.Process
                 (Input_Parser, Token);
               Event :=
                 uTUI.Implementation.ANSI_Input_Parsers.Get_Event
                   (Input_Parser);

               if Event.Kind /= uTUI.Events.None
                 and then not Requests.Process_Event (Request_Manager, Event)
               then
                  Shell.Dispatch_Event (Event);
               end if;

            else
               Active (Terminal_Input) := False;
            end if;
         end if;

         --  Invoke at most one timer callback per iteration so that a handler
         --  repeatedly scheduling itself cannot starve terminal I/O.

         Timers.Internals.Next_Deadline
           (Timer_Manager, Deadline, Active (Timer_Check));

         if Active (Timer_Check) then
            Timers.Internals.Take_Expired
              (Timer_Manager, A0B.Time.Clock, Callback, Active (Timer_Check));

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

         --  Select the next source only after the current output operation
         --  and its final transfer have completed.

         if not Source_Active and not Output_Active then
            for Source of Known_Output_Sources loop
               if Output_Sources.Query_Output (Source.all) then
                  Output_Sinks.Service (Self.Output_Manager, Source);
                  Source_Active := True;
                  Active (Output_Check) := True;

                  exit;
               end if;
            end loop;
         end if;

         --  Query requests after all event and drawing handlers, so requests
         --  enqueued by a handler are considered before the loop can sleep.

         if not Source_Active and not Output_Active then
            Last := Self.Output_Buffer'First - 1;
            Success := True;
            Requests.Query_Requests
              (Request_Manager,
               Request_Available,
               Self.Output_Buffer.all,
               Last,
               Success);

            if Request_Available then
               Output_Active := True;
               uTUI.Terminal.IO.Output
                 (Self.Output_Buffer.all,
                  Last,
                  On_Terminal_Output_Callbacks.Create);
            end if;
         end if;

         Timers.Update_Wakeup (Timer_Manager, Active (Timer_Check));

         if Active = No_Activities then
            Success := True;
            A0B.Awaits.Suspend_Until_Callback (Await, Success);
         end if;
      end loop;
   end Run;

   --------------------
   -- Schedule_Timer --
   --------------------

   procedure Schedule_Timer
     (Self     : aliased in out Timer;
      Deadline : A0B.Time.Monotonic_Time;
      Callback : A0B.Callbacks.Callback) is
   begin
      Schedule (Timer_Manager, Self, Deadline, Callback);
   end Schedule_Timer;

   ---------------
   -- Set_Shell --
   ---------------

   procedure Set_Shell (Shell : not null uTUI.Shells.Shell_Access) is
   begin
      Application.Shell := Shell;
   end Set_Shell;

   ------------
   -- Timers --
   ------------

   package body Timers is separate;

   --------------
   -- Requests --
   --------------

   package body Requests is separate;

end uTUI.Application;
