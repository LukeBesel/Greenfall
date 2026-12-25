# Greenfall Roadmap

**Game-wide rule for every contributor.** Treat each playthrough example as a test case for a wider problem. Find every place the same behavior occurs, fix the shared cause where possible and verify the example plus a different case. Apply this to every feature, screen, input method, base and planet where relevant. Start on Verdance. Record coverage, exceptions and remaining checks in the [handoff](HANDOFF.md#how-to-verify-a-shared-fix).

See [the latest checkpoint](HANDOFF.md) for the playable builds and the remaining work. Start with the [Garden Row blocker](HANDOFF.md#start-here--garden-row).

## New opening and customization requests

- Let a new player choose their name before the crash film. Make the choice skippable and preserve existing names and Continue.
- Show the physical Locker at the landing base and teach how to find it. One place changes player identity, Lumi, Juno and the actual working fleet. Keep the receiver for music. Offer a few starter choices, then discover paints in the world like CDs. Keep earned and equipped items across reloads.
- Turn the open throw-in box into a futuristic incinerator powered by Lumi’s core. Keep the familiar throw, quick payoff, accessible controls and automatic delivery. Check every upgrade and multiple bases.
- Continue a game-wide futuristic visual and usability pass after the original walkthrough. Codex owns presentation and integration. See [Fable’s independent engineering queue](FABLE_QUEUE.md).

## Mac playthrough notes · December 13

Lucas paused his Verdance playthrough because he could not find the way to Garden Row. These are open observations and design requests. Start native verification with navigation and teach each new feature during play. For the Linux replay evidence and Mac coverage gaps see [the handoff](HANDOFF.md).

### Juno acceptance checks after the map update

- Keep the named planet and current base area separate. Each row shows the number of cleanable land hexes left and the percentage **remaining**. The area follows Lumi even if the camera moves. Pan into a different base, then walk there and compare. Retest after a crew sale, a tile clearing, a save reload and a return flight.
- Show the active goal separately in gold. A four-hex job reads 2 / 4 after two eligible clears. Clearing outside its region changes the world count without moving that goal. Travel at 15% uses the campaign base areas. Never substitute the entire world denominator or count water. Use live totals because an older save can have a different map.
- Dirty land has a translucent cyan fill. Eligible work has a gold rim. Clean land is clear, without a grid or checkmarks. Test the last dirty tile of two disconnected orders at minimum zoom. A player pin stays cyan and takes priority over nearby markers.
- While a robot builds, check the countdown at one second and on Continue. Release should have no fraction from the parent mission. Juno should offer useful local work while waiting, never a second purchase at the occupied Bay.

### Next Mac walkthrough · use a build containing the Parts Finder and 15% travel changes

1. In Juno Command set a flag with R, move it and clear it with Shift+R. On a controller toggle with D-pad up. Compare the personal pin, home icon, yellow goal and grouped robot counts while turning near a busy base. Make sure a USB clue leaves your own flag intact.
2. See if you can discover the Night Ferry trail without a guide. Read the locked Trail Finds hints in the Codex. Look for mint lights near the Garden Row road around 110, 285 and 475 m from Landing Yard. Check Juno’s extra 40 m of range, the one-time 30 Parts fare and the Fog Radio’s 20% better chance of finding Parts in electronics and metal after Continue. Look 650 m from Landing Yard for Ferry blue paint. Clear the area with a robot and return after Continue. Pick up the can with Lumi and equip it at the Locker. Check that the rewards apply in any order.
3. After the first CD and bridge repair, look for the pink USB drive outside Landing Yard. Follow it to the actual song and watch the automatic flag clear. In open dirty country face a scrap beetle with Scoop equipped. Two free tosses should earn five Parts once. Confirm neither diversion interrupts the main route.
4. Continue an old save with an active rare signal. Walk to Garden Row. No buried-part invitation, detector or dig prompt should return. Open Juno Command and listen for one short sound. Look for the scan, dirty hex tint and world count. Clean a hex outside the goal and check the tint disappears. Repeat with reduced motion and effects muted.
5. Leave a Scoopie near Lumi and one far away. Neither should find Parts or advance paint discoveries. Build one Parts Finder, close the Bay and return after a minute to release it. Try ordering a duplicate at another Bay. Check after Continue that it searches fresh junk without clearing it. Confirm a local base adds two Parts to its next find.
6. Leave each of the first four worlds at 15% with the required drive. Follow the return cards for any tools skipped at 25%, then continue through the last street on each planet. Record the first confusing instruction and the previous goal.

Start on the East Bank during “Walk to Garden Row”. Check whether a new player reaches the west ramp, follows the road and recognizes the Windpump without opening a guide. The amber bearing should name Garden Row when space allows, with the remaining distance to the pad. Turn around and check the cyan house points back to Landing Yard. Check the house and amber diamond when they align, and compare crew dots against Juno Command within 55 m. Trigger a delivery, then resume the walk. The scale must never inherit the town name. Repeat with a radio line and a personal waypoint. Check Command view both within and beyond tower range.

For a second check, leave two Skimmers working while repeatedly walking away and back. Look for lost cargo, duplicate shore boxes and robots freezing mid-job. The automated replay still shows a small difference between continuous and intermittent visibility. Also retry Continue near 15% cleanup after new construction and revisit a previously flown-to town. Record hardware, build ID, save age, actual route and any confusing turn in [HANDOFF](HANDOFF.md). Leave each box open until its full acceptance check passes.

### Walkthrough checklist

- [ ] **Title screen** — Refresh the opening visuals using the warm Old Town waterfront and Lumi references. Remove the version and “Made with Godot” line from the menu.
- [ ] **Settings** — Give each tab its own Reset to defaults button. Reset only the current tab.
- [ ] **New Game on Mac** — The opening runs very roughly. Measure stalls from Play through the first controllable frame on a Mac.
- [ ] **Loading** — The whole screen appeared to freeze. Keep visible activity going during long steps and show actual progress.
- [ ] **Intro** — Check for animation glitches and abrupt jumps during the opening sequence. Improve the explosion and crash landing sounds.
- [ ] **Camera** — Rotate beside the crafting table and other nearby props. Keep Lumi visible without jolting the camera upward.
- [ ] **Cargo meter** — With 16 / 17 displayed, the fill and marker look misaligned. Check both 16 / 17 and full capacity, including how overfill is shown.
- [ ] **Deposit square** — Make the garbage drop-off easy to spot with a glowing green border.
- [ ] **Base boundary** — The yellow hex line cuts through the Old Town base. Show the outer border only and keep the interior clear.
- [ ] **Music** — Announce an autoplaying discovery with “New CD found — playing now!” Keep the message accurate when a disc doesn’t start.
- [ ] **Baling** — Show “Right-click or C to bale” wherever the default prompt currently mentions only C.
- [ ] **Bot Bay** — Scoopie shows its back in the build preview. Open every robot preview facing the player so its face is visible.
- [ ] **Juno’s guidance** — Every time a main or side quest prompt directs the player somewhere, have Juno shine a beam on the exact spot to interact with. Repeat the cue whenever the prompt returns. For example, both “Build a second Scoopie” and “Build a Haul Bug” should light up the Bot Bay’s build station.
- [ ] **Persistent goal text** — The goal text keeps disappearing during play. Keep the current goal and its instructions visible until the player completes it or switches goals, including while brief messages appear.
- [ ] **Stuck forward movement on Mac** — Lumi kept walking after the player released the forward key, then stopped on his own. Prioritize reproducing this loss of control. Check normal movement, opening and closing menus, and switching away from the game while holding the key.
- [ ] **Meeting Juno** — When Juno joins, show the player how to open his companion menu from play and return to Lumi. Give a short walkthrough of how to choose a collected CD, control playback and adjust music volume. If the collection is empty, explain where the first CD will appear.
- [ ] **First Haul Bug balance** — The Haul Bug feels overpowered immediately after purchase. Compare deliveries per minute, earnings and how much useful work remains for Lumi before and after adding one unupgraded Haul Bug to the same crew.
- [ ] **Bot navigation around base equipment** — Bots repeatedly drive through the Bot Bay, workstations and trash bin. Check that they steer around solid equipment, approach the bin from an accessible side and finish deliveries without getting stuck.
- [ ] **Hex highlights** — Give each hex a blue glowing border while a Scoopie actively cleans it. Show a yellow glowing border around the hex Lumi occupies. Keep both borders clear of base interiors.
- [ ] **Camera jitter during turns** — The camera feels jumpy even at moderately quick turning speeds. Compare slow and brisk turns in open space and near obstacles to distinguish this from the upward jolt at the workbench.
- [ ] **Unnecessary yellow waypoint** — At 8/10 on “Clean 10 hexes,” a yellow diamond floats near the base even though there’s no specific destination. Keep the goal and progress visible. Show the diamond only when the player has a reason to go to that exact spot.
- [ ] **West Bank hexes** — When a goal calls for cleaning the West Bank, show which hexes count before the player starts cleaning. Give the eligible area a subtle glowing outline and a “West Bank” label visible from the play camera. Keep Lumi’s yellow border and each Scoopie’s blue border easy to distinguish.
- [ ] **Light square around bots** — Remove the visible square of light around each bot during gameplay. Keep the blue outline on the hex a Scoopie is cleaning.
- [ ] **Early goals for Lumi** — Lucas reached the first bots without seeing a goal to upgrade Lumi. The pace feels good so far. Reorder early goals to make personal upgrades a bigger part of the opening. Give Lumi a clear reason to upgrade, then let the player use that new ability to recover materials for a bot. For example, stronger lifting could let Lumi salvage a heavy item for Scoopie parts. Keep the time to the first bot about the same.
- [ ] **V-key lens view** — Pressing V shows the inside of Lumi’s head and obstructs the view. Check that the player can see the world clearly when entering lens view, looking around and switching back.
- [ ] **High priority · Wend Bridge comes too early** — Lucas had cleared about 10 hexes and barely explored town when the game sent him on a long walk to an easy repair. The starter route requires just 1% of the West Bank and 25 parts. Revisit both the first bridge prompt and repair eligibility. After 10 hexes, keep the next goals local. Upgrade the Bot Bay, expand the crew and explore town through smaller cleanup milestones toward roughly 100 hexes. Playtest that number before settling on it. Give the crew a concrete reason to cross before sending Lumi there.
- [ ] **High priority · Why Lumi stays and cleans** — Establish both goals after the crash. Lumi needs parts to get home and chooses to bring Verdance back to life while stranded. Let Juno explain how each big job helps. Show a street coming back to life and a crew that can keep restoring it when Lumi leaves. Connect the eventual bridge trip to a specific lead on a part for the journey home.
- [ ] **Finding the main base** — At Wend Bridge, Lucas couldn’t tell which way led back to Landing Yard. Whenever Lumi is away from the main base, show a home icon with direction and distance in meters, even when the base is behind the camera. Consider a slim compass at the top of the screen with icons and distances for discovered landmarks. Keep home readable when markers overlap. Check that a player can walk back from the bridge without opening the map.

- [ ] **Spotting workers** — Keep a small marker above every visible bot during normal play so players can follow the crew moving, cleaning and hauling through clutter. Leave the bot and its work visible. Avoid square borders and overlapping labels.
- [ ] **Teach bot commands** — Lucas reached the river objectives without learning how to use Juno. Before the first district goal, have Juno guide the player through a real assignment with their first Scoopie. Show the current key for Command view, drag to pan, identify the named section and its boundaries, click a hex, watch the bot respond, clear the selection and return to Lumi. Teach how to drag a specific bot and adjust crew counts when a second cleaner joins. Explain that Haul Bugs follow bales automatically.
- [ ] **Juno swarm upgrades** — Build on the existing zone controls. Let players highlight an area for a coordinated cleanup and upgrade Juno to cover larger areas. Preview the reach of each upgrade and show which bots respond.
- [ ] **Stray directional arrows** — Remove the pointing arrows that appear intermittently with no clear destination. Keep Juno’s deliberate guidance tied to a specific task and clear it when the destination no longer applies.
- [ ] **Wildlife returns after section completion** — Lucas saw a deer while most of the town was still covered in trash. Keep wildlife out of unfinished areas. Bring animals back locally only once a larger, connected section is fully cleared and restored. Clearing a few scattered hexes should never trigger their return.
- [ ] **Clean from town outward** — Bots wandered across Wend Bridge while nearby streets still needed work. By default, clear the closest reachable blocks around town first, then expand into adjacent blocks. Opening the bridge alone shouldn’t draw the crew away.
- [ ] **Follow and show the active cleanup area** — When a goal names a district such as the East Bank, automatically send available bots there, respecting the player’s manual orders. Label the district and outline the hexes that count in both Lumi’s normal view and Juno’s Command view. Resume local cleanup when the goal is complete.
- [ ] **Juno signal range** — Command view reveals too much at the start. Let the player zoom far out from the start. Reveal terrain, hex status and targets only inside Juno’s current signal radius. Panning and zooming must preserve that boundary. Show the current signal boundary and let upgrades expand the visible area in stages until the whole planet is navigable. If a goal is beyond range, indicate its direction without revealing the whole district.
- [ ] **Juno Command view · robot count controls on Mac** — Lucas reports the count controls don’t respond. Screenshot shows one painted hex, three cleaners, two haulers, “Robots here: all 3” and “1 on the way, 0 working here.” Test the on-screen buttons and keyboard shortcuts separately. Minus should immediately change the requested count to 2 of 3, then plus should restore all 3. Make the upper limit clear and distinguish requested cleaners from arrivals.
- [ ] **Base visibility** — The small square base blends into the surrounding streets. Try soft, continuous lighting along its outer edge so players can spot it at a distance in both normal play and Juno’s Command view. Keep the interior clear and make the perimeter distinct from the green drop-off square and the blue and yellow hex borders.
- [ ] **Bot Bay expansion** — Lucas could build a larger crew without upgrading the Bot Bay. Make expanding the Bay an explicit early goal and require that upgrade to unlock additional slots beyond the starter crew. Show the current and upgraded limits by role before purchase.
- [ ] **Announce new bot slots** — Lucas missed that more bots were available. When the Bay expands, have Juno announce how many slots opened and light up the build station. If the player still needs materials, show what’s missing and give one clear cue when they can build the next bot.
- [ ] **High priority · Make Lumi worth upgrading** — Once the crew was working, Lucas saw little benefit in upgrading Lumi. Give personal upgrades an immediate payoff players can feel on their next run and a lasting role alongside automation. Try letting Lumi lift a wreck to open a shortcut for haulers and salvage rare parts. Compare spending the same amount on Lumi or another bot and check whether players can explain when they’d choose each.
- [ ] **Early music variety** — Lucas had only two songs and was already tired of the repeats. By the time Lumi finds the first CD, give Juno at least three distinct, replayable tracks including the Greenfall main theme, “Sunbaked” from the first CD and one more song. Check that all three appear in the player and rotate through the opening playlist before repeating. A scratched, single-use CD doesn’t count.
- [ ] **Hex outlines climbing cars** — The hex border runs vertically up the sides of cars. Keep the outline on the ground beneath vehicles and let cars hide any part of the line they block from view.
- [ ] **Show the current section** — Pair the base name with Lumi’s current section in the existing location display, for example “Landing Yard · East Bank.” Update the section when Lumi crosses the river. In Juno’s Command view, label and outline each section in signal range even without an active district goal. Use the same names and boundaries that determine which hexes count toward goals.
- [ ] **Pan and select in Juno’s Command view** — Drag the map to move the camera. Click individual hexes to select work areas. Allow a little pointer movement during a click, especially on a trackpad. Panning should never assign work or change a selection.
- [ ] **Upgrade Juno’s selection radius** — Start with one hex per click. Let upgrades select a wider patch in one click, for example five nearby hexes total. Preview the affected hexes before confirming and keep single-hex selection available.
- [ ] **Direct a specific bot** — Click a bot’s dot to select it or drag the dot onto a destination. Preview the route and send that exact bot on release. Keep the camera still during the drag and explain unreachable destinations without changing the bot’s existing assignment.
- [ ] **Slow movement on Wend Bridge** — Lumi feels unusually slow while crossing. Compare speed on the approach road, both ramps and the bridge deck in both directions with the same load and movement input. Check that crossing the bridge preserves normal walking speed.
- [ ] **Restore base surfaces and streets** — In Landing Yard, large puddles and rust patches remain after nearby trash is gone. As the local section clears, drain standing water, restore rusted metal panels and equipment, repair cracked pavement and refresh street markings. Check the transformation from the same camera angle at the base and on the surrounding streets.
- [ ] **Keep both currencies visible** — Whenever the HUD shows blue cubes, also show the gold gear icon and current Parts balance, including zero. Keep both totals readable after pickup notifications fade.
- [ ] **Early gear shortage** — Lucas had enough cubes but earned too few gears (Parts) to keep pace. Compare when each currency covers the next bot or upgrade after the first Haul Bug. Track how long the player waits on Parts alone and how many Parts Lumi can find while exploring to close the gap.
- [ ] **Try a Scanner Bot before the Skimmer** — Test Scoopie → Haul Bug → Scanner Bot, then introduce the Skimmer when water cleanup matters. Let the Scanner Bot locate and collect hidden Parts automatically. Keep the first scanner affordable during the shortage and give Lumi a reason to seek out especially valuable finds.
- [ ] **Find Lumi in Juno’s Command view** — Mark the player’s position with a high-contrast Lumi icon that stands out by shape and size among the worker dots. Keep it readable at every zoom level, even when the crew clusters around Lumi.
- [ ] **Grow the Scoopie fleet first** — Test adding several Scoopies while keeping the Haul Bug count relatively steady. Let the player see when bales actually start piling up so they can decide when another hauler is worth buying.
- [ ] **High priority · Give Lumi a job while the crew works** — Teach gear hunting early. Let Lumi find and collect hidden Parts while the crew earns cubes, then spend those parts on more bots. Make scanner upgrades a priority. Start with the Detector Coil and try upgrades for narrowing the search area, spotting more valuable Parts and scanning more often. Keep valuable finds worth pursuing even if a Scanner Bot handles routine salvage.
- [ ] **Give players regular upgrade choices** — During automated cleanup, offer useful decisions between improving Lumi’s scanner, expanding the Bot Bay and upgrading the crew. Show the benefit of each purchase and give the player a nearby opportunity to use it. Check for stretches where the only thing to do is wait.
- [ ] **High priority · Finish one bank before moving on** — The bridge opens at 1% West Bank cleanup, then the game asks for 2% on each bank, sending Lumi west again after the East Bank. Put the required west-side work before the crossing, credit progress already earned by Lumi and the crew, then lead from the East Bank to the next story objective. Give any later return a new purpose.
- [ ] **Juno scans for hidden Parts** — Lumi finds and collects Parts without digging. Try having Juno’s scan briefly highlight a small search area around each nearby find. Test revealing the exact spot as a scanner upgrade. Clear the highlight when the Part is collected.
- [ ] **Show bottom-right controls by default** — Keep a compact guide visible throughout play. Add a “Show control hints” toggle in Settings so players can hide it or bring it back. Remember their choice across sessions. Show the current bindings for common actions and update them when switching between Lumi and Juno view. Check that the hints remain readable alongside the music player, goals and pickup messages.
- [ ] **Finish each connected work area independently** — Treat highlighted hexes that share edges as one area. When its last hex is clean, clear the amber highlight, leave the clean ground clear and have Juno announce the area once with a reassignment hint. The crew should automatically clean nearby unmarked hexes, working outward until redirected. Test with two separate patches. Finishing one should leave the other patch and its crew assignments intact.
- [ ] **Distinguish completed hexes in Juno view** — Remove cyan fill and outlines as each hex is cleared, even while the rest of a marked area stays amber. Zoom out until both banks are visible and check that a single unfinished hex stands out among clean ones without obscuring bot markers.
- [ ] **Zoom farther out and navigate smoothly in Juno view** — Let players pull back well beyond the two-bank view, pan by dragging, zoom toward the pointer with a mouse wheel or Mac trackpad and recenter on Lumi. Keep zoom separate from signal range and the size of a work order. At the starter level, zoom all the way out and pan across the signal edge. Check that distant tiles stay hidden and no drag places an order. Upgrade signal and repeat at the same zoom. More terrain should appear while the selected work area stays unchanged.
- [ ] **Line the shore with Skimmer bales** — Have Skimmers leave garbage boxes in evenly spaced rows that follow beaches and riverbanks. Check a curved shoreline with multiple Skimmers working together. Each box should sit on dry ground within reach of a Haul Bug, clear of other boxes and bridge entrances.
- [ ] **Clear discarded appliances when land recovers** — Grass and flowers grew around a discarded stove beside Lumi on the shoreline. The HUD showed “Walk to Garden Row” at 2.0 km as WREN mentioned the Windpump’s spare lift coil. Check which hex owns the appliance and whether it was marked clean. Verify that bulky junk clears with its hex for both Lumi and bot cleanup and stays gone after leaving, returning and reloading.
- [ ] **Have Juno guide the walk to Garden Row** — When “Walk to Garden Row” appears 2 km away, have Juno project a few arrows along the walkable route at each turn. Keep a distinct destination icon and remaining distance on the top compass alongside smaller icons for discovered bases and landmarks. Test turning away and missing a turn. The marker should stay readable and the arrows should guide Lumi back to the route, then disappear on arrival or a goal change. In Juno view, show the same destination, base and landmark icons plus route arrows from Lumi. When the goal is beyond signal range, point toward it at the edge with its distance and keep unexplored terrain hidden. Check alignment while panning and zooming.
- [ ] **Remove redundant Garden Row distance boards** — In Landing Yard at 6.4% clean, the large “Garden Row 1.5 km” board stands in open trash and repeats the objective HUD. Review the 250 m roadside markers in `planet/sites/coast_mileposts.gd`. Remove these repetitive boards as Juno and the compass take over navigation. Walk the route both ways and check that any remaining signs make sense at visible junctions.
- [ ] **Give natural shores room for beaches** — Set ordinary buildings back from the water. Vary the width of the beach, with wet sand at the waterline giving way to dry sand, stones and patches of dune grass. Reserve buildings at the water’s edge for intentional waterfront sites like boathouses and working quays. Walk the shore before and after cleanup and check that Lumi and Haul Bugs can reach Skimmer bales.
- [ ] **Use the Rare Part Signal diamond as the waypoint reference** — Lucas liked the small outlined diamond with a central dot and “47 m” directly underneath. Colors can vary by target type. Keep each category consistent across views and distinguishable by icon or label as well. Reuse that compact style for Garden Row and other tracked bases, objectives and areas in gameplay and Juno view. Anchor the marker to the destination and update the distance from kilometres to metres as Lumi approaches. Test with Garden Row 1.7 km away and a rare part nearby. Keep both targets distinct and their labels readable when they line up.
- [ ] **Playthrough blocker · Find Garden Row without outside help** — Lucas stopped because he could not tell where to go. Start at “Walk to Garden Row” with the Windpump lift coil clue and 1.5–2 km remaining. Test walking away, turning a corner, following a Rare Part Signal and returning from Juno view. Keep the route recoverable through each interruption. At the destination show the exact object and next action. See the earlier guidance, distance board and diamond notes.
- [ ] **Make visiting Juno part of play** — Give Juno a playful companion menu with his live reactions, music, skins, hats, glow and upgrades. Try a clearly labelled button in Juno view. Keep general game settings separate. On meeting him, guide the player through one fun change, show the result and teach how to come back.
- [ ] **Teach music when the first CD turns up** — Explain that this is music from before the disaster and Juno can play it. Show the song title, how to listen, switch tracks and find it again. If found before Juno joins, keep the disc and revisit it when he arrives. Explain that intact discs can be played again.
- [ ] **Explain broken CDs before playback** — On the first damaged disc, have Juno say “I can play this one just once. Want to hear it now?” Offer Play now and Save for later. Mark one-use discs in the library. Check that opening the menu, declining, automatic track changes and reloading never spend an unused play. Explain what happened once it is used.
- [ ] **Introduce the Codex through a discovery** — When the first entry unlocks, use the actual find to explain the Codex as a book of things Lumi discovers. Show the current button, open the new entry, explain how to find it again and return to the same goal. Make later discoveries easy to revisit without repeating the lesson.
- [ ] **Explain Keepsakes and investigate the blank album** — The Mac screenshot shows Verdance, “Before only”, zero photos, a blank beige BEFORE panel and a slider. Verify the original view loads or show a useful empty state. Explain how taking a photo differs from unlocking restoration pictures. Teach the first photo, where to view it and when the after image unlocks. Enable comparison when both pictures exist. Check after reload.
- [ ] **High priority · Teach every system as it becomes useful** — Audit the whole game from a child's first playthrough. For every new action, screen, reward and goal, give one short instruction in everyday language. Show why it matters, point to the actual target or control, let the player try it and acknowledge success. Keep the next step visible. Let players replay help, recover after a wrong turn and resume without stacked prompts. Cover optional features and later unlocks too. Use the handoff checklist to track gaps.

## Active route · December 11–13

Start a [fresh Mac playtest](../qa/verdance_opening.md#fresh-start-from-the-mac-zip)
and time the first Scoopie, then the first Haul Bug sale. The scripted
opening reached the Scoopie at 6.8 game minutes. Compare the first
player’s timing and number of Perfect presses before tuning costs.
The same pack reached ten clears and the Workshop at 17 game minutes
with a driver working from block four.

At Lake Light, [check the extra driver](../qa/verdance_reach.md#when-a-driver-has-already-claimed-the-last-bale).
The [scripted return to Crane Court](../qa/verdance_reach.md#keeping-the-fairground-load-through-the-next-trip) verified the 12-bale sale. Check the player’s view of the flight, the Tank Hill arrival and the Cradle transmission next. Check the [new glass and van doors](VISUAL_AUDIT.md)
while driving past a repaired block.

In the next build, [follow the first sale](../qa/verdance_opening.md#following-the-first-sale-on-the-branch)
while turning away and while selling another bale. Check for a single
wallet credit and a readable source. Leave the tenth block to a worker
and check its payment on the completion card.

On the return from east Bellford, [test the second driver suggestion](../qa/verdance_opening.md#a-second-driver-on-the-return-crossing).
Check whether a player spots the pile, understands the Workshop’s
larger crew limit and still has the money for Garden Row.

Watch the [Fairground sign](../qa/block_repairs.md#the-fairground-sign)
as the yard wakes. Check that the next hauler can take the opening
without waiting for a reload.

On a slower Mac, repeat the [Continue check with three loaded Haul Bugs](../qa/verdance_reach.md#sales-on-the-first-playable-frame)
in the new build. Check the saved balance before the first delivery and
listen for each sale. The 8× headless replay had three sales after the
screen cleared and matched the uninterrupted total.

On the [last street](../qa/verdance_reach.md#finishing-the-survey-with-98-workers),
compare from 95% with and without the new priority for counted streets. Check that spare cleaners still sell scrap beyond the boundary.
Walk the four pier entrances and check the glass on repaired cars at street level.

At the workbench, look for a green confirmation once the balance covers
the Fabricator, the first Scoopie and protected savings. Spend one Part
below the threshold and check that the shortfall replaces it. Buying the
table should only charge the construction price.

After the [failed climb](../qa/verdance_reach.md#back-to-the-crane-after-a-supply-trip),
take the damaged ship back for supplies. On Continue, follow the rocket
distance to the pad. Check that the destination matches Juno’s card
and the Gantry Crane repairs the hull once.

Test [discovery on a tight budget](PACING_2026-12-13.md#can-a-player-miss-junos-invitation) with a player who missed the crane caption and spent their savings on the next job.

Check [Juno’s builder invitation](../qa/verdance_reach.md#finding-the-builder-after-continue)
at the Gantry workbench. After the first automatic delivery, find
the new worker in its assigned town and check its work record.
On Continue, watch the first second of the tower objective as the
local bench loads. Check for a stable destination at the landing pad.

At Gantry Works, compare [buying the table early and saving for its first order](PACING_2026-12-13.md#when-the-first-robot-arrives). Record when a new player starts the line at the Bay, when the first worker reaches a yard and how much they spent after opening the table. The first protected order can begin with 17,650 cubes and 580 Parts before the table purchase.

Check [Crew shuttle at 98 workers](../qa/verdance_reach.md#moving-workers-at-the-hiring-limit) with an idle yard. Confirm that both Fabricator screens explain free transfers and that the transferred worker collects or hauls after Continue. When [Verdance Bloom](../qa/verdance_reach.md#what-verdance-bloom-means) unlocks, the Codex should describe the signal reaching the Cradle.

In the [new Mac playtest](../PLAYTEST.md#on-mac), [the first departure](../qa/verdance_reach.md#confirming-the-first-flight) should select Other planets once the Orbital drive is affordable and every repair is complete. Try a missing Part, buying from either planet card and choosing local flights after backing out.

[Mac playtest eac1c823](../PLAYTEST.md#on-mac) includes the first-order budget, live yard routes, crew shuttle, pier openings and loading screen fixes. Try Finder launch and Continue on a Mac. Compare the [Parts model](PACING_2026-12-13.md#how-much-do-random-parts-help) with a first player's Workshop purchases. Check the [full crew](../qa/verdance_reach.md#the-full-crew-at-the-tool-limit) when the drill becomes required.

In [Command](../qa/crew_orders.md#aiming-around-the-crew-card), drag across both panels and try Command-V. Check that the [required tool flight](../qa/verdance_reach.md#when-verdance-needs-the-drill) opens the planet map on the first confirmation. Choosing local bases should put the player back on the town list.

[First sales](../qa/verdance_opening.md#from-a-press-to-the-scale) should teach pickup as soon as the bale lands. Check the [two-bale trip](PACING_2026-12-13.md#using-both-slots) and whether a new player can spot the extra slot while saving for Juno.

On [Continue at Tank Hill](../qa/verdance_reach.md#continue-with-eight-sales), look for the survey from the first frame. Check a [partly cleared block](../qa/verdance_reach.md#keep-a-half-cleared-block-in-view) as a remote worker finishes the 35% milestone. In Build next, hold Cancel through the final sale and release after the button changes. Check that only a fresh press places another order.

[MacBook controls](../qa/verdance_opening.md#slow-trackpad-movement-and-the-map) should follow deliberate trackpad movement after WASD and keep the yard camera still during map zoom. Check the small Build list and the station’s Buy and Max buttons at 150% scale.

[Return flights and hiring](../qa/verdance_reach.md#the-first-survey-on-return) need a player check with both eight and ten personal sales. Confirm the town Juno names, revisit a half-finished yard and check that the first hire has local work. Look for a spare Multibot covering the final bale before a new payment.

[The keyboard round trip](PACING_2026-12-13.md#keyboard-and-trackpad-controls-through-six-bases) reached the flight gate in 110.8 game minutes and returned with 41 workers. Check real Mac controls, the priority delivery, the time to reach the gate and whether the flight reward is clear. Count each direct goal receipt once in the clarity log even if the subtitle waits.

[Flight selection](../qa/verdance_opening.md#follow-the-named-flight) should take Lumi to the town on the card when the player confirms. Try a keyboard and a controller after a supply run. Check that a locked flight stays unavailable and the return survey still gets priority.

[Gantry Works](../qa/block_repairs.md#gantry-works) should open a path under the cargo when the crane wakes. Check both rails before the repair, the space under the raised load right after it and the same spot on Continue.

At [Garden Row](../qa/verdance_opening.md#the-first-local-driver), compare the Bay’s waiting count before and after hiring the local driver. With a bale in hand and 50 cubes left to earn, follow Juno to the scale and then the Windpump.

[Landing Yard water tower](../qa/block_repairs.md#landing-yard-water-tower) needs clearance on both sides of the trough. Check the last west-bank block and the departure on foot with a saved load.

[The first purchase and hire](../qa/verdance_opening.md#the-first-purchase-and-hire) cover trackpad cancellation, an out-of-order upgrade and a cleaner rolling out before WREN speaks. Check whether a first player can find the scale and see which robot is theirs.

[Command view on a trackpad](../PLAYTEST.md#in-command-view) now supports painting and erasing with the scoop and bale keys. Verify the last erase removes the priority message and switching out of the game stops a held brush.

[Verdance deliveries and station prices](../qa/verdance_opening.md#crew-deliveries-and-station-prices) now cover an interrupted delivery, Max during a crew sale, the cost of a baler move and the reserve behind a paused order. Check these in the branch build after f3444fd5.

At Stack Works, [check the shelter view](../qa/block_repairs.md#camera-under-the-bus-shelter) while backing in, hopping and returning to the road.

After the Mac export, [the keyboard opening](../qa/verdance_opening.md#keyboard-opening-after-the-mac-export) reached the Workshop with X and C. The next hands-on check covers the workbench approach, manual timing, the last bale before a purchase and an unpaid Build next order after its automatic share reaches zero. Keep the export and later source results separate.

[Mac playtest f3444fd5](../PLAYTEST.md#on-mac) includes keyboard controls for collecting, baling and directing a worker. The 1440 × 900 headless replay used the Mac game data in the Linux runtime. At 4×, all 38 workers survived the first flight and immediate return. The paid Scoopie advanced from 78.22% at boarding to 86% after returning to play. The crew earned no extra receipts in the 43 ascent frames. Finder launch, trackpad feel and real-time pacing still need a Mac playtest.

[On the way to the scale](../qa/verdance_opening.md#on-the-way-to-the-scale), check that Juno leads back to the right machine after the last bale leaves Lumi’s hands. At the end of the survey, [check the last sale before launch](../qa/verdance_reach.md#pay-each-load-once) and the first one after returning.

[The first automatic worker](PACING_2026-12-13.md#when-the-first-robot-arrives) can arrive sooner when the player waits to buy the table. Check that the player can distinguish its purchase price, robot price and protected balance before buying. During pod travel, verify that Lumi releases wildlife and scrap from the previous town. The [street sweep](../qa/block_repairs.md#vehicles-benches-and-outlying-roofs) now checks stop lines, the gaps between cars and chassis clearance. Compare the overturned car with its repaired state at the same kerb. In [Command view](../qa/verdance_opening.md#playing-on-a-macbook), check a worker's reply when pressing V on a MacBook trackpad target.

[The Fairground run](../qa/verdance_opening.md#a-clear-route-past-the-bay) now checks the full width of a Haul Bug past the Bay. Look for a smooth turn when a second driver joins it and check the same sale after Continue. [The desktop round trip](PACING_2026-12-13.md#a-paid-assembly-in-orbit) keeps an active Fabricator order through the first interplanetary flight.

[Verdance street and station checks](../qa/verdance_opening.md#on-the-way-to-the-scale) cover the first hire with full hands, a clear walk between parked cars, routing bales with a controller and resuming a loaded recycler. At a later base, queue a Haul Bug while a Scoopie is building and switch to the crew shuttle. Check that Resume hiring shows the next payment and respects the balance you set aside.

[From Workshop to Windpump](PACING_2026-12-13.md#from-a-delayed-hire-to-a-second-crew), check whether a player recognizes the two separate payments, can carry a bale home over the deck and can tell how much the crew earned while away. A working east-bank scale should save a trip. Watch for a blocked turn on the way to the Garden Row workbench.

[The second Scoopie](PACING_2026-12-13.md#hiring-while-the-street-is-still-marked) can start before the third block clears. The Bay focuses the offer when Lumi visits. During the first three and ten blocks, watch for the cyan fill between amber clears. Check that a player can tell when the crew finished a block, when to head for the Bay, and whether to keep working instead.

[The first Haul Bug](../qa/verdance_opening.md#from-the-first-driver-to-the-workshop) can pick up bales Lumi leaves in the yard. Juno and the Bot Bay now count them together with the crew’s reachable loads. A stalled route no longer triggers an automatic hire. The [Fabricator upgrade](../qa/verdance_reach.md#reading-the-protected-balance) shows the time saved on the robot being built and the cost of refilling savings. A finished rocket allows refits in any yard. Watch whether a new player understands when to hire a driver and whether to spend the drive reserve on faster builds.

[The Garden Row road](PACING_2026-12-13.md#the-road-signs-and-the-first-hull) has double-sided distance boards. Leaving before recovering the lift coil brings back a distance on the existing job card. Check whether a new player finds the route home by turning around, can distinguish saving for the pad from buying a larger hull and recognizes the first flight to Gantry Works. The paid assembly now clears the salvage marker, and the workbench holds back refits until the last piece is fitted.

[Wend Bridge](../BELLFORD.md#the-playable-route) now has a breaker, a live diagram and a moving center deck. Juno marks salvage until the repair is affordable. Empty Haul Bugs pull off the deck when their work disappears. The [Workshop to Windpump run](PACING_2026-12-13.md#from-the-second-scoopie-to-the-windpump) records the earnings during the crossing and the walk. Check whether a new player can find the amber panel from the west bank and follow the return route through the east streets.

[Early crew hires](../qa/verdance_opening.md#from-the-first-driver-to-the-workshop) now count as soon as the third or tenth block clears. Juno keeps guiding cleanup while the nearby Bot Bay accepts the hire through a pile of bales. Watch for the first delivery at the wallet when turning away from the scale.

[Two paid bales](PACING_2026-12-13.md#a-choice-after-two-sales) can open a choice between a bigger stack and a better sale price. The same card keeps the third sale in view. The workbench previews the load after Chest Size, and Juno lets Lumi finish a timed press before teaching the scanner. Watch a first-time player decide whether to spend or save.

[The last street](../qa/verdance_reach.md#dispatch-and-restoration-on-continue) now lets a paid cleaner claim a block before the crew shuttle considers it. Continue preserves WREN's unfinished restoration report until its last page clears.

[The returning crews](PACING_2026-12-13.md#back-on-the-ground-after-orbit) sold their own bales at Bus Depot, Lake Light, Crane Court and Tank Hill. All ten towns woke and the next objective called for 40% cleanup. While the Cradle speaks, planting keeps paying and the fanfare waits. Juno now drops a hiring tip when the right worker is built in that yard. The landmark pin waits until the repair is ready. Check the transition from the arrival title to the first block using a controller.

[The first trip back](../qa/verdance_reach.md#finding-the-next-town-after-orbit) counts all ten towns in the rocket and both map surveys. A crew report resumes after boarding with its unread amounts. After the next survey, check whether a player can spot the marked flight, confirm it and find Home again without help.

[Boarding and return](PACING_2026-12-13.md#boarding-and-return-at-normal-speed) protect the radio from delayed gameplay calls. In the next human playtest, listen for the Gantry warning and watch whether the drive card gets the pilot to the rocket before the first interplanetary launch.

[The returning crew](VISUAL_AUDIT.md#december-13--assembly-after-landing) now has a saved price and an estimated yard for the robot on the table. Both Bot Bay views show it separately from protected savings. Below the backlog warning, equally staffed Haul Bug routes favor the larger queue of reachable, unclaimed bales. Check whether a new player can follow a delivery from the estimate to the worker’s first job.

[Stack Works and Garden Row](VISUAL_AUDIT.md#december-13--finding-parts-in-the-street) have a clearer buried-Part reading, a compact saved bale bonus and leafy orchard trees. The Fabricator shows the same paid build time in both views. Passing a curiosity gives a single reward message so the briefing can continue. Next, check whether new players follow the Part signal while moving and understand what the Fabricator has already paid for.

The [sixth base and round trip](PACING_2026-12-13.md#through-stack-works-and-back) now have a controller run with both builder arm upgrades, a priority Haul Bug and immediate return. The 3½–5 hour target needs an uncoached 1× run. Check the time to each base before changing cleanup speed.

The [first climb](PACING_2026-12-13.md#from-the-lift-coil-to-the-big-wheel) follows the paid build through the drop into Gantry. The controller replay reached the repair with three opening radio cues and no guide faults. A separate pair of flights continued a paid Scoopie at 4% and reached the Big Wheel with five automatic deliveries. Check the [lower windows](VISUAL_AUDIT.md#december-13--garden-row-windows) again when the district is clear.

The [last available job](../qa/verdance_reach.md#giving-a-new-worker-the-last-job) now belongs to the arriving worker before the builder pays for another. Watch the Fabricator after Continue, the end of a transfer and the final sale in a small yard. Keep the paid assembly timer moving while the crew looks for work.

On [Garden Row’s hillside](VISUAL_AUDIT.md#december-13--garden-row-on-the-slope), the houses now sit closer to the dirt. The two controller routes both reached the lift coil after a local crew made its first sales. Compare the lower storeys again from a cleared street and check the ground floor windows on the brick houses.

The [Workshop comparison](PACING_2026-12-13.md#paying-for-a-bigger-scoop-before-the-bridge) found that adding Scoop Size II and Chest Size IV cut the first east bank clear from 197.1 to 118.6 game seconds. The complete bank took 66.5 seconds less and 14 more presses. Lift II now explains the optional scoop while its whole bill and the repair are affordable. Loaded drivers report their current fork count when Lumi approaches. At Garden Row, follow the local hires through six sales and a paid Windpump repair. Compare the [funded and protected prices](../qa/verdance_reach.md#reading-the-protected-balance) on the road to Gantry.

The [first crew card](VISUAL_AUDIT.md#december-13--saving-for-a-second-scoopie) shows what the player still needs for a second cleaner. The [Fabricator](../qa/verdance_reach.md#reading-the-protected-balance) uses spendable funds to color the actual robot price in both menus. The [earned opening](../qa/verdance_opening.md#saving-for-the-next-hire) reached the Workshop objective in 17.4 game minutes with scripted 4× controller input. Watch the first east bank block in person. It took 197 seconds in the continuation from this save.

Juno keeps the route to Garden Row on a return walk before the first launch. Distant drivers skip bales taken by Lumi. The return objective on an older profile checks the survey before quoting a drive. The opening and route pass cleared 349 tests. A second pass covering protected funds, HUD layout and old saves cleared 201, with some suites in both runs.

The [Stack Works corner](VISUAL_AUDIT.md#december-13--restoring-the-corner-at-stack-works) now grows into a small park when its last cells clear. Separate tests check the lighter tank floor and trimmed grass at base levels 4–5. All 148 checks in 16 suites passed. Compare the bright road at sunrise during a normal playthrough. The park comparison used staged cleanup.

The [Fabricator at 10%](PACING_2026-12-13.md#returning-to-the-bot-bay-at-10) still offers Arm II to eligible crews. A last bale in Lumi’s hands or already at the depot no longer prompts an automatic driver purchase. The 208 checks in 14 suites included both handoffs, a second order and the Workshop prompt. Observe a first-time player’s return to the Bay before changing work rates.

Verdance now mixes glass, bags and boxes within each block. The [Stack Works scoop](VISUAL_AUDIT.md#december-13--net-float-at-stack-works) and 193 checks in 15 suites cover pickup, streaming, HUD, translations and the Workshop bridge preview. At the river, check whether players use the west bank count in expanded Goals without losing track of the Workshop.

[The priority order run](../qa/verdance_reach.md#following-one-priority-order-to-the-survey) reached 15% at 116.8 scripted minutes and returned with 43 workers. [An earlier flight check](PACING_2026-12-13.md#checking-survey-handoffs-and-the-return) reached 15% at 104.5 scripted game minutes, then landed back at home base with 39 workers. The next playtest should check that the survey payment is clear during radio, that a nearby sale cannot be mistaken for the reward, and that players can tell where a new driver will relieve a backlog. Use the optional pickup and crew counters to compare busy and quiet stretches.

[Build next](../qa/verdance_reach.md#checking-the-destination-before-payment) now shows the expected yard before ordering. A new driver hauled 12 bales at Signal Heights during a 3× replay. In a live session check whether players understand the estimate, the protected balance and the [separate 15% reward](VISUAL_AUDIT.md#december-13--survey-rewards-and-delivery-estimates). When Verdance reaches 100% off-world with all tools, verify the map and story both point back to Landing Yard and the restoration letter waits for landing.

In the [Stack Works round trip](PACING_2026-12-13.md#an-extra-driver-at-stack-works), the requested Haul Bug hauled 47 bales before departure. Check the worker’s destination and activity in Robot Command after a later hire. The first ten survey points now fill individually. Model hints show how many robots benefit across Verdance. Check whether players notice these changes during the long stretch before flight.

[Signal Tower prices and level rewards](VISUAL_AUDIT.md#december-13--signal-tower-and-level-rewards) use the cube and gear. Sunlight now reaches [crossing paint](../qa/block_repairs.md#visual-checks) from above and the curb sits above the roadway. Compare at ordinary play distance as well as up close.

The [Build next check](../qa/verdance_reach.md#following-one-paid-order-from-stack-works) followed a Haul Bug through a drive reserve hold, payment and a second launch of the game during assembly. Check whether players notice the delivery and understand when the original mix takes over. The [street prices](VISUAL_AUDIT.md) and [first clean](../qa/press_choice.md#radio-handoff) share the blue cube and gold gear.

The [ten-town branch with Crew shuttle](../qa/verdance_reach.md#crew-shuttle-at-the-fabricator) cleared 8,584 surveyed blocks with 72 robots in 240.8 game minutes. The earlier hiring run finished in 289.9 with 98. The faster run also changed street priorities. A [replay from 99%](../qa/verdance_reach.md#replaying-the-final-street) confirmed Juno’s line at the exact final block and a quiet Continue. The 68% restoration limit held. Test human first-departure pacing separately with the [local playtest log](../PACING.md).

Both starter projects now lead to [Auto Bale](PACING_2026-12-13.md#choosing-auto-bale) while protecting the Mk V budget. The [timed press](../qa/press_choice.md#radio-handoff) waits for a free line during speech and the third-sale Perfect payment survives Continue. Check the still cube on a sale with reduced motion. [Crew shuttle](../qa/verdance_reach.md#crew-shuttle-at-the-fabricator) previews the next charge before hiring resumes. The 720p audit passed 3,979 checks across 21 layouts. The [outer block comparison](../qa/block_repairs.md) shows window and shopfront repairs on one street before its neighbour. Check the timing on the walk into Bellford and during a crew clear. The last street earns a line from Juno when a tool is still needed. Keep the restoration ceremony for full credit.

The last five survey points now each have their own section of the objective bar. The [matched controller saves](PACING_2026-12-13.md#matched-progress-after-the-sixth-repair) reached the same 960 blocks 13.9 game minutes apart. The Verdance line checks reachable work before spending on the mix. The Bay can skip an idle role and resume when work returns. The [ten-town test](../qa/verdance_reach.md#a-live-ten-town-survey-from-the-hill-tank) passed the 68% tool gate with 5,842 blocks clean. Two home cleaners had spent 109 of 113 clears outside the survey. With ten towns awake, automatic Bellford cleaners now prioritize reachable survey land. At a tool limit, the telescope now separates land from restoration and names the next objective.

The last automatic slot now returns a displaced paid order to the wallet immediately. Check the two currency icons on that receipt. After all ten awakenings, the expanded objective tracks fully cleaned yards. Both telescope views show the whole saved crew even when the close view draws a sample.

Lucas’s priority is Verdance gameplay. Hold development of the later worlds. Compare the active camera against the waterfront references on every major pass. Pause character design and weather work. Check the rhythm from one clean street to an automated base, an earned departure and a later fully restored planet.

[Full plan](../LUCAS_PLAN.md) · [Tasks and results](TASKS_2026-12-16.md) · [Pacing](../PACING.md) · [Independent branches](HELPER_TASKS.md)

The Gantry Crane now unlocks a builder on Verdance. Check [the upgrade and production controls](PACING_2026-12-13.md#optional-bot-fabricator-at-gantry-works) beside the first run without the machine. Track how many orders the crew pays for before the next launch and whether a new player can follow the blue cubes and gold Parts from a sale into a purchase.

1. Finish the dry landing, river crossing, first upgrades and paid automation. Compare real play frames at native resolution.
2. Follow the failed climb through six towns and the Mk V. Verify the 15% gate in both directions and immediate travel back to Verdance. Validate 3½–5 active hours with normal-speed play, optional purchases and staffing choices.
3. Make the first successful climb answer the failed one. Preserve earned jobs and technology on the return trip. Make the final cleaned block on Verdance visibly and permanently matter, even if a player launches or reloads during the celebration.
4. Revisit the first town after staffing a distant one. Check whether the crew has made visible progress, whether its earnings make sense, and whether players can find the remaining work on their own. Save the lessons on timing, routes and rewards for the next planet.
5. Verify each of the 189 linked checks on current profiles, screens and platforms. Keep the performance and save checks below as regression procedures.

### From Fairground to the drive · December 12

Both [normal-speed runs](PACING_2026-12-13.md#fairground-to-stack-works-at-normal-speed) earned the sixth repair. The manual run finished at 80.8 scripted game minutes. The builder reached the same point at 81.4 with ten automatic hires. Test the next stretch from Stack Works through 15%, the launch and the immediate return. Watch for unguided work during long bills, misleading purchases near the drive price and changes to a paid order during flight.

The [two arm upgrades](PACING_2026-12-13.md#paying-for-faster-arms) left the drive funded. Follow a direct delivery from the Haul Bug to the wallet, then check that the line starts another robot while protecting the drive. On the way back, Juno saves the cleanup lesson until a local block is marked. The departure now counts partial seconds of crew work up to the change of planet.

### After the tenth town · December 12

The two [1× controller routes](PACING_2026-12-13.md#matched-progress-after-the-sixth-repair) now include immediate return. Both reached the same threshold. Compare these scripted times with first-time play before adjusting any prices or the size of the survey.

The [optional Crew shuttle](../qa/verdance_reach.md#crew-shuttle-at-the-fabricator) moved three existing cleaners into Landing Yard across a restart. Each started work. The paid delivery was the only new hire. The manual pickup flight also saved the passenger correctly and waited for each newly rebuilt town to finish its ground checks. Follow both crews through the final survey.

The [last-hex readout](../qa/block_repairs.md#finding-the-last-hex) now gives distance and direction in Lens view. A 1280 × 720 render at Signal Heights showed the final hex 13 m behind Lumi. This used staged progress and lighting. Check the same line while a crew finishes the street in play. Use the optional [departure log](PACING_2026-12-13.md#opening-playtest) to review gaps between funding, launch clearance and boarding.

The [live ten-town survey](../qa/verdance_reach.md#a-live-ten-town-survey-from-the-hill-tank) resumed at 33.63% and cleared another 119 counted blocks. Follow the next automatic hires into the remaining streets. Check that a useful idle worker is easy to find near the top of the local flight list and that the player chooses whether to bring them. Juno can explain the optional Deep Drill trip while a staffed crew cleans. At the first restoration limit, the rocket becomes the active route.

### Busy yards · December 12

An assisted run from a fresh landing earned two cleaners, paid for a driver at four cleared blocks, saw a sale and reached the Workshop after ten clears. The optional offer keeps the usual price and rejoins the existing missions. The crew now rechecks a bale that moves during collection. Returning players keep their pending growth XP. Late fleet suggestions protect the launch funds. Wend Bridge has paving across its actual spans with grass kept out of the deck. The 184 focused checks passed. Review the live bridge as well as the geometry tests.

### Campaign goals · December 12

Removed the weekly challenge, its timer, launch shortcuts and exclusive rewards. Players can leave a street unfinished and pick it up on their own schedule. Keepsakes still contains Treasures, the CD player, Album and Nursery as they unlock. The [campaign save checks](../qa/campaign_parts.md) cover the reserved slot, inactive profiles, remote crew work and the telescope.

The expanded Planet 1 run passed 2,075 tests in 194 suites with 120,802 assertions. A fresh launch and a launch with both obsolete shortcuts each passed the same 200 save and reload checks. Both kept the sightline to Lumi clear, placed the beacons on the named pads and carried earned tools through the save.

The [controller replay](PACING_2026-12-13.md#december-12-replay-through-the-sixth-base) continued from the Fairground save, staffed Stack Works and recovered the Rocket Thrusters. Check the gap between the second Scoopie and the first Haul Bug with new players.

### Verdance block recovery · December 12

[Benches, parked cars and roofs](../qa/block_repairs.md#vehicles-benches-and-outlying-roofs) now follow the block repairs. Compare the two staged Signal Heights frames. The game still needs a moving camera check when Lumi rounds the van, a crew finishes a street and the player flies back to the same spot.

Follow [one block from the final pickup through Continue](../qa/block_repairs.md). Check a shaded storefront and a sunny forecourt. Restored streets should have whole window frames, continuous crossings and a mown verge or lawn where it fits. Look for a Mossback pair on safe ground. Leave the unfinished block across the road weathered. Compare the same view after upgrading the base and on the return flight. Verify on a target GPU with active crews and a real player before signing off visual quality or frame times.

### Earned first departure and return

The [normal-speed route](PACING_2026-12-13.md#normal-speed-input-walk--december-1112-central) earned 15% on Verdance in 134.0 game minutes with fast scripted inputs. It paid for Mk V, flew to Ochre and came directly back to six active yards with the ship, record and percentage intact. Human timing remains open. [The second landing check](../qa/ochre_kit.md) tests personal tools carried into Ochre. [Automation checks](../qa/verdance_reach.md) separate the six actual towns from a ten-yard staffing simulation.

The December 12 run of `tools/check_planet_one.sh` at `3dde28f8` passed 1,895 tests in 187 suites with 115,577 assertions. This includes the [first arrival and return](../qa/ochre_kit.md), [campaign earnings](../qa/campaign_parts.md), the idle crew passenger and press timing. Three failed writes exercise recovery under deliberately unwritable save paths. The [Tidewell](../qa/claude/q08.md) and [Anvil](../qa/claude/q10.md) flight reports check approach, touchdown and walking separately.

Follow the actual [first press](../qa/press_choice.md#radio-handoff) and [first sweep](../qa/verdance_opening.md#junos-first-sweep) at 30 Hz. Lumi should clear the workbench as Juno aims for reachable litter. A controller tap near a loose bale should respect the displayed use action. Exercise the same route on a busy yard with dropped bales, a moving crew and [local orders](../qa/crew_orders.md).

When the first yard runs out of work, check whether a rocket ride to another town pays off sooner than a new hire. Reopen the picker on a controller at 125% and check focus. Compare the price and timing of a second Haul Bug on Ochre with the actual delivery backlog. Time growth on a loaded save after many paid blocks and again after ordinary play.

### Earlier evening integration · December 11–12

- [The six Juno shells](../progress/juno_family.png) share their design families with [Lumi](../progress/lumi_family.png) and [workers](../progress/scoopie_family.png). Match Lumi keeps the current hat. Flip a baseball cap without losing its color or [one-letter patch](../progress/juno_caps.png). Short transmissions take over the XP readout while the CD remote stays accessible.
- The first paid crew run used the bench and Bot Bay, gained its second cleaner and sold a load before Workshop. The [extended walk](../PACING.md) cleared both banks, crossed the repaired ramp, bought another hauler and hired two Garden Row workers. The Windpump woke at 71.3 game minutes, using accelerated play and resumed checkpoints.
- [Quit during a sale](../qa/depot_resume.md) now pays one time for each accepted bale and leaves belt cargo pending. [The travel test](../qa/round_trip.md) includes a normal landing, a skipped approach, local flight and a Tidewell return. Prices, worlds and saves were exercised with staged eligibility.
- Review the [live and staged frames](VISUAL_AUDIT.md) separately. Verify the actual scene on a target GPU before signing off reflections and performance. The paid walk passed the failed climb and the Gantry repair at 79.4 game minutes. Continue from Tower II through the remaining towns and the Mk V. Verify shared Parts and test the final return with a separate late-game profile.

## Earlier work

Current December 11 integration status and remaining checks are in [TASKS.md](TASKS_2026-12-16.md).

Historical planning references include `docs/archive/PROGRESS.md` (what exists, known issues, next steps), `docs/archive/PLAN.md` (milestones + owner feature requests), `docs/DECISIONS.md` (choices and assumptions), `docs/archive/BUILD_PROMPT.md` (the owner's full brief).


## Track G13 lake (9 Dec, branch `game/lake`): Lumi dead at the lake's edge with a key held

The Mac build's `walk_opening_spots` step failed about every second run on GitHub. Three things, told apart with a per-tick
trace of the held key (`--walk-opening-shore-log`, `--walk-opening-shore-ticks`):
- **Game fault 1, fixed: put back with no speed on every tick.** After the move the game asked "is he in the water?" and, if so,
  put him back where he stood with no speed. His first step from rest is 1 mm; the shore rule's nearest look is 2 cm. The tip of
  a lake corner fits in between (so does a shove from a steep bank or a prop): the same step into the same water on every tick,
  0.000 m in 0.8 s with the way judged free (clamp 1.00), 96 put-backs in 96 ticks, for as long as the key is held.
  `Patch.shore_settle`: while the rule gives a way he keeps it (his own speed's step along it, or the nearest spot the rule
  looked at, with the speed that points along it, and only where nothing solid stands in it); no way: back and stopped, as before.
- **Game fault 2, fixed: the slide swapped sides.** The rule, asked afresh on every tick, tried +25, -25, +50 ... +85, -85 degrees
  and took the first free one: in a bend of the shore +85 and -85 took turns every few centimetres (5 swaps in 0.8 s, 3.5 cm
  gone of the 12 cm allowed). `Patch.shore_way` remembers the side of a held key and keeps it while a turn on it is free; the
  other side takes over once; a second hand-over within 1.5 m is a pocket of the shore and he stands until the key points
  another way (more than 20 degrees off) or straight on is free.
- **The check's own measure, fixed (2 of the 3 failures seen).** It judged where he ended against where he began. The press
  "into" the shore leaves him sliding along it at up to 3.9 m/s; the next key turns him round: 0.13 m back, 0.22 m on is 0.09 m
  "moved" of 0.35 m of ground covered, and 0.099 m was the line. The 607940f answer (`cl > 0.1`) is undone. Now every push is
  judged tick by tick from the game's own rule (`Patch.shore_stats`): with a way free his speed must close on the speed the rule
  asks for; dead = 0.2 s on end without closing, or more than 2 ticks stood still, or more than 2 side swaps, or under a quarter
  of the allowed ground in the hold (from a clamp of 0.05 up; no 0.15 m cap). `--walk-opening-shore-old` plays the old rule: it
  fails the new check.
- Tests: `tests/test_shore_hold.gd` (7: corner tip, every side of a corner, speed into the lake, a shove into the lake, no way,
  a bend of a six-sided shore, a pocket; 3 of the first 4 fail on the commit before the fix).
- **Found, not fixed (not the shore rule):** the quay pieces at the start lake (yard (-11, -22), `Furniture/FurnitureBody`) can
  shove Lumi half a metre in one tick toward the water when he is pressed along them (the "diagonal push near (-11.9, -21.0)"
  noted on 8 Dec); the shore rule now holds him on land there and he walks on, but the shove itself is the quay collider's.
  `--target-reach` fails on hub 4 ("29 cells@(-0.4,-48.3)" hop trap) on 607940f and on this branch alike.
- **Paused 9 Dec before the last checks:** see docs/archive/handoff/lake.md (10 runs alone and the full `tools/run_tests.sh` not run).

## Track G5 perf, stage 1 (8 Dec, branch `game/perf`)

- **Done:** `tools/run_tests.sh` 76 min -> 20 min with every check kept (steps side by side, GUT beside them; docs/PERFORMANCE.md "Test time"). What the art overhaul costs against main, with the five most expensive additions and a budget each (docs/PERFORMANCE.md "What the art overhaul costs", board `docs/qa/art_cost_views.jpg`).
- **Found, not fixed (not this track's files):** E by the rocket can pet a cat that walked up (`walk_travel` failed 1 run in 3 on main for it).
- **Stage 2 (9 Dec):** model textures VRAM-compressed with mipmaps (texture memory at the start views 1366 -> 381 MB, model loads 3.8 -> 0.27 s); the headless load frame 5 s -> 0.18 s (it was headless only); the art guard's "lumi" view was counted under the loading screen (2139 draw calls; 1046 really); a 26-robot crew and grown regrowth measured. docs/PERFORMANCE.md, last three sections.
- **Found, not this track's:** `walk_opening_spots` "on the lake's edge every key direction moves Lumi or is all lake (1 dead of 64)" failed 1 run in 3 on the merged line.
- **Stage 4 (9 Dec):** the speed test: F9 in play runs a fixed route at home and shows a card with the machine's numbers; the game is put back as it was (`systems/perf_bench.gd`, `tools/check_bench.sh`). The owner presses F9 at High and at Low and pastes the two lines: those are the Mac numbers every perf decision waits for (Low preset, texture formats).
- **Next:** the macOS export ships both texture formats (+700 MB before zip: owner's call on an arm64-only preset); `hex_audit_hubs` (9 min of computing in TargetReach's flood); green-town batching (`cine` group, 292 single meshes); a Low preset that stays playable; the Mac's own numbers.

## 8 Dec 2026: full speed again (owner), helper sessions on their own machines

Rules and the track list with file ownership: `docs/archive/HELPERS.md`. The integrator session merges each track into
`claude/kind-wright-rhxixd` after a full `tools/run_tests.sh`. The art overhaul branch (`claude/practical-meitner-eipd0h`, state in
its `studio/HANDOFF.md`) is merged onto main as `wt/art-main` (conflicts: the hop's `_sq` spring vs the art body spring, now `_bob`
in player/patch_model.gd; junk meshes on the main thread when headless; the offline dev hook dropped) and is on the main line since 8 Dec.

State on 9 Dec, 03:00 UTC (integrator session; the 8 Dec block below is older):
- **Two sessions merge now.** The owner's "Build a playable test version" session put 18 tracks on the main line on 9 Dec
  (`ed7c4f8a`: perf, qa/bugs, no-surge, junk, environment, rain-sound, robot-life, landmarks, light, stations, first-play, sky, hud,
  water, lumi-motion, robot-faces, treasures, sound-polish; it reports 1,605 unit tests and 32 play checks green). The older
  integrator session cannot message it, so it only fast-forwards the main line, and only while no "Build game" run is in progress.
- **`wt/batch4`** (on `ed7c4f8a`): game/travel, game/goals (planting removed: clean ground greens by itself), game/calm, art/launch,
  art/fx hand-off 1 (CleanTrail, quiet hex-done and sale). Merge notes: machine sounds stay positional (sound polish) with calm's
  `Calm.shake_at`; `FeelFx.hex_done` plays main's `hex_done` sound; the wake is one toast; `check_exit.sh` gains
  `job_walk_travel_all`, `job_old_planting` (in place of the seed walk, with planting gone), `job_fx_walk`.
- **`wt/batch5`** (on batch 4): game/planet-guide `365a9e46` (one card, one beam, the one-planet ending flow, `job_beam_audit`),
  game/film, art/bases, art/fauna, game/sound. The wake line and the base beam follow planet-guide (`wake_line`, `_card_empty`).
- **Asked to merge the new base and hand off again** (their conflicts are their look or logic): art/town (ground shader vs water,
  light, fx), game/words, game/screens (vs game/hud, game/menus), game/qa, game/playtest, game/robots, game/guide (last merge).
- **Still open with the owner:** the list in the 8 Dec block, plus: the guide's colour (planet-guide keeps "the purple beam" in the
  owner's words; the art bible says amber), and which session pushes the main line.

State on 8 Dec, 02:30 UTC:
- **On the main line:** the art overhaul (light, Lumi v2, buildings, bases round 1, rocket, workers, regrowth, trash looks). Full
  `tools/run_tests.sh` green on it (GUT 1326, 28 check_exit steps); after that only the outpost pad's LOD import line and two
  ignore lines changed (GUT, round trip, `--walk-travel`, `--walk-opening` rerun green). Art guard: baseline re-recorded on the
  main line with the art in (`docs/art_baseline.json`). Accepted on purpose: worker robots 12-15k triangles (budget 30k), the
  flora and trash kits carry no material in the .glb (code assigns it), 2,139 draw calls in the guard's "lumi" view (958 before;
  with the perf track).
- **Found, not fixed yet (with a track):** the load has one frame of about 4.8 s of main-thread work before `city:kit` (same on the
  old main line; perf track); Lumi can get into the lake by a diagonal push near yard (-11.9, -21.0) (feel track); cleaning leaves
  no visible path because the scoop takes one piece per pulse out of a carpet of small litter (feel + fx + town tracks); far
  bases show two cards and two beams (travel track); dusk and night are dark in the yard (light track).
- **Ready or close:** game/travel stage 1 (full run green but for the lake fault above, which is not in its files), game/qa, game/words,
  game/screens ("painted hardware" screens, glass chips in the HUD), game/guide (one card, one beam; `--clarity-strict`), game/film
  (film on the new art, the Verdance ending film), art/fx. The art director's bible: `docs/ART_DIRECTION.md` on `art/direction`.
- **One ending:** sixth base wakes, "Go home", at base 1 the ending film plays, end card, play goes on (travel track wires it; a
  project thread's branch `game/planet-guide` has a second version to fold in).
- **Open with the owner:** amber (not violet) as the guide colour; the Cradle landing in the ending; screens style B; far-base
  bench / Bot Bay / robot steps required or optional (PR 25).
- **Treasures and hidden CDs (PR 49, `game/treasures`):** one person's things to find on each world (Nell Hollis's six on
  Verdance), a CD hidden at each base in `cd_sites`, the Treasures shelf in Pause > Keepsakes. docs/ADJUSTING.md "Treasures and
  hidden CDs"; checks `tests/test_treasures.gd`, `--walk-treasures`.

Track A4 (light, sky, water, regrowth; branch `art/light`): state, numbers and open items in `docs/art/LIGHT.md`.

### Track G9 feel, stage 2, 9 Dec (on main ed7c4f8a; full suite green on d3656980: GUT 1608, 33 exit jobs)
- **The lake, proved:** `--feel=shore` (tools/feel_probe.gd): every shore point of the start town x 12 headings (1596 pushes),
  102 boost run-ups, 33 wanders along the edge: 0 ticks in the water, 0 dead pushes. A reduced sweep is exit job `shore`.
- **A scoop walk leaves a clean lane:** Lumi works at `move.scoop_work` while takes are coming and creeps (`move.scoop_crawl`)
  while trash lies within a metre of the scoop's mouth. Same takes a second, bite, chest and values. Of a 30 m lane a walk with
  the scoop held left 20 of 32 pieces behind (64% of the volume), now 1 of 33 (5%) (`--feel=sweep --feel-baler --feel-sweep-walk
  --feel-left`).
- **Aim:** standing with the scoop on, he turns with what the player turns the view by hand (mouse, trackpad, right stick).
- **Looked at, not there yet:** rendered the pass and looked back along it: the lane is clear of pieces but does not read as a
  path. The lane is 1.4 m wide in a field of 0.7 pieces per m2, the ground itself does not change (the effects track's trail
  mask is not on main), and the starter chest (12) is full after 5.7 m of lane. Options sent to the main session (wider swath
  at the same volume per second; a bigger chest at equal income); nothing in pace data was changed.
- **First frame, judged, kept as it is:** rendered today's first frame (the film's hand-off: `end_spot` / `end_face` in
  data/intro_shots.json) beside the bases track's proposal ((2.8, 7.4) heading west, 5.5 m back, pitch -0.22): board
  `docs/qa/g9_first_frame.jpg`. Today's already has pod, workbench and bin in view, with the workbench and its beam dead ahead of
  Lumi and near; the proposal shows the whole pod but puts the workbench small and half behind it, off his line. The first
  frame's job is the one next step, so it stays. (Rendered on main, not on the bases branch's yard.)

### Track G9 feel (branch `game/feel`), stage 1, 8 Dec
Measured, then tuned; table and knobs in docs/ADJUSTING.md "How he starts, stops and turns, and what the camera does".
- Done: a little mass in Lumi's start, stop and turn (`data/patch.json` `move`); the camera no longer pops (9 -> 0 in the start
  town audit, 7 -> 0 at Garden Row) or swings (308 -> 0, 174 -> 0); the boost's camera work reaches Lumi for the first time
  (restrained); trackpad zoom in play; eased stick look. New probe modes: `--feel=numbers|sweep|camtown|townmap|camshot`.
  `tests/test_g9_feel.gd`.
- Found, not changed: the start town's streets are 8-13 m wide with no roofs over walkable ground and no slopes over 8 degrees
  inside the town, so "narrow streets" and "under roofs" do not occur there; the three "stuck" pushes of `--feel=walk` in the
  start town are wedges between two props under a body's width apart (84.7,-12.2 and 14.9,-48.3) and a 2.7 m rail met
  broadside: geometry, not a slide fault. With the starter chest (12) and no Baler the scoop fills in 10 takes (3.3 s).
- Open (next on this track): street props and the arm (camera inside one 0.2-0.4% of the time, Lumi behind one 1.3-1.5%);
  aiming the scoop with the camera while standing; the awning over the camera in shop streets (no collider: it crosses the
  top of the view); a pad walk for the camera with a real controller is G4's.
- Not evidence about: a real Mac, Metal, 60 fps, a real trackpad or controller in the hand. Nobody has felt any of this.

### Track G6 sound, stage 1 (branch `game/sound`, 8 Dec)
Nobody can listen in the cloud box: every line here is a measurement (docs/ADJUSTING.md "The 2026-12-08 pass").
- `origin/codex/greenfall-audio-2026-11-26`: both commits taken (radio repeat without two copies of a song, selecting the playing
  CD keeps its place, Songs follow the Music slider, duck and jukebox hush, bin spill sound, cleaner roar, crunch and coin, far
  planets' beds rarer and 3 dB down, planet-bed birds on the wildlife clock, the bed fades when the world exits, the campaign owns
  the restoration). Left out: the new per-piece scoop sweep (owner items 50, 86: fewer beeps and repeats; the beep stays muted).
  Changed: a built robot keeps the score's stinger next to the new boot chirp.
- First 30 minutes recorded per bus (autoplay, time-scale 1): nothing clips (master peak -3.7 dBFS); repeat rules pass. Found and
  fixed: machine sounds mostly under 80 Hz (the bin's clunk a 56-68 Hz thump), raw spikes in servo, dig, buzz and beep, a 22-33 Hz
  flutter in the sparkle, stingers stacking seven deep.
- The globe's robots made no sound at work: `audio/crew_sounds.gd` (scoop, press, load, tip, greet).
- Music on the globe: every base gets the base mood (was base 1 only); the ending's mood ends after the credits (it never ended);
  `tools/check_planet_music.sh` in check_exit. Closing the map and opening the Locker have a sound.
- Stage 2: the opening film's hits no longer reach full scale and read on small speakers (new sound `impact`; 4 lines in
  story/intro.gd); the beam hum varies its pitch per start; the hex-clean stinger only for hexes within 30 m of the camera.
- Open: the film's whooshes at 0.3-0.5 pitch are sub-bass (story/intro.gd, G8); globe flights are one whoosh and one thud
  (planet/sites/hub_hop.gd, A9: `roar` and `impact` are there to use).
- Open: focus blips on the title follow the Sound effects slider, not Interface (ui/main_menu.gd, G7); the launch has no recorded
  song; the owner's ears on a Mac are the only real test of all of this.

### Guidance clarity (branch `game/guide-clarity`, 8 Dec)
One card, one beam, no bursts (tests/test_guide_clarity.gd; before/after by `--autoplay --clarity-log`):
- The tower moment is one paced sequence (WREN's first line, her two-line brief, the next step's line). Her missed lines are not
  replayed; her next line waits until the bar has shown the one before; too much speech never drops the line that is next.
- A finished story step is said by the card alone (green, DONE, chime): no "Objective complete" toast; folded goals are paid silently.
  (The msgid "Objective complete  ·  %s" is now unused; the next `tools/extract_strings.py` drops it.)
- Goals that already hold never come up on the card one by one: they are paid without a toast or a sound (`Objectives._fold_front`).
- The Baler's how-to is the next card's why line (no toast on top); a card's why line waits while a menu is open.
- "Your chest is full" floats once. A far base wakes with one line and one sound; its landmark beam and its station card yield to
  the objective card's beam and card.
- Cleaning steps with nothing to lift within 14 m: the beam leads to the nearest hex with trash Lumi can take. Goals with no place
  (cat, deer, perfect bale, air, curiosities, Garden Mode) have no beam and no outlined hex.
- The calm nudge: 50 s of play without progress or work unfolds the card's why line and swells the beam once (at most every 2 min).
- The card says how to get parts when only parts are short; WREN no longer says "build a Haul Bug" before its plans arrive.
- The clarity log lists step/goal toasts, nudges and `STUCK` stretches (no card, or no beam + no hint + no trash in reach for 60 s).
Open: three messages still land together at the first clean hex and at the Bot Bay (toasts of planet/orbit_layers.gd,
systems/camp/machine_reveal.gd, robots/fleet.gd); WREN's `lines` on the steps before the tower can never play (she is silent).

### Track G8 film (branch `game/film`), stage 1, 8 Dec
- Opening film re-rendered on the art-overhaul tree and judged shot by shot (boards: `docs/art/g8_film_before_after.jpg`,
  `docs/art/g8_film_sheet.jpg`). Fixed: the dome breaks as glass (shards, a polygonal hole, no frost); the seed vault (drawer wall,
  deck floor, leaf-shaped leaves, an amber emergency lamp, not a red wash); the breach and seal cameras; the ark's lamps and engines
  warm and the garden under its dome matching the vault (docs/ART_DIRECTION.md).
- New: the ending of this release, `story/verdance_ending.gd` (the Cradle comes home; `docs/art/g8_ending_sheet.jpg`). The travel
  code still opens the "to be continued" card: G2 calls `VerdanceEnding.play(world)` there.
- Open: the sky shot over the town is still hazy (distance fog and the far skyline: A4 / A2); the vault and the ark are still
  flat-shaded next to the town; the scrambled tail on two WREN lines breaks ART_DIRECTION section 7 but is held by tests in three
  tracks; the ending has been seen only on a fresh, dirty world.

### Track A2 art-town (branch `art/town`), stage 1, 8 Dec
What looked cheap and where each point stands: `docs/art/TOWN_LOOK.md`; boards `docs/art/town_stage1_streets.jpg`,
`docs/art/town_stage1_clean.jpg`. Done: streets and pavements as one dark damp surface that shows the clean-up
(`planet/sites/town_road.gd`, `art/shaders/town_road.gdshader`), darker ground and shallow puddles, the litter art on by default
in drifts, mipmaps on the town kit and junk textures (the facade sparkle), ivy cards on, murals / bunting / awnings faded to the
art direction's palette. Next: junk heaps and clusters, kit plastics, forecourts, mural design, ivy shape, skyline, far shore.

### Track A3 art-bases (branch `art/bases`), stage 1, 8 Dec
Done: the yard machines wear the art direction's Settler livery (shell white, graphite, one service orange; old-town teal on
the workbench, lean-to and lamps only; no cyan or green lamps; small picture signs), lamps and machine lights give warm pools at
night and follow the sun (`YardArt.night_light`), the Bot Bay is lit inside with a parts rack and an orange shutter band, the
build reveal is fixed on the globe (it drew a white bar across the screen), bases round 2 is merged (far bases stand on the
quay deck; its lamp shafts and planters dropped), the pad model has LODs, the rocket's default paint is the same livery.
Look tools: `tools/base_shots.sh OUT` (the start yard at each build stage, day/dusk/night, one run), `tools/yard_lineup.tscn`
shots `botbay,botbay_in,lockerq`. Boards: `docs/art/bases/stage1_yard.jpg`, `stage1_far.jpg`.
Open: the cyan slab by the pad is the objective hex (`story/objective_hex.gd`, not a base asset); rocket Mk II-VII and Locker
paints unrendered; the rocket's gear, dirt and lift-fan disc; the signal tower's tip lamp is cyan (`story/signal_tower.gd`);
far pads have no landing ring; the Locker is still a plain cabinet. Nothing seen on a real GPU.

### Track G10 words (branch `game/words`)

Stage 1 (8 Dec): the first hour's text read in play order and rewritten outside goal data: one name per thing (trash, base, rocket,
signal tower, workbench, robot, map; Baler upgrades Bale Pressure / Auto Bale; Scoop Reach), WREN's live lines in one voice, upgrade,
robot, yard-build, bin and Glim text cut to plain short lines; six languages refilled for the 124 changed strings. Before/after:
`docs/qa/words_first_hour.md`; the applied table `docs/qa/words/stage1.txt`; the tool `tools/reword.py`; voice and glossary rules in
`docs/LOCALIZATION.md` ("Words: voice and glossary"). Goal-data rewrites (objectives, reasons, achievements) were sent to G1.
Stage 2: WREN's curiosity, outpost and museum lines, one per signal stage, in her one voice; the eight pools `Wren.MUTED` never
lets speak deleted; curiosity toasts without the winking last sentence (`docs/qa/words/stage2.txt`). Stage 3: the last second
names outside goal data (fleet, hub, survey, hopper, junk in the Codex, designs, settings, fabricator). Stage 4 (asked by G7): one
verb for paying (buy an upgrade, build what stands), Bot Bay labels ("N ROBOTS · ROOM FOR N AT THIS BASE", You have, Working here,
Model), and `tools/extract_strings.py` now reads `_tr()`: about 30 workbench, Bot Bay and Locker labels had never been translated.
Stages 5 to 7 (9 Dec, on wt/batch5): second names in text that came with the other tracks; goal data (objectives, goals,
reasons, research, request templates, achievements) in the glossary and WREN's voice, wording only (`docs/qa/words/stage6.txt`);
the fabricator's status lines translated; the toast after the ending film. Kept as they were because tests hold them on the
owner's word: WREN's crash message, "Verdance" in her briefing, card reasons under 60 characters. `tools/l10n_union.py` resolves
a `.po` merge conflict keeping both sides.
Next: far-base and frontier WREN lines, the Codex and song text, robot status words (two sets, with G11), "Bale stations",
Lv / level / Mk, the one-planet texts once G1/G2 say what replaces them, Japanese きみ / あなた (for a reviewer), and older
translations that still use the second word.

Stage 1. Soak command: `godot --headless --path . -- --fresh --orbit --autoplay --soak --bale-watch --crew-debug --time-scale=8
--save-dir=NAME --quit-after=1500` (about 100 bot minutes in 25 wall minutes on a quiet box; read the `[bales]`, `[soak] WARN`,
`[crew] no path` and `[crew] stall` lines). Run one heavy job at a time: a soak plus two renders restarted the box.

| | main (4a01519), 104 bot min | fixed (be146c3), 100 bot min |
|---|---|---|
| `[bales] WARN` | 21 from minute 85: up to 12 bales in the air (8.2 m) over the conveyor's hopper | 1 (one loose bale of Lumi's by the Shack, one sample) |
| most bales on the home pad | 12 | 1 |
| Haul Bugs "stuck" (`[soak] WARN robot`) | 73 lines from minute 83, in the end all five home Haul Bugs | 0 |
| `[crew] no path` | from minute 74, for good | 0 |
| bales waiting at base 1 at the end | 59-62 (5 Haul Bugs) | 5 (3 Haul Bugs) |

The bugs track (qa/bugs) found and fixed three of these faults in the same hours; at the merge of `wt/batch5` (9 Dec) its
versions were kept where the two overlapped and this track's dropped (the fixed-code column above was measured with this
track's versions; a soak on the merged code is still to run):
- A fast Haul Bug circling its bale: the turning circle must fit the gap left (planet/sphere/sphere_bot.gd).
- Bales in a column over the conveyor's hopper: four side by side on the pad, the rest sold (`conveyor_drop_spots`).
- A stalled Haul Bug re-taking its bale; bales on islands and wide lakes (`_no_land_way`, `SHORE_RINGS`).

This track's own (tests/test_g11_robots.gd, 5 tests, which also play the fast robot, the stalled bale and a bale on an island
by the shore against the kept fixes):
- **Scoopies zig-zagged** to whichever piece was nearest (13 steering reversals a robot-minute, 8000 degrees of turning per 100 m,
  `--bot-motion`). They mow the hex in 2 m lanes at one steady crawl (`_sweep_of`, `_next_piece`, `_lane_stand`), same hexes a
  minute. Board: `docs/qa/g11_lanes_3robots.png` (software GL, Low: no evidence about a Mac).
- **A shimmy past every post and robot**: the avoidance push was measured along the heading; now along the way to the goal.
- `--robots=scoopie:3,haulbug:2 --bot-motion --time-scale=4 --quit-after=90` on batch5 before / after: 9.0 / 1.5 reversals a
  robot-minute (the probe's bar is 4.0: FAIL / PASS), 3 / 3 hexes, 272 / 260 junk units, 16 / 19 bales hauled.
- `--crew-debug` prints a `[crew] stall` line (how far from its goal, nearest wall and robot, speed, turn).

Stage 2, 9 Dec (on `wt/batch5` 218bd23):
- **Failed route searches** (the bugs track's open item): on a 104-minute save, 150 s of play, 38 frames of 30-156 ms came from
  route searches and 20 `[crew] no path` lines from five bales on land the scale is not joined to. `SphereCrew.haul_land(hub)`
  (flooded once) keeps such bales from being picked; `_strict_way` (a pocket number per open hex) skips the strict search between
  two pockets of the town's blocked cells. After: 4 such frames (the one-off floods), 0 `no path`.
- **Lumi's bales at far bases**: one Haul Bug anywhere made every loose bale near Lumi the crew's; at a base with no Haul Bug
  they lay for good. `SphereBales._a_hauler_can_fetch`: only in the reach of a base that has a Haul Bug, on its land.
- Soak on the merged code (before the far-bale fix), 82 bot minutes, 162 samples: 0 robots stuck, 0 `no path`, 0 bales in the
  air, at most 4 on the pad; 5 `[bales] WARN`: twice 3-4 loose bales on the conveyor's hopper pad (it stands 0.7 m from the
  nursery's E spot; the hand-over as loose bales on the pad is the bugs track's design), three single bales of Lumi's by the
  Shack and the workbench. 250 bales lay at five far bases at the end (not yet re-measured with the far-bale fix).
- Tried and not kept: robots driving the same way easing off behind each other (Haul Bugs 5.7 -> 5.9 reversals a minute with 20
  robots: no gain beyond run-to-run noise).

Open (G11):
- With 20 robots at the yard Haul Bugs still weave when they meet another robot in the open (8.4 reversals a minute before the
  merge): `--bot-motion --motion-debug`. A Haul Bug hands its bales to the belt as loose bales on the pad; one at a time off its
  back would read better (dropped at the merge, see the first commit of this branch).
- Robot speed: Drive Motors x Mk tier takes a Haul Bug to 19 m/s and far beyond at the top; that is not a calm crew to watch.
  A cap on the speed shown, with the rest of the upgrade as carry or rate, needs the goals track (prices, pacing).
- Far bases: 240 robot bales lay at far bases at minute 100 of the soak (Scoopies there, no Haul Bug of their own).
- A Haul Bug still drives up to two hexes onto a lake for a bale lying there (as on main since 26 Nov).
- From the play camera a robot is small against the trash; what it is doing reads from its motion and badge only close by.
  Renders of the lanes: `docs/qa/g11_*.png` when present; software GL, Low: no evidence about a Mac.
- Bot Bay screen: building is one clear step (rendered: pick a robot, price, one button, "Need N more parts"). Upgrading is not:
  it sits behind separate TIERS and FLEET tabs, and five robots show only LOCKED. Next: a robot's upgrades on its own row.
- `planet/sites/hub_purpose.gd:181` still says "while you were away" (travel track's file).
### Track A2 art-town (branch `art/town`), stage 1, 8 Dec
What looked cheap and where each point stands: `docs/art/TOWN_LOOK.md`; boards `docs/art/town_stage1_streets.jpg`,
`docs/art/town_stage1_clean.jpg`. Done: streets and pavements as one dark damp surface that shows the clean-up
(`planet/sites/town_road.gd`, `art/shaders/town_road.gdshader`), darker ground and shallow puddles, the litter art on by default
in drifts, mipmaps on the town kit and junk textures (the facade sparkle), ivy cards on, murals / bunting / awnings faded to the
art direction's palette. Next: junk heaps and clusters, kit plastics, forecourts, mural design, ivy shape, skyline, far shore.

## 8 Dec, track G7 (screens): one look, every screen checked at three sizes

- **Look (ui/inst.gd):** every panel, header, tab, row and button is built in one place. Chosen: painted hardware plates for
  screens (variant b), light glass chips for the in-play HUD; amber is the one action, cream plate = the selected row, no cyan,
  glow, chamfers, scanlines, LEDs or hazard strips in the interface. `--ui-style=a` shows the other variant. HoloFrame, BenchKit
  and UITheme keep their APIs and draw the new look. Boards: `docs/qa/screens/style_a.jpg`, `style_b.jpg`.
- **Checked by rendering** every screen at 1280x720, 1440x900, 1920x1080, scale 1 and 1.5 (`--ui-audit --ui-audit-shots=DIR`,
  `tools/screens_sheet.py`; sheets and how to remake them in `docs/qa/screens/`). Fixed: HUD text showing through open menus;
  title list off the bottom with three profiles at scale 1.5; Codex tabs broken inside a word; the event banner across a base's
  arrival title; end card text across the rocket; the pause key strip after a resize or under Settings.
- **Message bar:** always whole words (the 150 ms scramble swapped letters for glyphs such as "%": "Se%d Stock").
- **Workbench:** a level readout on every upgrade row, the reason right above a grey button, locked rows say what unlocks them,
  "need N" said once. Hotbar: the level bar shows when XP comes in; the chest bar has a chest mark.
- **One planet:** while the next planet is closed the pause menu has no Garden Mode / Ark Bridge / Solar system and the Codex
  lists no closed-planet exhibits.
- **Stage 2 (9 Dec, on batch 5):** HUD, title, pause, settings and profiles went back to their own tracks (hud, menus); this
  track keeps the workbench / Bot Bay list, Locker, Codex, Glim, documents, photo panel, the rocket list and map cards (now in
  the look), the system screen and the end card. A picture of the thing you buy: `tools/item_pictures.gd` renders the real models
  once into `ui/pictures/`, `ui/item_picture.gd` maps a row to its picture. The message bar hides under screens that pause the
  game. System screen in one-planet mode: Verdance large, what is left to do. End card (old saves only): a still of the ending
  film's home shot with the title on a plate. Board: `docs/qa/screens/stage2_board.jpg`.
- **Open:** the still on the end card is from a fresh game (the town in it is not green); the title with three profiles at
  scale 1.5 pushes QUIT off the screen (menus track); goals list and Profiles pages are not on the sheets; item pictures for
  Lumi's single upgrades all show Lumi. Nothing here was seen on a real Mac GPU.
- **Open:** a real picture of the thing you buy (workbench, Bot Bay, Locker); the end card and the system map card in the new
  look; the rocket list and the map cards are other tracks' files (still teal); the Bot Bay's own screen, the goals list and
  the title's Profiles pages are not on the contact sheets yet. Nothing here was seen on a real Mac GPU.
### Track G4 playtest, stage 2 (9 Dec, on `wt/batch5` 5726ce9)
- Merged batch5 twice (conflicts: slice_orbit, key_hints, check_exit, travel walk, locale, roadmap). Full run on 1f75330:
  GUT 1721/1724, check_exit 39 jobs, 4 failed (`walk_travel`, `walk_travel_all`, `beam_audit`, `walk_input`); all of these
  and the 3 GUT failures fail the same way on a clean worktree of batch5 5726ce9. Nothing fails that passes there.
- First-time play of batch5 to the second base: table of every "did not know what to do" moment at the top of
  `docs/archive/PLAYTEST_CRITIC.md` (first robot now at 7.2 bot minutes; bursts at 7.0 and 39.8; "shuttle" against "rocket";
  "Bloom Core", "District", "Thriving" untaught; a 4.6K gift while saving 2K).
- Controller: `walk_pad_screens` also walks the pause menu's Codex, Keepsakes and Radio and Glim's panel; the radio's
  hint said "N / Esc close" on a pad. Rebinding onto the radio's N / Garden's H shows a conflict now.
- `tools/save_storm.gd` (`--save-storm`): during an autoplay, the live state's key paths before and after every save;
  a planted key is reported LOST; 166 saves at home and 94 at a far base lost nothing.
- Open: frames of base 2 and of the ending on this tree looked at; photo mode on a controller (its dev flag opens it at
  once, so it needs the camera bot built in the walk); Rename on a pad; a real controller.

### Track G4 playtest (branch `game/playtest`, 8 Dec), stage 1
- **Play-tester's list:** `docs/archive/PLAYTEST_CRITIC.md` (boards `docs/qa/g4_critic_board.jpg`, `docs/qa/g4_pad_board.jpg`): a
  105-bot-minute soak with the clarity log from New Game to the Mk V drive (0 script errors, no stuck spot; the story ends at
  102.6 bot minutes), the rendered home walk and the pad walks' frames, looked at. No blocker. Worst: 8.9 bot minutes of one
  bale loop before the first robot; the release ends in a toast; the map says "0% CLEAN" at the step that should reward ten
  hexes; workbench / Bot Bay text over the busy world; three texts on one spot at the workbench; "While you were away".
- **Controller:** three walks with joypad events only, all in tools/check_exit.sh, each failing on any key or mouse event and
  on a key or mouse name in any text on screen: `--walk-pad` (film to the first robot, Quit and Continue twice),
  `--walk-pad --walk-pad-screens` (Locker, a rocket flight), `--menu --walk-pad-title` (title and profiles).
  Fixed: "Mouse sensitivity" on a pad (one "Look speed" row), key tags in the pause list and key list, the D-pad cap, A on the
  rocket's Fly (the travel track's four lines), the Locker's preview hint.
- **Save fault found by the full run and fixed:** a Bot Bay bought at a far base was forgotten at the next save
  (`GameState.orbit.bot_bays` was not among the keys `persist_save` keeps); it made `walk_travel` fail whenever an autosave fell
  right after the build. `tests/test_g4_save.gd`.
- **Open (next stage):** the film and the travel frames looked at; photo mode, the radio, the Glim panel and the far bases on
  a controller; Rename on a pad; D-pad down opens the Command view by accident; nothing was tried on a real controller.
## Track G3 (qa), 8 Dec: stage 1

- **World events and saves:** the event running at save time is saved and comes back at load (systems/events.gd, `tests/test_event_save.gd`).
- **Map (M) by a machine:** opens on a side of Lumi with nothing solid, collider or drawn mesh, in its view; the camera stops before a wall (ui/globe_view.gd). `--walk-map` step 8: 26 openings by the built start yard's machines, in the lean-to and at base 2; rendered frames looked at.
- **Hub 4 pocket:** kerb wrecks keep clear of sidewalk props; `--target-reach` PASS on 10 hubs; `target_reach` and `city_walk` in tools/check_exit.sh.
- `tools/check_old_ledger_save.sh` no longer writes into a tracked file.
- **Stage 2 (same day):** the play-tester's map notes done (one hint line, bigger globe with the world dimmed, no overlapping base names, WREN's line waits, the card leads with this base; boards docs/qa/v15qa_map_look.jpg, v15qa_map_lean_to.jpg); the parked rocket is solid (`tests/test_ship_solid.gd`, V15); `--walk-map` fails on any hidden-but-solid collider near a pad (the Locker's wall; the stations branch's fix of it is the one kept). From game/first-play: base names kept back on the globe, the chest's whole number.
- **9 Dec:** audits made steady (target count 1426 on 3 hubs, 5746 on 10; site-reach hub 1 10015 m2: they measured too early, the world never differed; QA V18); the opening walk's digbale step empties Lumi's hands first (V19); new dev checks `--cam-wall` (play camera never in or behind a wall, V20), `--bale-spots` (a bale by every station is picked up: the workbench is not, V21, with the feel track), `--mesh-at` (drawn vs solid at a spot, V23); outpost ruins batched: colliders and repair as before (V22).
- **Open:** V21 the workbench takes E from a bale in reach; V23 Lumi passes through the pod's open hatch door and the broken bench's slumped pegboard (small, in the opening's path: not changed); `--bale-spots` and `--cam-wall` are not in check_exit.

### Track A3 art-bases, stages 2-3, 9 Dec
Owner's rule kept: nothing is lit on landing. Fixing a workbench (the start yard's or a far base's) brings its base alive in
one beat: the bench's storm lantern and the bin bay's lamp stutter on together (0.5 s dark, 0.65 s stutter, steady from 1.15 s;
`YardArt.FIX_DARK_S`, the sound `bench_on` is timed to it), a far base's pad-edge lenses follow. Far bases have the Settlers'
field bench (`YardArt.field_bench`) in place of the orange stand-in. Yard lights: no shadows, fade from 40 m, on Low only pool
lights. Thin kit parts are drawn without bevels: workbench 22.1k -> 8.4k triangles, Bot Bay 31.1k -> 11.4k. Pad arrows worn.
Look tools: `tools/base_shots.sh OUT --base-shots-fix` with `FIXED_FPS=30` (frames across the fix),
`--faryard-look=PREFIX --faryard-look-time=T` (a far base at its own local time, before and after waking).
Boards: `docs/art/bases/stage2_first_night.jpg`, `stage3_far_bases.jpg`. Open: Air Scrubber in the yard (needs a collider:
G3), rocket Mk II-VII / Locker paints / lift-fan disc, `--faryard-look-time` does not give night at every base (Bus Depot).
### Track G8 film (branch `game/film`), stage 1, 8 Dec
- Opening film re-rendered on the art-overhaul tree and judged shot by shot (boards: `docs/art/g8_film_before_after.jpg`,
  `docs/art/g8_film_sheet.jpg`). Fixed: the dome breaks as glass (shards, a polygonal hole, no frost); the seed vault (drawer wall,
  deck floor, leaf-shaped leaves, an amber emergency lamp, not a red wash); the breach and seal cameras; the ark's lamps and engines
  warm and the garden under its dome matching the vault (docs/ART_DIRECTION.md).
- New: the ending of this release, `story/verdance_ending.gd` (the Cradle comes home; `docs/art/g8_ending_sheet.jpg`). The travel
  code still opens the "to be continued" card: G2 calls `VerdanceEnding.play(world)` there.
- Open: the sky shot over the town is still hazy (distance fog and the far skyline: A4 / A2); the vault and the ark are still
  flat-shaded next to the town; the scrambled tail on two WREN lines breaks ART_DIRECTION section 7 but is held by tests in three
  tracks; the ending has been seen only on a fresh, dirty world.

## Hand-off, 26 Nov 2026 (the owner's usage ran out; all helpers stopped)

Main line `claude/kind-wright-rhxixd` (PR #1) at a15039c, CI green, published as the rolling `latest` release on 26 Nov
(Mac: `~/update-greenfall.sh`). Nothing is pushed to it until the full `tools/run_tests.sh` passes on that content (60-80 minutes
on a 4-core cloud box; GitHub's "Build game" takes about 80 minutes, job limit 150).

### Merged and pushed 24-26 Nov (each after a full green run)
- New opening film and "Watch the opening again" (owner items 110-113).
- Sound: sliders, quieter sounds, radio, the first CD in a ray of gold light (items 90-92, 108).
- CI: the GUT crash on GitHub (deferred lambdas outliving their node), the 60-minute job limit, a random music test.
- Walks made reliable (path-planning walker); E follows the prompt; Lumi no longer freezes on the lake's edge; EventBus listeners no
  longer pile up per load (cubes, goal counts and music stings were paid/counted once per load).
- Headless runs no longer make meshes on threads (the engine's dummy renderer is not thread-safe; players were never affected).
- Map: the globe turns with mouse / trackpad / controller, Find Lumi (item 114). Title: no New Game button, profiles (item 115).
- Jump on Space / A (item 116), old saved key bindings fixed on load, the city walk measures with the scoop's real reach.
- Far bases: bin, scale, build spots, own Workbench, Locker and Bot Bay there; bales stay where they lie far from Lumi
  (items 101, 102, 104, far half of 97).
- No progress while the game is closed: offline pay and the away card are gone, save version 6.
- Play-tester's fixes: upgrade card "need N", Shack colliders, junk drawn inside its own hex ("I cleared it, it says 94%"),
  Haul Bugs no longer stuck on lake cells, bales left by the Depot adopted.
- Art guard: `tools/art_guard.sh`, `docs/ART_BASELINE.md`, `docs/art_baseline.json` (run on art merges; not in check_exit).

### Left on branches on 26 Nov (all on origin; picked up by the tracks in docs/archive/HELPERS.md)
- `wt/v13goals` 8ea1810: planting removed, cleaned land greens by itself, shorter goal chain, pacing rebalanced. Conflicts in 16
  files with the no-offline work (both used save version 6); its full GUT never ran on its final sha. -> track G1.
- `wt/v14travel` c0d403b: controller A can press Fly (a controller could not travel at all), a quit in mid-flight puts Lumi by the
  rocket, arrival title on a return, locked-base card line, new walk tools/walk_bases.gd. Its game fixes passed the suite; the new
  walk failed "the beam points at this base's step (hex, -1 m from the pad)" at Gantry Works and Stack Works. -> track G2.
- `claude/practical-meitner-eipd0h` ed190d2 (art overhaul): light, Lumi v2, bases, buildings, shuttle, workers, regrowth, junk
  looks. An earlier head failed one art-guard line (`art/models/outpost/outpost_pad.glb`: no LODs). -> `wt/art-main`, tracks A1-A4.
- Jump leftovers: the hub 4 pocket (`--target-reach` exits 1), target_reach and city_walk not yet in check_exit. -> track G3.
- QA leftovers (docs/archive/QA_VERDANCE.md "First 90 minutes at base 1, again"): map view inside a yard machine, the art guard's
  walk-through props and invisible walls, no 100-minute soak yet, Locker "held: holo". -> tracks G3, A1.
- `claude/greenfall-aurora`: a separate 271-commit redesign line from 9 Nov; not continued (owner agreed); left untouched.
- Not ours, to review: `codex/greenfall-playtest-fixes`, `codex/greenfall-audio-2026-11-26`, `codex/greenfall-review-2026-11-24`,
  and the Mac look-fx review notes (`claude/mac-lookfx-review`, `claude/determined-carson-6u2oj0`). -> tracks G6, G7, A4.
- Found, not fixed: nobody has listened to the sound or the film; nothing has been measured on a real Mac.
- Save bug hunt, 8 Dec (branch `game/bughunt-saves`): fixed: a focus loss behind the loading screen or during the title's fade
  wrote a blank game over the save (`SaveManager.loading()`, `tools/check_midload_save.sh`, not yet in check_exit.sh); a damaged
  save meant a new game (now: every write is read back, the save before stays as `slot_N.save.bak`, load and the title fall back
  to it, an unreadable file is kept as `.broken`, a newer build's save as `.vN`; tests/test_save_damage.gd, test_save_timing.gd);
  a save made during a world event started a new event on every load (the event's start now sets the next wait; the running
  event is still not restored; tests/test_events_save.gd). Open: a full disk could not be simulated; values of the wrong type
  deep inside `flags` / `world` / `orbit` are not checked.

## 8 Dec, one planet: the game ends on Verdance (game/planet-guide, PR 36, on top of game/goals)

Only while the next planet is closed (`Homeward.ends_here()`); `--open-planets` keeps the old campaign.
- **Ending:** six bases awake -> WREN's one line (`closed.home_line`) -> the card "Go home" (`closed.home_step`, beam: the rocket
  from a far base, else the home signal tower) -> `BloomFinale` at base 1 (six lines, not `CradleAnswers`) -> credits -> the end
  card "Verdance is home again" (`closed.card`, ui/to_be_continued.gd draws the Cradle over green hills) -> free play. No exit
  beat, no system map, no Mk V drive, no Cradle Mode / Ark Bridge / Seed Ark. Tools from closed planets cap nothing; research
  that needs them is not listed. Checks: tests/test_one_planet_ending.gd, `--walk-travel --walk-travel-ending`, `--walk-travel-end`.
- **Nothing points away:** systems/one_planet.gd and `closed.hide_codex / hide_research / hide_egg_where`: Codex pages, relics,
  CDs, artists and projects of closed planets are not listed or counted. The base chain gives signal (planets.json,
  story_reasons.json, the shuttle step). Check: tests/test_one_planet.gd.
- **Calm guidance** (story/objectives.gd, goals.gd, wren.gd, ui/subtitles.gd): the tower's lines in order, no toast for a finished
  story step, goals that already hold fold in silently, one "chest is full" float, the objective card owns the beam at a far
  base, the beam leads to trash when none is in reach, a nudge after 50 s without progress. Check: tests/test_guide_clarity.gd.
- Rendered and looked at (software GL): the finale (the ark over the town; its light is a flat cyan cone, for the film track; no
  subtitle showed in the forced fresh-game render, where WREN is not awake yet) and the end card.
- Open: two Ochre songs still play in the background shuffle; card titles say "shuttle" once and "rocket" after; frontier-only
  plants, animals and curiosities can never unlock on the globe; Garden Mode's pause button shows at base level 5; the long
  `--walk-travel` and a full autoplay to the ending are unrun.

## 8 Dec, track G1 (game/goals): main merged, planting's migration is save version 7 (owner item 117)

- **Merge:** main a24e19f into `game/goals` (was `wt/v13goals`). Main's "no progress while the game is closed" keeps
  save version 6 (`drop_offline`); the planting removal is version 7 (`drop_planting`). Saves of version 5 and of
  version 6 both load: `tools/check_old_planting_save.sh` plays each, `tools/check_clock_save.sh` loads a version 6
  save as its sixth load, `tests/test_planting_gone.gd` migrates both. The planting removal is owner item 117
  (116 is the jump). Translations: both sides kept, 3955 strings, six languages complete.
- **Found by the first full run of this branch's head, fixed:**
  - `tests/test_v6pace.gd` price guards: the late prices raised x1.4 on 26 Nov (base 4/5, the sixth station, Mk III,
    the Mk V drive) are back at main's. They only stretched the two longest waits.
  - Save round trip: a cell the garden greened while the survey data still held it as junk was counted clean only
    by the next load, so the planet's clean share jumped on a reload (`PlanetData.set_green`,
    `tests/test_auto_grow.gd`). The round trip's planting checks (seed currency, press hopper, seed tin, planting
    marks) now check that they are gone.
- **Pacing now** (autoplay, bot minutes, `screenshots/autoplay_report_g1_pace.json`; a person is about 2x slower):
  first robot 6.7, Haul Bug 15.7, base 2 19.1, shuttle 25.2, bases woken at 33.7 / 41.2 / 50.0 / 59.6 / 79.7,
  leaves Verdance at 79.8 (main 72648c6: 106.4; 26 Nov with the raised prices: 103.2). Hex levels come by
  themselves: Grassy 4.8 minutes after the first clean hex, Blooming 5.7, Lush 7.7, Thriving 7.9. Longest card
  waits: **Mk III 15.2 minutes (a Parts wall: 400 Parts at about 20 a minute, cubes were there after 0.5)**,
  wake base 3 6.5, the shuttle 6.1, clean 3 hexes 5.8. No stretch over 12 minutes without something new.
- **Stage 2 (9 Dec, on wt/batch5 218bd23):**
  - **Regrowth was switched off by the planting removal, fixed:** every clean cell gets plants within minutes, the
    garden then marked the globe cell planted (state 2..4) and the ground green counted only state 1, so a cell's
    grass, bushes and trees vanished as its first plant came up. Rendered before (`screenshots/g1/trees_1.png`:
    90 hexes at Lush, bare ochre ground) and after (`fixed_2.png`: grass, flowers, bushes, trees). The garden
    leaves the cell "clean" while AutoGrow is on; states 2..4 green like clean ground (same rule as art/light's).
  - **Lush is its own stage**, three minutes after Blooming (they arrived in the same second). Measured on
    cleaned open land, game seconds after cleaning: Grassy 90-170, Blooming 190-290, Lush about 500, Thriving
    550-900. `--life-report` prints hex levels, game time and what stands on the green by kind.
  - **Mk III costs cubes only** (100K; was 400 Parts, then 150). Base 5 opens crew slots, the new robots take the
    Parts, and the card's Parts never added up: 15 and 23 bot minutes in two runs with cubes to spare.
  - **Ten hexes come before the Haul Bug** in the chain, so its card never opens as a bar waiting for plans.
    Base 2 then follows the Haul Bug's purchase directly, and its 150 Parts took 10 bot minutes: base 2 costs
    80 Parts now (3 minutes after the Haul Bug in the next run).
  - **Pacing after these** (autoplay, bot minutes, one full run and one 67-minute run): first robot 6.9-7.4,
    Haul Bug 14.9-16.0, base 2 19.1, the rocket 24.4-29.5, bases woken 31-34 / 41.5 / 49.9 / 62.4 / 70.8, Mk III
    0.7 minutes after base 5 wakes, the "Go home" card at 70.9. No card stands longer than 7.6 minutes
    (wake base 5); Bloom Core beats at 22.6 / 50.1 / 61.0.
  - **The bale line** ("Carry your bale to the scale by the bin" and its beam) is said for the first three bales
    sold at home, then never (it came back on every bale for the whole game; 3 times in the last run).
  - The map hint comes at the second clean hex; the HUD's hex line says "HEX 94% CLEAN".
  - Checked on the merged tree: the Bloom Core is no longer capped at 68% while the other planets are closed
    (the 75% beat played at 62 bot minutes); the far-base wake is one toast.
  - Not applied: the words track's rewrites of goal text (left for it to apply after this branch is merged).

## 26 Nov: planting out, one goal line, travel checked (v13goals, owner item 117)

- **The player only cleans; clean ground greens by itself** (plants/auto_grow.gd, data/plants.json
  `player_planting` false + `auto_grow`, data/hex_levels.json `auto_levels`). The garden sows its own
  plants on soil (never paving), never thirsty, faster with clean neighbours (x3 with all six clean)
  and in rain (x2). Hex levels Clean, Grassy, Blooming, Lush, Thriving follow; quiet, no cubes past
  Clean; field notes for blooms 0 and restored hexes 3 (data/research.json `auto_data_rewards`).
  Seeds are no currency (SaveManager v7 `drop_planting`: 25 cubes per seed, Seedling and Drip become
  Scoopies, planting Requests wait). Seed tin, greenhouse, compost press, seed finds, the seed and
  can tools, garden marks, Seedling and Drip are gone from play; the planting code stays behind the
  switch. Research: the Plants branch is "Nature" (things grow by themselves, faster), the Water
  branch serves the lakes and the Skimmer; Seedling/Drip blueprints became Sorting Arms / Haul Harness.
- **Goal line:** "Buy Scoop Size", "Clean 2 hexes", "Plant the first seed" and "Look at the map" are
  cut; the planting goals (seed, plant, bloom, hex levels, stipend, Seedling, Drip, restore) are out
  of data/goals.json (before/after chain: docs/OWNER_FEEDBACK.md item 117). A save keeps its place
  by step id (Objectives.ORDER_V4, flag objectives_v5). WREN's tower brief is two lines.
- Checks: tests/test_planting_gone.gd, tests/test_auto_grow.gd, tools/check_old_planting_save.sh (in
  check_exit, replaces seed_walk), walk_home part "green" (replaces "garden" and "map"), GoalAudit
  SOURCES mark plants_planted and seeds_unlocked closed.
- **Pacing** (autoplay, bot minutes; a person is about 2x slower): main 72648c6 left Verdance at
  106.4; this branch before rebalancing at 77.4 (the planting chores were part of the length), after
  at 103.2 (screenshots/autoplay_report_v13_auto2.json). First robot 27.8 -> 7.4 (Bot Bay 180 cubes +
  35 parts, Scoopie 150 + 30), Haul Bug 36.3 -> 23.4, shuttle 44.9 -> 34.9, base 4 / 5 / the sixth
  station / Mk III / Mk V drive x1.4 (84K, 210K, 280K, 140K, 700K; **taken back on 8 Dec**, see above).
  Longest goal gaps then: 30.1-49.3 (the first two far bases: clean, wake) and 80.0-91.6 (saving for base 5).
- **Renders** (play camera, Low, 960x540, `--life-clean=5,1 --time-scale=20 --life-tour`):
  screenshots/v13green/regrow_1..3.png (grass coming in, then a lush lawn) and r2_3.png (a Thriving
  hex: grass, flowers, ferns, bushes). Correct and readable; the art session owns how it looks.
- **Travel and bases (read, walked with walk_travel):** the rocket picker lists HOME first and the
  NEXT STOP with why to go, the far base's card says the step (clean N hexes, repair an outpost, wake
  the landmark with its price), the wake says the base keeps cleaning, and the rocket brings you home
  from any pad. Fixed here: Garden Row's reason (the broken seed vault, not an empty seed tin); at a far base the
  wake step's card says the base's current step with its own count ("Clean hexes round this base. Then
  wake its Windpump." N / M); a wake is one toast with its gifts on a row, one sound, and WREN no
  longer reads out the station steps' reasons the card shows. Left for main / the base helpers: "Dig the
  landmark out" (item 101, v10base); "Upgrade it at the workbench" for the rocket's base limit was not
  played; the two far-base stretches above are the longest quiet parts of the line.
- **Not done:** the Homecoming's "Plant the last seed" (one E press at the very end) is kept as the
  story's last beat; frontier/other-planet greenhouse and Water Tank mechanics were only re-worded.
## 20 Nov, v10ui: map mouse control (owner item 114), title without New Game (item 115)

- **Map (M):** the globe is turned by dragging (the ground follows the cursor, a short coast, pole limits), zoomed by wheel / two-finger scroll / pinch, and "Find Lumi" (button, V, double-click) goes back to the opening view. The cause was the map's root Control swallowing the mouse. Proof: `--walk-map` (in tools/check_exit.sh), rendered frames looked at.
- **Title:** no New Game button. The title lists the played profiles (CONTINUE for the last one, a button each for the others), PLAY on a first launch, NEW PROFILE while a slot is free; Start over and Delete are per profile on the Profiles page, each behind a question. Proof: `--menu --title-walk` (in tools/check_exit.sh), rendered frames looked at.
- **HUD base name (critic 7):** the 72516d7 change never reached the HUD (the HUD asks the slice, the method was on the round-world object); wired through and checked on the pad by `--walk-map`.
- **Follow-up (24 Nov):** Lumi no longer dozes off while holding the map (a snore's "z" floated over the globe in a rendered run; `--walk-map` checks it). The title no longer logs "Couldn't open directory" for never-played profiles. `--walk-home` failed twice here on the money the game pays while the walk reads the card (a bale pressed in a salvage surge pays over 1K): main's v9a fixes cover both (the shuttle's count and "price is paid" checks, a reload that saves up while the card fades in); this branch's own versions were dropped at the merge. Found, not fixed: a world event running when the game is saved is not saved, and its countdown stays at 0, so a new random event (toast, WREN line) starts the moment the game loads (systems/events.gd: only `_finish` resets `next_in`); 6 of 18 loads in one home walk started a Salvage Surge.
- **Open:** real MacBook trackpad feel (drag speed, coast, scroll speed) and a real controller on the new title list are not verified here. v10snd's `walk_radio` and v11film's rewatch option must use the title's `_continue` / `_play` buttons (there is no `_new_game` any more).
## Jump (v11jump, 20 Nov, owner item 116)

- **Built:** Lumi hops on Space / A (rebindable "Jump"; scoop's second key moved from Space to X). 0.6 m held, smaller on a tap, 0.41 s in the air; onto things up to about 0.85 m. Numbers in `data/patch.json` "jump", how-to in docs/ADJUSTING.md "Lumi's hop".
- **Rules in code:** junk heaps stop him at any height; from a height he does not pass over what a hop from the ground below could not clear (no leaps over walls, no bale stairs); a rescue lift to open ground when a hop leaves him shut in and he keeps trying for 6 s.
- **Checks:** `tests/test_jump.gd` (20), `--walk-jump` (in tools/check_exit.sh), `--city-walk` and `--target-reach` list what a hop opens (planet/sites/jump_reach.gd); `--orbit-hop=K --hop-skip --spot-probe=hubK:x,z` looks at a spot they print. A frame burst of a held, a tapped and a running hop (`--walk-jump-shots`) was looked at after merging main (24 Nov).
- **24 Nov (hand-over):** the audit's leaps from the ground let his underside pass 0.94 m up and its height cache answered for heights up to 6 cm off; both fixed (a leap clears only what a step up reaches, `tests/test_jump.gd` holds the motor off a thin 0.90 m rail). The audio dump manifest the branch had committed by accident is untracked again.
- **Open:**
  - Feel and sound on a real MacBook and controller were not judged (numbers and rendered frames only).
  - On a controller A is "use" first, so there is no hop while carrying a bale; a free button would need another action moved.
  - **`--target-reach` exits 1 on hub 4** (it passed before the hop audit existed): a gap 1 m wide and 5 m long between two buildings (town spot -0.4, -48.3), closed by a 6 m pillar at one end and a 0.9 m street-furniture box at the other. A hop from a 0.77 m street prop 2 m away clears the box; from inside nothing gets him back over it (0.83 m reach). The rescue lift covers it (`--spot-probe=hub4:-0.4,-48.3`: flood SHUT IN, 16 cells), but at 7.2 m2 it is over the 6 m2 (`JumpReach.POCKET_MAX_M2`) the audit leaves to the lift. Not changed here, a decision: keep street furniture out of narrow gaps between buildings when a town is built (removes such pockets at the source; moves furniture in every town, so every audit reruns), or judge a pocket by its shape as well as its size (a 1 m alley is no yard). Cause found 26 Nov (`--pocket-dump=4,-0.4,-48.3` style dump): a kerb wreck (site -0.08, -50.75) parked 0.7 m from a bin (2.5, -48.8), with a 6 m dressing pillar at (-2.92, -48.33) on the sidewalk, shuts a strip of sidewalk. A fix (kerb wrecks keep 1.3 m from sidewalk props, sliding along the kerb) is in commit 32c5090, reverted untested; next: re-apply it, then `--target-reach`, `--site-reach`, `--hex-audit`, `--hex-audit-hubs`, the walks.
  - Done 26 Nov: `--city-walk` counts a piece reachable within the starter scoop's real reach (stats.scoop_reach + Patch.SCOOP_AHEAD, 2.65 m); `--city-walk-scoop` proved it with the scoop key (piece 7823 at 1.66 m taken); `--city-walk-plant` still fails (exit 1) on a planted unreachable piece.
  - Most Verdance towns have a few small pockets among street furniture (0 to 7 per hub, nearly all one 0.5 m cell, the largest 2 m2 in the start town) that the audit's generous hop can reach with no hop back; the rescue lift is their way out. Sealing such pockets when a town is built would remove them at the source.
  - The older "shut-in spots inside outpost ruins" that `--target-reach` notes (16 across the hubs) can now be hopped into; the same rescue lift covers them.
  - Done 26 Nov: an old saved scoop binding loses Space once on load (`Settings._drop_space_from_old_scoop`, tests/test_settings.gd).
  - The draft controller pass of the opening (`--walk-opening --walk-opening-pad`, never run to the end before) ran once on this branch: every A press by a prompt used it (the bench, bale pick-ups; the walk does not count hops). It fails on glyph text (the key strip and the bench prompt show keyboard keys) and on a hex left at 94% with no A press in that part. Not compared with main.
  - The first-minutes key strip does not show the jump (it is in the full list and in Controls).
  - Other planets' towns were not audited (only Verdance's hubs).
## Art guard, 26 Nov (v14integ)

- `tools/art_guard.sh` (docs/ART_BASELINE.md): proves an art drop did not break the game against
  `docs/art_baseline.json` (main 72648c6, software GL here): mesh vs collider in the start yard and town
  (walk-through props, invisible walls), walkable area and reach, targets, load time / longest frame /
  hitches, triangles per model and per procedural build, texture import settings, LODs, default-white
  surfaces, Lumi's rig contract (members the code uses), every Locker choice still changing Lumi, the
  opening film's cues / anchors / looked-up nodes, lighting / sky / water settings (WARN), and
  (`ART_GUARD_RENDER=1`) draw calls and frames at 10 fixed views by day, dusk and night.
  Each world check caught a planted fault (`--fault=all`); clean main passes. Not in check_exit
  (five globe builds); main runs it on each art merge.
- Found on main by the guard (baseline, not fixed): 15 walk-through spots (the bench's pegboard
  "Upper" and the workbench, 13 street furniture pieces, a landmark body, the pod's door edge) and 31
  invisible walls (mostly street-lamp posts whose lamp is a MultiMesh the headless audit cannot read,
  the Locker cabinet's collider, a First Seed prop). The Locker's "side" colour and the "holo" held
  item change nothing on Lumi.
## Art overhaul, from 26 Nov (branch claude/practical-meitner-eipd0h; state in studio/)

Owner's order: 1 light and atmosphere, 2 Lumi, 3 buildings and the start town, 4 the bases, 5 the
shuttle, 6 Scoopie and Haul Bug, 7 regrowth. Brief, bars and the round ledger: `studio/BRIEF.md`,
`studio/BARS.md`, `studio/ROUNDS.md`. Fixed views: `tools/art_shots.sh OUTDIR` (start pad at noon,
dusk, night and morning in one load; the lake shore by night and day), numbers with
`tools/frame_stats.py`, boards with `tools/art_board.py`.

- **Stage 1 done (light, tone, atmosphere):** one strong sun against a fill that is the sky from
  above and the ground's bounce from below; a blue dome over a low dust band; round stars; the night
  lake mirrors the night sky and the moon (it was a black band: 5.75% of the frame pure black, now
  1.7%). Board: `docs/art/stage1_light_board.jpg`. Load time and hitches unchanged (headless).
- **Guide marks (owner, 26 Nov):** the trail is four slim chevrons that drift slowly, the beam and
  ring pulse less often (story/waypoint.gd), the objective hex beats at 0.6 Hz.
- **Open:** nothing here was seen on the Mac (Forward+/Metal, High preset: SSAO, glow, four shadow
  splits) or at 60 fps. The noon pad is still a pale slab (its material, stage 4). Stages 2-7.

## Walks reliable, 20-24 Nov (v9a, task 195)

What the failing walks were, by evidence (logs under screenshots/, spot tests in tools/walk_opening.gd):

- **Game fault, fixed (719cef2): Lumi froze on the lake's edge by the bin.** The hex under a point was
  decided with 32-bit dot products, so within a few centimetres of a hex edge land and water speckled from one
  5 mm step to the next. The shore rule slid Lumi into that band and its "ended in water: put back, no speed"
  rule then held him still whatever key was held. Lumi's water tests now use `hex_at_exact` (64-bit, one sharp
  edge) and the shore clamp wants land all the way to its probe, so a corner of the lake nearer than 1.2 m
  turns him too. Check: `--walk-opening-spot=x,z --walk-opening-spot-goals=shore` (64 key pairs against the
  shore; 3 dead spots before, 0 after), in tools/check_exit.sh as walk_opening_spots.
- **Game fault, fixed (719cef2): E dug a buried part while the prompt said "pick up"** (a bale pressed over a
  part: the opening walk's "bale: E picks it up", then "carrying it, the beam goes to the scale" and
  "stepping on the scale sells it" fail after it). E now follows the prompt's order (player/patch.gd
  `_handle_interact`). Check: spot goal `digbale` (failed at yard (-7.0, -3.0) and (-14.7, 5.1) before: E dug,
  +5 parts; passes after), in walk_opening_spots.
- **Walker faults, fixed:** the opening walk pacing by the Shack's back wall on the way to the Bot Bay (main
  ded0ea2's CI run) and by the workbench came from the walker before it planned a way round (1393892): the
  wall is visible and its collider matches it, Lumi moved at 3.85 m/s along it. walk_opening_spots now also
  walks from that spot (yard -10.5, 7.7) to the Bot Bay (`x,z@goal+goal` gives a spot its own goals).
  walk_travel "no Parts" read the sentence behind the card instead of the card (the chest line wins the hint
  when the chest is full; the price stays in the chips), and the travel walk skipped the restart checklist
  without telling the card, so at station 2 the card still read "Fix the Settlers' old bench".
- **Walker faults, fixed (walk_home, main's runs on 5807cd9 and v10snd):** the game pays while the walk reads
  the card. Measured: a start-area hex a robot finishes pays 221.75 cubes at once (bonus 122 + field notes),
  25 more for its first level, and a Lumi level pays 30 s of income up to 0.4% of all cubes earned (400 at
  300K earned). "shuttle: the card counts the cubes saved toward it" wanted 200-400 two seconds after the walk
  set 200 (and read "1.42K" as 1.42): it now wants exactly the 200 plus the game's payments since. "shuttle
  just built: saved and loaded (kill)" saw "0 / 600" become a full bar: a robot finished the outlined hex
  while the walk quit and came back (cubes 0 -> 1466.8), the price was covered, so the card shows the step's
  own count, as in play. That is af48bf9's case (money earned in play while the walk reloads; money that
  appears in the load itself still fails), which main did not have yet; 508fa70 does the same while saving up
  (save and load agree, the count reads what he has now, the payers since the load are printed;
  `--walk-home-fault=tower2` still fails, `--walk-home-earn=tower2` passes). "shuttle: the price is paid" (1322
  left right after the click) now checks the change log: the price taken, and what is left equals what the
  game paid since. Every payment of 300+ and every Lumi level is printed as a `[walk-home] note`, and the
  change log after the shuttle is built; `--walk-home-paylog` prints every payment with its payer. Also
  measured: base level 2 and the shuttle stand on no start-area junk, so a load has nothing new to tidy.
- **Game fault, fixed (3e6cb19): every world load added one more EventBus listener** (the 1.2K-1.5K cube
  jumps the home walks saw: v10snd's shuttle card, main's "shuttle just built (kill)", two runs here).
  Research, Goals, Achievements and MusicHooks connected EventBus signals to lambdas that use no member of
  the node; such a lambda is bound to the script, so it outlived the node on the autoload. After 12 world
  loads a robot's hex paid its field notes 12 times (+121.75 bonus, then +100 x 12; the change log showed
  it), each scoop counted 12 times toward junk_scooped, each restored hex toward hexes_restored, and the
  music stings played 12 times. They are methods now. tests/test_bus_listeners.gd fails on the old code
  (5 of 5) and passes. Other EventBus lambdas use a member of their node and die with it.
- **Game fault, fixed (0188201): the fauna perch scan raised a SCRIPT ERROR** on a mesh the headless
  renderer held no arrays for (FaunaSpace.top_point; 7 times in one home walk). Skipped, named once.
- **Game fault, fixed (36c1ee1): the prompt offered E while the bale press ran** and E did nothing then
  (walk_travel "E by the cleared outpost ... repairs it", 2 runs in 8: the auto-compactor pressed the full
  chest by the kiosk, cubing 1.53 s). The prompt is empty during the press (test_no_e_prompt_while_pressing_a_bale);
  the walk waits out a press and empties the chest before the repair, and reads Lumi's own prompt.
- From the code, not played: the Shack's side panel (planet/sites/yard_site.gd "side") has no collider (the
  StaticBody holds the back wall and the two front posts), so Lumi could walk through it. Not a stuck.
- Other code still uses the 32-bit `hex_at` (robots, junk, the card's hex): the speckle at edges is still
  there for them. Not known to break anything; worth a look if a robot dithers on a shoreline.

## 20 Nov: the opening film rewritten and re-shot (v11film, owner items 110-113)

- The film is new end to end: 21 shots, one voice (WREN, ten lines), about 117 s
  (`data/intro_shots.json`, `story/intro.gd`; how to change it: docs/ADJUSTING.md "The opening film").
- New ark (`story/cradle_ship.gd`, built in code; `art/models/ship/ark.glb` is no longer loaded) and
  new pod (`story/escape_pod.gd`, a drop capsule). The same models serve the yard, the finale, the
  telescope and the Homecoming (its rocket now docks at `CradleShip.dock_world()`).
- The seed vault set is the inside of the ark's garden dome (`story/space_stage.gd`).
- The tray Lumi saved stands in the crashed pod's cabin (`story/crash_site.gd`).
- "Watch the opening again": pause menu for the first 30 minutes near the pod, Codex for good. A
  rewatch plays with the game stopped and changes nothing (`tools/check_rewatch.sh`, in check_exit).
- 24 Nov, second look at the whole film (v11film): the ark burns and smokes after the hits, the
  parting is Lumi's last look up at it from the falling pod, a hanging grow lamp, real seedlings, a
  continuous smoke trail, the crash plume rises after the crash shot, the first CD is out of the film.
- **Open:** nobody has heard it (sound levels and the three song hits are by measurement only); not
  seen at 60 fps or on the Mac's renderer; the Homecoming, the Bloom finale and the core-charge
  memories show the new ark and vault but were not re-rendered; a rewatch at night or with machines
  built shows the yard as it is then; "the rocket design" was read as the ark and the pod, not the
  buildable shuttle.

## Status at the stop, 18 Nov (owner playtest 3, items 89-109)

The owner asked to end all work at a good stopping point.

- **Pushed** (origin 8bd0593):
  - Ledger removed (item 105).
  - Audio-mixer crash fix (MixBarrier) and quit-hang fix (build_budget force_sync).
  - Workbench gone after returning, fixed (103), and the ship now flies nose first (100).
  - v10pace (97 yard, 98, 99, 106, 107; critic 6, 9, 11, 12, 16).
  - v10ui (89, 93, 94, 95, 96, 109; critic 7, 14, 17, 18, 19).
  - The full local suite passed on these.
- **CI on 8bd0593 failed:** GUT crashed with SIGSEGV right after test_frontiers.gd started (it passes locally). The crash is on the main thread, in a GDScript lambda call (gdscript_lambda_callable.cpp). Most likely a timer, tween, deferred call or signal lambda left by an earlier test (test_fauna*, test_field, test_first_hour, test_first_seed_hint, test_flat_import) fires after its object was freed. Not reproduced yet.
  - **Cause found and fixed (v10ci, 20 Nov):** `FirstSeed._resume_planting` deferred a lambda that uses the node (`(func() -> void: ...).call_deferred()`); tests/test_first_seed_hint.gd frees the node in the same frame. For such a lambda the engine keeps only the node's address, so at the next frame it ran on whatever lay there (on the CI runner: a wild pointer, signal 11). All 25 deferred lambdas in node functions are methods now (the engine drops a deferred method when its node is gone), and the two flyer tweens that can outlive their owner (robots/robot.gd, automation/auto_baler.gd) reach it by weak ref. `tests/test_deferred_calls.gd` replays the fault and scans the scripts for the pattern. Rule: never `call_deferred` a lambda from a node's function; a tween on ANOTHER node must not use `self` in its lambdas.
- **Merged on local main, not pushed** (the combined full run was stopped): v10guide 4148bc4 (critic 3, 5, 13, 20, 21, 23). Its own full run passed on its branch.
- **WIP on helper branches** (local worktrees under /home/user/gf-wt), not merged:
  - v10base (101, 102, 104, far half of 97; critic 1 bale rain, 4, 10, 15, 22), handed off 24 Nov: every far base
    has its own bin and scale and marked spots for a Workbench, Locker and Bot Bay (played by `--walk-travel`,
    rendered with `--faryard-look`); the far pads keep their junk; bales left behind sleep where they lie; E
    picks up the bale the prompt names. Far-base pace measured by autoplay: station 2 3.7-4.4 bot min (was 8.0),
    station 3 5.6 (was 9.4) once the bot stopped walking across the town to the far Workbench. Still open:
    the main card says only "Wake base N of 6" through the cleaning (the step and its count are on the far
    base's own card, HubPurpose), and the wake's
    6 toasts and 2 WREN lines come together (critic 15). The opening walk's stuck spots by the Shack were the
    walker's (v9a's way-round planner, merged).
  - v10snd (90, 91, 92, 108: sliders, quieter stingers and ambience, radio and first CD).
  - v10ui follow-up renders.
  - v9a walk fixes and Pace.heavy_hint.
  - Each helper's final note is in its branch log.
- **Open:**
  - Message bursts at the tower and the seed.
  - The night lake is nearly black.
  - A 7-minute gap while saving for the shuttle; the 2000-cube shuttle price has not been through autoplay.
  - walk_opening's occasional stuck spot by the workbench.
  - A second play-tester pass after all merges.

## Current state of round Verdance (2026-11-10)

The round world is the game, and the work is on its first planet, Verdance. The owner's bar: it must feel finished, with no glitches, easy progress, and simple enough for a young kid (docs/OWNER_FEEDBACK.md, items 1-56). This section is the one status summary; everything below it is the detail and the history.

**Done**
- **Start:** a clean loading screen, High quality by default (owner item 96; Low on hardware that cannot run it), simple settings, robot beeps under the intro lines, and an opening film in three beats that ends on the game camera with no cut (shot table: `data/intro_shots.json`).
- **World:** Verdance has flat-world trash density. Every hub is a town with its own character, with street furniture, outskirts and waterfronts, and the land between hubs has junk fields, suburbs and industrial edges. Lakes read as water, and the shorelines are clean.
- **Start yard:** a flat, clean pad with trash right up to its edge, the bin bay next to the workbench, a fitted pod collider, and a tall smoke plume that marks home. No vehicle or buddy at the start.
- **Guidance:** one goal timeline with one card. The beam and ring lead only to places. Hint lines cover a full chest, a piece too heavy, too few cubes, nothing nearby and the way home. WREN says why you are cleaning and narrates the goals once the tower is up. Messages and beeps are cut down, and one-time lines play once.
- **Hexes:** a hex counts as clean at 95% and the rest is swept away. The first hexes hold no large items.
- **Workbench:** tiers unlock the tabs (Bot Bay, Research Desk, Request Board). Rows keep a fixed order, a click shows details, and locked rows say what unlocks them.
- **Robots:** the Scoopie comes first. Haul Bug and Skimmer plans arrive later by themselves. Haulers take Lumi's bales. The Command view works on a controller.
- **Base 1 before the first flight (v10pace, playtest 3):** the Bot Bay is its own yard machine; after the seed: a second robot, the Haul Bug (carries 6), 10 hexes, the map, base level 2, then the Shuttle is built on the pad (2,000 cubes, 100 Parts) and only then the card says fly. Finds pay half the Parts, seeds and Parts are whole numbers, no look before the Locker, a 36-minute day that starts in the morning. Numbers in docs/OWNER_FEEDBACK.md items 97-99, 106, 107.
- **Story order (v8bot, item 79):** clean the glowing hex, Bot Bay, first robot, "Clean 2 hexes" (card: "Your robot cleans on its own."), "Clean 3 hexes" (WREN: "Your robot cleans on its own. One more hex, Lumi."), the first seed. There is no "show your robot where to clean" step and no zone goal: every robot type works on its own around its hub (nearest work first, robots spread over different hexes). The Command view (B) and zone painting stay as an optional feature the game never asks for; the first-minutes key strip leaves B out (the full list keeps it). The autoplay paints zones only with `--autoplay-zones`. Old saves on the zone step move on to "Clean 2 hexes" (`Objectives._drop_zone_step`, flag `objectives_v3`).
- **Command view calls (v8bot, item 81):** a painted zone calls the N robots of its job nearest by travel (`SphereCrew.zone_count` / `set_zone_count` / `_assign_zones`, `u["called"]`, saved as `zone_n`); the card's "Robots here: - N +" sets N (default all; click, keys - +, D-pad left / right) and shows how many are on the way / working there. A newly called robot drops a job outside the zone at once. The rest leave the zone to them while they have other work. The Haul Bug nag waits for its plans (`CrewTalk.needs_hauler`); in the Command view the event banner and the play HUD step aside. Dev: `--crew-zone=N --crew-zone-n=K --crew-zone-log`.
- **Growing and water:** plants are visible (sizes, soil, thirst). The first seed has a beacon. Hover Jets are needed to cross lakes.
- **Glim:** a story build, the lantern bot who held on to the pod.
- **Music and sound (v10snd, items 90-92, 108):** no song until the first CD (Sunbaked, by the bin); then the radio (N, Pause > Radio: random songs, stop, any found song), every song at random with 3-7.5 min gaps. Sliders for Reward sounds and Wind and animals; no purr; quieter wind and birds. Checked by `--walk-radio` and `tools/check_audio.py` (rotor rule); nobody has heard it.
- **Reach:** every collectible and objective target stands on reachable ground (`--target-reach`).
- **Map:** our own survey style with sprout, Lumi and plume glyphs. Travel is at the rocket (press E), not in the map. Glyphs no longer cover each other on the start hub, the map is the planet progress view (item 109: whole-number % clean, a row per base area, always live and free), and the round game has one system map.
- **Text:** all 3,992 strings are translated into German, French, Spanish, Brazilian Portuguese, Simplified Chinese and Japanese. A test fails when an early-game string has no translation.
- **Screens (v6screens):** every 2D screen fits 1280x720, 1920x1080, 2560x1080 and 1280x800 at interface scale 0.8-1.5 in all six languages and pseudo, and works with a controller alone (focus always shown, B closes). The WREN line keeps off Lumi and the goal card. Settings no longer offers Number format, Best-value tags or the Pseudo test language. Checked with `--ui-audit` (docs/archive/QA_VERDANCE.md); not yet seen in a render.
- **Checks:** the unit tests, the save round trip on the globe (with the shared-state checks of `tools/shared_roundtrip.gd`) and the two-process orbit reload. The dev checks are listed in CLAUDE.md.

- **Owner playtest 2, 13 Nov (owner items 76-85, docs/OWNER_FEEDBACK.md):** the first real play on a MacBook found what the bot could not. Fixed and merged: the first seed could not be planted (the greenhouse stood on a road and its beds took no seed; beds are soil now, the greenhouse stands 40 m east of the bench, every refused attempt says why, `--seed-walk` plays the step with real input); a starter hex stuck at 94% (junk hidden under the greenhouse; `--hex-audit`); no large items within 50 m of the yard (`data/start_area.json`); the cat's purr and the dust-wind bed rattled laptop speakers (`tools/check_audio.py`, `--audio-capture`); world sound kept playing while paused; the "paint a hex" story step is gone and Scoopies work on their own; in the Command view painted hexes call the closest robots at once with a "Robots here" count, and the event banner and play HUD are hidden; the Continue button's summary line fits; building faces on one plane flickered in motion (`--bld-zfight`, `--bld-watch`). The loading screen stays as it is (asked for, then withdrawn). **Not confirmed by the owner yet:** all of it, above all the sound (fixed by measurement only) and whether the building shimmer is gone on the Mac renderer.

- **Goal audit, 13-14 Nov (owner items 86-88, docs/archive/GOAL_AUDIT.md):** every Verdance goal is now played with real keys, mouse aim and clicks, on every test run (`--walk-opening`, `--walk-home`, `--walk-travel`, `--walk-goals`, `--seed-walk`, all in tools/check_exit.sh), with save and reload in the middle of steps. It found what the bot had hidden. Game-stopping, fixed: the chest did not empty at the bin the beam points to; the scoop missed pieces lying over a hex edge; E at the rocket did nothing; a dead goal froze the goal chain; no "Build the drive" button; no finishable hex at any far station with starting Lift. Also fixed: research completing itself, the Requests board announced while hidden, a bale by the bench blocking the bench, the water card covering a later step after a load, building sides drawn black, E spots too close together. New: the visual objective card (picture, short title, cost chips), a toast queue with lines of 12 words or fewer, keys always from the bindings, "Needs Lift N" marks, a marker on every cleaning step, the opening film re-shot (19 shots, `data/intro_shots.json`), and sound variety (`check_audio.py --repeat`). **Not verified by anyone who can see or hear the game at real speed:** the film's motion and sync, all sound, the look on Forward+/Metal. **Not run:** the opening with no cube top-up (`--walk-opening-full`) and a controller pass (`--walk-opening-pad`), both drafts. Small leftovers: one checklist card line is cut off; the hex outline is faint at 12 m in daylight.

- **No progress while the game is closed, 20 Nov (owner item 110, "not when i log off"; v11off):** the away / offline earnings are out of the game (`core/offline.gd`, the welcome-back card, the "While you were away, your robots earned N cubes" line, the jump on load in OrbitCrews). A save loads as exactly what was saved whatever the system clock says. Research, the rocket's cells, other planets' crews (`systems/remote_progress.gd`) and care packages count play time (`stats.time_played` / `EventBus.sim_tick`), so they also stand still while paused. Robots working where Lumi is not while the game runs are untouched (far crews, base keepers; rates in `core/crew_rate.gd`, region maths in `core/sphere_work.gd`, was sphere_offline.gd). Save version 6 (`SaveManager.drop_offline`). The sparse garden save now keeps each plant's growth inside its stage. Checks: `tools/check_clock_save.sh` (in tools/check_exit.sh), `tests/test_offline_gone.gd`, `--work-watch` (24 Nov: a pause right after a robot's bale still paid its field notes, 10 cubes, while paused; the notes now wait for play, `--work-pause-bales=N` checks it). Open: on 24 Nov, before main's v9a walk fixes were merged here, walk_opening stuck twice in two runs at the two spots v9a fixed (by the bin's lake edge with a bale; behind the Shack on the way to the Bot Bay), and walk_home failed once in two runs: E at the bench did not open it from tower2 to research1 while a Salvage Surge was on, then did again (cause not found; it now prints what took the key: prompt, interactable, carried, buried part, input). Also open: a played flight to another planet and back (planets closed); the telescope's remote view pauses the game, so its "waiting for you" number stands still while you watch (its picture still moves). Entries below that mention offline pay, the welcome-back card or research on "real time" are history.

- **Ledger removed, 15 Nov (owner item 105, "remove this whole ledger thing it makes no sense"):** the antagonist arc is out of the game: no LEDGER voice, coupons, dump drones, Signal Jammers, relay cutscene, seed drones, Ledger Audit event or telescope wreck (`story/ledger*.gd`, `data/ledger.json` and their tests deleted). No card step, goal or achievement depended on it. The story has no villain now: long ago miners dug up the worlds and left the trash; 75 texts that named the Ledger say so in plain words in all six languages (docs/STORY_ARC.md "No villain"). Save version 5 drops the old keys (`SaveManager.drop_ledger`), keeps the memo shard and the Codex page under new ids and pays built jammers back. Kept on purpose: the planets' yellow paint is still called `ledger` inside the planet art scripts (a colour name the player never sees). Entries below that mention the Ledger are history. Checks: `tests/test_ledger_gone.gd`, `tools/check_old_ledger_save.sh` (in tools/check_exit.sh).

**Open**
- **Release check (v7play, docs/archive/RELEASE_CHECK.md):** a full bot playthrough to the drive (145 bot min), saves and reloads at five awkward moments, every menu path, and all the checks. Two things stand between Verdance and release: a crash at quit while a hub town builds (v6qa's Q7 is back: `--orbit-walk-in=1,380 --quit-mid-build=30` exits 134), and the owner's yes on the end-of-Verdance moment. Other planets are closed for now (data/homeward.json `open`, `closed`), with a "to be continued" beat after the drive. Should fix: first-hour gaps (13 and 11 min), the Haul Bug wait card, the far-station chain unmeasured by the bot.
- **Renderers:** every render so far used opengl3 (Compatibility). Nobody has looked at Verdance on Forward+ or Metal, and the owner's Mac perf run (`--quality=1 --perf`) is still to do.
- **Look:** the globe's light was harsher than the flat world's and the pad looked pale at noon. v5look's warm-light and matte-pad pass is merged, but the owner has not seen it yet. A flat grey sea on the horizon and a thin straight line across the junk field were reported and not rechecked since the water fix (docs/archive/QA_VERDANCE.md, 12 and 13).
- **Known glitches (v6qa, docs/archive/QA_VERDANCE.md "Known-glitch list"):** the loading-screen RID errors on a headless continue are not reproduced. A walk-in to a hub town still has single 50-100 ms build steps for about 2 s. The batched shader warm-up is not measured on real hardware.
- **Pacing (items 57, 58, 61, 63, 64, 75; v6pace, v8fix; release check O1-O3, O6, O7):** measured with the bot doing every far station's own chain (docs/BALANCE.md, "Verdance, the round planet"; knobs in docs/ADJUSTING.md). Pace 2.0 (was 1.45: base level 5 at 150K and the earlier first robot took the leave point down to 96 bot min; 1.9 measured below, 2.0 not measured). Bases 2-6 woken at 30, 43, 66, 85 and 117 bot minutes, Mk II 46, Mk III 90, the drive and the leave point at 118 with 21% of the hub regions clean (about 3.9 h for a person if people take twice the bot's time: **not verified**). First robot (Bot Bay after 1 clean hex, 450; Scoopie 250) at 15.3 / 8.7 / 15.4 bot min on three seeds (was 23; item 75 asked for about 12-13; the spread is the first hex's cash burst, see BALANCE.md); no card save over 15 min (longest 12.7); stations take 2-12 bot min; only six stations open the drive. Open: the leave point at pace 2.0 is not measured (117.5 at 1.9); other planets keep their old prices.
- **Autoplay:** the bot follows the card now (it saves for a priced step and sees only the card's goal). Its stuck escapes are fixed (1 in 160 minutes, v5play).
- **Bale clipping** into Lumi's body (item 22) has not been reproduced.
- **Translations** are machine drafts. No native speaker has reviewed them. In-world shop signs (PAWN, SHOE REPAIR, OLD TOWN) stay English in every language.
- **Map:** the survey's hex counts are a snapshot (they update on Re-survey), while its planet % is live.
- **Flat world:** removed (v6flat, docs/archive/FLAT_REMOVAL.md): no flat mode, no `--flat`, no phase A prototype scenes. Old flat saves are copied into the round tree once at startup and migrate on load. The leftovers kept on purpose are listed at the end of docs/archive/FLAT_REMOVAL.md.
- **Other planets** on the globe (Ochre, Rime, Anvil, Tidewell) are out of focus: Haul Bugs find no path there, and the Ochre finale camera is blocked.
- **Polish (item 56):** the v5 wave was still running when this was written (v5play: bugs from play-testing; v5look: light, sky, hinterland; v5load: loader, perf, saves). Add their results here.

## Update: yard machines and hub landmarks on the art kit (wt/v6yard, Nov 11)
- **Picture signs.** Every yard machine carries a round sign with one pictogram and no words
  (spanner, arrow into a bin, pressed cube, belt, sprout, mast with waves, robot head), so a small
  child can tell what it does. Look and size: `data/machine_art.json`.
- **Auto-baler and belt drive rebuilt** as kit models (`systems/camp/machine_art.gd`): the baler
  is a press head over a cube-sized chamber with a wide yellow hopper and a roller ramp; the belt
  drive has a fat finned motor with a belt guard. Far fewer draw calls than before.
- **Six hub landmarks rebuilt** (`planet/sites/hub_landmarks.gd`, `data/landmarks.json`): water
  tower, windpump with a seed vault, gantry crane lifting hull plates, signal mast, big wheel with
  gondolas, tall stack with fuel tanks. They follow the hub's level: broken and dark while the hub
  sleeps, lit and turning once it wakes, restored from level 3. Each has the same wake console.
- **Signal tower** legs and braces are chunkier. **Pod:** a repair cart, work lamp and cones stand by it
  while it is being mended. **Trash bin, workbench, composter, fabricator:** sign added, shape kept.
- Numbers: `tools/machine_stats.tscn`; budgets in docs/PERFORMANCE.md; knobs in docs/ADJUSTING.md.
- **Second batch:** the recycler is a kit model with its own sign (cube to nut); the four extra hubs
  have kit landmarks too: a tower crane whose jib turns (Crane Court's own kind `tower_crane`), the
  last bus at its stop, a lighthouse. All ten Verdance hubs' landmarks stand on clear ground.
- Open: no game render of any of this yet (the render queue never got its 7 GB). Shapes and paint were
  checked with an offline flat-shaded preview only. Other planets' biomes still use the old thin landmarks.

## Milestones (history, from the flat-world era)
- [x] M0 Setup, M1 Slice (city district, Aurora/Patch, baling, tutorial, lens view)
- [x] M2 Planet layer: 40k-hex planet, hand-held survey hologram (M), districts per base, rocket travel. Seamless sphere walking deferred (see DECISIONS).
- [x] M3 Robots: Scoopie, Haul Bug, Seedling, Drip, Skimmer, Multibot; Mk I-IV tiers with visual upgrades; crews with caps; Command mode (B) to paint zones and give orders; build/upgrade from Command.
- [x] M4 Story: intro landing cinematic, WREN, memory shards, first-seed cinematic, Ledger arc (acts 1-4, dump drones, jammers, relay), 17 easter eggs.
- [x] M5 Grow + sustain: planting, watering robots, refill tanks, hex levels Clean > Planted > Growing > Sustained > Thriving, compost press (seeds), wildlife.
- [x] M6 Water: lakes, skimmer robots, clarity (research), clean-lake refills.
- [x] M7 Automation + progression: conveyor feeder, auto-baler, recycler, research tree (30 nodes, Data currency), goals chain (50), base levels, rockets tab.
- [x] M8 Content/meta: Codex, 54 achievements, stats, cosmetics (6 unlockable Lumi designs with add-ons and slight buffs).
- [~] M9 Balance: mid-game autoplay bot (robots, research, Command zones, garden, base levels) and a 2-hour pass: first robot ~6 min, planting ~20, Sustained ~23, base 3 ~38, base 5 ~75 (district done); see docs/BALANCE.md. Re-run after merging Laser Reach / Multi-Lock.
- [~] M10 Polish: title screen, settings, music score, QA pass (40 fixes in flight); Windows/Linux/macOS builds from CI.
- [x] M11 Post-game: Verdance Bloom milestones, Cradle finale (the true ending, then end credits), endless Seed Ark waves, Cradle Mode (new worlds, Starseeds, Heirlooms, world modifiers, Ark Bridge), Garden Mode decorating. Whole game playable New Game -> Cradle -> Seed Ark -> new worlds; see docs/archive/WALKTHROUGH.md.

## Next steps (history, written before the round world became the game)
0. Owner-side Steam/Apple setup: see docs/steam/README.md (app id, depots, signing). Website: enable Pages, fill website/config.js.
0b. Visual QA: see docs/archive/VISUAL_QA.md (render checklist with dev-hook commands and status); its "todo" rows are the next sweep.
1. Play-test feedback from the owner (docs/PLAYTEST.md); fix what they hit first.
2. macOS: universal build works (ETC2/ASTC import enabled). For Steam: sign and notarize with the owner's Apple Developer account.
3. Longer balance: run `--autoplay --time-scale=8 --quit-after=600` and check goals keep a next step within 1-3 minutes past the first hour.
4. More districts content: 41 eggs now; more biome props (nets, satellites) if Poly Haven gets them; per-biome plants/wildlife.
5. Post-game (M11): done (wt/late). Next: per-world story threads with WREN, wildlife using the decor hook, tune Starseed income and Bloom thresholds after play-testing.

## Update: shared art kit (wt/kit, Nov 8) [kit]
- `art/kit/**`: materials (KitMat), bevelled geometry and Builder (KitMesh), props (KitProps), 7 state-aware buildings (KitBuilding: module_small/medium/large, tower, hangar, tank_farm, machine_housing) with `set_state` and `set_powered`, ground patches that replace flat slabs, a decal atlas, and a chunky wind turbine. API and art rules are in docs/ART_KIT.md.
- Paint and trims are colour-per-vertex, so a building is about 9 draw calls. Buildings get auto LODs. Everything is cached.
- Lineup render: `tools/kit_lineup.sh screenshots/kit/lineup`, or `--kit-lineup`. Tests: tests/test_art_kit.gd.
- Next: yard, anvil, ochre, seas and orbD adopt the kit. The kit can add more building kinds on request.

## Update: Tidewell + Rime hub sites at the art bar, on the kit (wt/p_seas, Nov 8)
- Tidewell (`planet/planets/tidewell/tide_props.gd`, used by `sites.gd` and the district env): new ore
  barge (lofted hull with boot-top, hoppers with slid lids, lattice conveyor boom, funnelled wheelhouse,
  windlass and chain, lost container), jack-up dredge rig (K-braced lattice legs through jack houses,
  panel-wall hull, stacked quarters, helideck, derrick, crane, bucket ladder, pipe racks, lifeboat, stair
  tower to a boat landing) and the hub raft (three plank platforms on pontoons with gangways, a slipway,
  shacks, crane, fuel tank, clutter). All parts are KitMesh.Builder keys on the Tidewell palette
  (white / sky, with yellow / orange / red utility parts); state follows restoration through
  KitMat (broken / repaired / restored); lamps light only when restored.
- Colliders: hulls, legs, cabins, tanks, booms and containers are PROP static bodies (skimmers, robots and
  Lumi stop at them; before, they drove through); raft decks and the slipway are WORLD.
- Rime: new `planet/planets/rime/rime_site.gd` (`RimeSite.place(id, root, stage, restore, opts)`, the
  TideSite API shape): hub_camp, derrick, borehole, hot_springs on local ice patches (drifts, ridges,
  cracks, a plated pad with kerbs; walkable trimesh) with kit cabins on skids, a greenhouse dome, tanks,
  comms mast, snowcat. Preview: `res://planet/planets/rime/site_preview.tscn -- --site=hub_camp
  [--site-stage=1 --site-restore=1 --time=0.9 (night)]`. `rime_ice.gdshader` gained `moss_centre`/`moss_off`.
- Tests: `tests/test_p_seas_sites.gd`. Renders: screenshots/p_seas/.
- Follow-up: reef coral, hub_stilts, buoy_field and the flat env's drowned towers and lighthouses are on
  the kit too (TideProps.drowned_tower / lighthouse; preview `--site-props`). Left: the flat env's base
  moorings, floating gardens and future platforms still use older parts.

## Update: loading screen keeps moving, Rime night glint (claude/greenfall-leftovers, Nov 8)
- **District build across frames.** Behind the loading screen `scenes/slice.gd` builds as a coroutine: the
  heavy first half (field generation, FieldView ground/mounds/junk/landmarks, litter, far junk, CityView,
  StreetDressing, sound synthesis) yields to the Loader whenever its slice is used up
  (`systems/build_budget.gd`: `if BuildBudget.due(): await BuildBudget.pause()`; slice 45 ms, grows to 2x
  the cost of a loading-screen frame on slow renderers). The bar shows the real build progress, Lumi keeps
  moving. The scene stays `PROCESS_MODE_DISABLED` and the root viewport's 3D off until it is whole; it joins
  the `persist` group last. Without a budget (tests, tools, save round trip) nothing yields: same code path.
- Off the main thread: the ground's 1200x1200 layout bake (`CityLayout.bake_start`) and the litter carpet's
  placement (`LitterView.start/finish`, now straight into MultiMesh buffers) run on WorkerThreadPool tasks
  (read-only on field and layout; waited on at quit, `BuildBudget.finish_pending`). Model files load on
  loader threads (`BuildBudget.fetch`, `AssetLib.fetch_model`); models the build would load blocking are in
  `data/preload_models.json` (regenerate: `--record-preload`, ids merge across districts).
- The second half (board, hub, Lumi, HUD, story and systems) still runs in one go on purpose: its deferred
  calls hook into systems made later in the same `_ready` (e.g. `LumiLevel._hook_late` -> goals/events), so
  yielding there would change behaviour. `Settings.apply_render_quality` waits for the end of the build (its
  shadow-filter settings recompile every pipeline: a 9 s frozen frame on software Vulkan).
- Same game: field, far junk, eggs and piece transforms identical to before (diffed); tests 637/637, save
  round trip PASS, autoplay without SCRIPT ERROR.
- Measured (`--load-report` prints steps and slow slices; the Loader prints `longest frame`):
  headless New Game, Old Town: ready 21.7 s -> 14.5 s, longest frame 19.5 s -> 0.7-0.86 s.
  GL compat under xvfb: ready 35.4 s -> 30.6 s (shot run), 46-54 s -> 46 s; longest frame 23-28 s -> 4.1-4.4 s,
  now in the shader warm-up, not the build. Renders: screenshots/leftovers/loading_before|after.png.
- Not yet under 100 ms: the one-go second half (~0.5 s headless here: first_seed, outposts, eggs,
  Nursery garden, fauna each 40-110 ms) and single far-junk LOD meshes / city blocks (up to ~0.2 s). Next:
  move those systems' mesh/material building into static caches warmed in the sliced half; spread
  ShaderWarmup over frames (one warm-up frame compiles every pipeline at once).
- **Rime night glint** (`rime_ice.gdshader`): at night bare ice gets a roughness floor (0.3, more where the
  view grazes) and its specular is clamped, so giantshine spreads into a soft sheen instead of a hard white
  hotspot on the flats around the borehole headframe; by day it is unchanged except slight grazing
  roughening. Renders: screenshots/leftovers/rime_night_before|after.png
  (`--planet-env=rime --time=0.0 --rime-nohud --spawn-pos=-45,-80 --spawn-yaw=0.48 --rime-cam=14,-0.18,0.48`).

## Update: movement on a sphere (wt/smove, Nov 8)
- Done: `planet/sphere/` holds standalone movement for round planets. These pieces are adopted by the orbit prototype.
  - SphereMotor: hover spring, radial gravity, jump, hover-boost, slopes, parallel-transported frames.
  - SphereWalker: Lumi.
  - SphereCam: follow and command views, spring arm, level horizon.
  - SphereBot, SphereSteer and SphereSwarm: great-circle travel and avoidance.
  - SphereCrewSim: far bots as records.
  - SpherePath: A* on GeoSphere.
  - SpherePlace: normal-aligned placement and the curved tractor scoop.
  - SphereSurface: the plug-in for terrain height and hex lookup.
- Demo: `--sphere-walk[=boost|play]`, with `--sphere-start=pole`, `--sphere-view=command` and `--sphere-scene=horizon`. Tests: `tests/test_sphere_move.gd`.
- True-scale boost lap at R 1840 m: back within 0.46 m after 11.56 km.
- Next (waits for rollout approval): Patch.gd uses SphereMotor behind a flag.
## Update: Bots tab list + one Locker for all looks (wt/ui7, Nov 8)
- Done: the Bots tab uses the list + detail pattern (`ui/bench_bots.gd`): Build (one row per robot type), Tiers (next Mk), Fleet (fleet upgrades: cheapest few + two locked), and a hidden Fabricator category for orbC (`BenchBots.set_fabricator(func(world) -> Array)`, rows in the ListDetail format, cat "fabricator").
- Done: all cosmetics live at the Locker (yard build), in four sections: Lumi, Glim (CosmeticTargets), Bots and Rocket. Bots: one design per robot TYPE (`systems/robot_design.gd`: Builder parts, paint = fleet liveries, glow colour); every robot of the type wears it, including new and Fabricator-built ones (Fleet.spawn) and restored ones (the design wins on load). Rocket: ship paint (6), trim (3) and engine glow (4) from `data/ship_style.json` (`systems/ship_style.gd`), read by ShipModel's materials; tiers keep their shapes; tier-locked looks stay hidden. The Glim panel now points to the Locker. Tests: `tests/test_ui6.gd`; the save round trip covers robot designs and ship looks.
- Done: workbench and Locker restyle (owner: "more futuristic and roboty, not full screen, a bit see-through"). `ui/holo_frame.gd`: floating glass modules (header, tab strip, list, detail, each its own panel at 74% opacity with 12 px gaps), ~80% of the screen and centred slightly low, a light vignette instead of the dim, and the HUD layers under it hidden while open. The look: chamfered corners (also every BenchKit.holo box), thin cyan edges, corner brackets, tick marks, faint scanlines, status LEDs, a mono "LM-1 // WORKBENCH" header and mono numbers/labels; it opens with a hologram unfold plus one scan sweep and closes with a fold. ListDetail/LockerPanel/BotEditor/ShipEditor take `modules = true`. No background blur (skipped on Compatibility). Pad audit passes at 1280x720, 1280x800 and 1920x1080, 100% and 125%.

## Update: simpler workbench (wt/ui2, Nov 7)
Owner playtest #1: "SIMPLIFY GAME". The workbench is seven tabs (Lumi, Bots, Hub, Research, Rockets, Requests, Locker) with bigger text, one card style (`ui/bench_kit.gd`: card, title/body sizes, big button, cost row with the currency icons, spot pips) and every cost in Parts and/or cubes.
- Done: robot part items are gone from the player-facing flow. `systems/robot_parts.gd`: a dug-up / spotted / rewarded robot part pays Parts at its rarity's value (Rusty 10 ... Legendary 450, `data/parts.json`); `GameState.parts` stays an empty legacy array that `RobotParts.fold_items()` folds into Parts every fleet tick. Save v4 (`SaveManager.migrate_v4`, after pace's v3) converts held items at the same values. Robot builds cost cubes + Parts (`data/robots.json` "parts", x1.2 per robot owned), Mk tiers cubes + `Fleet.TIER_PARTS` (200 / 700 / 2000); no recipes, no Control Cores, no rarity bonus.
- Done: no Trade tab (Haggle's trade, scrap, swap, buy are removed; `ui/trade_panel.gd` deleted). Haggle's rotating builder stall is gone: shop parts are always listed in the Locker.
- Done: Bots tab = one RobotCard per type like the Lumi cards: role icon, name, tier, one line, crew spots (filled / free pips) and Mk steps, big Build and Upgrade buttons with their cost under them; locked types show "Unlock with research: X" + a button to Research. The Multibot allocation board only shows once there are multibots.
- Done: Hub tab = one big card for the next level (name, what it is, "What you get" list from `HubPanel.level_gains`, cost row, big Upgrade button, level pips); scrubbers, bale stations, telescope and jammer sit in a column beside it.
- Done: Requests = short list: each request one line (text, n / N, reward, Claim), the live event on top, and one line for the next reward-track unlock. Requests start on their own and never expire (`Contracts.auto_accept`; the old Accept / Pass flow stays behind the flag). Tab gate API for "onboard": `UpgradesScreen.set_tab_gate("contracts", func() -> bool, hint)`.
- Done: Locker (`ui/locker_panel.gd`) replaces Cosmetics + Builder; opens at hub level 3 (`LockerPanel.HUB_LEVEL`, shows how to open it before that). Left: who you edit (Lumi, then every robot) and the fleet paint (liveries from Requests). Right: the editor. Lumi's editor is pluggable: `LockerPanel.add_editor("lumi", factory_or_control)`; without one it embeds `res://ui/lumi_builder.gd` when present (wt/style's LumiBuilder, embedded mode) or the design picker. Robots use BuilderPanel in `locker_mode`. Builder parts are pure cosmetics: owning one unlocks it for every robot, unlocking costs Parts (+ cubes), the Settler set keeps its small perk, personalities are flavour.
- Done: Research tab text sizes up (cards 210 x 86, 17 / 14 px; details 22 / 16 px).
- Done: new currency glyphs in `ui/hud_icons.gd` (faceted cube with shaded facets and a thin glow, eight-tooth gear with a hex bolt hole, a seed with a sprout); used by the HUD, workbench header, cost rows and the Lumi cards. Sheet: `xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/ui2_icon_sheet.tscn`.
- Done (playtest 2): holographic look for the workbench, pause menu and settings (`BenchKit.holo`: dark glass, thin cyan frame, soft glow; green glow = affordable, dim with "need N" in red = not). Tabs stay hidden until they open (`data/workbench.json`, any-of conditions on lifetime cubes / stats / hub level / flags; opened tabs stay; `UpgradesScreen.set_tab_gate` overrides for onboard). Lumi cards: no idle wobble, hairline bar, Buy / Max. Fleet upgrades sit on each robot card as one-line spots. Settings open on Basics (master, music, quality, fullscreen, sensitivity, language) with "More settings" revealing the full tabs. Pause: Resume, Codex, Photo mode, (Garden / Ark), Keepsakes (Codex Collection), Settings, Quit (saves, then the title; autosave every 60 s and on quit).
- Dev: `--bench-all` shows every workbench tab; `--locker` opens the Locker early; old tab ids `--tab=cosmetics|builder|trade` map to locker / bots. Tests: `tests/test_ui2.gd` (+ updated builder / events / fleet tests).

## Update: whole-game curve and return trips (wt/pace2, Nov 8)
- Garden takes off at 106 min bot (was 163): the bot no longer hoards 1.5x the next base before researching, and researches what an on-screen goal needs; base 3 costs 9000 cubes.
- Leave early, come back: drives open from partial progress (Mk V 60k cubes at Verdance 50% or a level 3 base; Mk VI at another planet 50%); the system map opens before the Cradle answers (`Homeward.system_open()`). Tech from later planets (Deep Drill, Tide Pump, Cryo Beacon, Heat Core; data/homeward.json `tech`, `needs_tech`, research `requires_tech`) caps each planet's restoration until found: Verdance stops at 68%, its frontiers say "Needs Deep Drill: found on Ochre". The campaign bot leaves at the cap or a plateau and returns with new tech.
- Fixed invisible walls in the bare Old Town yard (hidden lean-to posts kept their colliders).
- Open: measure Verdance's Mk V launch and the later planets in staged runs (16x runs at ~2x real time here); tune each planet to 3-4 h human and the whole game to ~20 h; per-hex markers for gated areas inside a district (today the gate is per frontier district and research).

## Update: slow start (wt/pace, Nov 8)
- Owner playtest #2 pacing: Lumi starts with a 12 chest, 3 pieces/s, small junk only and no bale press. New early upgrades: Baler (100), Lift Strength (50 / 500: medium, then large junk), Scoop Size (pieces per pulse), Signal Finder (violet-beam part signals). Before the Baler the chest is emptied loose at the trash bin (camp's TrashBin.deposit) or the scale.
- Helpers (Salvage Logic research) and automation (Conveyor, Auto-Baler, Recycler, Auto Compactor, Magnet Arm) wait for base level 2: first robot ~36 min, stations ~45+ min. Magnet Arm pulls a few loose, liftable pieces at a time.
- No spontaneous reward crates (Supply Drop event and Ledger seed drops off). Events/requests that need an unlock are flag-gated (Pace.sync_flags).
- Old saves (v<3) are granted Baler, Lift 2 and the chest/scoop levels to match. Numbers and before/after table: docs/BALANCE.md "Slow start".
- Open: re-measure after world2 (HexField.piece_size, no large items in the start ring) and camp (trash bin, bench repair) merge; onboarding objective "sell 3 bales" now needs the Baler first; whole-campaign autoplay not re-run (too long), late stages use dev jumps that grant the early unlocks.
## Update: Blink, the camera bot (wt/camp3)
- Done: photo mode is unlocked by a one-time Build-tab build, Blink (`systems/camp/camera_bot.gd`, data/camp.json builds.camera_bot, data/builds.json): a small floating camera drone in the helper palette (pearl shell, coral band, a big dark lens face with an amber iris). Listed only from hub level 2 or after 25 min of play; 400 cubes + 80 parts; game-wide (GameState.flags.yard_global). He hovers by his spot in the yard and watches Lumi; in photo mode he floats beside Lumi as the photographer and his iris flashes on each capture.
- Before him: PhotoMode.block_reason() is "locked" (the hotkey does nothing), the pause-menu button and the key hint are hidden. Old saves that used photo mode (photo_mode_opens, animal photos, photos taken, shots on disk) get him built (CameraBot.migrate). Tests: `tests/test_camera_bot.gd`, round trip camp3_* and camera_bot.

## Update: everything is a Hub build (wt/camp2)
- Done: a fresh base shows only the pod, the broken workbench and the trash bin (`Camp.standing()`; round trip `camp2_fresh_yard`). Every other yard structure is bought at the workbench and appears with the MachineReveal: lean-to, generator, yard lamps (street lamp + the fence pole lamps, street_dressing "Lamps" layer), compost press (after the first sprout; inactive until built), CD player, robot nursery, conveyor / auto-baler / recycler (after their research), telescope, signal tower (hidden, no collision, until tier 1), museum (at its site, no plot sign), signal jammers, air scrubbers.
- Done: one source, `data/builds.json` ({id, kind one_time|tiered, first_build_one_time}) read through `systems/camp/hub_builds.gd` (HubBuilds.available(world, kind), entry, build, built_names, kind_now). ui3's Build tab lists one_time (they drop off once built, a "Built:" line names them); its Upgrades tab lists the next tier of tiered things (trash bin levels, tower tiers 2+, scrubbers, jammers 2+).
- Done: old saves keep what stood (`Camp.migrate2`: lean-to, generator and lamps where they showed, compost press after the first sprout). The tower objective points at the workbench until tier 1. Autoplay builds the compost press once offered. Tests: `tests/test_hub_builds.gd`, round trip camp2_* checks.

## Update: the landing yard (wt/camp, owner playtest #2)
- Done: a fresh base is bare: the escape pod (intro2's crash site), a BROKEN workbench and the trash bin. Old Town's lean-to, generator, street lamp and the yard's poles, crates and festoons (street_dressing "Yard" layer) arrive with hub level 2; the compost press shows once something has grown (with a reveal).
- Done: the workbench starts tilted on a buckled leg, tools in the dirt, sparking. The first E plays a ~2.6 s repair (Lumi turns, welds it with the claw beam, it rights itself); after that E opens it. `systems/camp/camp.gd`, state `GameState.world.camp.bench` (old saves: repaired).
- Done: **TrashBin** (`automation/trash_bin.gd`, `data/trash_bin.json`): 5 levels (Dented Bin, Scrap Skip, Weigh Skip, Compactor, Shredder), each its own body in `automation/depot.gd`; value_mult and feed_interval per level; upgraded with E beside the bin or in the Hub tab (`ui/yard_builds_panel.gd`). Static API for pace: level(), max_level(), level_def(), next_def(), next_cost(), block_reason(hub_level), upgrade(hub_level), value_mult(), feed_interval(), events.changed.
- Done: the radio and the robot nursery are Hub-tab yard builds (`systems/camp/yard_builds.gd`, `data/camp.json`): radio at hub level 2 for cubes, on its own crate by the right fence; nursery listed after the first sprout. Old saves keep theirs (migration in Camp.migrate). Retiring a robot needs the nursery built.
- Done: radio songs replace the score: picking a song cuts the mood piece at once (pads fade in 0.6 s, melody and stingers dropped), stingers are muted while a song plays, and "Back to mood music" fades the score in from silence (`audio/music_director.gd` `_cut`, `tests/test_radio_music.gd`).
- Done: the observatory Telescope stands at the back edge of the yard (-4.4, -6.2, door toward the yard); view fixes: one zoom range per view for wheel and stick (no snapping back), no stale selection ring.
- Done: yard interactables are >= 3 m apart (`data/camp.json` min_gap, `tests/test_camp.gd`, `--camp-report`) and every prompt names its object ("Workbench: upgrades", "Trash bin (Lv 1): upgrade ...", "Radio: ...", "Telescope: ...").
- Done: machines never sell invisibly: Belt Drive / Baler Hydraulics / Recycler Yield need their machine (`requires_station` in data/upgrades.json; hidden on the workbench until it stands), and every machine or yard build gets a reveal (`systems/camp/machine_reveal.gd`: light pillar, its name, a glowing trail from Lumi, chime). `tests/test_machines_appear.gd`.
- Dev: `--camp-broken`, `--camp-fixed`, `--camp-repair`, `--camp-built=radio+nursery`, `--camp-bin=N`, `--camp-buy=conveyor+auto_baler`, `--camp-report`.
- Open: the Keepsakes radio tab still plays songs before the radio is built; the yard builds have no build-from-the-yard placement (fixed spots).

## Update: Anvil planet environment (wt/p_anvil) [planet-anvil]
- Done: `planet/planets/anvil/` (`AnvilEnv` env.gd, `AnvilProps` anvil_props.gd, anvil.json, shaders anvil_terrain / anvil_core / anvil_coat). Entry points (the PlanetEnvs contract, `planet/planets/planet_envs.gd`): `AnvilEnv.dev_hub(planet)` (a wild land hub), `prepare_field(field)` (before `HexField.generate`: registers the `anvil_foundry` junk set into `Economy.biome_sets`, same types and counts), `dress_view(view)` (before `FieldView.setup`: dust ground layers, ripples, no default hills), `apply(world, field, kind)` (everything else; works alone minus the junk swap).
  - Look: rust-red Mars-like world; thin butterscotch sky with a bluish halo round two small, dim suns (binary star, companion disc as a billboard since PhysicalSkyMaterial draws only one; `suns()` reads `SolarSystem.suns_for("anvil")` when it exists, else `data/solar_system.json`, else fallback); twin tiny moons; iron-oxide dust plains, terraced mesas and buttes, a stepped canyon to the west; seven foundry stacks with casting halls, slag heaps, conveyor trusses, the depleted core shaft (open-pit benches down to a dimly glowing ember shaft, with a 105 m headframe); half-buried Ledger ore haulers; an ore-cart rail spur; dust devils and drifting red haze; rust-red acid-drainage lakes; rust/soot junk coat.
  - Restored: stages by base level (ruin 1, mid 2-3, up 2-5, high 3-5, future 4-5) plus `restore` = mean hex level / 5: lichen, then red-leaf groundcover, then green over the dust, mesas and pit benches; red-leaf and lichen plants (MultiMesh) round the field; domed greenhouses with tube links; wind turbines; stacks become vertical gardens with thin warm-white light rings; hauler beds become planters; the core rekindles warm gold; the sky clears to a pale terraformed blue; seed motes replace the haze.
  - Registry: `data/planets.json` (`anvil`: sky, fog, sun, ambient, palette, junk tint, music mood `anvil_foundry`, restored sky targets).
  - Dev: `--planet-env=anvil` (through the shared `[planet-rime]` PlanetEnvs hooks in `scenes/slice.gd`), `--planet-view=x,y,z,lx,ly,lz[,fov]` (free camera), `--planet-cam=dist,pitch,yaw[,fov]`, `--planet-nohud`, `--anvil-restore=X`; combine with `--future=N`. Test: `tests/test_planet_anvil.gd`.
  - Owner passes applied: little haze (fog x0.35, aerial 0.15), vivid red/black contrast (sat 1.15, contrast 1.18, darker palette), ember-cracked slag, a night ambient floor (`night` in planets.json), both suns drawn; nothing reads as plain CG blocks (dented, leaning stack shells with stiffener ribs and repair plates, beveled plates and beams, eroded pit benches, jittered mesa strata, lumpy slag).
  - Paused (owner, Nov 8): flat-world terrain (`AnvilEnv.height`, `_build_terrain`, the pit bench mesh and far props laid out by polar coordinates) waits for the walkable-sphere design and will be rebuilt there.
- Moves to the globe as-is: `anvil_terrain.gdshader` (palette-recoloured dust, strata + varnish cliffs, lichen -> red-leaf -> green restore ramp, `slag` and `ember` modes; world-space, so it needs only a local "up" for slope on a sphere), `anvil_core.gdshader` (shaft wall ember glow), `anvil_coat.gdshader` (rust/soot junk coat), the `palette`/`sky`/`fog`/`sun`/`night`/`restored` values in data/planets.json, `AnvilEnv.sky_grade(r)` and `suns()` + `_sun_disc()` (two sun billboards), the `anvil_foundry` junk set (anvil.json), and the prop builders in `AnvilProps` (`noisy_cyl`, `_stack`, `_hauler`, `_truss`, `_dome`, turbines, `slag_mesh`, ore carts), which take a base Transform/position and only need a local up.
- Restoration rules to keep on a sphere: by base level, ruin (1) shows fallen stacks and gantry spans; up (2-5) turbines; high (3-5) first domes and planted hauler beds; future (4-5) vertical-garden shells and 0.14 m warm-white light rings on stacks, pit rim and shaft rings, hall eave lines, dome clusters with tubes. By `restore` (mean hex level / 5): terrain lichen from 0, red-leaf from 0.15, green from 0.4; plant MultiMesh fill 0.08-0.85; sky grade lerps to the `restored` targets with Rayleigh 1.4 -> 2.6 (the air thickens); core glow ember -> warm gold; dust devils stop past 0.35-0.8; haze off past 0.85; seed motes from 0.45 at base level 3+.
- Lookbook: `--planet-env=anvil --anvil-lookbook [--future=5]` stages the props in front of Lumi.
- Kit rebuild (Nov 9) [planet-anvil]: the sites are built from the art kit (`planet/planets/anvil/anvil_kit.gd` `AnvilKit`: flanged and bolted stacks with galleries, ladders, risers and decals; lattice conveyor truss; furnace with bustle main and tuyeres; ladle crane; pots; I-beams; Ledger hauler; ore carts and track) plus `KitBuilding` hangar / module / machine house / tank farm / dome / greenhouse, kit ground patches as aprons, kit clutter and lamp posts, and kit turbines (`KitProps.wind_turbine` + `turbine_rotor`), also in the wild world. Stage maps to kit state (1 broken, 2-3 repaired, 4-5 restored; powered from 2). Restored ground: meadow grass and flower clumps (Meadow meshes, `anvil_grass.gdshader`), red-leaf and lichen zones, gravel paths; each site ringed by low slag ridges and junk. The shared `BinarySun` draws both suns (Anvil sizes via `setup("anvil")`). Light preview without the game world: `res://planet/planets/anvil/site_preview.tscn -- --anvil-site=id,stage,restoration --planet-view=... --time=...`.
- Site prefabs (owner, Nov 8: hubs and landmarks survive the move to round planets): `planet/planets/anvil/anvil_sites.gd` `AnvilSites.build(site_root, site_id, stage 1..5, restoration 0..1)`, compact local scenes on a locally flat patch at the root's origin (local +Y up, own noisy-edged ground disc dipping under at the rim, no far terrain, no world-origin assumptions), listed in data/planets.json `anvil.sites`: `foundry_yard` (hub base; keeps a 12 m clear core for the hub's own objects), `foundry_tower` (the Ledger's 130 m stack on buttresses), `lava_forge` (running furnace, molten channel and pool: `anvil_lava.gdshader`, Voronoi crust plates on a glowing melt, `heat` cools to a dark glassy crust with one contained warm seam), `ruined_smelter` (collapsed hall frame, tipped pots, toppled stack; restored as a planted pergola). Ruined sites are fully trashed (junk MultiMeshes with the rust/soot coat, scrap mounds); restoration clears trash, greens the ground, plants red-leaf/lichen, and stage 3+/4+ add domes, turbines (`AnvilRotor`), vertical gardens and thin warm-white light lines. The kit (`AnvilEnv.kit()`) gives sites the palette materials without a world. Dev: `--planet-env=anvil --anvil-site=id[,stage[,restoration]]` (hides the flat district; add `--anvil-restore=1` for the restored sky). Tested in `tests/test_planet_anvil.gd`.
- Next: home wires `prepare_field` / `dress_view` / `apply` into Cradle Mode rust worlds; worlds2 can read planets.json for the title profile.
## Update: Homeward, the Verdance system campaign (wt/home)
- The game now ends when the whole system is restored. Five fixed planets (Verdance, Ochre, Tidewell,
  Rime, Anvil; data/homeward.json, systems/homeward.gd) are profile worlds with fixed seeds, types,
  modifiers, a relic each and Ledger lore (arrival memo, half-way intercept, restored note). Cradle
  Returns now plays "The Cradle Answers" (story/cradle_answers.gd) instead of the ending.
- Rocket drive Mk V Orbital / VI Interplanetary / VII Homeward (cubes + parts, kept in the profile),
  per-planet charts (previous planet at 50%), the solar map (ui/system_map.gd: 3D orrery, two suns,
  zoom in to a planet and on into the survey globe), planet flights through the rocket's own sequence.
- Ending: Mk VII at Cradle Returns (launch complex), the last seed, launch home, Homecoming
  (story/homecoming.gd) -> the ark finale -> credits; random Cradle Mode worlds are now post-game.
- Binary star (data/solar_system.json, SolarSystem.suns_for, planet/binary_sun.gd): every sky shows
  Hearth and Ember. Heirlooms come from planet picks (one per restored planet).
- Next: planet-specific goal chains (a new planet replays the Verdance chain from the start, including
  frontier goals); land at a chosen district on another planet (its PlanetData isn't generated until
  visited); pace the four planets end to end with the bot without --home-ff; a Lumi design for the
  ending; worlds2's world picker should honour `Homeward` planets (records with "planet").
## Update: planet globes (wt/globes, Nov 7)
- Done: `ui/planet_globe.gd` (`PlanetGlobe.new()`, `.setup(id, restoration)`, `.set_restoration(f)`), a Node3D for any 3D view, with procedural shaders `art/shaders/planet_{verdance,ochre,tidewell,rime,anvil}.gdshader` (+ `planet_lib.gdshaderinc`, `planet_clouds`, `planet_atmo`, `planet_ring`, `planet_motes`, `planet_shard`): real relief normals from analytic-derivative FBM, night side, soft terminator, atmosphere rim, clouds/storm spirals, binary-sun lighting (both suns, companion warm), restoration blends, MultiMesh rings (Ochre dust ring, Rime ice-spike ring, Anvil fire ring), LOD by screen size. See docs/DECISIONS.md "Planet globes".
- Done: the telescope orrery uses it (`[globes]` in ui/telescope_view.gd; globes lit from the orrery's sun nodes).
- Dev: `res://tools/globe_shots.tscn` renders the close-ups, the lineup and Verdance 0/100% (`--globe-only=ID|lineup|verdance_rest`); `-- --globe-check` is the headless check. Tests: tests/test_planet_globe.gd.
- Next: "home" swaps `ui/system_map.gd`'s spheres for `PlanetGlobe` (instructions in DECISIONS); optionally `story/space_stage.gd`'s cinematic planet.
## Update: world and physics fixes from playtest #1 (wt/world2, Nov 7)
- Done: **no yard fence** (ruined, patched or futuristic; the pole sleeves stay); lot fences elsewhere are broken runs with gaps.
- Done: **every solid prop collides** (`PhysLayers.PROP`, `planet/prop_colliders.gd`, shared box/cylinder shapes): street lamps (slim posts), hydrants, utility boxes, payphones, billboard legs (its shape was never added), shop crates/barrels, yard corner kits (tarps, drums, work light), light poles, name/holo sign posts, planters, ruin junk, outposts (ruin and fixed), eggs (off while hidden), composter, greenhouse frame, landing pod, depot dial post, recycler motor, hub walls/office/masts, launch tower, future-layer posts, frontier ruins and pad pylons (column boxes from their merged geometry). Junk inside a prop is nudged out at load. `tools/collider_audit.gd` (`godot --headless --path . res://tools/collider_audit.tscn -- --fresh [--future=5 --stations=all --scope | --hub=N | --frontier=ID]`) reports 0 for all of those; `tests/test_collider_audit.gd`.
- Done: **bales**: collider matches the drawn bale, CCD, lifted out of the ground after a spawn/put-down, put down short of walls (not onto roofs), rest on junk mounds (`PhysLayers.MOUND`, `planet/mound_colliders.gd`) and settle as the mound shrinks; opaque junk look (cube.gdshader). `tests/test_bale_rest.gd`; `--bale-shot[=mound]` stages a close-up.
- Done: **junk covers the district** (gen 2, new games): see DECISIONS "Junk gen 2" and BALANCE "World2". Radius-4 Old Town field, far static junk past it (`planet/far_junk.gd`). `tests/test_junk_coverage.gd` checks coverage at generation.
- Done (playtest #2): heaps solid for Lumi/robots and shrink as cleared; hub/blocked ground reads dirty until its owners are clean; `HexField.piece_size` size classes (for the "pace" helper's big-item upgrade), no large items in ring 1; bale carried above Lumi; chunkier strapped bale mesh.
- Next: if a frontier should feel bigger again, raise its radius to 5 (perf: ~+60% pieces); far junk could fade into the frontier terrain too.
## Update: Character Builder (wt/style, Nov 7)
- Done: `systems/lumi_style.gd` + `data/style_parts.json`: Lumi's look is a dict of slots (paint, trim, accent, side modules, wear, pattern, eye shape + colour, light strips, head piece, chest icon, shoulders, held item, companion, hover glow, pickup laser, bonus). The six designs are presets read from `PatchModel.VARIANTS`; a custom look takes any unlocked design's bonus (`flags.patch_skin`), "Looks only" unchanged.
- Done: applicator via two tagged hooks in `PatchModel._build` (`LumiStyle.variant_for` / `after_build`) and `player/lumi_style_rig.gd`: eye shapes round / visor bar / hearts as a next_pass (`art/shaders/lumi_eyes.gdshader`), heart chest icon, procedural antenna, halo, med kit, watering can, firefly, tiny drone (replaced by library meshes once the hero models them; names in DECISIONS). Laser colour feeds `PickupFx`; photo mode, title screen, cinematics, telescope/Ark views use the worn look.
- Done: `ui/lumi_builder.gd` (`LumiBuilder`, a self-contained Control the Locker can host; `LumiBuilder.open()` overlays it): slot list, big turntable with zoom and a demo laser (`ui/lumi_preview.gd`), curated swatches + advanced HSV (80 parts), locked parts with how to unlock, randomize, reset to preset, 5 saved looks. Opened from Cosmetics ("Character Builder") or `--lumi-builder`.
- Done: unlocks over the whole game (Lumi Level, hub level, designs, Collection finds, Requests, achievements, a few parts/seeds buys). Saved in flags (`lumi_style`, `lumi_looks`, `style_bought`); round trip covers them. Tests: `tests/test_lumi_style.gd`. Dev: `--lumi-random=SEED`, `--lumi-set=slot:value,..`, `--lumi-look=N`, `--lumi-parts-all`, `--lumi-builder`; lineup `scenes/style_lineup.tscn`.
- Next: the hero helper models `acc_antenna`, `acc_halo`, `acc_icon_heart`, `acc_medkit`, `acc_watering_can`, `acc_firefly`, `acc_drone` and a `side` material; ui2 hosts `LumiBuilder` in the Locker.

## Update: three currencies (wt/money, Nov 7)
- Done: exactly three currencies, Cubes / Parts / Seeds, from one source of truth (`data/currencies.json`, `core/currencies.gd`). Retired ids (bolts, sheet metal, plastic, glass, Data, compost, tokens, trinkets, Settler Fragments; Starseeds in the profile) are a legacy alias layer in `GameState.add_currency/get_currency/spend/can_afford` (fixed rates, one debug warning per id); `Currencies.fold()` for cost dicts, `GameState.can_afford_all/spend_all/add_all`. Every caller and data file uses the new ids (test_money checks the data files).
- Done: save v2 (`SaveManager.migrate_v2`): old balances fold at the same rates; compost goes into the compost press hopper; Settler Fragments become Parts. Round trip has an old-save case.
- Done: Parts from scooped metal/plastic/glass junk, the recycler (parts_per_bale + stock), Haggle's scrap bin, requests and Lumi levels; they pay for base levels, stations, outposts, rockets, robot tiers and the Builder. Research costs cubes (x10) plus real time; the old Data sources pay those cubes as field notes; Thriving wildlife is a small cube trickle. Compost press: organic junk and blooms go into its hopper, seeds come out.
- Done: Contracts + World Events = one Requests board (workbench Requests tab: the live world event, three requests paying cubes or parts, the reward track that replaced the token shop). Trinkets are Collection finds only (decor uses `needs_finds`). Heirlooms are milestone unlocks (`systems/heirloom_track.gd`).
- Done: HUD cluster shows Cubes, plus Parts/Seeds chips when they change; workbench header shows all three with the same glyphs (`ui/currency_icon.gd`); cost labels go through `Currencies.cost_text` / `L10nFmt.amount`.
- Done: the Ledger is rarer and quieter (one uplink line per act; coupons and quips as small notify entries, every 12-20 min).
- Balance: docs/BALANCE.md "Three currencies". Next: the "home" helper owns Cradle Mode; if it drops Heirlooms or the restoration score, delete `systems/heirloom_track.gd` and its two hooks in `systems/cradle_mode.gd`.

## Update: playtest fixes for four easter eggs (wt/eggs2)
- Done: **Gnome Patrol** gnomes are real pickups: E ("E   pick up gnome") lifts each one with the tractor beam (the junk PickupFx) into Lumi's hopper, with a pop, a blip ladder and a "Gnome N / 5 · added to Lumi's collection" toast; the fifth completes the egg. Shared helper for other collectible eggs: `story/egg_collect.gd` (EggCollect: parts/add/lift; opt in with `"collect": true`). Saves: same `flags.egg_<id>_parts` key, so gnomes seen in old saves count as collected (parts normalised to ints after a load).
- Done (owner: "no display for collectibles until the very end"): **Lumi's collection + the Museum** (`data/museum.json`, `systems/museum.gd`). Every collectible is an exhibit (gnomes, Biscuit's shell, time capsule, the last broadcast, duck, WREN's constellation, golden cube, all curiosities, memory shards, trinkets, the four planet relics); kinds egg / egg_parts / eggs / shards / trinkets / relic / flag, so other planets plug in by id. Codex > Collection now opens with "LUMI'S COLLECTION": counts ("Gnome Patrol 3 / 5"), drawn silhouettes for missing ones (`ui/collect_icon.gd`) and hints; trinkets follow. The Museum is a late build at Verdance's Cradle Returns once the Cradle has answered (a "FUTURE MUSEUM" plot sign, 1.5M cubes, 600 parts, 400 seeds): an open stone hall, one plinth per exhibit, ghosts on the empty ones, the gnome patrol on a little bed (`story/egg_display.gd`). Filling every plinth sets `flags.museum_complete` (achievement "For Whoever Comes Next"), a toast, WREN line and the gnomes' salute. No base yard display.
- Done: **The Last Jukebox** hushes the score: `Audio.hush_music(owner)` / `unhush_music(owner)` fade the whole Music bus (mood layers, stingers, radio tracks) out over 1.5 s while the waltz plays; it fades back when the waltz ends or Lumi walks 12 m away.
- Done: **WREN's Constellation** telescope now stands on open ground (a sidewalk street corner when there is one) 28-50 m from the spawn (`min_spawn_dist`, `spot` in eggs.json; a second placement pass, so no other egg moves). Why the look-through was glitchy: it pitched Lumi's own lens camera (bobbing with her idle float, swinging with her yaw, near plane clipping her visor, the lens HUD's blinking REC and grain on top), and the constellation itself never showed: its billboards used the drone's black shadow texture with additive blending, and ignored their per-star scale. Now: a steady eyepiece camera at the telescope's head (`story/star_peek.gd`), the scope and Lumi hidden while looking, a round brass eyepiece mask, HUD hidden, a night-adapted lens environment (no fog, dimmed haze, no DOF), white star texture, `billboard_keep_scale`, and the Wren higher in the sky (~58 deg) so streets rarely hide it. E/Esc leaves; the egg counts when the look ends.
- Done: **Still Broadcasting** (tv) plays Old Town's last news broadcast (`story/tv_broadcast.gd`): six procedurally drawn frames with captions (the green city, LEDGER SECURES EXTRACTION RIGHTS, the system strip-mined, EVACUATION: ALL RESIDENTS TO THE CRADLE, WE'LL BE BACK, static) on the TV screen (SubViewport) and in a close-up overlay; rewatchable; the egg counts when it ends. Lore/Codex text and WREN lines updated.
- Dev: `--spawn-egg=ID --egg-use[=S]`, `--egg-parts=gnomes`, `--tv-frame=N`, `--tv-step=S`, `--museum --museum-here --museum-built --museum-sample --spawn-museum`. Tests: `tests/test_eggs2.gd`; the save round trip checks `egg_collect` (parts + museum).
- Next: the Museum position ((-15, 4) in the Cradle Returns district) needs a look in that district; exhibits for Ochre/Tidewell/Rime/Anvil eggs can be added as `flag`/`egg` entries.
- Not done: the radio egg still uses the old lens-view look-up (`_look_up`).

## Update: the Telescope and remote progress (wt/scope)
- Done: **Telescope** (`automation/telescope.gd`, data in `data/telescope.json`): a pearl-white observatory with a satin plinth, a dark glass band, a thin cyan light seam under the dome and a slim mast. It stands in the yard at (-5.6, -2.8), door facing the depot. Built from the Hub tab (`ui/telescope_panel.gd`): base level 4 or the Observatory Optics research (Robotics tier 6), 6000 cubes and 40 parts (bolts until a parts currency exists). E at the door: the two dome shells part on their rails and the tube rises, then the view opens.
- Done: **Telescope view** (`ui/telescope_view.gd`). System: an orrery with both suns (star_a/star_b from `data/solar_system.json` when it exists, else the canon defaults) and the planets on their orbits (solar system file, else `planets_default`); profile worlds are matched by `planet_id`/name, unknown worlds get outer orbits. A `ui/system_map.gd` with a `planet_picked` signal is used instead when present. Visited worlds (a save on disk) can be picked; the current one is marked. Remote: `ui/remote_district.gd` builds the base district read-only from the save (clean bits + hex levels; ground baked into one texture with noise-warped borders; junk piles as one MultiMesh; base blocks by hub level; ground colours from `data/planets.json` env hints if present, else the world type), with the crew's robot models on simple loops (cleaners beam at the junk front and drop bales, haulers carry them home, Drips spray light over green hexes, Seedlings plant). Two directional lights for the two suns (`SolarSystem.suns_for` if it exists). Framed by `art/shaders/telescope_lens.gdshader` (vignette, faint chromatic shimmer), a reticle and readouts (planet, district %, robots active, last visit, cubes waiting).
- Done: **Remote progress** (`systems/remote_progress.gd`): other worlds' crews work at 50% of the offline rate via `Offline.compute` (same 8 h and junk-left caps), paid on arrival by world travel only (never with the offline payout). See docs/BALANCE.md "Remote progress". **Care package** (400 cubes, 5 min double speed, one at a time, extra capped at 75% of cost). **Sightings**: holding a Ledger wreck or a deer in the reticle unlocks `sightings:ledger_wreck` / `animals:deer`; the first look unlocks `sightings:first_light` (new Codex category "Sightings").
- Hooks (tagged `[scope]`): `scenes/slice.gd` (adds the Telescope node, keeps `scope_from_memory`), `ui/hub_panel.gd` (section), `systems/codex.gd` (category), `data/research.json` (node), `data/codex.json`.
- Dev: `--scope` (built free), `--scope-sample` (a sample visited world with no save), `--open=scope [--scope-pick=N]`, `--scope-open` (dome open), `--scope-look=N` (focus point), `--scope-debug`. Tests: `tests/test_remote_progress.gd`; the save round trip checks the telescope, its Codex entry and a care package in the profile.
- Next: when "home" lands, pass `planet_id` on the profile world records so the five planets match by id; when "extras" lands, make its idle gains call `Offline.compute` too (remote progress only covers non-current worlds).
## Update: keepsakes (wt/extras)
- Done: one hook in `scenes/slice.gd` (`ExtrasDirector.attach`, `systems/extras/`), Pause > **Keepsakes** panel (`ui/extras_panel.gd`; LB/RB tabs, B closes).
  - **Radio** (`radio.gd`, `data/radio.json`): a valve radio on the workbench (E opens the Radio tab). It plays the composed planet tracks from wt/sound (`Audio.play_track` / `stop_track`, titles from `Audio.music_track_title`; a restored planet plays the restored variant), looping with no gaps until "Back to mood music". 14 songs: Verdance's two from the start / 10 hexes, each planet's first on landing there (`Audio.get_planet_theme()`), the rest at that planet's base level 3 / 5, Homecoming with the Cradle. Unlock toast. `flags.radio` {unlocked, song, planets}.
  - **Photo album** (`album.gd`): a "before" picture on first arrival, "after" pictures at half clean / 25% Thriving / base 5, from one fixed camera over the base (384x216 one-shot SubViewport, no SDFGI/SSR/volumetrics, `texture_get_data_async` read-back, JPG on a WorkerThreadPool task). Files in `<save_dir>/album/slot_N/` (per profile and slot; `user://extras_scratch` under --fresh). Before/after slider per district + photo-mode thumbnails. `flags.album`.
  - **Robot nursery** (`nursery.gd`): Retire (Builder tab or the Nursery tab, press twice) for Mk I-II robots or ones in service >= 1 h: +2..8 Parts, they become caretakers in a fenced nursery garden at the base (potter, water the beds, wave at Lumi, E to say hi), keep name, parts and trait. +1% plant growth each, cap 6% (`CradleMode.stat_mod`). `flags.nursery`, `flags.nursery_service`.
  - **Welcome back** (`welcome_back.gd`): small card instead of the toast: away time, fleet and what it did, cubes, plants grown/bloomed, air. Idle maths is **`Offline.simulate(world_state, seconds, junk_left, scrubbers, filter_per_s, garden)`** in `core/offline.gd` (cap CAP_S = 8 h and junk left; counts `offline_units` so nothing pays twice; `Offline.apply()` credits once). Plants grow offline only while watered and bloom once.
  - All six languages have translations for the remaining entries.
- Dev: `--extras=treasures|radio|album|nursery`, `--album-snap=before+m50`, `--nursery-sample=N`, `--radio-all`, `--radio-play=ID`, `--extras-cam=x,z,yaw,dist,pitch`, `--extras-nohud`. Tests: `tests/test_extras.gd`; round trip: `tools/extras_roundtrip.gd`.
- Check that the radio opens the CD player at a working base.

## Update: visual QA pass (wt/vqa)
- Done: Cradle Returns towers are premium curtain-wall glass (`art/shaders/tower_glass.gdshader`: metres-in-UV panel grid, hair-thin satin mullions, spandrels, per-panel tint/tilt, a few lit offices at night) with satin trims instead of white fins and floor bands; glass podiums and pavilions; the apron's dark band was smoothed normals across 30 m faces (`_arc_mesh` now flat); pale cool paving; lush lawn green via biome_tint.
- Done: water (`art/shaders/water_light.gdshaderinc`, used by water + flood): sun shadows keep 30% of their strength on diffuse and sheen, so near-camera shadow slabs on the Sunken City flood are gone (diagnosed with a noon render).
- Done: Frozen Port terrain mesh 160x640 for the mountain ring, rounded ridges with a finer octave, triplanar texturing on steep faces (also fixes vertical streaks on dune lee faces), faint noise-warped ice cracks (the Voronoi crack net read as a polygon grid), deeper clear polar sky.
- Done: rocket launch cameras moved to the open lot beyond the pad (no yard sign, fence, lamps, wires or holo boards in front); lift-off camera out of the vapour ring; tighter boarding framing.
- Done: global glow thin and subtle (glow levels 2-4 only, bloom 0.015, HDR threshold 1.15); natural (warped) lake shorelines in every district; Command view lifts visibility ranges while open (`ui/range_boost.gd`) so junk chunks and gardens no longer vanish when zoomed out.
- Done: UI at 1280x720, 1280x800 @110% and 1920x1080 in en/de/pseudo: wrapping contract cards and blurbs, ellipsized workbench and codex tabs, wrapping cosmetics buttons, Command key strip scales to fit. `--pad-audit` gains `--audit-size=WxH` (headless had a bogus square screen, so earlier clipping passes were meaningless), text-overflow and truncation checks, `--audit-why`.
- Done: Lumi's ears are tech side-pods (white pod stretched front to back, vented plate in the design's trim colour, thin glow stripe, antenna stub; `art/models/aurora/build_aurora.py`, aurora.glb rebuilt); from the side they no longer read as an eye. Pixel's heart lenses still sit on them.
- Done: HUD bottom: the context line is one short phrase (carrying > part signal > hex state) shown only after a change, while carrying or while a signal is strong; the notification stack sits above the hotbar band with a 3-line budget and shorter lifetimes; floating world text is moved out of the top and bottom HUD bands.
- Dev: `--frontier-cam=dist,pitch,yaw,fov` (spring arm no longer collides with the yard).
- Next: the "todo" rows in docs/archive/VISUAL_QA.md (starter district hub levels 1-5, future layer 1-5, night/fog, Dust Flats, restored frontiers, photo mode, lens view, rocket arrival, robots vs walls); frontier junk is ~20M triangles at High (15k bulky pieces, no distance LOD) and is the biggest frontier perf item.
## Update: wildlife and animals (wt/wild)
- Done: `fauna/fauna.gd` (`Fauna`, built at the end of `scenes/slice.gd` `_ready`, `world.fauna`): ambient animals as a visible reward for restoring the world. Who lives where is data (`data/fauna.json`) and pure rules (`fauna/fauna_rules.gd` `FaunaRules.plan()`: per-hex contexts -> {species, hex, count}, seeded so they don't flicker, nearest hexes first, caps per species and `max_agents` per district). Re-planned every 2.5 s and on hex level/clean events; animals leave (walk off, fly off, hop into the water) when their hex stops suiting them, and despawn 70 m from Lumi.
  - City: stray cats (sit, groom a raised paw, wander, curl up asleep on warm spots by the composter/depot/yard, follow Lumi a little when he stops nearby, E to pet: purr + heart + Lumi happy; pet the same cat 3 times and she adopts you, gets a name and lives at that base, following you there), pigeons (head-bobbing walk, coo) and sparrows (chirp) that peck and take off as a flock when Lumi comes through, rats on junk hexes (fewer as the hex is cleaned; gone when clean; Poly Haven CC0 `street_rat`).
  - Green: rabbits (Growing; hops), butterflies over Growing hexes too (`Wildlife.add_butterflies`), deer at the edges of Sustained ground (graze, look up, bound away gracefully if rushed), foxes and bees (around planted flowers), robins singing on Thriving hexes, fireflies on Thriving hexes at night.
  - Water: fish schools visible through clean lakes (bigger with clarity research; dart away), mallards (paddle, dabble, quack) on clean lakes with a green shore, frogs at the edges (croak; plop into the water when startled).
  - Frontiers: lizards and fennec foxes in the Dust Flats, seals (also on the ice), herring gulls (some soaring) and arctic foxes at the Frozen Port, fish, herons and turtles in the Sunken City, white Cradle Cranes circling over Cradle Returns. Ordinary wild biomes get their flavour (`wild_dust`, `wild_frost`, `wild_coast` regions).
  - Look: soft procedural low-poly models (`fauna/fauna_models.gd`, ellipsoids + tapered limbs via `fauna/fauna_mesh.gd`), one MultiMesh per model; `art/shaders/fauna.gdshader` rigs legs (trot), heads (yaw + pitch: grazing, pecking, looking at Lumi), tails, wings and fish bodies from per-vertex pivots (CUSTOM0) and per-instance custom data; coat tints per instance (ginger/black/grey/tabby cats...). Far animals update every third frame. No colliders; every standing spot is checked against live junk pieces, junk mounds and building footprints (`FaunaRules.spot_ok`).
  - Sound (`fauna/fauna_sounds.gd`, synthesized, registered with `Audio.override`): purr, meow, coo, chirp, robin song, quack, gull, frog, seal, flock flutter, a looping cricket bed at night once the ground grows.
  - Collection/Codex: first sightings (in view, near Lumi) unlock the new Codex **Animals** category (21 entries, `flags.fauna_seen`); photos in photo mode (`PhotoMode.camera()`, `captured`) add `pic_<species>` trinkets (source "Animal Photos", `flags.fauna_photos`). Achievements: A Friend in Old Town (pet a cat), Best Friends (adopted), Oh, Deer, Clear as Day (fish in a clean lake), Naturalist (10 species), Wildlife Photographer (6 photos). Goals: "Pet a stray cat" after hex_7, "Spot a deer" after hexlv_4x3; the autoplay bot pets a cat once.
  - Persisted: `flags.fauna_seen`, `fauna_photos`, `fauna_cat` {name, coat, hub}, `seen_deer`, `seen_fish`; stats `cats_petted`, `wildlife_petted` (any animal petted; the Pixel design reads it), `animals_spotted`, `animal_photos`. Save round trip checks them and that the adopted cat is back at the base.
  - Dev: `--fauna-look=SPECIES[,dist,pitch,yaw]` (puts Lumi next to one, frames it with its own held camera, hides the HUD and particle bursts, skips Bloom Core beat cinematics; the subject holds still unless `--fauna-free`; `--fauna-gap=M`, `--fauna-coat=N`, `--fauna-lerp`, `--fauna-fov`), `--fauna-pose=sit|groom|sleep|pet|graze|fly`, `--fauna-dense`, `--fauna-lakes` (clean every lake), `--fauna-report[=S]`, `--fauna-debug`. Tests: `tests/test_fauna.gd`.
- Next: per-animal occlusion for photo credit; seal colony sounds; a female mallard and fawns (variety); robots stepping round animals.

## Update: wildlife pass 2 (wt/fauna2)
- Done (after the owner's "way more real and cuter" note): real models. The cat is sculpted and rigged in Blender (`art/models/fauna/build_cat.py` -> `cat.glb`: seamless remeshed skin, big glossy eyes, tabby/tuxedo/calico coat masks, actions Idle, Walk, Trot, Sit, Groom, Pet, Sleep, Stretch) and drawn by `fauna/fauna_rig.gd` (`FaunaRig`: AnimationPlayer driven from the Fauna state, head turns to look, eyes close asleep and when petted, fur shader + fur shells within 9 m, `art/shaders/fauna_fur.gdshader`, `fauna_eye.gdshader`). Deer, stags, red/fennec/arctic foxes use Quaternius's CC0 animated animals (`art/vendor/quaternius`, smoothed/recoloured by `build_quaternius.py`; walk, gallop, graze, idle). Birds (pigeon, sparrow, robin, gull, heron, crane), the mallard, rabbit, seal and fish are sculpted in Blender as smooth parts (`build_small.py` -> `<id>_parts.glb`, perched/flying poses) and assembled into the MultiMesh vertex-shader rig (`FaunaModels.sculpted`), with feathered two-part wings that flap with a lag and an upstroke fold. Rebuild: `blender -b --python art/models/fauna/build_<x>.py` (needs `apt-get install -y python3-numpy` for Blender's glTF exporter). The procedural builders remain for frogs, lizards, turtles, bees and as a fallback.
- Done: placement rules (`fauna/fauna_space.gd`, `Fauna.spot_free`): body radius per species, no overlap with other grounded animals (where they stand and where they're heading) and a gentle push-apart while moving; a prop occupancy grid stamped from the world's prop-sized meshes (lamp posts, hydrants, utility boxes, crates, pots, barrels...; rebuilt every 90 s), a physics shape query on the static layer (anything with a collider), fences round parking/vacant lots, the hub yard (cats excepted) and its fence, outposts and buildings. Spawn spots, wander/flee targets, bird landings and the periodic re-check all use it.
- Done: songbirds perch (`St.PERCH`): robins (60%), sparrows, pigeons and gulls sit on lamp-post tops, roof crowns and trees (`FaunaSpace.perches`, the top of tall slim meshes), look about, sing, and now and then drop to the ground or hop to another perch; flushed birds often fly up to one.
- Done: Lumi pets with a claw reach and stroke plus a head tilt (`PatchModel.pet_reach`).
- Done (playtest): bird sounds are occasional. One global clock for every bird call (`Fauna.bird_call_ok`, also used by the older `plants/wildlife.gd` birdsong that used to chirp every few seconds): 20-60 s apart, twice that at night, only with a bird within 18 m, softer; wing flutters at most every 1.8-3 s with a softer sound. Headless check `--fauna-callcount`: 1-2 calls a minute with ~32 birds. Feeding: E near pigeons, sparrows or ducks scatters crumbs (free, 4 s cooldown); the flock comes to peck, unafraid for 9 s; stats `wildlife_fed` and `wildlife_petted` (Pixel), Collection trinket `crumb_bag`.
- Done: frontier ambience (`fauna/fauna_ambience.gd`, synthesized in `FaunaSounds`): desert wind and day insects (Dust Flats, dune wilds), far gulls and creaking sea ice (Frozen Port, frost wilds), water lapping and heron calls (Sunken City).
- Dev: `--fauna-look=wide[,dist,pitch,yaw]` frames the busiest patch of animals near Lumi; every `--fauna-look` camera is placed with ray/sphere casts and building checks and pulled in front of a hit, never inside a wall. `res://tools/fauna_lineup.tscn -- --models=deer,seal,... --out=PREFIX` renders model close-ups on their own (opengl3 is enough). Tests: `tests/test_fauna_space.gd`.

## Update: visual QA pass 2 (wt/vqa2)
- Done: frontier junk distance LOD (`planet/junk_lod.gd`): near/far MultiMeshes per junk group, the near look unchanged, far meshes welded + simplified (the 10k-triangle plastic crate whose importer LODs stall drops to 124), packed `visible_instance_count` buffers. Medium spawn views: Sunken City 97.6 M -> 18.9 M primitives, Frozen Port 131 M -> 25.4 M (docs/PERFORMANCE.md). `--no-junk-lod` for A/B.
- Done: level-4 solar row moved from under the spawn camera to the yard's front-right (collider); hub street lamp hidden in the close rocket shots and given a pole collider; rocket arrival touchdown camera in the open lot with yard dressing hidden; day sky no longer shows the star texture as orange dots (SkyDirector fades it with the sun); holo board text no longer mirrored from behind; workbench tabs share the row by name length (pseudo fits); frontier coat on debris mounds.
- Checked: Dust Flats, restored Sunken City / Frozen Port, starter yard at levels 1/3/5, night, photo mode, lens view, rocket arrival, robots against walls (docs/archive/VISUAL_QA.md).
- Open: Sunken City dark patches under the rim buildings (diagnosis in docs/archive/VISUAL_QA.md); Frozen Port restored: far glass spires look like flat blue columns over the mountains, a soft white haze band near the rim; junk LOD adds ~10-30% draw calls (merge far surfaces next).
## Update: code health, part 1 (wt/health)
- Done: the exit crash (code 134) is fixed. Its cause was an unwaited `WorkerThreadPool` task (the `StorySfx` music-box prewarm), whose lambda freed its GDScript after scripting had shut down. `Audio._exit_tree()` now waits for it. Exit leaks are fixed too: the `Settings.bind_text` lambda cycle, the auto-baler chevron meshes, the GlobeView stray label, and stopped audio playbacks. The round trip and autoplay now exit 0.
- Done: `tools/check_exit.sh` (run by `tools/run_tests.sh` and the CI build workflow; `SKIP_ROUNDTRIP=1` skips it) and `tools/warnings_audit.sh`. The GDScript warning count went from 263 to 0.
- Done: perf. `Economy.stat()` indexes upgrades by stat, so robots' per-frame stat calls no longer scan every upgrade.
- Next (part 2): split `scenes/slice.gd` per `docs/ARCHITECTURE.md` section 4 once the parallel helpers have merged. Remaining perf candidates are in section 5.
## Update: Lumi designs (wt/skins)
- Done: six unlockable designs from the owner's concept sheet (`data/designs.json`, `systems/designs.gd`, looks in `PatchModel.VARIANTS`). Aurora (default, +8% detector range), Bolt (hazard-yellow, chevron stripes, shoulder pads, gear in the left claw; 50 bales or 5 robots; +5% bale value), Sprout (olive with moss patches, seedling on the crown, leaf chest icon; 20 blooms; +8% plant growth), Pixel (red/white, wing fins, heart ear lenses, resting ^^ eyes, butterfly companion; 5 animals petted or 5 trinkets; +10% streak time), Nova (gunmetal, cat-ear fins with violet glow, idle holo screen; 10 research; +8% research speed), Patch (white/orange, medic cross, hip toolbox, carry case when idle; repair an outpost or a Mk III fleet; +6% robot work speed).
  - Add-ons are Blender-modelled in `art/models/aurora/build_aurora.py` (exported to `designs.glb`, baked AO/edge wear like the hero; the antenna is now its own part). `hero_paint.gdshader` gained `moss` and `stripes`. Eye/ear/hover/chest/pickup-laser colour follow the design glow.
  - Workbench Cosmetics tab is a picker: spinning 3D preview (`ui/design_preview.gd`), name, tagline, bonus, unlock condition with progress, "Looks only (no bonuses)". Unlock card toast (`ui/design_toast.gd`). Buffs go through `Economy.stat` (+ research duration, streak grace) and show in stat breakdowns.
  - Dev: `--design=ID`, `--designs-all`, `--design-unlock=ID`; lineup render `scenes/design_lineup.tscn -- --out=...`. Test: `tests/test_designs.gd`; save round trip checks the design.
  - Pixel's "animals petted" reads `stats.wildlife_petted` / `cats_petted` (written by fauna/fauna.gd when you pet a cat).

## Update: future layer (wt/future)
- Done: `planet/future_layer.gd` (FutureLayer, built by `scenes/slice.gd`): the district builds up into a glowing, clean future city as it is restored. Pure `FutureLayer.plan()` from seed + hex levels + hub level + cleaned share (no save data); a handful of MultiMeshes (unshaded emissive + env glow), a few Label3D texts, no lights.
  - Per hex level: Clean = light seams inside the hex edges; Planted/Growing = circuit traces, white hex planters with glowing rims around plant slots, drifting seed-lanterns; Sustained = holo way-signs (icons) on white posts, floating light orbs, Tron lanes on the roads beside it; Thriving = magenta seam accents, light strips on nearby building corners/rooflines/floor bands, glass sky-terraces on street faces, tall holo banners, holo billboards and road gates with friendly messages, sidewalk light pylons, hover platforms with light bridges, floating halo rings, drones.
  - Per district score (0.2 cleaned + 0.3 hub + 0.5 mean level): rooflines and beacons across the skyline, white glass hex spires rising in the far ring, holo ads in the sky, hover traffic, aurora curtains at night; small `SkyDirector` hooks (`clear_bonus`, `night_tint`) clear the air and tint the night violet. Hub levels add yard light strips, masts, a halo ring and a sky beam.
  - Level-up moment (`EventBus.hex_level_changed`): a hex curtain of light sweeps up, new lines draw in from their start, holograms flicker on, labels fade in.
  - Shaders: `art/shaders/light_seam.gdshader`, `holo_sign.gdshader`, `future_fx.gdshader`. Dev: `--future=N` (all hexes/hub to level N, cleaned and planted), `--cam-pitch=X` for shots. Test: `tests/test_future_layer.gd`.

## Update: content depth (wt/content)
- Done: Codex **Curiosities** tab (4th tab, `ui/codex_screen.gd`; data from `Codex.curiosities()` in `systems/codex.gd`). Every egg grouped by where it turns up (Old Town / Any district / Wilderness bases): a "? ? ?" silhouette and a hint until found, then the lore, its found-toast as a quote and the reward. Chain eggs show parts found. Dev: `--open=codex --codex-tab=curiosities`.
- Done: 12 new eggs (29 total, `data/eggs.json` + builders in `story/egg_props.gd` + 3-stage WREN lines): The Odd Sock, Employee of the Month, The Weatherman, Best in Show, Night Shift (night radio), Notes From the Builders (doc); wilderness-only (`"where": "wild"`): The Last Scarecrow, Net Gains, Parking Forever, Trail Cairn, The Last Campfire, Back in Five. `per_district` 10; wild districts take up to `wild_per_district` (4) wild eggs first, biome matches first (`"biome"`). Found eggs keep their changed state (sock gone, fire lit, stone on the cairn).
- Done: Wilderness biome sets (`data/junk.json` `biomes`, `Economy.biome_set/landmarks_for`): rustlands, dust_dunes, neon_coast, frostcap, fungal_marsh. Per biome: junk model swaps (same type and count, own RNG, so saves stay valid; shore hexes get their own pool: lifebuoys, crates, buoys), own landmark wrecks (drill presses, compressors, stumps, buoys, sand-blasted drums, lots of covered cars in the dunes), a ground tint and grass tint (`ground_pbr.gdshader` `biome_tint`/`grass_tint`), a sand/frost/moss coat over the wrecks, and a tinted horizon ring of dunes/ridges with biome props (`FieldView._apply_biome`). 11 new Poly Haven models in `data/assets.json`. First landing in a new biome: toast + WREN line (`flags.biomes_visited`). Wild hubs are 24-33 (24 frostcap, 25/29 neon coast, 28 dust dunes, the rest rustlands); hub 3 is a city.
- Done: Post-game (`systems/bloom.gd`, `data/bloom.json`, `story/bloom_finale.gd`). Six Verdance Bloom milestones (Thriving hexes summed over districts, districts >= 60% Thriving, or planet % reclaimed as on the hologram) with rewards. "Verdance Bloom" plays a letterboxed Cradle cinematic (seed pods fall from orbit) and opens the **Seed Ark**: every bloom anywhere fills the next wave (120 x 1.5^n), each wave pays growing rewards; never resets anything. The hologram shows one line (next Bloom milestone, then the Ark wave). Dev: `--bloom-finale`.
- Done: 14 achievements (68 total; new cond type `list` = size of a flags Array). Tests: `tests/test_curiosities.gd`, `tests/test_bloom.gd`.
- Not done: the opt-in "reset a district's junk for a multiplier" prestige (the planet-wide counter was chosen instead).

## Update: Front end (title screen + settings)
- Done: `scenes/main_menu.tscn` (`ui/main_menu.gd`) is now `run/main_scene`: Aurora hovering in a sunset junk lot with a slow swinging camera, Continue (with a one-line save summary), New Game (confirms before erasing), Settings, Credits (from `docs/CREDITS.md`), Quit. Any DevHooks flag skips straight to `slice.tscn`, so `tools/shot.sh`, autoplay and tests work as before; `--menu` (or `--menu=settings|credits|confirm`, `--tab=N`) stays on the title for screenshots. The title screen turns `SaveManager.enabled` off so autosave can't overwrite the slot with blank state.
- Done: `ui/settings_panel.gd` (`SettingsPanel`), shared by the title and pause menus: Audio, Graphics (quality preset, render scale, fullscreen, V-Sync), Controls (sensitivity, invert Y, hold/toggle scoop, read-only binding list), Gameplay. New settings in `Settings.gd`: `fullscreen`, `vsync`, `render_scale`, `apply_display()`, `apply_quality_to_tree()`. Pause menu: Resume / Settings / Save / Quit to title / Quit to desktop.
## Update: Hex levels + Goals tracker
- Done: Hex levels (`plants/hex_levels.gd`, `data/hex_levels.json`). Every non-hub land hex has a level: 0 Junk, 1 Clean, 2 Planted, 3 Growing, 4 Sustained (planted slots watered >= 90% of the last 3 min, which watering robots keep up), 5 Thriving (all in bloom and sustained; extra wildlife). Levels never drop. Each level-up pays cubes/seeds, adds a small permanent growth/seed bonus (applied in `Garden`), counts `hex_lvl_N` stats, and plays a burst, ring, float text, sound and toast. API: `world.hex_levels.level_of(hex)`, `EventBus.hex_level_changed(hex_id, level)`. Saved in `GameState.world.hex_levels` via the persist group. The HUD hex readout shows the level, sustain % and the next step.
- Done: Goals (`story/goals.gd`, `data/goals.json`, `ui/goals_panel.gd`). A chain of 50 goals (clean, bale, upgrade, robots, command zones, plant, watering robots, sustain, base levels, rocket). The top-right HUD card shows the 3 current goals with bars and rewards. A finished goal flashes, its reward counts up, and the next goal slides in. Done ids are saved in `GameState.flags.goals_done`.
## Update: Research tree, Codex, achievements, stats
- Done: Research tab on the workbench (`ui/research_panel.gd`, `ui/research_node_card.gd`). 30 nodes in 5 branches (`data/research.json`): Cleaning, Robotics, Botany, Hydrology, Logistics. Costs the new **Data** currency (hex cleaned / restored, blooms, shards read, robot bales). Research runs on wall-clock time (30 s to 5 min), one active + a queue of 3, finishes offline. Logic and state in `systems/research.gd` (`GameState.flags.research`); effects reach the game through `Economy.stat` (`Research.stat_mod`). Gates: `Research.has(id)` (Logistics nodes `conveyor`, `auto_baler`, `recycler`, `rocket_cargo` are flags for the automation work), robots with `requires_research` in `data/robots.json` (Seedling, Drip, Multibot), plant species with `requires_research` in `data/plants.json` (nettle, mint, hedge, pine; applied to the Garden by the live Research node). Stats `lake_clarity` and `drip.range` are exposed for the water systems to read.
- Done: Codex screen (K, or Pause > Codex): Codex entries (`data/codex.json`, `systems/codex.gd`), 54 achievements (`data/achievements.json`, `systems/achievements.gd`, toast + chime), lifetime Stats (junk kg by type). Unlocks persist in `GameState.flags.codex` / `flags.achievements`. Tests: `tests/test_research.gd`, `tests/test_achievements.gd`.
- Follow-ups: Garden should read `Economy.stat("plant_growth")`-style hooks if Botany gets growth bonuses; water view should read `lake_clarity`; a HUD Data counter.

## Update: Command View + Aurora face pass
- Done: Command View (B / D-pad down). A holo map of the district. Pick a crew or a single robot and paint hexes to set its zone. Modes: Priority, Stay, Follow me, Recall. Orders are saved in `GameState.world.orders` and handled in `Fleet` (`order_for`, `zone_hexes`, `mode_of`); robots honour them in `robot.gd`. Tests are in `tests/test_orders.gd`. Dev hook: `--open=command`, `--order=role:mode:hex+hex|far`.
- Done: Aurora face now has big glossy oval eyes with catchlights, cheeks and ^ ^ when happy. The fin antenna is replaced by a bulb antenna.
- Next, in order:
  1. Automation chain: conveyor/hopper feeder that sends bales to the scale; an auto-baler station; drag-to-assign bots on the map.
  2. Bot build loop: build and upgrade robots straight from the Command panel when at the base, with crew size caps raised by hub level.
  3. Skimmer (water) robot and lake cleaning; Grinder/Recycler to remove trash for good.
  4. Done: tractor-beam pickup show. Patch (player/pickup_fx.gd, pooled): lock-on reticle, twin claw lasers, shader tractor cone (art/shaders/tractor_beam.gdshader), glowing lifted piece with arcs, compress to light, spiral mote stream into the chest hopper, beam hum; heavier take for big pieces. Mk III/IV helpers use a lighter version of the same beam. Dev hook: --demo-scoop.
  5. Cargo rockets (gate on `Research.has("rocket_cargo")`), then content (easter eggs, Ledger) and polish (cinematic intro, music, exports).
  5. Research tree, cargo rockets, then content (easter eggs, Codex, Ledger) and polish (cinematic intro, music, exports).

## Update: bale automation + Recycler (wt/stations)
- Done: `automation/stations.gd` (manager, group "stations", state in `GameState.world.stations`, data in `data/stations.json`) with three machines bought in the Hub tab (`ui/stations_panel.gd`, added to `HubPanel`):
  - Conveyor Feeder (`automation/conveyor.gd`): hopper pad with a roller turntable at (7, -0.8), scrolling cleated belt (`art/shaders/belt.gdshader`) into the scale. Haulers drop there when it is closer (`Stations.haul_drop`); Patch drives on to unload.
  - Auto-baler (`automation/auto_baler.gd`, group "baler_station"): air-dropped at the cleaning frontier; cleaners tip full hoppers into it (`Stations.claim_dump`/`dump_step`, marked `[stations]` in robot.gd) and it presses denser bales with a hydraulic platen, then rolls them out for haulers. "Move to frontier" button.
  - Recycler (`automation/recycler.gd`, hub level 2): shredder drums + smelter; bales are destroyed for bolts, building stock and a few cubes; stats `bales_recycled`, `junk_destroyed_kg`; adds to `air_filtered` (sky haze). Fed by an incline belt (auto-route every Nth bale) or the hand-feed plate.
  - Upgrades (tab hub): Belt Drive, Baler Hydraulics, Recycler Yield (bases in patch.json).
- Dev hooks: `--stations=all --stations-demo --route=N --stations-pose=K`. Tests: `tests/test_stations.gd`.
- Next: robot status text for "dumping at baler", Command View marker for the baler, offline progress for stations.
## Update: watering robots, Skimmer, crews from Command
- Done: Drip waterers are now the sustain system. They go for the thirstiest plants in their zone first (zone, then the district; slots another waterer is heading for are skipped). They spray every planted slot within `spray_radius` with droplet-arc Vfx, using one tank unit per plant. They refill at the nearest refill point: the base water barrel by the depot, placed **Water Tanks**, or any clean lake hex. Tanks are bought in the Command view ("Place refill tank here" at Patch's hex, cubes, max 6, spaced apart). Each tank holds a reserve that tops itself up. They are saved in `GameState.world.water_tanks` (`robots/water_net.gd`). Drip stats and upgrades: tank, spray radius, speed, refill rate. Tank, refill rate and spray radius also scale with the Mk tier. Each Mk tier has its own tank kit with a live level gauge.
- Done: Skimmer (role `skim`). It floats on pontoons over lake hexes, nets the floating junk, bales it and drops the bale on the nearest shore for haulers. It has 4 Mk looks (drum raft with a rubber duck, then painted pontoons, then glossy hulls, then levitating pods with a tractor beam). Cleaners now leave lake hexes to skimmers. Floating junk is no longer generated inside building footprints (200 of 585 lake pieces could never be reached).
- Done: Crew caps = 3 + 3 x hub level per crew (`data/robots.json` `crew_cap`). They show on the Bots tab cards and the Command panel. The Command panel has a Build button per crew and an Upgrade (fleet tier) button, both active only at the workbench. Robots with nothing to do park near their zone (or the base) and play an idle sway and hop. Their status then reads `idle · reason`.
- Done: Stall watch. If a robot gets no closer to its goal for 6 s, it gives up that target and nearby pieces and backs off. Hover and float units keep their height over curbs. Dev flags: `--clean-hexes=N`, `--bot-report` (automatic with `--robots`), `--trace-bot=NAME`. Tests: `tests/test_robots_water.gd`.
- Next: haulers can't keep up with 3 scoopies and a skimmer (about 66 bales made vs 42 hauled in a 120 s run). Look at hauler balance or a shore conveyor.
## Update: The Ledger arc (#30) + curiosities (#29)
- Done: `story/ledger.gd` (`LedgerArc`). Act 1 (3 hexes clean): intercepted Ledger messages in a red/amber monospace glitch box (`story/ledger_uplink.gd`), plus its absurd "coupons". Act 2 (first sprout): dump drones (`story/ledger_drone.gd`) now and then bring a few % of junk back onto a clean, unplanted, dry hex near Patch, with a toast, a red target ring, a shadow and a falling-junk animation. Robots and Patch clean it like any other junk. Signal Jammers (Hub tab, up to 3 per district, `GameState.world.ledger_jammers`) block drops within 22/34/48 m of the base and make drones rarer. Act 3 (hub level 3): the relay terminal appears in that district (red beacon). Act 4 (E at the relay): a letterboxed cinematic where WREN rewrites the contract, and drones then deliver seed crates. State: `flags.ledger_act`, `ledger_relay_hub`, `ledger_coupons`, `ledger_resolved`. Drops edit the field's alive/clean bits (`HexField.revive_pieces`), so saves stay consistent.
- Done: 17 easter eggs (`data/eggs.json`, `story/eggs.gd`, visuals in `story/egg_props.gd`): a duck on a hydrant, a music-box jukebox, the crew mural, the gnome patrol, a time capsule letter, an arcade cabinet, the "Lost: Biscuit" poster chain, the last FIZZ can, WREN's constellation (telescope, at night), a payphone on hold, a TV still on the weather channel, Gus the snail, two bots on a lunch break, a microwave, a WET FLOOR sign, a Ledger camera, a tyre tower. They are placed deterministically per district (Old Town gets the starter set), found once globally (`flags.egg_<id>`, `stats.eggs_found`, trinkets/cubes/seeds) and stay as landmarks. Generic E-interactables: `story/interactables.gd`. 26 new WREN triggers in `data/wren_lines.json`.
- Dev hooks: `--ledger-act=N`, `--ledger-drop[=S]`, `--ledger-resolve[=S]`, `--spawn-relay`, `--spawn-egg=ID [--egg-dist --egg-poke --egg-yaw]`. Tests: `tests/test_ledger.gd`.
- Next: a Codex "Curiosities" page with silhouettes; more eggs per district (aim 40); the coupon collection payoff screen.
## Update: Outposts (wt/outposts)
- Done: Ruined frontier outposts that become extra depots (`automation/outposts.gd` manager, `automation/outpost.gd` visuals, `data/outposts.json`). Each district gets 3-4 at seeded spots on the outer hex rings (`Outposts.plan`: open ground, never on buildings, the yard, water or a road; spread by sector; eggs avoid them). A ruin is a landmark: cracked rusty scale plate, skip tipped on its side, collapsed kiosk with the roof slid off, broken sign, tarp heap, dead lamp and a blinking amber fault light.
- Look: ruins are rusty and derelict; a repaired outpost is clean and futuristic (glossy white shells, dark glass, cyan light lines, orange accents, energy-glow scale plate, floating holo sign, floating spinning status ring, hovering roof and cargo pods), matching Aurora and the Mk III/IV robots, so the repair is a big before/after.
- Repair: E at the kiosk once the outpost's hex is 90% clear; cubes + sheet metal + plastic (Hub.pay, x1.6 per outpost already repaired in the district). Fast-build: the ruin lifts away in dust, scaffolds, welding sparks, parts drop in, then the lamp and green status light come on; toast, WREN (`outpost_repaired`), stat `outposts_repaired`, achievements `outpost_1`, `outpost_3`, `outpost_charge`.
- A repaired outpost is a working scale (`Depot` in `bare` mode, same value logic incl. hub sell bonus, stat `outpost_bales`; Patch can unload there too), a Drip refill drum (`WaterNet.refill_points`), and the parking spot for idle robots when it is nearer than the base. Haul Bugs deliver to the nearest working scale (`Outposts.nearest_depot`, marked `[outposts]` in robot.gd). In a 90 s 4x run with all outposts repaired, 42 of 48 bales went to outposts and total hauled doubled vs. the base-only run.
- Upgrades (E again): 2 Big Skip (wider plate, bigger skip, +15%), 3 Recharge Pad (robots crossing it run 40% faster for 25 s). Command view shows a pin per outpost (grey RUIN / green Lv N); the HUD hex readout notes the outpost on the hex.
- State: `GameState.world.outposts.levels` (per district), covered by `tools/save_roundtrip.gd`. Tests: `tests/test_outposts.gd`.
- Dev hooks: `--outposts=repaired|all:L|I:L[+I:L]` (+ `--outpost-clean`), `--outpost-spawn=N [--outpost-dist --outpost-dx --outpost-yaw]`, `--outpost-repair=N [--outpost-repair-at=S]` (plays the repair sequence).
- Next: offline progress for outpost sales; let the Command panel send a crew to "work from outpost N".
## Update: ruined bases that get fixed up (wt/bases)
- Done: every base but Old Town's starter yard starts ruined and is restored with hub level (`planet/street_dressing.gd`, layers driven by `Hub.level_changed`). L1 ruined: broken fence, toppled light poles with dead festoon wires, cracked/grimy slab with drifted junk and weeds, broken name sign, derelict lean-to (slumped roof, toppled yard lamp; `scenes/slice.gd _apply_base_level`). L2 patched: fence repaired with patch sheets, work lamps, corner salvage kits, festoons and bunting. L3 futuristic: white/glass fence panels with cyan strips, cyan slab seams (`yard_slab.gdshader` `glow`), holographic name sign, guide studs and a landing ring. L4: white planter pods with flowers, flags, hover drones. L5: a floating light ring over the yard and a beacon on the landmark. Live upgrades play a rise/sink flourish (sparkles, dust, paint freshening).
- Done: each base is unique from its seed: palette, paint colour, bay layout, broken slab corners, corner kits, sign slogan, billboard slogan, and a landmark past the junk field (water tower, crane, ferris wheel, radio mast, smokestack, old bus, windpump, lighthouse). Wilderness bases get no skyline or shop dressing; instead biome camps (dunes: sand drifts, bleached tarp shade, wrecked caravan; frostcap: snow caps, heater barrel; coast: pier planks, nets, buoys, beach shack; rustlands: scrap-panel fence, oil drums, tyres; marsh: boardwalk, lanterns).
- Dev hook: `--hub-level=N` starts the current base at level N. Tests: `tests/test_street_dressing.gd`.
- Next: compose with `planet/future_layer.gd` (district-wide future look) once both land.
## Update: world events, cleaning streak, contracts, Collection (wt/events)
- Done: World events director (`systems/events.gd` `WorldEvents`, data `data/events.json`, visuals `systems/event_props.gd`). One event every 4-8 min of real play (timer only runs outside menus, cinematics and rocket flights; starts after 2 lifetime hexes; first one ~3.5 min in; never repeats the last two when it can help it). Announced with a toast, a WREN line (3 memory stages), a top-centre banner with what to do / live progress / time left, an on-screen diamond marker (edge arrow when off-screen) and an EVENT pin in Command view. Events: **Supply Drop** (crate parachutes onto junk; clear the ring around it to pop the lid: cubes, bolts, seeds, a part, sometimes a token), **Salvage Surge** (a hex gets a glowing light curtain; junk Patch scoops there makes bales worth 3x for 2 min; "SURGE" bale label), **Rain Shower** (rain streaks + splashes, cool tint, shimmering puddles; every plant stays watered for 2 min), **Robot Hiccup** (a helper freezes and hiccups steam; walk over + E), **Wildlife Visit** (Glowtail Fox / Moss Deer / Lantern Hedgehog / Prism Heron / Velvet Hare with bioluminescent accents wander a Sustained/Thriving hex; E takes a photo with a camera flash: Collection entry), **Rare Part Signal** (violet beam + ring near a buried part; dig it for a bonus Vintage/Legendary part), **Ledger Audit** (after the Ledger arc: a friendly drone races you to clear a ring of junk, live score board; win = tokens). Nothing is punishing: time-outs just end, the audit loser gets a tip. Rewards scale with progress (`WorldEvents.progress_cubes`: ~N s of current income, floor from lifetime earnings) so they are spikes, not a flood. State: `flags.events` {next_in, recent, done}.
- Done: Cleaning streak (`systems/streak.gd`): every piece Patch scoops adds a point, 30 per tier, 5 tiers, +3% bale value per tier (best tier while the bale filled). 2.2 s grace (a bale press doesn't break it), then it drains gently. HUD meter bottom-right with pips; tier-ups chime, ring and float "STREAK x3". Max tier first time: Streak Medal collectible.
- Done: Contracts board, workbench tab **Contracts** (`systems/contracts.gd`, `ui/contracts_panel.gd`): 3 slots of optional timed jobs from 11 templates (metal-heavy/Perfect/Pure bales, clean hexes, scoop N, dig parts, streak tier, handle events, plant, bloom, Sustained hexes); asks grow with lifetime hexes (4 tiers). Accept starts the timer, Pass/expiry/failure just cool the slot down. Claim pays **tokens** + a cube bonus. Token shop: fleet liveries (`systems/liveries.gd`: neon/sunset underglow, crew pennants, holo halos, equip/unequip), Vintage/Legendary blueprint parts, seed crates, Curio Capsules (collectibles). HUD nudge when a contract is ready. State: `flags.contracts`, `flags.shop_owned`, `flags.livery`, currency `tokens`.
- Done: Collection (`systems/collection.gd`, Codex tab **Collection**): 28 trinkets/photos grouped by source (events, contracts milestones 1/10/25, streak, capsules), hints until found. `flags.trinkets`.
- Hooks into existing code (small, marked `[events]`): `player/patch.gd` (`on_patch_take` before collect, `apply_bale_bonus` at bale), `scenes/slice.gd` (creates the nodes), `ui/upgrades_screen.gd` (tab), `ui/command_view.gd` (pin), `ui/codex_screen.gd` (tab), save round trip covers tokens/contracts/collection/livery.
- Dev: `--event=ID [--event-at=S --event-look=M]`, `--event-every=S`, `--streak=N`, `--tokens=N`, `--trinkets=N`, `--livery=ID`, `--open=upgrades --tab=contracts --contracts-sample`. Check every event end to end: `godot --headless --path . res://tools/events_check.tscn -- --fresh`. Tests: `tests/test_events.gd`.
- Next: achievements for events/contracts (needs `data/achievements.json`), event weights by biome (rain more often in marsh), offline: contracts timers only tick while playing (by design).

## Update: HUD redesign + Lumi Level (wt/hud)
- Done: Minecraft-style hotbar bottom-centre (`ui/hotbar.gd`): glass slots for Scoop / Plant / Water with thin line icons (`ui/hud_icons.gd`), key 1-3 (D-pad glyphs on a pad), seed and water counters, the selected slot raised with a thin cyan glow, locked tools dim with a lock. Mouse wheel and pad LB/RB cycle tools once Plant is unlocked (Ctrl + wheel and holding a bumper still zoom). The hopper gauge (Perfect band, fill line) is a slim bar under the slots plus a faint fill inside the Scoop slot.
- Done: Lumi Level (`systems/lumi_level.gd`, `data/lumi_level.json`): XP from scoops, bales, parts, hexes, hex levels, goals, events, achievements, research, robots, plants. `need(L) = 150 L^1.5`; rewards cubes (capped), seeds, parts, tokens, and Lumi keepsakes every 10 levels (new Collection source `lumi_level`). Thin bar with the level number above the hotbar, "+XP" ticks, restrained flash + chime. State `flags.lumi`, in the save round trip. Curve and measured pacing in docs/BALANCE.md. The Bloom Core charge stays a story meter: a tiny ring at the level bar's left end, fed by `hud.set_core_charge(f)` or a `world.core_charge` node with `shown` (story2's `ui/core_meter.gd` hook in hud.gd should be dropped on merge).
- Done: Minimal currency top-left (`ui/currency_cluster.gd`), compact goal tracker top-right (`ui/goals_panel.gd`, G / L3 expands to 3; restart checklist in the same style), one notification stack bottom-left (`ui/notify_stack.gd`, max 3, merges repeats), contextual hex/signal/carry line above the level bar, slim event banner and small streak by the hotbar (`ui/event_hud.gd`), soft corner scrims instead of boxes. Settings > Gameplay > HUD: Full / Minimal (default, auto-fade) / Hidden. WREN subtitles moved up to clear the hotbar. Dev: `--lumi-level`, `--lumi-xp`, `--lumi-levelup`, `--tool`, `--hud-pad`, `--hud-mode`, `--hud-goals=expanded`. Tests: `tests/test_hud.gd`.

## Merged (Nov 7, 2026)
All helper branches are merged into claude/kind-wright-rhxixd and their worktrees removed:
rocket (+ polish), story2, steam, deck, drones, biomes (+ biomes2 visual pass), photo, hud,
l10n, and the website. Checks at merge: 283/283 tests, save round trip OK, every
`--frontier=ID` and `--locale=de` run with no SCRIPT/SHADER ERROR.
Also on main since: natural borders (ground state, greenery and junk placement follow a shared
noise-warped border, `HexField.border_warp`; old saves keep straight borders), hex-edge light
seams removed, thinner futuristic yard glow, the Cradle Returns completion triggers the ark finale.
Known: Godot exits with code 134 after some headless runs (engine cleanup at quit; pre-existing).

## Update: Rocket + launch pad + launch/arrival cinematics + rocket tiers
- Done: Futuristic rocket (`automation/rocket_model.gd`): lathed pearl hull, dark wraparound visor with Aurora-style glowing eyes, cyan seam rings, tangerine band, swept fins on landing feet, nose beacon, cyan engine. Tiers Mk I-IV (`data/rockets.json`, `automation/rocket_tiers.gd`) add hover rings, side boosters, gold trim, energy fins, a halo and a bigger plume; bought in the workbench Rockets tab. Benefits: shorter countdown and sequence, faster globe flight, faster energy-cell recharge between launches (Mk IV: none + warp), bigger and more frequent cargo pods (`automation/cargo.gd`). Tier + recharge in `GameState.flags` (`rocket_tier`, `rocket_ready_unix`), checked by the save round trip.
- Done: Launch pad (`automation/launch_pad.gd`) at `Rocket.PAD_POS` behind the yard (visible from the default camera): floating deck on three anti-grav emitters, chasing guide lights, energy clamps, service tower with lift, gangway and umbilicals, energy cells, floodlights, beacons with a rotating light, vapour vents. Level 4 shows a hologram of it. A rocket that lands in a district without a pad stays parked (`world.rocket_parked`) and can take off again.
- Done: Cinematics (`automation/rocket.gd`): launch (establishing, Aurora rides the lift and boards, holo countdown + siren + steam, umbilicals and gangway retract, engine charge, ignition with energy plume `art/shaders/rocket_plume.gdshader`, vapour billows, flash and shake, clamps release, lift-off, climb and arc to a dot, globe flight) and arrival (descent on the plume, touchdown, Aurora flies out). Letterbox, skippable (Space/Esc/B), input lock via `slice.launching`. Sounds: `roar`, `siren`, `charge` in `Audio.gd`.
- Screenshot hooks: `--hub-level=N`, `--rocket-tier=N`, `--rocket-arrive`, `--rocket-shots=T1,T2,... --rocket-shot-wait=S --rocket-shot-name=NAME` (fast-forwards the sequence and saves a frame at each time).
- Polish (rocket2): sleeker tapered hull with a waist, recessed visor with Lumi's C eyes, swept blade wings, legs that fold flush in flight; wispy noise/erosion vapour (`art/shaders/vapour_puff.gdshader`) with a ground-hugging ring at ignition; cinematic cameras use a less hazy, higher-contrast environment and hide the yard bulbs/bunting; `art/vfx.gd` billboard fix (unemitted particles drew as dark discs). Preview renderer: `scenes/rocket_preview.tscn`.
## Update: Lumi's ship, the Seedglider (wt/ship)
- Owner (Nov 7): "Space ship still need much better design ... It gets upgraded and bigger and better over time as we finish planets." The vertical rocket is replaced by an original low, wide manta glider (reference qualities: big swept wings, twin nacelles, faceted cyan canopy, layered plates and greebles, small orange lights, pale hull) in Greenfall's language: satin pearl hull, tangerine accents, THIN cyan lines, Lumi's C eyes on the nose sensor.
- Model: `art/models/ship/build_ship.py` (Blender, scripted like build_aurora.py: lofted faceted hull, bevels, boolean panel seams and slots, layered plates, lift fans, baked AO + edge + cavity vertex colours) -> `ship.glb` + `ship_points.json` (nozzles, fans, hinges). Paint: `art/shaders/ship_paint.gdshader` (clean satin pearl, crisp seams, pearlescent shift, optional edge_wear).
- Modular tiers on one base (`automation/ship_tiers.gd`, `ShipTiers.parts_for(look)`): Mk I compact one-seat glider (skids, twin engines, lift fans) -> II drooping wing extensions -> III bigger engines + new canopy -> IV landing gear + cargo pods -> V (Homeward drive) longer hull, second engine pair, fins -> VI big wings, fold ring, wingtip engines -> VII Homeward: seed vault, core engine cluster, light banners. Look = Homeward drive tier when >= 5, else RocketTiers (Mk I-IV); gameplay semantics unchanged. `--ship-tier=N` overrides the look, `--drive=N` the drive.
- Runtime: `automation/ship_model.gd` (ShipModel; `RocketModel` is now a compatibility subclass so old callers get the ship): canopy hinge, folding gear/skids, main-engine plumes streaming back, VTOL lift-fan jets (`set_lift`), blinking lamps, `for_display(t, engines)` and `face_along(node, dir)` helpers for maps/cinematics.
- Landing pad (`automation/launch_pad.gd`, still `LaunchPad`): octagonal pearl deck on anti-grav emitters, landing circle, chevrons, chasing rim, approach lights, docking locks, boarding lift with a light bridge, service mast with beacon/floods/cells/umbilical; grows with the look (`ShipTiers.pad_scale`). Level 4 hologram shows the pad and a ghost ship.
- Cinematics (`automation/rocket.gd`, same structure/skip/safety/`launching`): launch = canopy opens, Lumi rides the lift and drops in, countdown, fans spool, IGNITION (downwash), locks release, LIFT OFF vertical rise to a hover, gear folds, main engines light, pitch up and fly away; arrival = nose-first fly-in, flare, hover, gear down, set down on the fans, canopy opens, Lumi flies out. The ship parks nose-out along the take-off heading (`Rocket.PARK_YAW`).
- Preview: `scenes/ship_preview.tscn` (`--ship-view=lineup|hero|top`, `--out=`; headless self-check). Tests: `tests/test_ship.gd`.
- Owner (Nov 8): "As the spaceship upgrades it should look cooler, not just bigger": per-tier finish in `ShipModel._make_mats` (Mk I plain satin -> graphite metallic accent panels from Mk IV, glossier pearl, polished trim, brighter thin cyan lines, champagne-gold fittings at Mk VII, idle engine glow rising with tier) and runtime tier pieces (`_build_tier_extras`: spinning lift-fan rotors, trailing-edge and chine line lights, Mk III nose canards + dorsal blade fin, Mk IV landing lights, Mk V nozzle halo rings, Mk VI pulsing fold-ring light, Mk VII pulsing seed vault + vault light spine + light banners). Preview views `lineup` / `pair` / `solo` in a dark studio at equal screen size.
- Ark *Cradle* redesigned by wt/ship in the same language (`art/models/ship/build_ark.py` -> `ark.glb` + `ark_points.json`; `story/cradle_ship.gd` keeps alarm/thrust/ring_speed/dome_world/pod_world/pod_xform/release_pod): faceted manta hull with layered plates, 50 m swept wings with drooping tip fins, faceted cyan bridge canopy, C eyes on the nose sensor, faceted glass seed-vault greenhouse at its heart with the garden inside, fold ring, four nacelles + core engine, ventral docking bay, keel with the six-pod rack. `wake_points()` feeds the Homecoming's waking lights. Previews `--ship-view=ark|ark_below`.
- Integrated with wt/home after the merge ([ship] tags): `SystemProps.add_rocket` builds the Mk VII ship (no torus band), Homecoming flies it nose first (`ShipModel.face_along`), the system map shows the ship at the current look by the current planet and flying the trip arc, the Homeward complex towers/ring and the last-seed bed moved outside the Mk VII pad.
- Earlier note for wt/home (now done): `story/system_props.gd add_rocket` should build `RocketModel.new().build(7)` (or `ShipModel.for_display(7, 1.0)`) without the green torus band, and Homecoming should turn it with `ShipModel.face_along(rocket, dock - start)` instead of rolling a vertical rocket; `ui/system_map.gd` can show `ShipModel.for_display()` (current look) beside the current planet (scale ~0.05-0.1 of a planet).
- Next: in-cockpit Lumi silhouette; per-planet pad dressing; a Mk VII complex at Cradle Returns sized for the 8.7 m pad.
## Update: Steam Deck, controller and performance (wt/deck)
- Done: controllers can now press and back out everywhere: Godot 4.7's built-in `ui_accept` / `ui_cancel` had no pad buttons, so A did nothing on focused buttons and B never closed a screen; Settings adds A / B (`tools/pad_audit.gd` found it). `--pad-audit` (headless) opens every screen and tab (workbench incl. Contracts, Command, globe, codex tabs, pause, all Settings tabs, title menu) and checks focus, D-pad reachability, B closes, A presses; all 28 pass. Workbench card grids (Bots, Hub, Lumi with affordable upgrades) were unreachable with the D-pad (Godot's geometric search misses other cards in a scrolled grid): `ui/focus_grid.gd` wires explicit neighbours. Globe: focus lands on Launch / Re-survey, right stick spins and tilts, shoulders zoom (held).
- Done: pad glyphs. `ui/pad_glyphs.gd` (Xbox / PlayStation / Steam Deck names and badge specs, family from the controller name or Settings > Controls > Button prompts), `ui/prompt_glyph.gd` (vector badges: face buttons, PS shapes, bumpers, triggers, D-pad arms, sticks, View/Menu, keycaps), `ui/prompt_label.gd` ("{action}" templates with keyboard/pad-only spans). Used by Settings, workbench, codex, document view, globe, Command view, pause menu, intro skip, tutorial and first-seed lines; `Settings.glyph()` names follow the family; rebind buttons show family names.
- Done: readability. `ui/readable_ui.gd` floors every Label / Button / RichTextLabel at 12 px (`Settings.MIN_FONT_PX`); handheld screens (Deck, small dense screens) get interface scale 110% on first launch.
- Done: auto quality (`systems/quality_detect.gd`, `systems/quality_probe.gd`): first-launch preset from GPU name/type, OS/arch (Apple Silicon vs Intel Mac), screen, RAM and Steam Deck; a one-time 45 fps probe steps down; Settings shows "Detected: ..."; manual choice wins. Low is lighter (FXAA not MSAA, cheaper shadow filter, no DOF, half particles, lighter litter/junk meshes); FSR when render scale < 100%; optional Mobile renderer via `user://renderer_override.cfg` (restart).
- Done: draw calls (`art/mesh_batch.gd`, city skyline/sidewalks/curbs/fences/kit/props/bodies, garden chunks, butterfly MultiMesh, empty junk batches hidden, shared litter material). Numbers and how to measure: `docs/PERFORMANCE.md`; census: `--scene-stats`.
- Next: measure on a real Deck and an Iris Xe laptop (the container has no GPU); the outposts (~120 meshes) and easter-egg props (~70) are the next batching candidates; a right-stick look sensitivity setting.
## Update: photo mode (wt/photo)
- Done: **Photo mode** (`ui/photo_mode.gd`, `ui/photo_panel.gd`, `ui/photo_filters.gd`, `player/photo_poser.gd`, `art/shaders/photo_grade.gdshader`). Opens from the pause menu ("Photo mode") or the rebindable `photo_mode` action (P / left-stick click). Pauses the world; Lumi keeps animating. Its own camera renders into a SubViewport (main 3D off meanwhile), so captures hold the grade, letterbox and stamp but never the HUD/panel. Capture (C / X / panel button) saves `user://screenshots/greenfall_<date>_<time>.png` at 1x or 2x (supersampled) and toasts the path; `PhotoMode.captured(path)` is the hook for Steam's screenshot library.
  - Camera: orbit Lumi or free fly (25 m radius, kept above ground); FOV, roll, distance, height; smooth on mouse (drag, wheel, Ctrl+wheel), keyboard (WASD, R/F, Q/E, Z/X) and pad (sticks, triggers, bumpers, D-pad; View toggles orbit/free, R3 resets).
  - Lens: depth of field with auto-focus on Lumi or a set distance, blur amount, exposure. Look: 8 filters (Natural, Golden Hour, Dawn Mist, Neon Night, Film, Mono, Holo Blue, Bloom) plus contrast, saturation, warmth, vignette, grain. World: time-of-day override, weather Live/Clear/Haze/Mist (via SkyDirector haze + fog).
  - Lumi: 13 procedural poses (hover, wave, thumbs up, peace sign, laser scan, holding a sprout, sitting on a junk cube, hologram map, happy cheer, low battery, heroic hover, selfie aimed at the camera, curious tilt) and 10 eye options (new `wink` uniform in `bot_face.gdshader`); turn Lumi; show/hide robots.
  - Frame: hide HUD (default), rule of thirds (screen only), 2.39:1 letterbox, small Greenfall stamp.
  - Closing restores pause, mouse, UI layers, robots, time/haze/environment, Lumi's joints/transform/face/process mode. Refused during rocket flights, the intro, Ledger and other cinematics (HUD hidden or camera input taken).
  - Dev: `--photo[=S] --photo-seq="pose=wave|filter=golden|time_override=1|time=0.7;..."` (`--photo-first/--photo-every/--photo-open/--photo-copy/--photo-close`), `tools/pose_lineup.tscn` renders every pose. Test: `tests/test_photo_mode.gd`.
- Not done: pad View+Y chord (View already opens the globe; the pad default is left-stick click, rebindable); camera collision with buildings in free fly; Steam `AddScreenshotToLibrary` call (left to the Steam branch via the `captured` signal).
## Update: Robot Builder (wt/drones)
- Done: every robot has five part slots (Chassis, Head, Mobility, Tool, Topper) on top of its Mk tier (`systems/robot_builder.gd` `RobotBuilder`, data `data/robot_parts.json`). 28 parts: each non-cosmetic part trades one stat for another (treads +20% load -12% speed, quad rotor +18% speed -15% load, big-eye +60% scan -5% work, mist sprayer +25% reach -12% tank, ...); tools are crew-specific. Generic stats map to robot stats in `RobotBuilder.CONCRETE`; `Robot.stat()` multiplies `build_mods`. Scan = chance to spot salvage while working (parts, Settler Fragments, a rare Lucky Clover).
- Sources: craft (bolts + a stored part), research-gated crafts (Swarm Sync, Spray Heads, Haul Routes, Auto-Sort, Salvage Logic, Pollinator Survey), Haggle's builder stall (Trade tab, 3 offers rotating every 8 min of play), contract token shop (Fine Sieve, Jet Nozzle, Propeller Cap, Builder Crate, Settler Fragments), drops (starter Treads + Bobble Plant with the first robot, Lucky Clover). The Settler set (shell, optic, glider; +5% speed +6% work when all three are fitted) needs Settler Fragments + Vintage-or-better parts: the grind.
- Looks: `robots/robot_kit.gd` (`RobotKit`) measures the built body and adds the part meshes (same toolkit and materials as `RobotVisual`; one thin light line per part, sleek on Mk III/IV, painted metal on Mk I/II); custom drives hide the wheels and lift the model (rotor/legs/skirt). `robots/robot_persona.gd`: name tag (name + trait) shown near Lumi, 7 traits (Cautious, Speedy, Chatty, Sleepy, Tidy, Curious, Musical; tiny ±2-4% flavour) with idle animations and beeps.
- UI: workbench tab **Builder** (`ui/builder_panel.gd`): robot list, rotating 3D preview, rename, part slots, the parts that fit (focus/hover previews the part and the stat changes), craft/buy+fit on press, crew presets (save / fit on crew), parts bin, Haggle stock. Gamepad: d-pad + A everywhere, LB/RB tabs.
- Save: builds and traits in each robot's dict; bin, fragments, presets in `GameState.flags.builder`; covered by `tools/save_roundtrip.gd`. Goals `builder_1`, `builder_full`, `builder_preset`; achievements Mix and Match, As the Settlers Made It, Hat Rack. Tests: `tests/test_robot_builder.gd`.
- Dev: `--builder-sample` (stocked bin), `--builder-demo` (showcase builds on the robots in the scene), `--builder-shot [--bshot-cam=x,y,z --bshot-at=x,y,z --bshot-fov --bshot-nohud]`, `--open=upgrades --tab=builder [--builder-robot=N --builder-slot=ID --builder-opt=N]`.
- Next: per-hub kiosk for the stall; Codex Parts page entries for builder parts; trait-aware WREN lines.
## Update: frontier districts (wt/biomes)
- Done: four late-game frontier districts, one extra hub each, reached from the Rockets tab's FRONTIERS section (`data/frontiers.json`, `planet/frontiers.gd`, `planet/frontier_district.gd`, `planet/frontier_view.gd`, `ui/frontier_rockets.gd`). Radius-4 fields, bulkier junk, bales x3-x12, base costs x4-x16, own junk sets, ground textures (sand_01, snow_02, damp_sand), ground shader extras (sand ripples, frost, wet silt), sky/fog grades, landmarks staged ruin -> painted -> white/futuristic with base level.
  - Dust Flats: dunes, half-buried ship, solar farm, wind turbines; sandstorms re-dust unsheltered clean hexes (Sustained hexes shelter neighbours); dry well, slow tanks.
  - Frozen Port: cranes, container yard, frozen harbour; per-hex ice locks junk; heaters (E) and Lumi's beam thaw; greenhouses (E with the seed tool) or Cold-Hardy Seeds for planting.
  - Sunken City: flooded downtown, the city rises as pumps drain ring by ring once 80% of the next ring is skimmed; stranded debris on revealed streets.
  - Cradle Returns: white launch city, gantries, landing pad (7 hexes, must be Sustained) + 70% Growing -> `EventBus.cradle_district_complete(hub_index)` (ark finale hook, see DECISIONS).
  - 8 research nodes (tiers 6-7), 7 native/cold-hardy species, 9 Codex Frontiers entries, WREN lines. Tests `tests/test_frontiers.gd`; save round trip covers frontier state. Balance: docs/BALANCE.md "Frontier districts".
- Next: autoplay support (rockets, heaters), achievements for frontiers, a play-test of frontier pacing.
- Done (wt/biomes2 look pass): heightfield terrain to the horizon per frontier, Dust Flats wrecks (buried containers, tanker, fallen water tower) and solar farm, Frozen Port sea ice and organic ice sheets, Sunken City flood unified with the field water, Cradle launch city (lighter glass towers, paved apron, docking halo over the pad), clearer air (aerial perspective), weathered frontier junk. All frontier boundaries (ice, shoreline, flood edge, field/terrain seam) follow the natural-border warp. Shots: screenshots/biomes2/.
- Next (frontier look): Cradle overview re-shot after the apron/lawn fix; Sunken City near-camera dark patches (likely tower shadows) to confirm; low-poly far mountains in the port.
## Update: Steam readiness (wt/steam)
- Done: `SteamService` autoload (`steam/steam_service.gd`) around the GodotSteam GDExtension singleton; no-op without the extension, without Steam, headless, or with `--no-steam`. Achievements mirrored (API name = id upper-cased) on unlock and on load; 14 lifetime stats (`data/steam.json`); Remote Storage cloud sync, newest `saved_unix` wins (`steam/steam_cloud.gd`), or Auto-Cloud by setting `greenfall/steam/cloud_mode`. App ids in `project.godot [greenfall]` (480 placeholder) + `steam_appid.txt`.
- Done: Demo build: `Demo.is_demo()` (feature tag `demo` or `--demo`), first district only, base capped at level 2, no rockets, end-of-demo screen with Wishlist (`steam/demo_end_screen.gd`), demo saves in `user://saves_demo` (imported by the full game). Export presets `* Demo`; CI builds `GreenfallDemo-*` artifacts.
- Fixed: exports excluded `tools/*`, but `scenes/slice.gd` uses `AutoplayBot`/`DemoScoopInput` from tools/, so exported builds failed to load the game scene. Now only `tools/steam/*` is excluded.
- Store: capsule stage `tools/steam/capsule_stage.tscn`, compositor `tools/steam/capsules.tscn` (logo in the title font, achievement icons), `tools/steam/render_store_art.sh`; Steamworks lists `docs/steam/*.csv`; owner checklist `docs/steam/README.md`; shot list `docs/steam/TRAILER.md`. Dev hook `--no-hud`.
- Next (owner): GodotSteam download (Codeberg is unreachable from the sandbox), app ids, Steamworks config, Apple signing, SteamPipe secrets (see docs/steam/README.md).

## Update: Lumi's story told with animation (wt/story2)
- Done: new ~60 s opening (`story/intro.gd` + `story/space_stage.gd`): the ark Cradle over Verdance (Blender model `art/models/cradle/build_cradle.py`, runtime `story/cradle_ship.gd`), Lumi humming to seedlings in the seed vault, the meteor storm and hull breach, Lumi climbing into a cargo pod with the tray, the pod blown out as the ark sails on, re-entry fire, a chase over the junk city, the crash and a low-battery wake (dim flickering eyes/core, BLOOM CORE 4% readout, WREN explains green light and the plan). Dev: `--intro --intro-from=0..4`.
- Done: Bloom Core charge (`story/core_charge.gd`, tiny `ui/core_meter.gd` on the HUD) with beats at 25% (memory of the ark's garden deck, `story/cine.gd`), 50% (glow brightens), 75% (the ark crosses the night sky), 100% (finale: the ark descends and Lumi greets it). Dev: `--core-charge=F`, `--core-beat=25|50|75|100`.
- Next: real voice/hum audio for the vault scene; show the parked ark from more districts.

## Update: localization (wt/l10n)
- Done: gettext pipeline on Godot's TranslationServer (docs/LOCALIZATION.md). `tools/extract_strings.py` builds `locale/greenfall.pot` (~2,460 strings: ~1,060 from GDScript `tr`/`tr_n`/`TranslationServer.translate`/`# l10n` const tables, ~1,400 from the player-facing fields of 20 data/*.json files), regenerates the pseudo-locale `locale/pseudo.po` (accents, brackets, ~35% longer, placeholders kept) and merges new msgids into every other `.po`; rerunnable, `--check` for CI. PO files registered in project.godot and exported (`locale/*.po`).
- Done: ~900 UI strings wrapped in tr() across ~85 scripts (menus, HUD, workbench tabs, Codex, Command, globe, photo mode, toasts, story beats); data text (codex, goals, achievements, upgrades, research, eggs, events, contracts, robots, parts, frontiers, hub, rockets, bloom, shards, WREN and Ledger lines) translated where shown; toasts, subtitles, Ledger lines and captions translate at the sink too. English-text logic checks now compare translated prefixes; `Robot.status_text()` stays English for logic, `status_label()` is shown.
- Done: Settings > Gameplay > Language (System default, English, Deutsch/Español samples, Pseudo); saved as `[ui] language`; panel rebuilds on change; "System default" only picks complete languages (`Settings.SYSTEM_LOCALES`). Dev: `--locale=xx`, `--l10n-audit` (lists on-screen text that skipped tr(), `tools/l10n_audit.gd`). Test: `tests/test_l10n.gd` (locales load, pseudo/de/es translate, placeholders preserved in every translation, setting persists, UI font has Latin-extended glyphs).
- Fonts: UI font (Godot default Open Sans) covers Latin ext, Greek, Cyrillic; Ledger font Anonymous Pro the same minus a few Latin-B letters; neither has CJK/Hangul (fallback needed for ZH/JA/KO).
- Not translated: 3D world signage (street_dressing shop signs, robot decals), proper names (districts, robot names), dev/log text.
- Next: real translations (DE, FR, ES, PT-BR, ZH-CN, JA, KO, RU), CJK fallback font, a pseudo-locale layout pass on every screen with screenshots, `extract_strings.py --check` in CI.

## Update: translations (wt/i18n)
- Done: complete MACHINE-DRAFT translations, 2,523/2,523 strings each: German, French, Spanish, Brazilian Portuguese, Simplified Chinese, Japanese (`locale/{de,fr,es,pt_BR,zh_CN,ja}.po`, header comment "MACHINE DRAFT ... Reviewed: none yet"; not marked fuzzy because Godot skips fuzzy entries). Plural forms per language (fr/pt_BR: n > 1; zh/ja: one form). `msgfmt --check` clean; `tools/l10n_merge_draft.py` validates placeholders.
- Done: CJK fallback fonts: Noto Sans CJK SC/JP subsets (3.3 MB, OFL) in `ui/fonts/cjk/`, built by `tools/build_cjk_fonts.py`, attached by `ui/cjk_fallback.gd` to the UI and Ledger fonts (locale's font first). Language picker lists all six with native names; all six in `Settings.SYSTEM_LOCALES` with `Settings.system_locale_for()` (de_AT -> de, pt_PT -> pt_BR, zh_Hans_CN -> zh_CN, zh_TW -> en). Compass directions ("north of you") now translated (`LedgerArc.compass_label()`).
- Tests: `tests/test_l10n.gd` checks every locale loads, is complete, keeps placeholders (order of % specs) and the `E   ` prefix, plurals, CJK glyph coverage (has_char), system locale mapping.
- Next: native-speaker review per language (workflow in docs/LOCALIZATION.md, "Reviewing a machine draft"); rarity+part name word order (`"%s %s"`) for Romance languages; HUD/button overflow pass in de/fr; `◈` glyph missing from the UI font; Korean/Russian.
- Done (wt/l10n3, Nov 8): content-drop fill, 240 new strings x 6 languages (Glim, workbench/trash bin, profiles, system map, Tidewell sites, Homeward tech, 44 song titles, five world WREN arcs). All six at 3,842/3,842 (100%); CJK subsets rebuilt. The <=5% allowance in `test_full_translations_complete` can go back to strict.

## Update: translation fill pass (wt/i18n2)
- Done: 467 new strings drafted in all six languages (first-hour polish, Lumi designs, wildlife + Codex Animals + photo trinkets, visual QA, late game: Cradle Mode, Ark Bridge, Heirlooms, Garden Mode, 41 eggs, goals, achievements, WREN lines). 2,968/2,968 per language, still MACHINE DRAFT.
- Done: `systems/l10n_fmt.gd` (`L10nFmt`): reward suffixes (`reward()`, `amount()` with plurals: "+25 cubes", "+1 trinket", "+1.2K cubes"), rarity + part as one msgctxt'd pattern `{rarity} {part}` ("part name"; fr/es/pt use `{part} {rarity}`), research effect lines `+{amount}% {robot} {stat}`. Used by eggs, codex, events, Lumi level, contracts, robot builder, trade, research, bloom, hex levels, decor, outposts, hub, salvage toasts.
- Done: token glyph `◈` -> `◆` (in both CJK subsets' base set, reached by the UI and Ledger fonts); "Patch" -> "Lumi" in the tin robot and glowtail fox collectibles (street sign kept); pseudo.po passes `msgfmt --check`.
- Done: `test_full_translations_complete` is strict again (0 missing; handles msgctxt ids). `tools/l10n_status.py` (coverage table, `--missing xx`, `--export` -> `.l10n_work/todo.tsv`, `--check`); `tools/l10n_merge_draft.py` reads keyed plural/context lines. Tests: tests/test_l10n_fmt.gd.
- Next: native review; Romance gender agreement of rarity adjectives (drafts use one form per rarity); districts on the HUD ("OLD TOWN") stay English by design.


## In progress (Nov 7, 2026): deep dive
Wave 1 helpers (worktrees /home/user/gf-wt/<name>, branches wt/<name>):
- beat: full game beatable end to end (autoplay to the Cradle finale), bug hunt, docs/archive/WALKTHROUGH.md, credits
- wild: wildlife (cats, birds, rats, rabbits, deer, foxes, fish, ducks, frogs, frontier animals), Collection hooks
- first: first-hour polish (tutorial panel, juice, pacing)
- vqa: visual QA sweep (docs/archive/VISUAL_QA.md) and the known visual leftovers
Trailer notes (owner): feature some of the cooler Lumi designs (Bolt, Sprout, Pixel, Nova, Patch) in the trailer, e.g. a quick design-swap montage.
Wave 2 (after merging wave 1): late-game Cradle Mode / Garden Mode + eggs, real translations (de/fr/es/pt-BR/zh/ja drafts), code health (exit crash 134, split scenes/slice.gd), trailer capture. Then merge the PR into main.
If a session ends: commit WIP in each worktree, then resume or merge.
## Update: whole game, beatable end to end (wt/beat)
- docs/archive/WALKTHROUGH.md: the critical path with gates and measured times (fresh save -> Old Town ->
  second district -> Dust Flats -> Frozen Port -> Sunken City -> Cradle Returns -> finale -> credits ->
  Seed Ark).
- The Cradle is the true ending (Verdance Bloom = cradle_returned); finale replays if interrupted;
  end credits roll (ui/credits_roll.gd, docs/CREDITS.md, skippable). Bloom Core charge follows the
  campaign. Goal chain 144 goals to the Seed Ark. Garden ramp at ~1 h (base 3 + Pollinator Survey).
- Autoplay plays the whole game: rocket travel, heaters/greenhouses/thaw, skimmers, Cradle pad; staged
  runs with --save-dir / --stop-at / --game-minutes / --no-travel; milestones in
  screenshots/autoplay_milestones_NAME.json; stuck-robot census.
- Next: re-measure the first hour after merging the first-seed pacing (first helper); tune frontier
  costs (Frozen Port went quickly once upgrades were maxed); Data is in surplus after the Dust Flats.

## Update: first-hour polish (wt/first)
- Done: restart checklist rewritten (`story/tutorial.gd`): six steps, one thing each (scoop, press, pick up,
  scale, workbench, finish the hex), shown as a compact glass card (`ui/checklist_card.gd`, inside the goal
  column; step dots, amber key glyphs, a hairline progress bar) that ticks green per step and fades out after
  "Lumi is back on the job". Goal rows stay hidden while it runs. In-world pointer (`story/tutorial_marker.gd`):
  an amber chevron and ground ring on the nearest junk, Lumi's hopper, the bale, the scale or the workbench,
  plus an edge arrow when off screen; the hex step points at the nearest remaining piece. The first-seed hints
  reuse the card (plant, then water).
- Done: juice (`art/feel_fx.gd`, new Vfx `sweep`/`pillar`, new sounds confirm/thunk/tick/sweep in Audio):
  gentle one-octave scoop combo ladder (`Audio.play_ladder`); bale press squash and stretch + thunk + small
  shake (CameraRig honours Reduced motion) and the bale pops out squashed; sale cubes fly from the scale into
  the counter, which counts up as they land (`ui/coin_flight.gd`, `CurrencyCluster.in_flight`); upgrade
  two-note confirm and Lumi shows off the install after closing the bench; first-robot rollout (light beam,
  rings, spring-in, "NEW CREWMATE"); hex reveal dust/glint sweep riding the ground ripple, extra chord and
  sweep on the first hex.
- Done: no HUD/world flash between the title fade and the intro (black cover until the intro overlay is up);
  gameplay camera snapped behind Lumi under the intro's fade-out.
- Done: early pacing and the scarce seed trickle: see docs/BALANCE.md "First hour".
- Dev: `--tutorial-step=N`; `--first-demo=bale|sale|robot|reveal` (optionally `--demo-lead=S`) freezes the moment at
  its peak for screenshots. Tests: `tests/test_first_hour.gd`.
- Next: the autoplay bot never uses the Builder (stalls on `builder_1`); the HUD context line under the
  prompt gets long over outposts (hex level + next + outpost note) and sits close to the level bar.

## Update: late game and post-game (wt/late)
- **Cradle Mode** (prestige / New Game+): `systems/cradle_mode.gd` (static `CradleMode`, booted by the
  `CradleBoot` autoload before any save is read), `systems/world_gen.gd`, `data/cradle.json`.
  - A profile (`user://saves/profile.save`) holds the worlds, the current world, Starseeds and Heirlooms.
    Each world has its own save slot: Verdance stays slot 0 and is always one Travel away.
  - New worlds: fresh planet seed, one of five world types (Ice Moon, Desert World, Ocean World, Marsh
    World, Rust World: biome thresholds, water share, town count and town names via `PlanetData.mix`),
    two modifiers each (Heavy Rain, Long Nights, Rich Salvage, Thin Soil, Tailwinds, Wild Bloom, Heavy
    Junk), their own ground look and a landing town chosen to be dry. They start ruined, with the
    Heirloom kit, an arrival card (`ui/world_banner.gd`) and the restart checklist.
  - Starseeds come from a world's Seed Ark waves, Bloom milestones, Thriving hexes, the Cradle and
    level-5 bases; banked on the Ark Bridge and when leaving (each world only pays what is new).
  - 10 Heirlooms (stat multipliers through `Economy.stat` -> `CradleMode.stat_mod`, or a starting kit:
    cubes, Data, seeds, waiting robots, known research).
  - **Ark Bridge** (`ui/ark_bridge.gd`, Pause > Ark Bridge after the finale): world list with travel,
    "Seed a new world" with a preview, Heirloom shop. Pad friendly.
- **Garden Mode** (`systems/decor.gd`, `art/decor_props.gd`, `ui/garden_placer.gd`, `data/decor.json`):
  H or Pause > Garden Mode, after the finale or at base level 5. 10 decorations (path, flower bed,
  planter, bench, lamp, bird bath, fountain, Settler statue, Lumi sculpture, WREN kite) on a 1 m grid on
  clean ground; place / rotate / cycle / pick up (refunded, so moving is free). Charm raises that
  district's plant growth (0.4% per point, max 8%). Wildlife hook: group "decor", metas `decor_type`
  and `decor_wildlife`; `Decor.liked_by(tree, kind)`.
- **Easter eggs 29 -> 41**: four frontier-only (Sand Piano, Snowbot, Message in a Bottle, Welcome
  Home), five general (Crossword, Hopscotch, Last Balloon, Return to Sender, Patient Tree), one wild
  (Listening Dish), two on new worlds only (Not the First, Heirloom Tin). `story/egg_props_late.gd`;
  Codex Curiosities gains Frontiers / Other worlds groups; WREN lines for each.
- Goals: 12 appended after the Seed Ark (156 total). Achievements: 12 more (86).
- Dev: `--post-finale`, `--world=N`, `--heirlooms=id:lv+...`, `--starseeds=N`, `--sample-worlds=N`,
  `--open=ark|garden`, `--garden-type/--garden-cell/--garden-cam`, `--decor-sample`, `--new-world[=S]`,
  `--no-banner`, `--late-save-after=S` (systems/late_director.gd). Autoplay: `tools/autoplay_late.gd`
  decorates, buys Heirlooms and seeds a new world, then marks `w2_*` milestones.
- Tests: `tests/test_cradle_mode.gd`, `tests/test_decor.gd`, `tests/test_late_eggs.gd`; save round trip
  covers decor, a second world, the profile and travel both ways.
- Next: per-world WREN story beats; a title-screen world picker; Steam Cloud for profile.save; a
  stronger visual identity per world type (sky tint, skyline); wildlife reacting to decor (wt/wild).



## Owner design (Nov 7): the solar-system campaign
The main campaign is a fixed solar system: Verdance plus ~4 handcrafted planets in order. Rocket tiers past Mk IV
(Orbital, Interplanetary) unlock the next planet. Lore: the Ledger corporation strip-mined the system and left
it to die under its trash; each planet reveals more. The game ends when every planet is clean: Lumi returns to
Verdance, builds a big launch base, gives the rocket a final "Homeward" upgrade, plants the last seed and launches
home (reusing the launch sequence, ark finale and space stage), then credits. Random Cradle Mode worlds become
optional post-game. Owner: wt/home (progression, story, ending) + wt/worlds2 (planet looks, 3 save profiles).
Binary star canon (owner): one solar system with TWO suns seen from every planet (warm yellow-white primary,
smaller orange-red companion), sized/lit by orbit distance (Ochre closest, then Verdance, Tidewell, Anvil, Rime
farthest). Source of truth: data/solar_system.json + systems/solar_system.gd (wt/home). Travel UI: a 3D
solar-system orrery that zooms into a planet's globe to pick the hub (wt/home).
- Audio (wt/sound): done. Per-planet music (`Audio.set_planet_theme(id)`, `Audio.set_restoration(0..1)`):
  2-3 composed tracks per planet with motifs, grooves and restored variants (`audio/music_tracks.gd`),
  two upbeat Verdance cleaning tracks, rotation with silence gaps, activity-driven energy; planet
  ambience beds with restored layers (`audio/ambience.gd`); the "homecoming" mood (Greenfall motif,
  first heard as the intro sting); WREN ducking, Master limiter, Ambience bus under SFX; radio API
  `Audio.play_track(id)` / `stop_track()`. See docs/AUDIO.md. Needs wiring on the planet branches:
  call `set_planet_theme` on planet load, `set_music_mood("homecoming")` in the ending, and
  `Audio.loop("hover_spray", x)` while Lumi hovers over water. Next: owner listening pass.
## Update: each world its own look, story and save sync (wt/worlds2)
- **World looks** (`systems/world_look.gd`, `data/world_looks.json`, `planet/world_look_view.gd`): each
  Cradle Mode world type has its own sky grade (over the planet haze, easing off as the district is
  restored but keeping its identity), a sky body (`planet/sky_body.gd`, `art/shaders/sky_body.gdshader`:
  a ringed gas giant over the Ice Moon, twin moons over the Desert, a big tide moon over the Ocean, a
  shattered moon with a debris ring over the Rust World; the Marsh mist hides the sky), a city tint and
  weathering overlay (`art/shaders/world_weather.gdshader`: frosted, sun-bleached, coastal, overgrown,
  corroded), yard dressing (drift colour, bleached cloth, puddles) and a landmark
  (`planet/world_landmark.gd`: seed silo, solar tower, surge barrier, overgrown cooling tower, gantry
  crane; ruined parts until base 3, thin trim lights from base 3, mended from base 4). Modifiers show:
  Long Nights darkens nights (`SkyDirector.night_dark`), Heavy Rain doubles yard puddles, wets the junk
  and thickens the fog, Rich Salvage gives the junk a metallic shine. Verdance is untouched.
- **Save profiles** (3 slots, `user://saves/p1..p3`; `SaveManager.profile_slot/profile_dir/set_profile/
  delete_profile`, `systems/profile_slots.gd`): each has its own worlds, Heirlooms and progress; settings
  are shared. Pre-profile saves move into p1 on first start (`SaveManager.migrate_to_profiles`).
  Title > Profiles (`ui/profile_picker.gd`): per slot name, play time, planets, current planet and
  district, Bloom %, cubes / seeds / parts; Continue (then the planet list, `ui/world_picker.gd`, when
  the profile has more than one), New (confirm), Rename, Delete (confirm). Pad focus grid; cancel backs
  out. `CradleMode.select_world` points Continue at a planet (an unplayed one lands fresh).
- **Planet hook for the fixed solar system**: `WorldLook.planet_id()` (a world record's "planet"/"look"
  key), `data/world_looks.json` "planets" maps planet ids onto look types (with overrides), and when
  `data/planets.json` lists a planet with an env script (default `planet/planets/<id>/env.gd`),
  `WorldLookView` instances it and calls `apply(world, field, kind)` (kind city | wild | frontier;
  optional `set_progress(progress, hub_level)`); the env then owns the art (no generic landmark or sky
  body unless the look says keep_landmark / keep_sky_body); grade, tint and weathering stay data-driven.
- **WREN per world** (`systems/world_story.gd`, `data/wren_lines.json` `world_<planet or type>_<beat>`):
  arrival, two memory notes revealing what the Ledger did to that world (strip-mined, pumped dry,
  dredged, poisoned, its ships broken), halfway and restored, clear over the ark's
  relay (`Wren.say(..., stage_override)`), remembered per world save (`flags.world_story`).
- **Steam Cloud**: `profile.save` is stamped with `saved_unix` and uploaded on every write, so newest-wins
  sync covers it with the world slots (docs/steam/README.md updated for both cloud modes).
- **Binary sun on every planet** (owner rule; `planet/binary_sun.gd`, `art/shaders/sun_disc.gdshader`, made
  by SkyDirector, so Verdance and frontiers too): the PhysicalSky draws the warm primary (scaled by its
  size), the cooler companion gets its own disc with a thin halo at a fixed separation (they rise and set
  together) and an unshadowed warm fill light. Sizes and energies come from `SolarSystem.suns_for(planet)`
  (home's systems/solar_system.gd + data/solar_system.json) when present, else the canon defaults.
- Steam Cloud covers every profile folder under a per-profile prefix (`p2_slot_0.save`); unprefixed cloud
  saves from older builds are adopted into profile 1.
- Dev: `--world-mods=heavy_rain+long_nights` (shots), `--menu=profiles|worlds --sample-worlds=N` (title).
- Tests: `tests/test_world_look.gd` (look selection, planet mapping and env hook, modifiers, easing,
  landmarks, sky bodies, WREN beats and lines, picker focus and selection, profile cloud stamp) and
  `tests/test_profiles.gd` (migration, isolation, New/Delete/Rename, summaries, focus grid, cloud
  prefixes); round trip checks the world look, the WREN thread, the profile stamp, migration into p1
  and two profiles kept apart.
- Next: wildlife and plants per world type (snow hares, dune lizards); per-world music tint; the world
  picker could show a small render of each world.

Music (owner, Nov 7): music is frozen as-is; do not spend more time composing. The owner may source different
music later, so keep tracks swappable (Audio.play_track ids). SFX should stay satisfying (pickup, bale, sale already
tuned in the first-hour pass); no new SFX work unless a bug.
## Update: restored ground turns green (wt/green)
- Root causes of "restored districts look brown": (1) the Poly Haven grass ground textures
  (sparse_grass / leafy_grass) are olive-brown and tan, so even life 1.0 rendered tan under AgX;
  (2) the plant files are whole rows of variants (and their LOD copies) merged into one mesh, then
  decimated to ~1500 tris, so each slot showed a thin smear of life-size 20-40 cm clumps; (3) most of
  a city hex is road, which never changed; (4) only ~15-45 plant slots per 10 m hex.
- `plants/meadow.gd` + `art/shaders/meadow.gdshader`: living ground cover placed once over lots,
  sidewalk fringes and kerb verges (~8-11k grass tufts, ~2-3k flower clumps, ~3.4k row sprouts at
  High), grown entirely in the vertex shader from the field's life texture (R life, G hex level, B row
  angle) at the same warped position as the ground, so the edges follow HexField.border_warp and
  nothing is rebuilt on the CPU. Thriving hexes add shrubs, ferns and small trees (real plant models).
  Planted = dark tilled soil in furrows (ground_pbr) with sprouts on the crests; Growing = young grass
  patches; Sustained = closed sward + flowers; Thriving = dense meadow, flower carpet, shrubs/trees.
- Ground: grass recoloured to rich greens (`grass_mat`), tilled rows, restored streets get clean
  grey asphalt, grass verges from the kerbs and moss in cracks. Life texture is RGBA8 (filterable
  everywhere) and uploads once per frame.
- Garden plants: one variant per slot (`plants/plant_parts.gd`), `plant_scale` 1.4 in plants.json.
  Butterflies 1.8x.
- Dev: `--restore=N[,level]` / `--restore-ramp` / `--restore=lake[,level]` (real planted slots,
  life, part-watered plants, Drips + a Seedling), `--green-cam=hid,dist,pitch,yaw`,
  `--garden-report[=S]`, `--no-meadow`. `--future=N` now uses the same realistic growth.
- Ledger intercepts: compact top-left card, short, no footer, hidden in Command view, photo mode,
  cinematics and with the HUD hidden (the relay cinematic's own lines still show). Header text is
  now "INTERCEPT // LEDGER" / "LEDGER // AMENDED" (new msgids: re-run tools/extract_strings.py after
  merging with the translations branch).
- Duck egg ("Duck on Duty") used the merged fire_hydrant file (clean + aged hydrants plus caps):
  now one aged hydrant. The --fauna-look=duck shot needs a green shore: use `--restore=lake,5`.
- Next: per-variant garden batches raise draw calls (~130 batches with all species); a merged
  per-chunk garden mesh would cut it. Grass density by quality preset should be checked on real GPUs.
## Update: walkable planet (wt/orbit, Nov 8)
- Done (merge now): `planet/world_bounds.gd` (`WorldBounds`, one `[orbit]` hook in scenes/slice.gd): Lumi can't fall off a district: soft wall 3 m inside the ground square (WREN hint), hover-and-fade rescue onto the nearest walkable ground when Lumi is outside or under the ground, robots and loose cubes put back. `--edge-test` (headless PASS/FAIL), tests/test_world_bounds.gd.
- Prototype (owner review first, not rolled out): `--orbit` loads `planet/orbit/orbit_world.tscn`: Verdance's 40,962-cell survey globe as one walkable sphere (R 920 m, 5.8 km around, 21 min on foot): streamed ground chunks with collision, a far shell, per-cell state texture, junk ring around Lumi, radial-gravity walker (PatchModel), parallel-transported camera, local sky/sun, hub sites with beacons, robots on the hex graph, data-only far crews. Dev: `--orbit-walk[=deg] --orbit-lap-quit` (lap report), `--orbit-view=ground|low|mid`, `--orbit-presim=MIN`, `--orbit-trail`, `--orbit-pieces=N`, `--orbit-hubs=N`, `--orbit-hex=M`. Tests: tests/test_orbit_globe.gd. Renders: screenshots/orbit/. The rollout plan is in the orbit report (coordinator).
- Done (orbit view, Nov 8): the far shell is now a **big-hex map** (`planet/sphere/sphere_shell.gd` + `.gdshader`): one flat-coloured hex per level-5 cell (10,242 hexes, ~16 ground hexes each) with a thin outline that fades when hexes get tiny on screen. Each big hex shows the share of its ground hexes that is junk / cleaned / green (planted -> restored) / water, in a per-biome palette, refreshed every 0.5 s as cells change, so the planet visibly changes from orbit while crews clean and plant. Cities (PlanetData.city) are slate-blue clusters with amber outlines and warm lights; hub sites glow cyan. Mid view: closer camera (`--orbit-mid-dist=2.2` radii), atmosphere rim, city name + hub labels (`--orbit-nolabels`). Fix: `Settings.apply_quality_to_tree` was overwriting the orbit fog with the flat-world density (5x thicker), which turned Command view into grey haze; the orbit re-applies its own fog after it. Tests: tests/test_sphere_shell.gd. Renders: screenshots/orbit/.
- Open: some start-base boxes stand in the lake west of the home hub (Command view); the sky is black in the ground views.

### Planet Rime environment (wt/p_rime)
- Done: `planet/planets/rime/` (`RimeEnv`, entry `apply(world, field, kind)` plus `dev_hub`, `prepare_field`,
  `dress_view`), registered in `data/planets.json` (read by `planet/planets/planet_envs.gd`). Own sky shader (black-blue
  thin air, two small distant suns, stars by day, ringed gas giant, faint aurora), ice heightfield to the crater rim
  (glassy ice, pressure ridges + slabs, glowing crevasses, drifts, mesas), borehole + headframe, core-drill
  derricks, frozen geysers, ice spires/arches; restored: hot springs thaw, moss, flowers, ice-lanterns, greenhouse
  domes, warm borehole. Junk set `rime_biome.json`; field ice sheet via `ground_pbr` `frontier_fx.w`.
  Dev: `--planet-env=rime` (`--rime-cam`, `--rime-nohud`, `--rime-restore`). Shots: screenshots/planet_rime/.
- Next (home): call the entry points when a Rime district loads; swap the fallback suns for
  `SolarSystem.suns_for("rime")` (already read when `systems/solar_system.gd` exists).

## Update: loading screen, readable subtitles, a better ark and pod (wt/intro2)
- **Loading screen** (`ui/loading_screen.gd`, autoload `Loader`; `scenes/boot.tscn` is the main scene):
  covers startup, New Game / Continue, back to title, rocket hub travel and world travel. Threaded
  load (`ResourceLoader.load_threaded_request`), then the scene is instanced (the district still builds
  synchronously in `_ready`, ~9 s headless: the bar holds at "Setting the scene"), then
  `systems/shader_warmup.gd` draws every spatial material of the new scene once on tiny quads in front
  of each viewport's camera for 5 frames, then it fades out. A Pixel-design Lumi (red/white, pink-red
  glow) hovers along the bar scooping a line of garbage into its hopper.
  Use `Loader.goto(path)` / `Loader.reload()` instead of `change_scene_to_file` / `reload_current_scene`.
- **The purple screen** was the project's default clear colour, `Color(0.55, 0.45, 0.7)`, visible while
  the first scene loaded and compiled with nothing drawn. Clear colour and boot splash are now
  near-black (no splash image) and the loading screen draws from the first frame.
- **Subtitles** (`ui/subtitles.gd`): one line at a time, bottom centre on a dark pill. Each line is
  fully visible for 55 ms/char + 1.2 s (min 2.5 s), then fades, 0.45 s gap; long lines split into
  one-line chunks at sentences/clauses. WREN, narration, cinematic captions (`Cine.caption`) and the
  Ledger (`LedgerUplink` now wraps the same line, red LEDGER tag) all use it. In cinematics (HUD
  hidden) it drops into the letterbox bar above the overlays. Glitches are purposeful (owner): readable
  text only flickers/scrambles for ~150 ms as it appears; `[glitch]...[/glitch]`, `[REDACTED]` and `█`
  spans glitch heavily the whole time; hostile Ledger lines get short whole-line jitter bursts.
- **Intro** (`story/intro.gd`): all lines in `Intro.lines()`; every beat waits for its lines; slower
  camera moves and ship glides; ~115 s unskipped (was ~55). Snappy wake-up blink flutter. The intro
  waits for the loading screen before starting. `--intro` prints the tightest subtitle margin.
- **The ark** (`story/cradle_ship.gd`, procedural, same API + `release_pod(k)`): broad flattened
  teardrop hull, layered upper deck with a big glass seed-vault dome and garden, keel with a six-pod
  rack, spinning greenhouse ring, two solar wings, five-bell engine cluster, chasing running lights.
  The old Blender glb (`art/models/cradle`) is no longer used.
- **Escape pod** (`story/escape_pod.gd`, `Intro.build_pod()` delegates): one lathed shell with the door
  cut out of it (no overlapping faces), jamb, cabin lining, porthole, beacon; `open_door()` = seal pop
  with steam from the seams, gravity drop into a ramp, settle, warm light spill on the ground.
- **Pod = Seedglider family** (owner): ten-facet shell with sharp chines, swept graphite fins with
  tangerine tips and orange running lamps, cyan glass porthole, thin cyan line, the ship palette;
  uses `art/shaders/ship_paint.gdshader` (wt/ship) when present, else clear-coat StandardMaterial3D.
  The ark's cargo rack holds six of these pods; the intro's pod leaves rack slot 2 exactly where it
  hung (`CradleShip.pod_xform(k)`), falls, lands in its crash pose and opens with a lean-corrected ramp.
- **Crash site** (`story/crash_site.gd`): scorched furrow along the approach, thrown-up clods, two hull
  shards, the pod sunk and leaning, a light smoke plume (one CPUParticles3D), a torn panel with
  flickering wiring, spark bursts and stuttering seams. Mends with upgrades (no new save state):
  first upgrade = sparks stop, panel bolted back, faint smoke; 4 upgrade levels = repaired, clean paint,
  calm beacon (`CrashSite.stage_for_upgrades()`).
- **Playtest #2** (owner): Space / pad A pauses and resumes the intro and the Bloom Core memories
  (`story/story_pause.gd`, freezes Engine.time_scale); Esc / B skips. The Codex has a "Watch the story"
  button: `Intro.replay()` plays the whole intro with a temporary pod and puts Lumi, the camera and the
  real crash site back afterwards (no save change). Repair stages read clearly: torn panel with live
  wiring, then a bolted tangerine-studded patch, then a clean plate with a cyan line, a calm cyan halo on
  the ground and blinking fin lamps.
- Previews: `res://scenes/story_preview.tscn -- --view=ark|pod|crash|loading|introframe --out=...`.
- Tests: `tests/test_subtitles.gd` (rule for every intro line, chunking, glitch spans, one line at a time),
  `tests/test_crash_site.gd` (pod parts, door angle, repair stages).
- Next: split the district build across frames so the loading bar keeps moving during it; pre-build
  the intro's SpaceStage behind the loader (its first frames compile on the intro's black fade now).

## Update: hex globe foundation (wt/sgrid, Nov 8)
- Done: `planet/sphere/` standalone module for the walkable round planets (used by wt/orbit's `--orbit`): `SphereGrid` (Goldberg hex globe, GeoSphere-compatible stable ids, O(1) point lookup, chunks of ~256 hexes, disk cache: level 7 = 163,842 hexes builds in 1.2 s, loads in 30 ms), `SphereTerrain` (true-scale noise terrain, per-cell elevation layer, `reserve_site` tangent-plane hub pads with a surface-aligned transform), `SphereCells` (packed per-hex state + state texture), `SphereStreamer` (WorkerThreadPool chunk builds, LOD 0/1/2 to the horizon + far shell, collision near bodies only, near rings for junk). Recommended size: level 7, hex circumradius 10 m, R 1840 m (table in sphere_grid.gd).
- Dev: `--sphere-demo` (`--sphere-cam=orbit|high|skim|ground`, `--sphere-outlines`, `--sphere-lod-tint`). Tests: tests/test_sphere_grid.gd.
- Phase A (Nov 8, wt/orbit, behind `--orbit`): the real Lumi on the globe. `Patch.enable_sphere()` + SphereMotor (hover, radial gravity, x4 boost, jump, camera-frame input); scoop real junk (`planet/orbit/sphere_field.gd`, `sphere_junk_view.gd`), bales fall with radial gravity, carry and cash at a Depot on the start site; game HUD; Command view (B). Real day and night sides: two suns fixed in space, the planet turns every 24 min (`--orbit-day`, `--orbit-time`). Checks: `--orbit-cash --orbit-cash-quit` PASS, lap with Patch 11.58 km PASS (0.22 m), tests/test_sphere_field.gd. Owner decisions in docs/DECISIONS.md; phases B-F as helper briefs in docs/archive/ORBIT_ROLLOUT.md.
## Update: first minutes, objectives and HUD readability (wt/onboard, Nov 7)
- Done: **why Lumi cleans**. Right after the intro WREN gives the plan in four short lines (`data/objectives.json` "brief"): pod and relay dead, junk pressed into cubes powers the base recycler, power rebuilds the base and builds robots, green charges the Bloom Core so Lumi can call the Cradle. Then one **story objective** at a time on a card above the checklist (`story/objectives.gd`, `ui/objective_card.gd`), each with a one-line why: Power the base: sell 3 bales > Clean a hex > Build your first robot > Send your robot to work > Build a Haul Bug > Plant the first seed > Rebuild the base: level 2 > level 3 (opens the Requests board). Goal rows fold while an objective runs (G shows them). Old saves skip the brief and catch up silently.
- Done: "Clean this hex completely" is gone from the checklist (its last step is the upgrade); the **Clean a hex** objective outlines its target hex on the ground (`story/objective_hex.gd`): marching-squares contour of the warped hex (`HexField.border_warp`, so it follows where the junk ends), a thin additive line with a faint inner wash and a slow running light, cyan warming to green as it clears, and the hex's % floating above. The last 30% gets the amber pointer at the remaining pieces.
- Done: the detector's "SIGNAL %" reads **BURIED PART** and stays quiet during the restart checklist; the first time it picks up a part WREN explains it (plus a hint toast).
- Done: **HUD readability**: HUD theme with a heavier font and a denser halo (`ui/hud_readable.gd`); key hints are a dark pill with key caps at 15 px (`ui/key_hints.gd`), shown for the first 10 min / during the checklist / Full HUD, and the full key list while Tab is held away from the workbench (the "needs a workbench" toast shows once) and in the pause menu; notifications get a soft fading backing; the context line is 14 px and brighter.
- Done: the **Requests board opens later**: base level 3 or 45 min of play (`data/events.json` `unlock_hub_level` / `unlock_play_s`, `Contracts.unlocked()`), with a WREN line and toast; the workbench tab is hidden until then. Saves that already used the board keep it.
- Dev: `--objective=N`, `--objective-clean=F`, `--near-part`, `--hints-full`, `--requests-unlocked`, `--detector-on`. Tests: `tests/test_onboard.gd`; the round trip checks the objective flags.
- Done (playtest 2): a **purple waypoint** (`story/waypoint.gd`: a soft light beam on the target, a ring at its foot, a short flowing chevron trail on the ground from Lumi) points at the current objective's place (the scale with a bale in hand, the workbench for builds and base levels, the greenhouse once WREN hears the seed tin) and, after the objectives, at the current goal's (the next memory shard or the hex hiding it, the scale, the workbench, a buried part). "Read a memory shard" is now "Find a memory shard". The hex Lumi stands in gets a dimmer laser border (same outline as the objective's; contours are cached), replacing the straight amber focus line in the ground shader. The HUD context line always shows the hex % (or "OLD TOWN BASE" on the hub). The "LM-1 online" wake toast is gone (the brief and the card replace it).
- Done (owner story direction): **WREN needs a signal**. In the crash WREN (the Cradle's caretaker AI, Lumi's friend) sends one last two-line message that breaks up (`[glitch]` tag for the subtitle component), then is silent until the **Signal Tower** in the yard is rebuilt (`story/signal_tower.gd`, `data/signal_tower.json`, at (3.4, -6.6), E to build/boost; tiers cost 50 cubes / 900 + 60 parts / 6000 + 300 / 30000 + 1200). Tier = relay signal 25/50/75/100% (HUD district block: "WREN SIGNAL"), WREN's clarity (`Wren.stage()`: tier 1 crackly, 2 clearer, 3+ clear) and releases story lines she couldn't send (`Wren` gate between `line_started` and the new `line_out`; up to 6 wait in `flags.wren_backlog`). Chatter (non-important `say()`) is a third as likely and at least 150 s apart. Objectives "Rebuild the signal tower" (2nd) and "Boost the signal tower" (after base 2). Old saves get tier 1-3 from their old WREN stage. The autoplay bot builds it. Dev: `--signal-tower=N`.
- Open: intro2's crash cinematic still has its own WREN wake lines (story/intro.gd `_wake`); they should shrink to (or become) the one last message. Camp: please keep (3.4, -6.6) free (~3 m around) for the tower.
- Note for "buddy": the outline is the base layer; the light-bot's per-piece highlighting goes on top.
- Next: the objective lines name the "Bots" and "Hub" workbench tabs; if ui2's workbench rework renames them, update `data/objectives.json`.
## Update: Glim, the lantern bot, and brighter nights (wt/buddy, Nov 8)
- Done: **nights** (`planet/sky_director.gd`, `SkyDirector.night_lift()`): early nights get more moonlight (a floor even when the moon is low), ambient and exposure; the sky stays dark and starry. Full lift until Glim is found, 0.65 after (never off). `--night-classic` turns it off for before/after renders. **Clock**: until Glim is found days run at 0.6x and nights at 1.5x (`Glim.clock_mult`, data/glim.json "clock"), so ~70% of the first cycle is day.
- Done: **Glim** (`systems/glim/`: `glim.gd` rules/state in `flags.glim`, `glim_bot.gd` body + one OmniLight (shadows only on High+), `glim_scan.gd` scanner, `glim_director.gd` wiring; one hook in `scenes/slice.gd`). Found in the junk after 5 min played + 25 pieces scooped (the next scoop), or at the first dusk. Follows Lumi at shoulder height with a damped spring, bob and blinks; lantern full at night, a faint glow by day.
- Done: **hex scanner**: tap `glim_scan` (F / LT) for a ring pulse over Lumi's hex; every piece left gets a small floating gem marker (one MultiMesh, per-instance colour, pops as the ring passes, ~4.5 s). Pieces too heavy for Lumi's lift are amber: `GlimScan.too_big` uses `Patch.can_lift_piece(pid)` or `Economy.can_lift_vol(vol)` when the pace helper adds one; until then everything is cyan.
- Done: **upgrades** (data/glim.json, cubes/parts/seeds only): Lantern (range/energy, 3 tiers), Hex Scanner (cooldown, then neighbour rings), Auto-Scan (pulse every 20/12/7 s while the hex has junk), Tidy Tug (gentle magnet for tiny pieces, needs Lantern 2 + Scanner 2). **Looks**: 5 shells, 5 glows, 5 tops (antenna, sprout, beanie, halo); locked ones show "???" + hint. Hold `glim_scan` opens the Glim panel (`ui/glim_panel.gd`; pauses). If `CosmeticTargets` (wt/style) is merged, Glim registers his looks editor there by name (`GlimPanel.GlimLooksEditor`).
- Dev: `--glim`, `--glim-tiers=light:2,scan:3`, `--glim-look=shells:sunset,tops:beanie`, `--glim-scan[=S]`, `--glim-open[=S]`, `--glim-cam[=dist]`, `--night-classic`. Tests: tests/test_glim.gd; round trip checks `flags.glim` and the bot.
- Next: put a Glim entry in the merged Locker / workbench once ui2 and style land (the panel is self-contained today); let the autoplay bot buy Glim tiers; amber markers need the pace helper's lift rule.
## Update: escape pod hero pass, loading-screen street, title cinematic (wt/pod2)
- **Escape pod** (`story/escape_pod.gd`, paint `art/shaders/pod_paint.gdshader`): a sleek twelve-facet
  teardrop on a flared thruster skirt (four bells, tangerine lip), a raked faceted glass canopy over
  the door with graphite frame bars, three swept graphite fins that double as landing legs (tangerine
  tips, cyan leading-edge lines, orange running lamps), dark panel seams, cyan seams, raised plates,
  vent grilles, RCS nubs, grab rails, a mast beacon, and a big porthole in the door with Lumi's C-eye
  glyph. Seedglider palette; the paint is a satin pearl clear-coat with a re-entry heat-tint gradient
  (straw, bronze, blue-violet, soot at the base) driven by one `heat` uniform. Same model in the ark's
  rack, the intro fall and the crash site.
- **Condition** (`EscapePod.set_condition` / `animate`, driven by `CrashSite` from the upgrades
  already bought; nothing new saved): 0 crash-damaged (heat-tinted and sooty, cracked canopy and
  porthole, a torn panel over live wiring with a swaying dangling cable, stuttering seams and glyph,
  sparks, smoke); 1 patched (bolted steel plates, strobing fin lamps, faint smoke); 2 restored
  (`REPAIR_LEVELS` = 4: clean pearl and tangerine, lit fin edges, a soft pulsing hover glow and light
  under the skirt); 3 planter-beacon (`PLANTER_LEVELS` = 14: a ring of seedlings round the skirt and
  a soft green beacon beam).
- **Loading screen** (`ui/loading_vignette.gd`): the 2D bar art is replaced by a small 3D street in
  the game's look (real ground material and junk meshes, one warm light, fog, soft edges) where red
  Lumi (`LoadingVignette.make_lumi()`, the Pixel colourway; swap in the hero helper's red Lumi there)
  glides along as the bar fills and beams up each piece. Built on first use, never headless
  (`--loader-2d` keeps the old 2D bar).
- **Title screen** (`ui/title_cinematic.gd`, hooked from `ui/main_menu.gd`): a 72 s loop: high over the
  junk-covered district, over the crash site (damaged pod smoking and sparking), down to Lumi, who
  cleans the clearing piece by piece (beam, the piece lifts and vanishes, a hop), then up again.
  Low preset: fewer pieces. Dev: `--title-t=S` start time, `--title-hold` freeze the camera.

## Update: Glim in the workbench (wt/buddy2)
- Done: workbench Upgrades tab has a "Glim" section (`ui/glim_bench.gd`, BenchRows, hidden until Glim is found); the Locker lists every unlocked CosmeticTargets bot after Lumi (`ct:<id>` entries in `ui/locker_panel.gd`), so Glim's looks are edited there. Hold F still opens the Glim panel.
- Done: amber scan markers use Pace's lift rule (`GlimScan.too_big` -> `Pace.can_lift(field, pid)`).
- Done: the autoplay bot buys Glim's Lantern and Scanner when affordable (1.5x margin); found at ~5 min.
### [planet-tidewell] Tidewell (Ocean World) environment
- Done (wt/p_tidewell): `planet/planets/tidewell/` (env.gd entry `TidewellEnv.apply(world, field, kind)`, plus
  static hooks `prepare` / `field_water` / `post_generate` that the slice calls while the field is made),
  registered in `data/planets.json`. Opaque ocean shader to the horizon (swell, shore foam, whitecaps, depth
  colour from baked bed maps, refracted seabed with caustics, kelp, coral, fish/whale shadows, oil slicks that
  clear hex by hex), archipelago of isles / sandbars / reefs, Ledger jack-up dredging rigs and a half-sunk ore
  barge, drowned tower tops, buoys, moorings; restored: mangroves, palms, floating gardens, lighthouses with thin
  beams; future: white sea platforms, solar rafts, light buoys. Lumi floats over water (bob, wake ring, spray,
  mirrored reflection; no wading slowdown via `world.meta hover_water`), skimmers leave wakes. Binary suns
  (`TideSuns`: companion light + sky disc, SolarSystem.suns_for when present). Trash rafts (ghost-net mats) and a
  nets-and-buoys junk palette. Dev: `--planet-env=tidewell [--tide-cam=dist,pitch,yaw[,fov]]`. Test:
  `tests/test_planet_tidewell.gd`.
- On the shared contract now (planet/planets/planet_envs.gd: dev_hub / prepare_field / dress_view / apply);
  own slice hooks dropped. Owner (Nov 8): flat-world layout paused for the walkable sphere; env.gd's header lists
  what transfers to a globe (sea shader, generic hover-over-water, suns, props, junk palette, restoration rules).
- Site prefabs for the globe (Nov 8): `TideSite.place(id, root, stage, restoration)` in planet/planets/tidewell/sites.gd
  builds compact local scenes on their own sea patch (ocean shader `local_space`): hubs `hub_raft` (anchored raft) and
  `hub_stilts` (stilt yard on an islet); landmarks `wreck`, `dredge_rig`, `reef_garden`, `buoy_field`. Listed in
  data/planets.json "tidewell".sites. Preview: `res://planet/planets/tidewell/site_preview.tscn -- --site=<id>
  --site-stage=0..2 --site-restore=0..1 --site-cam=dist,pitch,yaw[,fov,ty]`. Floating junk thins with restoration.
- Next: home wires Tidewell as a campaign planet (call the same hooks from its world build); fauna2 may add
  `tidewell` to gull/fish regions; sound: music key `tidewell_swell`.
## Update: the owner's songs, CDs and artists (wt/tunes)
- Done: song library `data/songs.json` (all 45 planned songs from docs/music/suno_prompts.json; files in audio/songs/<id>.mp3, missing ones skipped everywhere, so new MP3s drop in by id + import). `systems/tunes.gd` (rules, class `Tunes`), `audio/tunes_director.gd` (playback on a "Songs" bus, child of Audio; hushes the synth score via `Audio.tunes_hush`, which stays the fallback when no song fits).
- Title screen: a random owned song each time (main theme first on the very first launch), crossfading, with a now-playing tag bottom right (`ui/title_song_tag.gd`). Intro: The Fall of LM-1 from the first frame, paused with the cinematic, faded at the landing.
- In play: background shuffle of owned songs that fit the planet and moment (home planet first, story songs sometimes, other planets rarely; night/restored songs only then), 30-90 s quiet gaps, never the same song twice in a row.
- CDs (`planet/cd_finds.gd`): intact CDs surface on cleaned hexes of the artist's home planet (pity guarantee by 18 hexes, kept in flags.songs.pending until picked up); scratched one-play CDs (5-10 per planet, songs you don't own; "Play now / Keep for later", CD case of 4, `ui/scratched_cd_ui.gd`). 13 in-world artists with homes and bios; Codex "Artists" tab (`ui/codex_artists.gd`). Start songs: Greenfall (Main Theme), Clean Sweep, Morning Shift.
- CD player (Keepsakes tab, `ui/extras_cd_list.gd`): Shuffle / pick on repeat / off, lock + "found on" rows, CD case. Pre-Glim the music comes from the CD player (softer far away) and stops when you leave the district; with Glim's Music upgrade (`Glim.has_music()`, wt/buddy) any CD plays anywhere via N (`ui/tunes_picker.gd`). Credits: "Music by Lucas" (no Suno in the game; licensing note stays in audio/songs/README.md).
- Dev: `--cds=a,b`, `--scratched=a`, `--cd-play=shuffle|id`, `--cd-drop`, `--glim-music`.
- Next: autoplay bot could walk to CDs; a CD-player hub radio model is wt/camp.

## Update: planet Ochre environment (wt/p_ochre)
- Done: `planet/planets/ochre/` (OchreEnv `env.gd`, `pit.gd`, `props.gd`, `excavator.gd`, shaders, `junk_biome.json`):
  the play field sits on a wide haul bench low inside an enormous terraced open-pit mine (2 steps down to a
  sludge pond, 9 benches of layered ochre / terracotta / cream rock up to a ~100 m rim, haul roads spiralling
  between them), layered mesas and salt pans on the plateau, a white-gold two-sun sky (canon binary star,
  reads `SolarSystem.suns_for("ochre")` when home's helper exists) with a companion fill light, heat shimmer,
  dust devils. Three bucket-wheel excavators (one toppled on the rim), haul trucks. Junk: ore tailings,
  broken drill bits and rods, Ledger ore crates, bucket teeth, ore sacks (procedural, registered in AssetLib).
  Stages: ruined (rust, slumped booms, salt crust) -> mid (repainted, booms raised, shade sails) -> future
  (white machines with planters, wind-wheel vanes and a wind-catcher tower, solar sails with thin light
  seams, a light seam on each terrace crest). Restoration (hex levels) greens the terraces from the floor up:
  crop rows along the contours, water channels at each wall toe, vines, palms and succulents, an oasis pool.
- Registry: `data/planets.json` (planet id -> env script, sky, fog, sun, ambient, palette, junk tint, music
  mood); `planet/planets/planet_envs.gd` (PlanetEnvs: prepare/apply, dev hook). Dev: `--planet-env=ochre`
  (a wild district dressed by the env), `--ochre-restore=0..1`, `--ochre-cam=x,y,z,tx,ty,tz`.
- Integration for home/worlds2: call `PlanetEnvs.prepare(kind)` before the field is generated (junk models and
  biome set), set `field.biome = kind.junk_biome`, `view.skip_horizon = true`, `field.set_meta("planet_env", id)`
  (FutureLayer then skips its city spires), then `PlanetEnvs.apply(world, kind)` once the scene is built.
- Next: waterfalls between terrace channels at the futuristic stage; tune on real hardware (pit terrain is
  ~90k vertices in 16 sectors; plants ~4.7k instances in 28 MultiMeshes with visibility ranges).

## Update: Ochre kit for the walkable globes (wt/p_ochre, Nov 8)
Owner: planets become round, hex-covered, walkable globes (orbit helper). The flat pit, mesas and plateau in
`planet/planets/ochre/` (pit.gd, `_build_terrain`, `_build_mesas`, ramps, falls) are a prototype only and will be
rebuilt on the sphere. What carries over, and how to place it on a globe:
- Registry: one `planet/planets/planet_envs.gd` (Rime's contract: dev_hub / prepare_field / dress_view / apply) and
  one `data/planets.json` (rime + ochre). Ochre extras: `junk_biome`, `no_lakes`, `pieces_mult` (junk per hex,
  "the whole world is trashed"), `prefer_biome`, `exposure`.
- Palette (`planets.json` ochre.palette): ochre, terracotta, cream, plum strata; salt; oasis; leaf; Ledger yellow;
  thin-line cyan. Sky/fog/ambient values there are the low-haze, high-contrast set (owner: vivid, not foggy).
- Materials / shaders (`planet/planets/ochre/*.gdshader`), all world-space so they work on any surface:
  - `ochre_terrain`: strata bands by height (pit walls and landforms share layers), quarry-rock triplanar,
    red bench gravel, ochre sand, salt-pan crust (cell cracks), tailings streaks, cheap foot-of-wall occlusion,
    restored crop rows / water channels / vines (COLOR channels: r level, g flat, b across, a "in the mine").
    On a globe: drive COLOR from the hex's height band and slope instead of pit rings.
  - `ochre_sky`: hot white-gold horizon, blue zenith above the haze, both suns from `SolarSystem.suns_for("ochre")`
    (primary burns white, companion stays orange-red), stars at night.
  - `ochre_water` (sludge -> oasis), `ochre_fall`, `ochre_sail` (canvas / solar membrane + thin hem light),
    `ochre_foliage` (sway), `ochre_shimmer` (heat haze ring near the ground).
- Props (`props.gd`, `excavator.gd`, all procedural, one draw per material): bucket-wheel excavator (ruined /
  repainted / futuristic planter + wind wheel + wind-catcher), haul truck, junk set (tailings x2, tricone bit,
  drill rod, crates x2, bucket tooth, ore sack; registered into AssetLib by `prepare_field`), boulder x3 (scree),
  date palm x3, agave x2, barrel cactus, aloe, shade / solar sails. Each takes a Transform3D: place per hub site
  with the local up vector as the basis Y.
- Restoration rules (per hex on a globe, per bench here): junk clears and plants appear from the lowest ground
  up (the water source) as hex levels rise; ruined (1) rust, slumped booms, extra scrap -> mid (2-3) repainted,
  shade sails -> future (4-5) white machines with planters, solar sails, a thin light seam on crests, waterfalls.
- Dev: `--planet-env=ochre`, `--ochre-lookbook=1|2` (kit under both suns), `--ochre-restore`, `--ochre-cam`.
## Update: hub sites, rocket hop, hover-sled (wt/orbD, phase D, Nov 8)
- Done: **Site API** `PlanetEnvs.build_site(site_root, site, stage 1-5, restoration)` -> `SitePrefab` (planet/sites/site_prefab.gd): anchors depot/bench/rocket_pad/door, collision (trimesh of solid meshes unless the builder has bodies), `set_stage`/`set_restoration` (in-place re-dress where the builder supports it, else rebuild). Dispatch in `planet/sites/site_builders.gd`: Verdance (`VerdanceSite`: real CityView + StreetDressing blocks, ruined), Rime (p_seas' `RimeHubSite` via planets.json, like Tidewell), Anvil/Ochre/Tidewell via their own `build`/`place`. `PlanetEnvs.globe(id)` gives radius/hub count (data/planets.json `globe`, else the owner's size table).
- Done: `site_inv` shader global (project.godot): world-space maths in building_city, deco, yard_slab, puddle, mural, fabric, light_seam, junk_coat run in the nearest site's frame on the globe (identity on the flat game).
- Done: `SiteManager` (globe): builds hub prefabs within 420 m of Lumi, frees them past 650 m, clears junk under building footprints, planet % over the built hubs' regions (18 rings; HUD reads `world.planet_fraction()`), per-hub growth radius that greens the rest (SphereCells + survey PlanetData), save_state/load_state ready for B1.
- Done: `HubHop` rocket hop between hubs on the same globe (no scene change): lift-off, arc over the curve, land on the target's rocket_pad; 7-15 s by distance. `--orbit-hop=N[,M]`.
- Done: `HoverSled` (player/vehicle.gd): globe-only Upgrades entry `hover_sled` (3 tiers), retunes Lumi's SphereMotor (`speed_mult`, inertia); E to ride/leave. `--orbit-sled[=T]`. Boost is a Settings action (Shift / LS click; the goals toggle lost its LS pad binding).
- Next (after B1): wire SiteManager into slice-on-globe (hub levels -> set_level, built flags, saves), GlobeView/_launch -> HubHop, place the pod/bench/bin on the start site's anchors.

## Update: round planet phase E (wt/orbE, Nov 8)
- Done: sky and day/night on the globe. SkyDirector sphere mode (planet/sky_director.gd) drives the world-space sky (planet/orbit/orbit_sky.gdshader) over OrbitDay. The spin is the clock and the local time follows Lumi's longitude. Binary suns from BinarySun.suns_for, a full moon opposite the suns, a cloud deck anchored to the planet, haze lifting with cleaning, storm and Long Nights, readable nights (night lift). Glim's lantern replaces the Lumi lamp.
- Done: Future Layer per cell on LOD-0 chunks (planet/future_layer_sphere.gd), from SphereCells.level. Builds are budgeted at 2.5 ms per frame.
- Done: survey hologram (GlobeView sphere mode, far-shell big hexes, "you are here" pin, hand-held on local up), PlanetGlobe overlay of the walked cells, system map globes sized by GlobeSize, photo mode, and core-charge and rocket cameras on local up (WorldUp).
- Done: perf budgets per preset (planet/orbit_quality.gd) and numbers in docs/PERFORMANCE.md "Round planet". All of it is wired into the real slice through planet/orbit_layers.gd (one call in scenes/slice_orbit.gd).
- Pending: day/dusk/night renders (killed for memory twice in the shared container; command in the orbE report), rendered draw-call numbers, Mac fps, flipping the default (main, after owner sign-off).
- Done (orbD, Nov 8 late): the start yard's models on the globe (`planet/sites/yard_site.gd`): the yard helper's own models (YardArt, the build scripts, FabricatorModel, the intro's pod) on the hub-0 anchors. Camp drives the lean-to/bench/lamp/generator bits as on the flat game; YardSite follows the same saved state for the extra lamps, compost press, radio, nursery, telescope, stations and Bot Fabricator. Every planet's start site gets the yard anchors; anchors inside another planet's geometry or off its walkable ground move to reachable, spaced spots, and the models follow. Dev: `--yard-report`, `--yard-all`. `--site-reach` with the whole yard built: Verdance, Ochre, Rime, Anvil PASS; Tidewell's raft deck (~150 m2) is too small for all 20 machines (17/20; the early yard passes).
- Done (orbD): Homeward launch and interplanet rocket on the globe, kit hover-sled with ride animation, footprints for every planet's sites (F_HUB, round-trip safe), lap autowalk detours, SphereMotor wedge fix.

## History 2026-11-08: play-ready wrap-up
Superseded by "Current state of round Verdance" at the top.
- **Merged this round:**
  - Round-planet parity: First Seed, compost press, seed finds, memory shards and the document view.
  - Stations, litter, lakes with fish, street power.
  - Robots: auto-baler, haulers to depots, the Drip water net.
  - Intro, binary sun, lens view, Bloom finale framing.
  - Autoplay pause watchdog.
- **Checks:** 877/877 tests pass, plus the flat save round trip, the orbit round trip and the two-process orbit reload.
- **Round planets** are still a preview: the title toggle "Round planets (preview)".
- **Open (none block play):**
  - Haulbugs get "no path" on Ochre, Rime and Anvil globes.
  - The Ochre Bloom-finale camera is blocked by start-site geometry.
  - A fauna upright check fails on the far-out globes.
  - The orbit_old_* round-trip legs wrongly load the Verdance flat-save fixture under --orbit-planet.
  - A reload resumes from the last autosave rather than the exit state.
  - Autoplay never cashes in at the depot on Tidewell.
- **Held for later:**
  - Wildlife and Meadow on the globe (cf2ca15, reverted in a4b506f).
  - Feel FX (stash on wt/orbB).
  - The Cradle launch onto a globe.
  - The other 5 Lumi designs and planet music themes.
- **Owner:** a Mac perf run, `--orbit --quality=1 --perf`, then the same with `--orbit-planet=anvil`.

## History 2026-11-08 evening: round Verdance v1 pass (owner playtest notes)
Superseded by "Current state of round Verdance" at the top. Most of its open list is closed.
- **Done and merged:**
  - Round world is the only mode.
  - New loading screen, settings and music rules.
  - Trash ×3 density and the flat city on Verdance.
  - Shorelines, and the far and intro trash look.
  - Start yard: trash to the pad edge, a clean pad, the bin bay 5.5 m from the bench, no sled or Glim at the start, and a fitted pod collider.
  - Workbench: tiers gate tabs, fixed order, click for details.
  - One goal timeline, with a beam, ring and trail on every step.
  - WREN's "why" line, the bin toss FX, the bale how-to, and a faster start (tower ~3 min, Bot Bay ~30 min in bot time).
- **Open:**
  - Intro voice-over: samples are made (Kokoro), but the owner hasn't listened yet.
  - The beam/ring and the intro-fall planet haven't been seen in a render.
  - Bale clipping hasn't been reproduced.
  - The globe light is harsher than flat Verdance.
  - The new texts aren't translated.
  - The pad can look pale at noon.
  - Robot timing after the Bot Bay hasn't been checked.

## Update: Verdance start town (wt/v3city, owner item 42, Nov 8)
- Done: the start hub is a town. It has a 7x7 street grid cut to the flat pad and the lake shore (the yard sits on a lakeside peninsula). The forecourt rows stand past 40 m so the first hexes stay whole, then mid-rise blocks, then towers on the outer ring. Street furniture (`planet/street_furniture.gd`): crossings, centre lines, bus stops, benches, bins, post boxes, bollards, name posts, stop signs, traffic lights and parked wrecks. Past the pad, a skyline on the curved ground (`planet/sites/town_outskirts.gd`, 150-330 m, plinths, building_city `local_space`); the cells under those buildings become hub ground (F_HUB), and planet % no longer counts F_HUB cells.
- Checks: `--city-walk` (planet/sites/city_walk.gd: walk area, pockets, all 8 ways out, junk reachability) and `--town-map=PATH` (top-down plan PNG).
- QA fixes: the yard pad is now real bevelled slabs with 12 cm joints (it had 5 cm hairline seams). Open water past the near ring reads as water (murky olive to clear teal, ripple mottle, sheen), and the near lake surface is murky green, not grey.
- Done (round 2): every hub is a town with its own character (VerdanceSite.KINDS: downtown, old town, industrial, suburb, harbour where the lake reaches in) on a 120 m pad, with furniture and outskirts. The outskirts keep junk off per piece (YardKeepOut.add_world) rather than clearing cells, and outposts and eggs avoid the buildings. Hub towns build 6 ms a frame in play (BuildBudget.begin_play). Lake waterfronts: quay, railings with gaps, lamps, piers, boats, an old ship on the start lake. Furniture is batched (144 m cells, 3 surfaces, no small-prop shadows).
- Done: the land between hubs (`planet/sites/hinterland.gd`): open junk fields, suburbs and industrial edges decided per hex past 345 m from any hub. Buildings and props are MultiMeshes over the ring round Lumi (near/far split per instance), with colliders within 70 m and footprints in the junk keep-out. `--hinter-report`, `--no-hinterland`.
- Open: a hinterland walk check.
- [v5look] Done on the hinterland:
  - Houses have pitched tile roofs with chimneys, works sheds have sheet roofs; every building gets its own tint and height (MultiMesh instance colour and scale); 4 looks per archetype.
  - Yards: a garden shed, picket fences, sometimes a wreck in the drive.
  - Roads: continuous hex chains (the edge of a noise region) laid on the ground mesh as dusty asphalt strips. Hexes beside a road get more houses, facing it, and power poles. The lane keeps junk off (a soft keep-out: `YardKeepOut.add_world(..., true)`, not a building for TargetReach) and road hexes get no junk mounds (`SphereField.pile_block`).
  - Dev: `--hinter-goto=track|house|works[,back_m[,side_m]]` stands Lumi there for a render; `--hinter-report` also prints decide time and the nearest house/track.
  - Open: junk materialised before a road was decided (a dev spawn, or a save made right there) stays on the lane; roads end at the hub clearance (345 m), they don't join the town's streets.
- [v5look] Light on round Verdance (`planet/sky_director.gd` sphere mode, `planet/orbit/orbit_sky.gdshader`, `planet/orbit/orbit_day.gd`): warm noon sun in dusty air, warm day fill, golden depth haze whose colour the sky's horizon band shares (`fog_col`), sun discs kept out of the radiance map, the flat game's thin glow settings. The start pad is matte concrete. Open: not seen on Forward+ (glow, SSAO), only opengl3.
- [v5look] Glim on the pod (`systems/glim/glim_bot.gd`): scorched dark, 1.4x while stuck, head hanging, half-shut glowing eyes, a lantern stutter every 2.9 s with sparks; `GlimBot.flare()`. The intro glances at him after the crash (`Intro._glim_beat`, ~2.2 s).
- [v5look] Street corners (`planet/street_furniture.gd`): every corner of a junction is tried for its pole, the yard block counts toward four-way; the start town went from 14 corner poles (3 lights) to 26 (6 lights).

## Update: Verdance clarity pass (wt/v3clear, owner item 41)
- **Texts:** objectives, checklist, prompts, toasts and WREN briefs use short, plain words, start with a verb and show the key glyph. "Compartment Size" is now "Chest Size". Codex toasts stay quiet until the tower is up.
- **One next thing:** the objective card's why line turns into an amber hint for these cases (`Objectives.situation_hint`):
  - chest full
  - piece too heavy
  - not enough cubes (how many are missing and how to earn them)
  - nothing to pick up nearby
  - far from home when the next thing is at home (the beam points home)
- **Pace:**
  - Bot Bay costs 1200 cubes and 40 parts. The first Scoopie costs 800 cubes (was 1100).
  - New steps: "Clean 2 hexes", "Clean 10 hexes", "Finish a research project" and "Clean 20 hexes".
  - Orbit autoplay (8x): the whole story chain to base 2 runs in ~43 min. No step stalls. The gaps between steps are 4-7 min.
  - On the globe, the robot objective counts the crew, and autoplay plants (sparse garden slots).
- **Workbench:** 48 px rows. Affordable rows stand out and the current goal's row has a cyan frame. Locked rows show their name and what unlocks them. A bought row flashes.
- **Fixes:**
  - The trash bin stands inside its bay (`Depot.seat_bin` on the "bin" anchor).
  - The robot objective counts the globe's crew.
  - The HEX line sits above the level bar.
- **Tool:** `--clarity-log` prints over time what the player is told (card, prompts, toasts, WREN).

## Update: reachable targets and real water on Verdance (wt/v4world, owner playtest 3 #53, #55)
- #55, every target reachable: TargetReach (planet/sites/target_reach.gd) covers footprints (start town, hub towns, outskirts, hinterland via YardKeepOut.in_building), water, steep ground and colliders near Lumi, plus a walk-out check (no walled-in courtyards). Shards, CDs and parts move to the nearest reachable ground. Outposts, eggs, gnomes, the Ledger relay and the First Seed greenhouse only take reachable spots. The hub frame waits for a hub's town to be built. The beacon never stands in a collider or footprint. Audit: `--orbit --target-reach` (was 399/2857 unreachable, now 0). Test: tests/test_target_reach.gd.
- #53, water: the near lake surface was wound backwards, so it was culled from above and players only saw the lake bed (the "flat slab"). The new sphere_water.gdshader has world-space waves with noise chop, depth tint from the shore (vertex colours), see-through shallows, shore foam, and murky olive with scum before cleaning, dark blue-green after. Its fresnel sky reflection and sun glints are computed in the shader from the sky material (SphereWater.sync_sky), with the renderer's own reflection off, so opengl3 and Forward+ agree (no cyan or grey slabs). The far ground water uses the same palette, and lake murk now reaches the state texture. Dev: `--lake-view[=back_m]`, `--lake-view-high[=m]`, `--lake-clean`, `--lake-debug`. Test: tests/test_sphere_water_look.gd.
- Open: not yet seen on Forward+/Metal (all renders were opengl3); the murky near-ring water is slightly darker than the far water from high up.
## Update: robot unlock order, hauling Lumi's bales, Hover Jets (wt/v4bots, owner items 44, 46, 52, 54)
- **Unlock order (44, 46):** the Bot Bay (Salvage Logic) brings only the Scoopie. The Haul Bug and the Skimmer are "story unlocks" (`data/research.json` story_unlocks, `Research.check_story`): not tree cards and no cost. They arrive by themselves, and WREN says one line for each (a toast while she is silent).
  - Haul Bug plans: 20 min of play after the first robot, with 8 hexes cleaned.
  - Skimmer plans: 35 min after the first robot, with a first plant.
  - Base level 3 (or owning one already, for older saves) grants them at once.
  - Drip is unchanged (Drip Blueprint, base 3).
  - The "Build a Haul Bug" step moved after "Rebuild the base to level 2". It waits on `flags.haul_rig` with a "WREN is looking for plans" hint, and its pointer leads to the hexes until then.
  - Locked cards say "comes later" instead of naming a research.
- **Haulers take Lumi's bales (52):** on the globe, a loose bale lying still for 3 s near Lumi joins the crew's bales while a Haul Bug is on the crew (`SphereBales.adopt_loose`). It skips bales on feeder, scale or outpost pads and within 6 m of the Depot. The record pays the Depot's sell factor (crew cash is raw value); the cube keeps its own value if Lumi takes it back. Saved with the crew (`raw`).
- **Hover Jets (54):** a new Lumi upgrade (1500 cubes, Tread Speed 1, base 2, stat `hover_water`).
  - Without it, Lumi stops at the shore and slides along it (`Patch.shore_clamp`: a probe ahead, then turns up to 85 degrees; a post-move check undoes a boost that carried him in).
  - Already in water, he can still wade out.
  - The hover-sled and Tidewell's `hover_water` meta also let him cross.
  - A one-time toast names the fix.
  - Lake hexes were never objective targets.
- **Autoplay:**
  - On the globe the bot refilled the can at the flat WATER_STAND (a point near the planet's centre) and wandered off; now it refills by the globe's bench (`_water_at`).
  - It buys Hover Jets first once a shore has stopped it, and saves for base 2 before the first Skimmer.
  - Escapes with water ahead print as `[bot-shore]`.
  - Orbit autoplay (8x): first robot 20.9 min, base 2 34.9, Haul Bug 41.1, Hover Jets 49.2, Skimmer 56.0, no script errors, no shore stalls.
- **Open:** the bot's stuck escapes climb in the garden phase (13 at 47 min, 77 at 107 min, all after Hover Jets). This looks unrelated to the shore block and is worth a look.
- Tests: `tests/test_v4bots.gd` (unlock order and timing, objective order, adoption and pads, the shore clamp, the upgrade).

## 2026-11-10: v5load (loading, hitches, draw cost, cloud saves)
Details and numbers in docs/PERFORMANCE.md (perf passes 6-8).
- Done: no long loading frames on Verdance (longest about 0.12 s of CPU, was 1.2-2.3 s); the build is no slower, rendered or headless.
- Done: hitches in play (junk ring, wildlife, hub switch on a rocket hop, autosave); a fifth of the ring's junk was never drawn, fixed.
- Done: draw cost down 10% on Medium and 21% on Low at the start site; cheaper far water.
- Done: Steam Cloud covers the round world's saves; demo saves carry over into the round tree.
- Open: the frame where the 3D scene first draws at the end of loading (shader warm-up) is one long frame; needs a check on real hardware.
- Open: a hub town building as Lumi walks to it (25-45 ms frames for about 3 s); Anvil's yard builder (0.45 s slice); litter batching (428 MultiMeshes a ring).

## Update: play-test of the first 2 hours on round Verdance (wt/v5play, 2026-11-10)
- Full notes, pacing tables and repro lines: docs/archive/QA_VERDANCE.md, section "Play-test, first 2 hours".
- **Fixed:** Haul Bugs standing "idle: no path" in the town (routes fall back to land-only); junk inside buildings (keep-out buckets); hinterland buildings at least 2.2 m apart; watering and planting across a hex border; the can fills anywhere on the yard; scooped metal, plastic and glass pay Parts on the globe; the rocket's place survives a save; the workbench no longer starts the flat rocket on the globe; "Launch the rocket onward" counts hub hops; the card says what is missing for base levels and robots; a finished step folds in at most 3 goals; the fauna scan's freed-node error.
- **Tools:** `--hinter-walk`, `[bot-esc2]` with `--bot-debug`, `--crew-debug`, `--soak-bales`, a fuller soak digest, the reload check covers the rocket.
- **Result:** base 2 at 40 bot-minutes (was 71), 1 stuck escape in 160 minutes (was 31), haulers carry about 300 bales each (was 20).
- **Open:** the bot does not save for base 3 (137 min); the start got 2.5 min slower with a merge of main; see "Still open" in QA_VERDANCE.md.

## 2026-11-11: v6hubs (every hub has a purpose; the rocket hop)
- **Data:** `data/planets.json` "verdance" has `hub_defaults` and `hubs` (one entry per hub: name, town, landmark, the rocket piece and gift it gives, its local chain). How to change it: docs/ADJUSTING.md, "Hubs".
- **Main path (6 hubs):** Landing Yard (home), Garden Row (seed stock), Gantry Works (hull plates), Signal Heights (star chart), Fairground (power cell), Stack Works (fuel). Four extras open once the six stand.
- **Restore flow:** fly in, clean a few hexes there, press E at the landmark to wake it (price from `Hub.far_cost`). The wake sets the hub to level 2 and built, lights a beacon on the landmark, gives the piece and gift, and stands a field bench by the rocket pad. A woken hub's level then follows its clean share.
- **Picker:** home first (marked HOME), then NEXT STOP, then the other listed hubs; each row has the town type, why to go, its state and the robots working there. The list scrolls. Hubs past the rocket's limit are shown locked.
- **Hop:** skippable (E / jump), HUD hidden in flight, the camera looks down the path at the new town on the approach, the town's name shows once on landing, then the step card.
- **HUD:** the top-right lines are now this base's clean % and "BASES n/6".
- Code: `planet/sites/hub_plan.gd`, `planet/sites/hub_purpose.gd`; tests: `tests/test_hub_plan.gd`.
- **Hop as a moment:** every hop timing, the arrival title's timing and a first-arrival music sting are data (`hub_defaults.hop`, docs/ADJUSTING.md). The arrival title shows the name, the town and landmark, and why we came (`hub_fly_<order>` in data/story_reasons.json, the same line as the goal card). `--hub-walk-fly=N` makes the walkthrough fly the real hop and check long frames on arrival (QA H5: the long frames are behind the veil).
- **Six-base walkthrough** (`--hub-walkthrough`, `planet/sites/hub_walk.gd`, docs/archive/QA_VERDANCE.md): flies to and wakes the five far main-path hubs in order and checks town, landmark kind, reach, sleep card, wake prompt through Interactables, E wake, flags, rocket piece, gift, field bench, beacon, HUD and logged errors. PASS on 2026-11-11. It found that E at a far landmark did nothing in play (the entry was registered before Interactables existed); fixed. The town look and landmark per hub come from the data (`town`, `landmark.kind`), except a lake town is always a harbour (Fairground).
- **Open:** the survey map (M) still shows the old city names and no landmark glyphs; the story text is placeholder (v6story); goal-card steps for "fly to the next hub" and "upgrade the rocket" are v6pace's; the hub town builds behind the veil in about 10 s on this box (headless), to be checked on real hardware.

## 2026-11-11: v6feel (how Lumi feels to play, round Verdance)
- **Carried bale inside Lumi (owner items 22 and 45): cause found and fixed.** The pick-up tweened the bale's height while Patch wrote its x/z every physics tick; the physics server hands a moving frozen body its last transform back before each tick, so the tween's height was thrown away whenever Lumi moved during the lift, and the bale stayed at ground height inside him. Patch now places every carried bale each tick, on a lift path that goes out and over his head; the hold point rides his lean and squash. Also fixed: the hold point cached at 0.8 m when first measured while Lumi was hidden (rocket, loader), never re-measured after a Character Builder rebuild, and the stack sway read zero.
- **Snagging:** on the globe Lumi's lifted collision shape was never applied (the flat box dragged on the ground and stopped dead on every corner, post, kerb and heap). He now has a round body that slides on the level round corners, posts and junk heaps, and hovers over kerbs and planters up to 0.45 m. Fences and walls still stop him.
- **Camera (SphereCam):** a soft arm with whiskers (eases in before a wall cuts the view, out gently), climbs a wall that is close behind Lumi and looks down at him, looks past posts, hides Lumi when the camera is inside him, softer up-and-down follow, and the flat camera's screen shake (bale press, depot, heavy pieces did nothing on the globe).
- **Scoop:** a dim reticle on the piece the next pulse will take; the lock and aim reticles lie on the local ground (they lay in world XZ, tilted on the globe).
- **Controller:** rumble for chest full, heavy piece, bale press, pick-up, put-down and landing (scaled by the Shake setting, off with Reduced motion; never for the autoplay bot).
- **Lumi:** arms up under a carried stack; the run lean stops growing past twice walking speed (a boost leaned him 30 degrees).
- **Local up:** a dug-up part, the holo screen, the butterfly, the depot's "+N" and the upgrade sparkle used world +Y.
- **Tool:** `--feel=carry|bale|move|snag|cam|camwall|map|tour` (tools/feel_probe.gd; `--feel-quit`, `--feel-shots=S` for frame sequences, `--feel-at=x,z`, `--feel-walk=x,z;x,z`). Tests: `tests/test_v6feel.gd`, `tests/test_v6feel_slide.gd`.
- **Town props were ghosts (found by the snag walk, 2026-11-11):** every collider the town builders made in site-local space (City/StreetProps, Furniture/FurnitureBody, the Dressing layers' Props, future posts: 550+ shapes in the start town) sat at the world origin, near the planet's centre, so Lumi and the robots walked through every bench, bin, fence, lamp and bollard in every Verdance town (owner item 41). `PropColliders.body` now puts a body built under a site prefab's Content in the site's frame. `--feel=props --feel-quit` lists ghost bodies (exit 1). Robots now meet these props too; watch `--robots=...` for stuck bots.
- **Snag fixes:** lamp posts and street-furniture poles collide as round poles, `PropColliders.fit` makes upright posts cylinders, Lumi keeps 60% of his speed while rounding a prop he clipped nearly head-on (he dropped to 0.7 m/s for half a second on a lamp post), and the greenhouse's glass-side collider runs post to post (its ends left 0.97 m V pockets that wedged him). Tunables: `data/patch.json` `move` (docs/ADJUSTING.md). `SphereMotor.step` moves by its own delta outside physics frames too (fixed the `test_lap_over_both_poles_with_camera` flake).
- **Camera backed into a tall wall:** the climb now goes up to nearly overhead (pitch -1.5). With Lumi pressed against a building, every slope hit the wall and the camera sat in his head (arm 0.6 m, Lumi hidden); now the arm is 1.85 m and he stays in view (rendered `--feel=camwall --feel-shots`).
- **Renders checked (opengl3, Low, 960x540):** the camera near a wall, a glancing push past a lamp post (`--feel-bump-at=x,z;dx,dz;off`), and the tour (`--feel=tour --orbit-spawn=0,-30 --feel-shots=1`: scoop, press, walk to the bale, carry, boost). The carried bale rides above his head in every frame. The next-piece reticle can't be picked out at Low 960x540; it needs a closer or higher-quality shot.
- **Snag walk:** `--feel=walk --feel-quit` (add `--fixed-fps 60` before `--`; `--feel-hubs=0,1`, `--feel-legs=N`, `--feel-props=N`, `--feel-boost`, `--feel-seed=S`): Lumi really walks random straight legs through each hub town (clear, grazing and kerb-crossing legs), then is pushed past small props on either side. Prints every catch, hop, swerve and stuck push with the collider; exit 1 on a catch. One hub per process on this box (all ten in one run went over the memory limit).
- **Numbers:** bale gap to his body +0.19 m in every phase (was -0.30 m); glancing pushes that get past the greenhouse spot 36 of 48 (was 6), the shack nook 39 of 48 (was 28); 0 camera jumps over 0.6 m round a town block; 0 to 90% speed in 0.27 s, stop in 0.22 s.

## 2026-11-11: v6crew (robots as the heart of the mid-game on Verdance)
- **A robot belongs to one hub** (`u["hub"]`, the hub it is built at: `SphereCrew.nearest_hub`). It cleans that hub's region nearest dirty first, its Haul Bugs fetch only that region's bales and unload at that hub's drop point (`SphereCrew.depot_points[hub_cell]`, default 5 m off the pad; v6hubs can set the exact spot). Painted zones belong to the hub they lie in. `SphereCrew.transfer(u, hub)` / `transfer_some(from, to, n)` move robots (for the rocket).
- **The first robot is a moment.** `SphereCrew.greet()`: a built robot rolls 3 m out, looks left and right, then starts on the nearest dirty hex with no zone painted (nothing ever asks the player to paint one: v8bot). The first build closes the workbench so the player sees it.
- **Zones are "here first"** for cleaners and skimmers (then they carry on around the hub, so nobody idles while work is in reach); planters and waterers keep to their zone.
- **Readable robots.** `BotBadge`: a lamp in the job's colour (pulsing at work, grey "z" resting, amber "!" needs you). `CrewTalk.line()` is the one short line per state or reason; it shows as the prompt when Lumi stands by a robot and on hover in Command. Drips spray while watering.
- **Command view.** Filled zone hexes per job, hover hex, bales as squares, a card with the hub's crew and "About N hexes an hour", a legend row per job, paint hints for mouse or pad, only the jobs you have robots for.
- **Growth.** `crew.hub_summary(hub_cell)` (also used by the rocket picker), the bench's Bots counter shows the rate, and a hub's crew reports once when Lumi returns after 3 minutes or more away (`OrbitCrews._away_tick`).
- Tests: `tests/test_crew_v6.gd`. Dev: `--crew-build=type[,s]`, `--crew-cam=i[,dist,height]`.
- **Command card, piece 2:** an "OTHER BASES" block lists every other base with robots ("Maple Yard: 3 robots, 2 working"), so one glance shows the whole crew; the unpainted hex under the cursor fills softly in the job's colour (what a click does). The lamp sits on the model's real top (`BotBadge.top_of`).
- **Haul Bug weaving:** near robots string-pull their hex path into straight runs over open ground (`SphereCrew.pull_path` / `clear_run`, never across blocked hexes or within 1.1 m of a building circle); with bales aboard a hauler picks the bale on its way home, and one by a bale another hauler is fetching costs 25 m more (`_haul_score`); each hauler of a hub has its own drop slot 3.4 m out, moved round the ring off props; bales and slots keep clear of the dodge zone; a robot keeps the side it passes another robot or the nearest prop on for 1.2 s (SphereBot `_dodge_s` / `_wall_s`). `--bot-motion` now prints metres, deg/100m, trip detour and bunching, and a `haulers:` summary.
  Measured (`--robots=scoopie:6,haulbug:4 --bot-motion --time-scale=4 --quit-after=240`, 9-11 game minutes, runs are noisy): turning 727 -> 545-579 deg/100m, trip detour x1.11 -> x1.03-1.06, bunched 4.6% -> 2.4-4.5%; reversals/min 6.3 -> 4.0-7.9 (no clear change). The remaining reversals are by robots (passing working Scoopies) and rows of building circles in the town, which hex routes cross (`--motion-debug`).
- **Mk tiers on the bot:** besides the tier's model look (salvage, restored, modern, hover), Mk II-IV carry 2-4 gold rank pips circling the lamp, an upgrade rebuilds the model and pips with a gold ring, and the hover line says "Ada the Scoopie (Mk II): ...". The `[bots]` table has a Mk column. Measured in one run, junk per Scoopie in the same time: Mk I 156, Mk II 221, Mk III 307, Mk IV 420 (x1.4, x2.0, x2.7; the data multipliers are x1.5, x2.4, x4, and travel time caps near robots).
- Open: renders of the badge, rank pips, hello and Command card (see the hand-off notes); hauler reversals near town walls; the Drip can be built before any plant exists (it says why it waits).

## 2026-11-11: v6life (the world comes back to life where you clean and plant; owner item 58)
What reacts to cleaning on the globe now, all derived from saved cell state (nothing new is saved):
- **Ground** (`plants/cell_verdure.gd`, `SphereCells.green`, `sphere_ground.gdshader`): a clean cell greens by itself over about two minutes (patches of young grass creeping out from seed spots), and more with every hex level; tufts and small flowers stand in the green patches near Lumi. The hex-complete moment gets a second, soft green ring. On load, clean cells are fully grown.
- **Streets** (`planet/sites/town_life.gd`, `building_city.gdshader`, hook in `site_power.gd`): per city block, from the cells in and round it. Clean share: facades and awnings lose grime. Mostly clean: first windows glow at dusk. Clean: the block's street lamps flicker on. Clean and planted: neon signs, string lights, lit shop windows. The skyline past the pad follows the town as a whole.
- **Small life** (`plants/flutter.gd`): butterflies by day and fireflies from dusk over planted cells (Fauna already brings cats, birds, rabbits and fish).
- **Sound** (`audio/life_ambience.gd`): a low gritty wind and a rare creak over junk; a soft breeze in leaves and a rare far bird phrase over green ground; nearly silent in between.
- **Far view** (`sphere_shell.gd`, `sphere_shell.gdshader`): the far shell and the map read the same green; a trashed city is nearly dark at night and its lights return with cleaning.
- Dev hooks: `planet/sites/life_dev.gd` (`--life-clean`, `--life-grown`, `--life-off`, `--life-report`, `--life-tour`). Tests: `tests/test_cell_verdure.gd`, `tests/test_town_life.gd`.
- **Adjustable (item 62)**: every look and rule value is in `data/life.json` (`_default` plus per-planet overrides, `core/life_cfg.gd`); the ground-following sound bed is `data/sound.json` `planets.<id>.ambience.life` (loops and one-shots can be `res://` files). docs/ADJUSTING.md, "The world coming back to life".
- **Measured (headless, 74 cells cleaned round the start)**: level 1: 11 of 22 blocks at stage 2, 16/42 lights, 217 tufts, 0 butterflies; level 3: 11 blocks at stage 3, 24/42 lights, 502 tufts, 24 butterflies; dirty ground: a creak about every 1 to 2 minutes. Every life one-shot is at least `min_gap_floor_s` (60 s) apart, whatever its event says; the bed's thresholds (`mix`, `when`) are data too (tests/test_town_life.gd checks the script reads them). Tuft building is resumable per cell and stays under 1.3 ms a frame (a town cell's spot search used to take 8 ms in one go); no life work in any `--hitch` frame over 30 ms.
- Dev hooks (not in CLAUDE.md): `--life-clean=RINGS[,LEVEL|ramp[,X,Z]]`, `--life-grown`, `--life-off`, `--life-report`, `--life-sound` (synthesize the beds headless), `--life-tour=PREFIX --life-tour-stops=...`; see the top of `planet/sites/life_dev.gd`.
Open: rendered check of the look (the tour render was blocked by memory); the hinterland's own buildings do not wake yet; other planets' towns have no block map (their prefabs are not VerdanceSite); the green-ground bird phrase did not fire in a 240 game-s headless run (it also waits for Fauna's shared bird clock), so its rate is unmeasured.

## 2026-11-11: v6name (the ark's people are the Settlers)
- Done: every player-facing "Maker(s)" is now "Settler(s)" (story scripts, WREN lines, codex, parts, achievements, decor, eggs, songs, homeward, hub, goals; the docs too). The seed pin's "gardeners" line now names the Settlers. All six languages updated (de Siedler, fr les Colons, es/pt_BR los/os Colonos, zh_CN 定居者, ja 入植者); 4080/4080 each.
- Kept on purpose: ids and save keys (`maker_shell`/`optic`/`glider`/`crest`, set `maker`, `builder_maker`, stats `maker_fragments`/`builder_maker_set`, trinket `maker_badge`), "bale makers" in docs/archive/QA_VERDANCE.md (generic word), GUT's `MethodMaker`/`OptionMaker`. Test: `test_settler_rename_keeps_old_ids` in tests/test_robot_builder.gd.

## 2026-11-13: v9intro (the opening film, owner item 88)
- Done: the intro is a film in three beats and 19 shots, played from `data/intro_shots.json` (docs/ADJUSTING.md "The opening film"). `story/intro.gd` is rebuilt round a timeline: every shot sets itself up (`_in_<id>`), is posed from its own clock (`_run_<id>`), and can be started anywhere (`--intro-at`, `--intro-shot`). Lines keep their keys and languages; a shot grows when a language needs longer to read.
- Done: source fixes the old film's frames showed: soft meteors, blasts, puffs and re-entry fire (`art/shaders/cine_*`), a hazier planet with air on its limb, a fill light under the ark, no stand-in pod on the ground before the crash, Lumi held still for the film (`Patch.cine_hold`), the game's own pod placed at the crash (built ahead under the fade: 0.9 ms on the hit frame), the last shot ending on the game camera (no cut), the start spot beside the pod facing the workbench.
- Tools: `tools/intro_capture.gd` (frames at a fixed film rate), `tools/intro_preview.tscn` (off-world shots without the globe), `tools/intro_sheet.py` (contact sheets), `tools/check_intro.sh` (watched = skipped at the start, mid-fall, before the crash, at the hatch; `--quick` runs in `tools/check_exit.sh`), `tests/test_intro_film.gd`.
- Open: nobody has watched it in real time, heard it, or seen it on Forward+ (the owner's Mac). The fade into the first planet shot sets up in about 80 ms (hidden under a full white frame). The aerial fall is hazy by the game's own fog; the yard's sky is bluer than the planet looks from orbit (the white fade bridges it).

## 2026-12-09: first-hour art (branch art/first-hour, PR 91)
- Done: one branch carrying art/base-looks, art/water, art/sky, game/opening, game/bellford and art/base-looks-arrival, plus two fix commits: haze thins with camera height, dirty water is slate blue-teal with a low-sun path, trashed ground is a darker grey-brown with puddles that mirror our own sky, arrivals keep the base's showpiece in frame, the loader planet has frayed coasts and relief. `--fh-tour=PREFIX [--fh-views=yard,air,river]` (tools/first_hour_tour.gd) renders the yard, air and river views by day (0.42) and golden hour (0.715) from one load.
- Open: the opening film's weak spots (PR 56 list); near water in shade at golden hour is dark; blocky shore foam; a flat fog band above the horizon from the air; a white unlit paper sheet near the bridge at dusk; `--sea-view` finds no sea at Garden Row on this branch; puddles and water judged in software GL only; full suite and tools/check_exit.sh not run.

## 2026-12-11 · Old Town, radio and shuttles

The starting waterfront, collectible yard scrap, radio placement and first flight are tracked in [the visual audit](VISUAL_AUDIT.md). The first sale, remote machine costs and rocket funding are in [the pacing sheet](../PACING.md). Future checks should include an unassisted walk to Garden Row, return to an unattended crew, boarding with a gamepad, and 1080p playback of the first diversion on hardware.
