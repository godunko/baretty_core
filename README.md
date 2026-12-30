
# BareTTY: Core of Text User Interface on Microcontrollers

This repository contains core components to build Text User Interfaces on microcontrollers:
 * event loop
 * cell buffers
 * canvas
 * rendering planner
 * parser of input ANSI sequences
 * encoder of output ANSI sequences

BareTTY's Core occupy about **25**-**30**K of flash on ARMv7-M (Cortex-M4), which make it possible to use TUI on microcontrollers with quite limited amount of memory.

You can find too:
 * Widgets Toolkit in [BareTTY: Widgets Toolkit](https://github.com/godunko/baretty_widgets_tookit) repository
 * Widgets in [BareTTY: Widgets](https://github.com/godunko/baretty_widgets) repository

Another option is to define own implementation of `Shell` interface and implement your application in modern Immediate Mode, or use another toolkit for Retained Mode.


## Design decisions

 * application is executed outside of any interrupt contexts:
   * on `light` runtimes, for example, in Thread Mode of Cortex-M CPU
   * on tasking runtimes, application is executed in own task
 * input/output operations are asynchronous, use of interrupts/DMA is expected
 * each terminal's cell contains one Unicode code point only


## Implemented features

 * parsing of basic ANSI sequences from terminal, transformation of them to events
 * parsing of UTF-8 input sequences
 * encoding ANSI output sequences
 * support of "wide" characters (CJK, etc.)
 * integer to string conversion according CLDR rules


## Known incompatible terminal emulators

- `minicom`: although it claims UTF-8 support, it can fail to decode multi-byte UTF-8 sequences when they split across `read()` calls or buffer boundaries.


## License

This project is licensed under the Apache License v2.0 with LLVM Exceptions - see the [LICENSE](LICENSE.txt) file for details.

The generated Unicode data is also covered by [Unicode License V3](LICENSE-UNICODE.txt).
