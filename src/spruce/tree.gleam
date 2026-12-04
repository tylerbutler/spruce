//// Pure nested tree rendering.
////
//// Trees use the context's symbol mode for branch glyphs by default.
//// Call `unicode` or `ascii` to force a specific mode, or `branches` for
//// custom glyphs.
//// Multiline labels and table cells treat CRLF pairs as LF and preserve
//// standalone CR.

import gleam/bool
import gleam/int
import gleam/list
import gleam/string
import spruce.{type Spruce}
import spruce/align

/// The four tokens used to draw tree branches.
pub type BranchChars {
  BranchChars(
    branch_mid: String,
    branch_last: String,
    pipe: String,
    blank: String,
  )
}

type BranchStyle {
  Default
  TreeUnicode
  TreeAscii
  Custom(BranchChars)
}

type TableRow {
  TableRow(prefix: String, follow: String, label: String, columns: List(String))
}

/// A nested labelled tree.
pub opaque type Tree {
  Tree(
    label: String,
    columns: List(String),
    children: List(Tree),
    branch_style: BranchStyle,
  )
}

/// Build a tree root with no children.
pub fn root(label: String) -> Tree {
  Tree(label: label, columns: [], children: [], branch_style: Default)
}

/// Add a child to `parent`, preserving insertion order.
pub fn child(parent: Tree, child child: Tree) -> Tree {
  Tree(..parent, children: [child, ..parent.children])
}

/// Set cells that `render_table` places after this node's label.
pub fn columns(tree: Tree, columns: List(String)) -> Tree {
  Tree(..tree, columns:)
}

/// Force Unicode branch markers regardless of context mode.
pub fn unicode(tree: Tree) -> Tree {
  Tree(..tree, branch_style: TreeUnicode)
}

/// Force deterministic ASCII branch markers.
pub fn ascii(tree: Tree) -> Tree {
  Tree(..tree, branch_style: TreeAscii)
}

/// Set all four branch tokens used to render the tree.
pub fn branches(tree: Tree, chars: BranchChars) -> Tree {
  Tree(..tree, branch_style: Custom(chars))
}

/// Render a tree to a string.
pub fn render(context: Spruce, tree: Tree) -> String {
  render_with(context, tree, fn(label, _prefix_width, _depth, _last) { label })
}

/// Render a tree with a function that can transform each label.
///
/// The function receives the label, its prefix's visual width, its zero-based
/// depth, and whether it is the last child. The root has depth zero and is
/// always marked as last.
pub fn render_with(
  context: Spruce,
  tree: Tree,
  render_label: fn(String, Int, Int, Bool) -> String,
) -> String {
  let base = spruce.indent_prefix(context)
  let resolved = resolve_branch_style(context, tree.branch_style)
  let acc =
    render_label(tree.label, align.visual_length(base), 0, True)
    |> label_lines(base, base, _)
    |> list.reverse

  render_children(tree.children, resolved, 1, [], base, render_label, acc)
  |> list.reverse
  |> string.join("\n")
}

/// Render labels and their `columns` as an aligned, borderless table.
///
/// The tree label is the first column. Cell widths are ANSI-aware, and
/// multi-line labels and cells preserve the tree's continuation guides.
pub fn render_table(context: Spruce, tree: Tree) -> String {
  let base = spruce.indent_prefix(context)
  let resolved = resolve_branch_style(context, tree.branch_style)
  let rows =
    table_child_rows(tree.children, resolved, [], base, [
      TableRow(
        prefix: base,
        follow: base,
        label: tree.label,
        columns: tree.columns,
      ),
    ])
    |> list.reverse
  let column_count =
    rows
    |> list.map(fn(row) { list.length(row.columns) })
    |> list.fold(0, int.max)

  case column_count {
    0 -> render(context, tree)
    _ -> {
      let first_width = first_column_width(rows)
      let widths = table_column_widths(rows, column_count, 0, [])

      rows
      |> list.flat_map(render_table_row(_, first_width, widths))
      |> string.join("\n")
    }
  }
}

fn render_children(
  children: List(Tree),
  branch_style: BranchStyle,
  depth: Int,
  ancestors: List(Bool),
  base: String,
  render_label: fn(String, Int, Int, Bool) -> String,
  acc: List(String),
) -> List(String) {
  render_ordered_children(
    list.reverse(children),
    branch_style,
    depth,
    ancestors,
    base,
    render_label,
    acc,
  )
}

fn render_ordered_children(
  children: List(Tree),
  branch_style: BranchStyle,
  depth: Int,
  ancestors: List(Bool),
  base: String,
  render_label: fn(String, Int, Int, Bool) -> String,
  acc: List(String),
) -> List(String) {
  case children {
    [] -> acc
    [first, ..rest] -> {
      let acc =
        render_node(
          first,
          branch_style,
          depth,
          ancestors,
          base,
          list.is_empty(rest),
          render_label,
          acc,
        )
      render_ordered_children(
        rest,
        branch_style,
        depth,
        ancestors,
        base,
        render_label,
        acc,
      )
    }
  }
}

fn render_node(
  tree: Tree,
  branch_style: BranchStyle,
  depth: Int,
  ancestors: List(Bool),
  base: String,
  last: Bool,
  render_label: fn(String, Int, Int, Bool) -> String,
  acc: List(String),
) -> List(String) {
  let ancestor = ancestor_prefix(branch_style, ancestors)
  let prefix = base <> ancestor <> branch_token(branch_style, last)
  let follow = base <> ancestor <> ancestor_token(branch_style, last)
  let label = render_label(tree.label, align.visual_length(prefix), depth, last)

  let acc =
    label_lines(prefix, follow, label)
    |> list.fold(acc, fn(lines, line) { [line, ..lines] })
  render_children(
    tree.children,
    branch_style,
    depth + 1,
    list.append(ancestors, [last]),
    base,
    render_label,
    acc,
  )
}

fn label_lines(prefix: String, follow: String, label: String) -> List(String) {
  let label = string.replace(label, each: "\r\n", with: "\n")
  case string.split(label, "\n") {
    [] -> [prefix]
    [first, ..rest] -> [
      prefix <> first,
      ..list.map(rest, fn(line) { follow <> line })
    ]
  }
}

fn table_child_rows(
  children: List(Tree),
  branch_style: BranchStyle,
  ancestors: List(Bool),
  base: String,
  acc: List(TableRow),
) -> List(TableRow) {
  table_ordered_child_rows(
    list.reverse(children),
    branch_style,
    ancestors,
    base,
    acc,
  )
}

fn table_ordered_child_rows(
  children: List(Tree),
  branch_style: BranchStyle,
  ancestors: List(Bool),
  base: String,
  acc: List(TableRow),
) -> List(TableRow) {
  case children {
    [] -> acc
    [first, ..rest] -> {
      let acc =
        table_node_rows(
          first,
          branch_style,
          ancestors,
          base,
          list.is_empty(rest),
          acc,
        )
      table_ordered_child_rows(rest, branch_style, ancestors, base, acc)
    }
  }
}

fn table_node_rows(
  tree: Tree,
  branch_style: BranchStyle,
  ancestors: List(Bool),
  base: String,
  last: Bool,
  acc: List(TableRow),
) -> List(TableRow) {
  let ancestor = ancestor_prefix(branch_style, ancestors)
  let row =
    TableRow(
      prefix: base <> ancestor <> branch_token(branch_style, last),
      follow: base <> ancestor <> ancestor_token(branch_style, last),
      label: tree.label,
      columns: tree.columns,
    )

  table_child_rows(
    tree.children,
    branch_style,
    list.append(ancestors, [last]),
    base,
    [row, ..acc],
  )
}

fn render_table_row(
  row: TableRow,
  first_width: Int,
  widths: List(Int),
) -> List(String) {
  let label_lines =
    row.label
    |> string.replace(each: "\r\n", with: "\n")
    |> string.split("\n")
  let column_lines =
    list.map(row.columns, fn(cell) {
      cell
      |> string.replace(each: "\r\n", with: "\n")
      |> string.split("\n")
    })
  let height =
    column_lines
    |> list.map(list.length)
    |> list.fold(list.length(label_lines), int.max)

  render_table_row_lines(
    row,
    label_lines,
    column_lines,
    first_width,
    widths,
    0,
    height,
    [],
  )
}

fn render_table_row_lines(
  row: TableRow,
  label_lines: List(String),
  column_lines: List(List(String)),
  first_width: Int,
  widths: List(Int),
  index: Int,
  height: Int,
  acc: List(String),
) -> List(String) {
  case index >= height {
    True -> list.reverse(acc)
    False -> {
      let prefix = case index {
        0 -> row.prefix
        _ -> row.follow
      }
      let label = cell_at(label_lines, 0)
      let first =
        prefix
        <> align.pad_right(label, first_width - align.visual_length(prefix))
      let rest = render_table_columns(column_lines, widths, [])

      render_table_row_lines(
        row,
        list.drop(label_lines, 1),
        list.map(column_lines, list.drop(_, 1)),
        first_width,
        widths,
        index + 1,
        height,
        [first <> rest, ..acc],
      )
    }
  }
}

fn render_table_columns(
  columns: List(List(String)),
  widths: List(Int),
  acc: List(String),
) -> String {
  case columns, widths {
    [], _ | _, [] -> acc |> list.reverse |> string.concat
    [cell, ..rest], [width, ..rest_widths] -> {
      let value = cell_at(cell, 0)
      case rest {
        [] -> ["  " <> value, ..acc] |> list.reverse |> string.concat
        _ ->
          render_table_columns(rest, rest_widths, [
            "  " <> align.pad_right(value, width),
            ..acc
          ])
      }
    }
  }
}

fn first_column_width(rows: List(TableRow)) -> Int {
  list.fold(rows, 0, fn(width, row) {
    let prefix_width =
      int.max(align.visual_length(row.prefix), align.visual_length(row.follow))
    int.max(width, prefix_width + cell_width(row.label))
  })
}

fn table_column_widths(
  rows: List(TableRow),
  column_count: Int,
  index: Int,
  acc: List(Int),
) -> List(Int) {
  case index >= column_count {
    True -> list.reverse(acc)
    False -> {
      let width =
        rows
        |> list.map(fn(row) { cell_at(row.columns, index) |> cell_width })
        |> list.fold(0, int.max)

      table_column_widths(rows, column_count, index + 1, [width, ..acc])
    }
  }
}

fn cell_width(cell: String) -> Int {
  let #(width, _) = align.size(cell)
  width
}

fn cell_at(cells: List(String), index: Int) -> String {
  case cells, index {
    [], _ -> ""
    [cell, ..], 0 -> cell
    [_, ..rest], _ -> cell_at(rest, index - 1)
  }
}

fn ancestor_prefix(branch_style: BranchStyle, ancestors: List(Bool)) -> String {
  case ancestors {
    [] -> ""
    [last, ..rest] ->
      ancestor_token(branch_style, last) <> ancestor_prefix(branch_style, rest)
  }
}

fn branch_token(branch_style: BranchStyle, last: Bool) -> String {
  let chars = branch_chars(branch_style)
  use <- bool.guard(when: last, return: chars.branch_last)
  chars.branch_mid
}

fn ancestor_token(branch_style: BranchStyle, last: Bool) -> String {
  let chars = branch_chars(branch_style)
  use <- bool.guard(when: last, return: chars.blank)
  chars.pipe
}

fn branch_chars(branch_style: BranchStyle) -> BranchChars {
  case branch_style {
    Default | TreeUnicode ->
      BranchChars(
        branch_mid: "├─ ",
        branch_last: "└─ ",
        pipe: "│  ",
        blank: "   ",
      )
    TreeAscii ->
      BranchChars(
        branch_mid: "|- ",
        branch_last: "`- ",
        pipe: "|  ",
        blank: "   ",
      )
    Custom(chars) -> chars
  }
}

fn resolve_branch_style(context: Spruce, style: BranchStyle) -> BranchStyle {
  case style {
    Default ->
      case spruce.symbol_mode(context) {
        spruce.Unicode -> TreeUnicode
        spruce.Ascii -> TreeAscii
      }
    _ -> style
  }
}
