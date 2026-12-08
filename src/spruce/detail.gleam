//// Key-value detail rendering for compact terminal lines.

import gleam/int
import gleam/list
import gleam/string
import spruce.{type Spruce}
import spruce/style

/// An ordered collection of key-value detail pairs.
pub opaque type Details {
  Details(items: List(#(String, String)), show_internal: Bool)
}

/// Create an empty details collection.
pub fn new() -> Details {
  Details(items: [], show_internal: True)
}

/// Add a key-value pair, preserving insertion order.
pub fn add(details: Details, key key: String, value value: String) -> Details {
  Details(..details, items: [#(key, value), ..details.items])
}

/// Omit keys beginning with `_` when rendering.
pub fn hide_internal(details: Details) -> Details {
  Details(..details, show_internal: False)
}

/// Render details as space-separated `key=value` pairs.
/// Values with spaces, equals signs, quotes, or ASCII controls are quoted.
/// ASCII controls are escaped as `\t`, `\n`, `\r`, or `\xhh`.
pub fn render(context: Spruce, details: Details) -> String {
  details.items
  |> list.reverse
  |> list.filter(fn(pair) {
    let #(key, _) = pair
    details.show_internal || !string.starts_with(key, "_")
  })
  |> list.map(render_pair(context, _))
  |> string.join(" ")
}

fn render_pair(context: Spruce, pair: #(String, String)) -> String {
  let #(key, value) = pair
  let text = key <> "=" <> escape_value(value)
  style.render(context, style.hashed(key), text)
}

fn escape_value(value: String) -> String {
  let needs_quoting =
    string.contains(value, " ")
    || string.contains(value, "=")
    || string.contains(value, "\"")
    || contains_ascii_control(value)

  case needs_quoting {
    False -> value
    True -> {
      let escaped =
        value
        |> string.to_utf_codepoints
        |> list.map(escape_codepoint)
        |> string.concat

      "\"" <> escaped <> "\""
    }
  }
}

fn escape_codepoint(codepoint: UtfCodepoint) -> String {
  case string.utf_codepoint_to_int(codepoint) {
    9 -> "\\t"
    10 -> "\\n"
    13 -> "\\r"
    34 -> "\\\""
    92 -> "\\\\"
    code if code < 32 || code == 127 ->
      "\\x"
      <> { int.to_base16(code) |> string.lowercase |> string.pad_start(2, "0") }
    _ -> string.from_utf_codepoints([codepoint])
  }
}

fn contains_ascii_control(value: String) -> Bool {
  value
  |> string.to_utf_codepoints
  |> list.any(fn(codepoint) {
    let code = string.utf_codepoint_to_int(codepoint)
    code < 32 || code == 127
  })
}
