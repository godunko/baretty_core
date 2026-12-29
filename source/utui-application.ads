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
with uTUI.Implementation.Timers;

package uTUI.Application is

   procedure Initialize;

   procedure Run;

   procedure Finalize;

   procedure Set_Shell (Shell : not null uTUI.Shells.Shell_Access);

   procedure Notify (Sensor : uTUI.Events.Sensor_Identifier);

   procedure Schedule_Timer
     (Self     : aliased in out uTUI.Implementation.Timers.Timer;
      Deadline : A0B.Time.Monotonic_Time;
      Callback : A0B.Callbacks.Callback)
   with
     Post => uTUI.Implementation.Timers.Is_Set (Self);
   --  Schedule a one-shot callback, replacing any pending registration of
   --  `Self`. `Self` must remain alive until cancelled or dispatched. Call
   --  from the application task, including initialization and event callbacks.

   procedure Cancel_Timer
     (Self : aliased in out uTUI.Implementation.Timers.Timer)
   with Post => not uTUI.Implementation.Timers.Is_Set (Self);
   --  Cancel `Self` from the application task. An inactive timer has no
   --  effect.

end uTUI.Application;
