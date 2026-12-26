# First orbit and the immediate return

This check follows the earned Verdance route through the first trip to Ochre
and straight back. It covers the 15% departure rule, shared Parts, the
rocket controls and the permanent Codex entry. Use the [return route](round_trip.md)
for later visits, interrupted flights and the trip to Tidewell.

At the first launch, fit Mk V without leaving the system map. With an empty
hold, check for “You can fly straight back to Verdance.” above Launch.
Repeat while carrying a load. The cargo warning takes that space. Use the
read-only map and a later flight to confirm the regular status still fits.

## Check a landing yard quickly

For a ground check, start a fresh campaign planet by ID. The following
command opens Ochre with its local objectives and starter kit. Substitute
`tidewell` to check the next world.

```sh
godot --path . -- --fresh --orbit --no-steam --no-intro --planet-start=ochre
```

With no save directory specified, the run stays in memory. The
`--planet-start` hook sets the campaign world, while `--orbit-planet` alone
can show a different globe with Verdance still active in the campaign.
Use the earned flight below to check arrival timing, the first-orbit
receipt, carried resources and the free return to the original crew.

## Reproduce

Use Godot 4.7.2 from the imported project root. Follow the [earned route
checks](../archive/PACING_2026-12-13.md#earned-route-checks) through the Stack Works wake and
keep the same `opening_save` value. Stop before the drive walk. For a shorter
replay, set `FIRST_ORBIT_PROFILE` to a complete profile directory copied at
the `[earned-drive] checkpoint funded` or `mk_v` line. It must contain the
original `profile.save` and `slot_0.save` from before anyone visited Ochre.

Run the following in a Linux shell. Each run uses a new copy at normal speed.

```sh
(
  set -eu
  data=${XDG_DATA_HOME:-$HOME/.local/share}
  source_dir=${FIRST_ORBIT_PROFILE:-"$data/godot/app_userdata/Greenfall/saves_${opening_save}_round/p1"}
  test -f "$source_dir/profile.save"
  test -f "$source_dir/slot_0.save"
  work=$(mktemp -d)
  export XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
  dest="$XDG_DATA_HOME/godot/app_userdata/Greenfall/saves_first_orbit_round/p1"
  mkdir -p "$dest" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  cp -R "$source_dir/." "$dest/"
  printf 'Test profile %s\n' "$dest"
  godot --headless --path . --audio-driver Dummy -- --orbit --no-steam --no-intro \
    --save-dir=first_orbit --walk-opening --walk-opening-full --walk-opening-drive=first
)
```

Require exit 0, `[walk-opening] PASS` and a log free of script errors. The
plain `--walk-opening-drive` still supports saves that have already visited
Ochre. The `=first` check rejects those saves so a replay cannot pass for
the first launch.

## What to check

1. Continue on Verdance without a stamp. The walker earns any missing
   progress, presses E at the rocket, chooses **Other planets** and buys
   Mk V through the map if needed.
2. The repaired engines fire on ascent. Only the Ochre loader shows
   **First orbit** on the first trip. Check the wing pods, guidance dish,
   paint and trim against the ship that left Verdance. The ship banks
   toward the destination as the bar advances. During a hold the bar and
   horizontal position stay put. Reduced motion holds the camera level
   and the exhaust steady.
3. The landing restores input, the camera and the rocket at the start pad.
   The first arrival recalls the tune that played when the towns woke.
   With the score off or a CD resuming, listen for one arrival chime.
   The bench is usable and the first crew is present. Compare the Parts
   balance with the saved departure total plus the arrival kit.
4. Verdance is selectable immediately. Return without doing any task on
   Ochre. Check both landings for one Codex entry and no temporary flight
   flags. The profile has a single first-orbit record.

## Repeat the trip from a saved return

1. Keep the profile from the first return. At Verdance's rocket, open
   the list and press **Up** once from the first available **Fly** button.
   **Other planets** should take focus. **Down** returns to that first
   flight. **Back** dismisses the list without moving Lumi.
2. With only Verdance and Ochre charted and the drive installed, choose
   **Other planets**. Check that Ochre is selected. On a controller, **A**
   zooms first and **B** zooms back out. A second **B** closes the map.
   Reopen it and confirm the flight.
3. At Old Haul Depot, check the free route back before clearing a hex.
   Quit and Continue on Ochre. Check that the local objective and crew
   survived. Open **Other planets** again. Verdance should show its
   current restoration and the limit its crew can reach.
4. Return to Verdance. Check the same survey target and crew, with no
   duplicate departure record or report for the previous shift. An
   explicitly selected planet should stay selected when the map is
   reopened at the same pad. The first **A** still zooms.

At 1× on a private copy of run 218's returned profile, all 107 checks
passed. One Up press reached **Other planets** above nine local choices
on Verdance and one on Ochre. Continue kept the three-hex job at 0/3.
The return trip kept all 16 Verdance workers and the 16% survey, with
1,336 of 8,726 hexes clean. Neither trip replayed the first-orbit mark
or the previous shift report. This was a headless keyboard run at
1280 × 720. `test_rocket_picker_input.gd` covers controller input.

## Check the handoff from the ship to Lumi

Try a first step when the gear touches down on Ochre. Repeat after the
hatch starts opening. For the return to Verdance, hold forward through
the descent and let go just as the ship lands. Lumi should respond on
the ground at once. The view should follow him without a cut back to
the empty cockpit. Try a single zoom while the view settles. The chosen
zoom should stick. First person should look out from Lumi's eyes at once.
Watching with no input still shows him climbing out.

The headless check used the paid Mk V from run 218 at 15.14% and the
two saved arrival positions from the normal-speed run 07. It ran the
flight and follow camera on flat pads at the corresponding globe radii.
It excludes scenery, loading time and rendering. Both launches took
5.45 game seconds, both approaches 4.23 seconds. The five workshop
fittings stayed on the ship in both directions.

The table gives the largest camera movement in a single frame from
touchdown through the next 1.1 seconds at 60 Hz. The pilot's body stayed
still in these comparisons to isolate camera movement. The late inputs
began when `HubHop.progress` reached 0.99, about 80 ms before contact.

| Input | Ochre before → after | Verdance before → after |
|---|---|---|
| Late forward press or scoop | 5.76 → 0.33 m | 5.76 → 0.33 m |
| Late forward press at close zoom | 9.11 → 0.54 m | 9.12 → 0.54 m |
| Late release | 6.08 → 0.46 m | 6.08 → 0.46 m |
| Start walking 0.1 seconds after touchdown | 5.01 → 0.37 m | 5.01 → 0.37 m |

With movement enabled and the parked ship solid, Lumi covered 4.68 m
on Ochre and 4.32 m on Verdance in those first 1.1 seconds. Both
landings left him free to walk immediately. During the same walk, one
zoom input kept the requested camera distance on both worlds. The
largest single-frame shift of the point the camera follows fell from
1.51 m to 0.23 m.

Repeat the automated
checks with `test_orbit_handoff.gd`, `test_far_yard.gd` and
`test_shuttle_delivery.gd`. The last suite also covers a skip just as
the damaged rocket lands at Gantry Works.

## Observed on 12 December 2026

The command above passed 37 checks on a copy of the Mk V checkpoint from
run 218. All 859 Ochre loading frames carried the stamp. All 730 return
frames omitted it. Ochre had four robots, 5,830 Parts including 400 from
the kit, and 0 of 5,499 hexes clean. E reopened the rocket immediately.
Verdance went from 1,321 to 1,323 of 8,726 eligible hexes and kept all 16
robots, their assignments, five outlying Bot Bays and the drive. Each slot
had one Codex entry and the campaign had one receipt.

In a separate normal-speed replay the first objective read **Clean 3 hexes
on Ochre** at 0/3. Walking to the bench and pressing E opened it immediately.
The two headless runs took 16.7–27.5 seconds to load Ochre and 23.6–24.3
seconds to load Verdance under CPU contention. In the bench replay the ship
became visible 123 ms and 847 ms after the respective loaders cleared.
Verdance displayed the destination during the longer wait for safe ground.
Frame checks verify timing and visibility state. Review the ship and first-orbit heading
in a rendered pass.

## Integration check on December 11

[First orbit art at 1280 × 720](../progress/first_orbit_ochre.png) is an OpenGL capture with the real loader held in transit to check the layout. The replay above ran headless.

The final block of Verdance has a separate record. The profile test finishes just short, supplies the last fraction with all four tools, loads the result before the celebration, and keeps it pending through the flight and town title. It checks the restoration title once after touchdown and a second Continue without repeating it. This case uses a staged final fraction. A human full restoration still needs a playthrough.


## Fitted shuttle on December 12

[First flight to Ochre](../progress/ochre_shuttle.png) shows the Mk V
from the earned campaign profile at half progress. The five fittings
came from the Verdance towns. The arrival label and the model are
captured together before the arriving scene consumes the flight flags.
The atmospheric color follows the destination. Travel progress does
not paint the dunes green.

The OpenGL transition check used the real loader and a lightweight
destination scene. It staged a Midnight Mk VII with Chrome trim and Cyan
glow on a repeat trip, then switched scenes again without a flight flag.
Nine frames cover departure, both fades, the bank, the approach,
release and a normal loading bar. The ship stayed inside its 1024 × 640
viewport with at least 89 pixels of margin at every sampled angle.
Both loads emitted one completion each. The camera, input guard and
temporary viewport were released before ordinary loading resumed.
This isolates the transition. The full campaign timings above predate
the new artwork.
