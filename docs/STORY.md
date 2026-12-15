# Greenfall: story and voice (8 Dec 2026)

One page for everyone who writes player text. The older pages stay as history and detail:
docs/STORY_VERDANCE.md (the reason for every step on Verdance) and docs/STORY_ARC.md (the fuel and
power count). Where they disagree with this page, this page wins, because it follows the owner's
newest direction: several planets, the next one opening when a planet is about a quarter clean.

## The story in five sentences

Miners dug out five worlds around two suns and left their trash behind when digging stopped
paying. The Settlers of Verdance went to sleep on the ark Cradle, leaving their cleaning
robots running and a promise to come back when the worlds could feed them. Three hundred years
later a meteor storm breaks the Cradle's garden dome and its mind, WREN, sends the seed-keeper
robot Lumi down to Verdance in a pod. Lumi wakes the old robots, cleans a little of each world
until it can look after itself, and in the end brings the Cradle home to a planet that is green
again.

## How it plays across planets

- **Leaving is not abandoning.** Every world keeps its robots working while Lumi is away, and the
  ground keeps greening. Coming back always shows it ("Garden Row: 31% clean, up 6% while you were
  away").
- **Each world builds with its own money**, the block its old recycler presses from its own trash.
  Blocks are too heavy to fly between worlds, so every world pays its own way. Parts are the same
  everywhere.
- A world opens the next one at about a quarter clean.

## Verdance: the rocket that was too small (Lucas, 8 Dec)

Lumi grew up in the Cradle's garden dome, where the ship's slow spin gives a gentle, light
gravity. Everything he knows about weight he learned up there. That is the mistake the first half
of Verdance is built on, and nobody has to explain it in a speech: the player feels it when the
rocket fails.

| Chapter | Place | What happens | What WREN gives it |
|---|---|---|---|
| 1. The crash yard | Bellford, near bank (Landing Yard) | Lumi wakes beside an old cleaning base in a river city the size of a real town. Bin, chest, Baler, signal tower, Juno (internal key `glim`). | Silent until the tower; then "Lumi. There you are." |
| 2. The first crew | Bellford, near bank | Bot Bay and the first robots. Street by street through the near bank: houses, a school, the diner, the Parts inside them. | The near bank stops being a ruin and becomes a neighbourhood. |
| 3. The bridge | The Wend lift bridge | A trash jam has locked the lift bridge for three hundred years. Clear it, repair the lift, lower it. Robots can cross. | "Nobody has crossed this bridge in three hundred years. Go on. I am watching." |
| 4. The far bank | Bellford, far bank | Wake the far bank's base, build its crew, clean it. Enough Parts for a rocket. | Lumi builds the rocket he thinks will take him home. |
| 5. Too heavy to leave | The launch, then Garden Row | He launches for the Cradle. The engines strain, the climb stalls, the rocket tips over and comes down on the coast at Garden Row. He is fine. The rocket is not. | The maths (lines below). It turns a failure into a shopping list. |
| 6. The hunt | Gantry Works, the Fairground, Stack Works, Signal Heights | Bigger thrusters are built from Parts at the workbench; the towns hold what cannot be built: hull plates, a power cell, rocket fuel and the star chart. Each town wakes a base and leaves a crew behind. | One line per piece (below). |
| 7. A quarter of Verdance | All six places | The crews hold the towns; the green spreads between them. | The reason lines for 17%, 21% and 25% (below). |
| 8. Off the ground | Bellford's pad | The thrusters and the four pieces fitted to the Mk V. This time it climbs, and keeps climbing. | "There. That is the sky, Lumi. You did the sums." |

Six places before a quarter clean: Bellford (both banks), Garden Row, and four towns. The names
Bellford and the Wend are proposals for the river city the map threads are building; the town
names are the bases the game already has. Which town holds which piece follows what each place
made, and matches the pieces already in data/planets.json (`hubs[].piece`): the crane yard rolled
hull plates, the Big Wheel ran on a big power cell, the Stack Works made rocket fuel, and Signal
Heights kept the star chart.

### Lines for the Verdance arc

The failed launch, in the air (very short, the climb stalling):
- "Lumi, you are slowing down."
- "Too heavy. Hold on."

After the crash at Garden Row, said once, in this order:
1. "Lumi. Are you in one piece? Good. The rocket is not."
2. "I did the sums. Verdance pulls three times harder than the dome ever did. You learned weight up here, and so did I."
3. "I did the sums twice. Bigger thrusters, a power cell to drive them, a frame that holds, fuel, and a chart to find the Cradle. We can build the thrusters. The old towns kept the rest."

One line per rocket piece found:
- Thrusters (workbench, from Parts): "Four times the thrust. Build them heavy. Verdance will not let go of anything light."
- Hull Plates (Gantry Works): "Hull plates from the crane yard. This frame will not fold."
- Power Cell (the Fairground): "The Big Wheel's power cell. It turned that wheel for forty summers. It can lift a rocket."
- Rocket Fuel (Stack Works): "Rocket fuel, still sealed. They filled it for the last launch and kept some back."
- Star Chart (Signal Heights): "The mast's star chart. It still knows where the stars are."
- All fitted: "Thrusters, plates, power, fuel, chart. I checked the sums again. They hold."

Reason lines for the planet marks (under 80 characters):
- 17%: "The more ground is clean, the more the crews can keep clean without you."
- 21%: "Green is spreading between the towns. The Cradle can see it from up here."
- 25%: "A quarter clean, and Verdance can look after itself. Then we fly on."

The bridge:
- Card: "Clear the bridge" / "The far bank has its own base, still asleep. This is the only way over."
- Lowered: "Nobody has crossed this bridge in three hundred years. Go on. I am watching."

## The five worlds

| # | World | What it is | Money | Why go there | The question it leaves |
|---|---|---|---|---|---|
| 1 | **Verdance** | The Settlers' home: towns, gardens, a coast | **Cubes**: town trash pressed into building blocks | Lumi's pod fell here | The star chart shows four more buried worlds. Who buried them? |
| 2 | **Ochre** | Desert and open pits, closest to the suns | **Glass**: sand and slag fused by the old sun mirrors | The miners started here; the chart points to it first | A radio on Tidewell is still calling. Is anyone there? |
| 3 | **Tidewell** | Islands, rain, dredging rigs in the shallows | **Salt**: the harbour salt works dry the sea into blocks | Someone is calling | The dredger logs say the miners sold Rime's heat. How do you sell heat? |
| 4 | **Rime** | A frozen moon, drilled hollow | **Ice**: cut from the lakes, it stays solid for building | To find out where the heat went | Every mine memo is signed by one head office. Where? |
| 5 | **Anvil** | Rust and foundries, the miners' head office | **Ingots**: scrap melted down in the foundry | The memos lead here | Will the Settlers wake, and will they like what they see? |

Each answer is found on the next world, quietly, in a note or a place, never in a speech:
the miners' first pit and their shift board on Ochre; the mangroves on Tidewell, planted by people
who asked the radio to keep calling until someone came; the drilled heart of Rime; and on Anvil, no
villain, only one old counting robot still adding up a company that closed long ago.

**There is no villain.** Nobody fights Lumi. The worlds were used up and left. What pulls the
player on is the question each world leaves, the green spreading behind them, and the Cradle
getting closer.

## A thread through the whole game: Nell's things

The treasures on Verdance (data/treasures.json, branch game/treasures) belong to one Settler child,
Nell Hollis, nine, from Landing Yard: her tin rocket, Gran's runner bean tin, Dad's work whistle,
the family radio, a Big Wheel ride token and Mum's harmonica. Her letter asks someone to look after
the town. This is the game's human thread: in the ending, when the Settlers wake, the last thing
Lumi does is give Nell her things back. Later worlds can each hold one smaller personal set (a
miner's lunch tin on Ochre, a lighthouse keeper's log on Tidewell), but Nell stays the one person
the player knows by name.

## The ending (when all five worlds are fully clean)

Lucas (8 Dec): the real ending plays only when all five planets are fully clean; each planet keeps
its own finish moment at 100% (design: the planets thread's doc). Leaving a world at a quarter
clean is how the player moves on; coming back to finish it is how the story ends.

- **Each world at 100%**: a small, quiet moment of its own, and that world's question laid to rest
  (Ochre's pit fills with grass; Tidewell's radio is finally switched off, because someone came;
  Rime's lakes steam; on Anvil the counting robot is told it can stop counting).
- **All five at 100%**: the Cradle sees green on every world it was promised and comes down on
  Verdance. WREN opens the doors ("They are stiff, but they open."). The Settlers walk out onto
  grass. Lumi gives Nell her tin rocket. WREN's last line is small and about Lumi, not about saving
  the world.

## Voice

**WREN** (the Cradle's mind, "he"; on every planet silent until that planet's own signal tower): three hundred years awake, tired, kind, dry, precise. Short whole
sentences, few contractions. Warmth comes from one noticed detail, never from saying warm things.
He never repeats the card and never explains buttons; he says what a moment means. A little dry
humour when it is true. No exclamation marks.

- Yes: "Lumi. There you are." / "The high score is mine. I had a lot of time." / "Sit by the fire a
  while, {name}. The trash will still be there in the morning."
- No: "Small. Stubborn. Perfect." / "Go go go." / "Your robots are learning from you, Lumi."

**Cards** (the game's own voice): title verb first, two to six words ("Wake the windpump"). One
reason line, fourteen words at most, the in-world why. Keys and numbers go in hints.

**Settlers** (notes, signs, letters, voicemails): ordinary people. Contractions, names, small
domestic details, some humour. Each note is one person.

**Robots** do not talk. Status labels are plain present-tense verbs. **Lumi** never speaks in text.

### Words (one name per thing)
trash (not junk), base (not station or hub), rocket (not shuttle), signal tower (not relay),
workbench (not bench), robot (not bot or helper; "Bot Bay" and "Haul Bug" are names), map (not
globe or survey), "pick up" as the verb, the Settlers, the Cradle.

### What reads as written by a machine (cut on sight)
- Dashes as punctuation; "Not X, but Y"; three-item lists for rhythm; stacked adjectives.
- journey, embark, tapestry, testament, beacon, symphony, whisper, echo, weave, vibrant, nestled,
  delve, realm, unleash, "every X tells a story", "together we", "you've got this".
- Exclamation marks (except a Settler's own sign or letter), puns, robot-speak, cute jokes.
- Two lines in one moment that say the same thing; a WREN line that repeats the card.
- Game words in story text: unlock, progress, resource, objective, efficiency.

## Lines for the planet work (for data/story_arc.json and data/homeward.json)

Leaving opens (homeward `planets[k].leave.toast`, said once at about a quarter clean):

- Verdance: "Verdance can look after itself now, Lumi. The next world is open."
- Ochre: "Ochre will keep going without us. Tidewell is open."
- Tidewell: "The harbour can manage now. Rime is open."
- Rime: "Rime is warming, slowly. Anvil is open."
- Anvil: none. Anvil is the last world, so a quarter clean opens nothing new (the planets thread).

WREN on first landing (story_arc `arrive`) and at leaving (story_arc `leave`):

| World | Arrive | Leave |
|---|---|---|
| Verdance (first return) | "Home. The air down there smells of rain now. I checked twice." (the line before it already gives the numbers the robots cleaned) | "The star chart shows four more worlds. Every one is buried in trash. Why?" |
| Ochre | "Ochre. Two suns and no shade. The miners dug their first pit here." | "Hear that? A radio on Tidewell. It is still calling." |
| Tidewell | "Tidewell. Rain, islands, and the harbour radio is still on." | "The dredger logs say the miners sold Rime's heat. I would like to know how." |
| Rime | "Rime. Ice to the horizon. The lakes were warm once." | "Every memo here is signed by one office. It is on Anvil." |
| Anvil | "Anvil. Rust from top to bottom, and the office lights are still on." | "Every world is awake now. None of them is finished. The Cradle will come when they are green." |

All five worlds fully clean (story_arc `home.full`, the Homeward rocket's moment):
"Five worlds, and every one of them green. Build the Homeward rocket, Lumi. I will open the doors."

Money (homeward `planets[k].money.desc`):

- Cubes: "Town trash pressed into clean blocks. Everything on Verdance is built from them."
- Glass: "Sand and old slag, fused by the sun mirrors. Ochre builds with glass."
- Salt: "The salt works dry the sea into hard blocks. Tidewell builds with salt."
- Ice: "Lake ice, cut and stacked. It never melts here. Rime builds with ice."
- Ingots: "Scrap melted down in the old foundry. Anvil builds with ingots."
