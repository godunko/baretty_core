--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Ada_2022;

package body uTUI.Canvases is

   use type uTUI.Styles.Boolean_Optional;
   use type uTUI.Styles.Underline_Optional;
   use type uTUI.Styles.Blink_Optional;
   use type uTUI.Styles.Color_Optional;

   procedure Blend_Attributes
     (Target : in out uTUI.Styles.Cell_Style;
      Style  : uTUI.Styles.Style);
   --  Blend attributes of the given style into the target cell style,
   --  overriding inherited attributes of the target cell style.
   --
   --  Doesn't touch the code point and wide character flags of the target
   --  cell style.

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
      Clipped  : constant uTUI.Rectangles.Rectangle :=
        uTUI.Rectangles.Intersection
          (uTUI.Rectangles.Translation (Area, Self.Translation),
           Self.Effective_Area);
      Position : uTUI.Points.Point;
      Cell     : uTUI.Cell_Buffers.Cell;

   begin
      if uTUI.Rectangles.Is_Empty (Clipped) then
         return;
      end if;

      for Row in Clipped.Top .. Clipped.Bottom - 1 loop
         for Column in Clipped.Left .. Clipped.Right - 1 loop
            Position := (Row, Column);
            Cell     := uTUI.Cell_Buffers.Get (Self.Buffer.all, Position);
            Blend_Attributes (Cell.Style, Style);

            if Style.Fill in Code_Point then
               --  XXX Fill by non-narrow characters is not handled !!!

               Cell.Code              := Style.Fill;
               Cell.Wide_Start        := False;
               Cell.Wide_Continuation := False;
            end if;

            uTUI.Cell_Buffers.Set (Self.Buffer.all, Position, Cell);
         end loop;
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
      use type uTUI.Points.Point;

      Cell : uTUI.Cell_Buffers.Cell;

   begin
      if uTUI.Rectangles.Contains
        (Self.Effective_Area, Self.Text_Position)
      then
         Cell := uTUI.Cell_Buffers.Get (Self.Buffer.all, Self.Text_Position);
         Blend_Attributes (Cell.Style, Self.Text_Style);

         --  XXX Set of non-narrow characters is not handled !!!

         Cell.Code              := Character;
         Cell.Wide_Start        := False;
         Cell.Wide_Continuation := False;
         uTUI.Cell_Buffers.Set (Self.Buffer.all, Self.Text_Position, Cell);
      end if;

      Self.Text_Position := @ + (0, 1);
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
