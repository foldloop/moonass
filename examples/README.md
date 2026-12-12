# Examples

## `comic-drama.ass`

A realistic AI comic-drama (漫剧) episode fragment at 1920×1080, written
the way a fansub / comic-drama typesetter would actually write it. It is
the reference input for the demo CLI (`moon run cmd/main`) and for the
Week 3 browser demo, and it deliberately exercises the parts of ASS that
lossy cue extraction destroys:

| Line | What it exercises | What plain-text extraction keeps |
| --- | --- | --- |
| Title card | `\pos` + `\fad` + `\blur`, Title style (96px, bold, letter-spacing) | `雾桥夜话` |
| Narration | `\fad`, speaker name field | the sentence only |
| Two-line dialogue | `\an2` alignment, `\N` hard break | both lines, break lost |
| Sign | `\pos`, two chained `\t` scale animations | `雾桥镇 · 子时` |
| Karaoke | `\k` per-syllable durations (centiseconds) | the lyric, timing lost |
| Moving line | `\move` with t1/t2 window + `\fad` | the sentence only |
| Emphasis line | `\pos`, `\fs` size override, `\c` colour, `\bord` | `不要回头` |
| Drawing | `\p1` vector rectangle + `\p0` back to text | nothing (no text at all) |

Four styles (`Default`, `Title`, `Karaoke`, `Sign`) cover bold via `-1`,
karaoke primary/secondary colours, opaque-box border style (`BorderStyle
3`), and per-style margins/alignment — all fields the Week 2 evaluator
inherits from before applying override tags.

The `Comment:` line documents the other half of the contract: comments
are parsed and preserved in the AST (`EventKind::Comment`), and a
renderer skips them.

Run the demo against the same content embedded in `cmd/main`:

```sh
export PATH="$HOME/.moon/bin:$PATH"
moon run cmd/main --target native
```

It prints, per event, the plain text a cue extractor would keep next to
the number of override tags moonass preserves.
