# The story of the whole game (the arc)

Owner items 70–72: a real story, simple enough for a child, that starts on Verdance and spills into
the other planets, "where ultimately we get enough fuel and power to make it back home".
Verdance's own steps are in docs/STORY_VERDANCE.md. The text and numbers below live in
`data/story_arc.json` (how to change them: docs/ADJUSTING.md, "Story arc"). The test
`tests/test_story_arc.gd` checks that the numbers add up.

> For current travel and ending requirements see [Playable campaign](#playable-campaign--11-december-2026). The 15% chart and full-system homecoming gates in data/homeward.json supersede earlier outlines.

## Why Lumi can't go home yet

Lumi lives on the **Cradle**, the big ship where **the Settlers** are asleep. A meteor storm broke
the Cradle open. Lumi fell to Verdance in a little pod. The same storm cracked the Cradle's fuel
tanks, and three hundred years in the dark used up most of its power.

So the Cradle can't come home, and Lumi can't fly back up to it. Home needs two things:

- **FUEL**, so the Cradle can fly home.
- **POWER**, so it can wake the Settlers.

Home needs **10 fuel and 10 power**. Each planet Lumi wakes gives some. The game shows it the same
way everywhere: **Home: fuel 2/10, power 2/10**.

## The five planets, then home

A planet gives its fuel and power when its way onward opens (on Verdance, 15% clean). That
moment is the planet's **exit beat**: WREN says how far home is, the question the planet leaves
open, and why the next planet is the one to go to. She says it once.

| # | Planet | Fuel | Power | Why that planet | Where it comes from |
|---|---|---|---|---|---|
| 1 | **Verdance**, the Settlers' home, a world of towns and gardens | 2 | 2 | Lumi's pod fell here | the fuel tanks at Stack Works, the big power cell at the Fairground |
| 2 | **Ochre**, desert and open pits | 1 | 3 | Two suns and steady wind: the best place for **power** | old sun mirrors and wind pumps; one haul truck's tank |
| 3 | **Tidewell**, islands and sea | 3 | 1 | Sea water can be made into **fuel** | the harbour's fuel works; the tide pumps |
| 4 | **Rime**, a frozen moon | 3 | 1 | Ice is frozen **fuel**, and there is lots of it | the ice; the warm springs under the lakes |
| 5 | **Anvil**, rust and foundries, the miners' head office | 1 | 3 | The big old reactor: the last **power** | the foundry reactor, switched back on; its last tank |
| | **All five** | **10** | **10** | exactly what home needs | |

The numbers take turns (power world, fuel world, fuel world, power world) so every planet matters,
and no four planets are ever enough.

## One question per planet

Each planet leaves one question open. The next planet answers it.

| Planet | The question it leaves | Answered on | The answer |
|---|---|---|---|
| Verdance | The star chart shows four more buried worlds. Who buried them all? | Ochre | Miners dug Ochre first. When digging stopped paying, they left everything where it fell. |
| Ochre | A radio on Tidewell is still calling for help. Is anyone there? | Tidewell | The people left long ago, but they planted mangroves and asked someone to look after them. They are still alive. |
| Tidewell | The dredger logs say the miners sold the heat of Rime. How do you sell heat? | Rime | The miners drilled out the moon's warm heart and sold it. So the lakes froze. |
| Rime | Every mine memo is signed by a head office. Where is it? | Anvil | On Anvil. Nobody works there now: only one old counting robot, still counting. |
| Anvil | Will the Settlers wake up, and will they like their green home? | the Cradle | Yes. They wake up, look out of the windows, and see green. |

## No villain

Owner item 105 ("remove this whole ledger thing it makes no sense"): the Ledger is gone, with its
coupons, drones, jammers, relay and audit. The worlds were dug out by miners long ago and left under
their trash; the old memos Lumi finds are theirs ("Mine Office"). Nobody works against Lumi. What
drives the story is the count: fuel and power, planet by planet, until the ark can come home. On
Anvil the old foundry reactor is switched back on: that is Anvil's 3 power.

## Earlier ending concept, superseded by the playable campaign below

Fuel 10/10 and power 10/10 is all home needs. WREN says so at the last planet: "Fuel and power are
full. Back to Verdance: build the Homeward rocket and fly home." Lumi builds the big **Mk VII
Homeward** rocket on Verdance (`data/homeward.json` drive tier 7, `requires_home`), plants the last
seed and flies up to the Cradle with the fuel and power on board. The Cradle fills its tanks and
comes down to Verdance. The Settlers wake up (story/homecoming.gd, story/bloom_finale.gd).

**Every world at 100% is an extra, never a must** (owner item 58). Cleaning a planet all the way
still gives what it always gave: the planet's relic and an Heirloom pick, its "restored" note, and,
with all five, WREN's "every world alive" line. It also gives the better ending: in the Homecoming,
the five worlds glow fully green and the Cradle reads "FIVE WORLDS. FIVE ALIVE." Without it, the
worlds are only partly green and WREN says "Five worlds awake. Not all green yet, but robots are
planting on every one."

## Verdance's ending, in the game

When the sixth station wakes, WREN says, once:

1. "Six stations awake, Lumi. Their robots can look after Verdance now."
2. "To go home we need 10 fuel and 10 power. We have 2 fuel and 2 power."
3. "The star map shows four more worlds. Every one is buried in trash. Why?"
4. "Ochre is next. Its sun and wind can fill up our power."

The screen shows **Home: fuel 2/10, power 2/10**. The system map shows the same meters, two bars,
and for each planet what it gives ("Gives fuel 1 and power 3") and why to go there. When the
Orbital drive is built, WREN adds that the rocket can leave now and Verdance's robots carry on
without Lumi (docs/STORY_VERDANCE.md, D).

## What is built and what is only planned

- **Built**: the two meters, Verdance's exit beat, the map's meters and planet lines, WREN's
  arrival lines on the first rocket landing on each planet (on Verdance: the first return), and the
  Mk VII gate (full fuel and power; older saves with every planet at 100% count as full).
- **Planned** (the text is in the data, read the same way): Ochre, Tidewell, Rime and Anvil. A
  planet builder only has to build the planet. Until a planet names its own way onward in
  `data/homeward.json` (`planets[k].leave`), its exit beat comes when it is half restored
  (`chart_at`).
- Dev planets (`"dev": true` in data/planets.json, such as `testworld`) need no story block.
- The story notes `from` and `answers` are for the people who build each planet. They are
  not shown in the game yet.

## Playable campaign · 11 December 2026

Use this section for new dialogue. The earlier notes preserve previous versions of the ending.

**Verdance.** At Old Town’s Landing Yard, the first signal tower lets WREN test Lumi’s crashed pod.
The lift coil has cracked. Lumi walks to Garden Row, wakes the Windpump for a replacement and
builds a rocket on the pad. On the first flight to an unvisited Gantry Works after that repair,
the coil holds but the hull overheats. The Gantry Crane supplies hull plates. The Signal Mast at
Signal Heights yields a star chart showing four more worlds. The Fairground’s Big Wheel supplies
a power cell and Stack Works supplies fuel.

**Where to write.** Keep landmark rewards and base order in `data/planets.json`. Write the local
objectives in the files below and WREN’s interplanetary messages in `data/story_arc.json`.

| World | Route files |
|---|---|
| Verdance | `data/objectives.json` and `data/goals.json` |
| Ochre | `data/planets/ochre/route.json` |
| Tidewell | `data/planets/tidewell/route.json` |
| Rime | `data/planets/rime/route.json` |
| Anvil | `data/planets/anvil/route.json` |

**Travel.** Each of the first four worlds contributes fuel and power and charts the next world
at 15% clean. A player can reach that mark before waking every base. Save references to specific
recoveries for the landmark scenes. Travel also requires the Mk V drive for Ochre and Tidewell
and Mk VI for Rime and Anvil. Anvil contributes at 50%. See `data/homeward.json` for the gates.

**Homecoming.** The Mk VII requires 10 fuel, 10 power and 100% restoration on each of the five
worlds. Build it at Landing Yard on Verdance with no additional cubes or Parts. At the yellow
fence beside the pad, interact once to plant the last seed and again to launch. The rocket
takes the long way home past all five worlds, each seen as it was found and as it is now, and the
Settlers' windows light up on the Cradle. Lumi returns the tray to the seed vault, sets what this
save really found on the sill under the glass, and stands with Juno at the window where the opening
began. Free play resumes after the credits. Quitting during the film leaves it to play again.

## Visions on old TVs, planets 2 to 5

Old TVs at some bases (five on a planet, three on Rime) show that same place as it once was, for about 20 seconds. Nothing
asks for them and nothing waits on them. Verdance's five are in docs/STORY_VERDANCE.md.

| Planet | Base | Vision | What it says |
|---|---|---|---|
| Ochre | Spring Terraces | The river: a herd drinks at sunrise | The desert was a savanna |
| Ochre | Slag Dunes | The first roads: great snails cross the dry river bed, flowers come up on their wet trails | Life went on after the river, and it was not people |
| Ochre | Bench Cut | First shift: lamps wind down the pit before dawn | The miners were proud, not villains |
| Ochre | Mirror Field | Tea by sunlight: B shift hands the first sunbeam from mirror to mirror to the tea boiler | They were kind to each other; Sam's sun line, before it fell apart |
| Ochre | Truck Stop OH-7 | The last convoy leaves, OH-7 keeps its lights on, a small trail leads under the bumper | Who stayed behind (the lizard himself is never shown) |
| Tidewell | Coral Reach | The reef awake: it lights itself at night | What lives under the plastic |
| Tidewell | The Ore Barge | The small turtles walk down to the sea; the moon turns the last one round | Whose beach the sandbar was |
| Tidewell | Bell Moorings | The bell in the fog: a small boat stops, listens, and follows it home with all the others | Why the bell matters |
| Tidewell | Old Ferry Dock | The evening ferry comes home | People lived gently with the sea |
| Tidewell | North Quay | The gardeners plant mangroves, their boat waiting | They left something growing for whoever comes |
| Rime | The Borehole | The warm heart: life in the sea under the ice | What the drill was aimed at |
| Rime | Lantern Lake | The lake that never froze | The moon was warm underneath |
| Rime | Thaw Springs | The first snow | It looked like a gift; it was the heat leaving |
| Anvil | Stillwater Towers | The red meadows | Before the first foundry |
| Anvil | Twin Flues | The first bridge: small shelled builders close the gap between two towers, grain by grain | We were not the first to build here |
| Anvil | Cinder Gate | Hands in the sand: the whole town in the mould before the last pour | The people of Anvil are in the hulls of the ships |
| Anvil | Lantern Court | The night of lanterns | One night the furnaces were banked |
| Anvil | Tallstack | The last light on | Somebody in the basement was never told |
