## Terminal character widths

`uTUI.Implementation.Unicode_Width.Terminal_Width` classifies individual code points
using Unicode 18.0.0 and a terminal policy based on `wcwidth` conventions:

* `Non_Printable`: C0/C1 controls (including NUL), surrogates, line and paragraph
  separators, and values above U+10FFFF. Handle these before storing or emitting
  a terminal cell. This is deliberately stricter than POSIX `wcwidth` for NUL
  and line/paragraph separators.
* `Invisible`: zero column advance. This includes combining marks (`Mn`, `Mc`,
  `Me`), format characters (`Cf`), default-ignorable characters, and conjoining
  Hangul V/T Jamo, including the assigned ranges in Extended-B.
* `Wide`: two columns for spacing characters with `East_Asian_Width=W/F`, and
  standalone emoji with `Emoji_Presentation`, including Regional Indicators.
* `Ambiguous`: remaining `East_Asian_Width=A` characters, including private-use
  characters. Their width depends on the terminal's narrow/wide setting.
* `Narrow`: one column for all other code points. Unassigned scalar values and
  noncharacters retain the width derived from their properties.

The terminal policy has explicit exceptions: SOFT HYPHEN (U+00AD) follows
East Asian Width and is normally narrow; format characters with
`Prepended_Concatenation_Mark` have visible representations; HANGUL CHOSEONG
FILLER (U+115F) remains wide so that it can supply the leading part of a Hangul
syllable. V/T Jamo add no columns; leading Jamo and precomposed Hangul syllables
are wide. Compatibility Jamo follow their own East Asian Width properties.

Zero width takes precedence over wide or ambiguous classification. In
particular, combining marks and variation selectors stay zero-width regardless
of the terminal's ambiguous-width setting. The classifier preserves `Ambiguous`;
the caller resolves it to one or two columns using the terminal configuration.

This is a per-code-point foundation. Summing these widths does not measure all
grapheme clusters: emoji variation/ZWJ sequences, flag pairs, modifiers attached
to an emoji, and complex script shaping need sequence-aware processing. This
also applies to archaic Hangul syllables with multiple leading Jamo. Actual
terminal behavior can depend on its Unicode version and rendering mode.

Policy references: [Unicode East Asian Width](https://www.unicode.org/reports/tr11/),
[Hangul Jamo](https://www.unicode.org/faq/korean.html), and
[wcwidth terminal tables](https://github.com/jquast/wcwidth).

### Regenerating and checking the tables

Extract the [Unicode 18.0.0 UCD archive](https://www.unicode.org/Public/18.0.0/ucd/UCD.zip)
into a directory outside the repository, preserving its `emoji` subdirectory.
The generator uses only the Python standard library and verifies pinned SHA-256
hashes of its inputs. No Unicode files are downloaded during a build.

```sh
python3 maintainer-tools/generate_unicode_width.py --ucd-dir /path/to/ucd
python3 maintainer-tools/generate_unicode_width.py --ucd-dir /path/to/ucd --check
python3 tests/unicode_width/check.py --ucd-dir /path/to/ucd \
  --a0b-source /path/to/a0b-base/source
```

The last command needs native `gnatmake` on `PATH`. It builds in a temporary
directory and compares the Ada classifier with
an independent UCD-based reference over the complete 21-bit input domain.

### Packed interval format

The generated table combines all three non-default spacing classes into one
array of aligned 32-bit `Interval_Record` elements, sorted by the inclusive
interval end:

* `Last`, bits 0..16: interval end;
* `Distance`, bits 17..29: distance from the first to the last code point
  (interval length minus one);
* `Width`, bits 30..31: internal enumeration, with explicit codes
  0 = Invisible, 1 = Wide, 2 = Ambiguous, 3 = Reserved.

Internal codes are independent of the public Ada enumeration's ordering.
Generated aggregates use field names and enumeration literals; lookup accesses
the fields directly. Gaps are Narrow; Non_Printable values are checked before
lookup. Intervals longer than 8192 code points are split into adjacent records.
Lookup uses one binary search followed by a length check; no table decompression
or initialization is required.

The table covers code points below U+20000. The five non-narrow intervals above
that limit are handled directly in `Terminal_Width`. The generator validates
these ranges against the Unicode inputs and stops if they change. Updating the
Unicode version can therefore require updating the high-range fast path too.

For Unicode 18.0.0 the table contains 646 records (2584 bytes), excluding lookup
code and compiler-generated constants.
