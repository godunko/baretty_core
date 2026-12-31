--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Restrictions (No_Elaboration_Code);

with uTUI.Cell_Buffers;
with uTUI.Canvases;

package uTUI.Implementation.Line_Drawing
  with Pure, SPARK_Mode
is

   type Edge_Set is record
      Top    : uTUI.Canvases.Line_Weight := uTUI.Canvases.None;
      Right  : uTUI.Canvases.Line_Weight := uTUI.Canvases.None;
      Bottom : uTUI.Canvases.Line_Weight := uTUI.Canvases.None;
      Left   : uTUI.Canvases.Line_Weight := uTUI.Canvases.None;
   end record with Size => 8;

   for Edge_Set use record
      Top    at 0 range 0 .. 1;
      Right  at 0 range 2 .. 3;
      Bottom at 0 range 4 .. 5;
      Left   at 0 range 6 .. 7;
   end record;

   function Edge_Set_Of (Character : Code_Point) return Edge_Set;

   function Character_Of (Edges : Edge_Set) return Code_Point;

   function To_Edge_Set
     (Character : uTUI.Cell_Buffers.Cell_Code_Point) return Edge_Set;

   function To_Cell_Code_Point
     (Edges : Edge_Set) return uTUI.Cell_Buffers.Cell_Code_Point;

end uTUI.Implementation.Line_Drawing;