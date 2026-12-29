--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  Internal timer management for the event loop.

with A0B.Callbacks;
with A0B.Time;

package uTUI.Implementation.Timers
  with Pure
is

   type Timer is limited private with Preelaborable_Initialization;

   type Timer_Queue is limited private with Preelaborable_Initialization;
   --  Queues and their timers are used only from the event loop's context.
   --  An active timer must outlive its registration and may only be changed
   --  through the queue in which it was scheduled. No memory is allocated.

   function Is_Set (Self : Timer) return Boolean;

   procedure Schedule
     (Queue    : in out Timer_Queue;
      Self     : aliased in out Timer;
      Deadline : A0B.Time.Monotonic_Time;
      Callback : A0B.Callbacks.Callback)
   with Pre => A0B.Callbacks.Is_Set (Callback), Post => Is_Set (Self);
   --  Schedule a one-shot callback at Deadline, replacing any registration of
   --  Self in Queue. Equal deadlines preserve scheduling order. This operation
   --  never calls the callback, including when Deadline has already passed.

   procedure Cancel
     (Queue : in out Timer_Queue;
      Self  : aliased in out Timer)
   with Post => not Is_Set (Self);
   --  Remove Self from Queue. Cancelling an inactive timer has no effect.

   package Internals is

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
      --  Remove the first timer whose deadline is at or before Now, making it
      --  inactive before returning its callback. The caller invokes it from
      --  the event loop. Callback is unset when Found is False.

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

   function Is_Set (Self : Timer) return Boolean is
     (A0B.Callbacks.Is_Set (Self.Callback));

end uTUI.Implementation.Timers;
