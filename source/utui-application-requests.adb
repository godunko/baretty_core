--
--  Copyright (C) 2026-2027, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with A0B.Callbacks.Generic_Object_Aliased;

separate (uTUI.Application)
package body Requests is

   function Matches
     (Descriptor : Request_Descriptor;
      Response   : uTUI.Events.Response_Data) return Boolean;

   procedure On_Timeout (Self : aliased in out Manager);

   package On_Timeout_Callbacks is
     new A0B.Callbacks.Generic_Object_Aliased (Manager, On_Timeout);

   procedure Update_Timeout (Self : aliased in out Manager);

   procedure Encode
     (Descriptor : Request_Descriptor;
      Encoded    : in out uTUI.Code_Unit_Array;
      Last       : in out uTUI.Natural_32;
      Success    : in out Boolean);

   procedure Dequeue
     (Self : in out Manager;
      Item : out not null Request_Access)
   with
     Pre =>
       Self.Head /= null
       and then Self.Head.State in Wait_Transmission | Wait_Response;

   procedure Process_Response
     (Descriptor : Request_Descriptor;
      Response   : uTUI.Events.Response_Data);

   procedure Process_Timeout (Descriptor : Request_Descriptor);

   -------------
   -- Dequeue --
   -------------

   procedure Dequeue
     (Self : in out Manager;
      Item : out not null Request_Access) is
   begin
      Item      := Self.Head;
      Self.Head := Item.Next;

      if Self.Head = null then
         Self.Tail := null;
      end if;

      --  According to contract, dequeued item must be either in
      --  `Wait_Transmission` or `Wait_Response` state, no needs to check and
      --  update `Self.Wait_Encoding` pointer.

      if Self.Wait_Transmission = Item then
         Self.Wait_Transmission := Self.Head;
      end if;

      Item.Next  := null;
      Item.State := Inactive;
   end Dequeue;

   ------------
   -- Encode --
   ------------

   overriding procedure Encode
     (Self      : in out Manager;
      Encoded   : in out uTUI.Code_Unit_Array;
      Last      : in out uTUI.Natural_32;
      Completed : out Boolean)
   is
      Item    : Request_Access;
      Success : Boolean := True;

   begin
      Completed := False;

      while Self.Wait_Encoding /= null loop
         Item := Self.Wait_Encoding;
         Encode (Item.all, Encoded, Last, Success);

         if not Success then
            return;
         end if;

         if Self.Wait_Transmission = null then
            Self.Wait_Transmission := Item;
         end if;

         Self.Wait_Encoding := Item.Next;
         Item.State         := Wait_Transmission;
      end loop;

      Completed := True;
   end Encode;

   ------------
   -- Encode --
   ------------

   procedure Encode
     (Descriptor : Request_Descriptor;
      Encoded    : in out uTUI.Code_Unit_Array;
      Last       : in out uTUI.Natural_32;
      Success    : in out Boolean)
   is
      Backup : constant uTUI.Natural_32 := Last;

   begin
      if not Success then
         return;
      end if;

      case Descriptor.Request is
         when None =>
            null;

         when DA =>
            uTUI.Implementation.ANSI_Output_Encoders
              .Encode_DA_Device_Attributes (Encoded, Last, Success);

         when CUP_DSR_6 =>
            uTUI.Implementation.ANSI_Output_Encoders.Encode_CUP_Cursor_Position
              ((9_998, 9_998), Encoded, Last, Success);
            uTUI.Implementation.ANSI_Output_Encoders
              .Encode_DSR_Device_Status_Report (6, Encoded, Last, Success);

            if not Success then
               Last := Backup;

               return;
            end if;

            uTUI.Implementation.ANSI_Input_Parsers
              .Enable_CPR_Active_Position_Report (Input_Parser);
      end case;
   end Encode;

   -------------
   -- Enqueue --
   -------------

   procedure Enqueue
     (Self       : in out Manager;
      Descriptor : aliased in out Request_Descriptor;
      Request    : Request_Kind;
      Timeout    : A0B.Time.Time_Span) is
   begin
      Descriptor.Request := Request;
      Descriptor.State   := Wait_Encoding;
      Descriptor.Timeout := Timeout;

      if Self.Tail = null then
         Self.Head := Descriptor'Unchecked_Access;

      else
         Self.Tail.Next := Descriptor'Unchecked_Access;
      end if;

      Self.Tail := Descriptor'Unchecked_Access;

      if Self.Wait_Encoding = null then
         Self.Wait_Encoding := Descriptor'Unchecked_Access;
      end if;
   end Enqueue;

   --------------
   -- Finalize --
   --------------

   procedure Finalize (Self : in out Manager) is
   begin
      --  XXX Not implemented !!!

      null;
   end Finalize;

   ---------------
   -- Is_Active --
   ---------------

   function Is_Active (Item : Request_Descriptor) return Boolean is
   begin
      return Item.State /= Inactive;
   end Is_Active;

   -------------
   -- Matches --
   -------------

   function Matches
     (Descriptor : Request_Descriptor;
      Response   : uTUI.Events.Response_Data) return Boolean
   is
      use type uTUI.Events.Response_Kind;

   begin
      case Descriptor.Request is
         when None =>
            return False;

         when DA =>
            return Response.Kind = uTUI.Events.DA;

         when CUP_DSR_6 =>
            return Response.Kind = uTUI.Events.CPR;
      end case;
   end Matches;

   ----------------
   -- On_Timeout --
   ----------------

   procedure On_Timeout (Self : aliased in out Manager) is
      use type A0B.Time.Monotonic_Time;

      Now     : constant A0B.Time.Monotonic_Time := A0B.Time.Clock;
      Current : Request_Access := Self.Head;
      Item    : Request_Access := null;

   begin
      --  Lookup for latest expired request

      while Current /= null
        and then Current.State = Wait_Response
      loop
         if Current.Deadline <= Now then
            Item := Current;
         end if;

         Current := Current.Next;
      end loop;

      if Item /= null then
         loop
            Dequeue (Self, Current);
            Process_Timeout (Current.all);

            exit when Current = Item;
         end loop;
      end if;

      Update_Timeout (Self);
   end On_Timeout;

   -------------------
   -- Process_Event --
   -------------------

   function Process_Event
     (Self  : aliased in out Manager;
      Event : uTUI.Events.Event) return Boolean
   is
      use type uTUI.Events.Event_Kind;

      Item    : Request_Access := Self.Head;
      Current : Request_Access;

   begin
      if Event.Kind /= uTUI.Events.Response then
         return False;
      end if;

      while Item /= null
        and then Item.State in Wait_Transmission | Wait_Response
        and then not Matches (Item.all, Event.Response)
      loop
         Item := Item.Next;
      end loop;

      if Item = null
        or else Item.State not in Wait_Transmission | Wait_Response
      then
         return False;
      end if;

      loop
         Dequeue (Self, Current);

         if Current = Item then
            Process_Response (Current.all, Event.Response);

            exit;

         else
            Process_Timeout (Current.all);

            null;
         end if;
      end loop;

      Update_Timeout (Self);

      return True;
   end Process_Event;

   ----------------------
   -- Process_Response --
   ----------------------

   procedure Process_Response
     (Descriptor : Request_Descriptor;
      Response   : uTUI.Events.Response_Data)
   is
      use type uTUI.Events.Response_Kind;

   begin
      case Descriptor.Request is
         when None =>
            null;

         when DA =>
            --  DA request is used as sentinel for terminal capabilities
            --  detection sequences.
            --
            --  No specific processing is required for DA responses at this
            --  point.

            null;

         when CUP_DSR_6 =>
            pragma Assert (Response.Kind = uTUI.Events.CPR);

            Capabilities.Supports_DSR_6 := True;

            Shell.Dispatch_Event
              ((Kind   => uTUI.Events.Screen_Resize,
                Row    => Response.Row,
                Column => Response.Column));
      end case;
   end Process_Response;

   ---------------------
   -- Process_Timeout --
   ---------------------

   procedure Process_Timeout (Descriptor : Request_Descriptor) is
   begin
      case Descriptor.Request is
         when None =>
            null;

         when DA =>
            --  DA request is used as sentinel for terminal capabilities
            --  detection sequences.
            --
            --  No specific processing is required for DA timeouts at this
            --  point.

            null;

         when CUP_DSR_6 =>
            Capabilities.Supports_DSR_6 := False;

            Shell.Dispatch_Event
              ((Kind   => uTUI.Events.Screen_Resize,
                Row    => 24,
                Column => 80));
      end case;
   end Process_Timeout;

   ------------------
   -- Query_Output --
   ------------------

   overriding function Query_Output (Self : in out Manager) return Boolean is
   begin
      return Self.Wait_Encoding /= null;
   end Query_Output;

   ------------------------
   -- Transfer_Completed --
   ------------------------

   overriding procedure Transfer_Completed (Self : in out Manager) is
      Now     : constant A0B.Time.Monotonic_Time := A0B.Time.Clock;
      Current : Request_Access := Self.Wait_Transmission;

   begin
      while Current /= null and then Current.State = Wait_Transmission loop
         Current.Deadline :=
           (if Current.Timeout /= 0.0
            then Now + Current.Timeout
            else A0B.Time.Constants.Monotonic_Time_Last);
         Current.State    := Wait_Response;

         Current := Current.Next;
      end loop;

      Self.Wait_Transmission := Current;

      Update_Timeout (Self);
   end Transfer_Completed;

   --------------------
   -- Update_Timeout --
   --------------------

   procedure Update_Timeout (Self : aliased in out Manager) is
      use type A0B.Time.Monotonic_Time;

      Current  : Request_Access := Self.Head;
      Earliest : Request_Access := null;

   begin
      while Current /= null and then Current.State = Wait_Response loop
         if Earliest = null or else Current.Deadline < Earliest.Deadline then
            Earliest := Current;
         end if;

         Current := Current.Next;
      end loop;

      if Earliest = null
        or else Earliest.Deadline = A0B.Time.Constants.Monotonic_Time_Last
      then
         Timers.Cancel (Self.Timer_Queue.all, Self.Timeout);

      elsif Timers.Deadline (Self.Timeout) /= Earliest.Deadline then
         Timers.Schedule
           (Self.Timer_Queue.all,
            Self.Timeout,
            Earliest.Deadline,
            On_Timeout_Callbacks.Create (Self));
      end if;
   end Update_Timeout;

end Requests;
