# Override-tag support matrix

Generated from the actual `Tag` / `Run` AST in `moonass.mbt` (Week 1).
Status meanings:

- **Typed** — parsed into a structured AST node with typed fields.
- **Preserved** — kept losslessly as `Tag::Unknown(name, raw_args)`;
  never dropped, so future versions can type it without data loss.
- **Planned** — semantics scheduled for Week 2 (evaluation) or Week 3
  (Render IR); the AST node already exists unless noted.

## Positioning and movement

| Tag | AST node | Status |
| --- | --- | --- |
| `\pos(x,y)` | `Pos(Double, Double)` | Typed; evaluation Week 2 |
| `\move(x1,y1,x2,y2[,t1,t2])` | `Move(..., Int32?, Int32?)` | Typed; interpolation Week 2 |
| `\org(x,y)` | `Origin(Double, Double)` | Typed |
| `\anN` (numpad 1–9) | `Alignment(Int32)` | Typed |
| `\aN` (legacy SSA) | `LegacyAlignment(Int32)` | Typed, kept distinct from `\an` |

## Animation and timing

| Tag | AST node | Status |
| --- | --- | --- |
| `\fad(in,out)` | `Fad(Int32, Int32)` | Typed; interpolation Week 2 |
| `\fade(a1,a2,a3,t1,t2,t3,t4)` | `Fade(...)` | Typed; interpolation Week 2 |
| `\t([t1,t2[,accel],]tags...)` | `Transform(Int32?, Int32?, Double, Array[Tag])` | Typed, nested AST; interpolation Week 2 |
| `\k` / `\kf` / `\K` / `\ko` | `Karaoke(kind, centiseconds)` | Typed; syllable timing Week 2 |

## Text appearance

| Tag | AST node | Status |
| --- | --- | --- |
| `\bN` (toggle or weight) | `Bold(Int32)` | Typed, raw value kept |
| `\iN` `\uN` `\sN` | `Italic/Underline/Strikeout(Bool)` | Typed |
| `\fsN` | `FontSize(Double)` | Typed |
| `\fnName` | `FontName(String)` | Typed, names with spaces |
| `\feN` | `FontEncoding(Int32)` | Typed |
| `\fspN` | `LetterSpacing(Double)` | Typed |
| `\c`, `\1c`–`\4c` | `ColourTag(slot, Colour)` | Typed |
| `\alpha`, `\1a`–`\4a` | `AlphaTag(slot, raw_alpha)` | Typed, ASS alpha semantics |
| `\bordN` `\shadN` | `BorderWidth/ShadowDepth(Double)` | Typed |
| `\blurN` `\beN` | `Blur/EdgeBlur(Double)` | Typed |
| `\frx` `\fry` `\frz` `\fr` | `RotateX/Y/Z/Rotate(Double)` | Typed, `\fr` kept distinct |
| `\fscx` `\fscy` | `ScaleX/ScaleY(Double)` | Typed, percent |
| `\fax` `\fay` | `ShearX/ShearY(Double)` | Typed |
| `\qN` | `WrapStyleTag(Int32)` | Typed |
| `\r[Style]` | `Reset(String)` | Typed; style inheritance Week 2 |

## Drawing and clipping

| Tag | AST node | Status |
| --- | --- | --- |
| `\pN` + commands | `DrawingMode(Int32)` + `Run::Drawing(String)` | Typed mode; path geometry Week 2 |
| `\clip(x1,y1,x2,y2)` | `ClipRect(inverse, ...)` | Typed |
| `\clip([scale,]drawing)` | `ClipDrawing(inverse, scale, raw)` | Typed; path geometry Week 2 |
| `\iclip(...)` | same nodes, `inverse = true` | Typed |

## Text runs (not tags)

| Syntax | AST node | Status |
| --- | --- | --- |
| literal text | `Run::Text(String)` | Typed, CJK-safe |
| `\N` | `Run::HardBreak` | Typed |
| `\n` | `Run::SoftBreak` | Typed |
| `\h` | `Run::HardSpace` | Typed |
| `{...}` block | `Run::Tags(Array[Tag])` | Typed |

## Everything else

Any tag not listed above — including vendor extensions and malformed
known tags — is **Preserved** as `Tag::Unknown(name, raw_args)` with a
diagnostic where appropriate. Unclosed `{` is kept as literal text with
a diagnostic. `parse` never aborts and never silently drops input;
that losslessness is what the Week 2 evaluator builds on.

## Not yet modelled (honest list)

- `[Fonts]` / `[Graphics]` sections: skipped, not modelled.
- Drawing path commands (`m/l/b/s/p/c`): raw text until Week 2 geometry.
- Evaluation, layout and rendering: Weeks 2–3 (see
  [ARCHITECTURE.md](ARCHITECTURE.md)).
