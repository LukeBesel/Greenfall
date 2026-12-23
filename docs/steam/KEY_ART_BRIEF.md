# Key art brief: the three master renders

Drafts only: nothing here is uploaded. `tools/trailer/store_art.py` cuts every Steam size from three real game renders, adds the logo and checks the result. Put the renders in `/mnt/project-files/trailer/masters/`.

| File | Size | Feeds |
|---|---|---|
| `key_wide.png` | 3840x2160 best, 2560x1440 at least | header, small and main capsule, library header, page background, icons |
| `key_hero.png` | 3840x1240 | library hero |
| `key_tall.png` | 1800x2700 best, 1200x1800 at least (2:3) | vertical capsule, library capsule |

Framing guides with every crop and logo area drawn in: `/mnt/project-files/trailer/guides/guide_wide.png`, `guide_hero.png`, `guide_tall.png`.

## For all three

- **One moment, three framings.** Same place, same light, same Lumi pose. Only the camera changes.
- **Lumi exactly as in the game**, standard look, eyes open and lit. Head turned a little towards the logo side, eyes to the camera, never the back of the head. A clear look and one small action (a can in the grabber) beat a big pose.
- **Camera low**, about the height of Lumi's chest, slightly long lens (30 to 40 degree field of view). From above, Lumi looks like a dot in litter.
- **Light:** low golden sun from behind Lumi on the right. It gives Lumi a warm edge and leaves the logo side in natural shade, so the tool has little to darken. Expose for the white shell: it must keep its detail, with no bloom washing over the head.
- **Before and after:** the dirty side is the logo side, the green side is behind Lumi. The change should run at an angle along the ground, like a path already cleaned, not as a straight line down the picture.
- **Litter:** large readable pieces near the camera (monitor, crate, tyre, bottles), small scatter only far away. Low heaps, no stacked tower of blocks or bales in the middle, so it does not look like SCRAPSCRAP.
- **Leave out:** HUD, prompts, beams, target rings, arrows, readable signs, particles over the face. Steam allows no words other than the title, and signs count.

Positions below are fractions of the picture: 0,0 is the top left corner. "Visor" is the dark face glass.

## 1. key_wide.png

| | |
|---|---|
| Visor centre | x 0.66, y 0.50 |
| Visor width | 0.105 of the picture (about 400 px at 3840) |
| All of Lumi | x 0.57 to 0.75, y 0.33 to 0.71, standing clear of large objects |
| Logo area, keep quiet | x 0.23 to 0.58, y 0.28 to 0.62: shaded ground or haze, no bright objects, no second robot |
| Dirty side | left of x 0.58, the field of junk running far back |
| Green side | from x 0.62 to the right edge: clean ground, grass, a young tree, sunlit fronts |
| Horizon | y 0.28 to 0.34 |
| Juno, if shown | x 0.77 to 0.84, y 0.36 to 0.46, smaller than Lumi's head. The small capsule cuts Juno away, which is fine |

Lumi looks small in the full frame on purpose. The small capsule uses only the middle third, where the face becomes 140 px of 462. The full frame is only used for the page background, which is darkened heavily.

## 2. key_hero.png

| | |
|---|---|
| Visor centre | x 0.50, y 0.50 |
| Visor width | 0.065 (about 250 px) |
| Safe area | x 0.388 to 0.612, y 0.347 to 0.653. The whole visor stays inside, with room around it; legs and antenna may leave it |
| Logo area, keep quiet | x 0.03 to 0.34, y 0.40 to 0.95. Steam lays the library logo here (pinned bottom left) |
| Dirty side | left; green side right, both running out to the edges |
| Edges | nothing important in the outer quarter on either side: Steam crops it when the window is resized |

No text of any kind in this one.

## 3. key_tall.png

| | |
|---|---|
| Visor centre | x 0.50, y 0.70 |
| Visor width | 0.34 |
| All of Lumi | x 0.21 to 0.79, y 0.49 to 0.95 |
| Logo area, keep quiet | x 0.10 to 0.90, y 0.05 to 0.50: evening sky or far haze, darker than Lumi |
| Horizon | y 0.50 to 0.56, so the head stands against the far city |
| Dirty side | in front and left; green side behind Lumi and right |

The vertical capsule cuts off the top fifth, so the logo sits lower there and may cover the tip of the antenna. It never covers the head.

## After rendering

1. Run `python3 tools/trailer/store_art.py --guides --out=/tmp/guides`. It draws the plan over your renders.
2. If Lumi landed somewhere else, type the real visor box into `masters.<name>.face` in `tools/trailer/store_art.json` and move that master's `focus` by the same amount. The checks depend on this box.
3. Run `python3 tools/trailer/store_art.py` and look at `store_board.jpg` and `readability_strip.png` in `/mnt/project-files/trailer/store/`.

It fails if a size is wrong, the logo covers or runs past something it should not (visor, picture edge), the visor is cut, the hero visor leaves the safe area, or the logo contrast is under 4.5:1.

## Steam rules used (Steamworks docs, read 23 December 2026)

| Picture | Size | Format stated in the docs |
|---|---|---|
| Header capsule, library header | 920x430 | none stated |
| Small capsule | 462x174 (Steam makes 184x69 and 120x45) | none stated |
| Main capsule | 1232x706 | none stated |
| Vertical capsule | 748x896 | none stated |
| Page background (optional) | 1438x810 | none stated |
| Library capsule | 600x900 | none stated |
| Library hero | 3840x1240, no text | none stated |
| Library logo | 1280 wide and/or 720 tall, transparent | PNG |
| App icon (the community icon) | 184x184 | JPG |
| Shortcut icon (the client icon) | 256x256 or 512x512 | PNG or ICO; Steam makes the ICO from a PNG |
| Mac shortcut icon | size not stated on the page | ICNS |

Capsules carry the title only: no slogan, quotes or awards.
