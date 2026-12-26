# German and French names at 1280 × 720

At `a90c1c7b6` I measured widths from the checked-in fonts and both PO catalogues. Layout is a source-based estimate. No Godot window, audio or game save was used.

**Start with the treasure shelf.** Its name and location labels are single lines in a fixed card. At default interface zoom with text at 130%, seven German and eight French names exceed the estimated 221 px. After the guarded edits in `tools/words/polish/astra-long-names.json` the widest are 188.4 and 192.2 px. At 110% interface zoom the name has about 195 px. At 125% it has 176 px with an 18 px font. The tightened names also fit those budgets. Three base names and nine achievement titles needed attention at intermediate zoom.

**Remaining risks.** The touch music remote truncates nearly every title at large text. A CD tile can still shorten “Verdance in Bloom” by about 3 px. The preview can show the whole name. On Anvil some robot names wrap on the notice board. The shelves can also be wider than their scroll area at 125% interface zoom even when individual names fit. These need checks in the running game.

## How to read the measurements

R, M and S mean Barlow Regular, Medium and SemiBold. In each pair the first value uses 100% text, the second 130%, with the interface at 100%. Each language cell gives the **widest** single line after the edit, in logical pixels. The final columns count names above budget before → after at 130% text, German then French. Wrapping, fitting and ellipses are described below. A count on a wrapping row records pressure for a second line. A minimum on an expandable control is a stress case.

| Surface and entries | Face and px | Text space | German width and name | French width and name | Over, DE / FR |
| --- | --- | --- | --- | --- | --- |
| Map base (66) | R 16 / 21 | 131 / 119 | 150.1 / 197.0 · Endhalt Lokschuppen | 162.9 / 213.9 · Hauts-fonds aux Algues | 30→30 / 56→56 |
| Shelf location (66) | R 14 / 18 | 221 / 221 | 131.3 / 168.9 · Endhalt Lokschuppen | 142.6 / 183.3 · Hauts-fonds aux Algues | 0→0 / 0→0 |
| Delivery model (11) | R 15 / 20 | 120 / 120 | 82.2 / 109.6 · Scrap Cutter | 103.1 / 137.4 · Cherche-pièces | 0→0 / 1→1 |
| Fabricator model (11) | R 17 / 22 | 120 / 120 | 93.2 / 120.6 · Scrap Cutter | 116.8 / 151.2 · Cherche-pièces | 1→1 / 2→2 |
| Build row (11) | M 18 / 23 | 311 / 311 | 99.6 / 127.3 · Scrap Cutter | 124.7 / 159.3 · Cherche-pièces | 0→0 / 0→0 |
| CD tile (18) | M 16 / 21 | 167 / 167 | 129.6 / 170.2 · Verdance in Bloom | 129.6 / 170.2 · Verdance in Bloom | 2→1 / 3→1 |
| CD tile, all metadata (92) | M 16 / 21 | 167 / 167 | 141.6 / 185.9 · Schmiede-Stampfer | 142.0 / 186.4 · Source sous la glace | 22→21 / 19→17 |
| Now Playing (18) | S 14 / 18 | 126.16 / 159.76 | 114.1 / 146.7 · Verdance in Bloom | 114.1 / 146.7 · Verdance in Bloom | 0→0 / 0→0 |
| Touch remote (18) | S 14 / 18 | 80 / 80 | 114.1 / 146.7 · Verdance in Bloom | 114.1 / 146.7 · Verdance in Bloom | 17→17 / 18→18 |
| Shelf name (98) | R 15 / 20 | 221 / 221 | 141.3 / 188.4 · Taschenthermometer | 144.1 / 192.2 · Bidon d'huile de lampe | 7→0 / 8→0 |
| Shelf detail (98) | R 20 / 26 | 284 / 284 | 188.4 / 244.9 · Taschenthermometer | 192.2 / 249.8 · Bidon d'huile de lampe | 7→0 / 8→0 |
| Exhibit detail (39) | R 22 / 29 | 370 / 370 | 268.4 / 353.8 · Zurückgelassen auf Tidewell | 245.6 / 323.7 · La constellation de WREN | 0→0 / 1→0 |
| Curiosities (41) | R 15 / 20 | 280 / 280 | 204.1 / 272.1 · Die Klasse des letzten Frühlings | 199.3 / 265.8 · La classe du dernier printemps | 0→0 / 0→0 |
| Trinkets (58) | R 15 / 20 | 280 / 280 | 187.7 / 250.2 · Klemmbrett des Vorarbeiters | 231.0 / 307.9 · Le premier cache d'objectif de Lumi | 0→0 / 1→1 |
| Photo awards (31) | R 15 / 20 | 280 / 280 | 189.9 / 253.1 · Foto: Schornsteinfledermaus | 243.4 / 324.5 · Photo : Chauve-souris des cheminées | 0→0 / 1→1 |
| Eligible achievements (122) | R 16 / 21 | 277 / 277 | 186.2 / 244.3 · Wie die Siedler ihn schufen | 184.3 / 241.9 · Deux soleils, nouvelle terre | 0→0 / 0→0 |
| All achievements (138) | R 16 / 21 | 277 / 277 | 186.2 / 244.3 · Wie die Siedler ihn schufen | 184.3 / 241.9 · Deux soleils, nouvelle terre | 0→0 / 0→0 |

## When the interface zoom changes

Text set to maximum throughout. The last two numbers of each counts column are the French pair. Views are rounded down before layout. `body` is the width inside the book. For both grids the column pair is count / estimated pixels left for the name. The shelf size pair gives the item's font size and the base's font size.

| UI | Logical view | Body | Shelf columns / room | Item / base px | Items DE / FR | Bases DE / FR | Awards columns / room | Award px | Awards DE / FR |
| --- | --- | ---: | --- | --- | --- | --- | --- | ---: | --- |
| 0.80 | 1600×900 | 1120 | 3 / 221 | 20 / 18 | 7→0 / 8→0 | 0→0 / 0→0 | 3 / 277 | 21 | 0→0 / 0→0 |
| 0.90 | 1422×800 | 1120 | 3 / 221 | 20 / 18 | 7→0 / 8→0 | 0→0 / 0→0 | 3 / 277 | 21 | 0→0 / 0→0 |
| 1.00 | 1280×720 | 1120 | 3 / 221 | 20 / 18 | 7→0 / 8→0 | 0→0 / 0→0 | 3 / 277 | 21 | 0→0 / 0→0 |
| 1.10 | 1163×654 | 1043 | 3 / 195 | 20 / 18 | 10→0 / 15→0 | 0→0 / 1→0 | 3 / 251 | 21 | 3→0 / 6→0 |
| 1.25 | 1024×576 | 964 | 3 / 176 | 18 / 17 | 9→0 / 15→0 | 1→0 / 2→0 | 2 / 382 | 19 | 0→0 / 0→0 |
| 1.40 | 914×514 | 854 | 2 / 241 | 16 / 15 | 0→0 / 0→0 | 0→0 / 0→0 | 2 / 327 | 17 | 0→0 / 0→0 |
| 1.50 | 853×480 | 793 | 2 / 210 | 15 / 14 | 1→0 / 0→0 | 0→0 / 0→0 | 2 / 296 | 16 | 0→0 / 0→0 |

The tightest points have different causes.

- `ui/codex_screen.gd:30,146–157` caps book width at 1160. Each side takes at least 40 px, or 10 if the view is below 1000 wide or 600 high. The inner panel takes 20 on each side. `ui/extras_panel.gd:73–79,104–117` uses this same book and a 12 px gap.
- `ui/treasure_shelf.gd:58–82,107–143,179–187,250–279` reserves a right panel of at least 332 when the view is at least 1000 wide, otherwise 272. The left panel takes 32 in padding. With a 16 px scrollbar allowance and 8 between cards, room is `max(192, floor((body - 12 - right - 32 - 16 - 8*(columns-1))/columns)) - 16`. The final 16 is the two 8 px insets. The right-hand title has 332 − 32 − 16 = 284 px in the wide case. That title, its owner and the “Found in” line can demand more width. The note below them wraps. Scrollbar widths and right-panel growth are estimates. Without the scrollbar the left label has about 5 more pixels in three columns.
- At UI 125%, the left pane has 620 px, or 572 after padding and the scrollbar. Three 192 px cards and two 8 px gaps need 592. That **20 px shortfall** remains even with short names. Without the scrollbar it is 4 px. Check the rightmost card with horizontal scrolling disabled. A future layout change could choose two columns from actual space in the left pane. The same 176 px label at a hypothetical full 20 px font would have 18 DE / 26 FR over before correction, but at the 125% preset it gets an 18 px font.
- `ui/codex_screen.gd:1017–1099` uses one to three achievement columns based on `floor(scroll_width / 330)`. Allow 16 px for the scrollbar, 16 in margins, then 8 per gap. Per card deduct 24 insets, a 44 px icon and a 12 px gap. At UI 110%, `floor((1043 - 16 - 16 - 16)/3) - 80 = 251`. The title wraps smartly but the button starts at only 84 px high, with description and progress or date below. Reducing the title to one line helps. Check tall descriptions separately.

## Which names reach which screens

### Bases and robots

`planet/sites/hub_plan.gd:141–143` translates the 10 Verdance hubs in `data/planets.json` and 8/12/16/20 in Ochre, Tidewell, Rime and Anvil's `planet.json` files. All 66 were checked. There are 62 distinct fixed shelf locations, plus crew finds that can use a saved spot. `Bus Depot`, `Crane Court`, `Tank Hill` and `Lake Light` have no fixed shelf find. They stay in the map and workbench checks.

The narrow map list is the tightest recurring **wrapping** base label. `planet/orbit_layers.gd:288–324` supplies names. `ui/globe_view.gd:410–432,487–511,938–956,1079–1102` uses a 300 px minimum panel, 32 px padding, a 20 px glyph, a 56 px bar, three 6 px gaps and a percentage at least 40 px wide. For the early “<0.01%” string (`ui/hud.gd:941–946`), allow 43 or 55 px, leaving 131 or 119. A short percentage can leave 134. The name has a 96 px minimum with smart wrapping. Locked areas collapse into one count. Taller content can scale the whole card down. The header alone can widen it. Below 640 px high the row switches to 14 px and the card minimum can grow to 360. Keep full place names here. On the single-line shelf, the shorter names have also been applied to their hints, owners and dialogue.

`data/robots.json` has 11 model names. `ui/upgrades_screen.gd:337–364` uses `BenchBots.rows` filtered by planet and research. `ui/fabricator_panel.gd:184–202`, `ui/bench_bots.gd:554–595` and `ui/crew_board.gd:204–224` use `BenchKit.body` (120 px minimum, smart wrap). The crew line joins a personal name and model. Even at 21 px, the widest sampled personal name is 116.8 px, so that combination needs more than this minimum. The delivery destination gets a 1.6 stretch ratio. A long model in the ready-order tag can widen the tag instead (`ui/list_detail.gd:312–320,750–751`).

The build-row example uses `ui/holo_frame.gd:100–107` and `ui/list_detail.gd:94–121,231–237,442–474,615–623,876–904`. With 89 px side margins, an 8 px split and a 1:0.9 ratio, the left panel gets 575 whole pixels. Deduct 24 padding, 16 scroll allowance, 18 row insets, 38 icon, 92 minimum tag, 46 meter and three 10 px gaps. That leaves 311. At the largest requested 23 px, even “Cherche-pièces  ·  Mk IV” measures 235.4. Prices, lock text, the goal arrow and other additions can reduce that margin. The name fitter tries 18 down to 13 before wrapping. The table uses the scaled starting size as a conservative bound. Crew names and model names stay unchanged.

### Music

The 18 rows are the song IDs with matching import paths in the repository tree, using `systems/tunes.gd:74–91,127–155,261–262`. This tests names with a file match, regardless of discovery or ownership. No media was opened. Missing songs are skipped in play. The second CD row stress-tests all 92 titles in `data/songs.json`.

- `ui/tunes_picker.gd:479–499,530–535` builds a `DiscRow` per choice. Its 183 px minimum and two 8 px insets give 167 px (`ui/disc_row.gd:23–30,66–85`). This is the picker tile, separate from the Extras list and its locked-location text. “Verdance in Bloom” has the same published English title in both catalogues. It measures 129.6 at 16 and 170.2 at 21. Keep that identity. A future tile with 172 px of text room would also cover the unkerned width of 171.7. “Caravane de sable” is close at 165.3, or 166.2 without kerning.
- The preview has 265 px and a size ladder (`ui/tunes_picker.gd:150,561–578,619–624`). Even at 30 px SemiBold the widest of the 18 now measures 244.5 px. Both this preview and the tile expose full text, respectively through tooltip and accessibility name. The deck scales as a whole. In the title menu `ui/title_song_tag.gd:68–79` caps the combined title and artist at 56 characters before the plate grows to fit.
- `ui/now_playing.gd:10–17,34–36,81–85,92–108,134–136` and `ui/record_controls.gd:8` give `width - (height + 2) - 132*keys - 8` for the name. Desktop uses 264×46 or 303×51.4 and keys at 0.62. Touch uses 286×64 and full keys, leaving just **80 px**. At 100% text 13 DE / 16 FR exceed that, at 130% 17 DE / 18 FR do. Only “Großputz” fits at 18 px. The label ellipsizes and keeps its full accessibility name. A second line above the touch controls would help. The picker already shows full titles.
- The two CD race prizes, Glass Dunes and Low Tide Lofi, retain their exact titles in both languages. `planet/races/races.gd:290–296` uses the raw title there. No ID, file, prize, ownership or playback changes.

If more recordings are added, recheck these additional IDs above 167 px at 21 Medium.

- DE (20) — forge_stomp, dumpster_disco, first_rain_on_ochre, shadows_in_the_smelter, hot_spring_hangout, tin_can_parade, coral_comeback, sandstorm_warning, frozen_voices, bubble_pop, the_long_way_home, penguin_bot_waddle, what_was_taken, heatwave_hustle, small_robot_big_sky, something_in_the_alley, mirage_market, letters_in_the_pit, furnace_heartbeat, pocket_full_of_bolts.
- FR (16) — spring_under_ice, something_in_the_alley, the_last_bus_stop, tin_can_parade, shadows_in_the_smelter, small_robot_big_sky, drone_sweep, cardboard_kingdom, crab_shuffle, hot_spring_hangout, ice_rink_lights, penguin_bot_waddle, dawn_patrol, letters_in_the_pit, coral_comeback, first_rain_on_ochre.

### Finds and awards

- `story/treasures.gd:56–83` combines 18 main finds, 60 from the four additional treasure files and 20 Rime crew finds. The older 24 Verdance and 24 Ochre odd finds supply spoken lines, without a translated display-name field. Anvil's separate 32 lost-property finds are parked (`planet/planets/anvil/fun/anvil_fun.gd:16–18,76`). They have no matching DE or FR title keys here. Their debug shelf uses unwrapped Label3D text (`finds_props.gd:153–168,245–248`). It needs a separate translation and physical-spacing check if enabled.
- `ui/codex_screen.gd:360–381,459–485,511–517,822–899` grows unlocked tiles to the widest in their group, with a 300 px cap for fitting. Deduct 16 style padding and 4 allowance. Two French names exceed 280 and switch to smart wrapping. The 41 curiosity records come from `data/eggs.json`, the 58 trinkets and 31 animal photos from `systems/collection.gd:12–17` and `fauna/fauna_rules.gd:55–65`. The 39 exhibit names include 21 museum records plus the 18 main finds (`systems/museum.gd:53–67`). Exhibit chips show pictures. The selected name uses a word-wrapping 22 px label in the right pane. The reference width is `floor((1120 - 12)/2.6) - 40 - 16 = 370` (`ui/codex_screen.gd:391–429,548–550,946–977`). The longest unbroken word across those sets at 29 px is “Schornsteinfledermaus” at 294.6. At UI 150% it takes 223.5 at 22 px in about 244 px.
- `systems/achievements.gd:27–39` takes 138 definitions and hides the 16 later IDs in `data/homeward.json`. The remaining 122 are a union over visits and unlocked saves. Secret cards hide their title until earned. The Codex is the reference screen because `ui/hud.gd:601–607` and `ui/subtitles.gd:139,210–212,906–909` filter the translated achievement notification.
- Anvil's **Robot of the Shift** is live. `planet/planets/anvil/fun/awards.gd:330–344` puts the robot's saved name and a separate reason on the board. `awards_props.gd:30–47,214–232` uses Barlow Regular in model space. The title fits both boards. On the small one the 40 px headings measure 417.1 DE and 342.4 FR in 560 px. The name has only `0.98 × 0.75 / 0.002 = 367.5` px at 72, or 412.5 px at 84 at home. I tested all 16 stems in `robots/fleet.gd:5` with every two-digit suffix from 00 to 99 (`robots/sphere/sphere_fleet.gd:290–292`). 199 of 1,600 exceed a single line on the small board, 201 at home. “Grommet-00” measures 400.5 / 467.3. Check it beside the reason on both boards. The sheet already wraps, its font ignores UI zoom, and changing German or French words cannot shorten this generated name. `robots/sphere/sphere_crew.gd:354–372` can assign longer serials and accept saved names, so these samples do not bound every save.

## Changes by measured width

The 42 short names below have 12 matching reference edits. These keep the three place names and the dust goggles consistent in hints, dialogue and owners. Each of the 22 German and 32 French rows has an exact previous-value guard. Some changes near the limit allow room for rounding. For the shelf items, the note still gives the longer story behind each object.

| Language | English key | Font px | Previously | px | Revised | px |
| --- | --- | ---: | --- | ---: | --- | ---: |
| DE | Roundhouse End | 17 | Endstation Lokschuppen | 183.5 | Endhalt Lokschuppen | 159.5 |
| FR | Ice Road Halt | 17 | Halte de la Route de Glace | 189.6 | Halte de la route gelée | 162.9 |
| FR | Old Haul Depot | 17 | Vieux dépôt de transport | 181.5 | Vieux dépôt de fret | 139.3 |
| DE | Sunbaked | 21 | Sonnendurchglüht | 168.9 | Sonnenglut | 104.7 |
| FR | Dune Caravan | 21 | Caravane des dunes | 182.0 | Caravane de sable | 165.3 |
| FR | Sprout Step | 21 | Le pas de la pousse | 177.5 | Pas de la pousse | 150.7 |
| DE | Nuts and Bolts Draughts | 20 | Dame mit Schrauben und Muttern | 288.0 | Dame mit Schrauben | 179.7 |
| DE | Shell from the Pit Wall | 20 | Muschel aus der Grubenwand | 250.6 | Muschel im Fels | 136.0 |
| DE | Sundial for Two Suns | 20 | Sonnenuhr für zwei Sonnen | 235.6 | Doppelsonnenuhr | 152.6 |
| DE | Engine's Hot Water Bottle | 20 | Wärmflasche für den Motor | 233.7 | Motorwärmflasche | 162.3 |
| DE | Peach Tin Windmill | 20 | Windrad aus Pfirsichdosen | 231.1 | Windrad aus Dosen | 165.5 |
| DE | Warmest Hands Cup | 20 | Pokal der wärmsten Hände | 229.6 | Warme-Hände-Pokal | 179.5 |
| DE | Boat for a Glass Sea | 20 | Boot für ein Meer aus Glas | 223.4 | Boot fürs Glasmeer | 165.9 |
| DE | Lizard's First Dish | 20 | Erster Napf der Eidechse | 216.8 | Erster Echsennapf | 161.3 |
| DE | Upside-Down Umbrella | 20 | Verkehrter Regenschirm | 211.0 | Schirm kopfüber | 144.0 |
| DE | Digger Driver's Cushion | 20 | Sitzkissen vom Bagger | 195.0 | Baggerfahrerkissen | 170.6 |
| DE | Pipe Toast Rack | 20 | Toastständer aus Rohr | 194.3 | Toasthalter am Rohr | 174.4 |
| FR | Adding Machine Roll | 20 | Rouleau de machine à calculer | 260.9 | Rouleau de calcul | 150.4 |
| FR | Ice Tongs in Sleeves | 20 | Pince à glace habillée de laine | 255.6 | Pince à glace en pull | 173.7 |
| FR | Boat for a Glass Sea | 20 | Bateau pour une mer de verre | 253.7 | Canot, mer de verre | 169.1 |
| FR | Peach Tin Windmill | 20 | Éolienne en boîtes de pêches | 250.2 | Éolienne en fer-blanc | 183.6 |
| FR | Nuts and Bolts Draughts | 20 | Dames en écrous et boulons | 242.0 | Dames en boulons | 156.7 |
| FR | Lizard's First Dish | 20 | Première écuelle du lézard | 228.2 | Écuelle du lézard | 145.9 |
| FR | Gran's Seed Tin | 20 | Boîte de graines de Mamie | 225.3 | Boîte de Mamie | 131.7 |
| FR | Warmest Hands Cup | 20 | Coupe des mains chaudes | 223.7 | Prix Mains chaudes | 164.9 |
| FR | Sundial for Two Suns | 20 | Cadran pour deux soleils | 210.1 | Cadran à deux soleils | 180.5 |
| FR | Dust Goggles | 20 | Lunettes anti-poussière | 207.9 | Lunettes de mineur | 168.1 |
| FR | Order Bell | 20 | Sonnette de commande | 205.8 | Cloche de cuisine | 151.2 |
| FR | Digger Driver's Cushion | 20 | Coussin de l'excavatrice | 204.5 | Coussin de cabine | 156.1 |
| FR | Rail Lantern | 20 | Lanterne du bastingage | 204.4 | Lanterne de bord | 147.9 |
| FR | Pocket Thermometer | 20 | Thermomètre de poche | 202.4 | Mini-thermomètre | 158.2 |
| FR | Rig in a Bottle | 20 | Plateforme en bouteille | 199.9 | Plateforme en fiole | 163.3 |
| FR | Breakfast Shovel | 20 | Pelle du petit déjeuner | 193.2 | Pelle du petit-déj | 146.8 |
| DE | For Whoever Comes Next | 21 | Für alle, die nach uns kommen | 271.9 | Für die Nächsten | 153.9 |
| DE | Off the Beaten Path | 21 | Abseits ausgetretener Pfade | 259.1 | Abseits der Wege | 158.3 |
| DE | A Friend in Old Town | 21 | Eine Freundin in der Altstadt | 258.0 | Freundin in der Altstadt | 213.3 |
| FR | For Whoever Comes Next | 21 | Pour ceux qui viendront après | 268.8 | Pour les suivants | 153.0 |
| FR | Clear as Day | 21 | Clair comme de l'eau de roche | 267.6 | Clair comme le jour | 173.5 |
| FR | Everyone Got Home | 21 | Tout le monde est bien rentré | 264.8 | Tous bien rentrés | 157.4 |
| FR | Million-Cube Planet | 21 | Planète à un million de cubes | 260.8 | Planète millionnaire | 179.6 |
| FR | Postcards From Verdance | 21 | Cartes postales de Verdance | 257.7 | Cartes de Verdance | 176.3 |
| FR | A Friend in Old Town | 21 | Une amie dans la Vieille Ville | 254.5 | Une amie en Vieille Ville | 213.6 |

I also checked the newer catalogues at `14b4dc0609`. All 54 guarded source values still match. The new finished-favour entries use the existing Codex tiles and detail labels. Changes to the underlying base names therefore follow through to those entries.

## Repeating the check

1. At this revision, use `locale/de.po` and `locale/fr.po`. Look up the source field in the empty gettext context. Preserve accents, nonbreaking spaces and case. Repeat with the matching `was` → `now` rows applied. For an integrated build run `python3 tools/polish_words.py --check`, regenerate the catalogues via the usual extraction step and compare the resulting entries.
2. Read `ui/fonts/barlow/Barlow-Regular.ttf`, `Barlow-Medium.ttf` and `Barlow-SemiBold.ttf` as mapped by `ui/ui_theme.gd:27–54,75–79,98`. For each string I mapped Unicode through the font cmap, summed hmtx advances and the two GPOS kern lookups (pair and class X advances), then multiplied by font size / 1000. All three faces have zero extra tracking in these rows. I compared unrounded widths and displayed one decimal. For example, at 20 Regular “Taschenthermometer” is 188.4 with kerning and 189.7 without it. Font hinting, shaping, fallback symbols and actual minimum sizes can change a tight result by a few pixels.
3. Use `ui/settings_panel.gd:26`, `autoload/Settings.gd:87–89,302–309,826–830` and `ui/readable_ui.gd:64–69,93–113`. Divide 1280 and 720 by interface zoom. For a maximum-text run use `round(max(12, base) × min(1.30, 1.50 / zoom))`, half up. Do the ordinary 100% text run at factor 1. Compare in local pixels before common parent scaling. The two sizes do not multiply freely.
4. In Godot, switch between both languages with the panels open. Inspect the right edge of a full treasure shelf at UI 125%, the first three achievement columns at 110%, the smallest French CD tiles and the touch remote. Check Grommet-00 on both notice boards. These are pending visual checks.
