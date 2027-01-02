--
--  Copyright (C) 2027, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

separate (uTUI.Application)
package body Output_Sinks is

   use type Output_Sources.Output_Source_Access;

   ------------------
   -- Query_Output --
   ------------------

   function Query_Output
     (Self     : in out Output_Manager;
      Finished : Boolean) return Boolean
   is
      Last : uTUI.Natural_32 := Self.Buffer'First - 1;

   begin
      if Finished then
         pragma Assert (Self.Source /= null and Self.Active);

         Self.Active := False;
         Output_Sources.Transfer_Completed (Self.Source.all);

         if Self.Last then
            Output_Sources.Output_Completed (Self.Source.all);
            Self.Source := null;
         end if;
      end if;

      if Self.Source = null then
         return False;
      end if;

      if Self.Active then
         return True;
      end if;

      Output_Sources.Encode
        (Self.Source.all, Self.Buffer.all, Last, Self.Last);

      if Last >= Self.Buffer'First then
         Self.Active := True;
         uTUI.Terminal.IO.Output
           (Self.Buffer.all, Last, On_Terminal_Output_Callbacks.Create);

      else
         Output_Sources.Output_Completed (Self.Source.all);
         Self.Source := null;
      end if;

      return Self.Source /= null;
   end Query_Output;

   -------------
   -- Service --
   -------------

   procedure Service
     (Self   : in out Output_Manager;
      Source : not null Output_Sources.Output_Source_Access) is
   begin
      pragma Assert (Self.Source = null and not Self.Active);

      Self.Source := Source;
      Self.Last   := False;
   end Service;

end Output_Sinks;
