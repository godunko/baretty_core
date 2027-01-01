--
--  Copyright (C) 2026-2027, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Ada_2022;
pragma Restrictions (No_Elaboration_Code);

with uTUI.Implementation.ANSI_Output_Encoders.Styles;
with uTUI.Implementation.Line_Drawing;

package body uTUI.Implementation.ANSI_Output_Encoders is

   procedure Encode
     (Item    : uTUI.Code_Point;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out Natural_32;
      Success : in out Boolean);

   ------------
   -- Append --
   ------------

   procedure Append
     (Item    : uTUI.Code_Unit;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out Natural_32;
      Success : in out Boolean) is
   begin
      if not Success then
         return;
      end if;

      if Last >= Encoded'Last then
         Success := False;

         return;
      end if;

      Last           := @ + 1;
      Encoded (Last) := Item;
   end Append;

   ---------------
   -- Configure --
   ---------------

   procedure Configure
     (Self  : in out Output_Encoder;
      Cells : aliased uTUI.Cell_Buffers.Static_Cell_Buffer'Class;
      Area  : uTUI.Rectangles.Rectangle) is
   begin
      Self.Cells     := Cells'Unchecked_Access;
      Self.Bounds    :=
        uTUI.Rectangles.Intersection
          (uTUI.Cell_Buffers.Dirty_Bounds (Cells), Area);
      Self.Row       := Self.Bounds.Top;
      Self.Column    := Self.Bounds.Left;
      Self.Style     := (others => <>);
      Self.Needs_SGR := True;
      Self.Needs_CUP := True;
   end Configure;

   ------------
   -- Encode --
   ------------

   procedure Encode
     (Item    : uTUI.Code_Point;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out Natural_32;
      Success : in out Boolean)
   is
      Backup : constant Natural_32 := Last;
      Code   : constant Unsigned_32 := Unsigned_32 (Item);

   begin
      if not Success then
         return;
      end if;

      if Code in 16#D800# .. 16#DFFF# then
         raise Constraint_Error with "Surrogate is not a Unicode scalar value";

      elsif Code <= 16#7F# then
         Append (uTUI.Code_Unit (Code), Encoded, Last, Success);

      elsif Code <= 16#7FF# then
         Append (uTUI.Code_Unit (16#C0# + Code / 64), Encoded, Last, Success);
         Append
           (uTUI.Code_Unit (16#80# + Code mod 64), Encoded, Last, Success);

      elsif Code <= 16#FFFF# then
         Append
           (uTUI.Code_Unit (16#E0# + Code / 4096), Encoded, Last, Success);
         Append
           (uTUI.Code_Unit (16#80# + Code / 64 mod 64),
            Encoded,
            Last,
            Success);
         Append
           (uTUI.Code_Unit (16#80# + Code mod 64), Encoded, Last, Success);

      else
         Append
           (uTUI.Code_Unit (16#F0# + Code / 262_144), Encoded, Last, Success);
         Append
           (uTUI.Code_Unit (16#80# + Code / 4096 mod 64),
            Encoded,
            Last,
            Success);
         Append
           (uTUI.Code_Unit (16#80# + Code / 64 mod 64),
            Encoded,
            Last,
            Success);
         Append
           (uTUI.Code_Unit (16#80# + Code mod 64), Encoded, Last, Success);
      end if;

      if not Success then
         Last := Backup;
      end if;
   end Encode;

   ------------
   -- Encode --
   ------------

   procedure Encode
     (Item    : uTUI.Natural_32;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out Natural_32;
      Success : in out Boolean)
   is
      Aux : constant Unsigned_32 := Unsigned_32 (Item);

   begin
      if not Success then
         return;
      end if;

      if Aux > 9_999 then
         raise Program_Error with "Value too large for encoding";

      elsif Aux >= 1_000 then
         Append
           (uTUI.Code_Unit (16#30# + (Aux / 1_000 mod 10)),
            Encoded,
            Last,
            Success);
         Append
           (uTUI.Code_Unit (16#30# + (Aux / 100 mod 10)),
            Encoded,
            Last,
            Success);
         Append
           (uTUI.Code_Unit (16#30# + (Aux / 10 mod 10)),
            Encoded,
            Last,
            Success);
         Append
           (uTUI.Code_Unit (16#30# + (Aux mod 10)), Encoded, Last, Success);

      elsif Aux >= 100 then
         Append
           (uTUI.Code_Unit (16#30# + (Aux / 100 mod 10)),
            Encoded,
            Last,
            Success);
         Append
           (uTUI.Code_Unit (16#30# + (Aux / 10 mod 10)),
            Encoded,
            Last,
            Success);
         Append
           (uTUI.Code_Unit (16#30# + (Aux mod 10)), Encoded, Last, Success);

      elsif Aux >= 10 then
         Append
           (uTUI.Code_Unit (16#30# + (Aux / 10 mod 10)),
            Encoded,
            Last,
            Success);
         Append
           (uTUI.Code_Unit (16#30# + (Aux mod 10)), Encoded, Last, Success);

      else
         Append
           (uTUI.Code_Unit (16#30# + (Aux mod 10)), Encoded, Last, Success);
      end if;
   end Encode;

   --------------------------------------------
   -- Encode_CSI_Control_Sequence_Introducer --
   --------------------------------------------

   procedure Encode_CSI_Control_Sequence_Introducer
     (Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out Natural_32;
      Success : in out Boolean) is
   begin
      Append (ESCAPE, Encoded, Last, Success);
      Append (LEFT_SQUARE_BRACKET_0511, Encoded, Last, Success);
   end Encode_CSI_Control_Sequence_Introducer;

   --------------------------------
   -- Encode_CUP_Cursor_Position --
   --------------------------------

   procedure Encode_CUP_Cursor_Position
     (Position : uTUI.Points.Point;
      Encoded  : in out uTUI.Code_Unit_Array;
      Last     : in out Natural_32;
      Success  : in out Boolean)
   is
      Backup : constant Natural_32 := Last;

   begin
      if not Success then
         return;
      end if;

      Encode_CSI_Control_Sequence_Introducer (Encoded, Last, Success);
      Encode (Natural_32 (Position.Row) + 1, Encoded, Last, Success);
      Append (SEMICOLON_0311, Encoded, Last, Success);
      Encode (Natural_32 (Position.Column) + 1, Encoded, Last, Success);
      Append (LATIN_CAPITAL_LETTER_H_0408, Encoded, Last, Success);

      if not Success then
         Last := Backup;
      end if;
   end Encode_CUP_Cursor_Position;

   ---------------------------------
   -- Encode_DA_Device_Attributes --
   ---------------------------------

   procedure Encode_DA_Device_Attributes
     (Encoded  : in out uTUI.Code_Unit_Array;
      Last     : in out uTUI.Natural_32;
      Success  : in out Boolean)
   is
      Backup : constant Natural_32 := Last;

   begin
      if not Success then
         return;
      end if;

      Encode_CSI_Control_Sequence_Introducer (Encoded, Last, Success);
      Append (LATIN_SMALL_LETTER_C_0603, Encoded, Last, Success);

      if not Success then
         Last := Backup;
      end if;
   end Encode_DA_Device_Attributes;
   -------------------------------------
   -- Encode_DSR_Device_Status_Report --
   -------------------------------------

   procedure Encode_DSR_Device_Status_Report
     (Code    : uTUI.Natural_32;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out uTUI.Natural_32;
      Success : in out Boolean)
   is
      Backup : constant Natural_32 := Last;

   begin
      if not Success then
         return;
      end if;

      Encode_CSI_Control_Sequence_Introducer (Encoded, Last, Success);
      Encode (Code, Encoded, Last, Success);
      Append (LATIN_SMALL_LETTER_N_0614, Encoded, Last, Success);

      if not Success then
         Last := Backup;
      end if;
   end Encode_DSR_Device_Status_Report;

   ------------
   -- Encode --
   ------------

   procedure Encode
     (Self    : in out Output_Encoder;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out uTUI.Natural_32;
      Success : in out Boolean)
   is
      use type uTUI.Cell_Buffers.Cell_State;

      Backup : Natural_32;
      Cell   : uTUI.Cell_Buffers.Cell;

   begin
      if not Success then
         return;

      elsif Is_Complete (Self) then
         Success := False;

         return;
      end if;

      while Self.Row < Self.Bounds.Bottom loop
         if Self.Column >= Self.Bounds.Right then
            Self.Row       := @ + 1;
            Self.Column    := Self.Bounds.Left;
            Self.Needs_CUP := True;

         else
            Cell :=
              uTUI.Cell_Buffers.Get (Self.Cells.all, (Self.Row, Self.Column));

            case Cell.Kind is
               when uTUI.Cell_Buffers.Empty | uTUI.Cell_Buffers.Trailing =>
                  --  Skip untouched cells and wide halves whose leading
                  --  cell lies outside the output area. Defer CUP and SGR
                  --  until there is a character to output.

                  Self.Needs_CUP := True;
                  Self.Column    := @ + 1;

               when uTUI.Cell_Buffers.Narrow | uTUI.Cell_Buffers.Leading =>
                  Backup := Last;

                  if Self.Needs_SGR then
                     --  At the beginning of the encoded output, encode the
                     --  full style.

                     uTUI.Implementation.ANSI_Output_Encoders.Styles.Encode
                       (Cell.Style, Encoded, Last, Success);

                  else
                     --  Otherwise, encode the difference from the current
                     --  style.

                     uTUI.Implementation.ANSI_Output_Encoders.Styles.Encode
                       (Self.Style, Cell.Style, Encoded, Last, Success);
                  end if;

                  if Self.Needs_CUP then
                     Encode_CUP_Cursor_Position
                       ((Self.Row, Self.Column), Encoded, Last, Success);
                  end if;

                  if Cell.Code in uTUI.Cell_Buffers.Box_Drawing_Edge_Set then
                     --  Handle box drawing edges specially if needed.

                     Encode
                       (uTUI.Implementation.Line_Drawing.Character_Of
                          (uTUI.Implementation.Line_Drawing.To_Edge_Set
                             (Cell.Code)),
                        Encoded,
                        Last,
                        Success);

                  else
                     Encode (Cell.Code, Encoded, Last, Success);
                  end if;

                  if not Success then
                     --  Retry this entire cell in the next chunk. Neither
                     --  cursor nor style state may reflect discarded bytes.

                     Last := Backup;

                     return;
                  end if;

                  Self.Style     := Cell.Style;
                  Self.Needs_CUP := False;
                  Self.Needs_SGR := False;
                  Self.Column :=
                    (if Cell.Kind = uTUI.Cell_Buffers.Leading
                     then @ + 2 else @ + 1);
            end case;
         end if;
      end loop;

      Self.Bounds := (others => <>);
   end Encode;

end uTUI.Implementation.ANSI_Output_Encoders;
