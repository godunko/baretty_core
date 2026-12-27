--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Ada_2022;

with uTUI.Implementation.Unicode_Width;

package body uTUI.Canvases is

   use type uTUI.Styles.Boolean_Optional;
   use type uTUI.Styles.Underline_Optional;
   use type uTUI.Styles.Blink_Optional;
   use type uTUI.Styles.Color_Optional;

   Replacement : constant uTUI.Code_Point := SPACE;
   --  Replacement character to clear broken cell containing a wide character.

   procedure Blend_Attributes
     (Target : in out uTUI.Styles.Cell_Style;
      Style  : uTUI.Styles.Style);
   --  Apply non-inherited attributes of the style to the target cell.

   procedure Draw_Narrow
     (Self      : in out Canvas;
      Position  : uTUI.Points.Point;
      Style     : uTUI.Styles.Style;
      Character : uTUI.Code_Point)
   with Pre => uTUI.Rectangles.Contains (Self.Write_Area, Position);
   --  Draw a narrow character inside the write area.

   procedure Draw_Wide
     (Self      : in out Canvas;
      Row       : Row_Coordinate;
      Leading   : Column_Coordinate;
      Trailing  : Column_Coordinate;
      Style     : uTUI.Styles.Style;
      Character : uTUI.Code_Point)
   with
     Pre =>
       uTUI.Rectangles.Contains
         (Self.Write_Area, uTUI.Points.Point'(Row, Leading))
       and uTUI.Rectangles.Contains
         (Self.Write_Area, uTUI.Points.Point'(Row, Trailing))
       and Trailing = Leading + 1;
   --  Draw a wide character inside the write area, when both halves are
   --  contained.

   procedure Draw_Leading
     (Self      : in out Canvas;
      Position  : uTUI.Points.Point;
      Style     : uTUI.Styles.Style;
      Character : uTUI.Code_Point)
   with
     Pre =>
       uTUI.Rectangles.Contains (Self.Write_Area, Position)
       and Position.Column + 1 = Self.Write_Area.Right;
   --  Draw the leading half of a wide character inside the write area.

   procedure Draw_Trailing
     (Self   : in out Canvas;
      Row    : Row_Coordinate;
      Column : Column_Coordinate;
      Style  : uTUI.Styles.Style)
   with
     Pre =>
       uTUI.Rectangles.Contains
         (Self.Write_Area, uTUI.Points.Point'(Row, Column))
       and Self.Write_Area.Left = Column;
   --  Draw the trailing half of a wide character inside the write area.
   --
   --  Note, the cell of the trailing half of a wide character is filled with
   --  SPACE character. See implementation of `Draw_Wide` for explanation.

   procedure Resolve_Character
     (Character : in out uTUI.Code_Point'Base;
      Width     : out Column_Extent);
   --  Apply the canvas character policy and return a width of one or two.
   --  Preserve the missing-character sentinel used for inherited filling.

   ----------------------
   -- Blend_Attributes --
   ----------------------

   procedure Blend_Attributes
     (Target : in out uTUI.Styles.Cell_Style;
      Style  : uTUI.Styles.Style) is
   begin
      if Style.Bold /= uTUI.Styles.Inherited then
         Target.Bold := Style.Bold;
      end if;

      if Style.Dim /= uTUI.Styles.Inherited then
         Target.Dim := Style.Dim;
      end if;

      if Style.Italic /= uTUI.Styles.Inherited then
         Target.Italic := Style.Italic;
      end if;

      if Style.Underline /= uTUI.Styles.Inherited then
         Target.Underline := Style.Underline;
      end if;

      if Style.Blink /= uTUI.Styles.Inherited then
         Target.Blink := Style.Blink;
      end if;

      if Style.Inverse /= uTUI.Styles.Inherited then
         Target.Inverse := Style.Inverse;
      end if;

      if Style.Hidden /= uTUI.Styles.Inherited then
         Target.Hidden := Style.Hidden;
      end if;

      if Style.Strikethrough /= uTUI.Styles.Inherited then
         Target.Strikethrough := Style.Strikethrough;
      end if;

      if Style.Foreground /= uTUI.Styles.Inherited then
         Target.Foreground := Style.Foreground;
      end if;

      if Style.Background /= uTUI.Styles.Inherited then
         Target.Background := Style.Background;
      end if;
   end Blend_Attributes;

   ---------------
   -- Configure --
   ---------------

   not overriding procedure Configure
     (Self       : in out Canvas;
      Write_Area : uTUI.Rectangles.Rectangle;
      Clip_Area  : uTUI.Rectangles.Rectangle) is
   begin
      Self.Write_Area := Write_Area;

      Self.Translation    := (0, 0);
      Self.Clip_Area      := Clip_Area;
      Self.Effective_Area :=
        uTUI.Rectangles.Intersection (Self.Write_Area, Self.Clip_Area);
   end Configure;

   ------------------
   -- Draw_Leading --
   ------------------

   procedure Draw_Leading
     (Self      : in out Canvas;
      Position  : uTUI.Points.Point;
      Style     : uTUI.Styles.Style;
      Character : uTUI.Code_Point)
   is
      Cell : uTUI.Cell_Buffers.Cell :=
        uTUI.Cell_Buffers.Get (Self.Buffer.all, Position);

   begin
      --  Locate the old character's orphan inside write area.

      if Cell.Wide_Continuation
        and then Position.Column > Self.Write_Area.Left
      then
         declare
            Orphan    : constant uTUI.Points.Point :=
              (Position.Row, Position.Column - 1);
            Sanitized : uTUI.Cell_Buffers.Cell :=
              uTUI.Cell_Buffers.Get (Self.Buffer.all, Orphan);

         begin
            pragma Assert (Sanitized.Wide_Start);

            --  Style is preserved from the original cell.

            Sanitized.Code              := Replacement;
            Sanitized.Wide_Start        := False;
            Sanitized.Wide_Continuation := False;

            uTUI.Cell_Buffers.Set (Self.Buffer.all, Orphan, Sanitized);
         end;
      end if;

      Blend_Attributes (Cell.Style, Style);

      Cell.Code              := Character;
      Cell.Wide_Start        := True;
      Cell.Wide_Continuation := False;

      uTUI.Cell_Buffers.Set (Self.Buffer.all, Position, Cell);
   end Draw_Leading;

   -----------------
   -- Draw_Narrow --
   -----------------

   procedure Draw_Narrow
     (Self      : in out Canvas;
      Position  : uTUI.Points.Point;
      Style     : uTUI.Styles.Style;
      Character : uTUI.Code_Point)
   is
      Cell   : uTUI.Cell_Buffers.Cell :=
        uTUI.Cell_Buffers.Get (Self.Buffer.all, Position);
      Orphan : uTUI.Points.Point := Position;

   begin
      --  Check for half of the wide character in the current cell.

      if Cell.Wide_Start
        and then Position.Column < Self.Write_Area.Right - 1
      then
         Orphan.Column := Position.Column + 1;

      elsif Cell.Wide_Continuation
        and then Position.Column > Self.Write_Area.Left
      then
         Orphan.Column := Position.Column - 1;
      end if;

      --  Clear the content of the orphan cell if wide character damaged.

      if Orphan.Column /= Position.Column then
         declare
            Sanitezed : uTUI.Cell_Buffers.Cell :=
              uTUI.Cell_Buffers.Get (Self.Buffer.all, Orphan);

         begin
            pragma Assert
              ((Cell.Wide_Start and Sanitezed.Wide_Continuation)
               or (Cell.Wide_Continuation and Sanitezed.Wide_Start));

            --  Preserve the orphan cell's style.

            Sanitezed.Code              := Replacement;
            Sanitezed.Wide_Start        := False;
            Sanitezed.Wide_Continuation := False;

            uTUI.Cell_Buffers.Set (Self.Buffer.all, Orphan, Sanitezed);
         end;
      end if;

      --  Apply explicitly specified attributes to the target cell.

      Blend_Attributes (Cell.Style, Style);

      Cell.Code              := Character;
      Cell.Wide_Start        := False;
      Cell.Wide_Continuation := False;

      uTUI.Cell_Buffers.Set (Self.Buffer.all, Position, Cell);
   end Draw_Narrow;

   -------------------
   -- Draw_Trailing --
   -------------------

   procedure Draw_Trailing
     (Self   : in out Canvas;
      Row    : Row_Coordinate;
      Column : Column_Coordinate;
      Style  : uTUI.Styles.Style)
   is
      Position : constant uTUI.Points.Point := (Row, Column);
      Cell     : uTUI.Cell_Buffers.Cell :=
        uTUI.Cell_Buffers.Get (Self.Buffer.all, Position);

   begin
      if Cell.Wide_Start
        and Column < Self.Write_Area.Right - 1
      then
         declare
            Orphan    : constant uTUI.Points.Point :=
              (Row, Column + 1);
            Sanitized : uTUI.Cell_Buffers.Cell :=
              uTUI.Cell_Buffers.Get (Self.Buffer.all, Orphan);

         begin
            pragma Assert (Sanitized.Wide_Continuation);

            --  Preserve the orphan cell's style.

            Sanitized.Code              := Replacement;
            Sanitized.Wide_Start        := False;
            Sanitized.Wide_Continuation := False;

            uTUI.Cell_Buffers.Set (Self.Buffer.all, Orphan, Sanitized);
         end;
      end if;

      Blend_Attributes (Cell.Style, Style);

      Cell.Code              := SPACE;
      Cell.Wide_Start        := False;
      Cell.Wide_Continuation := True;

      uTUI.Cell_Buffers.Set (Self.Buffer.all, Position, Cell);
   end Draw_Trailing;

   ---------------
   -- Draw_Wide --
   ---------------

   procedure Draw_Wide
     (Self      : in out Canvas;
      Row       : Row_Coordinate;
      Leading   : Column_Coordinate;
      Trailing  : Column_Coordinate;
      Style     : uTUI.Styles.Style;
      Character : uTUI.Code_Point)
   is
      Leading_Cell  : uTUI.Cell_Buffers.Cell :=
        uTUI.Cell_Buffers.Get (Self.Buffer.all, (Row, Leading));
      Trailing_Cell : uTUI.Cell_Buffers.Cell :=
        uTUI.Cell_Buffers.Get (Self.Buffer.all, (Row, Trailing));

   begin
      --  When the leading cell is a wide continuation, sanitize its orphan
      --  pair when accessible.

      if Leading_Cell.Wide_Continuation
        and Self.Write_Area.Left < Leading
      then
         declare
            Position  : constant uTUI.Points.Point :=
              (Row, Leading - 1);
            Sanitized : uTUI.Cell_Buffers.Cell :=
              uTUI.Cell_Buffers.Get (Self.Buffer.all, Position);

         begin
            pragma Assert (Sanitized.Wide_Start);

            Sanitized.Code              := Replacement;
            Sanitized.Wide_Start        := False;
            Sanitized.Wide_Continuation := False;

            uTUI.Cell_Buffers.Set (Self.Buffer.all, Position, Sanitized);
         end;
      end if;

      --  When the trailing cell is a wide start, sanitize its orphan pair
      --  when accessible.

      if Trailing_Cell.Wide_Start
        and then Trailing < Self.Write_Area.Right - 1
      then
         declare
            Position  : constant uTUI.Points.Point :=
              (Row, Trailing + 1);
            Sanitized : uTUI.Cell_Buffers.Cell :=
              uTUI.Cell_Buffers.Get (Self.Buffer.all, Position);

         begin
            pragma Assert (Sanitized.Wide_Continuation);

            Sanitized.Code              := Replacement;
            Sanitized.Wide_Start        := False;
            Sanitized.Wide_Continuation := False;

            uTUI.Cell_Buffers.Set (Self.Buffer.all, Position, Sanitized);
         end;
      end if;

      --  Update both cells. Character of the leading cell is set to the
      --  specified character, and the trailing cell is set to SPACE to fill
      --  trailing cell's space. Formally, content of the trailing cell is
      --  meaningless, and ideally should be filled to invalid content,
      --  however, its type doesn't allow representing invalid content.

      Blend_Attributes (Leading_Cell.Style, Style);
      Leading_Cell.Code              := Character;
      Leading_Cell.Wide_Start        := True;
      Leading_Cell.Wide_Continuation := False;
      uTUI.Cell_Buffers.Set (Self.Buffer.all, (Row, Leading), Leading_Cell);

      Blend_Attributes (Trailing_Cell.Style, Style);
      Trailing_Cell.Code              := SPACE;
      Trailing_Cell.Wide_Start        := False;
      Trailing_Cell.Wide_Continuation := True;
      uTUI.Cell_Buffers.Set (Self.Buffer.all, (Row, Trailing), Trailing_Cell);
   end Draw_Wide;

   -----------
   -- Enter --
   -----------

   not overriding procedure Enter
     (Self   : in out Canvas;
      Bounds : uTUI.Rectangles.Rectangle;
      State  : out Canvas_State)
   is
      Screen_Bounds : constant uTUI.Rectangles.Rectangle :=
        uTUI.Rectangles.Translation (Bounds, Self.Translation);

   begin
      --  Store current state

      State.Translation := Self.Translation;
      State.Clip_Area   := Self.Clip_Area;

      --  Update translation and clip area based on the new bounds

      Self.Translation := uTUI.Rectangles.Offset (Screen_Bounds);
      uTUI.Rectangles.Intersect (Self.Clip_Area, Screen_Bounds);
      Self.Effective_Area :=
        uTUI.Rectangles.Intersection (Self.Write_Area, Self.Clip_Area);
   end Enter;

   ----------
   -- Fill --
   ----------

   not overriding procedure Fill
     (Self  : in out Canvas;
      Area  : uTUI.Rectangles.Rectangle;
      Style : uTUI.Styles.Style)
   is
      Screen_Area : constant uTUI.Rectangles.Rectangle :=
        uTUI.Rectangles.Translation (Area, Self.Translation);
      Clip        : constant uTUI.Rectangles.Rectangle :=
        uTUI.Rectangles.Intersection (Screen_Area, Self.Clip_Area);
      Clipped     : constant uTUI.Rectangles.Rectangle :=
        uTUI.Rectangles.Intersection (Screen_Area, Self.Effective_Area);
      Character   : uTUI.Code_Point'Base := Style.Fill;
      Width       : Column_Extent;
      Pairs_Left  : Column_Coordinate := Clipped.Left;
      Pairs_Right : Column_Coordinate := Clipped.Right;
      Column      : Column_Coordinate;
      Cell        : uTUI.Cell_Buffers.Cell;

   begin
      if uTUI.Rectangles.Is_Empty (Clipped) then
         return;
      end if;

      if Character = Code_Point'Base'Last then
         --  Attribute overlays neither replace characters nor repair pairs.

         for Row in Clipped.Top .. Clipped.Bottom - 1 loop
            for Column in Clipped.Left .. Clipped.Right - 1 loop
               Cell := uTUI.Cell_Buffers.Get (Self.Buffer.all, (Row, Column));
               Blend_Attributes (Cell.Style, Style);
               uTUI.Cell_Buffers.Set (Self.Buffer.all, (Row, Column), Cell);
            end loop;
         end loop;

         return;
      end if;

      Resolve_Character (Character, Width);

      if Width = 1 then
         for Row in Clipped.Top .. Clipped.Bottom - 1 loop
            for Column in Clipped.Left .. Clipped.Right - 1 loop
               Draw_Narrow (Self, (Row, Column), Style, Character);
            end loop;
         end loop;

         return;
      end if;

      --  Keep wide pairs anchored at Screen_Area.Left after clipping.
      --  Compare parities to avoid overflowing a coordinate difference.

      if Integer_32 (Pairs_Left) mod 2
        /= Integer_32 (Screen_Area.Left) mod 2
      then
         Pairs_Left := @ + 1;
      end if;

      if Integer_32 (Pairs_Right) mod 2
        /= Integer_32 (Screen_Area.Left) mod 2
      then
         Pairs_Right := @ - 1;
      end if;

      for Row in Clipped.Top .. Clipped.Bottom - 1 loop
         if Pairs_Left > Clipped.Left then
            --  Only a cut by Write_Area preserves the trailing half.

            if Clipped.Left > Clip.Left then
               Draw_Trailing (Self, Row, Clipped.Left, Style);

            else
               Draw_Narrow (Self, (Row, Clipped.Left), Style, Replacement);
            end if;
         end if;

         Column := Pairs_Left;

         while Column < Pairs_Right loop
            Draw_Wide (Self, Row, Column, Column + 1, Style, Character);
            Column := @ + 2;
         end loop;

         if Pairs_Right < Clipped.Right then
            --  Only a cut by Write_Area preserves the leading half.

            if Clipped.Right < Clip.Right then
               Draw_Leading (Self, (Row, Pairs_Right), Style, Character);

            else
               Draw_Narrow (Self, (Row, Pairs_Right), Style, Replacement);
            end if;
         end if;
      end loop;
   end Fill;

   -----------
   -- Leave --
   -----------

   not overriding procedure Leave
     (Self  : in out Canvas;
      State : Canvas_State) is
   begin
      --  Restore saved parameters of the canvas

      Self.Translation := State.Translation;
      Self.Clip_Area   := State.Clip_Area;

      --  Recompute effective area based on restored parameters

      Self.Effective_Area :=
        uTUI.Rectangles.Intersection (Self.Write_Area, Self.Clip_Area);
   end Leave;

   ---------
   -- Put --
   ---------

   not overriding procedure Put
     (Self      : in out Canvas;
      Character : uTUI.Code_Point)
   is
      Code     : uTUI.Code_Point := Character;
      Width    : Column_Extent;
      Trailing : Column_Coordinate;

   begin
      Resolve_Character (Code, Width);

      --  Check drawing outside of the effective area in the vertical
      --  direction.

      if not uTUI.Rectangles.Contains
        (Self.Effective_Area, Self.Text_Position.Row)
      then
         Self.Text_Position.Column := @ + Width;

         return;
      end if;

      if Width = 1 then
         --  Process narrow character

         if uTUI.Rectangles.Contains
              (Self.Effective_Area, Self.Text_Position.Column)
         then
            Draw_Narrow (Self, Self.Text_Position, Self.Text_Style, Code);
         end if;

      else
         --  Process wide character

         pragma Assert (Width = 2);

         Trailing := Self.Text_Position.Column + 1;

         if Self.Effective_Area.Left <= Self.Text_Position.Column then
            if Trailing < Self.Effective_Area.Right then
               --  Both halves fit within the effective area.

               Draw_Wide
                 (Self,
                  Self.Text_Position.Row,
                  Self.Text_Position.Column,
                  Trailing,
                  Self.Text_Style,
                  Code);

            elsif Trailing = Self.Effective_Area.Right then
               --  Only the leading half fits within the effective area.

               if Trailing < Self.Clip_Area.Right then
                  --  Write area cuts the trailing half.

                  Draw_Leading
                    (Self, Self.Text_Position, Self.Text_Style, Code);

               else
                  --  Widget's clip area cuts the trailing half.

                  Draw_Narrow
                    (Self, Self.Text_Position, Self.Text_Style, Replacement);
               end if;
            end if;

         elsif Self.Effective_Area.Left = Trailing then
            --  Leading half does not fit within the effective area, but the
            --  trailing half might.

            if Self.Clip_Area.Left <= Self.Text_Position.Column then
               --  Write area cuts the leading half.

               Draw_Trailing
                 (Self, Self.Text_Position.Row, Trailing, Self.Text_Style);

            else
               --  Widget's clip area cuts the leading half.

               Draw_Narrow
                 (Self,
                  (Self.Text_Position.Row, Trailing),
                  Self.Text_Style,
                  Replacement);
            end if;
         end if;
      end if;

      Self.Text_Position.Column := @ + Width;
   end Put;

   ---------
   -- Put --
   ---------

   not overriding procedure Put
     (Self : in out Canvas;
      Text : uTUI.Strings.String_Literal_View) is
   begin
      for C of Text loop
         Put (Self, C);
      end loop;
   end Put;

   -----------------------
   -- Resolve_Character --
   -----------------------

   procedure Resolve_Character
     (Character : in out uTUI.Code_Point'Base;
      Width     : out Column_Extent) is
   begin
      case uTUI.Implementation.Unicode_Width.Terminal_Width (Character) is
         when Non_Printable | Invisible =>
            if Character /= Code_Point'Base'Last then
               Character := SPACE;
            end if;

            Width := 1;

         when Narrow | Ambiguous =>
            Width := 1;

         when Wide =>
            Width := 2;
      end case;
   end Resolve_Character;

   ----------------
   -- Start_Text --
   ----------------

   not overriding procedure Start_Text
     (Self     : in out Canvas;
      Position : uTUI.Points.Point;
      Style    : uTUI.Styles.Style)
   is
      use type uTUI.Points.Point;

   begin
      Self.Text_Position := Position + Self.Translation;
      Self.Text_Style    := Style;
   end Start_Text;

end uTUI.Canvases;
