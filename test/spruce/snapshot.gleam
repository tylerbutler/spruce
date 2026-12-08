import gleam/string

pub fn visible_output(text: String) -> String {
  text
  |> string.replace(each: "\\", with: "\\\\")
  |> string.replace(each: "\u{001b}", with: "\\x1b")
  |> string.replace(each: "\r", with: "\\r")
  |> string.replace(each: " ", with: "·")
}
