--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  Unicode code point classification for terminal column advance.
--  Widths describe individual code points, not grapheme clusters.

pragma Restrictions (No_Elaboration_Code);

package uTUI.Implementation.Unicode_Width
  with Pure, SPARK_Mode
is

   function Terminal_Width
     (Character : uTUI.Code_Point'Base) return uTUI.Code_Point_Width;
   --  Classify Character using Unicode and the following terminal width
   --  policy. Rules are applied in the order listed below.
   --
   --  Non_Printable:
   --    C0/C1 controls, including NUL and DEL; surrogates; line and
   --    paragraph separators; and values above U+10FFFF. These values
   --    require explicit handling before terminal output.
   --
   --  Invisible:
   --    Zero column advance for combining marks (Mn, Mc, Me), format
   --    characters (Cf), Default_Ignorable_Code_Point characters, and
   --    conjoining Hangul V/T Jamo, including assigned Extended-B Jamo.
   --    Combining marks may affect the appearance of an adjacent glyph.
   --
   --    Exceptions:
   --      SOFT HYPHEN (U+00AD) and Prepended_Concatenation_Mark characters
   --      follow the spacing rules below.
   --
   --      HANGUL CHOSEONG FILLER (U+115F) remains wide to supply the
   --      leading part of a Hangul syllable.
   --
   --  Wide:
   --    Two columns for remaining characters with East_Asian_Width=W/F
   --    or Emoji_Presentation=True. This includes standalone Regional
   --    Indicators and emoji modifiers.
   --
   --  Ambiguous:
   --    Remaining characters with East_Asian_Width=A, including
   --    private-use characters. The caller resolves their width as
   --    one or two columns according to the terminal's configuration.
   --
   --  Narrow:
   --    One column for all remaining characters.
   --
   --  Zero-width classification takes precedence over wide and
   --  ambiguous classification. Combining marks and variation selectors
   --  therefore remain zero-width in either ambiguous-width mode.
   --
   --  Leading Hangul Jamo and precomposed Hangul syllables are wide;
   --  conjoining V/T Jamo add no columns. Compatibility Jamo follow
   --  their own Unicode properties.
   --
   --  Unassigned scalar values and noncharacters are classified using
   --  the same rules; their status alone does not make them Non_Printable.
   --
   --  This function classifies individual code points. Grapheme clusters,
   --  emoji variation/ZWJ sequences, flag pairs, attached emoji modifiers,
   --  and complex script shaping require sequence-aware processing.
   --  This also applies to Hangul syllables with multiple leading Jamo.
   --  Actual terminal behavior may depend on its Unicode version and
   --  rendering mode.

private

   subtype Code_Point_Subrange is uTUI.Unsigned_32 range 0 .. 16#1FFFF#;
   subtype Code_Point_Distance is uTUI.Unsigned_32 range 0 .. 16#1FFF#;

   type Width is (Invisible, Wide, Ambiguous, Reserved) with Size => 2;
   for Width use (Invisible => 0, Wide => 1, Ambiguous => 2, Reserved => 3);

   type Interval_Record is record
      Last     : Code_Point_Subrange;
      Distance : Code_Point_Distance;
      Width    : Unicode_Width.Width;
   end record with Size => 32;
   --  Distance from the first to the last code point (length minus one).

   for Interval_Record use record
      Last     at 0 range 0 .. 16;
      Distance at 0 range 17 .. 29;
      Width    at 0 range 30 .. 31;
   end record;

   type Packed_Interval_Array is
     array (Natural_32 range <>) of Interval_Record
       with Component_Size => 32, Alignment => 4;
   --  Sorted, disjoint intervals; gaps are Narrow.

end uTUI.Implementation.Unicode_Width;
