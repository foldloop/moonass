///|
/// moonass spike — Week 1: ASS/SSA parser + override-tag AST.
///
/// moonass is a pure-MoonBit ASS/SSA subtitle *compiler / layout engine*
/// (the libass position): it answers "what does this subtitle look like on
/// this frame", not "is this subtitle file well-formed". Parsing here is
/// foundation only, and it is deliberately *lossless*: styles, PlayRes,
/// every override tag (known or unknown), drawing commands and karaoke
/// timings are preserved in a typed AST for the Week 2 state-machine
/// evaluator. Nothing is stripped to plain text.
///
/// Pure MoonBit, no FFI, no external dependencies: the same code runs on
/// wasm-gc / js / native.

///|
/// An ASS colour. ASS stores colours as &HAABBGGRR where the alpha byte is
/// inverted versus most graphics APIs: alpha = 0 is fully opaque,
/// alpha = 255 is fully transparent. We keep the raw ASS alpha byte so
/// round-tripping is exact; renderers convert with `255 - alpha`.
#derive(Debug, Eq)
pub(all) struct Colour {
  r : Int32
  g : Int32
  b : Int32
  alpha : Int32
}

///|
/// The [Script Info] fields the layout engine needs, plus every other
/// key/value pair preserved verbatim in `extra` (lossless).
#derive(Debug, Eq)
pub(all) struct ScriptInfo {
  title : String
  script_type : String
  play_res_x : Int32
  play_res_y : Int32
  wrap_style : Int32
  scaled_border_and_shadow : Bool
  extra : Array[(String, String)]
}

///|
/// One [V4+ Styles] Style line, fully typed. Field order in the file is
/// driven by the Format line; this struct is order-independent.
#derive(Debug, Eq)
pub(all) struct Style {
  name : String
  font_name : String
  font_size : Double
  primary_colour : Colour
  secondary_colour : Colour
  outline_colour : Colour
  back_colour : Colour
  bold : Bool
  italic : Bool
  underline : Bool
  strikeout : Bool
  scale_x : Double
  scale_y : Double
  spacing : Double
  angle : Double
  border_style : Int32
  outline : Double
  shadow : Double
  alignment : Int32
  margin_l : Int32
  margin_r : Int32
  margin_v : Int32
  encoding : Int32
}

///|
/// A single override tag from a {...} block, typed. Unknown tags are
/// preserved as `Unknown(name, raw_args)` — never silently dropped. That
/// losslessness is the core differentiator from cue-extraction tools.
#derive(Debug, Eq)
pub(all) enum Tag {
  /// \pos(x,y)
  Pos(Double, Double)
  /// \move(x1,y1,x2,y2[,t1,t2]) — times in ms, None = whole event
  Move(Double, Double, Double, Double, Int32?, Int32?)
  /// \fad(fade_in_ms, fade_out_ms)
  Fad(Int32, Int32)
  /// \fade(a1,a2,a3,t1,t2,t3,t4) — alphas then times in ms
  Fade(Int32, Int32, Int32, Int32, Int32, Int32, Int32)
  /// \t([t1,t2[,accel],]tags...) — times in ms relative to event start,
  /// accel defaults to 1.0; inner tags are a nested AST
  Transform(Int32?, Int32?, Double, Array[Tag])
  /// Karaoke: kind 0 = \k (fill), 1 = \kf / \K (sweep), 2 = \ko (outline);
  /// duration in centiseconds as written in the file
  Karaoke(Int32, Int32)
  /// \pN — drawing mode level; 0 = back to text, >0 = vector drawing,
  /// coordinates are scaled by 2^(N-1)
  DrawingMode(Int32)
  /// \anN — numpad alignment 1-9
  Alignment(Int32)
  /// \aN — legacy SSA alignment (1-3 bottom, 5-7 top, 9-11 middle)
  LegacyAlignment(Int32)
  /// \bN — 0/1 toggle or font weight 100-900, kept raw
  Bold(Int32)
  /// \iN
  Italic(Bool)
  /// \uN
  Underline(Bool)
  /// \sN
  Strikeout(Bool)
  /// \fsN
  FontSize(Double)
  /// \fnName
  FontName(String)
  /// \feN — font encoding
  FontEncoding(Int32)
  /// \fspN — letter spacing
  LetterSpacing(Double)
  /// \c / \1c-\4c — slot 1..4 (\c means slot 1)
  ColourTag(Int32, Colour)
  /// \alpha / \1a-\4a — slot 0 = all slots, else 1..4; raw ASS alpha byte
  AlphaTag(Int32, Int32)
  /// \bordN
  BorderWidth(Double)
  /// \shadN
  ShadowDepth(Double)
  /// \blurN
  Blur(Double)
  /// \beN — edge blur strength
  EdgeBlur(Double)
  /// \frxN / \fryN / \frzN / \frN (= frz, kept distinct for losslessness)
  RotateX(Double)
  RotateY(Double)
  RotateZ(Double)
  Rotate(Double)
  /// \fscxN / \fscyN — percent
  ScaleX(Double)
  ScaleY(Double)
  /// \faxN / \fayN — shear
  ShearX(Double)
  ShearY(Double)
  /// \clip(x1,y1,x2,y2) / \iclip(...) — inverse flag first
  ClipRect(Bool, Double, Double, Double, Double)
  /// \clip([scale,]drawing) / \iclip(...) — inverse, scale, raw path text
  ClipDrawing(Bool, Int32, String)
  /// \org(x,y) — rotation origin
  Origin(Double, Double)
  /// \qN — wrap style override
  WrapStyleTag(Int32)
  /// \r[StyleName] — reset to event style ("") or named style
  Reset(String)
  /// Any tag we do not model yet: name and raw argument text, preserved
  Unknown(String, String)
}

///|
/// One piece of an event's text: literal text, a break, a block of
/// override tags, or vector-drawing commands (text following \pN).
#derive(Debug, Eq)
pub(all) enum Run {
  Text(String)
  /// \N — hard line break
  HardBreak
  /// \n — soft line break (only breaks when wrapping allows)
  SoftBreak
  /// \h — hard (non-breaking) space
  HardSpace
  Tags(Array[Tag])
  /// Drawing commands after \pN (m/l/b/s/p/c coordinate text), raw
  Drawing(String)
}

///|
#derive(Debug, Eq)
pub(all) enum EventKind {
  Dialogue
  Comment
}

///|
/// One [Events] Dialogue/Comment line. `text` is the raw text field;
/// `runs` is its lossless AST.
#derive(Debug, Eq)
pub(all) struct Event {
  kind : EventKind
  layer : Int32
  start_ms : Int32
  end_ms : Int32
  style : String
  name : String
  margin_l : Int32
  margin_r : Int32
  margin_v : Int32
  effect : String
  text : String
  runs : Array[Run]
}

///|
/// A non-fatal parse problem. Parsing always continues past these.
#derive(Debug, Eq)
pub(all) struct Diagnostic {
  line : Int32
  message : String
}

///|
#derive(Debug, Eq)
pub(all) struct Document {
  info : ScriptInfo
  styles : Array[Style]
  events : Array[Event]
  diagnostics : Array[Diagnostic]
}

///|
/// --- small string helpers (char-based, so CJK / surrogate pairs are safe)

///|
fn slice_str(chars : Array[Char], start : Int32, end : Int32) -> String {
  let sb = StringBuilder()
  let mut i = start
  while i < end && i < chars.length() {
    if i >= 0 {
      sb.write_char(chars[i])
    }
    i += 1
  }
  sb.to_string()
}

///|
fn is_space(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\r'
}

///|
fn trim_str(s : String) -> String {
  let chars = s.to_array()
  let mut a = 0
  let mut b = chars.length()
  while a < b && is_space(chars[a]) {
    a += 1
  }
  while b > a && is_space(chars[b - 1]) {
    b -= 1
  }
  slice_str(chars, a, b)
}

///|
fn lower_str(s : String) -> String {
  let sb = StringBuilder()
  for c in s.to_array() {
    sb.write_char(c.to_ascii_lowercase())
  }
  sb.to_string()
}

///|
fn starts_with_ci(s : String, prefix : String) -> Bool {
  let a = s.to_array()
  let b = prefix.to_array()
  if a.length() < b.length() {
    return false
  }
  for i in 0..<b.length() {
    if a[i].to_ascii_lowercase() != b[i].to_ascii_lowercase() {
      return false
    }
  }
  true
}

///|
/// Split on `sep`, producing at most `limit` parts (limit <= 0 = no limit).
/// The last part keeps any remaining separators — this is what lets event
/// text contain commas.
fn split_limit(s : String, sep : Char, limit : Int32) -> Array[String] {
  let chars = s.to_array()
  let parts : Array[String] = []
  let mut start = 0
  let mut i = 0
  while i < chars.length() {
    if chars[i] == sep && (limit <= 0 || parts.length() < limit - 1) {
      parts.push(slice_str(chars, start, i))
      start = i + 1
    }
    i += 1
  }
  parts.push(slice_str(chars, start, chars.length()))
  parts
}

///|
fn parse_int_str(s : String) -> Int32? {
  let chars = trim_str(s).to_array()
  if chars.length() == 0 {
    return None
  }
  let mut i = 0
  let mut neg = false
  if chars[0] == '-' || chars[0] == '+' {
    neg = chars[0] == '-'
    i = 1
  }
  if i >= chars.length() {
    return None
  }
  let mut v = 0
  let mut any = false
  while i < chars.length() {
    let c = chars[i]
    if c.is_ascii_digit() {
      v = v * 10 + (c.to_int() - '0'.to_int())
      any = true
      i += 1
    } else if c == '.' {
      // ASS sometimes writes integers as "2.00" (margins); accept and cut
      break
    } else {
      return None
    }
  }
  if !any {
    return None
  }
  Some(if neg { -v } else { v })
}

///|
fn parse_double_str(s : String) -> Double? {
  let chars = trim_str(s).to_array()
  if chars.length() == 0 {
    return None
  }
  let mut i = 0
  let mut neg = false
  if chars[0] == '-' || chars[0] == '+' {
    neg = chars[0] == '-'
    i = 1
  }
  let mut v = 0.0
  let mut any = false
  while i < chars.length() && chars[i].is_ascii_digit() {
    v = v * 10.0 + (chars[i].to_int() - '0'.to_int()).to_double()
    any = true
    i += 1
  }
  if i < chars.length() && chars[i] == '.' {
    i += 1
    let mut scale = 0.1
    while i < chars.length() && chars[i].is_ascii_digit() {
      v += (chars[i].to_int() - '0'.to_int()).to_double() * scale
      scale = scale / 10.0
      any = true
      i += 1
    }
  }
  if i != chars.length() || !any {
    return None
  }
  Some(if neg { -v } else { v })
}

///|
fn hex_val(c : Char) -> Int32 {
  if c >= '0' && c <= '9' {
    c.to_int() - '0'.to_int()
  } else if c >= 'a' && c <= 'f' {
    c.to_int() - 'a'.to_int() + 10
  } else if c >= 'A' && c <= 'F' {
    c.to_int() - 'A'.to_int() + 10
  } else {
    -1
  }
}

///|
/// Parse an ASS colour: &HAABBGGRR, &HBBGGRR (alpha = 0), with or without
/// the trailing &, or a bare hex / decimal integer in the same byte order.
/// Returns None on anything else.
pub fn parse_colour(s : String) -> Colour? {
  let t = trim_str(s)
  let chars = t.to_array()
  let mut i = 0
  if i < chars.length() && chars[i] == '&' {
    i += 1
  }
  if i < chars.length() && (chars[i] == 'H' || chars[i] == 'h') {
    i += 1
  }
  let mut v = 0
  let mut digits = 0
  while i < chars.length() {
    let c = chars[i]
    if c == '&' && digits > 0 {
      break
    }
    let h = hex_val(c)
    if h < 0 {
      return None
    }
    v = v * 16 + h
    digits += 1
    i += 1
  }
  if digits == 0 || digits > 8 {
    return None
  }
  // byte order in the packed value is A A B B G G R R (alpha high byte)
  Some({
    r: v & 0xFF,
    g: (v >> 8) & 0xFF,
    b: (v >> 16) & 0xFF,
    alpha: (v >> 24) & 0xFF,
  })
}

///|
/// Parse an ASS alpha value: &HAA or &HAA& (also bare hex). 0 = opaque.
fn parse_alpha(s : String) -> Int32? {
  match parse_colour(s) {
    Some(c) => Some(c.r)
    None => None
  }
}

///|
/// Parse an ASS timestamp H:MM:SS.cc into milliseconds. Also accepts
/// MM:SS.cc and a missing fractional part. Returns None if malformed.
pub fn parse_time_ms(s : String) -> Int32? {
  let parts = split_limit(trim_str(s), ':', 0)
  if parts.length() < 2 || parts.length() > 3 {
    return None
  }
  let sec_parts = split_limit(parts[parts.length() - 1], '.', 0)
  if sec_parts.length() > 2 {
    return None
  }
  let sec = parse_int_str(sec_parts[0]).unwrap_or(-1)
  let mut cs = 0
  if sec_parts.length() == 2 {
    let frac = trim_str(sec_parts[1])
    let fchars = frac.to_array()
    if fchars.length() == 0 || fchars.length() > 3 {
      return None
    }
    let fv = parse_int_str(frac).unwrap_or(-1)
    if fv < 0 {
      return None
    }
    cs = match fchars.length() {
      1 => fv * 100
      2 => fv * 10
      _ => fv
    }
  }
  let min = parse_int_str(parts[parts.length() - 2]).unwrap_or(-1)
  let hour = if parts.length() == 3 {
    parse_int_str(parts[0]).unwrap_or(-1)
  } else {
    0
  }
  if hour < 0 || min < 0 || sec < 0 {
    return None
  }
  Some(((hour * 60 + min) * 60 + sec) * 1000 + cs)
}

///|
/// --- override-tag parsing -------------------------------------------------
/// A {...} block is a sequence of \tag[args]. Argument forms:
///   \pos(100,200)   parenthesised, comma-separated
///   \an8  \bord2.5  bare number directly after the name
///   \c&H0000FF&     bare colour / alpha
///   \fnArial        bare name to end of tag (\fn, \r only)
/// Anything we cannot type becomes Unknown(name, raw) — preserved, and a
/// diagnostic is recorded by the caller-facing wrapper.

///|
fn is_tag_letter(c : Char) -> Bool {
  c.is_ascii_alphabetic()
}

///|
/// Split parenthesised args on top-level commas (nested parens kept).
fn split_args(s : String) -> Array[String] {
  let chars = s.to_array()
  let parts : Array[String] = []
  let mut depth = 0
  let mut start = 0
  for i in 0..<chars.length() {
    match chars[i] {
      '(' => depth += 1
      ')' => depth -= 1
      ',' =>
        if depth == 0 {
          parts.push(trim_str(slice_str(chars, start, i)))
          start = i + 1
        }
      _ => ()
    }
  }
  parts.push(trim_str(slice_str(chars, start, chars.length())))
  parts
}

///|
fn arg_double(args : Array[String], i : Int32) -> Double? {
  if i < args.length() {
    parse_double_str(args[i])
  } else {
    None
  }
}

///|
fn arg_int(args : Array[String], i : Int32) -> Int32? {
  if i < args.length() {
    parse_int_str(args[i])
  } else {
    None
  }
}

///|
/// Type one tag. `raw` is the argument text without parentheses for
/// parenthesised tags, or the bare argument otherwise. Returns the tag;
/// malformed known tags degrade to Unknown so nothing is lost.
fn type_tag(
  name : String,
  raw : String,
  parenthesised : Bool,
  diags : Array[String],
) -> Tag {
  let unknown = Tag::Unknown(name, raw)
  // numeric bare-arg tags share one shape
  let num = parse_double_str(raw)
  let int = parse_int_str(raw)
  match name {
    "pos" if parenthesised => {
      let a = split_args(raw)
      match (arg_double(a, 0), arg_double(a, 1)) {
        (Some(x), Some(y)) => Tag::Pos(x, y)
        _ => {
          diags.push("malformed \\pos(" + raw + ")")
          unknown
        }
      }
    }
    "move" if parenthesised => {
      let a = split_args(raw)
      match
        (arg_double(a, 0), arg_double(a, 1), arg_double(a, 2), arg_double(a, 3)) {
        (Some(x1), Some(y1), Some(x2), Some(y2)) =>
          Tag::Move(x1, y1, x2, y2, arg_int(a, 4), arg_int(a, 5))
        _ => {
          diags.push("malformed \\move(" + raw + ")")
          unknown
        }
      }
    }
    "org" if parenthesised => {
      let a = split_args(raw)
      match (arg_double(a, 0), arg_double(a, 1)) {
        (Some(x), Some(y)) => Tag::Origin(x, y)
        _ => unknown
      }
    }
    "fad" if parenthesised => {
      let a = split_args(raw)
      match (arg_int(a, 0), arg_int(a, 1)) {
        (Some(t1), Some(t2)) => Tag::Fad(t1, t2)
        _ => unknown
      }
    }
    "fade" if parenthesised => {
      let a = split_args(raw)
      match
        (
          arg_int(a, 0),
          arg_int(a, 1),
          arg_int(a, 2),
          arg_int(a, 3),
          arg_int(a, 4),
          arg_int(a, 5),
          arg_int(a, 6),
        ) {
        (Some(a1), Some(a2), Some(a3), Some(t1), Some(t2), Some(t3), Some(t4)) =>
          Tag::Fade(a1, a2, a3, t1, t2, t3, t4)
        _ => unknown
      }
    }
    "t" if parenthesised => {
      // \t([t1,t2[,accel],]\tag\tag...) — numeric prefix before first '\'
      let chars = raw.to_array()
      let mut bs = -1
      for i in 0..<chars.length() {
        if chars[i] == '\\' && bs < 0 {
          bs = i
        }
      }
      if bs < 0 {
        diags.push("malformed \\t(" + raw + "): no inner tags")
        unknown
      } else {
        let prefix = trim_str(slice_str(chars, 0, bs))
        let inner = slice_str(chars, bs, chars.length())
        let nums = if prefix == "" {
          []
        } else {
          // prefix ends with a comma when present: "0,500," / "0,500,1.5,"
          let p = split_args(prefix)
          let out : Array[String] = []
          for x in p {
            if x != "" {
              out.push(x)
            }
          }
          out
        }
        let inner_tags = parse_tag_block(inner, diags)
        match nums.length() {
          0 => Tag::Transform(None, None, 1.0, inner_tags)
          1 =>
            match parse_double_str(nums[0]) {
              Some(accel) => Tag::Transform(None, None, accel, inner_tags)
              None => unknown
            }
          2 =>
            match (parse_int_str(nums[0]), parse_int_str(nums[1])) {
              (Some(t1), Some(t2)) =>
                Tag::Transform(Some(t1), Some(t2), 1.0, inner_tags)
              _ => unknown
            }
          _ =>
            match
              (
                parse_int_str(nums[0]),
                parse_int_str(nums[1]),
                parse_double_str(nums[2]),
              ) {
              (Some(t1), Some(t2), Some(accel)) =>
                Tag::Transform(Some(t1), Some(t2), accel, inner_tags)
              _ => unknown
            }
        }
      }
    }
    "clip" | "iclip" if parenthesised => {
      let inverse = name == "iclip"
      let a = split_args(raw)
      if a.length() == 4 {
        match
          (
            arg_double(a, 0),
            arg_double(a, 1),
            arg_double(a, 2),
            arg_double(a, 3),
          ) {
          (Some(x1), Some(y1), Some(x2), Some(y2)) =>
            Tag::ClipRect(inverse, x1, y1, x2, y2)
          _ => Tag::ClipDrawing(inverse, 1, raw)
        }
      } else if a.length() >= 2 {
        // \clip(scale, drawing...) — drawing text may contain commas in
        // theory; rejoin everything after the scale verbatim
        match parse_int_str(a[0]) {
          Some(scale) => {
            let chars = raw.to_array()
            let mut comma = -1
            for i in 0..<chars.length() {
              if chars[i] == ',' && comma < 0 {
                comma = i
              }
            }
            Tag::ClipDrawing(
              inverse,
              scale,
              trim_str(slice_str(chars, comma + 1, chars.length())),
            )
          }
          None => Tag::ClipDrawing(inverse, 1, raw)
        }
      } else {
        Tag::ClipDrawing(inverse, 1, raw)
      }
    }
    "k" =>
      match int {
        Some(d) => Tag::Karaoke(0, d)
        None => unknown
      }
    "kf" | "K" =>
      match int {
        Some(d) => Tag::Karaoke(1, d)
        None => unknown
      }
    "ko" =>
      match int {
        Some(d) => Tag::Karaoke(2, d)
        None => unknown
      }
    "p" =>
      match int {
        Some(n) => Tag::DrawingMode(n)
        None => unknown
      }
    "an" =>
      match int {
        Some(n) => Tag::Alignment(n)
        None => unknown
      }
    "a" =>
      match int {
        Some(n) => Tag::LegacyAlignment(n)
        None => unknown
      }
    "b" =>
      match int {
        Some(n) => Tag::Bold(n)
        None => unknown
      }
    "i" =>
      match int {
        Some(n) => Tag::Italic(n != 0)
        None => unknown
      }
    "u" =>
      match int {
        Some(n) => Tag::Underline(n != 0)
        None => unknown
      }
    "s" =>
      match int {
        Some(n) => Tag::Strikeout(n != 0)
        None => unknown
      }
    "fs" =>
      match num {
        Some(n) => Tag::FontSize(n)
        None => unknown
      }
    "fn" => Tag::FontName(trim_str(raw))
    "fe" =>
      match int {
        Some(n) => Tag::FontEncoding(n)
        None => unknown
      }
    "fsp" =>
      match num {
        Some(n) => Tag::LetterSpacing(n)
        None => unknown
      }
    "bord" =>
      match num {
        Some(n) => Tag::BorderWidth(n)
        None => unknown
      }
    "shad" =>
      match num {
        Some(n) => Tag::ShadowDepth(n)
        None => unknown
      }
    "blur" =>
      match num {
        Some(n) => Tag::Blur(n)
        None => unknown
      }
    "be" =>
      match num {
        Some(n) => Tag::EdgeBlur(n)
        None => unknown
      }
    "frx" =>
      match num {
        Some(n) => Tag::RotateX(n)
        None => unknown
      }
    "fry" =>
      match num {
        Some(n) => Tag::RotateY(n)
        None => unknown
      }
    "frz" =>
      match num {
        Some(n) => Tag::RotateZ(n)
        None => unknown
      }
    "fr" =>
      match num {
        Some(n) => Tag::Rotate(n)
        None => unknown
      }
    "fscx" =>
      match num {
        Some(n) => Tag::ScaleX(n)
        None => unknown
      }
    "fscy" =>
      match num {
        Some(n) => Tag::ScaleY(n)
        None => unknown
      }
    "fax" =>
      match num {
        Some(n) => Tag::ShearX(n)
        None => unknown
      }
    "fay" =>
      match num {
        Some(n) => Tag::ShearY(n)
        None => unknown
      }
    "q" =>
      match int {
        Some(n) => Tag::WrapStyleTag(n)
        None => unknown
      }
    "r" => Tag::Reset(trim_str(raw))
    "c" | "1c" | "2c" | "3c" | "4c" => {
      let slot = if name == "c" {
        1
      } else {
        name.to_array()[0].to_int() - '0'.to_int()
      }
      match parse_colour(raw) {
        Some(col) => Tag::ColourTag(slot, col)
        None => unknown
      }
    }
    "alpha" | "1a" | "2a" | "3a" | "4a" => {
      let slot = if name == "alpha" {
        0
      } else {
        name.to_array()[0].to_int() - '0'.to_int()
      }
      match parse_alpha(raw) {
        Some(a) => Tag::AlphaTag(slot, a)
        None => unknown
      }
    }
    _ => unknown
  }
}

///|
/// Parse the inside of a {...} block (or the inner tag string of \t(...),
/// which has the same shape) into typed tags. `diags` collects messages
/// for malformed known tags; unknown tags are preserved, not diagnosed.
fn parse_tag_block(block : String, diags : Array[String]) -> Array[Tag] {
  let chars = block.to_array()
  let tags : Array[Tag] = []
  let mut i = 0
  while i < chars.length() {
    if chars[i] != '\\' {
      // stray text inside a block (e.g. a comment) — skip to next tag
      i += 1
      continue
    }
    i += 1 // consume '\'
    if i >= chars.length() {
      tags.push(Tag::Unknown("", ""))
      break
    }
    // tag name: optional leading digit (\1c) then letters; \K is its own
    // name (capital), everything else is matched case-insensitively by
    // lowercasing except a lone K
    let name_start = i
    if chars[i].is_ascii_digit() {
      i += 1
    }
    while i < chars.length() && is_tag_letter(chars[i]) {
      i += 1
    }
    let mut name = slice_str(chars, name_start, i)
    // \fn<Name> and \r<Name>: the argument is a name, so the greedy
    // letter run above swallowed it. Split it back off. No other tag
    // starts with "fn", and no other tag starts with "r".
    let mut forced_raw : String? = None
    if name.length() > 2 && starts_with_ci(name, "fn") {
      forced_raw = Some(slice_str(name.to_array(), 2, name.length()))
      name = "fn"
    } else if name.length() > 1 &&
      starts_with_ci(name, "r") &&
      lower_str(name) != "r" {
      // could be a style name glued to \r; but guard: only when the rest
      // is not a known longer tag — there is none starting with r, so ok
      forced_raw = Some(slice_str(name.to_array(), 1, name.length()))
      name = "r"
    }
    if name != "K" {
      name = lower_str(name)
    }
    // argument
    let mut raw = ""
    let mut parenthesised = false
    match forced_raw {
      Some(r) => {
        // name argument continues until the next '\' (font names have
        // spaces); consume the rest of this tag's bare text too
        let start = i
        while i < chars.length() && chars[i] != '\\' {
          i += 1
        }
        raw = r + slice_str(chars, start, i)
      }
      None =>
        if i < chars.length() && chars[i] == '(' {
          parenthesised = true
          let start = i + 1
          let mut depth = 1
          i += 1
          while i < chars.length() && depth > 0 {
            if chars[i] == '(' {
              depth += 1
            } else if chars[i] == ')' {
              depth -= 1
            }
            if depth > 0 {
              i += 1
            }
          }
          raw = slice_str(chars, start, i)
          if i < chars.length() && chars[i] == ')' {
            i += 1
          } else {
            diags.push("unclosed '(' in \\" + name + " tag")
          }
        } else {
          let start = i
          while i < chars.length() && chars[i] != '\\' {
            i += 1
          }
          raw = trim_str(slice_str(chars, start, i))
        }
    }
    if name == "" {
      tags.push(Tag::Unknown("", raw))
    } else {
      tags.push(type_tag(name, raw, parenthesised, diags))
    }
  }
  tags
}

///|
/// Split event text into runs. Tracks \pN drawing mode: text after a
/// block containing \pN (N>0) is a Drawing run until \p0. \N, \n, \h in
/// text become break/space runs. An unclosed '{' is kept as literal text
/// with a diagnostic — never a crash, never silent loss.
fn parse_runs_diag(text : String, diags : Array[String]) -> Array[Run] {
  let chars = text.to_array()
  let runs : Array[Run] = []
  let mut drawing = false
  let mut buf : Array[Char] = []
  fn flush(runs : Array[Run], buf : Array[Char], drawing : Bool) -> Unit {
    if buf.length() > 0 {
      let s = slice_str(buf, 0, buf.length())
      runs.push(if drawing { Run::Drawing(s) } else { Run::Text(s) })
    }
  }
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c == '{' {
      // find closing brace
      let mut j = i + 1
      let mut closed = false
      while j < chars.length() {
        if chars[j] == '}' {
          closed = true
          break
        }
        j += 1
      }
      if !closed {
        diags.push("unclosed '{' in event text")
        buf.push(c)
        i += 1
        continue
      }
      flush(runs, buf, drawing)
      buf = []
      let block = slice_str(chars, i + 1, j)
      let tags = parse_tag_block(block, diags)
      for t in tags {
        match t {
          Tag::DrawingMode(n) => drawing = n > 0
          _ => ()
        }
      }
      runs.push(Run::Tags(tags))
      i = j + 1
    } else if c == '\\' && i + 1 < chars.length() && !drawing {
      match chars[i + 1] {
        'N' => {
          flush(runs, buf, drawing)
          buf = []
          runs.push(Run::HardBreak)
          i += 2
        }
        'n' => {
          flush(runs, buf, drawing)
          buf = []
          runs.push(Run::SoftBreak)
          i += 2
        }
        'h' => {
          flush(runs, buf, drawing)
          buf = []
          runs.push(Run::HardSpace)
          i += 2
        }
        _ => {
          buf.push(c)
          i += 1
        }
      }
    } else {
      buf.push(c)
      i += 1
    }
  }
  flush(runs, buf, drawing)
  runs
}

///|
/// Parse event text into its run AST (diagnostics discarded; use `parse`
/// on a whole document to collect them with line numbers).
pub fn parse_runs(text : String) -> Array[Run] {
  parse_runs_diag(text, [])
}

///|
/// Plain text of an event with all override tags stripped — i.e. what a
/// lossy cue extractor would keep. HardBreak becomes a newline, HardSpace
/// a space, drawing commands are dropped. Provided for comparison/demo;
/// the engine itself works on `event.runs`.
pub fn plain_text(event : Event) -> String {
  let sb = StringBuilder()
  for run in event.runs {
    match run {
      Run::Text(s) => sb.write_string(s)
      Run::HardBreak => sb.write_char('\n')
      Run::SoftBreak => sb.write_char(' ')
      Run::HardSpace => sb.write_char(' ')
      Run::Tags(_) => ()
      Run::Drawing(_) => ()
    }
  }
  sb.to_string()
}

///|
fn count_tags(tags : Array[Tag]) -> Int32 {
  let mut n = 0
  for t in tags {
    n += 1
    match t {
      Tag::Transform(_, _, _, inner) => n += count_tags(inner)
      _ => ()
    }
  }
  n
}

///|
/// Total override tags in an event, including tags nested inside \t(...).
/// The demo number: a lossy extractor keeps 0 of these.
pub fn count_override_tags(event : Event) -> Int32 {
  let mut n = 0
  for run in event.runs {
    match run {
      Run::Tags(tags) => n += count_tags(tags)
      _ => ()
    }
  }
  n
}

///|
/// Look up a style by name (exact, then case-insensitive).
pub fn find_style(doc : Document, name : String) -> Style? {
  for s in doc.styles {
    if s.name == name {
      return Some(s)
    }
  }
  for s in doc.styles {
    if lower_str(s.name) == lower_str(name) {
      return Some(s)
    }
  }
  None
}

///|
/// Event duration in milliseconds (end - start), clamped at 0 for
/// malformed events whose end precedes their start. The Week 2
/// evaluator uses this as the interpolation window for \move/\fad
/// tags that omit explicit times.
pub fn duration_ms(event : Event) -> Int32 {
  let d = event.end_ms - event.start_ms
  if d < 0 {
    0
  } else {
    d
  }
}

///|
/// Total karaoke time of an event in milliseconds: the sum of every
/// \k/\kf/\ko/\K duration (stored in the AST in centiseconds, as
/// written in the file). Events without karaoke tags return 0.
/// Typesetters use this to check a karaoke line fits its event window
/// before rendering; the Week 2 evaluator uses it for syllable timing.
pub fn karaoke_total_ms(event : Event) -> Int32 {
  let mut total_cs = 0
  for run in event.runs {
    match run {
      Run::Tags(tags) =>
        for tag in tags {
          match tag {
            Tag::Karaoke(_, cs) => total_cs += cs
            _ => ()
          }
        }
      _ => ()
    }
  }
  total_cs * 10
}

///|
/// Events active at a timestamp: Dialogue events with
/// start_ms <= t < end_ms, in file order. Comments never render, so
/// they are excluded. This is the frame query the Week 2 evaluator
/// and Week 3 demo scrubber are built on.
pub fn events_at(doc : Document, t_ms : Int32) -> Array[Event] {
  let out : Array[Event] = []
  for event in doc.events {
    match event.kind {
      EventKind::Dialogue =>
        if event.start_ms <= t_ms && t_ms < event.end_ms {
          out.push(event)
        }
      EventKind::Comment => ()
    }
  }
  out
}

///|
/// --- document parsing -----------------------------------------------------

///|
fn default_colour() -> Colour {
  { r: 255, g: 255, b: 255, alpha: 0, }
}

///|
fn default_style() -> Style {
  {
    name: "Default",
    font_name: "Arial",
    font_size: 20.0,
    primary_colour: default_colour(),
    secondary_colour: { r: 0, g: 0, b: 255, alpha: 0, },
    outline_colour: { r: 0, g: 0, b: 0, alpha: 0, },
    back_colour: { r: 0, g: 0, b: 0, alpha: 128, },
    bold: false,
    italic: false,
    underline: false,
    strikeout: false,
    scale_x: 100.0,
    scale_y: 100.0,
    spacing: 0.0,
    angle: 0.0,
    border_style: 1,
    outline: 2.0,
    shadow: 0.0,
    alignment: 2,
    margin_l: 10,
    margin_r: 10,
    margin_v: 10,
    encoding: 1,
  }
}

///|
fn default_style_format() -> Array[String] {
  [
    "name", "fontname", "fontsize", "primarycolour", "secondarycolour", "outlinecolour",
    "backcolour", "bold", "italic", "underline", "strikeout", "scalex", "scaley",
    "spacing", "angle", "borderstyle", "outline", "shadow", "alignment", "marginl",
    "marginr", "marginv", "encoding",
  ]
}

///|
fn default_event_format() -> Array[String] {
  [
    "layer", "start", "end", "style", "name", "marginl", "marginr", "marginv", "effect",
    "text",
  ]
}

///|
fn parse_format_line(rest : String) -> Array[String] {
  let fields : Array[String] = []
  for f in split_limit(rest, ',', 0) {
    fields.push(lower_str(trim_str(f)))
  }
  fields
}

///|
fn field_of(
  format : Array[String],
  values : Array[String],
  key : String,
) -> String? {
  for i in 0..<format.length() {
    if format[i] == key && i < values.length() {
      return Some(trim_str(values[i]))
    }
  }
  None
}

///|
fn bool_field(
  format : Array[String],
  values : Array[String],
  key : String,
  fallback : Bool,
) -> Bool {
  match field_of(format, values, key) {
    Some(v) =>
      match parse_int_str(v) {
        Some(n) => n != 0
        None => fallback
      }
    None => fallback
  }
}

///|
fn int_field(
  format : Array[String],
  values : Array[String],
  key : String,
  fallback : Int32,
) -> Int32 {
  match field_of(format, values, key) {
    Some(v) =>
      match parse_int_str(v) {
        Some(n) => n
        None => fallback
      }
    None => fallback
  }
}

///|
fn double_field(
  format : Array[String],
  values : Array[String],
  key : String,
  fallback : Double,
) -> Double {
  match field_of(format, values, key) {
    Some(v) =>
      match parse_double_str(v) {
        Some(n) => n
        None => fallback
      }
    None => fallback
  }
}

///|
fn colour_field(
  format : Array[String],
  values : Array[String],
  key : String,
  fallback : Colour,
) -> Colour {
  match field_of(format, values, key) {
    Some(v) =>
      match parse_colour(v) {
        Some(c) => c
        None => fallback
      }
    None => fallback
  }
}

///|
fn parse_style_line(
  format : Array[String],
  rest : String,
  line_no : Int32,
  diags : Array[Diagnostic],
) -> Style {
  let values = split_limit(rest, ',', format.length())
  if values.length() < format.length() {
    diags.push({
      line: line_no,
      message: "Style line has " +
      values.length().to_string() +
      " fields, Format declares " +
      format.length().to_string() +
      "; missing fields use defaults",
    })
  }
  let d = default_style()
  {
    name: field_of(format, values, "name").unwrap_or(d.name),
    font_name: field_of(format, values, "fontname").unwrap_or(d.font_name),
    font_size: double_field(format, values, "fontsize", d.font_size),
    primary_colour: colour_field(
      format,
      values,
      "primarycolour",
      d.primary_colour,
    ),
    secondary_colour: colour_field(
      format,
      values,
      "secondarycolour",
      d.secondary_colour,
    ),
    outline_colour: colour_field(
      format,
      values,
      "outlinecolour",
      d.outline_colour,
    ),
    back_colour: colour_field(format, values, "backcolour", d.back_colour),
    bold: bool_field(format, values, "bold", d.bold),
    italic: bool_field(format, values, "italic", d.italic),
    underline: bool_field(format, values, "underline", d.underline),
    strikeout: bool_field(format, values, "strikeout", d.strikeout),
    scale_x: double_field(format, values, "scalex", d.scale_x),
    scale_y: double_field(format, values, "scaley", d.scale_y),
    spacing: double_field(format, values, "spacing", d.spacing),
    angle: double_field(format, values, "angle", d.angle),
    border_style: int_field(format, values, "borderstyle", d.border_style),
    outline: double_field(format, values, "outline", d.outline),
    shadow: double_field(format, values, "shadow", d.shadow),
    alignment: int_field(format, values, "alignment", d.alignment),
    margin_l: int_field(format, values, "marginl", d.margin_l),
    margin_r: int_field(format, values, "marginr", d.margin_r),
    margin_v: int_field(format, values, "marginv", d.margin_v),
    encoding: int_field(format, values, "encoding", d.encoding),
  }
}

///|
fn parse_event_line(
  format : Array[String],
  kind : EventKind,
  rest : String,
  line_no : Int32,
  diags : Array[Diagnostic],
) -> Event {
  // split only on the first N-1 commas: text (last field) may contain
  // commas freely. If Text is not last in a weird Format, we still split
  // by format length, matching libass behaviour closely enough for Week 1.
  let values = split_limit(rest, ',', format.length())
  if values.length() < format.length() {
    diags.push({
      line: line_no,
      message: "Event line has " +
      values.length().to_string() +
      " fields, Format declares " +
      format.length().to_string(),
    })
  }
  let start_raw = field_of(format, values, "start").unwrap_or("")
  let end_raw = field_of(format, values, "end").unwrap_or("")
  let start_ms = match parse_time_ms(start_raw) {
    Some(v) => v
    None => {
      diags.push({
        line: line_no,
        message: "bad Start time '" + start_raw + "', using 0",
      })
      0
    }
  }
  let end_ms = match parse_time_ms(end_raw) {
    Some(v) => v
    None => {
      diags.push({
        line: line_no,
        message: "bad End time '" + end_raw + "', using 0",
      })
      0
    }
  }
  let text = field_of(format, values, "text").unwrap_or("")
  // field_of trims; event text leading/trailing spaces are significant in
  // ASS, so recover the raw last field when Text is last in the format
  let raw_text = if format.length() > 0 &&
    format[format.length() - 1] == "text" &&
    values.length() == format.length() {
    values[values.length() - 1]
  } else {
    text
  }
  let run_diags : Array[String] = []
  let runs = parse_runs_diag(raw_text, run_diags)
  for m in run_diags {
    diags.push({ line: line_no, message: m, })
  }
  {
    kind,
    layer: int_field(format, values, "layer", 0),
    start_ms,
    end_ms,
    style: field_of(format, values, "style").unwrap_or("Default"),
    name: field_of(format, values, "name").unwrap_or(""),
    margin_l: int_field(format, values, "marginl", 0),
    margin_r: int_field(format, values, "marginr", 0),
    margin_v: int_field(format, values, "marginv", 0),
    effect: field_of(format, values, "effect").unwrap_or(""),
    text: raw_text,
    runs,
  }
}

///|
/// Parse a whole ASS/SSA document. Error-tolerant: malformed lines and
/// tags produce diagnostics (with 1-based line numbers) and parsing
/// continues; this function never aborts on bad input.
pub fn parse(input : String) -> Document {
  let diags : Array[Diagnostic] = []
  let styles : Array[Style] = []
  let events : Array[Event] = []
  let mut title = ""
  let mut script_type = ""
  let mut play_res_x = 384
  let mut play_res_y = 288
  let mut wrap_style = 0
  let mut scaled_border = true
  let extra : Array[(String, String)] = []
  let mut section = ""
  let mut style_format = default_style_format()
  let mut event_format = default_event_format()
  let mut saw_style_format = false
  let mut saw_event_format = false
  let lines = split_limit(input, '\n', 0)
  for idx in 0..<lines.length() {
    let line_no = idx + 1
    let mut raw_line = lines[idx]
    // strip BOM on the first line and CR of CRLF endings
    let lchars = raw_line.to_array()
    if idx == 0 && lchars.length() > 0 && lchars[0].to_int() == 0xFEFF {
      raw_line = slice_str(lchars, 1, lchars.length())
    }
    let line = trim_str(raw_line)
    if line == "" || starts_with_ci(line, ";") {
      continue
    }
    if starts_with_ci(line, "[") {
      let chars = line.to_array()
      let mut end = chars.length()
      for i in 0..<chars.length() {
        if chars[i] == ']' {
          end = i
          break
        }
      }
      section = lower_str(trim_str(slice_str(chars, 1, end)))
      continue
    }
    // split "Key: rest" on the first colon
    let chars = line.to_array()
    let mut colon = -1
    for i in 0..<chars.length() {
      if chars[i] == ':' && colon < 0 {
        colon = i
      }
    }
    if colon < 0 {
      diags.push({
        line: line_no,
        message: "line without ':' ignored: " + line,
      })
      continue
    }
    let key = lower_str(trim_str(slice_str(chars, 0, colon)))
    let rest = slice_str(chars, colon + 1, chars.length())
    match section {
      "script info" => {
        let value = trim_str(rest)
        match key {
          "title" => title = value
          "scripttype" => script_type = value
          "playresx" =>
            match parse_int_str(value) {
              Some(v) => play_res_x = v
              None =>
                diags.push({
                  line: line_no,
                  message: "bad PlayResX '" + value + "'",
                })
            }
          "playresy" =>
            match parse_int_str(value) {
              Some(v) => play_res_y = v
              None =>
                diags.push({
                  line: line_no,
                  message: "bad PlayResY '" + value + "'",
                })
            }
          "wrapstyle" =>
            match parse_int_str(value) {
              Some(v) => wrap_style = v
              None => ()
            }
          "scaledborderandshadow" =>
            scaled_border = lower_str(value) == "yes" || value == "1"
          _ => extra.push((trim_str(slice_str(chars, 0, colon)), value))
        }
      }
      "v4+ styles" | "v4 styles" =>
        match key {
          "format" => {
            style_format = parse_format_line(rest)
            saw_style_format = true
          }
          "style" => {
            if !saw_style_format {
              diags.push({
                line: line_no,
                message: "Style line before Format; using default format",
              })
              saw_style_format = true
            }
            styles.push(parse_style_line(style_format, rest, line_no, diags))
          }
          _ =>
            diags.push({
              line: line_no,
              message: "unknown Styles key '" + key + "' ignored",
            })
        }
      "events" =>
        match key {
          "format" => {
            event_format = parse_format_line(rest)
            saw_event_format = true
          }
          "dialogue" | "comment" => {
            if !saw_event_format {
              diags.push({
                line: line_no,
                message: "Event line before Format; using default format",
              })
              saw_event_format = true
            }
            let kind = if key == "comment" {
              EventKind::Comment
            } else {
              EventKind::Dialogue
            }
            events.push(
              parse_event_line(event_format, kind, rest, line_no, diags),
            )
          }
          _ =>
            diags.push({
              line: line_no,
              message: "unknown Events key '" + key + "' ignored",
            })
        }
      _ =>
        // unknown section ([Fonts], [Graphics], ...): contents are not
        // modelled in Week 1; note it once per line is too noisy, so only
        // record lines in sections we have never heard of at all
        if section != "fonts" && section != "graphics" && section != "" {
          diags.push({
            line: line_no,
            message: "line in unknown section [" + section + "] ignored",
          })
        }
    }
  }
  {
    info: {
      title,
      script_type,
      play_res_x,
      play_res_y,
      wrap_style,
      scaled_border_and_shadow: scaled_border,
      extra,
    },
    styles,
    events,
    diagnostics: diags,
  }
}
