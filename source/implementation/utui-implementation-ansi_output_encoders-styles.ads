--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  Encode cell styles into ANSI escape sequences (SELECT GRAPHICS RENDITION)
--
--  The buffer is updated with the ANSI escape sequences. The `Last` parameter
--  indicates the index of the last element in the buffer in both input and
--  output.

pragma Restrictions (No_Elaboration_Code);

with uTUI.Styles;

private package uTUI.Implementation.ANSI_Output_Encoders.Styles
  with Pure
is

   procedure Encode
     (Style   : uTUI.Styles.Cell_Style;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out Natural_32;
      Success : in out Boolean);
   --  Encode a single cell style into ANSI escape sequences. It resets the
   --  style to the default state before applying the specified cell style.

   procedure Encode
     (Active  : uTUI.Styles.Cell_Style;
      Style   : uTUI.Styles.Cell_Style;
      Encoded : in out uTUI.Code_Unit_Array;
      Last    : in out Natural_32;
      Success : in out Boolean);
   --  Encode the difference between the active and target cell styles into
   --  ANSI escape sequences.

end uTUI.Implementation.ANSI_Output_Encoders.Styles;