--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with A0B.Time.Constants;

separate (uTUI.Application)
package body Timers is

   use type A0B.Time.Monotonic_Time;

   ------------
   -- Cancel --
   ------------

   procedure Cancel
     (Queue : in out Timer_Queue;
      Self  : aliased in out Timer)
   is
      Previous : Timer_Access := null;
      Current  : Timer_Access := Queue.Head;

   begin
      if not Internals.Is_Set (Self) then
         return;
      end if;

      while Current /= null and then Current /= Self'Unchecked_Access loop
         Previous := Current;
         Current  := Current.Next;
      end loop;

      if Current = null then
         raise Program_Error with "timer is not in this queue";
      end if;

      if Previous = null then
         Queue.Head := Self.Next;

      else
         Previous.Next := Self.Next;
      end if;

      A0B.Callbacks.Unset (Self.Callback);
      Self.Next := null;
   end Cancel;

   ---------------
   -- Internals --
   ---------------

   package body Internals is

      -----------
      -- Clear --
      -----------

      procedure Clear (Queue : in out Timer_Queue) is
      begin
         while Queue.Head /= null loop
            Cancel (Queue, Queue.Head.all);
         end loop;
      end Clear;

      ------------
      -- Is_Set --
      ------------

      function Is_Set (Self : Timer) return Boolean is
        (A0B.Callbacks.Is_Set (Self.Callback));

      -------------------
      -- Next_Deadline --
      -------------------

      procedure Next_Deadline
        (Queue    : Timer_Queue;
         Deadline : out A0B.Time.Monotonic_Time;
         Pending  : out Boolean) is
      begin
         Pending := Queue.Head /= null;
         Deadline :=
           (if Pending then Queue.Head.Deadline
            else A0B.Time.Constants.Monotonic_Time_First);
      end Next_Deadline;

      ------------------
      -- Take_Expired --
      ------------------

      procedure Take_Expired
        (Queue    : in out Timer_Queue;
         Now      : A0B.Time.Monotonic_Time;
         Callback : out A0B.Callbacks.Callback;
         Found    : out Boolean)
      is
         First : constant Timer_Access := Queue.Head;

      begin
         Found := First /= null and then First.Deadline <= Now;

         if not Found then
            A0B.Callbacks.Unset (Callback);

            return;
         end if;

         Callback := First.Callback;
         Cancel (Queue, First.all);
      end Take_Expired;

   end Internals;

   --------------
   -- Schedule --
   --------------

   procedure Schedule
     (Queue    : in out Timer_Queue;
      Self     : aliased in out Timer;
      Deadline : A0B.Time.Monotonic_Time;
      Callback : A0B.Callbacks.Callback)
   is
      Previous : Timer_Access := null;
      Current  : Timer_Access;

   begin
      Cancel (Queue, Self);

      Current := Queue.Head;

      while Current /= null and then Current.Deadline <= Deadline loop
         Previous := Current;
         Current  := Current.Next;
      end loop;

      Self.Deadline := Deadline;
      Self.Callback := Callback;
      Self.Next     := Current;

      if Previous = null then
         Queue.Head := Self'Unchecked_Access;

      else
         Previous.Next := Self'Unchecked_Access;
      end if;
   end Schedule;

end Timers;
