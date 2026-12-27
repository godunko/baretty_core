--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Restrictions (No_Elaboration_Code);

with uTUI.Implementation.Unicode_Width.Tables;

package body uTUI.Implementation.Unicode_Width with SPARK_Mode is

   function Decode_Width (Value : Width) return uTUI.Code_Point_Width;

   ------------------
   -- Decode_Width --
   ------------------

   function Decode_Width (Value : Width) return uTUI.Code_Point_Width is
   begin
      case Value is
         when Invisible =>
            return Invisible;

         when Wide =>
            return Wide;

         when Ambiguous =>
            return Ambiguous;

         when Reserved =>
            return Narrow;
      end case;
   end Decode_Width;

   --------------------
   -- Terminal_Width --
   --------------------

   function Terminal_Width
     (Character : uTUI.Code_Point'Base) return uTUI.Code_Point_Width
   is
      Point  : constant Unsigned_32 := Unsigned_32 (Character);
      Low    : Natural_32 := Tables.Intervals'First;
      High   : Natural_32 := Tables.Intervals'Last;
      Middle : Natural_32;
      Item   : Interval_Record;

   begin
      --  Fast path for ASCII printable characters

      if Character in 16#20# .. 16#7E# then
         return Narrow;
      end if;

      --  Controls (Cc), Surrogates (Cs), Line Separator (Zl),
      --  Paragraph Separator (Zp), and invalid code points

      if Character in 16#00# .. 16#1F#
        or Character in 16#7F# .. 16#9F#
        or Character in 16#D800# .. 16#DFFF#
        or Character in 16#2028# | 16#2029#
        or Character > 16#10_FFFF#
      then
         return Non_Printable;
      end if;

      --  Only five non-narrow intervals lie above the 17-bit table.
      --  The generator checks these ranges against the Unicode data.

      if Point >= 16#2_0000# then
         if Point in 16#2_0000# .. 16#3_FFFF#
           and (Point and 16#FFFF#) <= 16#FFFD#
         then
            return Wide;

         elsif Point in 16#E_0000# .. 16#E_0FFF# then
            return Invisible;

         elsif Point >= 16#F_0000#
           and (Point and 16#FFFF#) <= 16#FFFD#
         then
            return Ambiguous;

         else
            return Narrow;
         end if;
      end if;

      --  Find the first interval whose end is at least Point, or the
      --  final interval when Point is above all interval ends.

      while Low < High loop
         pragma Loop_Invariant (Low in Tables.Intervals'Range);
         pragma Loop_Invariant (High in Tables.Intervals'Range);
         pragma Loop_Invariant (Low <= High);
         pragma Loop_Variant (Decreases => High - Low);

         Middle := Low + (High - Low) / 2;

         if Point > Tables.Intervals (Middle).Last then
            Low := Middle + 1;

         else
            High := Middle;
         end if;
      end loop;

      Item := Tables.Intervals (Low);

      --  Subtraction wraps for Point above the interval end, yielding
      --  a result greater than any stored Distance.

      if Item.Last - Point <= Item.Distance then
         return Decode_Width (Item.Width);

      else
         return Narrow;
      end if;
   end Terminal_Width;

end uTUI.Implementation.Unicode_Width;
