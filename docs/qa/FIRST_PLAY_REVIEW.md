# First play on Verdance: end-to-end review (8 Dec 2026, branch `game/first-play`)

What a new player meets from the title to the first robots, played and looked at. Fixed here: the three
items under "Fixed". Everything under "For other tracks" is a finding with its evidence, not changed here.

## How it was checked
- `--walk-opening` (real keys and clicks, save and Continue in every step): 164 checks, exit 0.
- `--autoplay --time-scale=8 --clarity-log`, 33 game minutes: 124 card changes, 9 toasts shown (48 cut),
  15 WREN lines, longest stretch with an empty card 0 s.
- `--walk-map`: passes, with the two new checks below.
- Rendered and looked at (software GL, 960x540, Low; says nothing about the Mac, Metal or 60 fps): title,
  the film's hand-off frame, the pad at start, the bench with its marker, the workbench screen, the junk
  field, scooping with a full chest, the map, night at the yard, the first Scoopies.
- Note for renders here: the loading screen needs about 100 s and then fades at under 1 fps. A shot at
  110 s shows a half-faded loader (a ghost title, a ring). Use `DELAY=150`.

## Fixed (each with a check that fails on the old code)
1. **The map said how to turn and zoom twice.** First open: "Drag to turn the planet. Scroll to zoom." and
   under it "Drag to spin · Wheel to zoom". The small key line now keeps only close and Find Lumi while the
   first-time line is up (`GlobeView._sync_hint`). Check: `--walk-map`. Board:
   `docs/qa/first_play_map_before_after.jpg`.
2. **The globe named a base the list hides.** "Garden Row" stood under the next base's sprout from the first
   second while the list shows that base as a locked "?". Named now only once found, or once there is a
   rocket whose list names it (`OrbitLayers.hub_named`). Checks: `--walk-map`, `tests/test_v10ui.gd`.
3. **The chest meter read "13.0 / 12".** Whole units like every other HUD number, rounded down
   (`Hotbar.chest_text`). Check: `tests/test_v10ui.gd`.

## For other tracks (worst first)
1. **A lamp post can cover Lumi** (camera, art town). Standing in the junk field 18 to 24 m south of the pad
   and looking north, a street lamp close to the camera fills the middle of the screen
   (`--orbit-spawn=6,18`, also `4,20`). The camera looks past thin posts on purpose
   (`SphereCam._thin_block`), so nothing pulls it in. A studio fix is a near-camera fade on street kit
   materials (distance fade, pixel dither, about 0.5 to 2.5 m) so a post between the camera and Lumi thins out.
2. **Four markers on the first target** (guidance). At the hand-off the bench carries white ground rings, a
   gold light column, a round badge and its own sign, and two hex outlines glow cyan on the pad's edge though
   the step is the bench. By day the rings blow out to white. One marker would read calmer.
3. **Workbench screen** (screens). The world shows through the tabs (the town sign reads through "Upgrades"
   and "Build"). The row says a price, the line says "You can buy this now!", the button says "Install
   level 1": three words for one act. Level dots show on some rows and not on others (Scoop Size four,
   Baler one, Lift two, the rest none). Parts and seeds stand at 0 in the header before the player has met them.
4. **Pad glow at night** (light). The whole pad edge and its surface glow teal at night; with the cyan hex
   outline and the marker rings the yard is mostly glowing cyan, which the direction lists as a tell.
5. **The billboard** (art town). The flower billboard is the most saturated thing in every frame of the
   start yard and pulls the eye from the bench and the junk.
6. **One thing, three names** (text). The card says "the Settlers' old bench", WREN says "the old
   workbench", the prompt says "Open the workbench", the next card says "at the bench".
7. **Hotbar** (screens). A green "1" floats over a thin empty bar with no label; both thin bars nearly
   vanish on the pale pad by day. The plant and water slots show locked from the first second.
8. **A burst at the signal tower** (guidance, already on the guidance track's list). Game minute 5.9 to 6.4:
   one reward line, two toasts, five WREN lines, a card change and a hint within 30 s.
