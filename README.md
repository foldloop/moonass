# moonass

**A pure-MoonBit ASS/SSA subtitle compiler / layout engine — the libass
position.** moonass answers *"what does this subtitle look like on this
frame?"*: style inheritance, override-tag state machine, `\t` / `\move` /
`\fad` animation interpolation, `\k` karaoke timing, `\p` vector drawing,
collision layout, and a deterministic per-frame Render IR. Zero FFI, no
external dependencies, runs on wasm-gc / js / native.

That is deliberately *not* a subtitle parser/QC tool. Cue extraction
("is this file well-formed, give me start/end/plain-text") already exists
in the MoonBit ecosystem (e.g. MaoDingA/moonpost, whose ASS support strips
override tags, ignores the Styles section and never reads PlayRes). The
engine layer above it — evaluating ASS semantics into layout — is the
blank this project fills. Parsing here is foundation only, and it is
**lossless**: every style field, PlayRes, override tag (known or
unknown), drawing command and karaoke duration survives into a typed AST.
Nothing is stripped to plain text; `plain_text()` exists only so a demo
can show exactly what lossy extraction would throw away
(`count_override_tags()` counts it).

## Usage

```moonbit
let doc = @moonass.parse(ass_text)
// Script info and styles are fully typed:
println(doc.info.play_res_x)              // 1920
let title = @moonass.find_style(doc, "Title").unwrap()
// Events keep a lossless AST; helpers expose the frame queries:
for event in @moonass.events_at(doc, 2500) {
  println(@moonass.plain_text(event))     // what extraction would keep
  println(@moonass.count_override_tags(event)) // what moonass preserves
  println(@moonass.karaoke_total_ms(event))
}
```

Try the demo CLI, which parses the comic-drama example in
[`examples/`](examples/README.md) and prints that contrast per event:

```sh
export PATH="$HOME/.moon/bin:$PATH"
moon run cmd/main --target native
```

Further reading: [architecture](docs/ARCHITECTURE.md) ·
[override-tag support matrix](docs/TAGS.md) ·
[changelog](CHANGELOG.md)

## Week 1 spike — what is implemented

`moonass.mbt` (single file, pure MoonBit):

- **Document parser** (`parse`): `[Script Info]` (PlayResX/Y, WrapStyle,
  ScaledBorderAndShadow, Title, ScriptType, plus all other keys preserved
  in `extra`), `[V4+ Styles]` / `[V4 Styles]`, `[Events]`. Style and
  Event field order is driven by each section's `Format:` line, including
  reordered formats; event text may contain commas (split on the first
  N−1 commas only). BOM and CRLF handled.
- **Typed values**: timestamps `H:MM:SS.cc` → milliseconds
  (`parse_time_ms`), colours `&HAABBGGRR` / `&HBBGGRR` → `Colour`
  (`parse_colour`; alpha byte kept in ASS semantics, 0 = opaque).
- **Override-tag AST** (`parse_runs`): event text splits into `Run`s —
  `Text`, `HardBreak` (`\N`), `SoftBreak` (`\n`), `HardSpace` (`\h`),
  `Tags([...])`, and `Drawing(...)` for vector commands after `\pN`.
  Typed tags: `\pos`, `\move`, `\fad`, `\fade`, `\t(...)` with nested tag
  AST and optional t1/t2/accel, `\k`/`\kf`/`\ko`/`\K`, `\pN`, `\anN`,
  legacy `\aN` (kept distinct), `\b` (toggle or weight), `\i`/`\u`/`\s`,
  `\fs`, `\fn` (names with spaces), `\fe`, `\fsp`, `\c`/`\1c`–`\4c`,
  `\alpha`/`\1a`–`\4a`, `\bord`, `\shad`, `\blur`, `\be`,
  `\frx`/`\fry`/`\frz`/`\fr`, `\fscx`/`\fscy`, `\fax`/`\fay`,
  `\clip`/`\iclip` (rect and vector forms), `\org`, `\q`, `\r[Style]`.
  **Unknown tags are preserved as `Tag::Unknown(name, raw_args)`** —
  never silently dropped.
- **Error tolerance**: malformed lines, bad times, malformed known tags
  and unclosed `{` produce `Diagnostic{line, message}` entries and
  parsing continues. `parse` never aborts on bad input.
- **Helpers**: `plain_text(event)`, `count_override_tags(event)`
  (recursive through `\t`), `find_style(doc, name)`.

Known Week 1 limits (honest list): `[Fonts]`/`[Graphics]` sections are
skipped; `\r` followed by a style name is split greedily (no other ASS
tag starts with `r`, so this is safe for real files, but a hypothetical
unknown `\r…` tag would be read as a reset); drawing commands are kept
as raw text (path parsing is Week 2); no evaluation/layout yet — that is
the point of Weeks 2–3.

## Tests

43 blackbox tests in `moonass_test.mbt` cover Script Info, style
Format reordering, colour/time parsing, commas in dialogue text,
Comment vs Dialogue, every tag family above, unknown-tag preservation,
malformed-input diagnostics with recovery, Chinese text, `\N`/`\n`/`\h`,
drawing mode, BOM/CRLF, and the lossless-vs-lossy comparison.

```sh
export PATH="$HOME/.moon/bin:$PATH"
moon test --target native    # 43 passed
moon test --target wasm-gc   # 43 passed
```

## Roadmap

- [ ] **Week 2 — evaluator**: override-tag state machine over a base style
  (style inheritance + `\r`), time interpolation for `\t` / `\move` /
  `\fad` / `\fade`, karaoke syllable timing, `\p` drawing-path parsing
  into geometry, text measurement behind a pluggable `GlyphMetrics`
  trait (no font rasterisation, no FreeType), line wrapping per
  WrapStyle, and vertical collision-avoidance layout.
- [ ] **Week 3 — Render IR + demo**: deterministic per-frame Render IR with
  SVG / Canvas2D emitters, a wasm-gc browser demo (drop in a real fansub
  `.ass`, scrub the timeline, see styled/karaoke/drawing subtitles
  render — first screen contrasts lossy cue extraction with moonass
  layout output), golden comparisons against libass behaviour, README
  polish and mooncakes.io publication.

## Status

Week 1 spike for the MoonBit December 2026 hackathon, developed in the
open at github.com/jyc1314521-eng/moonass with continuous commits.
Module `jyc1314521-eng/moonass`, Apache-2.0. See
[CHANGELOG.md](CHANGELOG.md) for release notes.
