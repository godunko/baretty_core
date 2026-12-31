--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  Definitions of base types and operations on them.
--
--  Types to represent coordinates and displacements in a 2D grid (row/column)
--  have only meaningful arithmetic operations.
--
--  Modern MCUs (ARM/RISC-V/Xtensa) supports 32-bit arithmetic operations only,
--  so `Integer_32` is used as the base type for all arithmetic operations.

with A0B.Types.Enumerable;

package uTUI
  with Pure, No_Elaboration_Code_All
is

   subtype Integer_32 is A0B.Types.Integer_32; use type Integer_32;
   subtype Natural_32 is Integer_32 range 0 .. Integer_32'Last;
   subtype Positive_32 is Natural_32 range 1 .. Natural_32'Last;

   pragma Warnings
     (Off,
      "use clause for type ""Unsigned_32"" defined at line * has no effect");
   subtype Unsigned_32 is A0B.Types.Unsigned_32; use type Unsigned_32;

   type Row_Coordinate is new Integer_32;
   type Row_Displacement is new Integer_32;
   subtype Row_Extent is Row_Displacement range 0 .. Row_Displacement'Last;

   type Column_Coordinate is new Integer_32;
   type Column_Displacement is new Integer_32;
   subtype Column_Extent is Column_Displacement
     range 0 .. Column_Displacement'Last;

   overriding function "+"
     (Right : Row_Coordinate) return Row_Coordinate is abstract;
   overriding function "-"
     (Right : Row_Coordinate) return Row_Coordinate is abstract;
   overriding function "+"
     (Left  : Row_Coordinate;
      Right : Row_Coordinate) return Row_Coordinate is abstract;
   overriding function "-"
     (Left  : Row_Coordinate;
      Right : Row_Coordinate) return Row_Coordinate is abstract;
   overriding function "*"
     (Left  : Row_Coordinate;
      Right : Row_Coordinate) return Row_Coordinate is abstract;
   overriding function "/"
     (Left  : Row_Coordinate;
      Right : Row_Coordinate) return Row_Coordinate is abstract;
   overriding function "**"
     (Left  : Row_Coordinate;
      Right : Natural) return Row_Coordinate is abstract;
   overriding function "mod"
     (Left  : Row_Coordinate;
      Right : Row_Coordinate) return Row_Coordinate is abstract;
   overriding function "rem"
     (Left  : Row_Coordinate;
      Right : Row_Coordinate) return Row_Coordinate is abstract;

   overriding function "+"
     (Right : Row_Displacement) return Row_Displacement is abstract;
   overriding function "-"
     (Right : Row_Displacement) return Row_Displacement is abstract;
   overriding function "+"
     (Left  : Row_Displacement;
      Right : Row_Displacement) return Row_Displacement is abstract;
   overriding function "-"
     (Left  : Row_Displacement;
      Right : Row_Displacement) return Row_Displacement is abstract;
   overriding function "*"
     (Left  : Row_Displacement;
      Right : Row_Displacement) return Row_Displacement is abstract;
   overriding function "/"
     (Left  : Row_Displacement;
      Right : Row_Displacement) return Row_Displacement is abstract;
   overriding function "**"
     (Left  : Row_Displacement;
      Right : Natural) return Row_Displacement is abstract;
   overriding function "mod"
     (Left  : Row_Displacement;
      Right : Row_Displacement) return Row_Displacement is abstract;
   overriding function "rem"
     (Left  : Row_Displacement;
      Right : Row_Displacement) return Row_Displacement is abstract;

   overriding function "+"
     (Right : Column_Coordinate) return Column_Coordinate is abstract;
   overriding function "-"
     (Right : Column_Coordinate) return Column_Coordinate is abstract;
   overriding function "+"
     (Left  : Column_Coordinate;
      Right : Column_Coordinate) return Column_Coordinate is abstract;
   overriding function "-"
     (Left  : Column_Coordinate;
      Right : Column_Coordinate) return Column_Coordinate is abstract;
   overriding function "*"
     (Left  : Column_Coordinate;
      Right : Column_Coordinate) return Column_Coordinate is abstract;
   overriding function "/"
     (Left  : Column_Coordinate;
      Right : Column_Coordinate) return Column_Coordinate is abstract;
   overriding function "**"
     (Left  : Column_Coordinate;
      Right : Natural) return Column_Coordinate is abstract;
   overriding function "mod"
     (Left  : Column_Coordinate;
      Right : Column_Coordinate) return Column_Coordinate is abstract;
   overriding function "rem"
     (Left  : Column_Coordinate;
      Right : Column_Coordinate) return Column_Coordinate is abstract;

   overriding function "+"
     (Right : Column_Displacement) return Column_Displacement is abstract;
   overriding function "-"
     (Right : Column_Displacement) return Column_Displacement;
   overriding function "+"
     (Left  : Column_Displacement;
      Right : Column_Displacement) return Column_Displacement is abstract;
   overriding function "-"
     (Left  : Column_Displacement;
      Right : Column_Displacement) return Column_Displacement;
   overriding function "*"
     (Left  : Column_Displacement;
      Right : Column_Displacement) return Column_Displacement is abstract;
   overriding function "/"
     (Left  : Column_Displacement;
      Right : Column_Displacement) return Column_Displacement is abstract;
   overriding function "**"
     (Left  : Column_Displacement;
      Right : Natural) return Column_Displacement is abstract;
   overriding function "mod"
     (Left  : Column_Displacement;
      Right : Column_Displacement) return Column_Displacement is abstract;
   overriding function "rem"
     (Left  : Column_Displacement;
      Right : Column_Displacement) return Column_Displacement is abstract;

   function "+"
     (Left  : Row_Coordinate;
      Right : Row_Displacement) return Row_Coordinate;
   function "-"
     (Left  : Row_Coordinate;
      Right : Row_Coordinate) return Row_Displacement;
   function "-"
     (Left  : Row_Coordinate;
      Right : Row_Displacement) return Row_Coordinate;

   --  function "*"
   --    (Left  : Row_Displacement;
   --     Right : Integer_32) return Row_Displacement;

   function "+"
     (Left  : Column_Coordinate;
      Right : Column_Displacement) return Column_Coordinate;
   function "-"
     (Left  : Column_Coordinate;
      Right : Column_Coordinate) return Column_Displacement;
   function "-"
     (Left  : Column_Coordinate;
      Right : Column_Displacement) return Column_Coordinate;

   Code_Point_First : constant := 16#00_0000#;
   Code_Point_Last  : constant := 16#10_FFFF#;
   Surrogate_First  : constant := 16#D800#;
   Surrogate_Last   : constant := 16#DFFF#;

   type Code_Point is
     new A0B.Types.Enumerable.Enumerable_21
          range Code_Point_First .. Code_Point_Last
   with
     Static_Predicate => Code_Point not in Surrogate_First .. Surrogate_Last;
   --  Valid Unicode code points: surrogate halves (16#D800# .. 16#DFFF#)
   --  and any code points beyond 16#10_FFFF# are not valid.
   --
   --  Convention: `Code_Point'Base` (and specifically `Code_Point'Base'Last`)
   --  is used as the sentinel value for invalid or missing code points.
   --  Values above 16#10_FFFF# represent special keys in event handling.

   type Code_Point_Array is array (Positive_32 range <>) of Code_Point;

   type Code_Point_Width is
     (Non_Printable, Invisible, Narrow, Ambiguous, Wide);
   --  @enum Non_Printable  Controls, separators, and invalid scalar values
   --  @enum Invisible      Zero column advance, including combining marks
   --  @enum Narrow         One terminal column
   --  @enum Ambiguous      One or two columns, depending on terminal settings
   --  @enum Wide           Two terminal columns

   type Code_Unit is new A0B.Types.Enumerable.Enumerable_8;

   type Code_Unit_Array is array (Positive_32 range <>) of Code_Unit;

   SPACE        : constant Code_Point := 16#0020#;  --  ' '
   PLUS_SIGN    : constant Code_Point := 16#002B#;  --  '+'
   HYPHEN_MINUS : constant Code_Point := 16#002D#;  --  '-'
   DIGIT_ZERO   : constant Code_Point := 16#0030#;  --  '0'
   DIGIT_ONE    : constant Code_Point := 16#0031#;  --  '1'
   DIGIT_TWO    : constant Code_Point := 16#0032#;  --  '2'
   DIGIT_THREE  : constant Code_Point := 16#0033#;  --  '3'
   DIGIT_FOUR   : constant Code_Point := 16#0034#;  --  '4'
   DIGIT_FIVE   : constant Code_Point := 16#0035#;  --  '5'
   DIGIT_SIX    : constant Code_Point := 16#0036#;  --  '6'
   DIGIT_SEVEN  : constant Code_Point := 16#0037#;  --  '7'
   DIGIT_EIGHT  : constant Code_Point := 16#0038#;  --  '8'
   DIGIT_NINE   : constant Code_Point := 16#0039#;  --  '9'
   MINUS_SIGN   : constant Code_Point := 16#2212#;  --  '−'
   LIGHT_SHADE  : constant Code_Point := 16#2591#;  --  '░'
   SQUARE_MA    : constant Code_Point := 16#3383#;  --  '㎃'
   SQUARE_MV    : constant Code_Point := 16#33B7#;  --  '㎷'

private

   function "+"
     (Left  : Column_Coordinate;
      Right : Column_Displacement) return Column_Coordinate
   is (Column_Coordinate (Integer_32 (Left) + Integer_32 (Right)));

   function "+"
     (Left  : Row_Coordinate;
      Right : Row_Displacement) return Row_Coordinate
   is (Row_Coordinate (Integer_32 (Left) + Integer_32 (Right)));

   overriding function "-"
     (Right : Column_Displacement) return Column_Displacement
   is (Column_Displacement (-Integer_32 (Right)));

   function "-"
     (Left  : Column_Coordinate;
      Right : Column_Coordinate) return Column_Displacement
   is (Column_Displacement (Integer_32 (Left) - Integer_32 (Right)));

   function "-"
     (Left  : Column_Coordinate;
      Right : Column_Displacement) return Column_Coordinate
   is (Column_Coordinate (Integer_32 (Left) - Integer_32 (Right)));

   overriding function "-"
     (Left  : Column_Displacement;
      Right : Column_Displacement) return Column_Displacement
   is (Column_Displacement (Integer_32 (Left) - Integer_32 (Right)));

   function "-"
     (Left  : Row_Coordinate;
      Right : Row_Coordinate) return Row_Displacement
   is (Row_Displacement (Integer_32 (Left) - Integer_32 (Right)));

   function "-"
     (Left  : Row_Coordinate;
      Right : Row_Displacement) return Row_Coordinate
   is (Row_Coordinate (Integer_32 (Left) - Integer_32 (Right)));

   --  function "*"
   --    (Left  : Row_Displacement;
   --     Right : Integer_32) return Row_Displacement
   --  is (Row_Displacement (Integer_32 (Left) * Right));

end uTUI;
