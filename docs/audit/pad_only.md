# Greenfall on a controller

Source review of `31e8c85eb` for the three yard games, twelve races, twenty favours and the Locker’s robot designs. I found a controller route to every required action in these features. I did not run Godot or use a physical pad. Button names below use the default Xbox layout. The move and look sticks exchange roles with Swap sticks.

## Findings first

| Finding | What to expect on a pad | Evidence |
|---|---|---|
| The yard guide promises an early exit that the game does not offer. | A starts play at an available board. A second press at the board cannot end it. Move away from the line to leave without a score. This discrepancy affects keyboard players too. The guide could say “Use the board to start. Walk away from the game to leave early.” | `docs/YARD_GAMES.md:16`, `planet/games/yard_games.gd:245–252,306–329` |
| The boat can still accept an unprompted step-off. | During a race the boat hides its step-off prompt. Away from higher-priority interactions, A below 3 m/s can still call the dismount handler. Losing the ride ends the race. Verify this with a pad and decide whether the hidden action should remain available. | `planet/planets/tidewell/mail_run.gd:366–370,382–396`, `scenes/slice_orbit.gd:639–642`, `story/interactables.gd:123–129`, `planet/races/races.gd:565–578` |
| A has two jobs. | An interaction, a carried bale or a nearby loose bale can take priority over a hop. Put the bale down with B and move clear before hopping or gliding. If mounted, A gets off the sled first. | `player/patch.gd:395–418,848–855,1702–1722`, `player/vehicle.gd:154–173` |
| Some shortcuts belong to a single device. | The forward-key double tap boosts. Hold the left stick button while moving for the same boost, or tap it with toggle boost enabled. The Locker’s clickable price tag and detail button have the same action as A on the selected row. | `planet/sphere/sphere_input.gd:146–174,390–391,477–487`, `ui/list_detail.gd:424–441,476–495,508–524,785–817` |
| Board prompts contain a literal keyboard prefix in source. | The HUD recognises the prefix and draws the current interact badge. The translated game, race, boat and cabinet prompts retain the separator in all six catalogues. Throw and glide instructions resolve their action names through the active bindings. | `ui/world_prompt.gd:92–95,253–286`, `story/objectives.gd:1547–1561`, `planet/games/throw_game.gd:35`, `planet/games/yard_games.gd:364` |

The default bindings are in `autoload/Settings.gd:118–131,497–532,548–549,558–586`. Left stick moves, right stick aims the camera, A interacts and B drops a bale. RT scoops. The nearest eligible prompt determines what A does (`story/interactables.gd:94–129`, `player/patch.gd:778–787,1702–1722`). The move and look axes feed `planet/sphere/sphere_input.gd:346–376` and `planet/sphere/sphere_cam.gd:574–588`.

## Yard games and their rewards

Use A at the board with empty hands, once the yard is awake and the ground clear. After a result, use the board again. To leave early, travel more than 11 m from the line for either throwing game or more than 15 m for Beetle Bop. Mounting the sled or flying away also ends play. See `data/yard_games.json` and `planet/games/yard_games.gd:24–25,187–206,227–255,272–315,333–370`. File names below are relative to `planet/games/` unless shown otherwise.

| Game or reward | Controller actions | Source |
|---|---|---|
| Trash Toss | Hold RT or B, aim left/right and up/down with the right stick, then release. If both are down, release both. Moving with the left stick adds some running speed to the throw. Hits and basket bonuses score automatically. RT leaves the right thumb free to aim. | `throw_game.gd:20–40,61–82`, `throw_arm.gd:34–71`, `toss.gd:79–119` |
| Can Alley | Same throw. Aim for the tins. Knockdowns and the spare-ball bonus score automatically. | `cans.gd:75–83,137–151` |
| Beetle Bop | Steer into a raised beetle with the left stick and steer around the ducks. Contact scores. | `bop.gd:26–40,101–135` |
| Throw trash in the world | With trash in the chest, empty hands and the follow camera, hold B, aim with the right stick, release B. The bin accepts a hit automatically. RT alone scoops here. Strong arm increases throw speed automatically after Can Alley. | `free_throw.gd:37–45,56–84,104–132` |
| Glide after Beetle Bop | Press A to hop. Once airborne, press A again and hold, steer with the left stick, release A to stop gliding. The second press must come before the landing window. | `player/patch.gd:848–857`, `planet/sphere/sphere_motor.gd:342–355,396–397` |

## Races

The twelve entries in `data/races.json` share the input path in `planet/races/races.gd`. Use A at an available board. The countdown holds movement until Go. Steer with the left stick, turn the view with the right stick and press the left stick button to boost. Crossing a boost mat refills charge. On foot A also hops away from interactions. See lines 218–239, 260–275, 351–369, 396–415, 470–480, 513–526 and 663–672.

| Events | Entry and driving | Finish |
|---|---|---|
| Town Dash, Sandstorm Run, Double Shift | A starts on foot. The chase gives a head start. Follow the marked gates, including both laps on Double Shift. | Cross the line after the last gate. |
| Ring Road, Dune Slalom, Ice Ring, Night Express | Own a sled. A at the board mounts it automatically. The chase, grip changes and weather need no additional input. | Drive through the gates in order, then over the line. |
| Stone Arch Run, Grand Regatta | Finish the mail round. Use A to take the wheel and A at the board while aboard. Win Stone Arch Run first for Grand Regatta. The stronger boost uses the same button. | Pass the arches in order and cross the line. |
| Flag Hunt, Frost Flags, Lost Buoys | Start the first two on foot. Take the mail boat to Lost Buoys. Steer close to each flag or buoy in any order. | Return to the line before time runs out. |

The race checks position and ride state (`races.gd:529–607,634–655`). Staying more than 45 m off course on foot, 70 m on a sled or 110 m by boat for over seven seconds abandons the race (`races.gd:29–30`). A dismounts the sled. See the boat exception above. Finish, timeout, prize and return are automatic. Wait for the result phase to close, then use A at the board to retry (`races.gd:693–758`).

## Favours

After the story, move to a handle or object with the left stick. A uses the nearest available one. Carrying a favour prop uses that favour’s own controls. B is for an ordinary bale. Walk away to leave and come back to resume. Individual jobs can put down a prop when interrupted.

### Anvil

A first reads the note. A at the back of the bench repeats it. The three front handles each take A. The columns below follow the handle order in `planet/planets/anvil/fun/favour_words.gd:38–57`. See also `fun_part.gd:68–76`, `favours.gd:150–215` and `favour_rules.gd:52–102` in that folder.

| Site and job | A at handle 1 | A at handle 2 | A at handle 3 |
|---|---|---|---|
| 4 · paving stones | Add two | Remove one | Add five |
| 6 · model barges | Swap first pair | Tie up in increasing length order | Swap last pair |
| 8 · vine | Take a cutting | Water it | Tie it to the cane |
| 9 · supper bell | Back 15 minutes | Ahead one hour | Ahead 15 minutes |
| 11 · kettle | Fill the large can | Pour into the small can | Empty the small can |
| 14 · flues | Sweep left | Close or reopen the damper | Sweep right |

### Rime

A at the red pennant reads the note or the finished job’s thanks. The first use of an unstarted stand also reads the note. A at a stand then makes one move. See `planet/planets/rime/fun/piece.gd:196–199`, `favours.gd:185–204,248–295`, `favour_rules.gd:28–81` and `favour_words.gd:28–47`.

| Site and job | Controller actions |
|---|---|
| 1 · ducklings | A at an outer stand picks one up. A at the centre tub puts it down. Repeat for the other duckling. |
| 3 · ferry lamps | A flips that lamp and each adjacent one. |
| 6 · bean pots | A passes a pot from the current stand to the next, wrapping from 3 to 1. |
| 9 · crates | A lifts the top crate. Move to a legal stand and use A to place it. |
| 10 · supper | A at the stands packs bread, soup or carrots. The order is bread, carrots, soup, bread. |
| 14 · vanes | A turns the selected vane a quarter turn until aligned. |

### Tidewell

A at the board opens the note or drawing. A radio call can also open a job. Scroll a long note with the D-pad or move stick. A, B or Menu closes it. See `planet/planets/tidewell/fun_favours.gd:197–198,272–324`, `fun.gd:343–346,379–386`, `fun_favours_play.gd:117–125` and `ui/document_view.gd:107–110,134–136,159–162`. Each source below is in `planet/planets/tidewell/`.

| Job | Controller actions | Source |
|---|---|---|
| Harbour call | A cranks the horn. A at a bottle adds water or empties a full one. Crank again to check all five. | `fun_favours_bottles.gd:57–75,94–112` |
| Crab | Walk in front of it, follow its turns, then approach and use A each time it waves. A can wave again after it gets home. | `fun_favours_crab.gd:93,210–232,256–268` |
| Sea mark | A lifts a piece. Walk around the pile to set the direction of the weight. A at the base stacks it, or removes the top piece with empty hands. | `fun_favours_seamark.gd:62–71,96–137` |
| Sign | A takes, changes or returns a stencil. A dips it into a pot. A prints or paints over one space. Dip again for every print. Return the stencil and use A at the post to hang the full sign. | `fun_favours_sign.gd:49–63,99–120,138–167` |
| Pipe | Follow the wet branches. A turns a wheel, lifts the tub or shuts the exposed valve. | `fun_favours_pipe.gd:66,133–146,172–203` |
| Lantern | A turns each table. When the shadows form one picture, walk up to the matching card and press A. | `fun_favours_lantern.gd:34–37,62–65,73–95` |
| Terns | Stop moving inside each ring. For the second, step away from the post within the ring so Lumi faces away. Camera rotation alone does not set his facing. For the third, use A at the box to take or return sardines. Each bird settles automatically. | `fun_favours_terns.gd:78,150–207,258–288`, `player/patch.gd:1090–1091` |
| Phone | A opens a locker, chest or oven. Once three pieces are found, A answers the phone, including repeat calls. | `fun_favours_phone.gd:71,120–146,165–180` |

## Locker robot colours

| Action | Controller route | Source |
|---|---|---|
| Open and leave | A at the built cabinet at home or a far base. B or Menu closes. A activates a focused Close button. | `systems/camp/locker_cabinet.gd:39–43,85–91`, `planet/sites/far_yard.gd:825–840`, `ui/locker_panel.gd:122–153` |
| Choose Robots and a type | LB or RB steps through open tabs. Move down to the type buttons, use the D-pad or move stick, then A. Researched local types and types already in the fleet can appear. | `ui/locker_panel.gd:304–317,337–360`, `ui/locker_editors.gd:23–29,74–100` |
| Browse and preview | From an item row, left/right changes category and up/down previews items. The list skips empty categories. The previous/next arrows show the same designs as walking the list. | `ui/list_detail.gd:276–302,355–372,396–441,508–524`, `ui/locker_list.gd:27–35,187–192` |
| Apply or restore a design | A on an available row applies a Look, Paint or Glow to the type. Select Stock for Look or Glow, Plain for Paint, then A to restore. In Parts, A unlocks and equips, wears an owned part or removes a worn part. At tier zero, the preview shows how a design will look after the first upgrade. | `ui/locker_editors.gd:65–72,155–252`, `ui/list_detail.gd:785–817`, `systems/robot_design.gd:73–103` |
| Rotate, zoom, scroll | Move the right stick horizontally to turn the preview. RT zooms in and LT zooms out. Move the right stick vertically to scroll a long detail pane. | `ui/locker_studio.gd:51–75`, `ui/model_preview.gd:16–29`, `ui/list_detail.gd:126–133`, `ui/pad_scroll.gd:21–34` |

## Checks still worth doing with a pad

At 1280 × 720 and large UI scale, open a far Locker, change robot types, cycle every category and equip a glow. Repeat with Swap sticks. Check that focus stays visible after the rows rebuild. In play, try the first throw with RT, repeat with B, and test A at the edge of a board’s reach. Verify that a slow boat near the start line gives the intended exit behaviour. These checks depend on actual focus geometry and input timing.
