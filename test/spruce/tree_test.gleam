import gleam/bool
import gleam/int
import gleam/list
import gleam/string
import gleeunit/should
import spruce
import spruce/tree

pub fn render_no_color_uses_unicode_branches_test() {
  tree.root("app")
  |> tree.child(
    child: tree.root("src") |> tree.child(child: tree.root("main.gleam")),
  )
  |> tree.child(child: tree.root("test"))
  |> tree.render(spruce.no_color(), _)
  |> should.equal("app\n├─ src\n│  └─ main.gleam\n└─ test")
}

pub fn render_color_uses_unicode_branches_test() {
  tree.root("app")
  |> tree.child(
    child: tree.root("src") |> tree.child(child: tree.root("main.gleam")),
  )
  |> tree.child(child: tree.root("test"))
  |> tree.render(spruce.with_color_level(spruce.TrueColor), _)
  |> should.equal("app\n├─ src\n│  └─ main.gleam\n└─ test")
}

pub fn render_preserves_child_insertion_order_test() {
  tree.root("root")
  |> tree.child(child: tree.root("first"))
  |> tree.child(child: tree.root("second"))
  |> tree.child(child: tree.root("third"))
  |> tree.render(spruce.no_color(), _)
  |> should.equal("root\n├─ first\n├─ second\n└─ third")
}

pub fn render_multiline_labels_indent_subsequent_lines_test() {
  tree.root("root")
  |> tree.child(child: tree.root("line one\nline two"))
  |> tree.render(spruce.no_color(), _)
  |> should.equal("root\n└─ line one\n   line two")
}

pub fn render_normalizes_crlf_labels_test() {
  list.each(["first\nsecond", "first\r\nsecond"], fn(label) {
    tree.root(label)
    |> tree.child(child: tree.root(label))
    |> tree.child(child: tree.root("last"))
    |> tree.render(spruce.no_color(), _)
    |> should.equal("first\nsecond\n├─ first\n│  second\n└─ last")
  })
}

pub fn render_preserves_blank_lines_with_mixed_line_endings_test() {
  list.each(["\none\n\n", "\r\none\r\n\r\n", "\r\none\n\r\n"], fn(label) {
    tree.root(label)
    |> tree.child(child: tree.root(""))
    |> tree.render(spruce.no_color(), _)
    |> should.equal("\none\n\n\n└─ ")
  })
}

pub fn render_preserves_standalone_carriage_returns_test() {
  tree.root("first\r\r\nsecond\r")
  |> tree.child(child: tree.root("third\rfourth"))
  |> tree.render(spruce.no_color(), _)
  |> should.equal("first\r\nsecond\r\n└─ third\rfourth")
}

pub fn render_with_normalizes_callback_output_not_input_test() {
  tree.root("first\r\nsecond")
  |> tree.render_with(spruce.no_color(), _, fn(label, _width, _depth, _last) {
    label |> should.equal("first\r\nsecond")
    "before\r\n" <> label
  })
  |> should.equal("before\nfirst\nsecond")
}

pub fn render_multiline_non_last_label_keeps_unicode_guide_test() {
  tree.root("root")
  |> tree.child(child: tree.root("line one\nline two"))
  |> tree.child(child: tree.root("sibling"))
  |> tree.render(spruce.with_color_level(spruce.TrueColor), _)
  |> should.equal("root\n├─ line one\n│  line two\n└─ sibling")
}

pub fn render_multiline_non_last_label_keeps_ascii_guide_test() {
  tree.root("root")
  |> tree.child(child: tree.root("line one\nline two"))
  |> tree.child(child: tree.root("sibling"))
  |> tree.ascii()
  |> tree.render(spruce.with_color_level(spruce.TrueColor), _)
  |> should.equal("root\n|- line one\n|  line two\n`- sibling")
}

pub fn unicode_overrides_ascii_branches_test() {
  tree.root("root")
  |> tree.child(child: tree.root("child"))
  |> tree.ascii()
  |> tree.unicode()
  |> tree.render(spruce.no_color(), _)
  |> should.equal("root\n└─ child")
}

pub fn custom_branches_preserve_ancestor_guides_test() {
  tree.root("root")
  |> tree.child(
    child: tree.root("first")
    |> tree.child(child: tree.root("nested")),
  )
  |> tree.child(child: tree.root("last"))
  |> tree.branches(tree.BranchChars(
    branch_mid: "+- ",
    branch_last: "\\- ",
    pipe: ":  ",
    blank: "   ",
  ))
  |> tree.render(spruce.no_color(), _)
  |> should.equal("root\n+- first\n:  \\- nested\n\\- last")
}

pub fn render_with_receives_layout_information_test() {
  tree.root("root")
  |> tree.child(child: tree.root("first"))
  |> tree.child(child: tree.root("last"))
  |> tree.render_with(spruce.no_color(), _, fn(label, width, depth, last) {
    int.to_string(width)
    <> ":"
    <> int.to_string(depth)
    <> ":"
    <> bool.to_string(last)
    <> " "
    <> label
  })
  |> should.equal("0:0:True root\n├─ 3:1:False first\n└─ 3:1:True last")
}

pub fn custom_prefixes_keep_width_depth_and_sibling_guides_test() -> Nil {
  tree.root("root")
  |> tree.child(
    child: tree.root("first")
    |> tree.child(child: tree.root("nested\nnext")),
  )
  |> tree.child(child: tree.root("last"))
  |> tree.branches(tree.BranchChars(
    branch_mid: "日 ",
    branch_last: "> ",
    pipe: "\u{001b}[32m|\u{001b}[39m ",
    blank: ".",
  ))
  |> tree.render_with(
    spruce.no_color() |> spruce.indented,
    _,
    fn(label, width, depth, last) {
      let expected = case label {
        "root" -> #(2, 0, True)
        "first" -> #(5, 1, False)
        "nested\nnext" -> #(6, 2, True)
        _ -> #(4, 1, True)
      }
      #(width, depth, last) |> should.equal(expected)
      label
    },
  )
  |> should.equal(
    "  root\n"
    <> "  日 first\n"
    <> "  \u{001b}[32m|\u{001b}[39m > nested\n"
    <> "  \u{001b}[32m|\u{001b}[39m .next\n"
    <> "  > last",
  )
}

pub fn render_table_ragged_columns_keep_later_widths_test() -> Nil {
  tree.root("r")
  |> tree.columns(["root"])
  |> tree.child(child: tree.root("a"))
  |> tree.child(child: tree.root("b") |> tree.columns(["x", "wide", "end"]))
  |> tree.child(child: tree.root("c") |> tree.columns(["long", "y"]))
  |> tree.render_table(spruce.no_color(), _)
  |> should.equal(
    "r     root\n" <> "├─ a\n" <> "├─ b  x     wide  end\n" <> "└─ c  long  y",
  )
}

pub fn render_table_aligns_tree_labels_and_columns_test() {
  tree.root("PACKAGE")
  |> tree.columns(["VERSION", "LICENCE"])
  |> tree.child(
    child: tree.root("gleam_stdlib")
    |> tree.columns(["1.0.0", "Apache-2.0"])
    |> tree.child(
      child: tree.root("gleam_otp")
      |> tree.columns(["0.10.0", "Apache-2.0"]),
    ),
  )
  |> tree.child(child: tree.root("glint") |> tree.columns(["1.3.0", "MIT"]))
  |> tree.render_table(spruce.no_color(), _)
  |> should.equal(
    "PACKAGE          VERSION  LICENCE\n"
    <> "├─ gleam_stdlib  1.0.0    Apache-2.0\n"
    <> "│  └─ gleam_otp  0.10.0   Apache-2.0\n"
    <> "└─ glint         1.3.0    MIT",
  )
}

pub fn render_table_normalizes_crlf_labels_before_sizing_test() {
  list.each(["hello\nworld", "hello\r\nworld"], fn(label) {
    tree.root(label)
    |> tree.columns(["12\n34"])
    |> tree.render_table(spruce.no_color(), _)
    |> should.equal("hello  12\nworld  34")
  })
}

pub fn render_table_isolates_multiline_labels_and_cells_test() -> Nil {
  list.each(
    [
      #("\u{001b}[31m", "\u{001b}[39m"),
      #("\u{001b}[41m", "\u{001b}[49m"),
      #("\u{001b}[4:3m", "\u{001b}[24m"),
      #("\u{001b}]8;;https://example.com\u{001b}\\", "\u{001b}]8;;\u{001b}\\"),
      #("\u{001b}]8;;https://example.com\u{0007}", "\u{001b}]8;;\u{001b}\\"),
    ],
    fn(pair) {
      let #(open, close) = pair
      list.each(["\n", "\r\n"], fn(newline) {
        tree.root(open <> "A" <> newline <> "BB" <> close)
        |> tree.columns(["x\ny"])
        |> tree.render_table(spruce.no_color(), _)
        |> should.equal(
          open <> "A" <> close <> "   x\n" <> open <> "BB" <> close <> "  y",
        )
        tree.root("x\ny")
        |> tree.columns([open <> "A" <> newline <> "BB" <> close, "z\nw"])
        |> tree.render_table(spruce.no_color(), _)
        |> should.equal(
          "x  "
          <> open
          <> "A"
          <> close
          <> "   z\n"
          <> "y  "
          <> open
          <> "BB"
          <> close
          <> "  w",
        )
      })
    },
  )
}

pub fn render_table_keeps_guides_outside_blank_and_trailing_styles_test() -> Nil {
  let open = "\u{001b}[41m"
  let close = "\u{001b}[49m"
  list.each(["\n", "\r\n"], fn(newline) {
    tree.root("root")
    |> tree.columns(["value"])
    |> tree.child(
      child: tree.root(open <> "A" <> newline <> newline <> "B" <> newline)
      |> tree.columns(["x\ny\nz\nw"]),
    )
    |> tree.child(child: tree.root("last"))
    |> tree.ascii
    |> tree.render_table(spruce.no_color(), _)
    |> should.equal(
      "root     value\n"
      <> "|- "
      <> open
      <> "A"
      <> close
      <> "     x\n"
      <> "|  "
      <> open
      <> close
      <> "      y\n"
      <> "|  "
      <> open
      <> "B"
      <> close
      <> "     z\n"
      <> "|  "
      <> open
      <> close
      <> "      w\n"
      <> "`- last",
    )
  })
}

pub fn render_table_keeps_neighbor_state_independent_test() -> Nil {
  let red = "\u{001b}[31m"
  let green = "\u{001b}[32m"
  let close = "\u{001b}[39m"
  tree.root(red <> "A\nB" <> close <> "\nC")
  |> tree.columns([green <> "x\ny\nz", "!"])
  |> tree.render_table(spruce.no_color(), _)
  |> should.equal(
    red
    <> "A"
    <> close
    <> "  "
    <> green
    <> "x"
    <> close
    <> "  !\n"
    <> red
    <> "B"
    <> close
    <> "  "
    <> green
    <> "y"
    <> close
    <> "  \n"
    <> "C  "
    <> green
    <> "z"
    <> close
    <> "  ",
  )
}

pub fn render_table_normalizes_crlf_cells_before_sizing_test() {
  list.each(["hello\nworld", "hello\r\nworld"], fn(cell) {
    tree.root("12\n34")
    |> tree.columns([cell, "end"])
    |> tree.render_table(spruce.no_color(), _)
    |> should.equal("12  hello  end\n34  world  ")
  })
}

pub fn render_table_normalizes_mixed_line_endings_and_preserves_blank_lines_test() {
  let expected =
    tree.root("\nroot\n\n")
    |> tree.columns(["12\n\n34\n", ""])
    |> tree.child(child: tree.root("child\nnext\n") |> tree.columns(["\n\n"]))
    |> tree.child(child: tree.root(""))
    |> tree.render_table(spruce.no_color(), _)

  tree.root("\r\nroot\n\r\n")
  |> tree.columns(["12\r\n\n34\r\n", ""])
  |> tree.child(
    child: tree.root("child\r\nnext\r\n") |> tree.columns(["\r\n\n"]),
  )
  |> tree.child(child: tree.root(""))
  |> tree.render_table(spruce.no_color(), _)
  |> should.equal(expected)
}

pub fn render_table_preserves_standalone_carriage_returns_test() {
  tree.root("a\r\r\nb\r")
  |> tree.columns(["x\r\r\ny\r", "end"])
  |> tree.render_table(spruce.no_color(), _)
  |> should.equal("a\r  x\r  end\nb\r  y\r  ")
}

pub fn render_default_uses_context_ascii_mode_test() {
  tree.root("app")
  |> tree.child(child: tree.root("src"))
  |> tree.child(child: tree.root("test"))
  |> tree.render(spruce.no_color() |> spruce.with_symbol_mode(spruce.Ascii), _)
  |> should.equal("app\n|- src\n`- test")
}

pub fn render_unicode_override_ignores_ascii_context_test() {
  tree.root("app")
  |> tree.child(child: tree.root("src"))
  |> tree.unicode()
  |> tree.render(spruce.no_color() |> spruce.with_symbol_mode(spruce.Ascii), _)
  |> should.equal("app\n└─ src")
}

pub fn render_many_siblings_preserves_order_and_count_test() {
  let lines =
    add_children(tree.root("root"), 1, 10_000)
    |> tree.render(spruce.no_color(), _)
    |> string.split("\n")

  list.length(lines) |> should.equal(10_001)
  lines |> list.drop(1) |> list.first |> should.equal(Ok("├─ 1"))
  list.last(lines) |> should.equal(Ok("└─ 10000"))
}

pub fn render_table_many_siblings_preserves_order_and_count_test() {
  let lines =
    add_children(tree.root("root") |> tree.columns(["value"]), 1, 10_000)
    |> tree.render_table(spruce.no_color(), _)
    |> string.split("\n")

  list.length(lines) |> should.equal(10_001)
  list.first(lines) |> should.equal(Ok("root      value"))
  lines |> list.drop(1) |> list.first |> should.equal(Ok("├─ 1      1"))
  list.last(lines) |> should.equal(Ok("└─ 10000  10000"))
}

pub fn render_table_tall_cell_preserves_continuation_and_order_test() {
  let cell =
    list.repeat(Nil, 10_000)
    |> list.index_map(fn(_, index) { int.to_string(index + 1) })
    |> string.join("\n")
  let lines =
    tree.root("root")
    |> tree.child(child: tree.root("child\nnext") |> tree.columns([cell]))
    |> tree.render_table(spruce.no_color(), _)
    |> string.split("\n")

  list.length(lines) |> should.equal(10_001)
  lines |> list.drop(1) |> list.first |> should.equal(Ok("└─ child  1"))
  lines |> list.drop(2) |> list.first |> should.equal(Ok("   next   2"))
  list.last(lines) |> should.equal(Ok("          10000"))
}

pub fn render_table_wide_row_preserves_column_order_test() {
  let columns = ["first", ..list.repeat("x", 4998)] |> list.append(["last"])
  let rendered =
    tree.root("root")
    |> tree.columns(columns)
    |> tree.render_table(spruce.no_color(), _)

  string.starts_with(rendered, "root  first  x") |> should.be_true
  string.ends_with(rendered, "x  last") |> should.be_true
  string.split(rendered, "  ") |> list.length |> should.equal(5001)
}

fn add_children(parent: tree.Tree, index: Int, last: Int) -> tree.Tree {
  case index > last {
    True -> parent
    False ->
      add_children(
        tree.child(
          parent,
          child: tree.root(int.to_string(index))
            |> tree.columns([int.to_string(index)]),
        ),
        index + 1,
        last,
      )
  }
}
