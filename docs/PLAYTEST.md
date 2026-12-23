# How to play-test Greenfall

## Play the private Verdance build

Builds named `Greenfall-mac-<commit>.zip` or `Greenfall-windows-<commit>.zip` (some in parts): joining, the first start, saves, logs and test options are in [BUILDS.md](BUILDS.md).

Use the ZIP shared with the playtest. The `codex/planet-one` branch does not publish the rolling GitHub release. The updater for that release can replace your private build with an older version.

### On Mac

1. Double-click `Greenfall-Mac-eac1c823.zip` in Finder. Inside the Greenfall folder, drag **Greenfall.app** to Applications. If an older copy is installed, keep both by naming the new copy **Greenfall Playtest.app**.
2. Open the app. It supports Apple silicon and Intel. The app has an ad hoc signature and has not been notarized by Apple. If macOS blocks the first launch and you trust this copy, use **System Settings → Privacy & Security → Open Anyway** after trying to open it.
3. Choose **Play** on first launch or **Continue** to resume. To make a backup, quit first. In Finder, press **Shift-Command-G**, enter `~/Library/Application Support/Godot/app_userdata/Greenfall/` and copy the `saves_round` folder somewhere safe.
4. Move with WASD. Hold **X** to scoop. Walk onto the bin to unload. Once the Baler is installed, press **C** on the check mark. Press **E** to pick up your bale and walk onto the scale to sell it.

**Optional Mac update for the eac1c823 app.** Quit Greenfall. Extract
`Greenfall-Mac-eac1c823-to-87d63ab9.zip` in a writable folder with 2 GB
free. Keep the Data folder beside `Update.command`. Inspect the command
before running it. Double-click it, then select the original app in the
picker. It verifies the app, builds a separate copy and uses macOS
`codesign` to sign and check that copy locally. Finder reveals
`Greenfall 87d63ab9.app` on success. You can keep the original.
The two copies share saves. If signing or approval fails, keep playing
the original. The pack passed scripted Linux release tests. Native Mac
launch, the file picker and local signing still need hardware verification.

This small private update includes the Bot Bay plans, first-sale feedback,
improved driver assignments, Mac control hints, parked car changes and a fix for the Cradle interrupting shuttle flights. Use this update directly on the original app even if you previously applied the 2de891e2 update.
Check [the handoff](archive/HANDOFF.md) for any newer source changes.

**Keyboard navigation.** Use **Q / E** for workbench tabs. With a row selected, use **← / →** for categories like Machines or Fabricator and **↑ / ↓** for rows. The D-pad works the same way. **Return** or controller **A** confirms a purchase. On the built Fabricator, confirm once to focus Start and again to start automatic orders. Esc returns to the list.

**First automated order.** Wake the Gantry Crane and look for the Bot Fabricator under **Workbench → Build → Machines**. The green estimate means you can cover the table, the example Scoopie and your reserve. The table price alone gets you the machine. Go to **Bot Bay → Fabricator → Start building** to begin funding workers from cleanup earnings.

**First flight.** Wake all six main bases, finish the repairs and clean 15% of Verdance. Save 1,200,000 cubes and 300 Parts. Press **E** at the rocket. With the drive ready to buy, **Return** opens **Other planets**. Confirm Ochre to zoom in, then choose **Build the drive**. **Launch** is a separate action. To return immediately, use the rocket on Ochre and choose Verdance.

### On Windows or Linux

Extract the whole `Greenfall-491b38d6.zip` folder. Keep `Greenfall.pck` beside the programs. On Windows open `Greenfall.exe`. On Linux run `chmod +x Greenfall.x86_64 && ./Greenfall.x86_64` in the extracted folder.

## Run the latest branch in Godot

1. Install the [standard build of Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/).
2. To check out the source in a new directory, run
   ```bash
   git clone --branch codex/planet-one --single-branch https://github.com/LukeBesel/Greenfall.git
   ```
3. Open Godot, click **Import**, pick `Greenfall/project.godot`. The first import takes a few minutes because all the textures get processed.
4. Press **F5** (or the ▶ button, top right) to play.

## Controls

| Action | Keyboard / mouse | Controller |
|---|---|---|
| Move | WASD | Left stick |
| Hover boost | Double-tap W and keep it down, or hold Shift | Hold left stick click while moving |
| Look | Mouse | Right stick |
| Scoop junk (tractor beam) | Hold Left mouse / X | Right trigger |
| Jump (hold for the full hop, tap for a small one) | Space | A (when there is nothing to use) |
| Press a bale | Right mouse / C | X |
| Pick up / interact | E | A |
| Zoom | Trackpad pinch or mouse wheel | LB / RB |
| Goals | G | Juno's Goals tab |
| Juno: robots, goals, music, Codex, upgrades, map, scan, lens | J, then the tabs (click or number keys) | Back / Select, then the triggers |
| Upgrades (at the workbench) | E | A |
| Survey hologram (planet map) | Tab | Y, or Juno's Map tab |
| Photo mode | Juno's Photo tab or the pause menu | Pause menu |
| Pause / settings | Esc | Start |

A few old keys still work without being shown anywhere: Q drop, F scan, V lens (`Settings.QUIET`). They give way when the player puts something on them.

### In Command view

Press **J** and choose **Robots** to open Juno’s map. Drag the ground to look around. Cyan means dirty, yellow outlines show the current cleanup goal, and clean ground loses its grid. Zooming out shows more terrain. Upgrade your signal to direct robots farther away.

- **Click** a dirty hex to put it first. **Shift-click** to add or remove one. Shift-drag across several to select or clear them together. The first hex sets which action you take.
- **Click a crew row** to send the closest available robots to selected work, up to your count. Drag the row onto a block for one nearby worker. Haulers collect bales automatically.
- **World** shows how much land still needs cleaning across the planet, including wilderness. The area below it follows Lumi as you travel. Both percentages show what remains. Flight eligibility still uses base regions.
- **Base areas** appears during a percentage goal. Follow the yellow edges. Those dirty hexes advance the goal. A cyan hex without a yellow edge still counts toward the world total.
- **Drag a robot dot** to send that worker. For the nearest available robot, point and press **V** or middle-click. Use **Tab** to change jobs and **− / +** to change how many robots come.
- Press **R** to set or move your waypoint. **Shift+R** clears it. Press **J** to return to Lumi. Follow the displayed keys if you changed your controls.
- **Controller** — Open Juno with Back / Select and turn to Robots with the triggers; the same button or B closes it. Pan with the left stick. Hold A to select or X to erase. Use Y to change jobs and click the right stick to send a robot. D-pad up sets your waypoint. These are Xbox defaults.

On Mac, try panning with WASD and then sliding one finger slowly across the trackpad. The target should move from the center to the pointer. If you assign keyboard shortcuts to Zoom in and Zoom out in Settings, try them with the map open. Close the map with **M** and check that your view of the yard stayed at the same distance.

## Good things to try in a first session

- During the intro, **Space** pauses or resumes and **Esc** skips. Clean your first hex, press a bale, and sell it on the scale.
- Buy an upgrade at the workbench in the shack.
- Hire a Scoopie and a Haul Bug at the Bot Bay, then press **J** and choose **Robots**. Pick the cleaners and drag over hexes to send them there.
- Open the map with **Tab**. Look for the two banks of the Wend and the next yard. Take the service road to Garden Row and hold **Shift** to boost once the road opens up. Your crew keeps selling bales while you travel.
- At the rocket, press **E** to open the flight list. Use the arrow keys to select a stop, then **Return** on Mac or **Enter** on PC to confirm. You can also click **Fly**. On Mac, when Verdance needs the Deep Drill, **Return** opens the planet map. Choose **Bases on this planet** if you want a local flight.
- Wake the Gantry Crane and check the Fabricator price at the workbench. The table and each worker cost money separately. Buy the table, go to **Bot Bay → Fabricator** and start the line. The reserve starts on. Watch the first automatic worker head to its job.
- Settings (Esc, then Settings) covers volume, quality, fullscreen, mouse sensitivity and more.

The older Windows and Linux playtest predates a fix at the Landing Yard water tower. Give the trough between the front legs a wide berth. If Lumi gets stuck there, the [latest branch](#run-the-latest-branch-in-godot) can resume that save with room to move.

## Saves

The game autosaves every minute and when you quit. On the title screen, **Continue** loads it (each profile that has been played has its own button). To start over, open **Profiles** and press **Start over** on that profile (it asks first).
Saves live in Godot's user folder:
- Windows: `%APPDATA%\Godot\app_userdata\Greenfall`
- macOS: `~/Library/Application Support/Godot/app_userdata/Greenfall`
- Linux: `~/.local/share/godot/app_userdata/Greenfall`

## Reporting issues

Note what you were doing and take a screenshot. Then tell Claude, or add it to `docs/archive/ROADMAP.md`.
