# Opening art (index)

Original art for the opening "Landfall" (`docs/ext/opening_storyboard.md`). All of `art/ext/` is kept out of Godot's import
by `art/ext/.gdignore`. Every folder has its own README with sizes and rebuild commands; scripts are under `source/` (or a
`scripts/` folder inside a thread's folder).

| Folder | What |
|---|---|
| `boards/` | 16 storyboard panels (S1-S10), `storyboard_sheet.jpg`, `colorscript.jpg`, `value_check.jpg`, `animatic.mp4/.gif` (57 s) |
| `orbit/` | space key art S2-S4: `key_limb` (+3840), `key_keel`, `key_descent`; `_v2` = the orbit thread's alternative set, `sheet_ark.jpg` |
| `title/` | wordmark (transparent, light and dark), `title_card.jpg`, 5 s title sequence |
| `harbour/` | `key_first_steps.jpg` (hero, S9), `key_first_look.jpg` (S8); the harbour thread's crash town and Garden Row frames, material board |
| `loading/` | three 1920x1080 loading paintings with a quiet bar band, a 6 s seamless water loop |
| `lumi/` | the Lumi thread's film model, turnaround and dusk cut-outs |
| `skybox/` | `space_stars.exr` (4096, no seams), `dusk_harbour.exr` (2048), previews |
| `textures/` | Verdance albedo / clouds / height / night maps; tileable wet and clean asphalt |
| `previz/` | motion tests S2, S3, S4, S6, S8, S9 (S5 not made) |
| `wip/` | the first session's early scripts, superseded by `source/` |

The starting scene's look-dev is in `art/ext/start/`. Rendered with Cycles on a CPU; nothing here has been seen in Godot on a
real GPU.
