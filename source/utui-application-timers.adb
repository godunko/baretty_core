--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with A0B.Time.Constants;
with A0B.Time.Clock;

separate (uTUI.Application)
package body Timers is

   use type A0B.Time.Monotonic_Time;

   ------------
   -- Cancel --
   ------------

   procedure Cancel
     (Self : in out Manager;
      Item : aliased in out Timer)
   is
      Previous : Timer_Access := null;
      Current  : Timer_Access := Self.Queue.Head;

   begin
      if not Internals.Is_Set (Item) then
         return;
      end if;

      while Current /= null and then Current /= Item'Unchecked_Access loop
         Previous := Current;
         Current  := Current.Next;
      end loop;

      if Current = null then
         raise Program_Error with "timer is not in this queue";
      end if;

      if Previous = null then
         Self.Queue.Head := Item.Next;

      else
         Previous.Next := Item.Next;
      end if;

      A0B.Callbacks.Unset (Item.Callback);
      Item.Next := null;
   end Cancel;

   --------------
   -- Finalize --
   --------------

   procedure Finalize (Self : in out Manager) is
   begin
      if A0B.Timer.Is_Set (Self.Wakeup) then
         A0B.Timer.Cancel (Self.Wakeup);
      end if;

      while Self.Queue.Head /= null loop
         Cancel (Self, Self.Queue.Head.all);
      end loop;
   end Finalize;

   ---------------
   -- Internals --
   ---------------

   package body Internals is

      ------------
      -- Is_Set --
      ------------

      function Is_Set (Self : Timer) return Boolean is
        (A0B.Callbacks.Is_Set (Self.Callback));

      -------------------
      -- Next_Deadline --
      -------------------

      procedure Next_Deadline
        (Self     : Manager;
         Deadline : out A0B.Time.Monotonic_Time;
         Pending  : out Boolean) is
      begin
         Pending := Self.Queue.Head /= null;
         Deadline :=
           (if Pending then Self.Queue.Head.Deadline
            else A0B.Time.Constants.Monotonic_Time_First);
      end Next_Deadline;

      ------------------
      -- Take_Expired --
      ------------------

      procedure Take_Expired
        (Self     : in out Manager;
         Now      : A0B.Time.Monotonic_Time;
         Callback : out A0B.Callbacks.Callback;
         Found    : out Boolean)
      is
         First : constant Timer_Access := Self.Queue.Head;

      begin
         Found := First /= null and then First.Deadline <= Now;

         if not Found then
            A0B.Callbacks.Unset (Callback);

            return;
         end if;

         Callback := First.Callback;
         Cancel (Self, First.all);
      end Take_Expired;

   end Internals;

   --------------
   -- Schedule --
   --------------

   procedure Schedule
     (Self     : in out Manager;
      Item     : aliased in out Timer;
      Deadline : A0B.Time.Monotonic_Time;
      Callback : A0B.Callbacks.Callback)
   is
      Previous : Timer_Access := null;
      Current  : Timer_Access;

   begin
      Cancel (Self, Item);

      Current := Self.Queue.Head;

      while Current /= null and then Current.Deadline <= Deadline loop
         Previous := Current;
         Current  := Current.Next;
      end loop;

      Item.Deadline := Deadline;
      Item.Callback := Callback;
      Item.Next     := Current;

      if Previous = null then
         Self.Queue.Head := Item'Unchecked_Access;

      else
         Previous.Next := Item'Unchecked_Access;
      end if;
   end Schedule;

   -------------------
   -- Update_Wakeup --
   -------------------

   procedure Update_Wakeup
     (Self          : in out Manager;
      Continue_Loop : in out Boolean)
   is
      Deadline      : A0B.Time.Monotonic_Time;
      Wakeup_Needed : Boolean;

   begin
      Internals.Next_Deadline (Self, Deadline, Wakeup_Needed);

      if Wakeup_Needed and then Deadline <= A0B.Time.Clock then
         Continue_Loop := True;
         Wakeup_Needed := False;
      end if;

      if not Wakeup_Needed then
         if A0B.Timer.Is_Set (Self.Wakeup) then
            A0B.Timer.Cancel (Self.Wakeup);
         end if;

      elsif not A0B.Timer.Is_Set (Self.Wakeup)
        or else Deadline /= Self.Wakeup_Deadline
      then
         if A0B.Timer.Is_Set (Self.Wakeup) then
            A0B.Timer.Cancel (Self.Wakeup);
         end if;

         Self.Wakeup_Deadline := Deadline;
         A0B.Timer.Enqueue
           (Self.Wakeup, On_Timer_Callbacks.Create, Deadline);
      end if;
   end Update_Wakeup;

end Timers;
