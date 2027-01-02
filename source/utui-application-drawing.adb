--
--  Copyright (C) 2026-2027, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Ada_2022;

with uTUI.Rectangles;

separate (uTUI.Application)
package body Drawing is

   ------------
   -- Encode --
   ------------

   overriding procedure Encode
     (Self      : in out Drawing_Manager;
      Encoded   : in out uTUI.Code_Unit_Array;
      Last      : in out uTUI.Natural_32;
      Completed : out Boolean)
   is
      Area    : uTUI.Rectangles.Rectangle;
      Success : Boolean := True;

   begin
      Completed := False;

      loop
         if uTUI.Implementation.ANSI_Output_Encoders.Is_Complete
           (Self.Encoder)
         then
            if not uTUI.Implementation.Render_Planners.Next
              (Self.Planner, Area)
            then
               Completed := True;

               return;
            end if;

            Self.Cell_Buffer.all.Clear;
            Shell.Draw (Self.Canvas);
            uTUI.Implementation.ANSI_Output_Encoders.Configure
              (Self.Encoder, Self.Cell_Buffer.all, Area);
         end if;

         if not uTUI.Implementation.ANSI_Output_Encoders.Is_Complete
           (Self.Encoder)
         then
            uTUI.Implementation.ANSI_Output_Encoders.Encode
              (Self.Encoder, Encoded, Last, Success);

            if Last in Encoded'Range or not Success then
               return;
            end if;
         end if;
      end loop;
   end Encode;

   ------------------
   -- Query_Output --
   ------------------

   overriding function Query_Output
     (Self : in out Drawing_Manager) return Boolean
   is
      Viewport : uTUI.Rectangles.Rectangle;
      Bounds   : uTUI.Rectangles.Rectangle;

   begin
      Shell.Query_Draw (Viewport, Bounds);

      if uTUI.Rectangles.Is_Empty (Bounds) then
         return False;
      end if;

      --  Include neighbouring columns so wide characters crossing the redraw
      --  bounds can be rendered completely.
      --
      --  The encoder skips the trailing half of a wide character in the first
      --  column of the output area and renders a wide character whose leading
      --  half is in the last column.

      Bounds.Left := (if Bounds.Left > Viewport.Left then @ - 1 else @);
      Bounds.Right := (if Bounds.Right < Viewport.Right then @ + 1 else @);

      uTUI.Implementation.Render_Planners.Initialize
        (Self     => Self.Planner,
         Cells    => Self.Cell_Buffer.all,
         Canvas   => Self.Canvas,
         Viewport => Viewport,
         Target   => Bounds);

      return True;
   end Query_Output;

end Drawing;
