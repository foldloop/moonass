# Changelog

All notable changes to moonass. Format follows
[Keep a Changelog](https://keepachangelog.com/); versions follow
SemVer once published to mooncakes.io.

## [Unreleased]

### Added
- `duration_ms`, `karaoke_total_ms` and `events_at` frame-query APIs
  for the Week 2 evaluator (43 tests passing).
- Comic-drama example (`examples/comic-drama.ass`) with a feature-tour
  README, and a demo CLI (`moon run cmd/main`) contrasting the
  lossless AST with lossy cue extraction (26 tags preserved across
  7 events).
- Override-tag support matrix (`docs/TAGS.md`) and four-layer
  architecture document (`docs/ARCHITECTURE.md`).

## [0.1.0] — 2026-12-12

Week 1 spike for the MoonBit December 2026 hackathon.

### Added
- ASS v4+ document parser: `[Script Info]` (PlayRes, WrapStyle,
  ScaledBorderAndShadow, all other keys preserved), `[V4+ Styles]` /
  `[V4 Styles]`, `[Events]`, with Format-line-driven field order,
  commas in dialogue text, BOM and CRLF handling.
- Typed override-tag AST: `\pos`, `\move`, `\fad`, `\fade`, nested
  `\t`, `\k`/`\kf`/`\ko`/`\K`, `\pN` drawing mode, `\an`/`\a`,
  appearance tags (`\b`/`\i`/`\u`/`\s`, `\fs`, `\fn`, colours and
  alphas by slot, border/shadow/blur, rotation, scale, shear),
  `\clip`/`\iclip` rect and vector forms, `\org`, `\q`, `\r`.
- Losslessness contract: unknown tags preserved as
  `Tag::Unknown(name, raw_args)`; malformed input produces
  line-numbered diagnostics and parsing continues.
- Helpers: `plain_text`, `count_override_tags` (recursive through
  `\t`), `find_style`, `parse_colour`, `parse_time_ms`, `parse_runs`.
- 35 blackbox tests passing on native and wasm-gc.
- Apache-2.0 licence; pure MoonBit, zero FFI, zero dependencies.

### Known limits
- `[Fonts]`/`[Graphics]` sections skipped; drawing commands kept as
  raw text (geometry is Week 2); no evaluation/layout/rendering yet
  (Weeks 2–3, see `docs/ARCHITECTURE.md`).
