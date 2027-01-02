--
--  Copyright (C) 2026-2027, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  uTUI application entry points

with A0B.Callbacks;
with A0B.Time;
private with A0B.Time.Constants;
private with A0B.Timer;

private with uTUI.Canvases;
with uTUI.Cell_Buffers;
with uTUI.Events;
private with uTUI.Implementation.ANSI_Output_Encoders;
private with uTUI.Implementation.Render_Planners;
with uTUI.Shells;

package uTUI.Application is

   type Timer is limited private with Preelaborable_Initialization;

   type Core_Application
     (Cell_Buffer   : not null access uTUI.Cell_Buffers.Static_Cell_Buffer;
      Output_Buffer : not null access uTUI.Code_Unit_Array)
   is limited private;

   procedure Initialize;

   procedure Run (Self : in out Core_Application);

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

   --------------------
   -- Output_Sources --
   --------------------

   package Output_Sources is

      --  Interface of the output source, monitored by the application event
      --  loop.

      type Output_Source is abstract tagged limited null record;

      type Output_Source_Access is access all Output_Source'Class
      with Storage_Size => 0;

      not overriding function Query_Output
        (Self : in out Output_Source) return Boolean is abstract;
      --  Return `True` if the output source has data ready to be processed.
      --  It should prepare `Self` for output encoding.

      not overriding procedure Encode
        (Self      : in out Output_Source;
         Encoded   : in out uTUI.Code_Unit_Array;
         Last      : in out uTUI.Natural_32;
         Completed : out Boolean) is abstract
      with
        Pre'Class  => Encoded'Length > 0,
        Post'Class => Last in Encoded'Range or Completed;
      --  Encode the output from the source. `Completed` is set to `True` if
      --  the encoding is finished.

      not overriding procedure Transfer_Completed
        (Self : in out Output_Source) is null;
      --  Notify the source after each buffer has been transmitted, before the
      --  next Encode or the final Output_Completed notification.

      not overriding procedure Output_Completed
        (Self : in out Output_Source) is null;
      --  Notify the source once all data for the current output operation
      --  has been transmitted.

   end Output_Sources;

   ------------------
   -- Output_Sinks --
   ------------------

   package Output_Sinks is

      type Output_Manager (Buffer : not null access uTUI.Code_Unit_Array) is
        limited private with Preelaborable_Initialization;

      function Query_Output
        (Self     : in out Output_Manager;
         Finished : Boolean) return Boolean;
      --  Return `True` if the output manager is serving an active output
      --  source.
      --
      --  @param Finished Indicates whether the output data transfer has been
      --  finished.

      procedure Service
        (Self   : in out Output_Manager;
         Source : not null Output_Sources.Output_Source_Access);
      --  Start to service the active output source.

   private

      type Output_Manager (Buffer : not null access uTUI.Code_Unit_Array) is
      limited record
         Source : Output_Sources.Output_Source_Access;
         Active : Boolean := False;
         Last   : Boolean := False;
      end record;

   end Output_Sinks;

   ------------
   -- Timers --
   ------------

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

   package Requests is

      use type A0B.Time.Time_Span;

      --  Request management facet. Request `Manager` handles the queue of
      --  pending requests and their timeouts.
      --
      --  Several requests can be queued and managed simultaneously. Timeout
      --  of the individual requests is started when the whole output operation
      --  is completed.
      --  When request timeout, or response is received, all previous requests
      --  are processed as timeouted.

      type Request_Kind is (None, DA, CUP_DSR_6);

      type Request_Descriptor is limited private
      with Preelaborable_Initialization;

      type Manager (Timer_Queue : not null access Timers.Manager) is
        limited new Output_Sources.Output_Source with private
      with Preelaborable_Initialization;

      function Is_Active (Item : Request_Descriptor) return Boolean;
      --  `True` when descriptor is used to manage request.

      procedure Enqueue
        (Self       : in out Manager;
         Descriptor : aliased in out Request_Descriptor;
         Request    : Request_Kind;
         Timeout    : A0B.Time.Time_Span)
      with
        Pre =>
          not Is_Active (Descriptor) and Timeout >= 0.0 and Request /= None;
      --  Enqueue a new request with the specified timeout using specified
      --  descriptor.

      function Process_Event
        (Self  : aliased in out Manager;
         Event : uTUI.Events.Event) return Boolean;
      --  Find the earliest transmitted request matching the response. Process
      --  all earlier requests as timedout in transmission order before this
      --  request, when process this request itself.
      --
      --  Return `True` when the response was processed, and `False` otherwise.

      procedure Finalize (Self : in out Manager);

   private

      type Request_Access is access all Request_Descriptor
      with Storage_Size => 0;

      type Request_State is
        (Inactive, Wait_Encoding, Wait_Transmission, Wait_Response);

      type Request_Descriptor is limited record
         Request  : Request_Kind;
         State    : Request_State := Inactive;
         Timeout  : A0B.Time.Time_Span;
         Next     : Request_Access;

         Deadline : A0B.Time.Monotonic_Time;
         --  Deadline, meaningful only in `Wait_Response` state.
      end record;

      type Manager (Timer_Queue : not null access Timers.Manager) is limited
        new Output_Sources.Output_Source with
      record
         Head              : Request_Access;
         Tail              : Request_Access;
         --  `Head` and `Tail` of a linked list of all requests in the manager.

         Wait_Encoding     : Request_Access;
         --  Pointer to the first request that is waiting for encoding for
         --  transmission.

         Wait_Transmission : Request_Access;
         --  Pointer to the first request that is waiting for transmission
         --  completion.

         Timeout           : aliased Timers.Timer;
         --  Timer for managing request timeouts.
      end record;

      overriding function Query_Output (Self : in out Manager) return Boolean;

      overriding procedure Encode
        (Self      : in out Manager;
         Encoded   : in out uTUI.Code_Unit_Array;
         Last      : in out uTUI.Natural_32;
         Completed : out Boolean);

      overriding procedure Output_Completed (Self : in out Manager);
      --  Start timeouts for requests transmitted during the output operation
      --  and still waiting for a response.

   end Requests;

   -------------
   -- Drawing --
   -------------

   package Drawing is

      --  Drawing manager for handling drawing operations.

      type Drawing_Manager
        (Cell_Buffer : not null access uTUI.Cell_Buffers.Static_Cell_Buffer)
      is limited
        new Output_Sources.Output_Source with private;

   private

      type Drawing_Manager
        (Cell_Buffer : not null access uTUI.Cell_Buffers.Static_Cell_Buffer)
      is limited new Output_Sources.Output_Source
      with record
         Canvas  : aliased uTUI.Canvases.Canvas (Cell_Buffer);
         Encoder : uTUI.Implementation.ANSI_Output_Encoders.Output_Encoder;
         Planner : uTUI.Implementation.Render_Planners.Render_Planner;
      end record;

      overriding function Query_Output
        (Self : in out Drawing_Manager) return Boolean;

      overriding procedure Encode
        (Self      : in out Drawing_Manager;
         Encoded   : in out uTUI.Code_Unit_Array;
         Last      : in out uTUI.Natural_32;
         Completed : out Boolean);

      --  procedure Output_Completed
      --    (Self : in out Drawing_Manager) is null;

   end Drawing;

   type Core_Application
     (Cell_Buffer   : not null access uTUI.Cell_Buffers.Static_Cell_Buffer;
      Output_Buffer : not null access uTUI.Code_Unit_Array)
   is limited record
      Output_Manager  : Output_Sinks.Output_Manager (Output_Buffer);
      Drawing_Manager : aliased Drawing.Drawing_Manager (Cell_Buffer);
   end record;

end uTUI.Application;
