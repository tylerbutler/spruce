import gleam/list
import gleam/string
import gleeunit/should
import spruce
import spruce/align
import spruce/highlight
import spruce/markdown
import spruce/style
import spruce/symbol

pub fn heading_no_color_test() {
  markdown.render(spruce.no_color(), "# Hello")
  |> should.equal("# Hello")
}

pub fn wrapped_heading_emphasis_preserves_outer_style_test() {
  markdown.render_with(
    spruce.with_color_level(spruce.Basic),
    "# Heading with *emphasis that wraps across* lines here",
    markdown.default_options() |> markdown.with_width(22),
  )
  |> should.equal(
    "\u{001b}[1m\u{001b}[37m# Heading with \u{001b}[3m\u{001b}[23m\u{001b}[22m\u{001b}[39m\n"
    <> "\u{001b}[1m\u{001b}[37m# \u{001b}[3memphasis that wraps\u{001b}[23m\u{001b}[22m\u{001b}[39m\n"
    <> "\u{001b}[1m\u{001b}[37m# \u{001b}[3macross\u{001b}[23m lines here\u{001b}[39m\u{001b}[22m",
  )
}

pub fn wrapped_quote_bold_preserves_outer_italic_test() {
  let rendered =
    markdown.render_with(
      spruce.with_color_level(spruce.Basic),
      "> quoted text with **bold that wraps across the** line and more text after it",
      markdown.default_options() |> markdown.with_width(26),
    )
  let #(_, italic_text) =
    rendered
    |> string.split("\u{001b}[")
    |> list.fold(#(False, []), fn(state, segment) {
      let #(italic, text) = state
      case string.split_once(segment, "m") {
        Error(_) -> state
        Ok(#(code, content)) -> {
          let italic = case code {
            "3" -> True
            "0" | "23" -> False
            _ -> italic
          }
          let content = string.trim(content)
          case italic && content != "" && content != "┃" {
            True -> #(italic, [content, ..text])
            False -> #(italic, text)
          }
        }
      }
    })
  italic_text
  |> list.reverse
  |> should.equal([
    "quoted text with", "bold", "that wraps across the",
    "line and more text after", "it",
  ])
  assert_max_width(rendered, 26)
}

pub fn heading_id_attribute_stripped_test() {
  markdown.render(spruce.no_color(), "## Title {#custom}")
  |> should.equal("## Title")
}

pub fn paragraph_inline_no_color_test() {
  let rendered =
    markdown.render(
      spruce.no_color(),
      "A *soft* **loud** ~~gone~~ and `code` span.",
    )

  should.equal(rendered, "A soft loud gone and `code` span.")
  should.be_false(string.contains(rendered, "\u{001b}"))
}

pub fn bullet_ordered_nested_tasklist_test() {
  let markdown_text = "- parent\n  - child\n- [x] done\n\n3. third\n4. fourth"
  let rendered = markdown.render(spruce.no_color(), markdown_text)

  should.be_true(string.contains(rendered, "• parent\n  • child"))
  should.be_true(string.contains(rendered, "• [x] done"))
  should.be_true(string.contains(rendered, "3. third\n4. fourth"))
}

pub fn ordered_list_default_start_test() {
  markdown.render(spruce.no_color(), "1. one\n2. two\n3. three")
  |> should.equal("1. one\n2. two\n3. three")
}

pub fn nested_ordered_list_default_start_test() {
  markdown.render(spruce.no_color(), "- parent\n  1. one\n  2. two")
  |> should.equal("• parent\n  1. one\n  2. two")

  markdown.render(spruce.no_color(), "1. parent\n   1. one\n   2. two")
  |> should.equal("1. parent\n   1. one\n   2. two")
}

pub fn ordered_list_default_start_width_test() {
  markdown.render_with(
    spruce.no_color(),
    "1. abc def ghi",
    markdown.default_options() |> markdown.with_width(8),
  )
  |> should.equal("1. abc\n   def\n   ghi")

  markdown.render_with(
    spruce.no_color(),
    "1. abc def",
    markdown.default_options() |> markdown.with_width(3),
  )
  |> should.equal("abc\ndef")
}

pub fn ordered_list_explicit_start_marker_width_test() {
  markdown.render_with(
    spruce.no_color(),
    "9. abc def\n10. ghi jkl",
    markdown.default_options() |> markdown.with_width(8),
  )
  |> should.equal("9. abc\n   def\n10. ghi\n    jkl")
}

pub fn fenced_code_block_box_test() {
  let rendered = markdown.render(spruce.no_color(), "```gleam\nlet x = 1\n```")

  should.be_true(string.contains(rendered, "gleam"))
  should.be_true(string.contains(rendered, "let x = 1"))
  should.be_true(string.contains(rendered, "╭"))
}

pub fn fenced_code_block_has_top_padding_test() {
  let rendered = markdown.render(spruce.no_color(), "```gleam\nlet x = 1\n```")

  should.be_true(string.contains(rendered, "│         │\n│let x = 1│"))
}

pub fn fenced_code_block_highlight_no_color_stays_plain_test() {
  let rendered = markdown.render(spruce.no_color(), "```gleam\nlet x = 1\n```")

  should.be_true(string.contains(rendered, "let x = 1"))
  should.be_true(string.contains(rendered, "╭"))
  should.be_false(string.contains(rendered, "\u{001b}"))
}

pub fn fenced_code_block_highlight_color_applies_test() {
  let rendered =
    markdown.render(
      spruce.with_color_level(spruce.TrueColor),
      "```gleam\nlet x = 1\n```",
    )

  should.be_true(string.contains(rendered, "\u{001b}"))
  should.be_true(string.contains(
    rendered,
    "\u{001b}[1m\u{001b}[38;2;196;181;253mlet",
  ))
  should.be_true(string.contains(rendered, "x"))
}

pub fn fenced_code_metadata_highlights_and_preserves_title_test() -> Nil {
  let context = spruce.with_color_level(spruce.TrueColor)
  let options =
    markdown.default_options() |> markdown.with_theme(markdown.dark_theme())
  let keyword = "\u{001b}[1m\u{001b}[38;2;196;181;253mlet"

  list.each([" ", "\t", "\u{000b}", "\u{000c}"], fn(separator) {
    let info = "gleam" <> separator <> "title=\"example\""
    let rendered =
      markdown.render_with(
        context,
        "```" <> info <> "\nlet x = 1\n```",
        options,
      )

    should.equal(#(info, string.contains(rendered, info)), #(info, True))
    should.equal(#(info, string.contains(rendered, keyword)), #(info, True))
  })
}

pub fn fenced_code_metadata_narrow_width_keeps_highlighting_test() -> Nil {
  let context = spruce.with_color_level(spruce.TrueColor)
  let options =
    markdown.default_options() |> markdown.with_theme(markdown.dark_theme())
  let keyword = "\u{001b}[1m\u{001b}[38;2;196;181;253mlet"

  list.each([3, 5, 12], fn(width) {
    let options = options |> markdown.with_width(width)
    let rendered =
      markdown.render_with(
        context,
        "```gleam title=\"example\"\nlet x = 1\n```",
        options,
      )
    case width {
      3 ->
        rendered
        |> should.equal(markdown.render_with(
          context,
          "```gleam\nlet x = 1\n```",
          options,
        ))
      _ -> should.be_true(string.contains(rendered, keyword))
    }
    assert_max_width(rendered, width)
    case width {
      12 -> should.be_true(string.contains(rendered, "gleam t"))
      _ -> should.be_false(string.contains(rendered, "gleam"))
    }
  })
}

pub fn fenced_code_metadata_plain_fallbacks_test() -> Nil {
  list.each(["nonsense title=\"gleam\"", "", "   "], fn(info) {
    let rendered =
      markdown.render(
        spruce.with_color_level(spruce.TrueColor),
        "```" <> info <> "\nlet x = 1\n```",
      )
    should.be_true(string.contains(rendered, "let x = 1"))
    case info {
      "nonsense title=\"gleam\"" ->
        should.be_true(string.contains(rendered, info))
      _ -> Nil
    }
  })

  let rendered =
    markdown.render(
      spruce.no_color(),
      "```gleam title=\"example\"\nlet x = 1\n```",
    )
  should.be_true(string.contains(rendered, "gleam title=\"example\""))
  should.be_true(string.contains(rendered, "let x = 1"))
  should.be_false(string.contains(rendered, "\u{001b}"))
}

pub fn fenced_code_multiline_comment_keeps_style_inside_each_content_line_test() {
  let theme = markdown.dark_theme()
  let theme =
    markdown.Theme(
      ..theme,
      code: highlight.Theme(
        ..theme.code,
        comment: style.new() |> style.dim |> style.fg(style.Red),
      ),
      code_border: style.Cyan,
    )
  let options = markdown.default_options() |> markdown.with_theme(theme)
  let rendered =
    markdown.render_with(
      spruce.with_color_level(spruce.Basic),
      "```js\n/* first\n   second */\n```",
      options,
    )

  let first_line = fn(close: String) -> String {
    "\u{001b}[36m│\u{001b}[39m\u{001b}[2m\u{001b}[31m/* first"
    <> close
    <> "    \u{001b}[36m│\u{001b}[39m"
  }
  should.be_true(
    string.contains(rendered, first_line("\u{001b}[0m"))
    || string.contains(rendered, first_line("\u{001b}[22m\u{001b}[39m")),
  )
  should.be_true(string.contains(
    rendered,
    "\u{001b}[36m│\u{001b}[39m\u{001b}[2m\u{001b}[31m   second */\u{001b}[39m\u{001b}[22m\u{001b}[36m│\u{001b}[39m",
  ))
}

pub fn fenced_code_block_unknown_language_stays_plain_test() {
  let rendered =
    markdown.render(spruce.no_color(), "```nonsense\nlet x = 1\n```")

  should.be_true(string.contains(rendered, "nonsense"))
  should.be_true(string.contains(rendered, "let x = 1"))
  should.be_false(string.contains(rendered, "\u{001b}"))
}

pub fn blockquote_indented_test() {
  markdown.render(spruce.no_color(), "> quoted")
  |> should.equal("┃ quoted")
}

pub fn five_nested_quotes_keep_all_markers_test() {
  markdown.render(spruce.no_color(), "> > > > > word")
  |> should.equal("┃ ┃ ┃ ┃ ┃ word")
}

pub fn nested_narrow_quotes_and_lists_preserve_graphemes_and_tokens_test() {
  list.each([4, 8, 12, 20], fn(depth) {
    list.each(["> ", "- "], fn(marker) {
      let nested = string.repeat(marker, depth)
      markdown.render_with(
        spruce.no_color(),
        nested <> "🌲",
        markdown.default_options() |> markdown.with_width(3),
      )
      |> should.equal("🌲")

      let rendered =
        markdown.render_with(
          spruce.no_color(),
          nested <> "unbreakable",
          markdown.default_options() |> markdown.with_width(10),
        )
      assert_max_width(rendered, 10)
      rendered
      |> string.replace(each: "┃", with: "")
      |> string.replace(each: "•", with: "")
      |> string.replace(each: " ", with: "")
      |> string.replace(each: "\n", with: "")
      |> should.equal("unbreakable")
    })
  })
}

pub fn nested_narrow_admonitions_preserve_headers_and_body_test() {
  list.each([4, 8, 12], fn(depth) {
    list.each(["🌲", "unbreakable"], fn(body) {
      let input =
        list.repeat(Nil, depth)
        |> list.fold(body, fn(body, _) {
          "> [!NOTE]\n>\n"
          <> {
            body
            |> string.split("\n")
            |> list.map(fn(line) { "> " <> line })
            |> string.join("\n")
          }
        })
      let rendered =
        markdown.render_with(
          spruce.no_color(),
          input,
          markdown.default_options() |> markdown.with_width(3),
        )
      rendered
      |> string.replace(each: "\n", with: "")
      |> string.replace(each: " ", with: "")
      |> string.replace(each: "┃", with: "")
      |> should.equal(
        string.repeat(
          symbol.status(spruce.Unicode, symbol.Info) <> "Note",
          depth,
        )
        <> body,
      )
      assert_max_width(rendered, 3)
    })
  })
}

pub fn blockquote_text_is_italic_when_colored_test() {
  let rendered =
    markdown.render(spruce.with_color_level(spruce.TrueColor), "> quoted")

  should.be_true(string.contains(rendered, "\u{001b}[3mquoted\u{001b}[23m"))
}

pub fn github_alert_note_test() {
  let rendered =
    markdown.render(spruce.no_color(), "> [!NOTE]\n> Pay attention.")

  should.be_true(string.contains(rendered, "┃ "))
  should.be_true(string.contains(rendered, "Note"))
  should.be_true(string.contains(
    rendered,
    symbol.status(spruce.Unicode, symbol.Info),
  ))
  should.be_true(string.contains(rendered, "Pay attention."))
  should.be_false(string.contains(rendered, "[!NOTE]"))
}

pub fn github_alert_custom_title_test() {
  let rendered =
    markdown.render(spruce.no_color(), "> [!WARNING] Heads up\n> Be careful.")

  should.be_true(string.contains(
    rendered,
    symbol.status(spruce.Unicode, symbol.Warn),
  ))
  should.be_true(string.contains(rendered, "Heads up"))
  should.be_true(string.contains(rendered, "Be careful."))
  should.be_false(string.contains(rendered, "Warning\n"))
}

pub fn github_alert_overflow_wraps_original_custom_title_test() {
  markdown.render_with(
    spruce.no_color(),
    "> [!NOTE] abcd\n> 🚀\n>\n> second\n\nthird",
    markdown.default_options() |> markdown.with_width(3),
  )
  |> should.equal(
    symbol.status(spruce.Unicode, symbol.Info)
    <> "\nabc\nd\n\n🚀\n\nsec\nond\n\nthi\nrd",
  )
}

pub fn github_alert_overflow_wraps_original_default_title_test() {
  markdown.render_with(
    spruce.no_color(),
    "> [!NOTE]\n> 🚀",
    markdown.default_options() |> markdown.with_width(3),
  )
  |> should.equal(symbol.status(spruce.Unicode, symbol.Info) <> "\nNot\ne\n\n🚀")
}

pub fn github_alert_overflow_preserves_colored_header_test() {
  let context =
    spruce.with_color_level(spruce.TrueColor)
    |> spruce.with_background(spruce.Dark)
  let rendered =
    markdown.render_with(
      context,
      "> [!NOTE] abcd\n> 🚀",
      markdown.default_options() |> markdown.with_width(3),
    )

  should.be_true(string.contains(rendered, "abc"))
  should.be_true(string.contains(
    rendered,
    style.render(
      context,
      style.new() |> style.bold |> style.fg(style.Hex(0x60a5fa)),
      "d",
    ),
  ))
  should.be_true(string.ends_with(rendered, "\n\n🚀"))
  should.be_false(string.contains(rendered, "┃"))
  assert_max_width(rendered, 3)
}

pub fn github_alert_aliases_test() {
  let tip = markdown.render(spruce.no_color(), "> [!TIP]\n> A tip.")
  should.be_true(string.contains(tip, "Tip"))
  should.be_true(string.contains(
    tip,
    symbol.status(spruce.Unicode, symbol.Success),
  ))

  let important =
    markdown.render(spruce.no_color(), "> [!IMPORTANT]\n> Read this.")
  should.be_true(string.contains(important, "Important"))
  should.be_true(string.contains(
    important,
    symbol.status(spruce.Unicode, symbol.Notice),
  ))

  let caution = markdown.render(spruce.no_color(), "> [!CAUTION]\n> Danger.")
  should.be_true(string.contains(caution, "Caution"))
  should.be_true(string.contains(
    caution,
    symbol.status(spruce.Unicode, symbol.Error),
  ))
}

pub fn github_alert_unknown_stays_quote_test() {
  let rendered = markdown.render(spruce.no_color(), "> [!BOGUS]\n> body")

  should.be_true(string.contains(rendered, "[!BOGUS]"))
  should.be_false(string.contains(
    rendered,
    symbol.status(spruce.Unicode, symbol.Info),
  ))
}

pub fn astro_directive_note_test() {
  let rendered =
    markdown.render(spruce.no_color(), ":::note\nAstro aside body.\n:::")

  should.be_true(string.contains(rendered, "Note"))
  should.be_true(string.contains(
    rendered,
    symbol.status(spruce.Unicode, symbol.Info),
  ))
  should.be_true(string.contains(rendered, "Astro aside body."))
  should.be_false(string.contains(rendered, ":::"))
}

pub fn astro_directive_custom_title_test() {
  let rendered =
    markdown.render(
      spruce.no_color(),
      ":::danger[Watch Out]\nSomething risky.\n:::",
    )

  should.be_true(string.contains(
    rendered,
    symbol.status(spruce.Unicode, symbol.Error),
  ))
  should.be_true(string.contains(rendered, "Watch Out"))
  should.be_true(string.contains(rendered, "Something risky."))
  should.be_false(string.contains(rendered, ":::"))
}

pub fn astro_directive_multi_paragraph_test() {
  let rendered =
    markdown.render(
      spruce.no_color(),
      ":::tip\nFirst paragraph.\n\nSecond paragraph.\n:::",
    )

  should.be_true(string.contains(rendered, "First paragraph."))
  should.be_true(string.contains(rendered, "Second paragraph."))
}

pub fn astro_directive_close_ends_before_following_paragraph_test() {
  let context = spruce.no_color()
  list.each(
    [
      markdown.default_options(),
      markdown.default_options() |> markdown.with_width(12),
      markdown.default_options() |> markdown.with_width(3),
    ],
    fn(options) {
      let note = markdown.render_with(context, ":::note\ninside\n:::", options)
      let outside = markdown.render_with(context, "outside", options)

      markdown.render_with(context, ":::note\ninside\n:::\noutside", options)
      |> should.equal(note <> "\n\n" <> outside)
    },
  )
}

pub fn astro_directive_close_separates_adjacent_directives_test() {
  let context = spruce.no_color()
  let note = ":::note\ninside\n:::"
  let tip = ":::tip\nhelpful\n:::"
  let expected =
    markdown.render(context, note) <> "\n\n" <> markdown.render(context, tip)

  markdown.render(context, note <> "\n" <> tip)
  |> should.equal(expected)
}

pub fn astro_directive_close_preserves_blank_separated_document_test() {
  let context = spruce.no_color()
  let note = ":::note\ninside\n:::"
  let tip = ":::tip\nhelpful\n:::"
  let expected =
    markdown.render(context, note)
    <> "\n\noutside\n\n"
    <> markdown.render(context, tip)

  markdown.render(context, note <> "\n\noutside\n\n" <> tip <> "\n\n")
  |> should.equal(expected)
}

pub fn astro_directive_close_after_real_fence_ends_before_paragraph_test() {
  let context = spruce.no_color()
  list.each(["```", "~~~"], fn(fence) {
    let note =
      ":::note\n" <> fence <> "txt\n:::\n" <> fence <> "\nmore body\n:::"
    let rendered_note = markdown.render(context, note)
    should.be_true(string.contains(rendered_note, ":::"))
    should.be_true(string.contains(rendered_note, "more body"))

    markdown.render(context, note <> "\noutside")
    |> should.equal(rendered_note <> "\n\noutside")
  })
}

pub fn astro_directive_inside_fenced_code_stays_literal_test() {
  let rendered =
    markdown.render(
      spruce.no_color(),
      "```md\n:::note\nLiteral directive body.\n:::\n```",
    )

  should.be_true(string.contains(rendered, ":::note"))
  should.be_true(string.contains(rendered, "Literal directive body."))
  should.be_false(string.contains(rendered, "[!NOTE]"))
}

pub fn invalid_backtick_fence_preserves_following_directives_test() -> Nil {
  let context = spruce.no_color()
  let note = ":::note\nhello\n:::"
  let warning = ":::warning\nbe careful\n:::"
  let callouts =
    markdown.render(context, note)
    <> "\n\n"
    <> markdown.render(context, warning)

  list.each(["```inline```", "````inline````", "```gleam `meta"], fn(line) {
    list.each(["", "   "], fn(indent) {
      let input = indent <> line
      markdown.render(context, input <> "\n\n" <> note <> "\n" <> warning)
      |> should.equal(markdown.render(context, input) <> "\n\n" <> callouts)
    })
  })
}

pub fn invalid_backtick_fence_inside_directive_preserves_close_test() -> Nil {
  let context = spruce.no_color()
  let note = ":::note\n```inline```\n:::"
  let expected = markdown.render(context, "> [!NOTE]\n> ```inline```")

  markdown.render(context, note <> "\noutside")
  |> should.equal(expected <> "\n\noutside")
}

pub fn tilde_fence_with_backtick_info_preserves_literal_directive_test() -> Nil {
  let context = spruce.no_color()
  let code = "~~~txt `meta\n:::note\nliteral\n:::\n~~~~"
  let note = ":::note\noutside\n:::"
  let rendered_code = markdown.render(context, code)
  should.be_true(string.contains(rendered_code, ":::note"))

  markdown.render(context, code <> "\n\n" <> note)
  |> should.equal(rendered_code <> "\n\n" <> markdown.render(context, note))
}

pub fn astro_directive_inside_fenced_code_with_indented_fence_marker_stays_literal_test() {
  let rendered =
    markdown.render(
      spruce.no_color(),
      "```md\n    ```\n:::note\nLiteral directive body.\n:::\n```",
    )

  should.be_true(string.contains(rendered, ":::note"))
  should.be_true(string.contains(rendered, "Literal directive body."))
  should.be_false(string.contains(rendered, "[!NOTE]"))
}

pub fn fenced_code_close_requires_marker_only_test() {
  let rendered =
    markdown.render(
      spruce.no_color(),
      "```txt\n```not-a-close\n:::note\nkeep literal\n:::\n```",
    )

  should.be_true(string.contains(rendered, "```not-a-close"))
  should.be_true(string.contains(rendered, ":::note"))
  should.be_true(string.contains(rendered, ":::"))
  should.be_false(string.contains(rendered, "[!NOTE]"))
}

pub fn directive_ignores_closing_marker_inside_fenced_code_test() {
  let rendered =
    markdown.render(
      spruce.no_color(),
      ":::note\n```txt\n:::\n```\nmore body\n:::",
    )

  should.be_true(string.contains(rendered, "Note"))
  should.be_true(string.contains(rendered, ":::"))
  should.be_true(string.contains(rendered, "more body"))
}

pub fn directive_tilde_fence_ignores_closing_marker_test() {
  let rendered =
    markdown.render(
      spruce.no_color(),
      ":::note\n~~~txt\n:::\n~~~\nmore body\n:::",
    )

  should.be_true(string.contains(rendered, ":::"))
  should.be_true(string.contains(rendered, "more body"))
}

pub fn astro_directive_inside_indented_code_stays_literal_test() {
  let rendered =
    markdown.render(
      spruce.no_color(),
      "    :::note\n    Literal directive body.\n    :::",
    )

  should.be_true(string.contains(rendered, ":::note"))
  should.be_true(string.contains(rendered, "Literal directive body."))
  should.be_false(string.contains(rendered, "[!NOTE]"))
}

pub fn non_directive_colon_fence_untouched_test() {
  let rendered =
    markdown.render(spruce.no_color(), ":::unknownthing\nbody\n:::")

  should.be_true(string.contains(rendered, ":::unknownthing"))
}

pub fn gfm_table_grid_test() {
  let rendered =
    markdown.render(spruce.no_color(), "| A | B |\n| - | - |\n| 1 | 2 |")

  should.be_true(string.contains(rendered, "┌"))
  should.be_true(string.contains(rendered, "│ A │ B │"))
  should.be_true(string.contains(rendered, "│ 1 │ 2 │"))
}

pub fn gfm_table_column_alignment_test() {
  markdown.render(
    spruce.no_color(),
    "| Left | Center | Right |\n"
      <> "| :--- | :----: | ----: |\n"
      <> "| x | y | z |",
  )
  |> should.equal(
    "┌──────┬────────┬───────┐\n"
    <> "│ Left │ Center │ Right │\n"
    <> "├──────┼────────┼───────┤\n"
    <> "│ x    │   y    │     z │\n"
    <> "└──────┴────────┴───────┘",
  )
}

pub fn thematic_break_rule_test() {
  markdown.render(spruce.no_color(), "---")
  |> should.equal("────────────────────────────────────────")
}

pub fn thematic_break_uses_ascii_mode_and_requested_width_test() -> Nil {
  let context = spruce.no_color() |> spruce.with_symbol_mode(spruce.Ascii)

  markdown.render(context, "---")
  |> should.equal("----------------------------------------")
  markdown.render_with(
    context |> spruce.indented,
    "---",
    markdown.default_options() |> markdown.with_width(8),
  )
  |> should.equal("  ------")
}

pub fn multiline_heading_keeps_indent_outside_styles_test() -> Nil {
  list.each([spruce.Basic, spruce.Ansi256, spruce.TrueColor], fn(level) {
    let context = spruce.with_color_level(level) |> spruce.indented
    let heading_style =
      style.new()
      |> style.bold
      |> style.underline
      |> style.bg(style.Red)
    let theme = markdown.Theme(..markdown.dark_theme(), h1: heading_style)
    let rendered =
      markdown.render_with(
        context,
        "# first second",
        markdown.default_options()
          |> markdown.with_theme(theme)
          |> markdown.with_width(11),
      )

    rendered
    |> string.split("\n")
    |> list.map(align.visual_length)
    |> should.equal([9, 10])
    assert_all_lines_indented(rendered, "  \u{001b}")
    should.equal(rendered, align.wrap(rendered, 11))
  })
}

pub fn heading_inline_style_keeps_collapsed_lines_test() -> Nil {
  let context = spruce.with_color_level(spruce.Basic) |> spruce.indented
  let heading_style = style.new() |> style.bold |> style.inline
  let theme = markdown.Theme(..markdown.dark_theme(), h1: heading_style)
  let expected = style.render(context, heading_style, "# first # second")

  markdown.render_with(
    context,
    "# first second",
    markdown.default_options()
      |> markdown.with_theme(theme)
      |> markdown.with_width(11),
  )
  |> should.equal("  " <> expected)
}

pub fn multi_element_smoke_test() {
  let markdown_text =
    "# Title\n\nText with [a link](https://example.com).\n\n> quote\n\n| A |\n| - |\n| B |\n\n- item\n\n```txt\ncode\n```"
  let rendered = markdown.render(spruce.no_color(), markdown_text)

  should.be_true(string.contains(rendered, "# Title"))
  should.be_true(string.contains(rendered, "https://example.com"))
  should.be_true(string.contains(rendered, "┃ quote"))
  should.be_true(string.contains(rendered, "code"))
}

pub fn reference_links_match_inline_links_test() {
  let inline = markdown.render(spruce.no_color(), "[link](https://example.com)")
  let full =
    markdown.render(
      spruce.no_color(),
      "[link][id]\n\n[id]: https://example.com",
    )
  let collapsed =
    markdown.render(
      spruce.no_color(),
      "[link][]\n\n[link]: https://example.com",
    )
  let shortcut =
    markdown.render(spruce.no_color(), "[link]\n\n[link]: https://example.com")

  should.equal(full, inline)
  should.equal(collapsed, inline)
  should.equal(shortcut, inline)
}

pub fn reference_images_match_inline_images_test() {
  let with_alt =
    markdown.render(
      spruce.no_color(),
      "![diagram][id]\n\n[id]: https://example.com/image.png",
    )
  let without_alt =
    markdown.render(
      spruce.no_color(),
      "![][id]\n\n[id]: https://example.com/image.png",
    )

  should.equal(with_alt, "diagram")
  should.equal(without_alt, "https://example.com/image.png")
}

pub fn reference_definition_after_usage_test() {
  markdown.render(
    spruce.no_color(),
    "See [the guide][guide].\n\n[guide]: /guide",
  )
  |> should.equal("See the guide (/guide).")
}

pub fn heading_truecolor_is_styled_test() {
  let rendered =
    markdown.render(spruce.with_color_level(spruce.TrueColor), "# Hello")

  should.be_true(string.contains(rendered, "\u{001b}"))
}

pub fn heading_restores_bold_after_dim_code_span_test() {
  list.each(
    [markdown.adaptive_theme(), markdown.dark_theme(), markdown.light_theme()],
    fn(theme) {
      markdown.render_with(
        spruce.with_color_level(spruce.Basic),
        "# Using `foo` here",
        markdown.default_options() |> markdown.with_theme(theme),
      )
      |> string.contains("\u{001b}[22m\u{001b}[1m here\u{001b}[39m\u{001b}[22m")
      |> should.be_true
    },
  )
}

pub fn strong_restores_bold_after_dim_code_span_test() {
  list.each(
    [markdown.adaptive_theme(), markdown.dark_theme(), markdown.light_theme()],
    fn(theme) {
      markdown.render_with(
        spruce.with_color_level(spruce.Basic),
        "**bold `code` after**",
        markdown.default_options() |> markdown.with_theme(theme),
      )
      |> string.contains("\u{001b}[22m\u{001b}[1m after\u{001b}[22m")
      |> should.be_true
    },
  )
}

pub fn nested_code_span_intensity_no_color_is_plain_test() {
  markdown.render(spruce.no_color(), "# Using `foo` here")
  |> should.equal("# Using `foo` here")
  markdown.render(spruce.no_color(), "**bold `code` after**")
  |> should.equal("bold `code` after")
}

pub fn render_with_options_wraps_and_themes_test() {
  let options =
    markdown.default_options()
    |> markdown.with_theme(markdown.dark_theme())
    |> markdown.with_theme(markdown.light_theme())
    |> markdown.with_width(8)
  let rendered =
    markdown.render_with(spruce.no_color(), "alpha beta gamma", options)

  should.equal(rendered, "alpha\nbeta\ngamma")
}

pub fn plain_three_thousand_lines_is_stack_safe_test() {
  let input = string.repeat("a\n", 3000)
  let expected = list.repeat("a", 3000) |> string.join(" ")

  markdown.render(spruce.no_color(), input)
  |> should.equal(expected)
  should.equal(string.length(expected), 5999)
}

pub fn many_flat_blocks_are_stack_safe_test() {
  let input = list.repeat("block", 3000) |> string.join("\n\n")
  let rendered = markdown.render(spruce.no_color(), input)

  rendered
  |> string.split("\n\n")
  |> list.length
  |> should.equal(3000)
}

pub fn constrained_paragraph_with_many_inlines_is_stack_safe_test() {
  let input = string.repeat("a\n", 6000)
  let expected = list.repeat("a a", 3000) |> string.join("\n")

  markdown.render_with(
    spruce.no_color(),
    input,
    markdown.default_options() |> markdown.with_width(3),
  )
  |> should.equal(expected)
}

pub fn overflow_retries_keep_distinct_sibling_blocks_test() {
  markdown.render_with(
    spruce.no_color(),
    "> > 🌲\n>\n> second\n\n- third\n- fourth",
    markdown.default_options() |> markdown.with_width(3),
  )
  |> should.equal(
    "🌲\n\nsec\nond\n\n• t\n  h\n  i\n  r\n  d\n• f\n  o\n  u\n  r\n  t\n  h",
  )
}

pub fn width_applies_to_heading_quote_list_and_code_test() {
  let options = markdown.default_options() |> markdown.with_width(8)

  markdown.render_with(spruce.no_color(), "# abc def ghi", options)
  |> should.equal("# abc\n# def\n# ghi")
  markdown.render_with(spruce.no_color(), "> abc def ghi", options)
  |> should.equal("┃ abc\n┃ def\n┃ ghi")
  markdown.render_with(spruce.no_color(), "- abc def ghi", options)
  |> should.equal("• abc\n  def\n  ghi")

  let code =
    markdown.render_with(spruce.no_color(), "```txt\nabcdef ghi\n```", options)
  assert_max_width(code, 8)
  should.be_true(string.contains(code, "abcdef"))
  should.be_true(string.contains(code, "ghi"))
}

pub fn width_applies_to_nested_styled_and_indented_blocks_test() {
  let options = markdown.default_options() |> markdown.with_width(8)
  let nested =
    markdown.render_with(spruce.no_color(), "> - abc def ghi", options)
  assert_max_width(nested, 8)

  let styled =
    markdown.render_with(
      spruce.with_color_level(spruce.TrueColor) |> spruce.indented(),
      "# **abc def ghi**",
      options,
    )
  assert_max_width(styled, 8)
  should.be_true(string.contains(styled, "\u{001b}"))
  styled
  |> string.split("\n")
  |> list.each(fn(line) { should.be_true(string.starts_with(line, "  ")) })
}

pub fn zero_and_negative_widths_stay_unconstrained_test() {
  let input = "# abc def ghi"
  let unconstrained = markdown.render(spruce.no_color(), input)

  markdown.render_with(
    spruce.no_color(),
    input,
    markdown.default_options() |> markdown.with_width(0),
  )
  |> should.equal(unconstrained)
  markdown.render_with(
    spruce.no_color(),
    input,
    markdown.default_options() |> markdown.with_width(-1),
  )
  |> should.equal(unconstrained)
}

pub fn impossible_width_omits_frames_and_excess_indentation_test() {
  let width_two = markdown.default_options() |> markdown.with_width(2)
  let code = markdown.render_with(spruce.no_color(), "```\nabc\n```", width_two)
  let quote = markdown.render_with(spruce.no_color(), "> abc", width_two)
  let list = markdown.render_with(spruce.no_color(), "- abc", width_two)
  let heading = markdown.render_with(spruce.no_color(), "# abc", width_two)
  let table =
    markdown.render_with(
      spruce.no_color(),
      "| A | B |\n| - | - |\n| 1 | 2 |",
      width_two,
    )

  assert_max_width(code, 2)
  should.be_false(string.contains(code, "╭"))
  should.equal(quote, "ab\nc")
  should.equal(list, "ab\nc")
  should.equal(heading, "ab\nc")
  should.equal(table, "A\nB\n1\n2")
  should.be_false(string.contains(table, "┌"))

  let deeply_indented =
    markdown.render_with(
      spruce.no_color() |> spruce.indented() |> spruce.indented(),
      "hello world",
      markdown.default_options() |> markdown.with_width(3),
    )
  should.equal(
    deeply_indented,
    "  h\n  e\n  l\n  l\n  o\n  w\n  o\n  r\n  l\n  d",
  )
}

pub fn narrow_width_preserves_wide_graphemes_test() {
  let rendered =
    markdown.render_with(
      spruce.no_color(),
      "🌲 hello",
      markdown.default_options() |> markdown.with_width(1),
    )

  should.equal(rendered, "🌲\nh\ne\nl\nl\no")
  should.be_true(align.visual_length("🌲") > 1)

  let indented =
    markdown.render_with(
      spruce.no_color() |> spruce.indented() |> spruce.indented(),
      "🌲 hello",
      markdown.default_options() |> markdown.with_width(3),
    )
  should.equal(indented, " 🌲\n h\n e\n l\n l\n o")
  assert_max_width(indented, 3)
}

pub fn tiny_table_uses_complete_frame_or_unframed_fallback_test() {
  let input = "| a | b |\n| - | - |\n| x | y |"
  let too_narrow =
    markdown.render_with(
      spruce.no_color(),
      input,
      markdown.default_options() |> markdown.with_width(7),
    )
  let minimum =
    markdown.render_with(
      spruce.no_color(),
      input,
      markdown.default_options() |> markdown.with_width(9),
    )

  should.equal(too_narrow, "a\nb\nx\ny")
  should.equal(
    minimum,
    "┌───┬───┐\n"
      <> "│ a │ b │\n"
      <> "├───┼───┤\n"
      <> "│ x │ y │\n"
      <> "└───┴───┘",
  )
}

pub fn narrow_nested_blocks_preserve_user_text_test() {
  let rendered =
    markdown.render_with(
      spruce.no_color(),
      "> - 🌲 hello",
      markdown.default_options() |> markdown.with_width(3),
    )

  rendered
  |> string.replace(each: "\n", with: "")
  |> should.equal("🌲hello")
}

pub fn theme_fields_can_be_overridden_test() {
  let theme =
    markdown.Theme(
      ..markdown.dark_theme(),
      h1: style.new() |> style.fg(style.Red),
    )
  let rendered =
    markdown.render_with(
      spruce.with_color_level(spruce.Basic),
      "# Hello",
      markdown.default_options() |> markdown.with_theme(theme),
    )

  should.equal(rendered, "\u{001b}[31m# Hello\u{001b}[39m")
}

pub fn custom_theme_can_be_constructed_test() {
  let plain = style.new()
  let theme =
    markdown.Theme(
      h1: plain,
      h2: plain,
      h3: plain,
      h4: plain,
      h5: plain,
      h6: plain,
      emphasis: plain,
      strong: plain,
      strikethrough: plain,
      highlight: plain,
      code_span: plain,
      link: plain,
      link_target: plain,
      html: plain,
      code: highlight.Theme(
        keyword: plain,
        string: plain,
        number: plain,
        comment: plain,
        function: plain,
        operator: plain,
        punctuation: plain,
        type_: plain,
        module_: plain,
        variable: plain,
        constant: plain,
        builtin: plain,
        tag: plain,
        attribute: plain,
        selector: plain,
        property: plain,
        regex: plain,
      ),
      code_border: style.Black,
      quote_border: style.Black,
      rule: plain,
      table_header: plain,
    )

  markdown.render_with(
    spruce.with_color_level(spruce.TrueColor),
    "# Hello",
    markdown.default_options() |> markdown.with_theme(theme),
  )
  |> should.equal("# Hello")
}

pub fn heading_theme_adapts_to_background_test() {
  let dark =
    markdown.render(
      spruce.with_color_level(spruce.TrueColor)
        |> spruce.with_background(spruce.Dark),
      "# Hello",
    )
  let light =
    markdown.render(
      spruce.with_color_level(spruce.TrueColor)
        |> spruce.with_background(spruce.Light),
      "# Hello",
    )

  should.be_true(string.contains(dark, "\u{001b}"))
  should.be_true(string.contains(light, "\u{001b}"))
  should.not_equal(dark, light)
}

// ---------------------------------------------------------------------------
// Depth-1 indentation tests: every block kind must receive the context indent
// exactly once, with no double-indentation inside containers.
// ---------------------------------------------------------------------------

/// Every non-empty line in `text` must start with `prefix`.
fn assert_all_lines_indented(text: String, prefix: String) -> Nil {
  text
  |> string.split("\n")
  |> list.filter(fn(line) { line != "" })
  |> list.each(fn(line) { should.be_true(string.starts_with(line, prefix)) })
}

/// Depth-1 output equals depth-0 output with "  " prepended to non-empty lines.
fn assert_indented_matches(depth0: String, depth1: String) -> Nil {
  let expected =
    depth0
    |> string.split("\n")
    |> list.map(fn(line) {
      case line {
        "" -> ""
        _ -> "  " <> line
      }
    })
    |> string.join("\n")
  should.equal(depth1, expected)
}

fn assert_max_width(text: String, width: Int) -> Nil {
  text
  |> string.split("\n")
  |> list.each(fn(line) { should.be_true(align.visual_length(line) <= width) })
}

pub fn indented_paragraph_test() {
  let md = "Hello world."
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

pub fn indented_heading_test() {
  let md = "# Title"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  should.equal(d1, "  # Title")
  assert_indented_matches(d0, d1)
}

pub fn indented_rule_test() {
  let md = "---"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

pub fn indented_blockquote_test() {
  let md = "> quoted"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  should.equal(d1, "  ┃ quoted")
  assert_indented_matches(d0, d1)
}

pub fn indented_alert_test() {
  let md = "> [!NOTE]\n> Pay attention."
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

pub fn indented_code_block_test() {
  let md = "```gleam\nlet x = 1\n```"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

pub fn indented_bullet_list_test() {
  let md = "- alpha\n- beta"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

pub fn indented_ordered_list_test() {
  let md = "1. first\n2. second"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

pub fn indented_table_test() {
  let md = "| A | B |\n| - | - |\n| 1 | 2 |"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

pub fn indented_html_block_test() {
  let md = "<div>\n  <p>html</p>\n</div>"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

// -- Structural nesting at depth 1 --

pub fn indented_nested_list_test() {
  let md = "- parent\n  - child"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  // Nested list structure preserved: child indented relative to parent.
  should.be_true(string.contains(d1, "  • parent\n    • child"))
  assert_indented_matches(d0, d1)
}

pub fn indented_nested_blockquote_test() {
  let md = "> > nested"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

pub fn indented_alert_with_list_test() {
  let md = "> [!TIP]\n> - one\n> - two"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}

pub fn indented_multi_block_test() {
  let md = "# Title\n\nParagraph.\n\n> quote\n\n- item"
  let d0 = markdown.render(spruce.no_color(), md)
  let d1 = markdown.render(spruce.no_color() |> spruce.indented(), md)

  assert_all_lines_indented(d1, "  ")
  assert_indented_matches(d0, d1)
}
