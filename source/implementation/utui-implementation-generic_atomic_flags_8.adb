--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with Ada.Unchecked_Conversion;

package body uTUI.Implementation.Generic_Atomic_Flags_8 is

   generic
      type Atomic_Type is mod <>;
   function Atomic_Exchange
     (Ptr   : System.Address;
      Value : Atomic_Type;
      Model : System.Atomic_Primitives.Mem_Model :=
        System.Atomic_Primitives.Seq_Cst) return Atomic_Type;
   pragma Import (Intrinsic, Atomic_Exchange, "__atomic_exchange_n");

   generic
      type Atomic_Type is mod <>;
   function Atomic_Or_Fetch
     (Ptr   : System.Address;
      Value : Atomic_Type;
      Model : System.Atomic_Primitives.Mem_Model :=
        System.Atomic_Primitives.Seq_Cst) return Atomic_Type;
   pragma Import (Intrinsic, Atomic_Or_Fetch, "__atomic_or_fetch");

   generic
      type Atomic_Type is mod <>;
   function Atomic_And_Fetch
     (Ptr   : System.Address;
      Value : Atomic_Type;
      Model : System.Atomic_Primitives.Mem_Model :=
        System.Atomic_Primitives.Seq_Cst) return Atomic_Type;
   pragma Import (Intrinsic, Atomic_And_Fetch, "__atomic_and_fetch");

   function Atomic_Exchange_8 is new
     Atomic_Exchange (System.Atomic_Primitives.uint8);

   function Atomic_Or_Fetch_8 is new
     Atomic_Or_Fetch (System.Atomic_Primitives.uint8);

   function Atomic_And_Fetch_8 is new
     Atomic_And_Fetch (System.Atomic_Primitives.uint8);

   function As_Flags is new
     Ada.Unchecked_Conversion (System.Atomic_Primitives.uint8, Flag_Set_Type);

   ---------
   -- Get --
   ---------

   function Get (Set : aliased Flags; Flag : Flag_Type) return Boolean is
   begin
      return Get (Set) (Flag);
   end Get;

   ---------
   -- Get --
   ---------

   function Get (Set : aliased Flags) return Flag_Set_Type is
   begin
      return As_Flags (System.Atomic_Primitives.Atomic_Load_8 (Set'Address));
   end Get;

   ---------
   -- Set --
   ---------

   procedure Set
     (Set : aliased in out Flags; Flag : Flag_Type; Value : Boolean)
   is
      use type System.Atomic_Primitives.uint8;

      Mask  : constant System.Atomic_Primitives.uint8 :=
        2 ** Flag_Type'Pos (Flag);
      Dummy : System.Atomic_Primitives.uint8 with Unreferenced;

   begin
      if Value then
         Dummy := Atomic_Or_Fetch_8 (Set'Address, Mask);

      else
         Dummy := Atomic_And_Fetch_8 (Set'Address, not Mask);
      end if;
   end Set;

   ----------
   -- Take --
   ----------

   function Take (Set : aliased in out Flags) return Flag_Set_Type is
   begin
      return As_Flags (Atomic_Exchange_8 (Set'Address, 0));
   end Take;

end uTUI.Implementation.Generic_Atomic_Flags_8;