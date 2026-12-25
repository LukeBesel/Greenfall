# The story of Verdance (first planet)

Owner items 58, 60, 61, 63 and 64: the player leaves Verdance after 4–5 hours, with about 20% of it
clean and about six of its bases seen, and every single thing they are asked to do has a plain
reason that the game itself says. This page is the reference for that. Text lives in
`data/objectives.json`, `data/goals.json` + `data/story_reasons.json`, `data/wren_lines.json`,
`data/homeward.json` and the story scripts; the test `tests/test_story_reasons.gd` fails when a step
has no reason.

Status key in the tables: **ok** (the game says it), **fixed** (v6story changed the text),
**in game** (the step exists and says it; who built it is named).

## What the opening must earn

- At the window, Lumi is searching for a landing place. Three centuries have passed in orbit. The ship's sleeping families need all five worlds to support life before they wake.
- At the planter, the player learns that Lumi promised the children a garden. The tune he sings to the seedlings belongs to that promise. Let the film show the care he takes with the tray.
- Meteors smash the dome and disable the engines. WREN releases the escape pod to save Lumi and the plants. The crash breaks his lift coil. The tower test proves why he cannot simply fly back.
- The first load lets sunlight reach old seeds. The first green answers the tune he could not finish alone. Junk also yields the parts to reconnect with WREN. Keep this playable and avoid adding extra tutorial pop-ups.
- WREN keeps the light on so Lumi can come home for the children’s first morning. At the first departure WREN explains why four more worlds need gardens. On return the same tray, song and light close the loop.
- Blind playtest after landing and again after the tower. Ask what Lumi was looking for, what broke, who is waiting, and how picking up a can helps. Check the skip path separately. The 15% travel gate is permission to visit another world, not the end of restoration.

## The story in one page

**Verdance** was the Settlers' home: towns, gardens, a blue sky. Long ago, **miners** dug up every
world around the two suns and left their trash behind. When the air went bad,
the Settlers packed the last seeds into a big ship, the ark **Cradle**, and went to sleep on board.
They left their cleanup robots running, in little **cleanup stations** in every town: a workbench,
a trash bin with a recycler, a scale and a landing pad. The plan was to come back and plant when the
world was clean. They called that day the **Greenfall**.

Name: the ark's people are **the Settlers** (one Settler; "Settler tech"). The owner turned down "the
Makers" and "the Gardeners" (2026-11-11). Ids, flags and save keys still say `maker` (`maker_shell`,
`builder_maker`, `maker_fragments`, `maker_badge`) so old saves load; only the shown text changed.

It never came. One by one the cleanup robots ran out of power and paused. Three hundred years went by. The stations fell silent and the trash stayed.

**Lumi** (LM-1) is the Cradle's small seed-keeper robot. He lives in the garden dome on the ark's
back and keeps the last plants alive: every night he looks down for green, finds none, and hums to
a tray of seedlings. **WREN** is the Cradle's mind: she is the ship, and she has looked after Lumi
all that time. One night a meteor storm kills the Cradle's engines and breaks the dome's glass.
WREN tells Lumi to take the tray to a pod, and then lets the pod go herself: she can't keep him
safe up there and, without engines, can't follow. The pod falls all the way down to Verdance.
**Glim**, a little lantern bot, holds on to the outside the whole way. The tray stays in the pod's
cabin (it can be seen through the hatch) until the Homecoming carries it back to the vault. The
tray is the story's heart, not a tool: nothing in play is planted from it. Its one beat in play is
WREN's line as the first robot starts ("Look at your clean hex, Lumi. Grass, coming back all by
itself. The old seeds were only sleeping."): the green Lumi saved in the tray was never the last.

Lumi wakes next to one of the old cleanup stations, with his battery at 4%. His **Bloom Core** runs
on green light, the light living plants give off, and nothing green is left.

So the plan, in the order the game teaches it:

1. **Trash becomes cubes.** The station's bin still works: its recycler turns trash into **cubes**,
   small clean building blocks. The workbench builds everything out of cubes. A small thing takes a
   few; a big machine takes a great many, and a rocket takes a mountain. That is why prices climb.
   Trash pressed into a tight **bale** recycles with nothing wasted, so a bale gives far more cubes.
2. **A tower, so WREN can talk.** Her signal can't reach a dead station. The first thing built from
   cubes is the signal tower.
3. **Clean ground turns green by itself.** The old seeds never died: they slept under the trash.
   Wherever Lumi (or a robot) cleans, grass comes back by itself, then flowers and bushes, then the
   animals, and faster where the land round it is clean too. Nobody plants or waters anything
   (owner, 26 Nov: "forget about the whole planting thing"). The green gives green light, which fills
   Lumi's Bloom Core (so he keeps going), and it is the sign the Cradle looks for from space: the ark
   will not come down to a dead world.
4. **Robots, because a planet is big.** One small robot can't clean a world. The station can build
   helpers again once it has power, and a bigger station powers more of them. Robots also keep
   working when Lumi is somewhere else.
5. **Six stations.** Lumi's little rocket can hop from town to town, but it can't leave the planet.
   When the Settlers left they used every big rocket they had. What is left of the last launch kit sits
   in the landmarks of six old stations: the Settlers' seed store at **Garden Row** (the storm broke the
   Cradle's vault: these seeds are for the Settlers when they come home), hull plates at **Gantry Works**,
   the star chart at **Signal Heights**, a power cell at the **Fairground**, fuel at **Stack
   Works**. At each station Lumi cleans a little, wakes the landmark, takes its piece for the rocket,
   and leaves a crew of robots there to carry on.
6. **Why fly on with Verdance only one fifth clean.** The star chart at Signal Heights shows the
   truth: **five** worlds are buried in trash, not one. The Cradle's rule (the Settlers' charter) is
   "wake us when the worlds can feed us", and one green town is not enough. Two more things make
   leaving the right call. First, some of Verdance can't be cleaned with what is here: the tools for
   its buried, flooded and frozen parts were left on the other worlds (the Deep Drill is on Ochre).
   Second, Verdance is no longer alone: six stations are awake, and their robots keep cleaning while
   Lumi is away, and the clean ground keeps greening. Lumi goes on to wake the next world and comes back with better
   tools. When every world is green, the Cradle comes home.

**There is no villain** (owner item 105: the Ledger, its coupons, drones, jammers and relay were
removed). The worlds were mined out and left; nobody is against Lumi. The story is the count: gather
fuel and power across the planets to get the ark home.

**Memory shards** are things the Settlers left behind (a shop sign, a child's drawing, a voicemail).
They are how the player learns what happened: found when the hex that holds them is cleaned.

## Every step, in order

"Card" = the objective card's title and its reason line. "WREN" = her one line as the step starts
(only after the first signal tower). Minutes are from a bot run (`--autoplay --clarity-log`).

### A. The crash and the first minutes (WREN silent after her crash message)

| # | What the player does | In-world reason | Where the game says it | Problem / status |
|---|---|---|---|---|
| 0 | Watches the opening film | The people sleep on the Cradle until Verdance is green again; Lumi keeps the last plants; a storm breaks the ship and WREN lets his pod go to save him | story/intro.gd (`Intro.lines()`, WREN's eight lines) | **rewritten** (v11film, owner 20 Nov): one voice, no narrator, every line shown by a picture |
| 1 | Hears WREN's crash message | She can hardly reach him; fix the old workbench, pick up trash, find parts, build a signal tower so they can talk again | objectives.json `brief` | **rewritten** (v11film): it starts with the game's first job (the bench) and ends on why (to talk again); what the bin and cubes are is said by the first card |
| 2 | Fixes the workbench | It is the Settlers' bench, dead for 300 years; everything is built on it | checklist (story/tutorial.gd) | **fixed**: the step now says whose bench it is |
| 3 | Picks up trash, empties the chest in the bin | The bin's recycler turns trash into cubes | checklist + card `dump3` | **fixed**: nobody said why a bin pays cubes |
| 4 | Buys a bigger chest | Carry more: fewer walks to the bin | card `compartment` | ok. **fixed**: the reason was hidden while saving up. v13goals: "Buy Scoop Size" is no card of its own any more (the bench's second upgrade card in a row); the bench still sells it |
| 5 | Saves up for the Baler | A tight bale recycles with nothing wasted: more cubes | card `baler` | **fixed**: "bales sell for more" had no why |
| 6 | Recycles 3 bales | Enough cubes to build the tower | card `power` | **fixed**: WREN said "three of them and the base wakes up", then nothing woke up |
| 7 | Builds the signal tower | WREN's signal can't reach a dead station | card `tower` | ok |

### B. WREN is back: the plan

| # | What the player does | In-world reason | Where the game says it | Problem / status |
|---|---|---|---|---|
| 8 | Hears WREN's briefing (two lines) | Who she is; clean ground turns green by itself; the green fills the Bloom Core and is the sign the Cradle looks for | objectives.json `wren_brief` | **fixed** (v13goals): two lines, not three (the tower beat was a burst), and no "plants make green light": nothing is planted |
| 9 | Repairs Glim | He held on to the pod; he lights the night and spots missed trash | card `glim` + WREN | **fixed** (card gave only where to click) |
| 10 | Cleans the glowing hex, then 3 in all with the robot | Clean ground greens by itself; three clean hexes round the station give robots room to start | cards `hex`, `hex3` | **fixed** (v13goals): "Clean 2 hexes" is gone (the same action as "Clean 3 hexes" right after it) |
| 11 | Adds a Bot Bay to the bench | A planet is too big for one small robot | card `bench2` + WREN | **fixed** (card gave only where to click) |
| 12 | Builds the first robot; it starts cleaning by itself | Robots clean on their own and keep going when Lumi is busy. Nothing asks the player to paint a zone (owner item 79) | cards `robot`, `hex3` ("Your robot cleans on its own.") | **fixed** |
| 13 | Sees the first clean hex green over by itself | The old seeds slept under the trash; WREN says so as the robot starts ("Grass, coming back all by itself. The old seeds were only sleeping.") | WREN at `hex3` | **new** (v13goals, owner 26 Nov): replaces the seed tin, the greenhouse, planting and watering the first seed (story/first_seed.gd is no longer built) |
| 14 | (removed, owner item 105: the Ledger and its drones are gone) | | | |
| 15 | Cleans 10 hexes with the robots | The more is clean, the faster it greens | card `hex10` | **fixed** (v13goals; was "room to plant") |
| 16 | Rebuilds the base to level 2 | A bigger station makes more power: more robots can run | card `base2` | **fixed** ("the base can grow now" said nothing about why) |
| 17 | Builds a Haul Bug | Robot bales pile up in the streets; a Haul Bug carries them to the scale | research.json `haul_rig` + card `haul` | ok |
| 18 | Boosts the signal tower | A stronger tower lets WREN see further: she can find plans and the next station | card `tower2` | **fixed** ("WREN will sound clearer" is nice but not a reason) |
| 19 | Finishes a research project | The bench studies what Lumi digs up and learns to build it | card `research1` | ok |
| 20 | Cleans 20 hexes | Green light for the core | card `hex20` | **fixed** |
| 21 | Rebuilds the base to level 3 | A stronger base runs bigger machines | card `base3` | **fixed**: "the Cradle is watching" and "opens the Request Board" were not reasons |

### C. Six stations (v6hubs builds the steps, v6pace times them)

One reason carries the whole chain: **the rocket can hop, but it can't leave the planet; each
station kept one piece of the last launch kit, and each one woken keeps cleaning without Lumi.**

| # | Station (landmark) | What the player does | In-world reason for going | What it gives | Status |
|---|---|---|---|---|---|
| 1 | Landing Yard (water tower) | everything in A and B | Lumi fell here | a home, the first crew, the hop rocket | ok |
| 2 | Garden Row (windpump) | cleans a few hexes, wakes the windpump | The storm broke the Cradle's seed vault; the Settlers' seed store was at Garden Row | the Seed Stock (for the Settlers when they come home; nothing is planted with it), and Wild Mint, which then grows by itself | in game (v6hubs; v13goals: the reason is the vault, not "the tin is empty") |
| 3 | Gantry Works (crane) | cleans, wakes the crane | The hop rocket's skin would burn up in space; the works made hull plates | hull plates (rocket tier) | in game (v6hubs; picker line, arrival line and wake toast; card reason `hub_fly_N` in story_reasons.json) |
| 4 | Signal Heights (radio mast) | cleans, wakes the mast | Nobody knows where to fly; the tall mast kept the Settlers' star chart | the star chart: five buried worlds, and Ochre first | in game (v6hubs; picker line, arrival line and wake toast; card reason `hub_fly_N` in story_reasons.json) |
| 5 | Fairground (ferris wheel) | cleans, wakes the wheel | A long flight needs power that lasts; the wheel ran on a big power cell | a power cell (rocket tier) | in game (v6hubs; picker line, arrival line and wake toast; card reason `hub_fly_N` in story_reasons.json) |
| 6 | Stack Works (smokestack) | cleans, wakes the stack | The tanks are empty; the stack works made fuel | fuel (rocket tier): the rocket can leave | in game (v6hubs; picker line, arrival line and wake toast; card reason `hub_fly_N` in story_reasons.json) |

Two rules of the economy get a reason here too (v6pace's numbers):

- **Each woken station multiplies what trash is worth (x2.5).** The stations were built as one
  recycling network. One recycler alone can only make plain cubes; every station that joins shares
  its sorting machines with the others, so the same trash gives more cubes everywhere.
- **The rocket is upgraded in tiers (Mk II, Mk III) before it can leave.** Every station Lumi wakes
  needs supplies and news carried to it. A small rocket can keep two stations going; a bigger one
  keeps more. The pieces from the stations (hull plates, power cell, fuel) are what each tier is made
  of, plus a great many cubes.

What the game says at each station (v6hubs' steps, v6story's wording):

- *Before the rocket exists* (rocket panel): "The launch pad is still buried. Put your first robot to
  work to clear it."
- *Why go* (rocket picker and the card's reason): one line per station, e.g. "Nobody knows where to
  fly. Signal Heights kept the star chart."
- *On arrival*: the station's own line, e.g. "The fuel works. The tanks under the Tall Stack are
  still full."
- *Clean first*: "Clean hexes here to wake the Windpump: 3 / 4" (a teal pin marks the sleeping landmark).
- *Wake it* (costs cubes): "Gantry Crane is awake. Gantry Works keeps cleaning when you fly on.", then
  "Rocket piece: Hull Plates" and "The recycling network grew: everything sells for x2.5 now."
- *Too many stations for the rocket*: "The rocket can carry supplies to 2 bases. Upgrade it at the
  workbench."
- *Coming back*: "Garden Row: 31% clean, up 6% while you were away." (the robots really do carry on).

### D. The exit

| # | What the player does | In-world reason | Where the game says it | Status |
|---|---|---|---|---|
| E0 | Has six stations restored to level 2 | Six crews are enough to keep Verdance going without Lumi; the launch kit is complete | WREN, first line of the exit beat: "Six stations awake, Lumi. Their robots can look after Verdance now." (homeward.json `leave.toast`); before that the map says "Wake 6 old stations on Verdance to level 2 (N so far)" | in game (v6pace gate, v6story text) |
| E1 | Sees the solar map open | The star chart shows five worlds buried in trash; the Cradle waits for all of them | WREN, same beat, spoken once: data/story_arc.json `planets.verdance` (home line, leave line, Ochre's reason; docs/STORY_ARC.md) | **fixed** (there was no line at all: the map button just appeared) |
| E2 | Builds the Mk V Orbital drive (500K cubes, the biggest price on Verdance) | It is the hop rocket rebuilt for space out of a mountain of cubes | homeward.json drive desc; goal reason "The hop rocket can't leave the planet. A drive can." | **fixed** (the desc was a spec sheet) |
| E3 | Launches to Ochre | Verdance isn't finished and that is all right; some of its trash needs tools left on other worlds; Lumi will be back | WREN `exit.drive_built` (two lines, once) + the Verdance line on the map ("Your robots keep cleaning it while you are away") | **fixed** |

### E. The goal chain after the story steps

Goals come one at a time on the same card. Each used to show only "Reward: N cubes". Now each shows
a reason first, from `goal_reasons` in `data/story_reasons.json` (by goal id, else by what the goal counts), then the
reward. Examples: clean N hexes ("Clean ground turns green by itself"), buy N upgrades ("Better tools:
more trash per trip"), earn N cubes ("Big machines are built from many cubes"), pet a
cat ("The animals are coming back. Say hello"), memory shards ("The Settlers left these. They tell what
happened here").

## Holes found, and what was done

| Hole | Fix |
|---|---|
| What cubes are, why a bin pays them | Said in WREN's crash message, on the first card and in the Cubes description: the recycler turns trash into cubes; the bench builds with cubes |
| Why bale | Card + Baler description: a tight bale recycles with nothing wasted |
| Why prices climb (owner 63–64) | Cubes description and the drive text: bigger machines are built from more cubes; a rocket takes a mountain |
| Who built the bench, bin, scale, pad | "An old cleanup station" of the Settlers: crash message, checklist, base level 1 text |
| Why "base levels" | Each rebuild gives the station more power: more robots, a better scale, the rocket pad |
| Why cleaning matters to getting home | Briefing: clean ground → it greens by itself → green light → Lumi's core, and the sign the Cradle looks for |
| Why robots | Bot Bay card and WREN: a planet is too big for one robot; crews carry on when Lumi leaves |
| Why the green matters, if we leave | Green light for the core; the Cradle counts green. Nobody plants: it greens by itself (v13goals) |
| Why leave a dirty planet | The exit beat (E0–E3) |
| WREN's step line could come a step late | A step line is dropped unsaid if its step is already done when her turn comes |
| Steps with only a "where to click" line | Each has a reason now; where to click moved behind the reason |
| The reason vanished while saving up | The card keeps the reason and shows the "need N more cubes" hint under it |
| Goals had no reason | `data/story_reasons.json` + the card |
| Old words | Three upgrade descriptions still called bales "cubes" (an older mechanic); the briefing promised the Cradle lands when the core is full |

## Not changed (and why)

- The shards and the eggs: already coherent and well liked. (The first-seed scene went with planting,
  owner 26 Nov: the greenhouse, the seed tin, planting and watering are gone from play; the tray stays
  the story's heart, see the top of this page.) (The Ledger arc
  was removed on the owner's word, item 105: "it makes no sense".)
- "Sell" stays as the everyday word for putting a bale on the scale (dozens of strings); the story
  says what really happens there (it is recycled into cubes).
- The Cradle Returns frontier and the late-game goals: off Verdance's first visit. They keep the
  Homeward canon in docs/DECISIONS.md.

## Visions on old TVs

Five rare TVs in the dirty land still flicker (owner: "rare tvs give you visions or flashbacks from
history of what the planet use to be. not neccessarily human life either"). Lumi tunes one in and
sees about 20 seconds of Verdance as it was. Numbers: data/visions.json. Code: story/vision_tvs.gd.

| Age | Vision | What it says |
|---|---|---|
| 1 | The warm sea: huge calm drifters over the sand | The world was alive long before anyone came |
| 2 | The fern forest: a herd passing under tree-high ferns | It has been green by itself before, so it can be again |
| 3 | The first birds over the Wend's valley at sunrise | This is where Old Town will stand |
| 4 | A summer evening in the Settlers' street, seen from afar, no faces | They were happy here; nobody is the villain |
| 5 | The last rocket leaves, the first litter blows down the empty street | The day the trash began, about three hundred years ago |

Found in any order: a set shows its own vision whichever comes first, and the Codex numbers them by
age, so the gaps show. Nothing asks for them and nothing waits on them. WREN says one short line
after a first viewing (wren_lines.json `vision_*`). She knows what came after the Settlers; for the
older ones she is seeing it for the first time too.

The other planets have three each, about the very place their set stands in (`data/planets/<id>/visions.json`,
scenes in `story/visions/`). docs/STORY_ARC.md lists what they say.

## Ties to the whole-game arc (v7arc)

docs/STORY_ARC.md is the spine across all five planets. Two small changes it makes here, proposed
for the owner:

- **Why the Cradle can't just come home.** The meteor storm that broke the seed vault also cracked
  the Cradle's fuel tanks, and three hundred years used up most of its power. Home needs **fuel**
  (to fly home) and **power** (to wake the Settlers), 10 of each. This sits next to the charter
  (item 6 above): the Settlers wake when the worlds can feed them, and the ark needs the fuel and
  power to do it. Each planet woken gives both.
- **Verdance gives fuel 2 and power 2**: the Stack Works tanks and the Fairground cell. The exit
  beat (D, E1) now says how far home is and why Ochre is next, instead of the two old `exit.system_open`
  lines (removed from data/story_reasons.json). The lines are in data/story_arc.json `planets.verdance`.
- **Home needs fuel and power, not every world at 100%** (decided 2026-11-11): the Mk VII Homeward
  rocket needs the meters full; full restoration of every world is the optional extra with the
  better ending (docs/STORY_ARC.md, "How it ends").
