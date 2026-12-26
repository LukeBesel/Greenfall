# G44 · The five worlds in story order

All line numbers refer to `2bfecae1`. **G44** changes the Rime TV here. **G58** marks corrections checked separately in `team/astra-juno-hints` through `79051c2c`. The two branches can be reviewed independently.

I traced the cards, WREN, Juno, letters, films and optional TVs in source. This was a static review. I did not launch Godot, listen to the sound files or run the Python localisation tools.

## What plays when

| World | Story steps after expanding flights | Chapters | Old TVs | Earliest onward survey |
| --- | ---: | ---: | ---: | --- |
| Verdance | 26 | 9 | 5 | 15% plus the rocket repairs |
| Ochre | 64 | 14 | 5 | 25% and the last order |
| Tidewell | 95 | 20 | 5 | 25% and the harbour answer |
| Rime | 86 | 14 | 3 | 10% and the Ice Run |
| Anvil | 84 | 16 | 5 | The return home needs five restored worlds |

All 73 chapter starts resolve in increasing order. I expanded the route markers using `story/planet_steps.gd:130–148,217–256` and matched starts against the story, then the goals, as in `story/chapters.gd:33–61`. The survey gates and repairs are in `data/homeward.json:9,51`, `systems/homeward.gd:351–370`, `data/planets/ochre/homeward.json:4`, `data/planets/tidewell/homeward.json:6` and `data/planets/rime/homeward.json:6`.

A line in the data can be silent. On later worlds the tower releases WREN's greeting (`systems/homeward_director.gd:750–783`). A finished step can pass without speech. Once Juno is along, he handles ordinary instructions and WREN keeps the radio scenes (`story/objectives.gd:3676–3714`, `systems/glim/glim_guide.gd:711–727`). All 23 TV slots resolve. Verdance shuffles its pictures, later worlds fix them to sites and a missed comment can wait until a second viewing (`story/vision_tvs.gd:124–143,557–606`).

## Verdance

The opening places the 300 years **before** the crash. WREN sends Lumi down with the tray and promises to find him (`story/intro.gd:416–423`). Contact returns at the tower. The broken lift coil and the failed climb at Gantry are separate setbacks (`data/objectives.json:6–13`, `story/wren.gd:195–205`). The six bases at the close of Tall Stack are the main route. Juno counts ten towns only after the other four are clear (`data/chapters.json:51`, `data/planets.json:31–34`, `systems/glim/glim_guide.gd:633–639`).

- **Lead · Early flight choice.** See the Cradle's answer before buying Mk V. The film names the worlds in order, then the notice says to pick Ochre or Tidewell (`story/cradle_answers.gd:19,83,151–154`). The drive reaches both, but the second chart needs the end of Ochre's story and 25% there (`systems/homeward.gd:730–754`, `data/planets/ochre/homeward.json:4`). Direct the player to Ochre first.

## Ochre

- **G58 · B shift's camps.** Wake a third camp before the second camp card. The earlier job only requires two. The later card and WREN still claimed exactly three remained (`data/planets/ochre/route.json:30,37`). Camps stay available after the main bases wake, and the count follows completed camps (`planet/planets/ochre/moments/ochre_moments.gd:47–55,73–89`, `planet/planets/ochre/moments/ochre_moment_camps.gd:235–251`). Both lines now refer to the remaining camps.
- **Keep the two uses of Load 42.** OH-7 gives the lizard that name in the old log. The unsent order is a garden, which the lizard signs for in the new log (`data/homeward.json:58`, `data/planets/ochre/route.json:51–57`, `data/planets/ochre/story.json:24–27`). The convoy TV shows the departure. The finish film shows the spring and Sam's lights (`data/planets/ochre/visions.json:15`, `story/finish/ochre_finish.gd:3–9`).

## Tidewell

- **G58 · Disc location.** The delayed hint offered North Quay and the Ore Barge (`data/planets/tidewell/route.json:195–196`, `story/objectives.gd:2305–2314`). Only Salt and Sails qualifies for fixed placement here. Low Tide Lofi is a race prize. The first slot is site 3, the Ore Barge (`data/songs.json:424–444`, `story/treasures.gd:163–181`, `data/treasures.json:130–134`, `data/planets/tidewell/planet.json:13`). The hint now points there.
- **G58 · Four people at three lookouts.** WREN counted three people and later put two at the final post (`data/planets/tidewell/route.json:789,819`). Jonna, Old Marten, Ada and Wim took three bearings (`planet/planets/tidewell/lost_words.gd:13,23–25`). WREN now counts lookouts.
- **The rescue dates agree.** Pim's fourth page says Ruth will stay. The crew removed the seats so everyone could board on Friday. The Saturday log says the ferry never came alongside. The purser explains how all 412 people got off in small boats. Olga came for Ruth the following Friday (`data/planets/tidewell/planet.json:16`, `planet/planets/tidewell/mail_words.gd:14`, `planet/planets/tidewell/lost_words.gd:13,42`, `planet/planets/tidewell/wind_words.gd:32`). Ruth counted 41 lights, then 19, then one. WREN counts back up to 41 after the film (`data/planets/tidewell/chapters.json:120–142`, `data/planets/tidewell/story.json:26–30`).

## Rime

- **G44 · Who asked about the lake?** WREN remembers Lumi asking every night and recalls the sound himself (`data/planets/rime/story.json:8,12`). Watch the TV at Lantern Lake before the skating trip, or leave it until after the bench (`data/planets/rime/route.json:190–201`). WREN used to say he had always wondered what a lake sounded like. He now asks “Did you see the steam rising off the lake, Lumi?” (`data/planets/rime/visions.json:5,10`, `story/visions/rime_lake.gd:627–639`). The bench and the finish film keep the sound of the lake for Lumi (`planet/planets/rime/tales/lake.gd:1138–1144`, `planet/planets/rime/rime_finish.gd:53–56`).
- **G58 · Frost Plows.** The first job needs three. Build a fourth before finishing the lake. The five-plow card still asked for two more (`data/planets/rime/route.json:89–92,202–205`). It now states the total. Both this card and Anvil's cutters count the live fleet (`story/objectives.gd:1474–1478`).
- **G58 · Relay Ridge.** The 9% radio line declared every base awake. The route expands to 11 main bases and the later goals count 16 in all (`data/planets/rime/planet.json:221,226–242`, `data/planets/rime/route.json:262–265,287,301`). WREN now points to what the crew hid in the snow.
- **Keep the change of shore.** The first two sheets are at Ferry Cut, the last at Lantern Lake. The rack beside the bench belongs to that last sheet (`planet/planets/rime/tales/lake.json:5,13,21`, `planet/planets/rime/tales/lake.gd:237–251`).

## Anvil

- **G58 · Scrap Cutters.** Build two before Stillwater fills. WREN and Juno both asked for two more when only one was missing (`data/planets/anvil/route.json:16,30`, `data/planets/anvil/story.json:55`). Both now ask for three in all.
- **G58 · The glass delivery.** WREN credited OH-7 with hauling the mirrors to the pad (`data/planets/anvil/route.json:63`). Ochre established he could no longer roll. His brother OH-3 drives the garden delivery (`data/planets/ochre/route.json:51`, `planet/planets/ochre/ochre_last_haul.gd:3–9`). OH-3 now gets the delivery. OH-7 can still sound his horn.
- **Lead · Replies to the first two rings.** Copper comes from Verdance and glass from Ochre (`data/planets/anvil/route.json:62–63`, `planet/planets/anvil/light_words.gd:18–19`). The sound dispatch calls the Ochre cue for copper and the Verdance cue for glass (`planet/planets/anvil/home_light.gd:650–664`). The sound recipes list a windmill for Ochre and a bell and birds for Verdance (`tools/sounds/an_light.py:56–61`, `docs/sounds/an_light.md:26–31`). Listen for the promised two horn calls before changing the files or routing.
- **Lead · Rime's bell.** The cold ring reply says Rime has no bell (`planet/planets/anvil/light_words.gd:21`). Lumi has already rung one to start the hall (`data/planets/rime/route.json:214–217`, `planet/planets/rime/tales/hall.gd:559–567`). Try “Rime is answering with light. There's a lamp in every window.”
- **Two signatures to keep distinct.** Edwin Marsh worked in Accounts for 31 years and asks that someone tell the counting robot he can stop. WREN reads that letter after the tower and lanterns. The restoration letter comes from T. Hale, 40 years in Accounts (`data/treasures.json:221,230,261`, `data/planets/anvil/chapters.json:14–15`, `data/homeward.json:68`). The order for pots starting at 216 agrees with the last audit's 215 gardens (`planet/planets/anvil/nine_words.gd:160`, `data/homeward.json:67`).

## Checks for a playthrough

- **Let the crews clean while a story job waits.** The halfway reply follows the survey crossing 50% independently of the current chapter (`data/homeward.json:5`, `systems/homeward_director.gd:329–346,625–628,693–700`). On Anvil, check whether the survey can put the robot in his garden before the steel ring sends him outside (`data/planets/anvil/story.json:7`, `planet/planets/anvil/light_words.gd:22`). Delay the casting yard and watch the order of these two lines.
- **Return to the harbour after 50%.** On Tidewell WREN promises to send Lumi's song over the radio at halfway (`data/planets/tidewell/story.json:12`). Lumi sings locally (`player/patch_model.gd:909–931`). The harbour answer before departure sends a greeting (`data/planets/tidewell/story.json:71–76`). I found no distinct later radio acknowledgement of the song.
- **Return to the Cradle.** The flight passes all five worlds, the settlers wake up and Lumi returns the tray he saved for the children (`story/homecoming.gd:22–38,47–57`). The partial-flight lines at `story/homecoming.gd:39–46` belong to older profiles. WREN names Nell at the shelf only when the player has kept all six of her things (`story/homecoming.gd:614–617,647`).
