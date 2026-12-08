//// Bordered, ANSI-aware data table rendering.

import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import spruce.{type Spruce}
import spruce/align
import spruce/border.{type Border, type BorderChars}
import spruce/style

/// Identifies the row kind passed to a `style_fn`.
pub type RowContext {
  /// The header row.
  Header
  /// A zero-based body row.
  Body(index: Int)
}

/// Horizontal alignment for a table column.
pub type Align {
  Left
  Center
  Right
}

/// A table of string cells with an optional header row. Build one with `new`
/// and the configuration functions in this module, then render it with `render`.
pub opaque type Table {
  Table(
    headers: List(String),
    rows: List(List(String)),
    style_fn: Option(fn(RowContext, Int) -> style.Style),
    width: Option(Int),
    column_widths: Option(List(Int)),
    alignments: List(Align),
    border: Border,
    row_separators: Bool,
  )
}

type GridChars {
  GridChars(
    border: BorderChars,
    top_mid: String,
    left_mid: String,
    cross: String,
    right_mid: String,
    bottom_mid: String,
  )
}

/// Create an empty table.
pub fn new() -> Table {
  Table(
    headers: [],
    rows: [],
    style_fn: None,
    width: None,
    column_widths: None,
    alignments: [],
    border: border.Normal,
    row_separators: False,
  )
}

/// Set the optional header row.
pub fn headers(table: Table, headers: List(String)) -> Table {
  Table(..table, headers: headers)
}

/// Set the body rows. Short rows are padded with empty cells at render time.
pub fn rows(table: Table, rows: List(List(String))) -> Table {
  Table(..table, rows: rows)
}

/// Set a per-cell style function.
///
/// The `RowContext` argument is `Header` for header cells and `Body(index)` for
/// zero-based body row cells.
pub fn style_fn(
  table: Table,
  style_fn: fn(RowContext, Int) -> style.Style,
) -> Table {
  Table(..table, style_fn: Some(style_fn))
}

/// Set a target visual width for the overall table.
///
/// The available width after visible borders and cell padding is distributed
/// evenly across columns. Each column's width limit is at least one cell, so a
/// narrow target can produce a wider table. Cells that exceed their column width
/// are wrapped with `spruce/align.wrap`.
/// A grapheme wider than its wrap limit is preserved and expands the grid to
/// keep it aligned, which can also make the table wider than the target.
pub fn width(table: Table, width: Int) -> Table {
  Table(..table, width: Some(non_negative(width)), column_widths: None)
}

/// Constrain columns to maximum visual widths.
///
/// Widths less than one are ignored. Columns without a corresponding configured
/// width use their natural content width.
/// A grapheme wider than its wrap limit expands the grid to keep it aligned.
pub fn column_widths(table: Table, widths: List(Int)) -> Table {
  Table(..table, column_widths: Some(widths), width: None)
}

/// Set horizontal alignment by column.
///
/// Columns without a corresponding alignment are left-aligned.
pub fn column_alignments(table: Table, alignments: List(Align)) -> Table {
  Table(..table, alignments: alignments)
}

/// Set the table border style.
///
/// Junctions are exact for Normal, Rounded, Thick, and Double. Other border
/// styles approximate junctions from their edge characters.
/// Inner vertical dividers use the left edge character.
pub fn border(table: Table, border: Border) -> Table {
  Table(..table, border: border)
}

/// Toggle separator lines between body rows.
pub fn row_separators(table: Table, enabled: Bool) -> Table {
  Table(..table, row_separators: enabled)
}

/// Render a table as a bordered grid.
/// CRLF pairs in headers and body cells are treated as LF line endings.
/// Standalone CR characters and explicit blank lines are preserved.
pub fn render(context: Spruce, table: Table) -> String {
  let column_count = count_columns(table.headers, table.rows)

  case column_count {
    0 -> ""
    _ -> {
      let hidden = case table.border {
        border.Hidden -> True
        border.Normal
        | border.Rounded
        | border.Thick
        | border.Double
        | border.Block
        | border.Custom(_) -> False
      }
      let wrap_widths =
        resolved_column_widths(
          column_count,
          table.headers,
          table.rows,
          table.width,
          table.column_widths,
          hidden,
        )
      let headers = wrap_row(table.headers, wrap_widths)
      let rows = list.map(table.rows, wrap_row(_, wrap_widths))
      let widths =
        list.zip(
          wrap_widths,
          natural_column_widths(column_count, headers, rows),
        )
        |> list.map(fn(pair) { int.max(pair.0, pair.1) })
      let chars = grid_chars(table.border)
      let inner_separator = case
        !hidden && { table.row_separators || !list.is_empty(headers) }
      {
        True -> render_inner_separator(widths, chars)
        False -> ""
      }
      let body =
        render_body_rows(
          context,
          rows,
          widths,
          table.alignments,
          table.style_fn,
          chars,
          table.row_separators && !hidden,
          inner_separator,
          0,
          [],
        )

      let lines = case hidden {
        True ->
          render_header_plain(
            context,
            headers,
            widths,
            table.alignments,
            table.style_fn,
            chars,
          )
          |> list.append(body)
        False ->
          [render_top(widths, chars)]
          |> list.append(render_header(
            context,
            headers,
            widths,
            table.alignments,
            table.style_fn,
            chars,
            body,
            inner_separator,
          ))
          |> list.append(body)
          |> list.append([render_bottom(widths, chars)])
      }

      let indent = spruce.indent_prefix(context)
      lines
      |> list.map(fn(line) { indent <> line })
      |> string.join("\n")
    }
  }
}

fn count_columns(headers: List(String), rows: List(List(String))) -> Int {
  rows
  |> list.map(list.length)
  |> list.fold(list.length(headers), int.max)
}

fn natural_column_widths(
  column_count: Int,
  headers: List(String),
  rows: List(List(String)),
) -> List(Int) {
  list.fold([headers, ..rows], list.repeat(0, column_count), fn(widths, row) {
    column_widths_loop(row, widths, [])
  })
}

fn column_widths_loop(
  row: List(String),
  widths: List(Int),
  acc: List(Int),
) -> List(Int) {
  case row, widths {
    [], _ -> list.fold(acc, widths, fn(tail, width) { [width, ..tail] })
    _, [] -> list.reverse(acc)
    [cell, ..cells], [width, ..rest] ->
      column_widths_loop(cells, rest, [int.max(width, cell_width(cell)), ..acc])
  }
}

fn resolved_column_widths(
  column_count: Int,
  headers: List(String),
  rows: List(List(String)),
  table_width: Option(Int),
  max_widths: Option(List(Int)),
  hidden: Bool,
) -> List(Int) {
  let natural = natural_column_widths(column_count, headers, rows)

  case max_widths {
    Some(widths) -> cap_widths(natural, widths, [])
    None ->
      case table_width {
        Some(width) ->
          cap_widths(
            natural,
            distributed_widths(column_count, width, hidden),
            [],
          )
        None -> natural
      }
  }
}

fn cell_width(cell: String) -> Int {
  let #(width, _) = align.size(cell)
  width
}

fn cap_widths(
  natural: List(Int),
  caps: List(Int),
  acc: List(Int),
) -> List(Int) {
  case natural, caps {
    [], _ -> list.reverse(acc)
    [width, ..rest], [] -> cap_widths(rest, [], [width, ..acc])
    [width, ..rest], [cap, ..cap_rest] if cap > 0 ->
      cap_widths(rest, cap_rest, [int.min(width, cap), ..acc])
    [width, ..rest], [_, ..cap_rest] ->
      cap_widths(rest, cap_rest, [width, ..acc])
  }
}

fn distributed_widths(
  column_count: Int,
  table_width: Int,
  hidden: Bool,
) -> List(Int) {
  let border_width = case hidden {
    True -> 0
    False -> column_count + 1
  }
  let total_cell_width =
    int.max(1, table_width - { column_count * 2 + border_width })
  let base = int.max(1, total_cell_width / column_count)
  let extra = total_cell_width - { base * column_count }

  distributed_widths_loop(column_count, base, extra, [])
}

fn distributed_widths_loop(
  remaining: Int,
  base: Int,
  extra: Int,
  acc: List(Int),
) -> List(Int) {
  case remaining {
    0 -> list.reverse(acc)
    _ -> {
      let add = case extra > 0 {
        True -> 1
        False -> 0
      }
      distributed_widths_loop(remaining - 1, base, extra - add, [
        base + add,
        ..acc
      ])
    }
  }
}

fn render_header(
  context: Spruce,
  headers: List(String),
  widths: List(Int),
  alignments: List(Align),
  maybe_style: Option(fn(RowContext, Int) -> style.Style),
  chars: GridChars,
  body: List(String),
  inner_separator: String,
) -> List(String) {
  case headers {
    [] -> []
    _ -> {
      let header =
        render_row(
          context,
          headers,
          widths,
          alignments,
          maybe_style,
          Header,
          chars,
        )

      case body {
        [] -> header
        _ -> header |> list.append([inner_separator])
      }
    }
  }
}

fn render_header_plain(
  context: Spruce,
  headers: List(String),
  widths: List(Int),
  alignments: List(Align),
  maybe_style: Option(fn(RowContext, Int) -> style.Style),
  chars: GridChars,
) -> List(String) {
  case headers {
    [] -> []
    _ ->
      render_row(
        context,
        headers,
        widths,
        alignments,
        maybe_style,
        Header,
        chars,
      )
  }
}

fn render_body_rows(
  context: Spruce,
  rows: List(List(String)),
  widths: List(Int),
  alignments: List(Align),
  maybe_style: Option(fn(RowContext, Int) -> style.Style),
  chars: GridChars,
  row_separators: Bool,
  inner_separator: String,
  row_index: Int,
  acc: List(String),
) -> List(String) {
  case rows {
    [] -> list.reverse(acc)
    [row, ..rest] -> {
      let rendered =
        render_row(
          context,
          row,
          widths,
          alignments,
          maybe_style,
          Body(row_index),
          chars,
        )
      let acc = list.fold(rendered, acc, fn(lines, line) { [line, ..lines] })
      let acc = case row_separators, rest {
        True, [_, ..] -> [inner_separator, ..acc]
        _, _ -> acc
      }

      render_body_rows(
        context,
        rest,
        widths,
        alignments,
        maybe_style,
        chars,
        row_separators,
        inner_separator,
        row_index + 1,
        acc,
      )
    }
  }
}

fn render_row(
  context: Spruce,
  row: List(String),
  widths: List(Int),
  alignments: List(Align),
  maybe_style: Option(fn(RowContext, Int) -> style.Style),
  row_context: RowContext,
  chars: GridChars,
) -> List(String) {
  let cells =
    render_cell_lines(context, row, widths, maybe_style, row_context, 0, [])
  let height = max_cell_height(cells, 1)

  render_row_lines(cells, widths, alignments, chars, height, 0, [])
}

fn render_cell_lines(
  context: Spruce,
  row: List(String),
  widths: List(Int),
  maybe_style: Option(fn(RowContext, Int) -> style.Style),
  row_context: RowContext,
  col_index: Int,
  acc: List(List(String)),
) -> List(List(String)) {
  case widths {
    [] -> list.reverse(acc)
    [_, ..rest] -> {
      let lines =
        cell_at(row, 0)
        |> string.split("\n")
        |> list.map(apply_style(_, context, maybe_style, row_context, col_index))

      render_cell_lines(
        context,
        list.drop(row, 1),
        rest,
        maybe_style,
        row_context,
        col_index + 1,
        [lines, ..acc],
      )
    }
  }
}

fn wrap_row(row: List(String), widths: List(Int)) -> List(String) {
  list.zip(row, widths)
  |> list.map(fn(pair) { wrap_cell(pair.0, pair.1) })
}

fn wrap_cell(cell: String, width: Int) -> String {
  case width <= 0 {
    True -> string.replace(cell, each: "\r\n", with: "\n")
    False -> align.wrap(cell, width)
  }
}

fn max_cell_height(cells: List(List(String)), minimum: Int) -> Int {
  cells
  |> list.map(list.length)
  |> list.fold(minimum, int.max)
}

fn render_row_lines(
  cells: List(List(String)),
  widths: List(Int),
  alignments: List(Align),
  chars: GridChars,
  height: Int,
  index: Int,
  acc: List(String),
) -> List(String) {
  case index >= height {
    True -> list.reverse(acc)
    False -> {
      let line =
        chars.border.left
        <> render_cell_line(cells, widths, alignments, chars.border.left, [])
        <> chars.border.right

      render_row_lines(
        list.map(cells, list.drop(_, 1)),
        widths,
        alignments,
        chars,
        height,
        index + 1,
        [line, ..acc],
      )
    }
  }
}

fn render_cell_line(
  cells: List(List(String)),
  widths: List(Int),
  alignments: List(Align),
  separator: String,
  acc: List(String),
) -> String {
  case widths {
    [] -> acc |> list.reverse |> string.concat
    [width, ..rest] -> {
      let content =
        case cells {
          [] -> ""
          [lines, ..] -> cell_at(lines, 0)
        }
        |> align_cell(width, case alignments {
          [] -> Left
          [alignment, ..] -> alignment
        })

      let inner_separator = case rest {
        [] -> ""
        _ -> separator
      }

      render_cell_line(
        list.drop(cells, 1),
        rest,
        list.drop(alignments, 1),
        separator,
        [" " <> content <> " " <> inner_separator, ..acc],
      )
    }
  }
}

fn align_cell(content: String, width: Int, alignment: Align) -> String {
  case alignment {
    Left -> align.pad_right(content, width)
    Center -> align.pad_center(content, width)
    Right -> align.pad_left(content, width)
  }
}

fn apply_style(
  content: String,
  context: Spruce,
  maybe_style: Option(fn(RowContext, Int) -> style.Style),
  row_context: RowContext,
  col_index: Int,
) -> String {
  case maybe_style {
    None -> content
    Some(style_fn) ->
      style.render(context, style_fn(row_context, col_index), content)
  }
}

fn cell_at(row: List(String), index: Int) -> String {
  case row, index {
    [], _ -> ""
    [cell, ..], 0 -> cell
    [_, ..rest], _ -> cell_at(rest, index - 1)
  }
}

fn render_top(widths: List(Int), chars: GridChars) -> String {
  render_separator(
    widths,
    chars.border.top_left,
    chars.top_mid,
    chars.border.top_right,
    chars.border.top,
  )
}

fn render_inner_separator(widths: List(Int), chars: GridChars) -> String {
  render_separator(
    widths,
    chars.left_mid,
    chars.cross,
    chars.right_mid,
    chars.border.top,
  )
}

fn render_bottom(widths: List(Int), chars: GridChars) -> String {
  render_separator(
    widths,
    chars.border.bottom_left,
    chars.bottom_mid,
    chars.border.bottom_right,
    chars.border.bottom,
  )
}

fn render_separator(
  widths: List(Int),
  left: String,
  mid: String,
  right: String,
  horizontal: String,
) -> String {
  left <> render_separator_cells(widths, mid, right, horizontal, [])
}

fn render_separator_cells(
  widths: List(Int),
  mid: String,
  right: String,
  horizontal: String,
  acc: List(String),
) -> String {
  case widths {
    [] -> acc |> list.reverse |> string.concat
    [width, ..rest] -> {
      let segment = string.repeat(horizontal, width + 2)
      let separator = case rest {
        [] -> right
        _ -> mid
      }

      render_separator_cells(rest, mid, right, horizontal, [
        segment <> separator,
        ..acc
      ])
    }
  }
}

fn grid_chars(border: Border) -> GridChars {
  let chars = border.chars(border)

  case border {
    border.Normal | border.Rounded ->
      junctions(chars, top: "┬", left: "├", cross: "┼", right: "┤", bottom: "┴")
    border.Thick ->
      junctions(chars, top: "┳", left: "┣", cross: "╋", right: "┫", bottom: "┻")
    border.Double ->
      junctions(chars, top: "╦", left: "╠", cross: "╬", right: "╣", bottom: "╩")
    border.Block | border.Hidden | border.Custom(_) ->
      junctions(
        chars,
        top: chars.top,
        left: chars.left,
        cross: chars.top,
        right: chars.right,
        bottom: chars.bottom,
      )
  }
}

fn junctions(
  chars: BorderChars,
  top top: String,
  left left: String,
  cross cross: String,
  right right: String,
  bottom bottom: String,
) -> GridChars {
  GridChars(
    border: chars,
    top_mid: top,
    left_mid: left,
    cross: cross,
    right_mid: right,
    bottom_mid: bottom,
  )
}

fn non_negative(value: Int) -> Int {
  int.max(0, value)
}
