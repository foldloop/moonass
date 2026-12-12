///|
/// moonass demo CLI.
///
/// Parses an embedded comic-drama .ass fragment (the same content as
/// examples/comic-drama.ass) and prints, per event, the plain text a
/// lossy cue extractor would keep next to the number of override tags
/// moonass preserves in its AST. That contrast is the project in one
/// screen: cue extraction answers "start/end/text", moonass keeps the
/// semantics needed to answer "what does this frame look like".
///
/// Run: moon run cmd/main --target native

///|
fn sample() -> String {
  "[Script Info]\n" +
  "Title: 雾桥夜话 第1集（示例）\n" +
  "ScriptType: v4.00+\n" +
  "PlayResX: 1920\n" +
  "PlayResY: 1080\n" +
  "WrapStyle: 0\n" +
  "ScaledBorderAndShadow: yes\n" +
  "\n" +
  "[V4+ Styles]\n" +
  "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding\n" +
  "Style: Default,Source Han Sans SC,54,&H00FFFFFF,&H000000FF,&H00000000,&H64000000,0,0,0,0,100,100,0,0,1,3,1,2,60,60,48,1\n" +
  "Style: Title,Source Han Sans SC,96,&H00E8F4FF,&H000000FF,&H00331A00,&H96000000,-1,0,0,0,100,100,4,0,1,5,2,5,40,40,40,1\n" +
  "Style: Karaoke,Source Han Sans SC,60,&H0000D7FF,&H00FFFFFF,&H00222222,&H64000000,-1,0,0,0,100,100,2,0,1,3,1,2,60,60,90,1\n" +
  "Style: Sign,Source Han Sans SC,44,&H00FFF2CC,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,3,2,0,8,30,30,30,1\n" +
  "\n" +
  "[Events]\n" +
  "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
  "Comment: 0,0:00:00.00,0:00:10.00,Default,,0,0,0,,示例注释行\n" +
  "Dialogue: 0,0:00:00.50,0:00:03.50,Title,,0,0,0,,{\\pos(960,420)\\fad(400,400)\\blur2}雾桥夜话\n" +
  "Dialogue: 0,0:00:03.60,0:00:06.20,Default,旁白,0,0,0,,{\\fad(200,200)}死人，会自己走路，还会敲门。\n" +
  "Dialogue: 1,0:00:09.10,0:00:12.00,Sign,,0,0,0,,{\\pos(1620,120)\\t(0,600,\\fscx120\\fscy120)\\t(600,1200,\\fscx100\\fscy100)}雾桥镇 · 子时\n" +
  "Dialogue: 0,0:00:12.10,0:00:16.00,Karaoke,,0,0,0,,{\\k45}雾{\\k40}起{\\k50}桥{\\k45}边{\\k60}灯{\\k55}未{\\k70}眠\n" +
  "Dialogue: 0,0:00:19.60,0:00:23.00,Default,,0,0,0,,{\\pos(960,540)\\fs64\\c&H0000FF&\\bord4}不要回头\n" +
  "Dialogue: 2,0:00:23.10,0:00:25.00,Default,,0,0,0,,{\\p1\\pos(120,120)\\c&H00FFFFFF&}m 0 0 l 120 0 l 120 8 l 0 8{\\p0}\n"
}

///|
fn main {
  let doc = @moonass.parse(sample())
  println("moonass demo - lossless AST vs lossy cue extraction")
  println(
    "PlayRes " +
    doc.info.play_res_x.to_string() +
    "x" +
    doc.info.play_res_y.to_string() +
    ", styles: " +
    doc.styles.length().to_string() +
    ", events: " +
    doc.events.length().to_string() +
    ", diagnostics: " +
    doc.diagnostics.length().to_string(),
  )
  println("")
  let mut total_tags = 0
  for event in doc.events {
    let tags = @moonass.count_override_tags(event)
    total_tags += tags
    let kind = match event.kind {
      @moonass.EventKind::Dialogue => "Dialogue"
      @moonass.EventKind::Comment => "Comment "
    }
    println(
      kind +
      " [" +
      event.style +
      "] tags preserved: " +
      tags.to_string() +
      " | plain text kept by extraction: " +
      @moonass.plain_text(event),
    )
  }
  println("")
  println("Total override tags preserved by moonass: " + total_tags.to_string())
  println("A cue extractor would keep only the plain-text column.")
}
