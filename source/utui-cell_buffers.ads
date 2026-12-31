--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with uTUI.Points;
with uTUI.Rectangles;
with uTUI.Styles;

package uTUI.Cell_Buffers
  with Pure
is

   SPACE : constant uTUI.Code_Point := 16#20#;

   subtype Cell_Code_Point is uTUI.Code_Point'Base range 0 .. 16#1FFFFF#;
   --  Extended range of Unicode code points supported by the cell buffer.
   --  Codes out of valid Unicode code point range are used for internal
   --  purposes.
   --
   --  Range 16#11_0000# .. 16#11_FFFF# is reserved for key codes of events.
   --
   --  Code 16#1F_FFFF# is reserved to represent an invalid or special cell
   --  code.

   subtype Box_Drawing_Edge_Set is
     Cell_Code_Point range 16#12_0000# .. 16#12_00FF#;
   --  Range of Unicode code points used to represent set of edges for box
   --  drawing.

   type Cell_State is (Empty, Narrow, Leading, Trailing) with Size => 2;
   --  @enum Empty No content to output
   --  @enum Narrow Code occupies one column
   --  @enum Leading Code occupies two columns and is output from this cell.
   --  @enum Trailing The second column of a wide character. No output.

   type Cell is record
      Style          : uTUI.Styles.Cell_Style;
      Code           : Cell_Code_Point      := SPACE;
      Kind           : Cell_State           := Empty;
      Reserved_47_47 : A0B.Types.Reserved_1 := A0B.Types.Zero;
   end record with Size => 48;

   for Cell use record
      Style          at 0 range 0 .. 23;
      Code           at 0 range 24 .. 44;
      Kind           at 0 range 45 .. 46;
      Reserved_47_47 at 0 range 47 .. 47;
   end record;

   subtype Cells_Capacity_Range is Positive_32 range 3 .. Positive_32'Last;
   subtype Columns_Capacity_Range is
     Column_Extent range 3 .. Column_Extent'Last;
   --  Leave room for one content column and two horizontal guard columns.

   type Static_Cell_Buffer
     (Cells_Capacity   : Cells_Capacity_Range;
      Rows_Capacity    : Row_Extent;
      Columns_Capacity : Columns_Capacity_Range) is tagged private;

   function Get_Bounds
     (Self : Static_Cell_Buffer) return uTUI.Rectangles.Rectangle;

   procedure Set_Width (Self : in out Static_Cell_Buffer; To : Column_Extent);

   function Get_Origin (Self : Static_Cell_Buffer) return uTUI.Points.Point;

   procedure Set_Origin
     (Self : in out Static_Cell_Buffer;
      To   : uTUI.Points.Point);

   function Get
     (Self     : Static_Cell_Buffer;
      Position : uTUI.Points.Point) return Cell;

   procedure Set
     (Self     : in out Static_Cell_Buffer;
      Position : uTUI.Points.Point;
      Value    : Cell);

   procedure Clear (Self : in out Static_Cell_Buffer);
   --  Reset all cells to `Empty` state

   function Dirty_Bounds
     (Self : Static_Cell_Buffer) return uTUI.Rectangles.Rectangle;

   procedure Query_Extent
     (Self          : Static_Cell_Buffer;
      Desired_Width : Column_Extent;
      Rows          : out Row_Extent;
      Columns       : out Column_Extent);

private

   type Cell_Array is array (Natural_32 range <>) of Cell;

   type Row_Dirty_Arrays is array (Row_Extent range <>) of Boolean
     with Component_Size => 1, Default_Component_Value => False;

   type Column_Dirty_Arrays is array (Column_Extent range <>) of Boolean
     with Component_Size => 1, Default_Component_Value => False;

   type Static_Cell_Buffer
     (Cells_Capacity   : Cells_Capacity_Range;
      Rows_Capacity    : Row_Extent;
      Columns_Capacity : Columns_Capacity_Range)
   is tagged record
      Bounds        : uTUI.Rectangles.Rectangle;
      Stride        : Natural_32;
      Cells         : Cell_Array (0 .. Cells_Capacity);
      Dirty_Rows    : Row_Dirty_Arrays (0 .. Rows_Capacity);
      Dirty_Columns : Column_Dirty_Arrays (0 .. Columns_Capacity);
   end record;

end uTUI.Cell_Buffers;
