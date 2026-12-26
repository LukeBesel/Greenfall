# Rime's story chapters with a play of their own

Four chapters of about 20 minutes each for a person, on ice laid near a base. Code:
`planet/planets/rime/tales/`. Each is a kind of play that belongs to ice, cold and aurora, not more
cleaning and not waiting.

| Chapter | Trail | Script | Base | Comes after |
|---|---|---|---|---|
| The last tracks | `tracks` | `tracks.gd` | Lantern Lake (site 3) | `{"hub": 4}` |
| The long night | `light` | `long_night.gd` | Glasshouse Ridge (site 6) | `{"hub": 7}` |
| What a lake sounds like | `lake` | `lake.gd` | Ferry Cut (site 13), Lantern Lake (site 3) | `{"hub": 9}` |
| The midwinter hall | `hall` | `hall.gd` | Lantern Lake (site 3) | `rime_base5` |

## How a chapter is built
- `tales.gd` is Rime's one `planet_trail` node; it hands a card step to the chapter by its `"trail"`.
- `tale.gd` is the base of each chapter: opening, saving (`state`), the ice, things to press E at,
  the marker, flights. Read its comments first. `ice.gd` is the sheet of ice: a flat floor in metres.
- A step in `route.json`: `{"id": "rime_hall_1", "text", "short", "desc", "hint", "type": "stat",
  "key": "rime_hall_1", "target": N, "trail": "hall", "from": 3, "lines": [one WREN line]}`. Ids and
  keys are for ever: never renamed, never used again.
- The marker (`_mark`) says where to be, never a puzzle's answer. `trail_bot` tells the test player.

## Rules for the play
- Nothing is timed, nothing can be lost, a puzzle can always be started again on the spot.
- One key: E (controller: the same action). Otherwise only walking. Prompts go through `usable()`.
- What a thing does is seen before it matters: each new thing comes first on a small, safe board.
- A gentle hint after a while without progress (a soft glow on the next right thing). Never at once.
- Calm effects. No gold rings, no countdown, no flashing, no "3x". Never colour alone: a shape or
  a sound says the same.
- A quit at any moment loads back to the same place. What moves counts as arrived at once in `state`;
  the picture follows.
- Text: English through `tr()`, plain and short. WREN is tired, kind and dry, few contractions, no "!".
  Lumi never speaks; Lumi, Juno and WREN are "he". Card `text` starts with a verb and fits the card
  (about 34 letters; `short` about 22), `desc` under 70 letters, a WREN line under 90.
  A key is never named: write `{interact}`, not E (tests/test_keys_in_text.gd).
  Not used on Rime: station, outpost, cubes, credits, garbage.

## Running it
- Play a chapter to its end without a screen (about 1 to 6 minutes): see `tools/rime_tale_preview.gd`.
- Pictures of an ice in under a minute: `tools/rime_tale_stage.gd`; the chapter names them in `stage_shots()`.
