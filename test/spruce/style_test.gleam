import gleam/int
import gleam/list
import gleam/string
import gleam_community/ansi
import gleeunit/should
import spruce
import spruce/style

pub fn render_no_color_is_plain_test() {
  style.new()
  |> style.fg(style.Red)
  |> style.bold
  |> style.render(spruce.no_color(), _, "x")
  |> should.equal("x")
}

pub fn render_color_wraps_text_test() {
  let rendered =
    style.render(
      spruce.with_color_level(spruce.TrueColor),
      style.new() |> style.fg(style.Red),
      "x",
    )
  should.be_true(string.contains(rendered, "\u{001b}"))
  should.be_true(string.contains(rendered, "31m"))
}

pub fn render_empty_style_is_plain_test() {
  style.render(spruce.with_color_level(spruce.TrueColor), style.new(), "x")
  |> should.equal("x")
}

pub fn render_bold_clears_inner_dim_test() {
  let context = spruce.with_color_level(spruce.Basic)
  let inner = style.render(context, style.new() |> style.dim, "inner")

  style.render(
    context,
    style.new() |> style.bold,
    "before " <> inner <> " after",
  )
  |> should.equal(
    "\u{001b}[1mbefore \u{001b}[2minner\u{001b}[22m\u{001b}[1m after\u{001b}[22m",
  )
}

pub fn render_dim_clears_inner_bold_test() {
  let context = spruce.with_color_level(spruce.Basic)
  let inner = style.render(context, style.new() |> style.bold, "inner")

  style.render(
    context,
    style.new() |> style.dim,
    "before " <> inner <> " after",
  )
  |> should.equal(
    "\u{001b}[2mbefore \u{001b}[1minner\u{001b}[22m\u{001b}[2m after\u{001b}[22m",
  )
}

pub fn render_bold_and_dim_restore_both_after_nested_spans_test() {
  let outer = style.new() |> style.bold |> style.dim
  list.each([spruce.Basic, spruce.Ansi256, spruce.TrueColor], fn(level) {
    let context = spruce.with_color_level(level)
    list.each(
      [style.new() |> style.bold, style.new() |> style.dim, outer],
      fn(inner_style) {
        let inner = style.render(context, inner_style, "inner")
        let rendered =
          style.render(context, outer, "before " <> inner <> " after")

        should.be_true(string.starts_with(
          rendered,
          "\u{001b}[2m\u{001b}[1mbefore ",
        ))
        should.be_true(string.ends_with(
          rendered,
          "inner\u{001b}[22m\u{001b}[2m\u{001b}[1m after\u{001b}[22m",
        ))
      },
    )
  })
}

pub fn render_nested_intensity_no_color_is_plain_test() {
  let context = spruce.no_color()
  let outer = style.new() |> style.bold |> style.dim
  let inner = style.render(context, outer, "inner")

  style.render(context, outer, "before " <> inner <> " after")
  |> should.equal("before inner after")
}

pub fn render_no_color_strips_style_parity_attributes_test() {
  style.new()
  |> style.strikethrough
  |> style.reverse
  |> style.faint
  |> style.render(spruce.no_color(), _, "x")
  |> should.equal("x")
}

pub fn render_color_wraps_style_parity_attributes_test() {
  let rendered =
    style.render(
      spruce.with_color_level(spruce.TrueColor),
      style.new()
        |> style.strikethrough
        |> style.reverse
        |> style.faint,
      "x",
    )

  should.be_true(string.contains(rendered, "\u{001b}[9m"))
  should.be_true(string.contains(rendered, "\u{001b}[7m"))
  should.be_true(string.contains(rendered, "\u{001b}[2m"))
}

pub fn render_inline_collapses_newlines_without_color_test() {
  style.new()
  |> style.inline
  |> style.render(spruce.no_color(), _, "a\nb\r\nc")
  |> should.equal("a b c")
}

pub fn render_inline_collapses_newlines_with_color_test() {
  let rendered =
    style.render(
      spruce.with_color_level(spruce.TrueColor),
      style.new() |> style.inline |> style.bold,
      "a\nb",
    )

  should.be_true(string.contains(rendered, "a b"))
}

pub fn render_complete_fg_chooses_basic_color_test() {
  let rendered =
    style.render(
      spruce.with_color_level(spruce.Basic),
      style.new()
        |> style.fg(style.complete(
          ansi: style.Red,
          ansi256: style.BrightBlue,
          truecolor: style.BrightGreen,
        )),
      "x",
    )

  should.be_true(string.contains(rendered, "\u{001b}[31m"))
}

pub fn render_complete_fg_chooses_ansi256_color_test() {
  let rendered =
    style.render(
      spruce.with_color_level(spruce.Ansi256),
      style.new()
        |> style.fg(style.complete(
          ansi: style.Red,
          ansi256: style.BrightBlue,
          truecolor: style.BrightGreen,
        )),
      "x",
    )

  should.be_true(string.contains(rendered, "\u{001b}[94m"))
}

pub fn render_complete_fg_chooses_truecolor_color_test() {
  let rendered =
    style.render(
      spruce.with_color_level(spruce.TrueColor),
      style.new()
        |> style.fg(style.complete(
          ansi: style.Red,
          ansi256: style.BrightBlue,
          truecolor: style.BrightGreen,
        )),
      "x",
    )

  should.be_true(string.contains(rendered, "\u{001b}[92m"))
}

pub fn render_complete_bg_chooses_color_level_test() {
  let rendered =
    style.render(
      spruce.with_color_level(spruce.Ansi256),
      style.new()
        |> style.bg(style.complete(
          ansi: style.Red,
          ansi256: style.BrightBlue,
          truecolor: style.BrightGreen,
        )),
      "x",
    )

  should.be_true(string.contains(rendered, "\u{001b}[104m"))
}

pub fn render_complete_no_color_is_plain_test() {
  style.new()
  |> style.fg(style.complete(
    ansi: style.Red,
    ansi256: style.BrightBlue,
    truecolor: style.BrightGreen,
  ))
  |> style.render(spruce.no_color(), _, "x")
  |> should.equal("x")
}

pub fn render_no_color_strips_arbitrary_colors_test() {
  style.new()
  |> style.fg(style.Rgb(135, 75, 253))
  |> style.bg(style.Hex(0x241F31))
  |> style.render(spruce.no_color(), _, "x")
  |> should.equal("x")
}

pub fn render_truecolor_rgb_uses_24_bit_sequence_test() {
  style.render(
    spruce.with_color_level(spruce.TrueColor),
    style.new() |> style.fg(style.Rgb(135, 75, 253)),
    "x",
  )
  |> should.equal("\u{001b}[38;2;135;75;253mx\u{001b}[39m")
}

pub fn render_truecolor_hex_uses_24_bit_sequence_test() {
  style.render(
    spruce.with_color_level(spruce.TrueColor),
    style.new() |> style.bg(style.Hex(0x874BFD)),
    "x",
  )
  |> should.equal("\u{001b}[48;2;135;75;253mx\u{001b}[49m")
}

pub fn render_basic_downgrades_rgb_to_nearest_basic_color_test() {
  let rendered =
    style.render(
      spruce.with_color_level(spruce.Basic),
      style.new() |> style.fg(style.Rgb(128, 0, 0)),
      "x",
    )

  should.be_true(string.contains(rendered, "\u{001b}[31m"))
}

pub fn render_ansi256_fg_uses_256_color_sequence_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Ansi256(200)),
    "x",
  )
  |> should.equal("\u{001b}[38;5;200mx\u{001b}[39m")
}

pub fn render_ansi256_palette_boundaries_across_color_levels_test() -> Nil {
  list.each(
    [
      #(0, "0;0;0", "30", "40"),
      #(15, "255;255;255", "97", "107"),
      #(16, "0;0;0", "30", "40"),
      #(200, "255;0;215", "95", "105"),
    ],
    fn(sample) {
      let #(index, rgb, basic_fg, basic_bg) = sample
      let indexed = "5;" <> int.to_string(index)
      let truecolor = case index < 16 {
        True -> indexed
        False -> "2;" <> rgb
      }
      list.each(
        [
          #(spruce.TrueColor, "38;" <> truecolor, "48;" <> truecolor),
          #(spruce.Ansi256, "38;" <> indexed, "48;" <> indexed),
          #(spruce.Basic, basic_fg, basic_bg),
        ],
        fn(sample) {
          let #(level, foreground, background) = sample
          let context = spruce.with_color_level(level)
          style.render(
            context,
            style.new() |> style.fg(style.Ansi256(index)),
            "x",
          )
          |> should.equal("\u{001b}[" <> foreground <> "mx\u{001b}[39m")
          style.render(
            context,
            style.new() |> style.bg(style.Ansi256(index)),
            "x",
          )
          |> should.equal("\u{001b}[" <> background <> "mx\u{001b}[49m")
        },
      )
      style.render(
        spruce.no_color(),
        style.new()
          |> style.fg(style.Ansi256(index))
          |> style.bg(style.Ansi256(index)),
        "x",
      )
      |> should.equal("x")
    },
  )
}

pub fn render_truecolor_palette_colors_restore_after_inner_resets_test() -> Nil {
  let context = spruce.with_color_level(spruce.TrueColor)
  style.render(
    context,
    style.new() |> style.fg(style.Ansi256(0)),
    "before " <> ansi.red("inner") <> " after",
  )
  |> should.equal(
    "\u{001b}[38;5;0mbefore \u{001b}[31minner\u{001b}[38;5;0m after\u{001b}[39m",
  )
  style.render(
    context,
    style.new() |> style.bg(style.Ansi256(15)),
    "before " <> ansi.bg_red("inner") <> " after",
  )
  |> should.equal(
    "\u{001b}[48;5;15mbefore \u{001b}[41minner\u{001b}[48;5;15m after\u{001b}[49m",
  )
}

pub fn render_ansi256_fg_clamps_low_index_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Ansi256(-9)),
    "x",
  )
  |> should.equal("\u{001b}[38;5;0mx\u{001b}[39m")
}

pub fn render_ansi256_rgb_uses_nearest_256_color_sequence_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Rgb(135, 75, 253)),
    "x",
  )
  |> should.equal("\u{001b}[38;5;99mx\u{001b}[39m")
}

pub fn render_ansi256_hex_uses_nearest_256_color_sequence_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Hex(0x874BFD)),
    "x",
  )
  |> should.equal("\u{001b}[38;5;99mx\u{001b}[39m")
}

pub fn render_ansi256_rgb_uses_exact_cube_channel_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Rgb(95, 0, 0)),
    "x",
  )
  |> should.equal("\u{001b}[38;5;52mx\u{001b}[39m")
}

pub fn render_ansi256_hex_bg_uses_exact_cube_channels_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.bg(style.Hex(0x5F87AF)),
    "x",
  )
  |> should.equal("\u{001b}[48;5;67mx\u{001b}[49m")
}

pub fn render_ansi256_rgb_cube_channel_tie_uses_lower_channel_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Rgb(115, 0, 0)),
    "x",
  )
  |> should.equal("\u{001b}[38;5;52mx\u{001b}[39m")
}

pub fn render_ansi256_rgb_cube_grayscale_tie_uses_cube_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Rgb(0, 0, 12)),
    "x",
  )
  |> should.equal("\u{001b}[38;5;16mx\u{001b}[39m")
}

pub fn render_ansi256_rgb_uses_exact_grayscale_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Rgb(128, 128, 128)),
    "x",
  )
  |> should.equal("\u{001b}[38;5;244mx\u{001b}[39m")
}

pub fn render_ansi256_rgb_clamps_components_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Rgb(-20, 300, 0)),
    "x",
  )
  |> should.equal("\u{001b}[38;5;46mx\u{001b}[39m")
}

pub fn render_ansi256_hex_clamps_value_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.bg(style.Hex(0x1000000)),
    "x",
  )
  |> should.equal("\u{001b}[48;5;231mx\u{001b}[49m")
}

pub fn render_basic_outer_color_survives_inner_reset_test() {
  style.render(
    spruce.with_color_level(spruce.Basic),
    style.new() |> style.fg(style.Ansi256(200)),
    "before " <> ansi.red("inner") <> " after",
  )
  |> should.equal(
    "\u{001b}[95mbefore \u{001b}[31minner\u{001b}[95m after\u{001b}[39m",
  )
}

pub fn render_ansi256_outer_fg_survives_inner_reset_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Ansi256(200)) |> style.bold,
    "before " <> ansi.red("inner") <> " after",
  )
  |> should.equal(
    "\u{001b}[1m\u{001b}[38;5;200mbefore \u{001b}[31minner\u{001b}[38;5;200m after\u{001b}[39m\u{001b}[22m",
  )
}

pub fn render_ansi256_outer_bg_survives_inner_reset_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.bg(style.Ansi256(200)) |> style.underline,
    "before " <> ansi.bg_red("inner") <> " after",
  )
  |> should.equal(
    "\u{001b}[4m\u{001b}[48;5;200mbefore \u{001b}[41minner\u{001b}[48;5;200m after\u{001b}[49m\u{001b}[24m",
  )
}

pub fn render_truecolor_outer_color_survives_inner_reset_test() {
  style.render(
    spruce.with_color_level(spruce.TrueColor),
    style.new() |> style.fg(style.Ansi256(200)),
    "before " <> ansi.red("inner") <> " after",
  )
  |> should.equal(
    "\u{001b}[38;2;255;0;215mbefore \u{001b}[31minner\u{001b}[38;2;255;0;215m after\u{001b}[39m",
  )
}

pub fn render_ansi256_rgb_outer_fg_survives_inner_reset_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.fg(style.Rgb(95, 0, 0)),
    "before " <> ansi.red("inner") <> " after",
  )
  |> should.equal(
    "\u{001b}[38;5;52mbefore \u{001b}[31minner\u{001b}[38;5;52m after\u{001b}[39m",
  )
}

pub fn render_ansi256_hex_outer_bg_survives_inner_reset_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.bg(style.Hex(0x5F87AF)),
    "before " <> ansi.bg_red("inner") <> " after",
  )
  |> should.equal(
    "\u{001b}[48;5;67mbefore \u{001b}[41minner\u{001b}[48;5;67m after\u{001b}[49m",
  )
}

pub fn render_ansi256_fg_and_bg_keep_separate_resets_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new()
      |> style.fg(style.Ansi256(200))
      |> style.bg(style.Ansi256(21)),
    "x",
  )
  |> should.equal(
    "\u{001b}[48;5;21m\u{001b}[38;5;200mx\u{001b}[39m\u{001b}[49m",
  )
}

pub fn render_ansi256_bg_clamps_high_index_test() {
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    style.new() |> style.bg(style.Ansi256(999)),
    "x",
  )
  |> should.equal("\u{001b}[48;5;255mx\u{001b}[49m")
}

pub fn render_hex_and_rgb_match_for_same_color_test() {
  let context = spruce.with_color_level(spruce.TrueColor)
  let rgb =
    style.render(context, style.new() |> style.fg(style.Rgb(135, 75, 253)), "x")
  let hex =
    style.render(context, style.new() |> style.fg(style.Hex(0x874BFD)), "x")

  should.equal(hex, rgb)
}

pub fn adaptive_picks_dark_on_dark_background_test() {
  let context =
    spruce.with_color_level(spruce.TrueColor)
    |> spruce.with_background(spruce.Dark)
  let adaptive =
    style.render(
      context,
      style.new()
        |> style.fg(style.adaptive(
          light: style.Hex(0x000000),
          dark: style.Hex(0xffffff),
        )),
      "x",
    )
  let direct =
    style.render(context, style.new() |> style.fg(style.Hex(0xffffff)), "x")

  should.equal(adaptive, direct)
}

pub fn adaptive_picks_light_on_light_background_test() {
  let context =
    spruce.with_color_level(spruce.TrueColor)
    |> spruce.with_background(spruce.Light)
  let adaptive =
    style.render(
      context,
      style.new()
        |> style.fg(style.adaptive(
          light: style.Hex(0x000000),
          dark: style.Hex(0xffffff),
        )),
      "x",
    )
  let direct =
    style.render(context, style.new() |> style.fg(style.Hex(0x000000)), "x")

  should.equal(adaptive, direct)
}

pub fn adaptive_defaults_to_dark_on_unknown_background_test() {
  let context = spruce.with_color_level(spruce.TrueColor)
  let adaptive =
    style.render(
      context,
      style.new()
        |> style.fg(style.adaptive(
          light: style.Hex(0x000000),
          dark: style.Hex(0xffffff),
        )),
      "x",
    )
  let dark =
    style.render(context, style.new() |> style.fg(style.Hex(0xffffff)), "x")

  should.equal(adaptive, dark)
}

pub fn adaptive_is_plain_under_no_color_test() {
  style.new()
  |> style.fg(style.adaptive(light: style.Red, dark: style.Blue))
  |> style.render(spruce.no_color(), _, "x")
  |> should.equal("x")
}

pub fn hashed_is_deterministic_test() {
  let context = spruce.with_color_level(spruce.Ansi256)
  let first = style.render(context, style.hashed("database"), "database")
  let second = style.render(context, style.hashed("database"), "database")
  first
  |> should.equal(second)
}

pub fn hashed_foo_is_deterministic_test() {
  let context = spruce.with_color_level(spruce.Ansi256)
  let first = style.render(context, style.hashed("foo"), "foo")
  let second = style.render(context, style.hashed("foo"), "foo")
  first
  |> should.equal(second)
}

pub fn hashed_distinguishes_simple_anagrams_test() {
  let context = spruce.with_color_level(spruce.Ansi256)
  let ab = style.render(context, style.hashed("ab"), "sample")
  let ba = style.render(context, style.hashed("ba"), "sample")

  should.be_true(ab != ba)
}

pub fn hashed_uses_valid_palette_color_test() {
  let context = spruce.with_color_level(spruce.Ansi256)
  let text = "foo"
  let rendered = style.render(context, style.hashed(text), text)

  renders_like_valid_ansi256_palette_color(context, rendered, text)
  |> should.be_true
}

pub fn hashed_no_color_is_plain_test() {
  let context = spruce.no_color()
  style.render(context, style.hashed("database"), "database")
  |> should.equal("database")
}

pub fn hashed_resolves_at_render_time_test() {
  let hashed_style = style.hashed("database")

  // Same style resolves to colored output with a color-capable context.
  style.render(
    spruce.with_color_level(spruce.Ansi256),
    hashed_style,
    "database",
  )
  |> should.not_equal("database")

  // And to plain text under NoColor.
  style.render(spruce.no_color(), hashed_style, "database")
  |> should.equal("database")
}

pub fn hashed_color_adds_escapes_test() {
  let context = spruce.with_color_level(spruce.Ansi256)
  let rendered = style.render(context, style.hashed("database"), "database")
  should.be_true(rendered != "database")
}

fn renders_like_valid_ansi256_palette_color(
  context: spruce.Spruce,
  rendered: String,
  text: String,
) -> Bool {
  let render = fn(color) {
    style.render(context, style.new() |> style.fg(color), text)
  }

  rendered == render(style.Red)
  || rendered == render(style.Green)
  || rendered == render(style.Yellow)
  || rendered == render(style.Blue)
  || rendered == render(style.Magenta)
  || rendered == render(style.Cyan)
  || rendered == render(style.BrightRed)
  || rendered == render(style.BrightGreen)
  || rendered == render(style.BrightYellow)
  || rendered == render(style.BrightBlue)
  || rendered == render(style.BrightMagenta)
  || rendered == render(style.BrightCyan)
}

pub fn dim_and_faint_together_emit_single_dim_sequence_test() {
  let rendered =
    style.render(
      spruce.with_color_level(spruce.TrueColor),
      style.new() |> style.dim |> style.faint,
      "x",
    )
  let dim_seq = "\u{001b}[2m"
  let count =
    string.split(rendered, dim_seq)
    |> list.length
    |> fn(n) { n - 1 }
  count |> should.equal(1)
}
