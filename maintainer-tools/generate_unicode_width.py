#!/usr/bin/env python3
"""Generate terminal width tables from a local, pinned Unicode database."""

# Copyright (C) 2026, Vadim Godunko
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

import argparse
import hashlib
from pathlib import Path


VERSION = "18.0.0"
ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "source/implementation/utui-implementation-unicode_width-tables.ads"
# Pin the input bytes as well as the version, including UnicodeData.txt,
# which has no version header. Obtain these files from the versioned UCD.
SOURCES = {
    "UnicodeData.txt":
        "0736451de439ae7baf1425136617da495e09ee5afbe6e394374db7009ea08950",
    "EastAsianWidth.txt":
        "a0cf29eacd00cfcaec4381c6b7c281685f18dbb4e7ff82b4076ccb342ca839aa",
    "DerivedCoreProperties.txt":
        "09c928886a178fcafd93c29e4bd59073a058e5a100b716d425cb563ab50f68c9",
    "HangulSyllableType.txt":
        "0468ce5e735a6e3f0e9d12ec006410e86cedc515c34706704c756808a6cf740e",
    "PropList.txt":
        "f438f532e8737bb8a2702126cdf9c4af5e357c58c7acf9d9eb2fc7c1a1d955d6",
    "emoji/emoji-data.txt":
        "80d00f8e616a0ef27fd6b8de3b758c06383b5d917e2977709578e68baf733bf1",
}


def categories(text):
    """Expand UnicodeData's paired First/Last records as well as singletons."""
    result = {}
    first = None
    for line in text.splitlines():
        fields = line.split(";")
        point, name, category = int(fields[0], 16), fields[1], fields[2]
        if name.endswith(", First>"):
            first = point
            continue
        start = first if name.endswith(", Last>") else point
        result.setdefault(category, set()).update(range(start, point + 1))
        first = None
    return result


def property_points(text, values):
    """Read selected values from a UCD range/property file."""
    result = set()
    for line in text.splitlines():
        fields = line.partition("#")[0].strip().split(";")
        if len(fields) < 2 or fields[1].strip() not in values:
            continue
        bounds = fields[0].strip().split("..")
        result.update(range(int(bounds[0], 16), int(bounds[-1], 16) + 1))
    return result


def ranges(points):
    result = []
    for point in sorted(points):
        if result and point == result[-1][1] + 1:
            result[-1][1] = point
        else:
            result.append([point, point])
    return result


def terminal_classes(sources):
    general = categories(sources["UnicodeData.txt"])
    non_printable = set().union(*(general[c] for c in ("Cc", "Cs", "Zl", "Zp")))
    invisible = set().union(*(general[c] for c in ("Mn", "Mc", "Me", "Cf")))
    invisible |= property_points(
        sources["DerivedCoreProperties.txt"], {"Default_Ignorable_Code_Point"})
    invisible |= property_points(sources["HangulSyllableType.txt"], {"V", "T"})

    # These format characters have a visible terminal representation.
    invisible -= property_points(
        sources["PropList.txt"], {"Prepended_Concatenation_Mark"})
    # SOFT HYPHEN remains subject to East_Asian_Width (normally one column).
    # The leading Hangul filler supplies the width of an otherwise empty L.
    invisible -= {0x00AD, 0x115F}
    invisible -= non_printable

    wide = property_points(sources["EastAsianWidth.txt"], {"W", "F"})
    # Include standalone emoji presentation, notably Regional Indicators,
    # whose East_Asian_Width is N. Emoji sequences need separate handling.
    wide |= property_points(sources["emoji/emoji-data.txt"], {"Emoji_Presentation"})
    wide -= invisible | non_printable
    ambiguous = property_points(sources["EastAsianWidth.txt"], {"A"})
    ambiguous -= invisible | wide | non_printable
    return {"Invisible": invisible, "Wide": wide, "Ambiguous": ambiguous}


def render_table(name, points, bmp):
    kind = "BMP_Range_Array" if bmp else "Non_BMP_Range_Array"
    pairs = ranges(points)
    if not pairs:
        raise ValueError(f"{name}: empty tables need a different Ada aggregate")
    items = [f"(16#{first:04X}#, 16#{last:04X}#)" for first, last in pairs]
    per_line = 3 if bmp else 2
    lines = [f"   {name} : constant {kind} :="]
    for index in range(0, len(items), per_line):
        prefix = "     [" if index == 0 else "      "
        last = index + per_line >= len(items)
        suffix = "];" if last else ","
        lines.append(prefix + ", ".join(items[index:index + per_line]) + suffix)
    return "\n".join(lines)


def generate(sources):
    lines = [
        "--",
        "--  Copyright (C) 2026, Vadim Godunko <vgodunko@gmail.com>",
        "--  Unicode data: Copyright (C) 2026 Unicode, Inc.",
        "--",
        "--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception AND Unicode-3.0",
        "--  See LICENSE-UNICODE.txt for the Unicode data license.",
        "--",
        f"--  Generated from Unicode {VERSION}. Do not edit by hand.",
        "--  Generator: maintainer-tools/generate_unicode_width.py",
        "--  Terminal policy: see README.md.",
        f"--  Source: https://www.unicode.org/Public/{VERSION}/ucd/",
        "--  SHA-256 of input files:",
    ]
    for name, digest in SOURCES.items():
        lines.extend([f"--  {name}", f"--  {digest}"])
    lines.extend([
        "", "pragma Ada_2022;", "",
        "pragma Restrictions (No_Elaboration_Code);", "",
        "private package uTUI.Implementation.Unicode_Width.Tables",
        "  with Pure", "is", "",
    ])
    classes = terminal_classes(sources)
    for bmp in (True, False):
        suffix = "BMP" if bmp else "Non_BMP"
        for name, points in classes.items():
            selected = {point for point in points if (point <= 0xFFFF) == bmp}
            lines.extend([render_table(f"{name}_{suffix}", selected, bmp), ""])
    lines.append("end uTUI.Implementation.Unicode_Width.Tables;")
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ucd-dir", type=Path, required=True,
                        help=f"local Unicode {VERSION} ucd directory")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--check", action="store_true",
                        help="check the existing output without changing it")
    args = parser.parse_args()
    try:
        sources = {}
        for name, expected in SOURCES.items():
            data = (args.ucd_dir / name).read_bytes()
            if hashlib.sha256(data).hexdigest() != expected:
                raise ValueError(f"{name}: not the pinned Unicode {VERSION} data")
            sources[name] = data.decode("utf-8")
        output = generate(sources)
        if args.check:
            if args.output.read_text(encoding="utf-8") != output:
                parser.exit(1, f"{args.output}: regenerate Unicode tables\n")
            print(f"Unicode {VERSION} tables are up to date")
        else:
            args.output.write_text(output, encoding="utf-8")
            print(f"Generated {args.output}")
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
