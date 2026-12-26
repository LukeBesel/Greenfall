# Greenfall currency icons

The cube and the gear are the original transparent PNGs Lucas selected; they stay as they are. Glass, Salt, Ice and Ingots were made to match them (26 Dec 2026). Use these files everywhere a price, wallet balance, or reward uses the corresponding mark.

| Currency | Currency ID | Resolved icon key | Godot texture |
| --- | --- | --- | --- |
| Blue-grey metal cube with cyan lights | `cubes` | `cube` | [`res://assets/currency/cube.png`](cube.png) |
| Red glowing gear for Parts | `parts` | `part` | [`res://assets/currency/parts.png`](parts.png) |
| Ochre: brick of melted amber glass | `cubes` on Ochre | `glass` | [`res://assets/currency/glass.png`](glass.png) |
| Tidewell: pressed salt drum with crystals | `cubes` on Tidewell | `salt` | [`res://assets/currency/salt.png`](salt.png) |
| Rime: blue ice shards in a steel collar | `cubes` on Rime | `ice` | [`res://assets/currency/ice.png`](ice.png) |
| Anvil: three strapped iron bars | `cubes` on Anvil | `ingot` | [`res://assets/currency/ingots.png`](ingots.png) |

<img src="cube.png" width="200" alt="Blue-grey cube with cyan circuitry"> <img src="parts.png" width="200" alt="Red gear with luminous inner rim"> <img src="glass.png" width="200" alt="Amber glass brick"> <img src="salt.png" width="200" alt="Salt drum"> <img src="ice.png" width="200" alt="Ice shards"> <img src="ingots.png" width="200" alt="Stacked iron bars">

## How the game draws them

`CurrencyIcon.ART` in [`ui/currency_icon.gd`](../../ui/currency_icon.gd) holds the picture, the small-size lift and the glow of each icon key, and `CurrencyIcon.draw_token` / `draw_art` is the only place that draws money. The wallet, prices, rewards, prompts, hotbar, goal card, messages, save slots and flying receipts all go through it. `HudIcons` still has a line cube and gear for bales and machines; those are not money. A new planet's money needs a PNG here, a line in `ART` and its entry in `data/currencies.json`.

Glass, Salt, Ice and Ingots are rendered from models built in code: `python tools/render_currency.py glass out.png 1024 96` (needs `bpy` 4.2). Same view as the cube, top light, dark worn fittings, one small lamp. Each has its own outline, so they stay easy to tell apart at counter size.

The cube and the gear are 1,254 × 1,254 RGBA, the other four 1,024 × 1,024. The two originals retain their original transparent margins. The Godot import uses a 512 px maximum, lossless compression, straight alpha, alpha border correction and nine mip levels. Use linear filtering with mipmaps. Keep the gear centre transparent.

Source of the cube and the gear: original Greenfall image generation in this project, selected by Lucas. Recovered unchanged from the original artwork. No external icon pack or additional licence.
