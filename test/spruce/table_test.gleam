import gleam/int
import gleam/list
import gleam/string
import gleeunit/should
import spruce
import spruce/align
import spruce/border
import spruce/style
import spruce/table

pub fn table_normalizes_crlf_before_sizing_test() {
  table.new()
  |> table.rows([["abc\r\nx", "c"]])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌─────┬───┐\n" <> "│ abc │ c │\n" <> "│ x   │   │\n" <> "└─────┴───┘",
  )
}

pub fn table_normalizes_headers_and_body_with_mixed_line_endings_test() {
  list.each(
    [
      table.new(),
      table.new() |> table.column_widths([2]),
      table.new()
        |> table.width(0),
    ],
    fn(options) {
      options
      |> table.headers(["abc\r\n\r\nx\n"])
      |> table.rows([["def\r\n\nx\r\n"]])
      |> table.render(spruce.no_color(), _)
      |> should.equal(
        options
        |> table.headers(["abc\n\nx\n"])
        |> table.rows([["def\n\nx\n"]])
        |> table.render(spruce.no_color(), _),
      )
    },
  )
}

pub fn table_preserves_crlf_blank_lines_in_zero_width_cells_test() {
  table.new()
  |> table.headers(["\r\n"])
  |> table.rows([["\r\n\n"]])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌──┐\n"
    <> "│  │\n"
    <> "│  │\n"
    <> "├──┤\n"
    <> "│  │\n"
    <> "│  │\n"
    <> "│  │\n"
    <> "└──┘",
  )
}

pub fn table_preserves_standalone_carriage_return_test() {
  table.new()
  |> table.headers(["a\rb"])
  |> table.rows([["x\ry"]])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌────┐\n" <> "│ a\rb │\n" <> "├────┤\n" <> "│ x\ry │\n" <> "└────┘",
  )
}

pub fn table_preserves_carriage_return_before_crlf_in_headers_and_body_test() {
  table.new()
  |> table.headers(["a\r\r\nb\r\n"])
  |> table.rows([["x\r\r\ny\r\n"]])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌───┐\n"
    <> "│ a\r │\n"
    <> "│ b │\n"
    <> "│   │\n"
    <> "├───┤\n"
    <> "│ x\r │\n"
    <> "│ y │\n"
    <> "│   │\n"
    <> "└───┘",
  )
}

pub fn table_renders_headers_and_rows_no_color_test() {
  table.new()
  |> table.headers(["Name", "Lang"])
  |> table.rows([["Spruce", "Gleam"], ["Box", "UI"]])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌────────┬───────┐\n"
    <> "│ Name   │ Lang  │\n"
    <> "├────────┼───────┤\n"
    <> "│ Spruce │ Gleam │\n"
    <> "│ Box    │ UI    │\n"
    <> "└────────┴───────┘",
  )
}

pub fn table_aligns_bmp_emoji_headers_and_cells_test() {
  table.new()
  |> table.headers(["✅", "State"])
  |> table.rows([["❌", "ok"], ["x", "✨⭐"]])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌────┬───────┐\n"
    <> "│ ✅ │ State │\n"
    <> "├────┼───────┤\n"
    <> "│ ❌ │ ok    │\n"
    <> "│ x  │ ✨⭐  │\n"
    <> "└────┴───────┘",
  )
}

pub fn table_pads_short_rows_and_uses_ansi_aware_widths_test() {
  let red_long =
    style.render(
      spruce.with_color_level(spruce.TrueColor),
      style.new() |> style.fg(style.Red),
      "long",
    )

  let lines =
    table.new()
    |> table.headers(["A", "B"])
    |> table.rows([[red_long], ["x", "yy"]])
    |> table.render(spruce.no_color(), _)
    |> string.split("\n")

  let assert [top, _, _, first, second, bottom] = lines
  should.equal(align.visual_length(top), align.visual_length(first))
  should.equal(align.visual_length(top), align.visual_length(second))
  should.equal(align.visual_length(top), align.visual_length(bottom))
}

pub fn table_style_fn_applies_to_headers_with_header_context_test() {
  let rendered =
    table.new()
    |> table.headers(["H"])
    |> table.rows([["x"]])
    |> table.style_fn(fn(row_context, _col) {
      case row_context {
        table.Header -> style.new() |> style.bold
        table.Body(_) -> style.new() |> style.fg(style.Green)
      }
    })
    |> table.render(spruce.with_color_level(spruce.TrueColor), _)

  should.be_true(string.contains(rendered, "\u{001b}[1mH"))
  should.be_true(string.contains(rendered, "\u{001b}[32mx"))
}

pub fn table_style_fn_wraps_each_line_independently_test() {
  table.new()
  |> table.rows([["alpha beta", "z"]])
  |> table.column_widths([5, 1])
  |> table.style_fn(fn(_row_context, column) {
    case column {
      0 -> style.new() |> style.fg(style.Red)
      _ -> style.new()
    }
  })
  |> table.render(spruce.with_color_level(spruce.TrueColor), _)
  |> should.equal(
    "┌───────┬───┐\n"
    <> "│ \u{001b}[31malpha\u{001b}[39m │ z │\n"
    <> "│ \u{001b}[31mbeta\u{001b}[39m  │   │\n"
    <> "└───────┴───┘",
  )
}

pub fn empty_table_renders_empty_string_test() {
  table.new()
  |> table.render(spruce.no_color(), _)
  |> should.equal("")
}

pub fn table_respects_context_indentation_test() {
  table.new()
  |> table.headers(["Name"])
  |> table.rows([["Spruce"]])
  |> table.render(spruce.no_color() |> spruce.indented, _)
  |> string.split("\n")
  |> list.all(fn(line) { string.starts_with(line, "  ") })
  |> should.equal(True)
}

pub fn table_default_rendering_unchanged_test() {
  table.new()
  |> table.headers(["Name", "Lang"])
  |> table.rows([["Spruce", "Gleam"], ["Box", "UI"]])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌────────┬───────┐\n"
    <> "│ Name   │ Lang  │\n"
    <> "├────────┼───────┤\n"
    <> "│ Spruce │ Gleam │\n"
    <> "│ Box    │ UI    │\n"
    <> "└────────┴───────┘",
  )
}

pub fn table_column_widths_wrap_multiline_rows_test() {
  table.new()
  |> table.headers(["Col", "Other"])
  |> table.rows([["alpha beta gamma", "x"]])
  |> table.column_widths([5, 5])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌───────┬───────┐\n"
    <> "│ Col   │ Other │\n"
    <> "├───────┼───────┤\n"
    <> "│ alpha │ x     │\n"
    <> "│ beta  │       │\n"
    <> "│ gamma │       │\n"
    <> "└───────┴───────┘",
  )
}

pub fn table_grid_preserves_graphemes_wider_than_wrap_limit_test() {
  list.each(
    [table.new() |> table.column_widths([1]), table.new() |> table.width(5)],
    fn(options) {
      let rendered =
        options
        |> table.rows([["日"], ["x"]])
        |> table.render(spruce.no_color(), _)

      rendered
      |> string.split("\n")
      |> list.map(align.visual_length)
      |> should.equal([6, 6, 6, 6])
      rendered
      |> should.equal("┌────┐\n" <> "│ 日 │\n" <> "│ x  │\n" <> "└────┘")
    },
  )
}

pub fn table_overwide_grid_keeps_header_and_body_wrap_limits_test() {
  let rendered =
    table.new()
    |> table.headers(["\u{001b}[31m日\u{001b}[39m", "ab"])
    |> table.rows([[], ["xy", "日\nz"], ["x"]])
    |> table.column_widths([1, 1])
    |> table.column_alignments([table.Right, table.Center])
    |> table.row_separators(True)
    |> table.render(spruce.no_color(), _)

  rendered
  |> should.equal(
    "┌────┬────┐\n"
    <> "│ \u{001b}[31m日\u{001b}[39m │ a  │\n"
    <> "│    │ b  │\n"
    <> "├────┼────┤\n"
    <> "│    │    │\n"
    <> "├────┼────┤\n"
    <> "│  x │ 日 │\n"
    <> "│  y │ z  │\n"
    <> "├────┼────┤\n"
    <> "│  x │    │\n"
    <> "└────┴────┘",
  )
  rendered
  |> string.split("\n")
  |> list.map(align.visual_length)
  |> should.equal(list.repeat(11, 11))
}

pub fn hidden_table_overwide_grid_keeps_wrap_limits_test() {
  list.each(
    [table.new() |> table.column_widths([1]), table.new() |> table.width(3)],
    fn(options) {
      let rendered =
        options
        |> table.border(border.Hidden)
        |> table.rows([["日"], ["xy"]])
        |> table.render(spruce.no_color(), _)

      rendered |> should.equal(" 日 \n x  \n y  ")
      rendered
      |> string.split("\n")
      |> list.map(align.visual_length)
      |> should.equal([4, 4, 4])
    },
  )
}

pub fn table_width_distributes_column_caps_test() {
  table.new()
  |> table.headers(["A", "B"])
  |> table.rows([["abcdef", "wxyz"]])
  |> table.width(16)
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌───────┬──────┐\n"
    <> "│ A     │ B    │\n"
    <> "├───────┼──────┤\n"
    <> "│ abcde │ wxyz │\n"
    <> "│ f     │      │\n"
    <> "└───────┴──────┘",
  )
}

pub fn hidden_table_width_uses_borderless_overhead_test() {
  table.new()
  |> table.rows([["abcdef", "uvwxyz"]])
  |> table.border(border.Hidden)
  |> table.width(16)
  |> table.render(spruce.no_color(), _)
  |> should.equal(" abcdef  uvwxyz ")
}

pub fn hidden_table_width_handles_one_column_test() {
  table.new()
  |> table.rows([["abcdef"]])
  |> table.border(border.Hidden)
  |> table.width(8)
  |> table.render(spruce.no_color(), _)
  |> should.equal(" abcdef ")
}

pub fn hidden_table_width_applies_to_headers_and_body_test() {
  table.new()
  |> table.headers(["abcdef", "uvwxyz"])
  |> table.rows([["ghijkl", "mnopqr"]])
  |> table.border(border.Hidden)
  |> table.width(16)
  |> table.render(spruce.no_color(), _)
  |> should.equal(" abcdef  uvwxyz \n ghijkl  mnopqr ")
}

pub fn hidden_table_width_matches_explicit_column_widths_test() {
  let with_width =
    table.new()
    |> table.rows([["abcdef", "uvwxyz"]])
    |> table.border(border.Hidden)
    |> table.width(16)
    |> table.render(spruce.no_color(), _)
  let with_column_widths =
    table.new()
    |> table.rows([["abcdef", "uvwxyz"]])
    |> table.border(border.Hidden)
    |> table.column_widths([6, 6])
    |> table.render(spruce.no_color(), _)

  should.equal(with_width, with_column_widths)
}

pub fn hidden_table_width_clamps_narrow_values_test() {
  table.new()
  |> table.rows([["ab", "cd"]])
  |> table.border(border.Hidden)
  |> table.width(0)
  |> table.render(spruce.no_color(), _)
  |> should.equal(" a  c \n b  d ")
}

pub fn table_column_alignments_apply_with_explicit_widths_test() {
  table.new()
  |> table.headers(["Left", "Center", "Right"])
  |> table.rows([["a", "b", "c"]])
  |> table.column_widths([5, 6, 5])
  |> table.column_alignments([table.Left, table.Center, table.Right])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌──────┬────────┬───────┐\n"
    <> "│ Left │ Center │ Right │\n"
    <> "├──────┼────────┼───────┤\n"
    <> "│ a    │   b    │     c │\n"
    <> "└──────┴────────┴───────┘",
  )
}

pub fn table_missing_column_alignments_default_to_left_test() {
  table.new()
  |> table.rows([["long", "wide"], ["x", "y"]])
  |> table.column_alignments([table.Right])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌──────┬──────┐\n"
    <> "│ long │ wide │\n"
    <> "│    x │ y    │\n"
    <> "└──────┴──────┘",
  )
}

pub fn table_extra_column_alignments_are_ignored_test() {
  table.new()
  |> table.rows([["long"], ["x"]])
  |> table.column_alignments([table.Center, table.Right])
  |> table.render(spruce.no_color(), _)
  |> should.equal("┌──────┐\n" <> "│ long │\n" <> "│  x   │\n" <> "└──────┘")
}

pub fn table_alignment_is_ansi_aware_after_styling_test() {
  table.new()
  |> table.rows([["long"], ["x"]])
  |> table.column_alignments([table.Right])
  |> table.style_fn(fn(_row_context, _column) {
    style.new() |> style.fg(style.Red)
  })
  |> table.render(spruce.with_color_level(spruce.TrueColor), _)
  |> should.equal(
    "┌──────┐\n"
    <> "│ \u{001b}[31mlong\u{001b}[39m │\n"
    <> "│    \u{001b}[31mx\u{001b}[39m │\n"
    <> "└──────┘",
  )
}

pub fn table_rounded_border_style_test() {
  table.new()
  |> table.headers(["A", "B"])
  |> table.rows([["x", "y"]])
  |> table.border(border.Rounded)
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "╭───┬───╮\n"
    <> "│ A │ B │\n"
    <> "├───┼───┤\n"
    <> "│ x │ y │\n"
    <> "╰───┴───╯",
  )
}

pub fn table_custom_border_uses_left_glyph_for_inner_dividers_test() -> Nil {
  table.new()
  |> table.border(
    border.Custom(border.BorderChars(
      top: "-",
      bottom: "=",
      left: "[",
      right: "]",
      top_left: "+",
      top_right: "+",
      bottom_left: "+",
      bottom_right: "+",
    )),
  )
  |> table.headers(["A", "B", "C"])
  |> table.rows([["a\nb", "c", "d"], ["e"]])
  |> table.row_separators(True)
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "+-----------+\n"
    <> "[ A [ B [ C ]\n"
    <> "[-----------]\n"
    <> "[ a [ c [ d ]\n"
    <> "[ b [   [   ]\n"
    <> "[-----------]\n"
    <> "[ e [   [   ]\n"
    <> "+===========+",
  )
}

pub fn table_thick_border_style_test() {
  table.new()
  |> table.headers(["A", "B"])
  |> table.rows([["x", "y"]])
  |> table.border(border.Thick)
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┏━━━┳━━━┓\n"
    <> "┃ A ┃ B ┃\n"
    <> "┣━━━╋━━━┫\n"
    <> "┃ x ┃ y ┃\n"
    <> "┗━━━┻━━━┛",
  )
}

pub fn table_double_border_style_test() {
  table.new()
  |> table.headers(["A", "B"])
  |> table.rows([["x", "y"]])
  |> table.border(border.Double)
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "╔═══╦═══╗\n"
    <> "║ A ║ B ║\n"
    <> "╠═══╬═══╣\n"
    <> "║ x ║ y ║\n"
    <> "╚═══╩═══╝",
  )
}

pub fn table_row_separators_between_body_rows_test() {
  table.new()
  |> table.rows([["a"], ["b"]])
  |> table.row_separators(True)
  |> table.render(spruce.no_color(), _)
  |> should.equal("┌───┐\n" <> "│ a │\n" <> "├───┤\n" <> "│ b │\n" <> "└───┘")
}

pub fn table_hidden_border_no_blank_lines_test() {
  let result =
    table.new()
    |> table.headers(["A", "B"])
    |> table.rows([["x", "y"]])
    |> table.border(border.Hidden)
    |> table.render(spruce.no_color(), _)

  // Exactly two lines: header + one body row; no leading or trailing blank line.
  let lines = string.split(result, "\n")
  should.equal(list.length(lines), 2)
  let assert [first, last] = lines
  should.be_false(string.is_empty(string.trim(first)))
  should.be_false(string.is_empty(string.trim(last)))
  should.be_true(string.contains(result, "A"))
  should.be_true(string.contains(result, "x"))
}

pub fn table_hidden_border_exact_output_test() {
  table.new()
  |> table.rows([["foo", "bar"], ["x", "yy"]])
  |> table.border(border.Hidden)
  |> table.render(spruce.no_color(), _)
  |> should.equal(" foo  bar \n x    yy  ")
}

pub fn table_expands_tabs_to_tab_stops_test() {
  table.new()
  |> table.headers(["k\tv"])
  |> table.rows([["key\tvalue"]])
  |> table.render(spruce.no_color(), _)
  |> should.equal(
    "┌───────────────┐\n"
    <> "│ k       v     │\n"
    <> "├───────────────┤\n"
    <> "│ key     value │\n"
    <> "└───────────────┘",
  )
}

pub fn table_many_body_rows_preserves_order_and_count_test() {
  let rows =
    list.repeat(Nil, 10_000)
    |> list.index_map(fn(_, index) { [int.to_string(index + 1)] })
  let lines =
    table.new()
    |> table.rows(rows)
    |> table.render(spruce.no_color(), _)
    |> string.split("\n")

  list.length(lines) |> should.equal(10_002)
  lines |> list.drop(1) |> list.first |> should.equal(Ok("│ 1     │"))
  lines |> list.drop(10_000) |> list.first |> should.equal(Ok("│ 10000 │"))
}

pub fn table_tall_cell_preserves_line_order_test() {
  let cell =
    list.repeat(Nil, 10_000)
    |> list.index_map(fn(_, index) { int.to_string(index + 1) })
    |> string.join("\n")
  let lines =
    table.new()
    |> table.rows([[cell, "short"]])
    |> table.render(spruce.no_color(), _)
    |> string.split("\n")

  list.length(lines) |> should.equal(10_002)
  lines |> list.drop(1) |> list.first |> should.equal(Ok("│ 1     │ short │"))
  lines
  |> list.drop(10_000)
  |> list.first
  |> should.equal(Ok("│ 10000 │       │"))
}

pub fn table_unequal_cells_keep_blank_lines_and_short_row_padding_test() -> Nil {
  table.new()
  |> table.headers(["A"])
  |> table.rows([["a\r\n\nb\n", "xy"], [], ["z", "q", "end"]])
  |> table.row_separators(True)
  |> table.column_alignments([table.Right])
  |> table.render(spruce.no_color() |> spruce.indented, _)
  |> should.equal(
    "  ┌───┬────┬─────┐\n"
    <> "  │ A │    │     │\n"
    <> "  ├───┼────┼─────┤\n"
    <> "  │ a │ xy │     │\n"
    <> "  │   │    │     │\n"
    <> "  │ b │    │     │\n"
    <> "  │   │    │     │\n"
    <> "  ├───┼────┼─────┤\n"
    <> "  │   │    │     │\n"
    <> "  ├───┼────┼─────┤\n"
    <> "  │ z │ q  │ end │\n"
    <> "  └───┴────┴─────┘",
  )
}

pub fn table_wide_row_preserves_cells_and_borders_test() {
  let row = ["a", ..list.repeat("x", 4094)] |> list.append(["z"])
  let lines =
    table.new()
    |> table.rows([row])
    |> table.column_widths(list.repeat(1, 4096))
    |> table.column_alignments(list.repeat(table.Right, 4096))
    |> table.render(spruce.no_color(), _)
    |> string.split("\n")

  let assert [top, body, bottom] = lines
  string.split(top, "┬") |> list.length |> should.equal(4096)
  string.starts_with(top, "┌───┬") |> should.be_true
  string.ends_with(top, "┬───┐") |> should.be_true
  string.split(body, "│") |> list.length |> should.equal(4098)
  string.starts_with(body, "│ a │ x │") |> should.be_true
  string.ends_with(body, "│ x │ z │") |> should.be_true
  string.split(bottom, "┴") |> list.length |> should.equal(4096)
  string.starts_with(bottom, "└───┴") |> should.be_true
  string.ends_with(bottom, "┴───┘") |> should.be_true
}

pub fn table_style_indices_and_separators_preserve_multiline_order_test() {
  table.new()
  |> table.rows([["a\nb", "c"], ["d", "e\nf"]])
  |> table.row_separators(True)
  |> table.style_fn(fn(row, column) {
    case row, column {
      table.Body(0), 0 -> style.new() |> style.bold
      table.Body(1), 1 -> style.new() |> style.italic
      _, _ -> style.new()
    }
  })
  |> table.render(spruce.with_color_level(spruce.TrueColor), _)
  |> should.equal(
    "┌───┬───┐\n"
    <> "│ \u{001b}[1ma\u{001b}[22m │ c │\n"
    <> "│ \u{001b}[1mb\u{001b}[22m │   │\n"
    <> "├───┼───┤\n"
    <> "│ d │ \u{001b}[3me\u{001b}[23m │\n"
    <> "│   │ \u{001b}[3mf\u{001b}[23m │\n"
    <> "└───┴───┘",
  )
}
