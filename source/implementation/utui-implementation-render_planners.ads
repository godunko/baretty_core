--
--  Copyright (C) 2026-2027, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  The render planner divides a redraw region into smaller regions so that
--  large areas can be rendered using small cell buffers.

with uTUI.Canvases;
with uTUI.Cell_Buffers;
with uTUI.Rectangles;

package uTUI.Implementation.Render_Planners
  with Pure
is

   type Render_Planner is private with Preelaborable_Initialization;

   procedure Initialize
     (Self     : in out Render_Planner;
      Cells    : aliased in out uTUI.Cell_Buffers.Static_Cell_Buffer'Class;
      Canvas   : aliased in out uTUI.Canvases.Canvas'Class;
      Viewport : uTUI.Rectangles.Rectangle;
      Target   : uTUI.Rectangles.Rectangle)
   with Pre =>
     uTUI.Rectangles.Is_Empty (Target)
     or else
       (Target.Top >= Viewport.Top and Target.Bottom <= Viewport.Bottom
        and Target.Left >= Viewport.Left and Target.Right <= Viewport.Right);
   --  Start a new traversal. A nonempty target must be inside Viewport.
   --  Empty targets produce no areas.

   function Next
     (Self : in out Render_Planner;
      Area : out uTUI.Rectangles.Rectangle) return Boolean;
   --  Return the next core area, traversing each vertical strip from top
   --  to bottom and strips from left to right. Core areas do not overlap.
   --  Configure Buffer and Canvas for the core area plus one guard column
   --  on each side, clipped to Viewport. Guard columns count toward buffer
   --  capacity and may extend outside Target.
   --  Return False and an empty area when traversal is complete or the
   --  buffer has no rows.

private

   type Render_Planner is record
      Cells         : access uTUI.Cell_Buffers.Static_Cell_Buffer'Class;
      Canvas        : access uTUI.Canvases.Canvas'Class;
      Viewport      : uTUI.Rectangles.Rectangle;
      Target        : uTUI.Rectangles.Rectangle;
      Cursor_Column : uTUI.Column_Coordinate := 0;
      Cursor_Row    : uTUI.Row_Coordinate    := 0;
      Strip_Width   : uTUI.Column_Extent     := 0;
      Strip_Height  : uTUI.Row_Extent        := 0;
      Done          : Boolean := True;
   end record;

end uTUI.Implementation.Render_Planners;
