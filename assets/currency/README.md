# Greenfall currency icons

These are the original transparent PNGs Lucas selected. Use these files everywhere a price, wallet balance, or reward uses the corresponding mark.

| Currency | Currency ID | Resolved icon key | Godot texture |
| --- | --- | --- | --- |
| Blue-grey metal cube with cyan lights | `cubes` | `cube` | [`res://assets/currency/cube.png`](cube.png) |
| Red glowing gear for Parts | `parts` | `part` | [`res://assets/currency/parts.png`](parts.png) |

<img src="cube.png" width="200" alt="Blue-grey cube with cyan circuitry"> <img src="parts.png" width="200" alt="Red gear with luminous inner rim">

## For Claude on the lead branch

1. Merge the art branch with both PNGs and their `.import` files. Update the two preloads in [`ui/currency_icon.gd`](../../ui/currency_icon.gd). The current `draw_token` draws the shapes in code, so changing the preloads alone leaves the old blue glass cube and gold gear on screen.
2. Inside `CurrencyIcon.draw_token`, keep the `Currencies.icon(currency_id)` lookup. For the `cube` and `part` keys, draw the corresponding texture centred in the existing square. Keep the fallback for Glass, Salt, Ice and Ingots. Preserve opacity and the existing gain animation. Use the original RGB values so price and affordability colours affect the text without recolouring the metal.
3. The wallet, cost rows, rewards, prompts, hotbar and flying receipts already share this path. Check [`HudIcons.draw`](../../ui/hud_icons.gd) and [`StepIcons`](../../ui/step_icons.gd) for direct calls. Keep generic cargo and machine symbols separate. No currency ID or save changes are needed.

[Verdance wallet preview](../../docs/bakeoff/codex/production/currency54_wallet.jpg) · [Size check](../../docs/bakeoff/codex/production/currency54_sizes.png)

The preview uses a temporary overlay on the Verdance HUD with sample balances. The small 24 px cube and 20 px gear use a neutral 1.34× brightness lift for legibility on charcoal. The inset shows the imported art at normal brightness. The game scripts still need the renderer change above.

Both originals are 1,254 × 1,254 RGBA and retain their original transparent margins. The Godot import uses a 512 px maximum, lossless compression, straight alpha, alpha border correction and nine mip levels. Use linear filtering with mipmaps. Keep the gear centre transparent.

Source — Original Greenfall image generation in this project, selected by Lucas. Recovered unchanged from the original artwork. No external icon pack or additional licence.
