import gleam/int
import gleam/list
import gleam/string
import gleeunit/should
import spruce
import spruce/detail
import spruce/style

pub fn empty_details_render_empty_test() {
  detail.render(spruce.no_color(), detail.new())
  |> should.equal("")
}

pub fn details_render_key_value_pairs_test() {
  detail.new()
  |> detail.add(key: "method", value: "GET")
  |> detail.add(key: "path", value: "/api/users")
  |> detail.render(spruce.no_color(), _)
  |> should.equal("method=GET path=/api/users")
}

pub fn details_quote_spaces_equals_quotes_and_control_chars_test() {
  detail.new()
  |> detail.add(key: "name", value: "Ada Lovelace")
  |> detail.add(key: "query", value: "a=b")
  |> detail.add(key: "quote", value: "say \"hi\"")
  |> detail.add(key: "line", value: "one\ntwo")
  |> detail.render(spruce.no_color(), _)
  |> should.equal(
    "name=\"Ada Lovelace\" query=\"a=b\" quote=\"say \\\"hi\\\"\" line=\"one\\ntwo\"",
  )
}

pub fn details_quote_and_escape_tabs_test() {
  detail.new()
  |> detail.add(key: "field", value: "a\tb")
  |> detail.render(spruce.no_color(), _)
  |> should.equal("field=\"a\\tb\"")
}

pub fn details_escape_terminal_controls_test() {
  detail.new()
  |> detail.add(key: "escape", value: "ok\u{001b}[31mred\u{001b}[0m")
  |> detail.add(key: "bell", value: "\u{0007}")
  |> detail.add(key: "nul", value: "\u{0000}")
  |> detail.add(key: "delete", value: "\u{007f}")
  |> detail.render(spruce.no_color(), _)
  |> should.equal(
    "escape=\"ok\\x1b[31mred\\x1b[0m\" bell=\"\\x07\" nul=\"\\x00\" delete=\"\\x7f\"",
  )
}

pub fn details_escape_all_ascii_controls_test() {
  use _, code <- int.range(from: 0, to: 31, with: Nil)
  let assert Ok(codepoint) = string.utf_codepoint(code)
  let expected = case code {
    9 -> "\\t"
    10 -> "\\n"
    13 -> "\\r"
    _ ->
      "\\x"
      <> { int.to_base16(code) |> string.lowercase |> string.pad_start(2, "0") }
  }

  detail.new()
  |> detail.add(key: "control", value: string.from_utf_codepoints([codepoint]))
  |> detail.render(spruce.no_color(), _)
  |> should.equal("control=\"" <> expected <> "\"")
}

pub fn details_preserve_literal_escapes_and_unicode_test() {
  detail.new()
  |> detail.add(key: "plain", value: "\\x1b\\n\\u{001b}")
  |> detail.add(key: "quoted", value: "\"\\x1b\"\t\n\r\u{001b}")
  |> detail.add(key: "unicode", value: "café🙂")
  |> detail.render(spruce.no_color(), _)
  |> should.equal(
    "plain=\\x1b\\n\\u{001b} quoted=\"\\\"\\\\x1b\\\"\\t\\n\\r\\x1b\" unicode=café🙂",
  )
}

pub fn colored_details_escape_input_before_styling_test() {
  use level <- list.each([spruce.Basic, spruce.Ansi256, spruce.TrueColor])
  let context = spruce.with_color_level(level)
  let rendered =
    detail.new()
    |> detail.add(key: "msg", value: "\u{001b}[31m\u{0007}\u{0000}\u{007f}")
    |> detail.render(context, _)

  rendered
  |> should.equal(style.render(
    context,
    style.hashed("msg"),
    "msg=\"\\x1b[31m\\x07\\x00\\x7f\"",
  ))
  should.be_true(string.contains(rendered, "\u{001b}"))
}

pub fn details_can_filter_internal_keys_test() {
  detail.new()
  |> detail.add(key: "_scope_depth", value: "2")
  |> detail.add(key: "user", value: "tyler")
  |> detail.hide_internal
  |> detail.render(spruce.no_color(), _)
  |> should.equal("user=tyler")
}

pub fn colored_details_emit_escapes_test() {
  let rendered =
    detail.new()
    |> detail.add(key: "host", value: "localhost")
    |> detail.render(spruce.with_color_level(spruce.Ansi256), _)

  should.be_true(string.contains(rendered, "\u{001b}"))
  should.be_true(string.contains(rendered, "host=localhost"))
}
