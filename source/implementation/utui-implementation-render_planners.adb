--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

package body uTUI.Implementation.Render_Planners is

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize
     (Self     : in out Render_Planner;
      Cells    : aliased in out uTUI.Cell_Buffers.Static_Cell_Buffer'Class;
      Canvas   : aliased in out uTUI.Canvases.Canvas'Class;
      Viewport : uTUI.Rectangles.Rectangle;
      Target   : uTUI.Rectangles.Rectangle) is
   begin
      Self.Cells         := Cells'Unchecked_Access;
      Self.Canvas        := Canvas'Unchecked_Access;
      Self.Viewport      := Viewport;
      Self.Target        := Target;
      Self.Cursor_Column := Target.Left;
      Self.Cursor_Row    := Target.Top;
      Self.Strip_Width   := 0;
      Self.Strip_Height  := 0;
      Self.Done          := uTUI.Rectangles.Is_Empty (Target);
   end Initialize;

   ----------
   -- Next --
   ----------

   function Next
     (Self : in out Render_Planner;
      Area : out uTUI.Rectangles.Rectangle) return Boolean
   is
      Guard_Width : constant Column_Extent := 1;

      Drawing_Area   : uTUI.Rectangles.Rectangle;
      Drawing_Left   : Column_Coordinate;
      Desired_Right  : Column_Coordinate;
      Core_Right     : Column_Coordinate;
      Buffer_Width   : Column_Extent;
      Remaining_Rows : Row_Extent;
      Height         : Row_Extent;

   begin
      Area := (others => <>);

      if Self.Done or else Self.Cells.Rows_Capacity = 0 then
         Self.Done := True;

         return False;
      end if;

      Drawing_Left := Self.Cursor_Column;

      if Drawing_Left > Self.Viewport.Left then
         Drawing_Left := Drawing_Left - Guard_Width;
      end if;

      Remaining_Rows := Self.Target.Bottom - Self.Cursor_Row;

      --  The physical width includes guard columns. It stays fixed
      --  throughout a strip; a narrower final strip may hold more rows.

      if Self.Cursor_Row = Self.Target.Top then
         Desired_Right := Self.Target.Right;

         if Desired_Right < Self.Viewport.Right then
            Desired_Right := Desired_Right + Guard_Width;
         end if;

         Self.Cells.Query_Extent
           (Desired_Width => Desired_Right - Drawing_Left,
            Rows          => Self.Strip_Height,
            Columns       => Buffer_Width);

         if Buffer_Width = 0 or else Self.Strip_Height = 0 then
            Self.Done := True;

            return False;
         end if;

         --  Keep the last physical column as a right guard unless the
         --  buffer reaches the viewport's right edge.

         Core_Right := Drawing_Left + Buffer_Width;

         if Core_Right < Self.Viewport.Right then
            Core_Right := Core_Right - Guard_Width;
         end if;

         Core_Right :=
           Column_Coordinate'Min (Core_Right, Self.Target.Right);

         Self.Strip_Width := Core_Right - Self.Cursor_Column;
      end if;

      Height := Row_Extent'Min (Self.Strip_Height, Remaining_Rows);

      Area :=
        (Top    => Self.Cursor_Row,
         Right  => Self.Cursor_Column + Self.Strip_Width,
         Bottom => Self.Cursor_Row + Height,
         Left   => Self.Cursor_Column);

      Drawing_Area := Area;
      Drawing_Area.Left := Drawing_Left;

      if Drawing_Area.Right < Self.Viewport.Right then
         Drawing_Area.Right := Drawing_Area.Right + Guard_Width;
      end if;

      Self.Cells.Set_Width (Drawing_Area.Right - Drawing_Area.Left);
      Self.Cells.Set_Origin
        ((Row    => Drawing_Area.Top,
          Column => Drawing_Area.Left));
      Self.Canvas.Configure
        (Write_Area => Drawing_Area, Clip_Area => Self.Viewport);

      --  Advance by the core area, not by the area including guards.

      if Area.Bottom < Self.Target.Bottom then
         Self.Cursor_Row := Area.Bottom;
      else
         Self.Cursor_Row    := Self.Target.Top;
         Self.Cursor_Column := Area.Right;
         Self.Done          := Self.Cursor_Column = Self.Target.Right;
      end if;

      return True;
   end Next;

end uTUI.Implementation.Render_Planners;
