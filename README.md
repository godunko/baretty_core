
# BareTTY: Core of Text User Interface on Microcontrollers

This repository contains the core components for building Text User Interfaces (TUIs) on microcontrollers:
- event loop
- canvas
- cell buffers
- rendering planner
- input ANSI sequence parser
- output ANSI sequence encoder

BareTTY's Core occupies about **25**–**30**K of flash on ARMv7-M (Cortex-M4) and **1**K of RAM, plus at least about **2**K of RAM allocated by the application for cell and output buffers. This makes it possible to use a TUI on microcontrollers with quite limited memory.

See also:
- Widgets Toolkit in [BareTTY: Widgets Toolkit](https://github.com/godunko/baretty_widgets_toolkit) repository
- Widgets in [BareTTY: Widgets](https://github.com/godunko/baretty_widgets) repository

Another option is to define your own implementation of the `Shell` interface and build your application in Immediate Mode, or use another toolkit for Retained Mode.

![Example](documentation/screenshot.png)

## Design decisions

- The application is executed outside of any interrupt context:
  - on `light` runtimes, for example, in Thread Mode on Cortex-M CPUs
  - on tasking runtimes, in its own task
- Input/output operations are asynchronous; interrupts or DMA are expected.
- Each terminal cell contains only one Unicode code point.

## Implemented features

- parsing basic ANSI sequences from the terminal and transforming them into events
- parsing UTF-8 input sequences
- encoding ANSI output sequences
- support for "wide" characters (CJK, etc.)
- integer-to-string conversion according to CLDR rules

## Known incompatible terminal emulators

- `minicom`: although it claims UTF-8 support, it can fail to decode multi-byte UTF-8 sequences when they split across `read()` calls or buffer boundaries.

## License

This project is licensed under the Apache License v2.0 with LLVM Exceptions — see the [LICENSE](LICENSE.txt) file for details.

The generated Unicode data is also covered by the [Unicode License V3](LICENSE-UNICODE.txt).
