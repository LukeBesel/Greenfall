# Machine screens: one look (8 Dec 2026)

> **15 Dec 2026, owner: "Use smoky cyan."** The machine screens now wear the HUD's look: smoky navy glass, cyan hairline and selection, the cut corner with its amber trace (`ObjectiveCard.frame`). `ui/machine_kit.gd` keeps its API; its colours and `panel()` point at the HUD. Where this document says painted steel, cream labels or per-machine paint, read the HUD look.

Every screen you open by walking up to a machine and pressing E: workbench, Bot Bay, Bot
Fabricator, Locker, rocket, telescope, radio / CD picker, keepsakes, Glim, Requests, documents.
Code: `ui/machine_kit.gd` (class `MachineKit`). `ui/holo_frame.gd` keeps its function names and
now draws this look, so older screens follow it.

Owner, 8 Dec: "really redo them to make sense and clean and simple in our own un ai looking
designs". Mood board: the waterfront at golden hour with the worn teal workbench on wet concrete
(`/mnt/project-files/style/`). The screens should feel like painted, used hardware from that
world, not holograms.

## Look

- **Panels** are painted steel in shade: warm charcoal `MachineKit.STEEL`, opaque, fine grain,
  a 1 px lit top edge, 4 px corners. No glass, glow, scanlines, corner brackets, status LEDs,
  chamfers, hazard stripes or hologram unfolds.
- **Machine paint**: each machine has its world colour (`MachineKit.PAINT`): workbench weathered
  teal, Bot Bay industrial yellow, Fabricator rust, Locker livery white, rocket livery orange,
  telescope blue-grey enamel, radio walnut, keepsakes brass. It appears once: the slanted stroke
  before the machine's name in the header.
- **Amber** `#ffb342` is the one thing to press next (the main button, an affordable price). Red
  is "can't". Olive is "done / owned". Cyan stays Lumi's and is not used on these screens.
- **Selected** row or tab: a cream label with dark ink. Unselected rows are plain, hover lifts
  them a shade.
- **Type**: Barlow (`UITheme.face`). Names, numbers, buttons: SemiCondensed SemiBold. Body:
  Regular. Small caps eyebrows at 12 px with a little tracking. No monospace.
- **Motion**: open = 0.16 s fade with a 10 px settle; close = 0.1 s fade. Nothing moves or
  blinks once a screen is open, except the Bot Bay's robot picture, which idles slowly
  (`ui/robot_portrait.gd`).

## Layout (the same skeleton everywhere)

1. **Header**: paint stroke, MACHINE NAME, one plain line saying what it is for; the wallet
   (only the currencies this screen uses) and Close on the right.
2. **One level of choice** above the list (tabs or categories, not both stacked when avoidable).
3. **List** on the left: one line per thing, name, small level pips, price or state on the right.
   Locked things say what opens them in plain words, not "? ?".
4. **Detail** on the right for the selected thing: name, one sentence, what changes
   ("Holds 12 → 17"), the cost, and one big amber button with a verb ("Upgrade", "Build").
   When it can't be pressed, the button says why ("Need 40 more cubes").
5. Keys and pad: up/down walks the list, A/E acts, B/Esc closes, LB/RB switch tabs.

Rules: one main button per screen; no text a child would not understand; no number without a
unit or icon; nothing scrolls at 1280x720 that does not have to.

## Checking

`--walk-machines` (headless, `-- --fresh --orbit --no-intro --save-dir=walk_machines`, about 6
minutes) uses every machine with real keys: open, walk the list, buy once, refuse when short,
close with Esc / Tab / B, no leaks, save and reload (`tools/walk_machines.gd`).


`--machine-shots=/abs/dir [--machine-shots-list=workbench,botbay,locker,...]` on a rendered orbit
run saves every machine screen as PNG (`tools/machine_shots.gd`, about 3 minutes); 
`python3 tools/contact_sheet.py DIR SHEET.jpg` tiles them. Named only: `codex`, `system`, `survey`,
`ark`, and the older workbench tab bodies no machine opens in play now (`panel_build`,
`panel_upgrades`, `panel_hub`: BuildPanel, UpgradesPanel with GlimBench, HubPanel) and the outpost
step card (`hub_card`, planet/sites/hub_purpose.gd).
