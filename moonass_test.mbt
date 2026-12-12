///|
fn sample_doc() -> String {
  "[Script Info]\n" +
  "Title: Spike Test\n" +
  "ScriptType: v4.00+\n" +
  "PlayResX: 1920\n" +
  "PlayResY: 1080\n" +
  "WrapStyle: 2\n" +
  "ScaledBorderAndShadow: yes\n" +
  "CustomKey: hello\n" +
  "\n" +
  "[V4+ Styles]\n" +
  "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding\n" +
  "Style: Default,Arial,48,&H00FFFFFF,&H000000FF,&H00000000,&H64000000,-1,0,0,0,100,100,0,0,1,2.5,1,2,10,10,20,1\n" +
  "Style: Sign,Microsoft YaHei,36,&H0000FFFF,&H000000FF,&H00000000,&H00000000,0,-1,0,0,100,100,0,0,1,2,0,8,10,10,10,1\n" +
  "\n" +
  "[Events]\n" +
  "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
  "Dialogue: 0,0:00:01.00,0:00:03.50,Default,,0,0,0,,Hello, world, with commas\n" +
  "Comment: 1,0:00:02.00,0:00:04.00,Sign,note,0,0,0,,a comment\n"
}

///|
fn one_event(text : String) -> @moonass.Event {
  let doc = @moonass.parse(
    "[Events]\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
    "Dialogue: 0,0:00:00.00,0:00:05.00,Default,,0,0,0,," +
    text +
    "\n",
  )
  doc.events[0]
}

///|
test "Script Info: PlayRes, WrapStyle, ScaledBorderAndShadow, extra kept" {
  let doc = @moonass.parse(sample_doc())
  assert_eq(doc.info.play_res_x, 1920)
  assert_eq(doc.info.play_res_y, 1080)
  assert_eq(doc.info.wrap_style, 2)
  assert_true(doc.info.scaled_border_and_shadow)
  assert_eq(doc.info.title, "Spike Test")
  assert_eq(doc.info.script_type, "v4.00+")
  assert_eq(doc.info.extra.length(), 1)
  assert_eq(doc.info.extra[0].0, "CustomKey")
  assert_eq(doc.info.extra[0].1, "hello")
  assert_eq(doc.diagnostics.length(), 0)
}

///|
test "Style line: typed fields, colours, -1 bold" {
  let doc = @moonass.parse(sample_doc())
  assert_eq(doc.styles.length(), 2)
  let s = doc.styles[0]
  assert_eq(s.name, "Default")
  assert_eq(s.font_name, "Arial")
  assert_eq(s.font_size, 48.0)
  assert_eq(s.primary_colour, { r: 255, g: 255, b: 255, alpha: 0, })
  assert_eq(s.secondary_colour, { r: 255, g: 0, b: 0, alpha: 0, })
  assert_eq(s.back_colour.alpha, 100)
  assert_true(s.bold)
  assert_true(!s.italic)
  assert_eq(s.outline, 2.5)
  assert_eq(s.alignment, 2)
  assert_eq(s.margin_v, 20)
  let sign = doc.styles[1]
  assert_eq(sign.font_name, "Microsoft YaHei")
  assert_true(sign.italic)
  assert_eq(sign.alignment, 8)
}

///|
test "Style Format reordering is honoured" {
  let doc = @moonass.parse(
    "[V4+ Styles]\n" +
    "Format: Fontsize, Name, Alignment, Fontname, PrimaryColour\n" +
    "Style: 72, Big, 5, Impact, &H000000FF\n",
  )
  assert_eq(doc.styles.length(), 1)
  let s = doc.styles[0]
  assert_eq(s.name, "Big")
  assert_eq(s.font_size, 72.0)
  assert_eq(s.alignment, 5)
  assert_eq(s.font_name, "Impact")
  assert_eq(s.primary_colour.r, 255)
  // fields absent from Format fall back to defaults, not garbage
  assert_eq(s.scale_x, 100.0)
}

///|
test "colour parsing &HAABBGGRR" {
  let c = @moonass.parse_colour("&H80112233").unwrap()
  assert_eq(c.alpha, 0x80)
  assert_eq(c.b, 0x11)
  assert_eq(c.g, 0x22)
  assert_eq(c.r, 0x33)
}

///|
test "colour parsing &HBBGGRR with trailing & means opaque" {
  let c = @moonass.parse_colour("&H0000FF&").unwrap()
  assert_eq(c, { r: 255, g: 0, b: 0, alpha: 0, })
  let c2 = @moonass.parse_colour("&HFF0000").unwrap()
  assert_eq(c2, { r: 0, g: 0, b: 255, alpha: 0, })
}

///|
test "colour parsing rejects garbage" {
  assert_true(@moonass.parse_colour("red") is None)
  assert_true(@moonass.parse_colour("") is None)
  assert_true(@moonass.parse_colour("&HZZZZ") is None)
}

///|
test "time parsing H:MM:SS.cc to ms" {
  assert_eq(@moonass.parse_time_ms("0:01:23.45"), Some(83450))
  assert_eq(@moonass.parse_time_ms("1:02:03.04"), Some(3723040))
  assert_eq(@moonass.parse_time_ms("0:00:00.00"), Some(0))
  assert_eq(@moonass.parse_time_ms("2:30.50"), Some(150500))
  assert_true(@moonass.parse_time_ms("soon") is None)
  assert_true(@moonass.parse_time_ms("0:00") is Some(0))
}

///|
test "dialogue text keeps its commas (split on first N-1 only)" {
  let doc = @moonass.parse(sample_doc())
  let e = doc.events[0]
  assert_eq(e.text, "Hello, world, with commas")
  assert_eq(e.start_ms, 1000)
  assert_eq(e.end_ms, 3500)
  assert_eq(e.style, "Default")
  assert_eq(@moonass.plain_text(e), "Hello, world, with commas")
}

///|
test "Comment vs Dialogue, layer and name" {
  let doc = @moonass.parse(sample_doc())
  assert_eq(doc.events.length(), 2)
  assert_true(doc.events[0].kind is @moonass.EventKind::Dialogue)
  assert_true(doc.events[1].kind is @moonass.EventKind::Comment)
  assert_eq(doc.events[1].layer, 1)
  assert_eq(doc.events[1].name, "note")
}

///|
test "\\pos tag is typed, text run follows" {
  let e = one_event("{\\pos(960,100)}Sign text")
  assert_eq(e.runs.length(), 2)
  assert_eq(e.runs[0], @moonass.Run::Tags([@moonass.Tag::Pos(960.0, 100.0)]))
  assert_eq(e.runs[1], @moonass.Run::Text("Sign text"))
}

///|
test "\\move with and without times" {
  let e = one_event("{\\move(0,0,100,200,500,1500)}x")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::Move(0.0, 0.0, 100.0, 200.0, Some(500), Some(1500)),
    ]),
  )
  let e2 = one_event("{\\move(0,0,100,200)}x")
  assert_eq(
    e2.runs[0],
    @moonass.Run::Tags([@moonass.Tag::Move(0.0, 0.0, 100.0, 200.0, None, None)]),
  )
}

///|
test "\\fad and \\fade" {
  let e = one_event("{\\fad(200,300)}x")
  assert_eq(e.runs[0], @moonass.Run::Tags([@moonass.Tag::Fad(200, 300)]))
  let e2 = one_event("{\\fade(255,0,255,0,500,1500,2000)}x")
  assert_eq(
    e2.runs[0],
    @moonass.Run::Tags([@moonass.Tag::Fade(255, 0, 255, 0, 500, 1500, 2000)]),
  )
}

///|
test "\\t nested tags with times and accel" {
  let e = one_event("{\\t(0,1000,1.5,\\fscx150\\fscy150)}grow")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::Transform(Some(0), Some(1000), 1.5, [
        @moonass.Tag::ScaleX(150.0),
        @moonass.Tag::ScaleY(150.0),
      ]),
    ]),
  )
  // outer tag + 2 inner tags
  assert_eq(@moonass.count_override_tags(e), 3)
}

///|
test "\\t with bare tags and with accel only" {
  let e = one_event("{\\t(\\blur5)}x")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::Transform(None, None, 1.0, [@moonass.Tag::Blur(5.0)]),
    ]),
  )
  let e2 = one_event("{\\t(2,\\blur5)}x")
  assert_eq(
    e2.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::Transform(None, None, 2.0, [@moonass.Tag::Blur(5.0)]),
    ]),
  )
}

///|
test "karaoke \\k \\kf \\ko \\K durations in centiseconds" {
  let e = one_event("{\\k50}ka{\\kf30}ra{\\ko20}o{\\K40}ke")
  assert_eq(e.runs[0], @moonass.Run::Tags([@moonass.Tag::Karaoke(0, 50)]))
  assert_eq(e.runs[2], @moonass.Run::Tags([@moonass.Tag::Karaoke(1, 30)]))
  assert_eq(e.runs[4], @moonass.Run::Tags([@moonass.Tag::Karaoke(2, 20)]))
  assert_eq(e.runs[6], @moonass.Run::Tags([@moonass.Tag::Karaoke(1, 40)]))
  assert_eq(@moonass.plain_text(e), "karaoke")
}

///|
test "\\p drawing mode: commands are a Drawing run, \\p0 returns to text" {
  let e = one_event("{\\p1}m 0 0 l 100 0 100 50 0 50{\\p0}after")
  assert_eq(e.runs[0], @moonass.Run::Tags([@moonass.Tag::DrawingMode(1)]))
  assert_eq(e.runs[1], @moonass.Run::Drawing("m 0 0 l 100 0 100 50 0 50"))
  assert_eq(e.runs[2], @moonass.Run::Tags([@moonass.Tag::DrawingMode(0)]))
  assert_eq(e.runs[3], @moonass.Run::Text("after"))
  // drawing commands are not plain text
  assert_eq(@moonass.plain_text(e), "after")
}

///|
test "\\an alignment and legacy \\a are distinct" {
  let e = one_event("{\\an8}top")
  assert_eq(e.runs[0], @moonass.Run::Tags([@moonass.Tag::Alignment(8)]))
  let e2 = one_event("{\\a6}old")
  assert_eq(e2.runs[0], @moonass.Run::Tags([@moonass.Tag::LegacyAlignment(6)]))
}

///|
test "unknown tags are preserved, never dropped" {
  let e = one_event("{\\futuretag(1,2)\\xyz9}text")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::Unknown("futuretag", "1,2"),
      @moonass.Tag::Unknown("xyz", "9"),
    ]),
  )
  assert_eq(@moonass.count_override_tags(e), 2)
}

///|
test "malformed line: diagnostic with line number, parsing recovers" {
  let doc = @moonass.parse(
    "[Events]\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
    "this line has no colon structure at all\n" +
    "Dialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,still parsed\n",
  )
  assert_eq(doc.events.length(), 1)
  assert_eq(doc.events[0].text, "still parsed")
  assert_true(doc.diagnostics.length() >= 1)
  assert_eq(doc.diagnostics[0].line, 3)
}

///|
test "bad event time: diagnostic, event kept with 0" {
  let doc = @moonass.parse(
    "[Events]\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
    "Dialogue: 0,whenever,0:00:02.00,Default,,0,0,0,,x\n",
  )
  assert_eq(doc.events.length(), 1)
  assert_eq(doc.events[0].start_ms, 0)
  assert_eq(doc.events[0].end_ms, 2000)
  assert_true(doc.diagnostics.length() >= 1)
}

///|
test "malformed \\pos degrades to Unknown with diagnostic, not a crash" {
  let doc = @moonass.parse(
    "[Events]\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
    "Dialogue: 0,0:00:00.00,0:00:02.00,Default,,0,0,0,,{\\pos(left,top)}x\n",
  )
  let e = doc.events[0]
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([@moonass.Tag::Unknown("pos", "left,top")]),
  )
  assert_true(doc.diagnostics.length() >= 1)
}

///|
test "unclosed '{' kept as literal text with diagnostic" {
  let doc = @moonass.parse(
    "[Events]\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
    "Dialogue: 0,0:00:00.00,0:00:02.00,Default,,0,0,0,,{\\pos(1,2)never closed\n",
  )
  assert_true(doc.diagnostics.length() >= 1)
  assert_eq(@moonass.plain_text(doc.events[0]), "{\\pos(1,2)never closed")
}

///|
test "Chinese text runs preserved verbatim" {
  let e = one_event(
    "{\\pos(960,900)\\fad(100,100)}死人，会自己走路，还会敲门",
  )
  assert_eq(
    e.runs[1],
    @moonass.Run::Text("死人，会自己走路，还会敲门"),
  )
  assert_eq(@moonass.plain_text(e), "死人，会自己走路，还会敲门")
  assert_eq(@moonass.count_override_tags(e), 2)
}

///|
test "\\N hard break, \\n soft break, \\h hard space" {
  let e = one_event("line one\\Nline two\\nsoft\\hspace")
  assert_eq(e.runs[0], @moonass.Run::Text("line one"))
  assert_eq(e.runs[1], @moonass.Run::HardBreak)
  assert_eq(e.runs[2], @moonass.Run::Text("line two"))
  assert_eq(e.runs[3], @moonass.Run::SoftBreak)
  assert_eq(e.runs[4], @moonass.Run::Text("soft"))
  assert_eq(e.runs[5], @moonass.Run::HardSpace)
  assert_eq(e.runs[6], @moonass.Run::Text("space"))
  assert_eq(@moonass.plain_text(e), "line one\nline two soft space")
}

///|
test "\\fn font name with spaces, \\fs size" {
  let e = one_event("{\\fnMicrosoft YaHei\\fs36}text")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::FontName("Microsoft YaHei"),
      @moonass.Tag::FontSize(36.0),
    ]),
  )
}

///|
test "colour and alpha tags by slot" {
  let e = one_event("{\\c&H0000FF&\\3c&H00FF00&\\alpha&H80&\\3a&H40&}x")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::ColourTag(1, { r: 255, g: 0, b: 0, alpha: 0, }),
      @moonass.Tag::ColourTag(3, { r: 0, g: 255, b: 0, alpha: 0, }),
      @moonass.Tag::AlphaTag(0, 128),
      @moonass.Tag::AlphaTag(3, 64),
    ]),
  )
}

///|
test "\\clip rect, \\iclip vector drawing" {
  let e = one_event("{\\clip(0,0,960,1080)}x")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([@moonass.Tag::ClipRect(false, 0.0, 0.0, 960.0, 1080.0)]),
  )
  let e2 = one_event("{\\iclip(2,m 0 0 l 100 100)}x")
  assert_eq(
    e2.runs[0],
    @moonass.Run::Tags([@moonass.Tag::ClipDrawing(true, 2, "m 0 0 l 100 100")]),
  )
}

///|
test "\\r reset bare and named" {
  let e = one_event("{\\b1}bold{\\r}plain{\\rSign}sign")
  assert_eq(e.runs[2], @moonass.Run::Tags([@moonass.Tag::Reset("")]))
  assert_eq(e.runs[4], @moonass.Run::Tags([@moonass.Tag::Reset("Sign")]))
}

///|
test "weight and toggle tags, border/shadow/blur" {
  let e = one_event("{\\b700\\i1\\u1\\s0\\bord3\\shad2\\blur1.5\\be2}x")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::Bold(700),
      @moonass.Tag::Italic(true),
      @moonass.Tag::Underline(true),
      @moonass.Tag::Strikeout(false),
      @moonass.Tag::BorderWidth(3.0),
      @moonass.Tag::ShadowDepth(2.0),
      @moonass.Tag::Blur(1.5),
      @moonass.Tag::EdgeBlur(2.0),
    ]),
  )
}

///|
test "rotation, scale, origin, wrap override" {
  let e = one_event("{\\frz-15\\frx10\\fscx120\\fscy80\\org(960,540)\\q2}x")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::RotateZ(-15.0),
      @moonass.Tag::RotateX(10.0),
      @moonass.Tag::ScaleX(120.0),
      @moonass.Tag::ScaleY(80.0),
      @moonass.Tag::Origin(960.0, 540.0),
      @moonass.Tag::WrapStyleTag(2),
    ]),
  )
}

///|
test "find_style exact and case-insensitive" {
  let doc = @moonass.parse(sample_doc())
  assert_eq(@moonass.find_style(doc, "Sign").unwrap().alignment, 8)
  assert_eq(@moonass.find_style(doc, "default").unwrap().font_size, 48.0)
  assert_true(@moonass.find_style(doc, "Missing") is None)
}

///|
test "BOM and CRLF input parse cleanly" {
  let doc = @moonass.parse(
    "\u{FEFF}[Script Info]\r\nPlayResX: 1280\r\nPlayResY: 720\r\n" +
    "[Events]\r\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\r\n" +
    "Dialogue: 0,0:00:00.00,0:00:01.00,Default,,0,0,0,,hi\r\n",
  )
  assert_eq(doc.info.play_res_x, 1280)
  assert_eq(doc.info.play_res_y, 720)
  assert_eq(doc.events.length(), 1)
  assert_eq(doc.events[0].text, "hi")
}

///|
test "event before Format uses defaults with diagnostic; short style too" {
  let doc = @moonass.parse(
    "[V4+ Styles]\n" +
    "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding\n" +
    "Style: OnlyName\n" +
    "[Events]\n" +
    "Dialogue: 0,0:00:00.00,0:00:01.00,Default,,0,0,0,,no format line\n",
  )
  assert_eq(doc.styles.length(), 1)
  assert_eq(doc.styles[0].name, "OnlyName")
  assert_eq(doc.events.length(), 1)
  assert_eq(doc.events[0].text, "no format line")
  assert_true(doc.diagnostics.length() >= 2)
}

///|
test "lossless vs lossy: tags counted, plain text is what extraction keeps" {
  let e = one_event(
    "{\\an8\\pos(960,80)\\fad(150,150)\\t(0,800,\\fscx130)\\1c&H0000FF&}标题字幕",
  )
  // an8, pos, fad, t(+1 inner), 1c = 6 tags a cue extractor would drop
  assert_eq(@moonass.count_override_tags(e), 6)
  assert_eq(@moonass.plain_text(e), "标题字幕")
  assert_eq(e.runs.length(), 2)
}

///|
test "empty and junk documents do not crash" {
  let doc = @moonass.parse("")
  assert_eq(doc.events.length(), 0)
  assert_eq(doc.styles.length(), 0)
  let doc2 = @moonass.parse("not a subtitle\n{{{\\")
  assert_eq(doc2.events.length(), 0)
  assert_true(doc2.diagnostics.length() >= 1)
}

///|
test "chained transforms and karaoke syllables keep every timing" {
  // Sign-style chained \t animations: two Transform nodes, inner tags
  // counted recursively (2 outer + 4 inner = 6).
  let e = one_event(
    "{\\pos(1620,120)\\t(0,600,\\fscx120\\fscy120)\\t(600,1200,\\fscx100\\fscy100)}雾桥镇",
  )
  assert_eq(@moonass.count_override_tags(e), 7)
  assert_eq(@moonass.plain_text(e), "雾桥镇")
  // Karaoke: seven syllables, durations preserved in centiseconds.
  let k = one_event(
    "{\\k45}雾{\\k40}起{\\k50}桥{\\k45}边{\\k60}灯{\\k55}未{\\k70}眠",
  )
  assert_eq(@moonass.count_override_tags(k), 7)
  assert_eq(@moonass.plain_text(k), "雾起桥边灯未眠")
  assert_eq(k.runs[0], @moonass.Run::Tags([@moonass.Tag::Karaoke(0, 45)]))
  assert_eq(k.runs[12], @moonass.Run::Tags([@moonass.Tag::Karaoke(0, 70)]))
}

///|
test "drawing mode level and clip drawing scale are preserved" {
  let e = one_event("{\\p2}m 0 0 l 240 0 240 16 0 16{\\p0}after")
  assert_eq(e.runs[0], @moonass.Run::Tags([@moonass.Tag::DrawingMode(2)]))
  assert_true(e.runs[1] is @moonass.Run::Drawing(_))
  assert_eq(@moonass.plain_text(e), "after")
  let c = one_event("{\\clip(m 0 0 l 50 50)}x")
  assert_eq(
    c.runs[0],
    @moonass.Run::Tags([@moonass.Tag::ClipDrawing(false, 1, "m 0 0 l 50 50")]),
  )
}

///|
test "style inheritance fields: scale, angle, margins, border style" {
  let doc = @moonass.parse(sample_doc())
  let sign = @moonass.find_style(doc, "Sign").unwrap()
  assert_eq(sign.font_name, "Microsoft YaHei")
  assert_eq(sign.italic, true)
  assert_eq(sign.alignment, 8)
  let def = @moonass.find_style(doc, "Default").unwrap()
  assert_eq(def.bold, true)
  assert_eq(def.scale_x, 100.0)
  assert_eq(def.outline, 2.5)
  assert_eq(def.margin_v, 20)
  assert_eq(def.encoding, 1)
}

///|
test "multiple malformed lines: diagnostics accumulate, good events survive" {
  let doc = @moonass.parse(
    "[Events]\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
    "Dialogue: broken line without enough fields\n" +
    "Dialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,first good\n" +
    "Dialogue: 0,notatime,0:00:03.00,Default,,0,0,0,,bad time kept\n" +
    "Dialogue: 0,0:00:04.00,0:00:05.00,Default,,0,0,0,,{\\pos(bad)}still here\n",
  )
  assert_true(doc.diagnostics.length() >= 2)
  let texts : Array[String] = []
  for event in doc.events {
    texts.push(@moonass.plain_text(event))
  }
  assert_true(texts.contains("first good"))
  assert_true(texts.contains("still here"))
}

///|
test "negative and fractional tag values parse exactly" {
  let e = one_event("{\\pos(-10.5,20.25)\\frz-7.5\\fsp-1.5\\bord0.5}x")
  assert_eq(
    e.runs[0],
    @moonass.Run::Tags([
      @moonass.Tag::Pos(-10.5, 20.25),
      @moonass.Tag::RotateZ(-7.5),
      @moonass.Tag::LetterSpacing(-1.5),
      @moonass.Tag::BorderWidth(0.5),
    ]),
  )
}

///|
test "event layer, effect and margins survive parsing" {
  let doc = @moonass.parse(
    "[Events]\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
    "Dialogue: 3,0:00:01.00,0:00:02.00,Sign,actor,11,22,33,Scroll up,layered\n",
  )
  let e = doc.events[0]
  assert_eq(e.layer, 3)
  assert_eq(e.name, "actor")
  assert_eq(e.margin_l, 11)
  assert_eq(e.margin_r, 22)
  assert_eq(e.margin_v, 33)
  assert_eq(e.effect, "Scroll up")
  assert_eq(e.start_ms, 1000)
  assert_eq(e.end_ms, 2000)
}

///|
test "unknown vendor tags interleaved with known tags stay in order" {
  let e = one_event("{\\pos(1,2)\\vendorX(abc)\\fad(10,20)}x")
  assert_eq(@moonass.count_override_tags(e), 3)
  match e.runs[0] {
    @moonass.Run::Tags(tags) => {
      assert_eq(tags.length(), 3)
      assert_true(tags[1] is @moonass.Tag::Unknown(_, _))
    }
    _ => assert_true(false)
  }
}

///|
test "duration_ms, karaoke_total_ms and events_at frame query" {
  let doc = @moonass.parse(
    "[Events]\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
    "Dialogue: 0,0:00:01.00,0:00:04.00,Karaoke,,0,0,0,,{\\k45}雾{\\k40}起{\\k50}桥\n" +
    "Dialogue: 1,0:00:02.00,0:00:03.00,Sign,,0,0,0,,{\\pos(1,2)}牌子\n" +
    "Comment: 0,0:00:01.00,0:00:04.00,Default,,0,0,0,,never renders\n",
  )
  assert_eq(@moonass.duration_ms(doc.events[0]), 3000)
  // (45 + 40 + 50) centiseconds = 1350 ms
  assert_eq(@moonass.karaoke_total_ms(doc.events[0]), 1350)
  assert_eq(@moonass.karaoke_total_ms(doc.events[1]), 0)
  // At 2.5s both dialogues are active; the comment is excluded.
  assert_eq(@moonass.events_at(doc, 2500).length(), 2)
  // End is exclusive, start inclusive.
  assert_eq(@moonass.events_at(doc, 1000).length(), 1)
  assert_eq(@moonass.events_at(doc, 4000).length(), 0)
  assert_eq(@moonass.events_at(doc, 500).length(), 0)
}
