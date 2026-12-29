--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  Atomic flags implementation for 8-bit flag sets

pragma Ada_2022;

pragma Warnings
  (Off, """System.Atomic_Primitives"" is an internal GNAT unit");
private with System.Atomic_Primitives;

generic
   type Flag_Type is (<>);
   type Flag_Set_Type is array (Flag_Type) of Boolean;

package uTUI.Implementation.Generic_Atomic_Flags_8 is

   type Flags is limited private;

   pragma Compile_Time_Error
    (Flag_Set_Type'Object_Size /= 8, "Flag_Set must be 8 bits in size");

   function Get (Set : aliased Flags; Flag : Flag_Type) return Boolean;
   --  Returns the value of the specified flag within the given set.

   function Get (Set : aliased Flags) return Flag_Set_Type;
   --  Returns the values of all flags within the given set.

   function Take (Set : aliased in out Flags) return Flag_Set_Type;
   --  Returns the values of all flags within the given set and clears the set.

   procedure Set
     (Set   : aliased in out Flags;
      Flag  : Flag_Type;
      Value : Boolean);
   --  Sets the specified flag within the given set to the provided value.

private

   type Flags is new System.Atomic_Primitives.uint8 with Default_Value => 0;

end uTUI.Implementation.Generic_Atomic_Flags_8;