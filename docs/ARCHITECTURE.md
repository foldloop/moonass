# Architecture

moonass is a compiler, not a parser. The pipeline mirrors what libass
does in C, rebuilt as pure MoonBit with zero FFI so it runs on
wasm-gc / js / native and can be depended on by any MoonBit tool:

```
.ass text
   │
   ▼
┌─────────────┐   Document { info, styles, events, diagnostics }
│  1. Parse   │   lossless typed AST; unknown tags preserved
└─────────────┘   ✅ Week 1 (moonass.mbt, 42 tests)
   │
   ▼
┌─────────────┐   per-event evaluated state at time t:
│ 2. Evaluate │   style inheritance + \r, override-tag state machine,
└─────────────┘   \t / \move / \fad / \fade interpolation, \k timing
   │              🔜 Week 2
   ▼
┌─────────────┐   positioned line boxes:
│  3. Layout  │   GlyphMetrics-injected measurement, WrapStyle
└─────────────┘   wrapping, alignment/margins, collision avoidance
   │              🔜 Week 2
   ▼
┌─────────────┐   deterministic per-frame drawing commands
│ 4. Render IR│   (text runs with resolved style, vector paths,
└─────────────┘   clips) → SVG / Canvas2D emitters
                  🔜 Week 3
```

## Layer contracts

### 1. Parse (done)

- Input: ASS v4+ text. Output: `Document` — `ScriptInfo` (PlayRes,
  WrapStyle, plus every other key preserved in `extra`), fully typed
  `Style`s, `Event`s whose text is a lossless `Array[Run]` AST, and
  `Diagnostic`s.
- Field order is driven by each section's `Format:` line; event text
  may contain commas.
- **Losslessness is the contract**: every style field, PlayRes value,
  override tag (known or `Tag::Unknown`), drawing command and karaoke
  duration survives. Malformed input degrades to diagnostics, never
  aborts, never silently drops.
- See [TAGS.md](TAGS.md) for the full tag matrix.

### 2. Evaluate (Week 2)

- For each event and a timestamp, fold the base style, `\r` resets and
  the override-tag sequence into one resolved state: position
  (`\pos`/`\move` interpolated), alpha (`\fad`/`\fade`), transformed
  properties (`\t` with accel), karaoke syllable progress (`\k`).
- Pure function of `(document, event, time_ms)` — deterministic and
  unit-testable against hand-computed values, no renderer needed.

### 3. Layout (Week 2)

- Text measurement is injected through a `GlyphMetrics` trait
  (advance width per string at a font size). The core never touches
  FreeType or pixel rasterisation; a browser demo can inject Canvas
  `measureText`, tests inject a fixed-width fake.
- Line breaking per WrapStyle (0–3), `\N`/`\n`/`\h` semantics,
  alignment + margins against PlayRes, then vertical collision
  avoidance between simultaneous events by layer.

### 4. Render IR (Week 3)

- A deterministic, serialisable list of per-frame commands: styled
  text runs at resolved positions, `\p` vector paths as geometry,
  clip regions. Emitters: SVG (golden-testable text) and Canvas2D
  (browser demo). Golden comparisons against libass behaviour for a
  shared corpus of `.ass` files.

## Positioning: why this is not a duplicate

Exhaustive search of the mooncakes.io registry (4,406 modules) and
GitHub (2026-12-12) found MoonBit subtitle projects only at the
parse/convert/QC layer: SRT/WebVTT/LRC handling, and ASS support that
is lossy cue extraction (override tags stripped, Styles section and
PlayRes ignored — e.g. MaoDingA/moonpost). The evaluate/layout/Render
IR layers above parsing do not exist in the ecosystem. moonass is
built to be depended on by those tools, not to replace them: a QC tool
answers "is this file well-formed", moonass answers "what does this
frame look like".

## Non-goals

- Font rasterisation / shaping (HarfBuzz-class work) — injected metrics.
- Video decoding or a player — moonass emits drawing commands only.
- Subtitle QC, format conversion, timing correction — ecosystem exists.
- ASS authoring UI — the demo is a preview, not an editor.

## Roadmap

- [x] Week 1 — parser + override-tag AST, lossless, 42 tests,
      demo CLI, comic-drama example
- [ ] Week 2 — evaluator (state machine, interpolation, karaoke),
      `\p` path geometry, GlyphMetrics, wrapping, collision layout
- [ ] Week 3 — Render IR, SVG/Canvas2D emitters, wasm-gc browser
      demo, libass golden comparisons, mooncakes.io publication
