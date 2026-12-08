import gleam/string
import gleeunit/should
import spruce
import spruce/message

pub fn warn_indented_test() {
  spruce.no_color()
  |> spruce.indented
  |> message.warn("careful")
  |> should.equal("  ⚠ warn careful")
}

pub fn multiline_message_uses_context_indent_test() {
  spruce.no_color()
  |> spruce.indented
  |> message.success("a\nb")
  |> should.equal("  ✔ success a\n  b")
}

pub fn multiline_message_preserves_blank_and_trailing_lines_test() {
  spruce.no_color()
  |> spruce.indented
  |> message.success("a\n\nb\n")
  |> should.equal("  ✔ success a\n\n  b\n")
}

pub fn success_color_has_escapes_test() {
  let rendered =
    message.success(spruce.with_color_level(spruce.TrueColor), "done")
  should.be_true(string.contains(rendered, "\u{001b}"))
  should.be_true(string.contains(rendered, "success"))
}

pub fn label_is_bold_and_colored_test() {
  let rendered = message.warn(spruce.with_color_level(spruce.Basic), "careful")
  should.be_true(string.contains(rendered, "\u{001b}[1m"))
  should.be_true(string.contains(rendered, "\u{001b}[33m"))
}

pub fn colored_multiline_message_uses_context_indent_test() {
  let rendered =
    spruce.with_color_level(spruce.Basic)
    |> spruce.indented
    |> message.success("a\nb")

  should.be_true(string.contains(rendered, "\n  b"))
  should.be_true(string.contains(rendered, "\u{001b}"))
}

pub fn ascii_mode_uses_ascii_icons_test() {
  spruce.no_color()
  |> spruce.with_symbol_mode(spruce.Ascii)
  |> message.success("done")
  |> should.equal("+ success done")
}
