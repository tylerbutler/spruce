import birdie
import gleam/list
import gleam/string
import gleeunit/should
import spruce
import spruce/align
import spruce/border
import spruce/box
import spruce/detail
import spruce/item
import spruce/line
import spruce/markdown
import spruce/message
import spruce/output
import spruce/severity
import spruce/snapshot
import spruce/style
import spruce/table
import spruce/tree

const document = "# Build *report*\n\nA **ready build with nested *emphasis* inside** is available.\n\n> Review **the wrapped output** before release.\n\n1. Run the tests on both targets.\n2. Review the snapshots.\n\n```gleam\nlet ready = True\n```\n\nDone."

pub fn plain_markdown_document_test() -> Nil {
  markdown.render_with(
    spruce.no_color(),
    document,
    markdown.default_options() |> markdown.with_width(32),
  )
  |> snapshot.visible_output
  |> birdie.snap(title: "plain composed markdown document")
}

pub fn styled_markdown_document_test() -> Nil {
  markdown.render_with(
    spruce.with_color_level(spruce.Basic),
    document,
    markdown.default_options() |> markdown.with_width(32),
  )
  |> snapshot.visible_output
  |> birdie.snap(title: "styled composed markdown document")
}

pub fn styled_wrapped_table_test() -> Nil {
  let context = spruce.with_color_level(spruce.Basic) |> spruce.indented
  let status =
    style.render(
      context,
      style.new() |> style.fg(style.Green) |> style.bold,
      "ready for review",
    )

  table.new()
  |> table.headers(["Target", "Status"])
  |> table.rows([["Erlang", status], ["JavaScript", "run\n\nagain"]])
  |> table.column_widths([7, 9])
  |> table.column_alignments([table.Left, table.Center])
  |> table.row_separators(True)
  |> table.style_fn(fn(row, _column) {
    case row {
      table.Header -> style.new() |> style.bold
      table.Body(_) -> style.new() |> style.dim
    }
  })
  |> table.render(context, _)
  |> snapshot.visible_output
  |> birdie.snap(title: "styled wrapped table with multiline cells")
}

pub fn styled_wrapped_box_test() -> Nil {
  let context = spruce.with_color_level(spruce.Basic)
  let content =
    "Review "
    <> style.render(
      context,
      style.new() |> style.bold,
      "bold " <> style.render(context, style.new() |> style.dim, "and dim"),
    )
    <> " text before release.\n\nDone."

  box.render(
    context,
    content,
    box.new()
      |> box.title("Review")
      |> box.width(16)
      |> box.foreground(style.White)
      |> box.background(style.Blue)
      |> box.padding(top: 1, right: 1, bottom: 1, left: 1)
      |> box.margin(top: 0, right: 2, bottom: 1, left: 1),
  )
  |> snapshot.visible_output
  |> birdie.snap(title: "styled box with nested styles and wrapping")
}

pub fn grouped_layout_test() -> Nil {
  let context = spruce.no_color()
  let summary =
    table.new()
    |> table.headers(["Target", "State"])
    |> table.rows([["Erlang", "ready"], ["JS", "ready"]])
    |> table.column_widths([6, 5])
    |> table.render(context, _)
  let note =
    box.render(
      context,
      "Review both targets.",
      box.new() |> box.title("Next") |> box.width(12),
    )
  let layout =
    align.join_horizontal(align.End, [summary, "  ", note])
    |> align.place(
      width: 40,
      height: 7,
      horizontal: align.Center,
      vertical: align.Center,
      content: _,
    )
    |> fn(body) { align.join_vertical(align.Center, ["Build report", body]) }

  context
  |> output.new
  |> output.group("Release", fn(buffer) {
    buffer
    |> output.append(box.render(_, layout, box.plain()))
    |> output.blank
    |> output.append(message.info(_, "Review complete"))
  })
  |> output.append(message.success(_, "Ready"))
  |> output.to_string
  |> snapshot.visible_output
  |> birdie.snap(title: "grouped side by side layout")
}

pub fn box_border_and_sizing_catalog_test() -> Nil {
  let context = spruce.no_color() |> spruce.indented
  [
    #("R", border.Rounded),
    #("N", border.Normal),
    #("T", border.Thick),
    #("D", border.Double),
    #("H", border.Hidden),
  ]
  |> list.map(fn(entry) {
    let #(title, border) = entry
    box.render(
      context,
      "日\nx\nclipped",
      box.new()
        |> box.border(border)
        |> box.title(title)
        |> box.width(3)
        |> box.height(2)
        |> box.padding(top: 1, right: 2, bottom: 0, left: 0)
        |> box.align(horizontal: align.End, vertical: align.Start),
    )
  })
  |> align.join_horizontal(align.Start, _)
  |> snapshot.visible_output
  |> birdie.snap(
    title: "box border catalog with asymmetric padding and clipping",
  )
}

pub fn unicode_styled_wrapping_and_truncation_test() -> Nil {
  let opening = "\u{001b}[31m"
  let reset = "\u{001b}[39m"
  let link = "\u{001b}]8;;https://example.com\u{001b}\\"
  let close_link = "\u{001b}]8;;\u{001b}\\"
  let text = opening <> link <> "日 e\u{0301} ✅ done" <> close_link <> reset

  string.join(
    [
      "wrapped:",
      align.wrap(text <> "\n\nend \n", 7),
      "truncated:",
      align.truncate(text, width: 7, ellipsis: "…"),
      "narrow:",
      align.wrap("日✅", 1),
    ],
    "\n",
  )
  |> snapshot.visible_output
  |> birdie.snap(
    title: "alignment unicode styles and hyperlinks at wrap boundaries",
  )
}

pub fn styled_neighbors_and_oversized_placement_test() -> Nil {
  let columns =
    align.join_horizontal(align.Center, [
      "\u{001b}[41mA\n\n日\n",
      " | ",
      "\u{001b}[32mok\nnext",
    ])
  let oversized =
    align.place(
      width: 2,
      height: 1,
      horizontal: align.End,
      vertical: align.End,
      content: "日本\nx",
    )

  string.join(["columns:", columns, "oversized:", oversized], "\n")
  |> snapshot.visible_output
  |> birdie.snap(
    title: "alignment centered styled neighbors and oversized placement",
  )
}

pub fn ascii_nested_list_with_blank_labels_test() -> Nil {
  let context =
    spruce.no_color()
    |> spruce.with_symbol_mode(spruce.Ascii)
    |> spruce.indented

  item.new()
  |> item.nested(
    "Build\nboth targets",
    item.new()
      |> item.item("Erlang\n\nready")
      |> item.child("JavaScript", ["review\n"]),
  )
  |> item.item("")
  |> item.render(context, _)
  |> snapshot.visible_output
  |> birdie.snap(title: "list ascii nested multiline and blank labels")
}

pub fn ascii_styled_tree_columns_test() -> Nil {
  let context =
    spruce.with_color_level(spruce.Basic)
    |> spruce.with_symbol_mode(spruce.Ascii)
    |> spruce.indented

  tree.root("Build")
  |> tree.columns(["State", "Notes"])
  |> tree.child(
    child: tree.root("Erlang\nOTP")
    |> tree.columns(["\u{001b}[32mready\n\nnow\u{001b}[39m", "日"])
    |> tree.child(child: tree.root("tests") |> tree.columns(["pass"])),
  )
  |> tree.child(child: tree.root("JS") |> tree.columns(["next", ""]))
  |> tree.render_table(context, _)
  |> snapshot.visible_output
  |> birdie.snap(title: "tree ascii styled multiline columns and guides")
}

pub fn plain_status_catalog_test() -> Nil {
  status_catalog(spruce.no_color())
  |> snapshot.visible_output
  |> birdie.snap(title: "message unicode status catalog")
}

pub fn styled_ascii_status_catalog_test() -> Nil {
  spruce.with_color_level(spruce.Basic)
  |> spruce.with_symbol_mode(spruce.Ascii)
  |> spruce.indented
  |> status_catalog
  |> snapshot.visible_output
  |> birdie.snap(title: "message styled ascii indented status catalog")
}

fn status_catalog(context: spruce.Spruce) -> String {
  string.join(
    [
      message.success(context, "done"),
      message.fail(context, "nope"),
      message.start(context, "compiling"),
      message.ready(context, "listening"),
      message.info(context, "noted"),
      message.warn(context, "careful"),
      message.error(context, "broken"),
    ],
    "\n",
  )
}

pub fn composed_status_line_test() -> Nil {
  line.new("Built 日\nReview ✅")
  |> line.timestamp("2026-06-05T20:00:00Z")
  |> line.scope("build")
  |> line.severity(severity.Info)
  |> line.details(
    detail.new()
    |> detail.add(key: "target", value: "erlang")
    |> detail.add(key: "duration", value: "10ms"),
  )
  |> line.render(spruce.with_color_level(spruce.Basic) |> spruce.indented, _)
  |> snapshot.visible_output
  |> birdie.snap(title: "line timestamp severity scope and details")
}

pub fn visible_output_preserves_controls_spaces_and_line_breaks_test() -> Nil {
  snapshot.visible_output("\\x1b \u{001b}[1mhi\u{001b}[22m  \n\nend \r\\r\n")
  |> should.equal("\\\\x1b·\\x1b[1mhi\\x1b[22m··\n\nend·\\r\\\\r\n")
}
