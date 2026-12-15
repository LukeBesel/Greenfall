# What the player reads, in play order (story/clarity, 8 Dec)

Sources: a real-input opening (`--walk-opening --walk-opening-no-reload --clarity-log`, PASS, log
`walk_opening_run.log`) and an autoplay (`--autoplay --time-scale=8 --clarity-log`, log
`clarity_run.log`, RUN_REACH). Times are game minutes from the `[clarity]` lines. "Real input" =
the walk; "autoplay" = the bot, which does things faster than a player, so its bursts are tighter
than real play (the real-input walk shows the same bursts at the signal tower).

Branch note: story/clarity has the cards pass but NOT the WREN and code-line passes (those are on
game/story). Each finding says which side owns the text. "Fixed on game/story" means the
merge must take game/story's side of that line.

## Findings, worst first

1. **The same sentence twice, 12 s apart** (real input 2.9 and 3.1; autoplay 6.4 and 6.8).
   WREN, Glim step: "Something is still holding on to your pod. It held on the whole way down."
   WREN, Glim repaired: "Glim! He held on to your pod the whole way down, just to stay with you. Welcome back, little light."
   (game/story's repair line: "That's Glim. He held on to your pod the whole way down.")
   FIXED (data/objectives.json): the step line is now "A light is still blinking in your pod. I do not think it is the pod."

2. **Six WREN lines in about 40 s after the signal tower** (real input 2.4 to 3.1; autoplay 6.3 to 7.0).
   Wake, the two-line brief, the Glim step line, the hex step line, the Glim repair line, plus the
   toast "Tap F: Glim scans your hex for junk you missed..." and three card changes (Build the
   signal tower, Repair Glim, Clean the glowing hex). The hex step's line ("One patch first. I want
   to see what is under there.", 3.0) comes BEFORE the Glim repair line (3.1) although Glim was
   repaired first, so WREN talks about the next step before she greets Glim. NEEDS LOGIC (see the
   lead list below).

3. **"Clean ground turns green" five times in a minute** (autoplay 6.4 to 7.0; real input 2.7 to 3.0).
   6.4 toast "Hex clean! Green can grow here now." / 6.5 WREN "Clean the ground, and Verdance turns
   green by itself. That green fills your Bloom Core..." / 6.7 card "Clean 3 hexes / Your robot
   cleans on its own. Clean ground turns green." / 7.0 WREN "Look at your clean hex, Lumi. Grass,
   coming back all by itself..." ; real input 3.0 card "Clean the glowing hex / Clean ground turns
   green by itself." right after the brief at 2.7.
   FIXED: the brief says "Every green patch fills your Bloom Core a little. That light shows the
   Cradle the way home."; the 3-hex card says "Your robot cleans on its own. Work beside it."; WREN
   says "Look at your clean hex, Lumi. Grass. The old seeds were only sleeping." The glowing-hex card
   keeps the one plain statement. Left for the lead: game/story's Bloom Core 25% memory
   (story/core_charge.gd) adds "The ground you clean down there turns green on its own."

4. **"Salvage Surge! A glowing hex north-west of you: 3x cubes."** (autoplay 13.1 and 29.0, story
   toast, shown) and its cut end "The surge faded. Next time!". The voice guide says no Salvage
   Surge, no 3x. The event is still on in data/events.json on both branches (game/story only dropped
   the "!"). NEEDS A DESIGN CALL (turn the event off, or rename it), not a text edit.

5. **WREN reads the card out, explains the button and shouts** (autoplay 13.6, then the card at 13.7).
   "Your Scoopie's bales are piling up, Lumi. I found plans for a Haul Bug: it carries bales to the
   scale. Build one at the Bot Bay!" / card "Build a Haul Bug / It carries your robots' bales to the scale."
   FIXED (data/research.json, unchanged on game/story): "Found them. The Haul Bug plans were in a
   Settler file marked 'Do not lose'."

6. **"Our signal is too weak" then "WREN's signal is clear now"** (autoplay 17.5 and 22.6).
   17.5 WREN "The Cradle still cannot find the way down, Lumi. Our signal is too weak." Four minutes
   later the Bloom Core 25% scene: WREN "There. The relay just locked on..." (game/story: "There. I
   can hear you properly now.") and then the toast "Bloom Core 25%: WREN's signal is clear now."
   Two different signals with one word; a child reads a contradiction. The toast also repeats what
   WREN just said. The scene starts on top of "Rocket built." and the new card "Fly to the next
   base" (21.8 to 22.1). Code (story/core_charge.gd, same on game/story): suggest the toast reads
   "Bloom Core 25%" only, or is dropped; NEEDS LOGIC to hold the scene until the card has settled.

7. **Garden Row wake: three toasts and two cards in 6 s** (autoplay 28.4 to 28.5).
   "Built: Workbench. It is this base's own." / "Windpump is awake. Garden Row keeps cleaning when
   you fly on. / Signal: 2 of 6 bases" / card "Wake base 2 of 6 / A woken base keeps cleaning, and
   makes the signal stronger. / [DONE]" (the card's why repeats the toast in the same second) /
   "While you were away, your robots here cleaned 9 hexes and earned 205 cubes." / card "Fly to the
   next base / Gantry Works built the Settlers' ships. It is still asleep. / > Head home: follow the
   beam to the tall smoke." (the situation says 'head home' for 0.1 min while the beam flips rocket,
   bench, rocket). Not fixed in text: tests/test_story_reasons.gd pins "signal stronger" in the
   hub_wake_2 reason. NEEDS LOGIC (do not unfold the why on [DONE] when the wake toast speaks; space
   the toasts; settle the situation line before showing it).

8. **Exclamation marks in the game's own voice, first 20 minutes** (all already rewritten on game/story):
   "Workbench fixed! Press E at it to buy upgrades." (0.2), "A part is buried nearby! Walk toward it
   until it beeps, then dig it up." (0.7), "Hex clean! Green can grow here now." (6.4), "Your robot
   cleaned a hex! It counts: 2 / 3" (9.6), "Something shiny turned up in the cleared rubble. An old
   CD!" (15.5), "Glim! He held on..." (6.8). On this branch's own data: "Rain! The clean ground
   greens faster while it lasts." (19.6) FIXED: "Rain. Clean ground greens faster while it lasts."
   (data/events.json; game/story still has the planting version "Rain! Your plants stay watered",
   so the merge must take this side).

9. **The rocket story vs the 8 Dec direction** (autoplay 17.5 to 17.7).
   WREN "The nearest one is on the coast, too far to walk. The pad here can still take a rocket." and
   card "Build the rocket / It flies you to Garden Row, the next base." match this branch's game,
   but the voice guide's facts and the owner's notes say Lumi WALKS to Garden Row and the first
   rocket is built there (and fails). game/story-journey has that order, but its step text is from
   before the cards pass ("Clean ground is room to plant", "Rebuild it at the workbench", "Your
   robots will keep this base clean while you are gone"). When the journey lands, these steps need
   rewriting in one go; do not merge either side's text as is.

10. **The card says the same thing twice at once** (real input 0.3). Checklist "Bring your chest to
    the trash bin" with the situation line "Your chest is full. Bring it to the bin." Then "Buy a
    workbench upgrade" also carries "Your chest is full. Bring it to the bin." NEEDS LOGIC (no
    situation line while the checklist step is the bin step).

11. **Two "buy" cards in a row** (real input 0.3 to 0.7; autoplay 0.1 to 0.7). Checklist "Buy a
    workbench upgrade", then the story card "Buy a bigger chest" (in the autoplay it appears already
    [DONE], because the chest was the checklist's upgrade). Order, not text.

12. **"More robots, more clean ground, even while you are away."** (story_reasons, robots_built
    goals). Nothing happens while the game is closed (owner item 110). FIXED: "More robots clean more
    ground at once."

13. **The Bot Bay card and WREN said the same idea** ("One small robot cannot clean a whole planet."
    / "The Settlers never sent one robot to do a job. Neither will I.", and robot2's "It is a big
    planet, and that is a small robot."). FIXED: the card says "The Bot Bay builds robots from the
    parts you find."

14. **The research card and WREN said the same thing** ("Old plans teach the workbench to build new
    machines." / "The Settlers left plans in everything they built. Your workbench can read them.").
    FIXED: WREN "The Settlers wrote plans into everything they built. They expected to need them again."

15. **WREN's crash brief repeats the card in the same second** (real input 0.0 to 0.1). Card "Fix the
    Settlers' old workbench: press E" / WREN "Fix the old workbench. Pick up trash, find parts, and
    build a signal tower so we can talk ag-". FIXED: "Start with the old workbench. Pick up trash,
    find parts, then build a signal tower so we can [glitch]talk ag[/glitch]" (tests/test_v1guide_guidance.gd
    still finds trash, parts, signal tower and the glitch).

16. **Two instructions at once** (real input 0.2). Toast "Workbench fixed! Press E at it to buy
    upgrades." lands with the card "Pick up trash: hold LMB". Low; timing.

17. **"While you were away, your robots here cleaned 9 hexes..."** (autoplay 28.5). In-game (Lumi
    back at a base), allowed on purpose by tests/test_offline_gone.gd, but it opens with the exact
    words of the removed offline message. Suggest "Since you left, your robots here cleaned 9 hexes
    and earned 205 cubes." (robots/sphere/crew_talk.gd, not in this pass's files).

18. **Lines that are never heard**. WREN is silent until the signal tower, so the step lines of dump3,
    compartment, baler, power and tower in data/objectives.json are never spoken in a normal game; the
    haul step's line is never spoken when the plans are not in yet (story/objectives.gd marks the step
    said and returns). They read as live text to anyone editing. For the lead: delete or keep.

19. **"Fly to the next base" with a price right after "Rocket built."** (autoplay 21.8: "cubes 103 /
    600 parts 24 / 30"). Nothing says what the cubes are for (fuel?). A child who just paid for the
    rocket will not know why it needs more.

20. WREN lines in this run that are already rewritten on game/story (merge takes that side):
    "...there you are. The signal's thin, but it's ours. Hello again, Lumi." (wake),
    "...another... voice? No. It doesn't talk. It just hums." and "...you made a friend. It's very
    small." (robot built), "Tap F: Glim scans your hex for junk you missed." (junk),
    "Scoopie Gizmo-01 assembled. It looks around, then gets to work."
