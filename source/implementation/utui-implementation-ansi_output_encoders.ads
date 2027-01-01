--
--  Copyright (C) 2026-2027, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Restrictions (No_Elaboration_Code);

with uTUI.Cell_Buffers;
with uTUI.Points;
with uTUI.Rectangles;
private with uTUI.Styles;

package uTUI.Implementation.ANSI_Output_Encoders
  with Pure
is

   type Output_Encoder is limited private;

   procedure Configure
     (Self  : in out Output_Encoder;
      Cells : aliased uTUI.Cell_Buffers.Static_Cell_Buffer'Class;
      Area  : uTUI.Rectangles.Rectangle);
   --  Configure output pass.

   procedure Encode
     (Self    : in out Output_Encoder;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out uTUI.Natural_32;
      Success : in out Boolean);
   --  Encode the intersection of Area and the dirty bounds. Empty cells and
   --  trailing halves without their leading cell in that intersection are
   --  skipped. A leading cell at the right edge outputs its whole character.
   --  CUP is emitted at the first character in each row and after each gap;
   --  the initial SGR is also deferred until the first character is output.
   --  If there are no characters to output, Last = Encoded'First - 1.

   function Is_Complete (Self : Output_Encoder) return Boolean;
   --  Returns `True` if the encoding of the cell buffer is complete, `False`
   --  otherwise.

   procedure Encode_CUP_Cursor_Position
     (Position : uTUI.Points.Point;
      Encoded  : in out uTUI.Code_Unit_Array;
      Last     : in out uTUI.Natural_32;
      Success  : in out Boolean);
   --  Encode CUP (Cursor Position) [8.3.21]

   procedure Encode_DA_Device_Attributes
     (Encoded  : in out uTUI.Code_Unit_Array;
      Last     : in out uTUI.Natural_32;
      Success  : in out Boolean);
   --  Encode DA (Device Attributes) [8.3.24]

   procedure Encode_DSR_Device_Status_Report
     (Code    : uTUI.Natural_32;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out uTUI.Natural_32;
      Success : in out Boolean);
   --  Encode DSR (Device Status Report) [8.3.35]

private

   type Output_Encoder is limited record
      Cells     : access constant uTUI.Cell_Buffers.Static_Cell_Buffer'Class;
      Bounds    : uTUI.Rectangles.Rectangle;
      Row       : uTUI.Row_Coordinate := 0;
      Column    : uTUI.Column_Coordinate := 0;
      Style     : uTUI.Styles.Cell_Style;
      Needs_SGR : Boolean := True;
      Needs_CUP : Boolean := True;
   end record;

   ESCAPE                      : constant uTUI.Code_Unit := 16#1B#;  --  ESC
   SEMICOLON_0311              : constant uTUI.Code_Unit := 16#3B#;  --  ';'
   LEFT_SQUARE_BRACKET_0511    : constant uTUI.Code_Unit := 16#5B#;  --  '['
   LATIN_CAPITAL_LETTER_H_0408 : constant uTUI.Code_Unit := 16#48#;  --  'H'
   --  LATIN_SMALL_LETTER_M : constant uTUI.Code_Unit := 16#6D#;  --  'm'
   LATIN_SMALL_LETTER_C_0603   : constant uTUI.Code_Unit := 16#63#;  --  'c'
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

   function Is_Complete (Self : Output_Encoder) return Boolean
   is (uTUI.Rectangles.Is_Empty (Self.Bounds));

end uTUI.Implementation.ANSI_Output_Encoders;