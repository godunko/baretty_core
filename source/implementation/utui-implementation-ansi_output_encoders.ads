--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Restrictions (No_Elaboration_Code);

with uTUI.Cell_Buffers;
with uTUI.Points;
with uTUI.Rectangles;

package uTUI.Implementation.ANSI_Output_Encoders
  with Pure
is

   procedure Encode
     (Cells   : uTUI.Cell_Buffers.Static_Cell_Buffer'Class;
      Area    : uTUI.Rectangles.Rectangle;
      Encoded : out uTUI.Code_Unit_Array;
      Last    : out uTUI.Natural_32;
      Success : in out Boolean);
   --  Encode the intersection of Area and the dirty bounds. Empty cells and
   --  trailing halves without their leading cell in that intersection are
   --  skipped. A leading cell at the right edge outputs its whole character.
   --  CUP is emitted at the first character in each row and after each gap;
   --  the initial SGR is also deferred until the first character is output.
   --  If there are no characters to output, Last = Encoded'First - 1.

   procedure Encode_CUP_Cursor_Position
     (Position : uTUI.Points.Point;
      Encoded  : in out uTUI.Code_Unit_Array;
      Last     : in out uTUI.Natural_32;
      Success  : in out Boolean);
   --  Encode CUP (Cursor Position)

   procedure Encode_DSR_Device_Status_Report
     (Code    : uTUI.Natural_32;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out uTUI.Natural_32;
      Success : in out Boolean);
   --  Encode DSR (Device Status Report)

private

   ESCAPE                      : constant uTUI.Code_Unit := 16#1B#;  --  ESC
   SEMICOLON_0311              : constant uTUI.Code_Unit := 16#3B#;  --  ';'
   LEFT_SQUARE_BRACKET_0511    : constant uTUI.Code_Unit := 16#5B#;  --  '['
   LATIN_CAPITAL_LETTER_H_0408 : constant uTUI.Code_Unit := 16#48#;  --  'H'
   --  LATIN_SMALL_LETTER_M : constant uTUI.Code_Unit := 16#6D#;  --  'm'
   LATIN_SMALL_LETTER_N_0614   : constant uTUI.Code_Unit := 16#6E#;  --  'n'

   procedure Append
     (Item    : uTUI.Code_Unit;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out uTUI.Natural_32;
      Success : in out Boolean);
   --  Append a code unit to the encoded output.
   --
   --  It doesn't preserve the `Last` in case of failure.

   procedure Encode_CSI_Control_Sequence_Introducer
     (Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out Natural_32;
      Success : in out Boolean);
   --  Encodes the CSI (Control Sequence Introducer) sequence.
   --
   --  It doesn't preserve the `Last` in case of failure.

end uTUI.Implementation.ANSI_Output_Encoders;
