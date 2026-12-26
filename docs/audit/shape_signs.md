# Shapes beside colours at 1280 × 720

At default size the signed event clock needs about 36 of the row’s 266 px. The old row took about 8 px from the heading just as the warning appeared. A long visitor name could lose its last letters to the ellipsis. The new row reserves the warning from the first second and lets the name wrap. The hopper count already has a separate place for its sign. Two rows on the star map can exceed their intended width.

This is a source and font check against `109226e0050a`, with the event change below. **Untested in Godot.** The numbers predict layout in logical pixels. Check actual legibility in both renderers.

## Event card

`Settings.show_shapes()` is true for the explicit setting or any of the three colour-blind modes. In `ui/event_hud.gd`, compare 20.01 s and 20.00 s. The digits still say `0:20`. At or below 20 s the tint changes, and only with shapes does the clock read `! 0:20`. A distant task may also show its instructions again below the heading. Use a recent arrival or Full HUD to isolate the sign. Full HUD also keeps the rain card past eight seconds.

- `_build_banner` has 320 px less two 14 px margins, a 10 px space for the diamond and two 8 px gaps. The title and clock share **266 px**. The old clock box grew from about 28 to 36 px, moving its left edge from x=278 to x=270 on the card. The digits were already near the right edge. The title's allocation shrank from 238 to 230 px.
- `_reserve_clock` now measures the signed time with the label's own font and size, rounding up on creation and theme changes. It reserves that width even with shapes off. Both versions align against x=306. The title starts at x=32 and can use a second line. The reason after an event gets the empty clock's space back. The next event shows the clock again.
- The current times use one or two minute digits, including the disabled supply drop with easier puzzles (`WorldEvents.time_of`, `PuzzleHelp.wider`). Even `17:30` is narrower than the signed one-digit time. Text settings 100, 110, 120 and 130% give caption sizes 12, 13, 14 and 16 px at default interface scale. Estimated clock slots are 36, 39, 41 and 46 px. That leaves 230, 227, 225 and 220 px for the heading. Every second from 0 through 1,050 fits its slot in this model across seven locales and four sizes (29,428 comparisons). Increasing HUD size scales the whole card.

Arrows compare the instant before and after the warning. The heading column gives the widest full translated title at 12 and 16 px, before wrapping. The animal is identified by its English key. The clock has the same digits and punctuation in every language.

| Locale | Widest visit | Heading 12 / 16 | Clock 12 | New box 12 | Clock 16 | New box 16 |
|---|---|---:|---:|---:|---:|---:|
| en | Lantern Hedgehog | 234.0 / 301.3 | 27.4 → 35.7 | 36 → 36 | 35.2 → 45.6 | 46 → 46 |
| de | Glowtail Fox | 224.6 / 290.1 | 27.4 → 35.7 | 36 → 36 | 35.2 → 45.6 | 46 → 46 |
| es | Velvet Hare | 262.0 / 337.0 | 27.4 → 35.7 | 36 → 36 | 35.2 → 45.6 | 46 → 46 |
| fr | Glowtail Fox | 268.7 / 345.9 | 27.4 → 35.7 | 36 → 36 | 35.2 → 45.6 | 46 → 46 |
| ja | Lantern Hedgehog | 247.0 / 323.0 | 27.4 → 35.7 | 36 → 36 | 35.2 → 45.6 | 46 → 46 |
| pt_BR | Glowtail Fox | 249.0 / 320.7 | 27.4 → 35.7 | 36 → 36 | 35.2 → 45.6 | 46 → 46 |
| zh_CN | Velvet Hare | 156.0 / 204.0 | 27.4 → 35.7 | 36 → 36 | 35.2 → 45.6 | 46 → 46 |

The check covers Robot Hiccup, both rain headings and all five animal names formatted by `systems/events.gd` from `data/events.json`. The unwrapped French fox title is about 39 px over the new title width at default size. At 130% Text even the English hedgehog needs another line. Keep the full name available.

## Other rows that add a mark or words

Arrows here compare shapes off and on, holding numbers fixed. The two map columns show the combined Fuel and Power headings at 100% and 130% Text. The last two show a separate drive quote on the same kind of card. Each has a nominal 288 px inside the panel. All three examples use 100% HUD and interface size.

| Locale | Hopper | Meters 100% | Meters 130% | Drive 100% | Drive 130% |
|---|---:|---:|---:|---:|---:|
| en | 59.5 → 67.2 | 156.5 → 192.5 | 196.0 → 232.0 | 155.3 → 266.0 | 178.6 → 322.2 |
| de | 59.5 → 67.2 | 196.9 → 232.9 | 248.9 → 284.9 | 155.3 → 265.9 | 178.6 → 321.9 |
| es | 59.5 → 67.2 | 210.4 → 246.4 | 266.5 → 302.5 | 155.3 → 274.7 | 178.6 → 333.7 |
| fr | 59.5 → 67.2 | 196.6 → 232.6 | 248.4 → 284.4 | 155.3 → 298.4 | 178.6 → 365.3 |
| ja | 59.5 → 67.2 | 148.4 → 184.4 | 185.4 → 221.4 | 155.3 → 257.6 | 178.6 → 311.0 |
| pt_BR | 59.5 → 67.2 | 209.5 → 245.5 | 265.3 → 301.3 | 155.3 → 281.6 | 178.6 → 342.9 |
| zh_CN | 59.5 → 67.2 | 148.4 → 184.4 | 185.4 → 221.4 | 155.3 → 262.4 | 178.6 → 317.4 |

- **Hopper**, `ui/hotbar.gd:829–864`. For the sample count `101 / 100`, the overfull mark adds a separate 5.7 px exclamation and 2 px of air. The count keeps its right edge 18 px inside the 300 px dock. `gauge_width` allows at least 10 px between bar and count at this size, leaving about 2.3 px between bar and sign. The bar depends on the count alone. The dock, sign and count scale together.
- **Trip home**, `ui/system_map.gd:1033–1058`. Each 13 px heading includes its translated word, a 6 px gap and `10 / 10` (the five gifts summed by `StoryArc.meter`). The columns have 16 px between them. Each new `RoleMark.Icon` adds 12 px plus 6 px. The marks are selected as the card is built. The high Text setting makes the Spanish and Brazilian Portuguese pairs wider than 288 px.
- **Shortfall**, `ui/bench_kit.gd:121–199`. The example is the Mk VI drive in `data/homeward.json` with empty balances and Short number format. The two 20 px icons, 10 px spacer, four 6 px gaps and exact 14 px amounts `1 200 000` and `500` are always there. Each added label costs another 6 px and the local form of `need %s` with `1.2M` or `500`, at 12 px. At 130% the two fonts become 18 and 16 px. French reaches about 298 px at default Text. At 130% all seven exceed 288 px. The cost row rebuilds when a new quote or settings change alters a shortfall. Losing the first shortfall label can move the second price even when its value stays fixed.
- **Owner check**. `_rebuild_cards` anchors the map panel 24 px from the right and lets it grow left. The camera calculation at `ui/system_map.gd:578` still uses 320 px. A 365 px quote plus padding could extend 77 px to the left, using up the 24 px gap and 53 px of the planned map area. These are minimum widths, so that excess alone does not prove clipping. Try keeping the two exact amounts on one line and putting each shortfall below its amount. For the meter, put counts below the icons and names if the row exceeds the available width. Check the selected planet and controls with the larger card before changing either layout.
- The same `CostRow` rule applies in `bench_row`, `fabricator_panel`, `garden_placer`, `glim_panel`, `hub_panel`, `list_detail`, `pinned_goal`, `robot_card`, `rockets_panel` and `yard_builds_panel` under `ui/`. For each short currency, add 6 px and the local shortfall at `max(font_size - 4, 12)` before Text scaling. The amount, inherited typeface and available space vary by host. Settled purchases and the manually assembled reward in `contracts_panel` add nothing.

## Signs outside the text flow

These add **0 → 0 px** to neighbouring text in every locale. World distances are independent of viewport resolution.

| Source | Shapes off → on |
|---|---|
| `ui/settings_panel.gd:744–790` | A changed key gains a 3 px bottom edge and a clash also gains a 3 px top edge. `Inst.tab` keeps 8 px of padding. The name keeps its width. |
| `ui/globe_view.gd:299–318,1917–1939`, `ui/role_mark.gd:172–193` | Dirty, partly clean and sprouting dots use distinct silhouettes inside the same 6.4 px diameter at normal size. Key pictures stay 16 px. The trash hatch overlays its existing swatch. |
| `robots/sphere/command_overlay.gd:564–817,1027–1040` | Tokens, cluster shoulders, survey inset, drop slash and zone hatching use drawn space. The key reserves 22 px with either dot or mark. The header text starts 14 px right of the symbol centre in both cases. |
| `story/waypoint_badge.gd:423–461` | A 6 px radius backplate becomes 7 px around the job glyph. The group count stays centred at the same x. |
| `robots/sphere/bot_badge.gd:84–104,160–183`, `automation/auto_baler.gd:308–329` | A job plate replaces the lamp, with a separate help mark. A blocked baler gains its own mark. Each separate `!` is a 96 px Label3D glyph, about 31.5 font pixels before outline, or 0.142 m and 0.189 m of advance respectively. Check both at distance. |
| `ui/garden_placer.gd:473–505`, `systems/glim/glim_scan.gd:228–250`, `player/patch_model.gd:1885–1921` | Blocked tiles gain crosses, heavy pieces get two flattened caps and the chest gets ticks and an overfill bar. No text is added. |
| `art/hatch.gd:33`, `art/shaders/cb_hatch.gdshaderinc` | The global pattern marks trash on the hologram, sphere ground and distant shell. It changes shading only. |

## Recheck

The scan covered 1,378 gameplay and interface scripts and 473 shaders and includes. It followed `show_shapes`, `shape_cues`, `RoleMark` and `cb_pattern`. Widths use the six PO catalogues and English, uppercase where the card does that, bundled font character maps, horizontal advances and units per em. The HUD uses Barlow Medium with tabular digits and 1 px tracking. The hotbar uses Barlow SemiBold with 1 px tracking. Map labels use Barlow Regular and the exact prices use SemiBold. Japanese and Chinese use the Noto subsets for missing glyphs. Every sampled glyph has coverage. The model adds tracking per character and excludes kerning, raster rounding, outlines, shadows and synthetic weight. Use Godot's measured width for final placement.

Run `tests/test_shape_signs.gd`, `test_only_by_colour.gd`, `test_event_end_reason.gd`, `test_shapes.gd` and `test_hud_size.gd`. At 1280 × 720 in Forward+ and Compatibility, step a wildlife visit through 20.01, 20.00 and 19.99 seconds. Check the sign against bright sky, the title and clock edges, a second line above the prompt, then the full end reason and a fresh event. Repeat at 130% Text and with a colour-blind mode alone. Check both map rows at the widths above and watch the first shortfall disappear as the wallet fills.
