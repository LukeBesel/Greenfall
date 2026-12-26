# How every screen looks and behaves

One page, so that a new panel matches the others. The code is `ui/ui_theme.gd` (theme and colours) and
`ui/inst.gd` (panels, headers, tabs, rows, buttons). Take parts from there; don't mix your own colours.

## Look (Lucas's choice: smoky glass and cyan)
| Thing | Use |
|---|---|
| Panel | `Inst.panel()`; on the HUD the see-through `ObjectiveCard.quiet_frame()` |
| A box inside a panel | `UITheme.row_box()` or `Inst.box(Color(Inst.GRAPHITE, 0.62), ...)`. Never black or grey |
| Screen name | `Inst.header(tr("..."))` |
| Text / second line / unavailable | `UITheme.CREAM` / `UITheme.MUTED` / `Inst.DIM` |
| Open tab, chosen row, switch that is on | cyan: `Inst.tab()`, `Inst.row(true)`, or a toggle Button from the theme |
| The one thing to do, a price you can pay | amber: `Inst.primary()`, `UITheme.GOLD`. One amber button a screen |
| Any other button | the theme's Button, or `Inst.secondary()` |
| Progress | cyan or green for clean; amber only for "do this now" |
| Money | `CurrencyIcon` (each planet's own picture and the red glowing gear, assets/currency) |
| Keys | `PromptGlyph` badges (`ui/prompt_glyph.gd`), never "[E]" in plain text |

- Text is never under 13 at interface scale 1 (labels in capitals: 12). Body 15 to 17, row names 16 to 18, screen name 19 to 24.
- Spacing in steps of 4: 8 between rows, 12 inside a box, 16 to 20 inside a panel, 24 to the screen edge.
- One typeface (Barlow through `UITheme.face()`). No typewriter font.
- On ultra-wide screens a panel stays in the middle with a sensible width; it never stretches.
- Nothing pulses, bobs or flashes. A screen fades in within 0.2 s; every press answers at once (sound and colour).

## Behaviour
- Everything works with mouse, keyboard and controller alone. Something has the focus when a screen opens,
  and the focus is always visible. Esc and B go back one step; the key that opened a screen closes it.
- Nothing on the HUD shows through an open screen.
- An empty list says what will be there and how to get the first one.
- A locked thing says what opens it. A price you can't pay says what is missing.
- Long lists scroll with the focus. A cut-off row at the bottom is fine, cut-off words are not.

## Words
Short, plain and friendly. Say what happens for the player. Sentence case for buttons and names; capitals only for
small section labels. No "//", no made-up machine codes, no exclamation marks, no "unleash" or "seamless".
Player text goes through `tr()` (docs/LOCALIZATION.md).

## Looking at it
`--ui-audit --ui-audit-still=/abs/picture.jpg --ui-audit-shots=/abs/dir` saves every screen in minutes, even
without a graphics card (tools/ui_audit_run.gd). The same run without pictures checks for cut text and lost focus.
