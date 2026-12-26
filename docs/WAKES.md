# Writing a base wake

When Lumi wakes a far base, its landmark does something of its own: a light goes round, a horn
clears its throat, a crane lowers a crate of ducks. What it does is data. The code is
`planet/sites/wake/` and is the same for every planet.

The shared files in `data/wakes/` give 7 Ochre, 11 Tidewell and 15 Rime bases their acts.
Anvil's 19 entries have only `line` and `chat`. Its own machinery puts on the shows
(`planet/planets/anvil/fun/machines_a.gd` and `machines_b.gd`). Words alone move no camera.
Verdance has no shared wake file. Its landmarks and Bellford's street moments
(`data/street_wakes.json`) work separately.

## The file

Use one block per far base, keyed by its hub `id` from `data/planets/<planet>/planet.json`.
Here are two entries from `data/wakes/rime.json`.

```json
{
  "lantern_lake": {
    "line": "The {landmark} lights the fishing huts again.",
    "acts": [{"do": "beam", "when": 0.4, "round_s": 6.4}],
    "look": {"side": 42, "back": 21, "up": 5.5, "aim": 0.56, "hold": 5.5},
    "chat": [{"juno": "I keep expecting someone to wave from a window."}]
  },
  "snowcat_depot": {
    "line": "The {landmark} starts up on the ramp.",
    "acts": [{"do": "wagon", "when": 0.35, "stands": [16.5, 1.58, 4.5], "yaw": 180, "paint": "#f5b324", "ducks": 6}],
    "look": {"side": 31, "back": 12, "up": 4.2, "aim": 0.12, "hold": 6.8},
    "chat": [{"juno": "I thought it was the door that squeaked."}]
  }
}
```

| Key | What the game reads |
|---|---|
| `line` | The message bar's opening sentence. Only `{landmark}` and `{base}` are filled in. An empty line falls back to “X is awake. Y keeps cleaning after you leave.” |
| `acts` | Use one or two for clarity. The test permits up to three. Give each a `do` name or a `script` resource path. `when` defaults to 0 seconds from the start of the acts. Duration depends on the act. |
| `chat` | Each beat has just `juno` or `lumi`. After a normal finish the game waits 1.5 s before trying the line. It gives up after 40 s or when Lumi leaves. It needs a quiet bar, companion chats and subtitles. Keep essential instructions elsewhere. |
| `sound` | Use `name` for an available sound at the landmark's top. `pitch` defaults to 1 and `db` to 0. Many acts bring their own sounds. |
| `sting_s` | The music stinger normally plays at 0 s. A positive delay lets a valid landmark sound go first. A negative value skips the scheduled stinger. |
| `look` | An act or sound normally invites a view. Use `false` to stay with Lumi, or set `back` and `up` in metres, `side` in degrees, `aim` from 0 (foot) to 1 (top), and `hold` in seconds (default 4). |

`WakeMoment.plan_of` picks a turn from the landmark kind in `data/wakes/_kinds.json`,
falling back to `any`. Today that file supplies only an empty act list. The base's entries
replace whole keys, including `acts`. A planet without a file normally skips this lookup.

`tests/test_wakes.gd` checks the far-base IDs, plan and view keys, chat beats, placeholders
and act scripts. Omit the home base. Outside Anvil, consecutive bases in hub order need
different sequences of act names or script paths. Changing only an option does not count.
Anvil must have no acts, sound or view request.

## The acts and where they do not suit

“Stays” describes the usual result when an act finds room. A script with `STAYS = true`
rebuilds it with `rest()` on return or load. Set `"goes": true` on that act to leave nothing.

| Act | What one sees | Stays | Do not use it on |
|---|---|---|---|
| `beam` | A light goes slowly round. A lighthouse uses its own lamp | a searchlight | Wheels (Ochre's Fallen Wheel): nothing up there stands still |
| `bell` | A bell rings three times by default. Rings cross water or raise dust on land | the bell | Best on small bases and rafts |
| `birds` | Birds take off, circle and settle on the landmark or nearby roofs | the birds | Very low landmarks without perches |
| `bunting` | Patched flags run from the top to the roofs round it | the lines | Bases with nothing round the landmark; it then puts up poles |
| `carousel` | Warm bulbs chase round a wheel or along lines from the crown | the bulbs | Masts and thin towers with little room for lines |
| `crate` | A crane or a short arm lowers a crate and opens it | the crate and contents | Low landmarks. A custom `jib` or `spot` needs the base frame that `_base()` looks up. On Ochre plan for the short arm |
| `horn` | Coughs, a toot and a distant answer by default | a pipe unless the stack itself toots or `bare` is set | Radio masts where the pipe would be lost |
| `lamps` | Lamps and windows light up in sequence. `"late": false` skips the late lamp | extra lanterns when needed | Weak by day. Start at `when` 0 to take charge of the lights early |
| `radio` | Loudspeakers tune in. An empty `says` list skips the line and an empty `tune` string skips the music | the horns | Avoid another loud act alongside it |
| `robots` | The crew stops, looks up and answers one by one | nothing | Alone. With no robot near, nothing happens at all |
| `spray` | Rust, a boot, duck, sock or bottle, then clear water | the spout and the object | Ore Barge has little room. Best on water towers and wind pumps |
| `sprout` | Green shoots come up round the foot, with a plant in a boot by default | the plants | Bare metal decks. Give the robots credit for planting |
| `wagon` | A vehicle starts and rubber ducks slide out | the ducks | Needs a nearby shared `old_bus` landmark or an explicit vehicle position. For Rime's built-in snowcats copy `stands` and `yaw` from `snowcat_depot` or `ice_road` in the live file |

The options of each act are in the comment at the top of `planet/sites/wake/act_<do>.gd`.

## What always holds

- `HubPurpose.wake` records the wake and its rewards before asking for a show. Leaving or
  loading skips the performance. The acts add no further payment.
- The show needs Lumi present and visible, with no load, flight or film in progress.
  If the landmark is still being built, the ordinary stinger plays now. The show can start
  once it stands if Lumi is still there. The acts wait three physics steps for the new walls.
- The camera stays with Lumi under Reduced motion, while steering or if no clear view fits.
  After 0.35 s, steering, a new press or more than 60 px of mouse travel can cut the view short.
  The press still works. A screen taking the camera ends the look without cancelling the acts.
- A change of site, rebuild, film or the 40 s safety limit stops the moment. Other surprises
  check `surprise_on()` in the `surprise` group while it plays. The later chat waits separately.
- Choose lasting positions that can be found again without Lumi's position or fresh randomness.
  Leave doors and the rocket pad clear. Add no solid bodies or shadow-casting lights.

## Trying it

- `tests/test_wakes_bases.gd` plays the Ochre, Tidewell and Rime plans and rebuilds each
  test base. It checks what stays, allowing a bare horn or lamps where the landmark supplies
  its own. Anvil's words are checked in `tests/test_wakes.gd`.
- In the game (someone with a free screen): the first lines of `tools/wake_preview.gd` say how to fly
  to a base, wake it for nothing and take pictures. `--wake-acts='[{"do": "beam"}]'` overrides the acts at a far base.
- `tools/extract_strings.py` finds the sentences of `data/wakes/` (`line`, `juno`, `lumi`, `says`) by itself. Their six
  translations go into a file of your own in `tools/words/new/` (`docs/LOCALIZATION.md`).
