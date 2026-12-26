# Waking a base: how to write it

When Lumi wakes a far base, its landmark does something of its own: a light goes round, a horn
clears its throat, a crane lowers a crate of ducks. What it does is data. The code is
`planet/sites/wake/` and is the same for every planet.

**Nothing changes on a planet without a file.** Ochre, Tidewell and Rime get one file each,
`data/wakes/<planet>.json`. Verdance gets none: its landmarks have moments of their own already, and a
test keeps it that way. **Anvil's file has only words** (`line` and `chat`): its 19 landmarks have shows of
their own (`planet/planets/anvil/fun/machines_a.gd` and `machines_b.gd`), and a base with acts, too, would
play two at once. A test keeps that. Words alone move no view. Bellford's street moments (`data/street_wakes.json`) are something else and stay.

## The file

One block for each far base, by the base's `id` in `data/planets/<planet>/planet.json`. These two are examples:

```json
{
  "_doc": "What each base does when it wakes (docs/WAKES.md).",
  "lantern_lake": {
    "line": "The {landmark} is lit again. {base} can see the shore.",
    "acts": [{"do": "beam", "when": 0.6, "turns": 1}],
    "chat": [{"juno": "They left it on for whoever came last. That was us."}]
  },
  "melt_works": {
    "line": "The {landmark} clears its throat. {base} is awake.",
    "acts": [{"do": "horn", "when": 0.8, "coughs": 1}, {"do": "birds", "when": 5.0, "count": 6}],
    "look": {"side": 25, "hold": 6.0}
  }
}
```

| Key | What it is |
|---|---|
| `line` | The sentence on the message bar. `{landmark}` and `{base}` are filled in. Left out: "X is awake. Y keeps cleaning after you leave." |
| `acts` | One or two acts, each with `"do"` and `"when"` (seconds after the wake). The other keys are the act's own options, below. An act lasts 6 to 9 seconds, `birds` up to 12: start the second when the first has had its best moment |
| `chat` | What Juno (or Lumi) says about it afterwards, once the bar is quiet. As in `data/banter.json`. Not said if small talk is switched off, so nothing the player needs belongs here |
| `sound` | `{"name", "pitch", "db"}`: a sound from the landmark at the start. An act brings its own sounds, so mostly left out |
| `sting_s` | Seconds until the music's short stinger. 0 if left out. Only together with `sound`: about 1.5, so that the landmark's own voice comes first |
| `look` | Left out: the view drifts to the landmark and back. `false`: it stays with Lumi. Or any of `back`, `up` (metres), `side` (degrees), `aim` (0 foot to 1 top), `hold` (seconds) |

A key you leave out comes from `data/wakes/_kinds.json`, by the kind of landmark. That file is empty now.
A planet's own act gives `"script": "res://..."` in place of `"do"`.

The rules a test checks: every far base has a block, two bases after one another on the route do not do
the same, no more than three acts, no unknown keys; Anvil has no acts.

## The acts and where they do not suit

"Stays" means something is left standing there for good, also after a load.

| Act | What one sees | Stays | Do not use it on |
|---|---|---|---|
| `beam` | A light goes slowly round. A lighthouse uses its own lamp | a searchlight | Wheels (Ochre's Fallen Wheel): nothing up there stands still |
| `bell` | A bell on a post rings three times; rings run over the ground | the bell | Suits all. Best on small bases and rafts |
| `birds` | The planet's own birds come, circle and sit down on it | the birds | Very low landmarks (buses): there is no roof to sit on |
| `bunting` | Patched flags run from the top to the roofs round it | the lines | Bases with nothing round the landmark; it then puts up poles |
| `carousel` | Rows of light bulbs come on, round a wheel or down from the top | the bulbs | Masts and thin towers: the lines have nothing to hang from |
| `crate` | A crane lowers a crate and something funny is in it | the crate | Low landmarks. On Ochre it always uses a small arm of its own, never the base's crane: `jib` and `spot` do nothing there |
| `horn` | Two coughs of soot, a toot with a ring of steam, and something far away answers | a small horn; a smokestack toots itself and gets none | Radio masts: the little pipe is lost on them. Best on stacks |
| `lamps` | Lamps and windows come on one after another, one of them late | lanterns, where the base has few lamps of its own | Give it `"when": 0`. Weak by day |
| `radio` | Old loudspeakers find a station: one line, then a tune | the horns | Next to another act with sound. Best on masts |
| `robots` | The crew stops, looks up and answers one by one | nothing | Alone. With no robot near, nothing happens at all |
| `spray` | Rust, a boot, then clear water | the spout | Tidewell 3 (Ore Barge, no room for it) and dry places where water would be odd. Best on water towers and wind pumps |
| `sprout` | Small green things come up round its foot, one in an old boot | the plants | Bare metal decks. Planting is the robots' work: let the sentence say so |
| `wagon` | An old vehicle starts, and rubber ducks slide out | the ducks | Everything but Rime's two snowcats. They are part of their base's model, so it needs `stands` or nothing happens. Snowcat Depot: `"stands": [16.5, 1.58, 4.5], "yaw": 180`. Ice Road Halt, not tried: `"stands": [15, 2.56, -16.4], "yaw": 90` |

The options of each act are in the comment at the top of `planet/sites/wake/act_<do>.gd`.

## What always holds

- The wake counts before the moment starts. A quit in the middle loses nothing and it never plays twice.
- The player is never held. Any key, step or look brings the view home; with Reduced motion it does not move.
- It ends when Lumi flies off, a film begins or the base is built anew. What stays is then simply there.
- It begins when the base stands. If it still goes up a piece at a time (Ochre, Tidewell), the sound comes at
  once and the moment as soon as it is whole.
- A map or a menu on top gets the view, the acts go on. Other small surprises wait for its end: it is in the
  group `surprise` and answers `surprise_on()`.
- What stays looks for its place with rays each time the base is built. Its place must not depend on where Lumi
  stands or on chance, or it is somewhere else after a load.
- Nothing solid, no shadows, nothing on the rocket's pad. No timer, no reward, nothing to miss.

## Trying it

- `tests/test_wakes_bases.gd` plays every base of your file from the wake to the end and loads it again.
  It prints what stands there, and fails when an act that stays found no place. `tests/test_wakes.gd` checks the file itself.
- In the game (someone with a free screen): the first lines of `tools/wake_preview.gd` say how to fly
  to a base, wake it for nothing and take pictures. `--wake-acts='[{"do": "beam"}]'` tries acts on any base.
- `tools/extract_strings.py` finds the sentences of `data/wakes/` (`line`, `juno`, `lumi`, `says`) by itself. Their six
  translations go into a file of your own in `tools/words/new/` (`docs/LOCALIZATION.md`).
