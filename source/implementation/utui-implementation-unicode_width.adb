--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Restrictions (No_Elaboration_Code);

with uTUI.Implementation.Unicode_Width.Tables;

package body uTUI.Implementation.Unicode_Width is

   function Is_In
     (Table     : BMP_Range_Array;
      Character : BMP_Code_Point) return Boolean;

   function Is_In
     (Table     : Non_BMP_Range_Array;
      Character : uTUI.Code_Point'Base) return Boolean;

   -----------
   -- Is_In --
   -----------

   function Is_In
     (Table     : BMP_Range_Array;
      Character : BMP_Code_Point) return Boolean
   is
      Low    : Positive_32 := Table'First;
      High   : Positive_32 := Table'Last;
      Middle : Positive_32;

   begin
      while Low <= High loop
         Middle := Low + (High - Low) / 2;

         if Character < Table (Middle).First then
            exit when Middle = Table'First;
            High := Middle - 1;

         elsif Character > Table (Middle).Last then
            Low := Middle + 1;

         else
            return True;
         end if;
      end loop;

      return False;
   end Is_In;

   -----------
   -- Is_In --
   -----------

   function Is_In
     (Table     : Non_BMP_Range_Array;
      Character : uTUI.Code_Point'Base) return Boolean
   is
      Low    : Positive_32 := Table'First;
      High   : Positive_32 := Table'Last;
      Middle : Positive_32;

   begin
      while Low <= High loop
         Middle := Low + (High - Low) / 2;

         if Character < Table (Middle).First then
            exit when Middle = Table'First;
            High := Middle - 1;

         elsif Character > Table (Middle).Last then
            Low := Middle + 1;

         else
            return True;
         end if;
      end loop;

      return False;
   end Is_In;

   --------------------
   -- Terminal_Width --
   --------------------

   function Terminal_Width
     (Character : uTUI.Code_Point'Base) return uTUI.Code_Point_Width is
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

      if Character in 16#0000# .. 16#FFFF# then
         if Is_In
              (uTUI.Implementation.Unicode_Width.Tables.Invisible_BMP,
               Character)
         then
            return Invisible;

         elsif Is_In
                 (uTUI.Implementation.Unicode_Width.Tables.Wide_BMP, Character)
         then
            return Wide;

         elsif Is_In
                 (uTUI.Implementation.Unicode_Width.Tables.Ambiguous_BMP,
                  Character)
         then
            return Ambiguous;

         else
            return Narrow;
         end if;

      else
         if Is_In
              (uTUI.Implementation.Unicode_Width.Tables.Invisible_Non_BMP,
               Character)
         then
            return Invisible;

         elsif Is_In
                 (uTUI.Implementation.Unicode_Width.Tables.Wide_Non_BMP,
                  Character)
         then
            return Wide;

         elsif Is_In
                 (uTUI.Implementation.Unicode_Width.Tables.Ambiguous_Non_BMP,
                  Character)
         then
            return Ambiguous;

         else
            return Narrow;
         end if;
      end if;
   end Terminal_Width;

end uTUI.Implementation.Unicode_Width;
