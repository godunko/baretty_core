--
--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

pragma Ada_2022;
pragma Restrictions (No_Elaboration_Code);

with Ada.Unchecked_Conversion;

package body uTUI.Implementation.Line_Drawing
  with SPARK_Mode
is

   use all type uTUI.Canvases.Line_Weight;

   subtype Box_Drawing is uTUI.Code_Point'Base range 16#2500# .. 16#257F#;

   type Box_Drawing_Offset is range 0 .. 16#FF# with Size => 8;

   Space_Offset : constant Box_Drawing_Offset := 16#FF#;

   Edges_To_Character :
     constant array
       (uTUI.Canvases.Line_Weight,
        uTUI.Canvases.Line_Weight,
        uTUI.Canvases.Line_Weight,
        uTUI.Canvases.Line_Weight)
     of Box_Drawing_Offset :=
       [  --  Left: None
        [  --  Bottom: None
         [[Space_Offset, 16#75#, 16#79#, 16#51#],
          [16#76#, 16#14#, 16#16#, 16#59#],
          [16#7A#, 16#15#, 16#17#, 16#59#],
          [16#50#, 16#58#, 16#58#, 16#5A#]],
         --  Bottom: Line
         [[16#77#, 16#02#, 16#7F#, 16#51#],
          [16#0C#, 16#1C#, 16#1E#, 16#5F#],
          [16#0D#, 16#1D#, 16#21#, 16#5F#],
          [16#52#, 16#5E#, 16#5E#, 16#60#]],
         --  Bottom: Heavy
         [[16#7B#, 16#7D#, 16#03#, 16#51#],
          [16#0E#, 16#1F#, 16#20#, 16#5F#],
          [16#0F#, 16#22#, 16#23#, 16#5F#],
          [16#52#, 16#5E#, 16#5E#, 16#60#]],
         --  Bottom: Double
         [[16#51#, 16#51#, 16#51#, 16#51#],
          [16#53#, 16#5F#, 16#5F#, 16#5F#],
          [16#53#, 16#5F#, 16#5F#, 16#5F#],
          [16#54#, 16#60#, 16#60#, 16#60#]]],
        --  Left: Line
        [  --  Bottom: None
         [[16#74#, 16#18#, 16#1A#, 16#5C#],
          [16#00#, 16#34#, 16#38#, 16#68#],
          [16#7C#, 16#36#, 16#3A#, 16#68#],
          [16#50#, 16#67#, 16#67#, 16#69#]],
         --  Bottom: Line
         [[16#10#, 16#24#, 16#26#, 16#62#],
          [16#2C#, 16#3C#, 16#40#, 16#6B#],
          [16#2E#, 16#3E#, 16#44#, 16#6B#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#]],
         --  Bottom: Heavy
         [[16#12#, 16#27#, 16#28#, 16#62#],
          [16#30#, 16#41#, 16#42#, 16#6B#],
          [16#32#, 16#46#, 16#4A#, 16#6B#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#]],
         --  Bottom: Double
         [[16#56#, 16#62#, 16#62#, 16#62#],
          [16#65#, 16#6B#, 16#6B#, 16#6B#],
          [16#65#, 16#6B#, 16#6B#, 16#6B#],
          [16#66#, 16#6C#, 16#6C#, 16#6C#]]],
        --  Left: Heavy
        [  --  Bottom: None
         [[16#78#, 16#19#, 16#1B#, 16#5C#],
          [16#7E#, 16#35#, 16#39#, 16#68#],
          [16#01#, 16#37#, 16#3B#, 16#68#],
          [16#50#, 16#67#, 16#67#, 16#69#]],
         --  Bottom: Line
         [[16#11#, 16#25#, 16#29#, 16#62#],
          [16#2D#, 16#3D#, 16#43#, 16#6B#],
          [16#2F#, 16#3F#, 16#47#, 16#6B#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#]],
         --  Bottom: Heavy
         [[16#13#, 16#2A#, 16#2B#, 16#62#],
          [16#31#, 16#45#, 16#49#, 16#6B#],
          [16#33#, 16#48#, 16#4B#, 16#6B#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#]],
         --  Bottom: Double
         [[16#56#, 16#62#, 16#62#, 16#62#],
          [16#65#, 16#6B#, 16#6B#, 16#6B#],
          [16#65#, 16#6B#, 16#6B#, 16#6B#],
          [16#66#, 16#6C#, 16#6C#, 16#6C#]]],
        --  Left: Double
        [  --  Bottom: None
         [[16#50#, 16#5B#, 16#5B#, 16#5D#],
          [16#50#, 16#67#, 16#67#, 16#69#],
          [16#50#, 16#67#, 16#67#, 16#69#],
          [16#50#, 16#67#, 16#67#, 16#69#]],
         --  Bottom: Line
         [[16#55#, 16#61#, 16#61#, 16#63#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#]],
         --  Bottom: Heavy
         [[16#55#, 16#61#, 16#61#, 16#63#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#],
          [16#64#, 16#6A#, 16#6A#, 16#6C#]],
         --  Bottom: Double
         [[16#57#, 16#63#, 16#63#, 16#63#],
          [16#66#, 16#6C#, 16#6C#, 16#6C#],
          [16#66#, 16#6C#, 16#6C#, 16#6C#],
          [16#66#, 16#6C#, 16#6C#, 16#6C#]]]];
   --  Offsets from Box_Drawing'First; Space_Offset represents a space.
   --  Indexed by left, bottom, right and top weights so the linear index
   --  matches the packed representation of `Edge_Set`.

   Character_To_Edges : constant array (Box_Drawing) of Edge_Set :=
     [16#2500# => (None, Line, None, Line),          --  ─
      16#2501# => (None, Heavy, None, Heavy),        --  ━
      16#2502# => (Line, None, Line, None),          --  │
      16#2503# => (Heavy, None, Heavy, None),        --  ┃
      16#2504# => (None, Line, None, Line),          --  ┄
      16#2505# => (None, Heavy, None, Heavy),        --  ┅
      16#2506# => (Line, None, Line, None),          --  ┆
      16#2507# => (Heavy, None, Heavy, None),        --  ┇
      16#2508# => (None, Line, None, Line),          --  ┈
      16#2509# => (None, Heavy, None, Heavy),        --  ┉
      16#250A# => (Line, None, Line, None),          --  ┊
      16#250B# => (Heavy, None, Heavy, None),        --  ┋
      16#250C# => (None, Line, Line, None),          --  ┌
      16#250D# => (None, Heavy, Line, None),         --  ┍
      16#250E# => (None, Line, Heavy, None),         --  ┎
      16#250F# => (None, Heavy, Heavy, None),        --  ┏
      16#2510# => (None, None, Line, Line),          --  ┐
      16#2511# => (None, None, Line, Heavy),         --  ┑
      16#2512# => (None, None, Heavy, Line),         --  ┒
      16#2513# => (None, None, Heavy, Heavy),        --  ┓
      16#2514# => (Line, Line, None, None),          --  └
      16#2515# => (Line, Heavy, None, None),         --  ┕
      16#2516# => (Heavy, Line, None, None),         --  ┖
      16#2517# => (Heavy, Heavy, None, None),        --  ┗
      16#2518# => (Line, None, None, Line),          --  ┘
      16#2519# => (Line, None, None, Heavy),         --  ┙
      16#251A# => (Heavy, None, None, Line),         --  ┚
      16#251B# => (Heavy, None, None, Heavy),        --  ┛
      16#251C# => (Line, Line, Line, None),          --  ├
      16#251D# => (Line, Heavy, Line, None),         --  ┝
      16#251E# => (Heavy, Line, Line, None),         --  ┞
      16#251F# => (Line, Line, Heavy, None),         --  ┟
      16#2520# => (Heavy, Line, Heavy, None),        --  ┠
      16#2521# => (Heavy, Heavy, Line, None),        --  ┡
      16#2522# => (Line, Heavy, Heavy, None),        --  ┢
      16#2523# => (Heavy, Heavy, Heavy, None),       --  ┣
      16#2524# => (Line, None, Line, Line),          --  ┤
      16#2525# => (Line, None, Line, Heavy),         --  ┥
      16#2526# => (Heavy, None, Line, Line),         --  ┦
      16#2527# => (Line, None, Heavy, Line),         --  ┧
      16#2528# => (Heavy, None, Heavy, Line),        --  ┨
      16#2529# => (Heavy, None, Line, Heavy),        --  ┩
      16#252A# => (Line, None, Heavy, Heavy),        --  ┪
      16#252B# => (Heavy, None, Heavy, Heavy),       --  ┫
      16#252C# => (None, Line, Line, Line),          --  ┬
      16#252D# => (None, Line, Line, Heavy),         --  ┭
      16#252E# => (None, Heavy, Line, Line),         --  ┮
      16#252F# => (None, Heavy, Line, Heavy),        --  ┯
      16#2530# => (None, Line, Heavy, Line),         --  ┰
      16#2531# => (None, Line, Heavy, Heavy),        --  ┱
      16#2532# => (None, Heavy, Heavy, Line),        --  ┲
      16#2533# => (None, Heavy, Heavy, Heavy),       --  ┳
      16#2534# => (Line, Line, None, Line),          --  ┴
      16#2535# => (Line, Line, None, Heavy),         --  ┵
      16#2536# => (Line, Heavy, None, Line),         --  ┶
      16#2537# => (Line, Heavy, None, Heavy),        --  ┷
      16#2538# => (Heavy, Line, None, Line),         --  ┸
      16#2539# => (Heavy, Line, None, Heavy),        --  ┹
      16#253A# => (Heavy, Heavy, None, Line),        --  ┺
      16#253B# => (Heavy, Heavy, None, Heavy),       --  ┻
      16#253C# => (Line, Line, Line, Line),          --  ┼
      16#253D# => (Line, Line, Line, Heavy),         --  ┽
      16#253E# => (Line, Heavy, Line, Line),         --  ┾
      16#253F# => (Line, Heavy, Line, Heavy),        --  ┿
      16#2540# => (Heavy, Line, Line, Line),         --  ╀
      16#2541# => (Line, Line, Heavy, Line),         --  ╁
      16#2542# => (Heavy, Line, Heavy, Line),        --  ╂
      16#2543# => (Heavy, Line, Line, Heavy),        --  ╃
      16#2544# => (Heavy, Heavy, Line, Line),        --  ╄
      16#2545# => (Line, Line, Heavy, Heavy),        --  ╅
      16#2546# => (Line, Heavy, Heavy, Line),        --  ╆
      16#2547# => (Heavy, Heavy, Line, Heavy),       --  ╇
      16#2548# => (Line, Heavy, Heavy, Heavy),       --  ╈
      16#2549# => (Heavy, Line, Heavy, Heavy),       --  ╉
      16#254A# => (Heavy, Heavy, Heavy, Line),       --  ╊
      16#254B# => (Heavy, Heavy, Heavy, Heavy),      --  ╋
      16#254C# => (None, Line, None, Line),          --  ╌
      16#254D# => (None, Heavy, None, Heavy),        --  ╍
      16#254E# => (Line, None, Line, None),          --  ╎
      16#254F# => (Heavy, None, Heavy, None),        --  ╏
      16#2550# => (None, Double, None, Double),      --  ═
      16#2551# => (Double, None, Double, None),      --  ║
      16#2552# => (None, Double, Line, None),        --  ╒
      16#2553# => (None, Line, Double, None),        --  ╓
      16#2554# => (None, Double, Double, None),      --  ╔
      16#2555# => (None, None, Line, Double),        --  ╕
      16#2556# => (None, None, Double, Line),        --  ╖
      16#2557# => (None, None, Double, Double),      --  ╗
      16#2558# => (Line, Double, None, None),        --  ╘
      16#2559# => (Double, Line, None, None),        --  ╙
      16#255A# => (Double, Double, None, None),      --  ╚
      16#255B# => (Line, None, None, Double),        --  ╛
      16#255C# => (Double, None, None, Line),        --  ╜
      16#255D# => (Double, None, None, Double),      --  ╝
      16#255E# => (Line, Double, Line, None),        --  ╞
      16#255F# => (Double, Line, Double, None),      --  ╟
      16#2560# => (Double, Double, Double, None),    --  ╠
      16#2561# => (Line, None, Line, Double),        --  ╡
      16#2562# => (Double, None, Double, Line),      --  ╢
      16#2563# => (Double, None, Double, Double),    --  ╣
      16#2564# => (None, Double, Line, Double),      --  ╤
      16#2565# => (None, Line, Double, Line),        --  ╥
      16#2566# => (None, Double, Double, Double),    --  ╦
      16#2567# => (Line, Double, None, Double),      --  ╧
      16#2568# => (Double, Line, None, Line),        --  ╨
      16#2569# => (Double, Double, None, Double),    --  ╩
      16#256A# => (Line, Double, Line, Double),      --  ╪
      16#256B# => (Double, Line, Double, Line),      --  ╫
      16#256C# => (Double, Double, Double, Double),  --  ╬
      16#256D# => (None, Line, Line, None),          --  ╭
      16#256E# => (None, None, Line, Line),          --  ╮
      16#256F# => (Line, None, None, Line),          --  ╯
      16#2570# => (Line, Line, None, None),          --  ╰
      16#2571# => (None, None, None, None),          --  ╱
      16#2572# => (None, None, None, None),          --  ╲
      16#2573# => (None, None, None, None),          --  ╳
      16#2574# => (None, None, None, Line),          --  ╴
      16#2575# => (Line, None, None, None),          --  ╵
      16#2576# => (None, Line, None, None),          --  ╶
      16#2577# => (None, None, Line, None),          --  ╷
      16#2578# => (None, None, None, Heavy),         --  ╸
      16#2579# => (Heavy, None, None, None),         --  ╹
      16#257A# => (None, Heavy, None, None),         --  ╺
      16#257B# => (None, None, Heavy, None),         --  ╻
      16#257C# => (None, Heavy, None, Line),         --  ╼
      16#257D# => (Line, None, Heavy, None),         --  ╽
      16#257E# => (None, Line, None, Heavy),         --  ╾
      16#257F# => (Heavy, None, Line, None)];        --  ╿
   --  Top, right, bottom and left half-edges. Dashed and rounded
   --  characters merge as solid, square lines; diagonals have no such edges.

   ------------------
   -- Character_Of --
   ------------------

   function Character_Of (Edges : Edge_Set) return Code_Point is
      Offset : constant Box_Drawing_Offset :=
        Edges_To_Character
          (Edges.Left, Edges.Bottom, Edges.Right, Edges.Top);

   begin
      if Offset = Space_Offset then
         return SPACE;

      else
         return
           Code_Point
             (Integer_32 (Box_Drawing'First) + Integer_32 (Offset));
      end if;
   end Character_Of;

   -----------------
   -- Edge_Set_Of --
   -----------------

   function Edge_Set_Of (Character : Code_Point) return Edge_Set is
   begin
      if Character in Box_Drawing then
         return Character_To_Edges (Character);

      else
         return (others => None);
      end if;
   end Edge_Set_Of;

   ------------------------
   -- To_Cell_Code_Point --
   ------------------------

   function To_Cell_Code_Point
     (Edges : Edge_Set) return uTUI.Cell_Buffers.Cell_Code_Point
   is
      function To_Unsigned_8 is
        new Ada.Unchecked_Conversion (Edge_Set, A0B.Types.Unsigned_8);

   begin
      return
        uTUI.Cell_Buffers.Cell_Code_Point
          (Integer_32 (uTUI.Cell_Buffers.Box_Drawing_Edge_Set'First)
            + Integer_32 (To_Unsigned_8 (Edges)));
   end To_Cell_Code_Point;

   -----------------
   -- To_Edge_Set --
   -----------------

   function To_Edge_Set
     (Character : uTUI.Cell_Buffers.Cell_Code_Point) return Edge_Set
   is
      function To_Edge_Set is
        new Ada.Unchecked_Conversion (A0B.Types.Unsigned_8, Edge_Set);

   begin
      if Character in uTUI.Cell_Buffers.Box_Drawing_Edge_Set then
         return
           To_Edge_Set
             (A0B.Types.Unsigned_8
                (Integer_32 (Character)
                 - Integer_32 (uTUI.Cell_Buffers.Box_Drawing_Edge_Set'First)));

      else
         return Edge_Set_Of (Character);
      end if;
   end To_Edge_Set;

end uTUI.Implementation.Line_Drawing;
