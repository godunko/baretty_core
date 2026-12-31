--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  Interface for drawing operations
--
--  TODO: Text drawing should be refactored out into Text_Layouts.

with uTUI.Cell_Buffers;
with uTUI.Points;
with uTUI.Rectangles;
with uTUI.Strings;
with uTUI.Styles;
with uTUI.Vectors;

package uTUI.Canvases
  with Pure
is

   type Canvas (Buffer : not null access uTUI.Cell_Buffers.Static_Cell_Buffer)
     is tagged limited private;

   type Canvas_State is limited private;
   --  Saved translation and clipping of the canvas. Text position and style
   --  are not included in this state.

   not overriding procedure Configure
     (Self       : in out Canvas;
      Write_Area : uTUI.Rectangles.Rectangle;
      Clip_Area  : uTUI.Rectangles.Rectangle)
   with
     Pre =>
       uTUI.Rectangles.Contains
         (uTUI.Cell_Buffers.Get_Bounds (Self.Buffer.all), Write_Area);
   --  Configure canvas to restrict drawing to `Write_Area`, and with initial
   --  clipping set to `Clip_Area`. Both areas are in screen coordinates.
   --  Reset coordinate translation to origin of screen coordinate system.
   --  `Write_Area` may include guard columns and is independent of the
   --  logical clipping area.

   not overriding procedure Enter
     (Self   : in out Canvas;
      Bounds : uTUI.Rectangles.Rectangle;
      State  : out Canvas_State);
   --  Save the current state of the canvas and enter a drawing context with
   --  the specified bounds. Coordinate system of canvas is translated to be
   --  relative to the top/left corner of the specified bounds, and clipping
   --  is restricted to the height/width of the given bounds rectangle.
   --
   --  The clipping area is restricted to the intersection of the current
   --  clipping area and the specified bounds.
   --
   --  @param Bounds Origin and extent of the drawing area within the canvas.
   --  Coordinate system of the given bounds is relative to the current
   --  coordinate system of the canvas.

   not overriding procedure Leave
     (Self  : in out Canvas;
      State : Canvas_State);
   --  Leave the drawing context and restore the previous state.

   not overriding procedure Fill
     (Self  : in out Canvas;
      Area  : uTUI.Rectangles.Rectangle;
      Style : uTUI.Styles.Style);

   not overriding procedure Start_Text
     (Self     : in out Canvas;
      Position : uTUI.Points.Point;
      Style    : uTUI.Styles.Style);
   --  Set the text position and the attributes applied by subsequent `Put`
   --  calls.

   not overriding procedure Put
     (Self      : in out Canvas;
      Character : uTUI.Code_Point);
   --  Draw Character and advance the text position by its column width.

   not overriding procedure Put
     (Self : in out Canvas;
      Text : uTUI.Strings.String_Literal_View);

   type Line_Weight is (None, Line, Heavy, Double);

   procedure Draw_Horizontal_Line
     (Self       : in out Canvas'Class;
      Start      : uTUI.Points.Point;
      Length     : uTUI.Column_Displacement;
      Weight     : Line_Weight;
      Style      : uTUI.Styles.Style);
   --  Draw a horizontal line from `Start` with `Length` cells, including
   --  `Start`. Positive length draws to the right, negative length draws to
   --  the left. Zero length draws nothing. A length of 1 or -1 draws only the
   --  right or left half-edge, respectively.

   procedure Draw_Vertical_Line
     (Self       : in out Canvas'Class;
      Start      : uTUI.Points.Point;
      Length     : uTUI.Row_Displacement;
      Weight     : Line_Weight;
      Style      : uTUI.Styles.Style);
   --  Draw a vertical line from `Start` with `Length` cells, including
   --  `Start`. Positive length draws downwards, negative length draws upwards.
   --  Zero length draws nothing. A length of 1 or -1 draws only the bottom
   --  or top half-edge, respectively.

   procedure Draw_Box
     (Self   : in out Canvas'Class;
      Box    : uTUI.Rectangles.Rectangle;
      Weight : Line_Weight;
      Style  : uTUI.Styles.Style);
   --  Draw a rectangular box with the specified bounds, using the given
   --  weight and style. Empty boxes and a single-cell box draw nothing.
   --  A one-row or one-column box becomes a single line.

private

   type Canvas_State is limited record
      Translation : uTUI.Vectors.Vector;
      Clip_Area   : uTUI.Rectangles.Rectangle;
   end record;

   type Canvas (Buffer : not null access uTUI.Cell_Buffers.Static_Cell_Buffer)
     is tagged limited
   record
      Write_Area     : uTUI.Rectangles.Rectangle;
      --  Available write area in screen coordinates, including guard columns.
      --  Fixed for the render pass; `Enter` and `Leave` do not change it.

      Translation    : uTUI.Vectors.Vector := (0, 0);

      Clip_Area      : uTUI.Rectangles.Rectangle;
      --  Logical clipping in screen coordinates. Keep it separate from the
      --  write area: a wide character must fit within the logical clipping
      --  area as a whole, even when the render pass covers only part of it.

      Effective_Area : uTUI.Rectangles.Rectangle;
      --  Intersection of `Write_Area` and `Clip_Area` in screen coordinates.
      --  Recomputed by `Configure`, `Enter` and `Leave`.

      Text_Position  : uTUI.Points.Point;
      Text_Style     : uTUI.Styles.Style;
      --  Currently active text position (in screen coordinates) and style.
   end record;

end uTUI.Canvases;
