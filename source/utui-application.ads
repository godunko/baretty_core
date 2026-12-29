--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  uTUI application entry points

with A0B.Callbacks;
with A0B.Time;

with uTUI.Events;
with uTUI.Shells;

package uTUI.Application is

   type Timer is limited private with Preelaborable_Initialization;

   procedure Initialize;

   procedure Run;

   procedure Finalize;

   procedure Set_Shell (Shell : not null uTUI.Shells.Shell_Access);

   procedure Notify (Sensor : uTUI.Events.Sensor_Identifier);

   procedure Schedule_Timer
     (Self     : aliased in out Timer;
      Deadline : A0B.Time.Monotonic_Time;
      Callback : A0B.Callbacks.Callback);
   --  with
   --    Post => Is_Set (Self);
   --  Schedule a one-shot callback, replacing any pending registration of
   --  `Self`. `Self` must remain alive until cancelled or dispatched. Call
   --  from the application task, including initialization and event callbacks.

   procedure Cancel_Timer (Self : aliased in out Timer);
   --  with Post => not uTUI.Implementation.Timers.Is_Set (Self);
   --  Cancel `Self` from the application task. An inactive timer has no
   --  effect.

private

   package Timers is

      type Timer is limited private with Preelaborable_Initialization;

      type Timer_Queue is limited private with Preelaborable_Initialization;

      procedure Schedule
        (Queue    : in out Timer_Queue;
         Self     : aliased in out Timer;
         Deadline : A0B.Time.Monotonic_Time;
         Callback : A0B.Callbacks.Callback);
      --  with Pre => A0B.Callbacks.Is_Set (Callback), Post => Is_Set (Self);
      --  Schedule a one-shot callback at Deadline, replacing any registration
      --  of Self in Queue. Equal deadlines preserve scheduling order. This
      --  operation never calls the callback, including when Deadline has
      --  already passed.

      procedure Cancel
        (Queue : in out Timer_Queue;
         Self  : aliased in out Timer);
      --  with Post => not Is_Set (Self);
      --  Remove Self from Queue. Cancelling an inactive timer has no effect.

      package Internals is

         function Is_Set (Self : Timer) return Boolean;

         procedure Next_Deadline
           (Queue    : Timer_Queue;
            Deadline : out A0B.Time.Monotonic_Time;
            Pending  : out Boolean);
         --  Pending is False when Queue is empty.

         procedure Take_Expired
           (Queue    : in out Timer_Queue;
            Now      : A0B.Time.Monotonic_Time;
            Callback : out A0B.Callbacks.Callback;
            Found    : out Boolean);
         --  Remove the first timer whose deadline is at or before Now, making
         --  it inactive before returning its callback. The caller invokes it
         --  from the event loop. Callback is unset when Found is False.

         procedure Clear (Queue : in out Timer_Queue);
         --  Cancel all timers without invoking their callbacks.

      end Internals;

   private

      type Timer_Access is access all Timer with Storage_Size => 0;

      type Timer is limited record
         Deadline : A0B.Time.Monotonic_Time;
         Callback : A0B.Callbacks.Callback;
         Next     : Timer_Access;
      end record;

      type Timer_Queue is limited record
         Head : Timer_Access;
      end record;

   end Timers;

   type Timer is new Timers.Timer;

end uTUI.Application;
