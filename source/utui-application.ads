--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  uTUI application entry points

with A0B.Callbacks;
with A0B.Time;
private with A0B.Time.Constants;
private with A0B.Timer;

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

      type Manager is limited private with Preelaborable_Initialization;
      --  Owns a timer queue and its platform wakeup. A manager and its active
      --  timers must outlive their registrations and the platform wakeup.
      --  All operations are called from the application task.

      function Is_Active (Self : Timer) return Boolean;
      --  Return `True` if the timer is currently active, `False` otherwise.

      function Deadline (Self : Timer) return A0B.Time.Monotonic_Time;
      --  Return the deadline of the timer.

      procedure Schedule
        (Self     : in out Manager;
         Item     : aliased in out Timer;
         Deadline : A0B.Time.Monotonic_Time;
         Callback : A0B.Callbacks.Callback);
      --  with Pre => A0B.Callbacks.Is_Set (Callback), Post => Is_Set (Item);
      --  Schedule a one-shot callback at Deadline, replacing any registration
      --  of Item in Self. Equal deadlines preserve scheduling order. This
      --  operation never calls the callback, including when Deadline has
      --  already passed.

      procedure Cancel
        (Self : in out Manager;
         Item : aliased in out Timer);
      --  with Post => not Is_Set (Item);
      --  Remove Item from Self. Cancelling an inactive timer has no effect.

      procedure Update_Wakeup
        (Self          : in out Manager;
         Continue_Loop : in out Boolean);
      --  Arm the platform wakeup for the next deadline. Set Continue_Loop
      --  when a deadline has passed, preserving an existing True value.
      --  No timer callbacks are invoked by this operation.

      procedure Finalize (Self : in out Manager);
      --  Cancel the platform wakeup and all queued timers without callbacks.

      package Internals is

         procedure Next_Deadline
           (Self     : Manager;
            Deadline : out A0B.Time.Monotonic_Time;
            Pending  : out Boolean);
         --  Pending is False when Queue is empty.

         procedure Take_Expired
           (Self     : in out Manager;
            Now      : A0B.Time.Monotonic_Time;
            Callback : out A0B.Callbacks.Callback;
            Found    : out Boolean);
         --  Remove the first timer whose deadline is at or before Now, making
         --  it inactive before returning its callback. The caller invokes it
         --  from the event loop. Callback is unset when Found is False.

      end Internals;

   private

      use type A0B.Time.Monotonic_Time;

      type Timer_Access is access all Timer with Storage_Size => 0;

      type Timer is limited record
         Deadline : A0B.Time.Monotonic_Time;
         Callback : A0B.Callbacks.Callback;
         Next     : Timer_Access;
      end record;

      type Timer_Queue is limited record
         Head : Timer_Access;
      end record;

      type Manager is limited record
         Queue           : Timer_Queue;
         Wakeup          : aliased A0B.Timer.Timeout_Control_Block;
         Wakeup_Deadline : A0B.Time.Monotonic_Time;
         --  Wakeup_Deadline is meaningful only while Wakeup is set.
      end record;

      function Is_Active (Self : Timer) return Boolean is
        (Self.Deadline /= A0B.Time.Constants.Monotonic_Time_First);

      function Deadline (Self : Timer) return A0B.Time.Monotonic_Time
      is (Self.Deadline);

   end Timers;

   type Timer is new Timers.Timer;

end uTUI.Application;
