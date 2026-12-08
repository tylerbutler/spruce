import birdie
import gleam/list
import gleam/string
import gleeunit/should
import spruce
import spruce/align
import spruce/message
import spruce/output
import spruce/snapshot
import spruce/style
import spruce/symbol

pub fn new_is_empty_test() {
  spruce.no_color()
  |> output.new
  |> output.to_string
  |> should.equal("")
}

pub fn append_threads_context_test() {
  spruce.no_color()
  |> output.new
  |> output.append(message.success(_, "done"))
  |> output.append(message.info(_, "next"))
  |> output.to_string
  |> should.equal("✔ success done\nℹ︎ info next")
}

pub fn text_appends_raw_test() {
  spruce.no_color()
  |> output.new
  |> output.text("plain")
  |> output.blank
  |> output.text("after blank")
  |> output.to_string
  |> should.equal("plain\n\nafter blank")
}

pub fn group_indents_body_test() {
  spruce.no_color()
  |> output.new
  |> output.group("Tests", fn(buffer) {
    buffer |> output.append(message.info(_, "running"))
  })
  |> output.to_string
  |> should.equal("▸ Tests\n  ℹ︎ info running")
}

pub fn group_restores_outer_depth_test() {
  spruce.no_color()
  |> output.new
  |> output.group("Build", fn(buffer) {
    buffer |> output.append(message.start(_, "x"))
  })
  |> output.append(message.success(_, "done"))
  |> output.to_string
  |> should.equal("▸ Build\n  ◐ start x\n✔ success done")
}

pub fn nested_groups_test() {
  spruce.no_color()
  |> output.new
  |> output.group("Outer", fn(buffer) {
    buffer
    |> output.append(message.info(_, "a"))
    |> output.group("Inner", fn(buffer) {
      buffer |> output.append(message.info(_, "b"))
    })
  })
  |> output.to_string
  |> should.equal("▸ Outer\n  ℹ︎ info a\n  ▸ Inner\n    ℹ︎ info b")
}

pub fn nested_groups_indent_multiline_blocks_test() {
  spruce.no_color()
  |> output.new
  |> output.group("Outer\nmore", fn(buffer) {
    buffer
    |> output.append(message.info(_, "a\nb"))
    |> output.group("Inner\nmore", fn(buffer) {
      buffer |> output.append(message.info(_, "c\nd"))
    })
  })
  |> output.append(message.success(_, "done"))
  |> output.to_string
  |> snapshot.visible_output
  |> birdie.snap(title: "output nested multiline groups restore outer depth")
}

pub fn context_reflects_group_depth_test() {
  spruce.no_color()
  |> output.new
  |> output.group("G", fn(buffer) {
    spruce.depth(output.context(buffer))
    |> should.equal(1)
    buffer
  })
  |> output.to_string
  |> should.equal("▸ G")
}

pub fn stream_group_passes_deeper_context_test() {
  output.stream_group(spruce.no_color(), "Build", fn(inner) {
    spruce.depth(inner)
  })
  |> should.equal(1)
}

pub fn stream_group_returns_body_result_test() {
  output.stream_group(spruce.no_color(), "Build", fn(_inner) { 42 })
  |> should.equal(42)
}

pub fn stream_group_with_writes_title_and_preserves_body_error_test() {
  output.stream_group_with(
    spruce.no_color(),
    "Build",
    fn(line) { should.equal(line, "▸ Build") },
    fn(inner) {
      spruce.depth(inner)
      |> should.equal(1)
      Error("body failed")
    },
  )
  |> should.equal(Error("body failed"))
}

pub fn stream_group_with_indents_multiline_title_and_body_test() {
  let context = spruce.no_color() |> spruce.indented

  output.stream_group_with(
    context,
    "Build\nmore",
    fn(rendered) { should.equal(rendered, "  ▸ Build\n  more") },
    fn(inner) {
      message.success(inner, "a\n\nb\n")
      |> should.equal("    ✔ success a\n\n    b\n")
    },
  )
}

pub fn print_with_writes_output_and_returns_sink_result_test() {
  spruce.no_color()
  |> output.new
  |> output.text("hello")
  |> output.print_with(fn(rendered) {
    should.equal(rendered, "hello")
    Error("write failed")
  })
  |> should.equal(Error("write failed"))
}

pub fn title_is_indented_and_marked_test() {
  spruce.no_color()
  |> spruce.indented
  |> output.title("Build")
  |> should.equal("  ▸ Build")
}

pub fn title_preserves_blank_and_trailing_lines_test() {
  spruce.no_color()
  |> spruce.indented
  |> output.title("Build\n\nmore\n")
  |> should.equal("  ▸ Build\n\n  more\n")
}

pub fn colored_multiline_title_uses_context_indent_test() {
  let rendered =
    spruce.with_color_level(spruce.Basic)
    |> spruce.indented
    |> output.title("Build\nmore")

  should.be_true(string.contains(rendered, "\n  \u{001b}[1mmore"))
  should.be_true(string.contains(rendered, "\u{001b}"))
}

pub fn colored_title_preserves_blank_and_trailing_lines_test() -> Nil {
  let context = spruce.with_color_level(spruce.Basic) |> spruce.indented
  let heading = "Build\n\nmore\n"
  let bold = style.new() |> style.bold
  let marker =
    symbol.status(spruce.symbol_mode(context), symbol.Arrow)
    |> style.render(context, style.hashed(heading), _)

  output.title(context, heading)
  |> should.equal(
    "  "
    <> marker
    <> " "
    <> style.render(context, bold, "Build")
    <> "\n\n  "
    <> style.render(context, bold, "more")
    <> "\n",
  )
}

pub fn multiline_title_isolates_input_styles_from_indent_test() -> Nil {
  let context = spruce.with_color_level(spruce.Basic) |> spruce.indented
  let heading =
    style.render(
      context,
      style.new() |> style.bg(style.Red) |> style.underline,
      "Build\nmore",
    )
  let rendered = output.title(context, heading)

  rendered
  |> string.split("\n")
  |> list.map(align.visual_length)
  |> should.equal([9, 6])
  should.equal(rendered, align.wrap(rendered, 9))
}

pub fn title_uses_ascii_arrow_in_ascii_mode_test() {
  spruce.no_color()
  |> spruce.with_symbol_mode(spruce.Ascii)
  |> output.title("Build")
  |> should.equal("> Build")
}
