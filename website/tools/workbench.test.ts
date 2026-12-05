import assert from "node:assert/strict";
import test from "node:test";

import { terminalBlocks } from "../src/data/terminalBlocks.ts";
import { convertAnsiToHtml } from "../src/lib/ansi2html.js";
import { getWorkbenchPreset } from "../src/workbench/index.ts";
import { workbenchPresets } from "../src/workbench/registry.ts";
import { loadWorkbenchAdapter } from "../src/workbench/loadAdapter.ts";
import { renderWorkbenchSource } from "../src/workbench/source.ts";
import { parseWorkbenchPadding } from "../src/workbench/domain.ts";
import { highlightWorkbenchSource } from "../src/workbench/highlight.ts";
import {
  detectSourceOverflow,
  sourceOverflowCue,
  sourceOverflowHint,
} from "../src/components/sourceOverflow.ts";

test("copied source uses Gleam literals without reinterpreting text", () => {
  const cases = [
    ["", '""'],
    ['"\\雪🌲e\u0301', String.raw`"\"\\雪🌲é"`],
    [
      "\u001b[31mred\u001b[0m",
      String.raw`"\u{001b}[31mred\u{001b}[0m"`,
    ],
    [
      String.raw`\u001b[31m \u{001b} \n \r \t \b \f`,
      String.raw`"\\u001b[31m \\u{001b} \\n \\r \\t \\b \\f"`,
    ],
    ["line 1\nline 2\r\n\tend", String.raw`"line 1\nline 2\r\n\tend"`],
    [
      Array.from({ length: 32 }, (_, code) => String.fromCharCode(code)).join("") + "\u007f",
      String.raw`"\u{0000}\u{0001}\u{0002}\u{0003}\u{0004}\u{0005}\u{0006}\u{0007}\u{0008}\t\n\u{000b}\u{000c}\r\u{000e}\u{000f}\u{0010}\u{0011}\u{0012}\u{0013}\u{0014}\u{0015}\u{0016}\u{0017}\u{0018}\u{0019}\u{001a}\u{001b}\u{001c}\u{001d}\u{001e}\u{001f}\u{007f}"`,
    ],
  ] as const;

  for (const [text, literal] of cases) {
    const source = renderWorkbenchSource({
      ...getWorkbenchPreset("message").defaultExample,
      text,
    });
    assert.ok(source.includes(`message.success(context, ${literal})`), source);
  }
});

test("all copied text fields use the same Gleam literal encoding", () => {
  const text = '\u001b[31m"雪"\\n\n\r\t\u0008\u000c\u007f';
  const literal = String.raw`"\u{001b}[31m\"雪\"\\n\n\r\t\u{0008}\u{000c}\u{007f}"`;
  const style = renderWorkbenchSource({
    ...getWorkbenchPreset("style").defaultExample,
    text,
  });
  const box = renderWorkbenchSource({
    ...getWorkbenchPreset("box").defaultExample,
    title: text,
    content: text,
  });
  const table = renderWorkbenchSource({
    ...getWorkbenchPreset("table").defaultExample,
    headers: [text, ""],
    rows: [["", text], [text, text]],
  });

  assert.ok(style.includes(`style.render(context, text_style, ${literal})`), style);
  assert.ok(box.includes(`box.title(${literal})`), box);
  assert.ok(box.includes(`box.render(context, ${literal}, config)`), box);
  assert.ok(table.includes(`table.headers([${literal}, ""])`), table);
  assert.ok(table.includes(`table.rows([["", ${literal}], [${literal}, ${literal}]])`), table);
});

test("source encoding leaves preview text unchanged", async () => {
  const adapter = await loadWorkbenchAdapter();
  const text = '\u001b[31m"雪"\\u001b\\n\n\r\t\u0000\u0008\u000c\u007f';
  const example = {
    ...getWorkbenchPreset("style").defaultExample,
    capability: "no_color" as const,
    text,
  };

  renderWorkbenchSource(example);
  assert.equal(adapter.render(example).ansi, text);
});

test("workbench presets stay mapped to source and rendered output", async () => {
  const adapter = await loadWorkbenchAdapter();

  for (const preset of workbenchPresets) {
    assert.ok(terminalBlocks[preset.fallbackBlock], `${preset.id} fallback exists`);
    assert.deepEqual(
      Object.keys(preset.controlMetadata).sort(),
      preset.supportedControls
        .filter((control) => control in preset.controlMetadata)
        .sort(),
      `${preset.id} metadata covers the bounded controls`,
    );

    const source = preset.createSource();
    const result = adapter.render(preset.defaultExample);

    assert.equal(source, renderWorkbenchSource(preset.defaultExample));
    assert.equal(result.html, convertAnsiToHtml(result.ansi));
    assert.ok(result.html.length > 0, `${preset.id} renders html`);
    assert.doesNotMatch(source, /spruce_workbench/);
    assert.match(source, /import gleam\/io/);
    assert.match(source, /import spruce/);
    assert.match(source, /io\.println/);

    switch (preset.id) {
      case "message":
        assert.match(source, /import spruce\/message/);
        assert.match(source, /message\.success/);
        assert.match(source, /Deploy complete/);
        assert.match(result.html, /Deploy complete/);
        break;
      case "style":
        assert.match(source, /import spruce\/style/);
        assert.match(source, /style\.fg/);
        assert.match(source, /style\.bg/);
        assert.equal(
          preset.controlMetadata.foreground.kind,
          "choice",
        );
        assert.ok(
          preset.controlMetadata.foreground.options.some(
            (option) => option.label === "Spruce aqua",
          ),
          "style colors include the shared complete color option",
        );
        assert.match(result.ansi, /\u001b\[/);
        assert.match(result.html, /facade/);
        break;
      case "box":
        assert.deepEqual(preset.supportedControls, [
          "capability",
          "content",
          "title",
          "padding",
          "width",
          "alignment",
          "border",
        ]);
        assert.match(source, /import spruce\/box/);
        assert.match(source, /import spruce\/align/);
        assert.match(source, /import spruce\/border/);
        assert.match(source, /box\.title/);
        assert.match(source, /box\.align/);
        assert.deepEqual(preset.controlMetadata.padding, {
          kind: "padding",
          min: 0,
          max: 4,
          step: 1,
        });
        assert.equal(preset.controlMetadata.alignment.kind, "choice");
        assert.deepEqual(
          preset.controlMetadata.alignment.options.map((option) => option.value),
          ["start", "center", "end"],
        );
        assert.doesNotMatch(source, /box\.(plain|height|border_color)/);
        assert.match(result.html, /spruce/);
        assert.match(result.html, /ready/);
        break;
      case "table":
        assert.match(source, /import spruce\/table/);
        assert.match(source, /table\.headers/);
        assert.equal(preset.controlMetadata.width.kind, "table_width");
        assert.deepEqual(
          preset.controlMetadata.width.modes.map((mode) => mode.value),
          ["auto", "table", "columns"],
        );
        assert.match(result.html, /Module/);
        assert.match(result.html, /spruce\/table/);
        break;
    }
  }
});

test("padding input stores bounded integers shared by source and preview", async () => {
  const adapter = await loadWorkbenchAdapter();
  const preset = getWorkbenchPreset("box");
  const cases = [
    ["1.5", 1],
    ["3.9", 3],
    ["0.9", 0],
    ["0", 0],
    ["2", 2],
    ["4", 4],
    ["", 0],
    ["-2", 0],
    ["-1.5", 0],
    ["5", 4],
    ["4.5", 4],
    ["1e309", 4],
    ["-1e309", 0],
    ["not a number", 0],
  ] as const;

  for (const side of ["top", "right", "bottom", "left"] as const) {
    for (const [input, expected] of cases) {
      const value = parseWorkbenchPadding(input, preset.controlMetadata.padding);
      assert.equal(value, expected, `${side}: ${input}`);
      assert.ok(Number.isInteger(value));
      const example = {
        ...preset.defaultExample,
        padding: { ...preset.defaultExample.padding, [side]: value },
      };
      const source = renderWorkbenchSource(example);
      assert.ok(source.includes(`${side}: ${expected}`), source);
      assert.deepEqual(
        adapter.render(example),
        adapter.render({
          ...preset.defaultExample,
          padding: { ...preset.defaultExample.padding, [side]: expected },
        }),
      );
    }
  }
});

test("box alignment stays synchronized across preset, source, and runtime", async () => {
  const adapter = await loadWorkbenchAdapter();
  const preset = getWorkbenchPreset("box");
  const centered = {
    ...preset.defaultExample,
    width: 16,
    alignment: "center" as const,
  };
  const source = renderWorkbenchSource(centered);
  const result = adapter.render(centered);

  assert.match(source, /import spruce\/align/);
  assert.match(
    source,
    /\|> box\.align\(horizontal: align\.Center, vertical: align\.Start\)/,
  );
  assert.doesNotMatch(source, /box\.(plain|height|border_color)/);
  assert.match(stripAnsi(result.ansi), /│\s+ready\s+│/);
});

test("source overflow announces the active scroll axis", () => {
  assert.deepEqual(
    detectSourceOverflow({
      scrollWidth: 100,
      clientWidth: 100,
      scrollHeight: 120,
      clientHeight: 100,
    } as HTMLElement),
    { horizontal: false, vertical: true },
  );
  assert.equal(
    sourceOverflowCue({ horizontal: false, vertical: true }),
    "Scroll ↓",
  );
  assert.equal(
    sourceOverflowHint({ horizontal: false, vertical: true }),
    "This source code scrolls vertically.",
  );
  assert.equal(
    sourceOverflowCue({ horizontal: true, vertical: true }),
    "Scroll ↘",
  );
  assert.equal(
    sourceOverflowHint({ horizontal: true, vertical: false }),
    "This source code scrolls horizontally.",
  );
});

test("workbench source is highlighted with Expressive Code", async () => {
  const source = renderWorkbenchSource(
    getWorkbenchPreset("message").defaultExample,
  );
  const html = await highlightWorkbenchSource(source);

  assert.match(html, /class="expressive-code"/);
  assert.match(html, /data-language="gleam"/);
  assert.match(html, /<span style="--0:#[0-9A-F]{6}">import<\/span>/);
});

function stripAnsi(value: string): string {
  return value.replace(/\u001b\[[0-9;]*m/g, "");
}
