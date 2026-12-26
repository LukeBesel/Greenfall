class_name WalkOpening
extends RefCounted
## [v9a] Goal audit (owner, 2026-11-13: "getting stuck ... ruins the entire game. It all needs to be
## visual and easy to understand and work"). Plays the opening, New Game to the first robot, the
## way a player does: real key and mouse events from the input map, Lumi steered with W/A/S/D in
## the camera's frame (so he has to really get to the bench, the bin and the scale), the workbench
## bought by mouse clicks on its real price squares and buttons. For every step it checks that the
## step completes, that the card points somewhere in the world (beam or hex outline), and that wrong
## attempts are refused with a reason. Stuck cases tried: buying the wrong thing first and earning
## again, clicking a price you can't pay, the bin after the Baler, the Bot Bay before a clean hex.
##
## Shortcuts (said in the log as "note"): saving up (grinding cubes / parts past what one real
## load or bale shows) is a dev top-up to the step's price (the autoplay run reaches each of these
## prices by playing); when the walker can't steer round something in 40 s it is put there (a FAIL).
##
## --walk-opening[=S] (start after S s, default 6). Without --no-intro the intro is played first
## (Space pauses, Space resumes, Esc skips). Prints [walk-opening] lines, exit 1 on any failure.
## tools/check_exit.sh runs it with the tests.
##
## Save and reload: at a point in every step (and during the intro and WREN's first brief) the walk
## quits and comes back the way a player does: Esc, the pause menu's Quit (it saves) to the title,
## then Continue, which loads the save through the real path. In the intro (no pause menu: Esc
## skips it) it is a window close (the game saves on the close request), then a start again. Then the
## card, its count, the beam, the chest, what Lumi carries, the money and the step's state must be
## what they were, and the walk goes on from there (so the step can still be finished). Dev: the
## --fresh / --objective arguments are dropped before the first Continue (a restart has none), and
## --intro stays only while a windowed start would replay it. --walk-opening-no-reload skips this.
## Optional variants (not in check_exit):
## --walk-opening-full: no top-ups and no reloads: every price is earned by scooping, baling,
##   and selling; prints the game minutes each step took.
## --walk-opening-keys: scoop with X and bale with C. Use pointer clicks
##   only for menus. The default mouse and controller routes stay separate.
## --walk-opening-pad: the same walk on a controller (joypad events through the input map, buys by
##   A on the bench's focused row, Y closes).
## --pad-only: everything as gamepad events, and a failure for any key or key name
##   (tools/pad_only.gd). Works with every other route here and with --full-run.
## --walk-opening-crew: continue through two cleaners and the first automatic sale.
## --walk-opening-assist: with --walk-opening-crew, keep scooping alongside the first two workers.
## --walk-opening-early-haul: add to the fresh full crew + assist route to act on
##   Juno's optional Bot Bay tip. Without this flag the walk waits for ten blocks.
## --walk-opening-haul-tools: add to that early hire to buy Scoop Size I and
##   Chest Size II at the workbench after the driver's first sale.
## --walk-opening-garden: continue that full run's save through the Workshop, Wend
##   Bridge, a paid Garden Row crew and the Windpump. Requires --walk-opening-full.
##   Full walks fail on blocked routes and never place Lumi at a failed target.
## --walk-opening-gantry: continue that Windpump save through the first rocket,
##   failed climb, local crew, outpost and permanent repair at Gantry Works.
## --walk-opening-route=4, 5 or 6: continue the previous wake save through
##   Signal Heights, Fairground or Stack Works, respectively.
## --walk-opening-sale-tool=carry_stack or compactor_pressure visits
##   the bench after two paid bales in an earned run.
## --walk-opening-pairs: after buying carry_stack, press two bales
##   per trip while saving up for Juno and verify both receipts.
## --walk-opening-direct: buy Chest Size immediately after the first unload.
##   Earn every purchase at the normal price. The default walk keeps testing
##   recovery after an early detour into Scoop Speed.
## --walk-opening-rhythm: let go of Scoop 220 ms after the visible Press
##   prompt. Set --walk-opening-reaction-ms=320 to try a slower input.
## --walk-opening-drive: continue from Stack Works to the live departure
##   target, buy Mk V and fly to Ochre and back with normal controls.
## --walk-opening-drive=pickup: fly from Tank Hill to pick up an idle robot
##   and take it back to work on the paid ten-town save.
## --walk-opening-command[=resume]: direct the nearest cleaner at a staffed Stack Works.
## --walk-opening-requests: from the funded Stack Works save before launch,
##   buy the board, work a posted job and collect its reward at the bench.
## --walk-opening-crew-only: start on a fresh save at the Bot Bay objective with its
##   price in hand. Only the setup and later purchase budgets are staged.

const TAG: String = "[walk-opening]"

static var _toasts: Array[String] = []
static var _fails: Array[String] = []
static var _so: SliceOrbit
static var _w: Node
static var _p: Patch
static var _ob: Objectives
static var _tree: SceneTree
static var _keys: Dictionary = {}  # action -> held
static var _active: bool = false
static var _quit_skipped: bool = false  # the last _quit_and_continue could not quit (no pause menu there)
static var _next_so: SliceOrbit  # set by run_dev when the world is rebuilt after a Continue
static var _full: bool = false
static var _pad: bool = false
static var _mouse: Node = null  # tools/walk_mouse.gd: plays with the mouse alone (hold, tap, aim)
static var _harvest_keys := false
static var _reloads: bool = true
static var _ts: float = 1.0
static var _step_start_s: float = 0.0
static var _times: Array[String] = []
static var _rhythm := false
static var _reaction_ms := 220.0
static var _answered := false
static var _reading := ""
static var _grades := {"made": 0, "answered": 0, "hit": 0, "perfect": 0, "pure": 0, "lumpy": 0, "penalized": 0}
static var _face_value := 0.0


static func run_dev(so: SliceOrbit) -> void:
	if _active:  # the world rebuilt after Continue: the running walk picks it up
		_next_so = so
		return
	_active = true
	_full = DevHooks.has("walk-opening-full") or DevHooks.has("walk-opening-direct")
	_pad = DevHooks.has("walk-opening-pad")
	_harvest_keys = DevHooks.has("walk-opening-keys")
	_rhythm = DevHooks.has("walk-opening-rhythm")
	EventBus.cube_made.connect(_measure_press)
	_reloads = not (_full or _pad or DevHooks.has("walk-opening-no-reload"))
	_ts = maxf(Engine.time_scale, 1.0)
	_tree = so.w.get_tree()
	PadOnly.start(_tree)
	_pad = _pad or PadOnly.on
	_reloads = _reloads and not _pad
	await _tree.create_timer(DevHooks.get_f("walk-opening", 6.0), true, false, true).timeout
	if not await _bind(so):
		print("%s FAIL: no Lumi / objectives" % TAG)
		_tree.quit(1)
		return
	var mode := "full grind" if _full else ("reloads" if _reloads else "plain")
	if _harvest_keys:
		_check(not _pad and _event("scoop") != null and _event("cube") != null,
			"keyboard harvest needs X and C bindings and no controller override")
		if not _fails.is_empty():
			_finish()
			return
		mode += " with X/C and pointer purchases"
	elif _pad:
		mode += " with controller"
	if DevHooks.has("walk-opening-direct"):
		mode += ", Chest Size first"
	if _rhythm:
		_reaction_ms = clampf(DevHooks.get_f("walk-opening-reaction-ms", 220.0), 0.0, 1500.0)
		mode += ", following visible press cues at %.0f ms" % _reaction_ms
	if DevHooks.has("walk-opening-crew-only"):
		mode = "staged bay"
	var gantry := DevHooks.has("walk-opening-gantry")
	var onward := DevHooks.has("walk-opening-route")
	var drive := DevHooks.has("walk-opening-drive")
	var requests := DevHooks.has("walk-opening-requests")
	var painter := DevHooks.has("walk-opening-command")
	var onward_walk := painter or requests or drive or onward or gantry or DevHooks.has("walk-opening-garden")
	var early_assist := DevHooks.has("walk-opening-assist") and DevHooks.has("walk-opening-early-haul")
	if DevHooks.has("walk-opening-early-partner") and not early_assist:
		_check(false, "the partner walk needs --walk-opening-assist and --walk-opening-early-haul")
		_finish()
		return
	if DevHooks.has("walk-opening-haul-tools") and not early_assist:
		_check(false, "the tool comparison needs --walk-opening-assist and --walk-opening-early-haul")
		_finish()
		return
	if early_assist:
		if not (_full and DevHooks.has("fresh") and DevHooks.has("walk-opening-crew")
				and PlanetCfg.current == "verdance" and Settings.subtitles_enabled) or onward_walk \
				or DevHooks.has("walk-opening-crew-only") or DevHooks.has("walk-opening-spot"):
			_check(false, "active early hire needs fresh Verdance, subtitles, --walk-opening-full --walk-opening-crew and no staged or continuation route")
			_finish()
			return
		mode += ", acting on Juno's early Haul Bug tip"
	if painter:
		mode = "paint a working district at Stack Works"
	elif requests:
		mode = "earned Stack Works save to first request claim"
	elif drive:
		mode = "earned Stack Works save to Ochre and back"
		var drive_mode := DevHooks.get_s("walk-opening-drive", "")
		if drive_mode == "shuttle":
			mode = "Crew shuttle dispatch and saved assignments"
		elif drive_mode == "pickup":
			mode = "Tank Hill pickup and passenger flight"
		elif drive_mode in ["return", "yard", "next", "survey"]:
			mode = "Verdance return survey and optional town"
	elif onward:
		mode = "earned save to the next main base"
	elif gantry:
		mode = "earned Windpump save to Gantry Works"
	elif DevHooks.has("walk-opening-garden"):
		mode = "earned crew save to Garden Row"
	print("%s mode: %s" % [TAG, mode])
	EventBus.toast.connect(func(t: String, _k: String) -> void: _toasts.append(t))
	if onward_walk:
		if _full and not DevHooks.has("walk-opening-crew-only"):
			if painter:
				await load("res://tools/walk_opening_command.gd").run()
			elif requests:
				await load("res://tools/walk_opening_requests.gd").run()
			elif drive:
				await load("res://tools/walk_opening_drive.gd").run()
			elif onward:
				await load("res://tools/walk_opening_route.gd").run(int(DevHooks.get_f("walk-opening-route", 4.0)))
			else:
				await load("res://tools/walk_opening_garden.gd").run(3 if gantry else 2)
		else:
			_check(false, "Town visits need --walk-opening-full and an earned crew save")
		_finish()
		return
	if DevHooks.has("walk-opening-spot"):
		_reach = TargetReach.for_world(_w)
		await _spot_test()
		return
	if DevHooks.has("walk-opening-crew-only"):
		_reloads = false
		await load("res://tools/walk_opening_crew.gd").from_bay()
		_finish()
		return
	await _intro()
	await Loader.wait_done()  # its curtain lifts by the wall clock and holds Tab and V back: at --time-scale=6 the walk was faster
	await _brief_reload()
	# WREN's brief plays first after a skip (its lines run on the subtitle clock): wait on the
	# condition, long, not a tight time.
	await _wait(func() -> bool: return _ob.revealed and _input_on(), 300.0)
	_check(_ob.revealed and _input_on(), "after the intro: the card is up and Lumi takes input")
	await _key_strip()
	await _checklist()
	await _dump3()
	await _compartment()  # [v13goals] "Buy Scoop Size" is no step of its own any more
	await _baler()
	await _power()
	await _tower()
	await _glim()
	await _hex()
	await _bench2()
	await _robot()
	if DevHooks.has("walk-opening-crew") and _fails.is_empty():
		await load("res://tools/walk_opening_crew.gd").after_first()
		if _full and _fails.is_empty():
			_check(SaveManager.save_game(), "saved the earned crew for --walk-opening-garden")
	_check(_guide_checks >= 8, "the beam and trail were checked against the card %d times" % _guide_checks)  # [v10guide]
	_finish()


static func _finish() -> void:
	_release_all()
	PadOnly.finish()
	if DevHooks.has("clarity-strict") and DevHooks.has("clarity-log"):
		# This walk owns the exit code, so a completed route must still
		# fail when the HUD audit found a broken or overcrowded instruction.
		var audit := _w.get_node_or_null("ClarityLog") as ClarityLog if is_instance_valid(_w) else null
		_check(audit != null and ClarityLog.run_faults == 0, "guide audit across all scenes, %d faults" % ClarityLog.run_faults)
	EventBus.cube_made.disconnect(_measure_press)
	if _grades.made > 0:
		print("%s grades %s, face value %.1f, first Perfect achievement %s" % [TAG, _grades, _face_value, Achievements.is_unlocked("perfect_1")])
		if _rhythm:
			_check(_grades.answered > 0 and _grades.hit == _grades.answered, "rhythm: every answered cue earned a Perfect (%d/%d)" % [_grades.hit, _grades.answered])
	if _full:
		print("%s game minutes per step: %s" % [TAG, ", ".join(_times)])
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	_tree.quit(0 if _fails.is_empty() else 1)


# --- The steps ---------------------------------------------------------------------------------

static func _intro() -> void:
	var intro: Intro = _w.get("intro") as Intro
	if intro != null and DevHooks.has("intro"):  # it starts once the world is up
		# It starts after the loading screen's fade (wall clock): wait for it, not for a time.
		await _wait(func() -> bool: return intro.running or bool(GameState.flags.get("intro_done", false)), 900.0)
	if intro == null or not intro.running:
		print("%s note: no intro this run (--no-intro or a save)" % TAG)
		return
	if DevHooks.has("rusher"):  # tools/rusher.gd hammers Esc from the first frame
		(load("res://tools/rusher.gd") as GDScript).call("attach", _tree)
		await _wait(func() -> bool: return not intro.busy(), 60.0)
		await _wait(_input_on, 10.0)  # one Esc too many opens the pause menu, the rusher's next one shuts it
		_check(not intro.busy() and _input_on(), "intro: a hammered Esc skips it and gives the controls")
		return
	await _secs(4.0)
	if _reloads:  # the intro has no pause menu (Esc skips it): the window is closed mid-film
		var saved: String = "intro_done=%s brief=%s" % [str(GameState.flags.get("intro_done", false)), str(GameState.flags.get("onboard_brief", false))]
		await _quit_and_continue("during the intro", "close")
		intro = _w.get("intro") as Intro
		var again: bool = intro != null and intro.running
		_check(true, "quit during the intro (saved %s): after Continue the intro %s, Lumi at %s" % [saved, "plays again from the start" if again else "does not play", _yard(_p.global_position)])
		if not again:
			await _wait(func() -> bool: return _ob.revealed, 60.0)
			_check(_input_on(), "quit during the intro: after Continue Lumi takes input")
			return
		await _secs(4.0)
	var pauser: StoryPause = intro.get("_pauser") as StoryPause
	await _key_tap(KEY_SPACE)
	_check(pauser != null and pauser.paused, "intro: Space pauses the cinematic")
	await _secs(1.0)
	await _key_tap(KEY_SPACE)
	_check(pauser != null and not pauser.paused, "intro: Space again resumes it")
	await _key_tap(KEY_ESCAPE)
	await _wait(func() -> bool: return not intro.running, 15.0)
	_check(not intro.running, "intro: Esc skips it")
	var pm: Variant = _w.get("pause_menu")
	await _secs(0.5)
	_check(pm == null or not bool(pm.get("is_open")), "intro: the Esc that skipped did not also open the pause menu")


## Juno's Goals page unfolds the goal card; the same button folds it again.
static func _toggle_goals() -> void:
	await _tap(JunoHub.ask("goals") if _pad else JunoHub.GOALS)
	await _frames(6)


## Test the bindings on the device that actually moves Lumi.
static func _key_strip() -> void:
	if _pad:
		await _tap("boost")  # wake the controller with the stick centred
		_check(Settings.last_input_pad, "controller input switches the prompts")
	for it: Array in KeyHints.SHORT:
		var action := str(it[0])
		if _pad and action == JunoHub.GOALS:
			continue  # a tab of Juno's on a controller
		var ev := _event(action)
		var key := ""
		if _pad and ev != null:
			key = PadGlyphs.event_name(ev)
			var expected := PadGlyphs.badge(ev)
			_check(PromptGlyph.spec_for(action, true) == expected, "pad: %s badge matches its button" % it[1])
		elif ev is InputEventKey:
			key = OS.get_keycode_string((ev as InputEventKey).physical_keycode)
		_check(key != "" and Settings.glyph(action) == key, "key strip: '%s %s' matches the binding (%s)" % [Settings.glyph(action), str(it[1]), key])
	var cam: Node = _p.get("sphere_cam")
	if cam and "lens_view" in cam:
		var was: bool = bool(cam.get("lens_view"))
		await _tap("lens_view")
		if bool(cam.get("lens_view")) == was:  # who swallowed the key?
			var vp: Viewport = _p.get_viewport()
			print("%s debug V: focus %s, paused %s, modal %s, ts %.2f, view %s, input %s, scene %s" % [TAG, str(vp.gui_get_focus_owner()), str(_tree.paused),
				str(_w.call("any_modal_open")), Engine.time_scale, str(cam.get("view")), str(Input.is_action_pressed("lens_view")), str(_tree.current_scene)])
		_check(bool(cam.get("lens_view")) != was, "the old lens key still switches the lens view")
		await _tap("lens_view")
	var hud: Node = _w.get("hud")
	var gp: GoalsPanel = hud.get("goals") as GoalsPanel if hud else null
	if gp:
		var ex: bool = gp.expanded
		await _toggle_goals()
		_check(gp.expanded != ex, "key strip: %s opens the goal list" % Settings.glyph("open_juno" if _pad else JunoHub.GOALS))
		await _toggle_goals()
		_check(gp.expanded == ex, "key strip: the second input restores the goal list")
	var sv: Variant = _so.layers.get("survey") if _so.layers else null
	if sv is Object:
		var map_key := func() -> String: return JunoHub.ask("map") if _pad else "open_globe"
		await _tap(map_key.call())
		await _secs(0.5)
		_check(bool((sv as Object).get("is_open")), "key strip: %s opens the map" % Settings.glyph(map_key.call()))
		await _tap(map_key.call())
		await _secs(1.0)
		if not _pad and bool((sv as Object).get("is_open")):
			await _key_tap(KEY_ESCAPE)
			await _secs(1.0)
		_check(not bool((sv as Object).get("is_open")) and _input_on(), "key strip: map closes and Lumi moves again")


## The start yard has no trash bin: the full chest leads to its marked spot, and E builds it for free.
static func _build_bin(tut: Tutorial) -> void:
	var dep: Depot = _w.get("depot") as Depot
	_check(not Camp.bin_ok() and not dep.standing and "trash_bin" not in Camp.of(_w).standing(), "checklist 3: no trash bin stands after the crash landing")
	_check(not LockerCabinet.is_built(), "checklist 3: no Locker stands either (base level 2 opens it)")
	_check(Settings.glyph("interact") in tut.current_text(), "checklist 3: the card says build the bin with %s (%s)" % [Settings.glyph("interact"), tut.current_text()])
	_check(_beam_at(Objectives.bin_point(_w)), "checklist 3: the beam stands on the bin's marked spot")
	var dumps: int = int(GameState.stats.get("junk_dumps", 0))
	var cubes: float = GameState.get_currency("cubes").to_float()
	await _walk_to(func() -> Vector3: return dep.global_position, func() -> bool: return _p.global_position.distance_to(dep.global_position) < Depot.SPOT_REACH - 0.4, "the bin's spot")
	await _frames(3)
	_check(int(GameState.stats.get("junk_dumps", 0)) == dumps, "checklist 3: the empty spot takes no trash")
	await _wait(func() -> bool: return _shown_prompt() != "", 1.0)  # a busy machine draws it a few frames later
	var pr: String = _shown_prompt()
	_check(pr.begins_with(Settings.glyph("interact") + " "), "checklist 3: the prompt offers the bin (%s)" % pr)
	await _tap("interact")
	await _wait(func() -> bool: return dep.standing, 5.0)
	_check(dep.standing and Camp.bin_ok() and GameState.get_currency("cubes").to_float() >= cubes, "checklist 3: E built the trash bin, for free")
	await _secs(0.8)


## The restart checklist: fix the bench (E), pick up 8 pieces (hold LMB), the bin, buy an upgrade.
static func _checklist() -> void:
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	if tut == null or tut.done():
		print("%s note: checklist already done" % TAG)
		return
	var movement := Settings.glyph("move_forward") if Settings.last_input_pad else PromptGlyph.move_keys()
	if " " in movement and not Settings.last_input_pad:
		movement = Settings.glyph("move_forward")
	_check(tut.step_id() == "repair" and not _w.call("near_bench") and ObjectiveCard.key_of(tut.current_text()) == movement, "checklist 1: show movement on approach (%s)" % tut.current_text())
	await _secs(0.6)
	_check(_beam_at(_w.call("bench_pos")), "checklist 1: the beam stands on the bench")
	await _walk_to(func() -> Vector3: return _w.call("bench_pos"), func() -> bool: return bool(_w.call("near_bench")), "the bench")
	await _frames(3)
	_check(tut.step_id() == "repair" and Settings.glyph("interact") in tut.current_text(), "checklist 1: the card says fix the bench with %s (%s)" % [Settings.glyph("interact"), tut.current_text()])
	await _wait(func() -> bool: return _shown_prompt() != "", 1.0)  # a busy machine draws it a few frames later
	var pr: String = _shown_prompt()
	_check(pr.begins_with(Settings.glyph("interact") + " "), "checklist 1: at the bench the prompt names %s (%s)" % [Settings.glyph("interact"), pr])
	await _tap("interact")
	await _wait(func() -> bool: return tut.step_id() != "repair", 30.0)
	_check(Camp.bench_ok() and tut.step_id() == "scoop", "checklist 1: the repair input fixed the bench")
	_check(Settings.glyph("scoop") in tut.current_text(), "checklist 2: the card says hold %s (%s)" % [Settings.glyph("scoop"), tut.current_text()])
	await _secs(0.6)
	_check(not _beam_at(_w.call("bench_pos")), "checklist 2: the beam left the bench (the card is about the junk now)")
	await _scoop_load(1.0, 60.0)
	await _wait(func() -> bool: return tut.step_id() != "scoop", 5.0)
	_check(tut.step_id() == "dump", "checklist 2: holding Scoop collected eight pieces")
	await _reload("checklist 3, a full chest")
	tut = _w.get("tutorial") as Tutorial
	await _secs(0.6)
	var d0: int = int(GameState.stats.get("junk_dumps", 0))
	await _build_bin(tut)
	_check(int(GameState.stats.get("junk_dumps", 0)) > d0 or _beam_at(Objectives.bin_point(_w)), "checklist 3: the new bin took the chest at once, or the beam stands on the bin (beam %s, card '%s')" % [_yard(_beam()) if _beam() is Vector3 else "none", tut.current_text()])
	if int(GameState.stats.get("junk_dumps", 0)) == d0:
		await _to_bin()
	_check(int(GameState.stats.get("junk_dumps", 0)) > d0 and tut.step_id() == "upgrade", "checklist 3: the bin emptied the chest")
	if d0 == 0 and GameState.level_of("compartment_size") == 0:
		var price := Economy.upgrade_cost("compartment_size")
		_check(GameState.get_currency("cubes").gte(price), "checklist 4: the first load covers Chest Size")
	if DevHooks.has("walk-opening-direct"):
		_check(tut.current_text() == TranslationServer.translate("Buy a bigger chest"), "checklist 4: the first load suggests Chest Size")
		await _open_bench()
		_check(_sel(_ld()) == "compartment_size", "checklist 4: the first bench visit selects Chest Size")
		await _click_tag("compartment_size")
		await _close_bench()
		await _secs(0.6)
		_check(tut.done() and GameState.level_of("compartment_size") == 1, "checklist 4: the first unload bought Chest Size")
		_check(GameState.level_of("scoop_speed") == 0, "no extra purchase before the Baler")
		print("%s first upgrade: %d dumps, %.1f game seconds, %d cubes left" % [
			TAG, int(GameState.stats.get("junk_dumps", 0)), float(GameState.stats.get("time_played", 0.0)), _wallet("cubes")])


static func _dump3() -> void:
	if not await _on_step("dump3"):
		return
	if DevHooks.has("walk-opening-direct"):
		_check(_card(true) == TranslationServer.translate("Each load here helps pay for the Baler."), "dump3: the next loads pay for the Baler")
	_check(_card().contains("3") and _progress_label() != "", "dump3: the card counts the loads (%s %s)" % [_card(), _progress_label()])
	for k: int in 4:
		if _ob.current().get("id", "") != "dump3":
			break
		await _scoop_load(1.0, 60.0)
		if _ob.current().get("id", "") != "dump3":  # emptied on the way (junk by the bin): done already
			break
		var tgt: String = str(_ob.step_target(_ob.current()).get("to", ""))
		_check(tgt == "bin" and _ob.waypoint_target() is Vector3, "dump3: with a full chest the beam goes to the bin (%s)" % tgt)
		await _to_bin()
		if k < 2 and _ob.current().get("id", "") == "dump3":
			await _reload("dump3 after %d load%s" % [int(_ob.value_of(_ob.current())), "" if int(_ob.value_of(_ob.current())) == 1 else "s"])
	await _done("dump3")


## "Buy a bigger chest": first the stuck case (spend the cubes on something else), then the buy.
static func _compartment() -> void:
	if DevHooks.has("walk-opening-direct"):
		await _wait(func() -> bool: return _ob.step > _index("compartment"), 10.0)
		_check(_ob.step > _index("compartment"), "early Chest Size counts when the third load arrives")
		return
	if not await _on_step("compartment"):
		return
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	var cost: float = Economy.upgrade_cost("compartment_size").to_float()
	# A child buys the cheapest other thing first (Scoop Speed). Can they still afford the step later?
	await _earn(maxf(Economy.upgrade_cost("scoop_speed").to_float(), 1.0), false)
	await _open_bench()
	var ld: ListDetail = _ld()
	_check(ld != null and _sel(ld) == "compartment_size", "compartment: interacting at the bench opens on Chest Size (sel %s)" % (_sel(ld) if ld else "-"))
	await _click_tag("scoop_speed")
	_check(GameState.level_of("scoop_speed") == 1, "stuck test: Scoop Speed bought instead (cubes spent)")
	await _close_bench()
	if tut and not tut.done():
		_check(tut.done(), "checklist 4: any upgrade bought finishes the checklist")
	await _secs(0.6)
	var have: float = GameState.get_currency("cubes").to_float()
	if have < cost:
		# The third dump can happen while passing the bin on the way to
		# another load. A full chest takes priority until this one is sold.
		var full := _p.compartment.fill >= _p.capacity() * 0.98
		if full:
			_check(_ob.situation_to == "bin" and _beam_at(Objectives.bin_point(_w)),
				"stuck test: the full chest points to the bin while the price stays visible (%s)" % _ob.situation)
		else:
			_check_chest_price()
		_check(_progress_label().contains("/"), "compartment: saving up shows cubes / price (%s)" % _progress_label())
		await _open_bench()
		ld = _ld()
		_toasts.clear()
		var balance := GameState.get_currency("cubes").to_float()
		var shortage := Currencies.amount_text("cubes", Currencies.missing("cubes", cost))
		var old_gap := ListDetail.short_text({"cubes": cost})
		await _click_tag("compartment_size")
		_check(not _toasts.has(old_gap), "stuck test: the old shortfall is not queued behind the live price")
		var reason := str(ld.get("_d_req").text)
		_check(GameState.level_of("compartment_size") == 0 and is_equal_approx(GameState.get_currency("cubes").to_float(), balance)
			and reason.contains(shortage), "stuck test: the refused purchase keeps the wallet and shows the shortfall (%s)" % reason)
		await _close_bench()
		var c0: float = GameState.get_currency("cubes").to_float()
		await _scoop_load(1.0, 60.0)
		await _to_bin()
		_check(GameState.get_currency("cubes").to_float() > c0, "stuck test: the bin still pays, so the price can be earned again")
		if full and GameState.get_currency("cubes").to_float() < cost:
			await _wait(func() -> bool: return _ob.situation_price, 2.0)
			_check_chest_price()
	await _earn(cost, false)
	_check(str(_ob.step_target(_ob.current()).get("to", "")) == "bench", "compartment: with the cubes, the beam goes to the bench")
	await _reload("compartment, price in hand")
	await _open_bench()
	await _click_tag("compartment_size")
	_check(GameState.level_of("compartment_size") >= 1, "compartment: the price button buys Chest Size")
	await _close_bench()
	await _reload("compartment, just bought")
	await _done("compartment")


static func _check_chest_price() -> void:
	var missing := Currencies.missing_text("cubes", Economy.upgrade_cost("compartment_size").to_float())
	_check(str(_ob.step_target(_ob.current()).get("to", "")) == "hex" and _ob.situation_price and _ob.situation.contains(missing),
		"stuck test: short of the price, the card says how many cubes and points out to the trash (%s)" % _ob.situation)


static func _baler() -> void:
	if not await _on_step("baler"):
		return
	if GameState.get_currency("cubes").to_float() < Economy.upgrade_cost("baler").to_float():
		await _reload("baler, saving up")
	await _earn(Economy.upgrade_cost("baler").to_float(), false)
	await _open_bench()
	_check(_sel(_ld()) == "baler", "baler: the bench opens on the Baler")
	_toasts.clear()
	await _click_tag("baler")
	_check(Pace.baler_unlocked(), "baler: confirmed the purchase")
	# [clarity] One instruction, said once: the next card's why line says how to press a bale (the
	# toast said it a second time in the same seconds). It must still be on the card when the
	# bench closes, however long the player stayed in the menu.
	_check(not _said("bale"), "baler: no toast repeats the card (%s)" % str(_toasts))
	await _secs(ObjectiveCard.WHY_S + 2.0)  # a player who lingers at the bench
	await _close_bench()
	await _done("baler")
	var hud: Node = _w.get("hud")
	var gp: Node = hud.get("goals") as Node if hud else null
	var oc: ObjectiveCard = gp.get("objective") as ObjectiveCard if gp else null
	var why: Label = oc.get("_why") as Label if oc else null
	_check(why != null and why.is_visible_in_tree() and why.text.contains("[%s]" % Settings.bale_prompt()),
		"baler: the card says how to make a bale ('%s', shown %s)" % [why.text if why else "-", str(why.is_visible_in_tree()) if why else "-"])


static func _power() -> void:
	if not await _on_step("power"):
		return
	_check(_card(true).contains("[%s]" % Settings.bale_prompt()), "power: the card names the bale key %s (%s)" % [Settings.bale_prompt(), _card(true)])
	_check(KeyHints.items_for(true, true).any(func(it: Array) -> bool: return str(it[0]) == "cube"), "power: the full key list has 'press bale'")
	# The old habit: a chest to the bin. After the Baler the bin takes no loose junk; say why.
	if _p.compartment.fill >= _p.capacity() * 0.45:  # a chest left full from saving up: bale it first
		await _make_and_sell_bale()
	await _scoop_load(0.5, 40.0)
	await _wait(func() -> bool: return _p.compartment.pending <= 0.0, 3.0)
	print("%s note: power: chest for the bin test %.1f / %.1f" % [TAG, _p.compartment.fill, _p.capacity()])
	var bin0: Vector3 = _bin_side(4.5)
	# Counted from here: the way there may lead past the bin, and a line still up isn't drawn a second time.
	var fl0: int = _float_idx()
	_toasts.clear()
	await _walk_to(func() -> Vector3: return bin0, func() -> bool: return _flat(_p.global_position - bin0).length() < 1.5, "near the bin")
	var on_way: int = _floats_since(fl0).size()
	Pace._hint_t = -5000  # the line waits 5 real seconds between showings: at 6x an earlier pass by the bin hid it
	var f0: float = _p.compartment.fill
	await _to_bin()
	await _secs(1.5)
	print("%s note: power: lines on the way to the bin %d, at it %d" % [TAG, on_way, _floats_since(fl0).size() - on_way])
	_check(_p.compartment.fill >= f0 - 0.01, "power: the bin takes no loose junk after the Baler")
	var said: String = ", ".join(_floats_since(fl0)) + " | " + ", ".join(_toasts)
	_check(said.contains(TranslationServer.translate("The bin only takes bales now. Press [%s] to make one for the scale.") % Settings.bale_prompt()), "power: at the bin with loose junk, a line says to press a bale (%s)" % said)
	for k: int in 4:
		if int(GameState.stats.get("cubes_cashed", 0)) >= 3:
			break
		await _make_and_sell_bale("power, %d bale%s sold, one carried" % [int(GameState.stats.get("cubes_cashed", 0)), "" if int(GameState.stats.get("cubes_cashed", 0)) == 1 else "s"] if k == 1 else "", k == 0)
		if _full and DevHooks.has("walk-opening-sale-tool") and int(GameState.stats.get("cubes_cashed", 0)) == 2:
			await _sale_tool()
	await _done("power")
	if _rhythm:
		var earned := int(_grades.perfect) > 0
		var receipts: Array = GameState.flags.get("goals_done", [])
		_check(receipts.count("perfect_1") == int(earned) and (_ob.press_bonus > 0) == earned,
			"power: the third sale recognizes an earned Perfect once (+%d)" % _ob.press_bonus)


static func _sale_tool() -> void:
	var id := str(DevHooks.args["walk-opening-sale-tool"])
	var offers := Objectives.sale_tools(_ob.current())
	_check(offers.has(id), "two paid bales can cover %s, wallet %d" % [id, _wallet("cubes")])
	if not offers.has(id):
		return
	var gp := _w.hud.goals as GoalsPanel
	var tip := gp.objective._why
	var visible_offer := func() -> bool:
		return not gp.expanded and tip.is_visible_in_tree() and tip.text.contains(TranslationServer.translate("Optional bench upgrades"))
	await _wait(visible_offer, 8.0)
	_check(visible_offer.call(), "the compact card offers a choice before opening Goals")
	await _toggle_goals()
	await _frames(3)
	_check(gp.expanded and gp.objective._why.visible and gp.objective._why.text.contains(TranslationServer.translate(str(Economy.upgrade_defs[id].name))),
		"expanded Goals has the optional tool and the sale is still the job")
	await _toggle_goals()
	await _open_bench()
	_check(_sel(_ld()) == offers[0], "the first affordable tool has focus")
	var before := GameState.get_currency("cubes").to_float()
	var price := Economy.upgrade_cost(id).to_float()
	await _click_tag(id)
	await _close_bench()
	_check(GameState.level_of(id) == 1 and is_equal_approx(GameState.get_currency("cubes").to_float(), before - price),
		"%s spent %.0f cubes, %.2f left" % [id, price, GameState.get_currency("cubes").to_float()])
	_check(_ob.current().get("id") == "power" and Objectives.sale_tools(_ob.current()).is_empty()
		and _ob.step_target(_ob.current()).to == "hex" and int(GameState.stats.cubes_cashed) == 2,
		"the purchase keeps the street marked and the third sale open")


static func _tower() -> void:
	if not await _on_step("tower"):
		return
	await _earn_parts(SignalTower.next_cost())
	await _reload("tower, price in hand")
	await _open_bench()
	var scr: UpgradesScreen = _w.get("upgrades") as UpgradesScreen
	_check(str(scr.get("_tab")) == "patch" and _sel(_ld()) == "signal_tower", "tower: the bench opens on Upgrades, Signal Tower (%s %s)" % [str(scr.get("_tab")), _sel(_ld())])
	await _click_tag("signal_tower")
	_check(SignalTower.tier() >= 1, "tower: confirming builds the signal tower")
	await _close_bench()
	await _done("tower")


static func _glim() -> void:
	if not await _on_step("glim"):
		return
	var cost: Dictionary = YardBuilds.def("glim").get("cost", {})
	if not GameState.can_afford_all(cost):
		_check(_ob.situation != "" and (_ob.situation_price or _ob.situation_kind == "part"),
			"glim: short of the price, the card says what is missing (%s)" % _ob.situation)
		await _reload("glim, saving up")
	await _earn_parts(cost)
	await _open_bench()
	_check(_sel(_ld()) == "glim", "glim: the bench opens on Repair Juno (%s)" % _sel(_ld()))
	await _click_tag("glim")
	await _close_bench()
	if _reloads:
		await _secs(1.0)
		if not bool(GameState.flags.get("glim_repaired", false)):
			await _reload("glim, mid-repair")
		else:
			print("%s note: the Juno repair is instant (no mid-repair state to save)" % TAG)
	Engine.time_scale = _ts if _full else maxf(4.0, _ts)
	await _wait(func() -> bool: return bool(GameState.flags.get("glim_repaired", false)) and _input_on(), 60.0)
	Engine.time_scale = _ts
	_check(bool(GameState.flags.get("glim_repaired", false)), "glim: confirmed the repair and Juno took off")
	await _done("glim")


static func _hex() -> void:
	if not await _on_step("hex"):
		return
	# Check the lock before earning. Selling the bales needed for this
	# purchase can itself clear a hex. _bench2 earns the price after that.
	var why: String = BenchTiers.block_reason(_w)
	_check(why.contains("hex"), "bench2 before a clean hex: the Bot Bay says 'Clean 1 hex first' (%s)" % why)
	await _secs(0.6)
	var h: int = _ob.target_hex
	_check(h >= 0, "hex: a target hex is picked and outlined")
	var ol: ObjectiveHex = _ob.outline
	_check(ol != null and ol.is_visible_in_tree(), "hex: its outline shows on the ground")
	_check(_progress_label().ends_with("%"), "hex: the card shows the %% cleaned (%s)" % _progress_label())
	var f: HexField = _w.get("field") as HexField
	var t0: float = _gt()
	var resets: int = 0
	var mid: bool = false
	while int(GameState.stats.get("hexes_cleaned", 0)) < 1 and _gt() - t0 < 600.0:
		if not mid and f.removed_fraction(h) > 0.4:
			mid = true
			await _reload("hex, %d%% clean" % int(f.removed_fraction(h) * 100.0))
			f = _w.get("field") as HexField
			_check(_ob.target_hex == h, "hex: the same hex stays outlined mid-clean (%d, was %d)" % [_ob.target_hex, h])
		if _answered or _p.compartment.fill >= _p.capacity() * 0.9:
			await _tap("cube")  # a bale, left behind
			await _secs(2.0)
		var pid: int = _liftable(f, h)
		if pid < 0 and resets < 3:  # every piece left was skipped once: try them again (other angles)
			resets += 1
			_skip.clear()
			continue
		if pid < 0:
			break
		await _scoop_piece(f, pid)
	var left: Array[String] = []
	for q: int in f.hex_pieces[h]:
		if f.piece_alive[q] == 1:
			left.append("%s %s" % [_yard(f.piece_pos[q]).split(" =")[0], "liftable" if Pace.can_lift(f, q) else "too big"])
	_check(int(GameState.stats.get("hexes_cleaned", 0)) >= 1, "hex: holding Scoop on the outlined hex's junk cleans it (%d%%%s)" % [int(f.removed_fraction(h) * 100.0), "" if int(GameState.stats.get("hexes_cleaned", 0)) >= 1 else "; left: " + ", ".join(left.slice(0, 8))])
	await _done("hex")


static func _bench2() -> void:
	if not await _on_step("bench2"):
		return
	await _earn_parts(BenchTiers.next_cost())
	await _reload("bench2, price in hand")
	# [v10pace] The Bot Bay is its own machine: a build that then stands in the yard.
	var bay: BotBay = BotBay.of(_w)
	_check(bay != null and not bay.visible, "bench2: no Bot Bay stands before it is built")
	var spot: Node3D = _w.get_node_or_null("BuildSpot_bot_bay") as Node3D
	_check(spot != null and spot.visible, "bench2: its spot in the yard is marked")
	await _open_bench()
	var scr: UpgradesScreen = _w.get("upgrades") as UpgradesScreen
	_check(str(scr.get("_tab")) == "patch" and _sel(_ld()) == "bot_bay", "bench2: the bench opens on the Bot Bay under Base (%s / %s)" % [str(scr.get("_tab")), _sel(_ld())])
	var balances := {"parts": GameState.get_currency("parts").to_float(), "cubes": GameState.get_currency("cubes").to_float()}
	await _click_tag("bot_bay")
	_check(BenchTiers.tier() >= 2 and BotBay.built(), "bench2: confirming builds the Bot Bay")
	var kit := BenchTiers.def(2)
	for id: String in balances:
		var net := float(kit["grants"][id]) - float(kit["cost"][id])
		_check(GameState.get_currency(id).to_float() + 0.001 >= float(balances[id]) + net,
			"bench2: paid kit of %d %s" % [int(kit["grants"][id]), id])
	_check((_w.get("fleet") as Fleet).can_build("scoopie"), "bench2: the first hire is affordable immediately")
	_check(not UpgradesScreen.tab_visible("bots", _w), "bench2: the workbench has no Bots tab")
	await _close_bench()
	await _secs(1.0)
	_check(bay != null and bay.visible, "bench2: the Bot Bay stands in the yard")
	_check(_w.get_node_or_null("BuildSpot_bot_bay") == null, "bench2: the spot's marks are gone")
	await _done("bench2")


static func _robot() -> void:
	if not await _on_step("robot"):
		return
	var fl: Fleet = _w.get("fleet") as Fleet
	await _earn_parts({"cubes": fl.build_cost("scoopie").to_float(), "parts": fl.build_parts("scoopie").to_float()})
	# [v10pace] Robots are built at the Bot Bay: the beam stands on it, E opens its own screen.
	var bay: BotBay = BotBay.of(_w)
	await _secs(0.6)
	_check(_beam_at(bay.stand_point(), 3.0), "robot: the beam stands on the Bot Bay")
	await _reload("robot, the Bot Bay built")
	bay = BotBay.of(_w)
	fl = _w.get("fleet") as Fleet  # the reload built a new world
	_check(bay != null and bay.visible, "robot: the Bot Bay stands before the first hire")
	await _open_bay()
	_check(bay.is_open() and str(bay.screen.get("_tab")) == "bots", "robot: interacting at the Bot Bay opens its own screen (%s)" % (str(bay.screen.get("_tab")) if bay.screen else "-"))
	_check(_sel(_ld()) == "build_scoopie", "robot: on the Scoopie (%s)" % _sel(_ld()))
	await _click_tag("build_scoopie")
	_check(fl.robot_total() == 0, "robot: paying starts assembly without spawning")
	await _collect_order("scoopie", -1, true)
	_check(fl.robot_total() >= 1, "robot: releasing builds the Scoopie")
	await _secs(1.2)
	_check(not bay.is_open() and _input_on(), "robot: the screen closes by itself to show the first robot roll out")
	var os_: OrbitSites = OrbitSites.of(_w)
	_check(os_ != null and not os_.rocket_spot.visible and not os_.rocket_unlocked(), "robot: no rocket stands on the pad yet")
	await _reload("robot, just built")
	await _done("robot")
	_check(str(_ob.current().get("id", "")) == "hex3", "robot: the next step comes (%s)" % str(_ob.current().get("id", "")))


# --- Save, quit and Continue ------------------------------------------------------------------

## [v9a] What holds Lumi when a walk fails (CI wedged twice by the lake west of the bin bay, where
## a spot probe sees open ground): the body, the floor, the water, his contacts, the colliders round
## him and a 0.5 m map at his body's height ('#' solid, 'j' junk, '~' water, '@' Lumi, 'T' target dir).
static var _trail: Array[String] = []


## [v9a] He never left the spot with the keys held: what the game was given and what it did with it.
static func _freeze_report(what: String, target: Vector3) -> void:
	var motor := _p.sphere_motor
	if motor:
		print("%s physical contacts %d, grounded %s, perch %.2f, shut %s, yard local %s" % [TAG, motor.hits.size(), motor.grounded, motor._perch, _p._is_shut(), _so.sites.sm.pad_xf(_so.sites.rocket_site()).affine_inverse() * _p.global_position])
		for hit: KinematicCollision3D in motor.hits:
			print("%s contact %s normal %s" % [TAG, hit.get_collider(), hit.get_normal()])
	var u: Vector3 = _p.global_position.normalized()
	var cam: Node = _p.get("sphere_cam")
	var fr: Basis = cam.get("frame") if cam and "frame" in cam else _p.global_basis
	var mv: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish: Vector3 = fr.x * mv.x + fr.z * mv.y
	var wdir: Vector3 = _flat(target - _p.global_position).normalized()
	var pm: Node = _w.get("pause_menu")
	var scr: Node = _w.get("upgrades")
	print("%s frozen %s at %s: walker keys %s, Input vector %s, cam view %s frame det %.2f, wish %.2f m toward the target %.2f, shore clamp of the wish %.2f (of the straight way %.2f), input on %s, tree paused %s, time scale %.2f, pause menu %s, bench open %s, cubing %.2f, speed stat %.2f, motor speed %.2f hv %.2f, velocity %.2f, carried %d, chest %.1f pending %.1f" % [TAG, what, _yard(_p.global_position).split(" =")[0], str(_keys), str(mv),
		str(cam.get("view")) if cam else "-", fr.determinant(), wish.length(), wish.normalized().dot(wdir),
		Patch.shore_clamp_at(_p.global_position, u, wish, 1.2, Callable(_p, "_water_at")).length() if wish.length() > 0.01 else -1.0,
		Patch.shore_clamp_at(_p.global_position, u, wdir, 1.2, Callable(_p, "_water_at")).length(),
		str(_input_on()), str(_tree.paused), Engine.time_scale, str(pm != null and bool(pm.get("is_open"))), str(scr != null and bool(scr.get("is_open"))),
		float(_p.get("_cubing")), _p.stat("move_speed"), (_p.get("sphere_motor") as SphereMotor).speed, (_p.get("sphere_motor") as SphereMotor).hv.length(), _p.velocity.length(), _p.carried.size(), _p.compartment.fill, _p.compartment.pending])


	# Round him, every 22.5 degrees from the straight way: land (.) or water (~) one tick's first
	# step ahead (5 mm), at 0.15 m, 0.6 m and at the shore rule's probe (1.2 m).
	var rows: Array[String] = []
	for dist: float in [0.005, 0.15, 0.6, 1.2]:
		var row: String = ""
		for k: int in 16:
			row += "~" if bool(_p.call("_water_at", _p.global_position + wdir.rotated(u, TAU * k / 16.0) * dist)) else "."
		rows.append("%s m %s" % [str(dist), row])
	print("%s frozen ring (from the straight way, turning): %s; hex here %d water %s" % [TAG, " | ".join(rows), (_w.get("field") as HexField).hex_at(_p.global_position), str(_p.call("_water_at", _p.global_position))])


static func _stuck_report(what: String, target: Vector3) -> void:
	print("%s stuck trail (each game s): %s" % [TAG, " ".join(_trail)])
	var m: SphereMotor = _p.get("sphere_motor") as SphereMotor
	var u: Vector3 = _p.global_position.normalized()
	print("%s stuck %s: at %s, velocity %.2f m/s (tangent %.2f), motor hv %.2f grounded %s ground normal tilt %.0f deg, on floor %s, in water %s (reach: %s), cubing %.1f, carried %d, input %s" % [TAG, what, _yard(_p.global_position),
		_p.velocity.length(), _flat(_p.velocity).length(), m.hv.length() if m else -1.0, str(m.grounded) if m else "-", rad_to_deg(acos(clampf(m.ground_normal.dot(u), -1.0, 1.0))) if m else -1.0,
		str(_p.is_on_floor()), str(_p.call("_water_at", _p.global_position)), _reach.why_ground(u) if _reach else "-", float(_p.get("_cubing")), _p.carried.size(), str(_keys)])
	# [v9a] Why keys may not move him: input off (a scene took it), the shore rule (every way ahead
	# is lake for the motor's hex test), a modal open.
	var wdir: Vector3 = _flat(target - _p.global_position).normalized()
	var clamp_out: Vector3 = Patch.shore_clamp_at(_p.global_position, u, wdir, 1.0, Callable(_p, "_water_at"))
	var pm: Node = _w.get("pause_menu")
	print("%s stuck why: input on %s, shore clamp toward the target %.2f (1 = free, 0 = all lake), hex here %d water %s, pause %s, ui modal %s, mouse %s" % [TAG, str(_input_on()), clamp_out.length(),
		(_w.get("field") as HexField).hex_at(_p.global_position), str(_p.call("_water_at", _p.global_position)), str(pm != null and bool(pm.get("is_open"))), str(_tree.root.gui_get_focus_owner()), str(Input.mouse_mode)])
	if m:
		for h: KinematicCollision3D in m.hits:
			var co: Object = h.get_collider()
			print("%s stuck contact: %s normal tilt %.0f deg, %.2f m off" % [TAG, str((co as Node).get_path()) if co is Node else str(co), rad_to_deg(acos(clampf(h.get_normal().dot(u), -1.0, 1.0))), _flat(h.get_position() - _p.global_position).length()])
	var space: PhysicsDirectSpaceState3D = _p.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.0
	q.shape = sph
	q.collision_mask = _p.collision_mask
	q.transform = Transform3D(Basis(), _p.global_position + u * 0.6)
	q.exclude = [_p.get_rid()]
	var seen: Dictionary = {}
	for hit: Dictionary in space.intersect_shape(q, 24):
		var co2: Object = hit.get("collider")
		var nm: String = str((co2 as Node).get_path()) if co2 is Node else str(co2)
		if not seen.has(nm):
			seen[nm] = true
			print("%s stuck near: %s%s" % [TAG, nm, " (junk)" if co2 is JunkCube else ""])
	var fr: Basis = SphereGrid.frame(u)
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, 0.6, 0.45)
	q.shape = box
	var tdir: Vector3 = _flat(target - _p.global_position).normalized()
	for zi: int in range(-6, 7):
		var row: String = ""
		for xi: int in range(-6, 7):
			var at: Vector3 = _p.global_position + fr.x * (xi * 0.5) + fr.z * (zi * 0.5)
			var ch: String = "."
			if xi == 0 and zi == 0:
				ch = "@"
			elif bool(_p.call("_water_at", at)) or (_reach and _reach.why_ground(at.normalized()) == "water"):
				ch = "~"
			else:
				q.transform = Transform3D(fr, at + u * 0.6)
				for hit2: Dictionary in space.intersect_shape(q, 4):
					ch = "j" if hit2.get("collider") is JunkCube else "#"
					if ch == "#":
						break
			var o: Vector3 = (fr.x * xi + fr.z * zi).normalized() if (xi != 0 or zi != 0) else Vector3.ZERO
			if ch == "." and o.dot(tdir) > 0.97 and abs(xi) + abs(zi) > 2:
				ch = "T"
			row += ch
		print("%s stuck map %s" % [TAG, row])


## Dev: --walk-opening-spot=x,z[;x,z...] (yard metres): after the card is up, Lumi is put at each
## spot and walks (keys) to the bench and to the bin; a stuck prints the report above.
static func _spot_test() -> void:
	_steer_log = DevHooks.has("walk-opening-steer-log")
	Patch.shore_old = DevHooks.has("walk-opening-shore-old")
	await _wait(func() -> bool: return _ob.revealed and _input_on(), 300.0)
	_p.compartment.fill = _p.capacity()  # a full chest, as when he heads for the bin
	var xf: Transform3D = _so.globe.sites[0]["transform"] as Transform3D
	if DevHooks.has("walk-opening-yard-dump"):  # [v9a] dev: the yard's salvage colliders against the ways to the scale
		var spots: Dictionary = {"start": _p.global_position, "bench": _w.call("bench_pos"), "bin": Objectives.bin_point(_w), "scale": (_w.get("depot") as Node3D).global_position}
		for k: String in spots:
			print("%s yard %s at %s" % [TAG, k, _yard(spots[k]).split(" =")[0]])
		var inv: Transform3D = xf.affine_inverse()
		for n: Node in _w.find_children("*", "CollisionShape3D", true, false):
			if not str(n.get_path()).contains("Salvage"):
				continue
			var c: Vector3 = (n as Node3D).global_position
			var l: Vector3 = inv * c
			var line: Array[String] = []
			for k: String in ["start", "bench", "bin"]:
				var a: Vector3 = inv * (spots[k] as Vector3)
				var b: Vector3 = inv * (spots["scale"] as Vector3)
				var ab := Vector2(b.x - a.x, b.z - a.z)
				var t: float = clampf(Vector2(l.x - a.x, l.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
				line.append("%s-scale %.1f m" % [k, Vector2(l.x - a.x, l.z - a.z).distance_to(ab * t)])
			print("%s yard salvage %s at (%.1f, %.1f) h %.1f: %s" % [TAG, str(n.get_path()).get_slice("Dressing/", 1), l.x, l.z, l.y, ", ".join(line)])
	var spots: String = DevHooks.get_s("walk-opening-spot", "")
	if not spots.contains(","):
		spots = "-20.1,5.4;-21.3,5.6"  # the two CI wedges
	for sp_goals: String in spots.split(";"):
		# [v9a] "x,z" plays every --walk-opening-spot-goals goal there; "x,z@g1+g2" only its own goals
		var sp: String = sp_goals.get_slice("@", 0)
		var goals: PackedStringArray = sp_goals.get_slice("@", 1).split("+") if "@" in sp_goals else DevHooks.get_s("walk-opening-spot-goals", "bench,bin").split(",")
		var xz: PackedStringArray = sp.split(",")
		var at: Vector3 = _so.globe.terrain.ground((xf * Vector3(float(xz[0]), 0.0, float(xz[1]))).normalized())
		for goal: String in goals:  # [v9a] also "scale"
			if goal == "shore":  # [v9a] pressed against the lake's edge, every key direction either moves him or is all lake
				_stand(at, _w.call("bench_pos"))
				await _secs(0.5)
				var combos: Array = [["move_forward"], ["move_forward", "move_right"], ["move_right"], ["move_right", "move_back"], ["move_back"], ["move_back", "move_left"], ["move_left"], ["move_left", "move_forward"]]
				var cam2: Node = _p.get("sphere_cam")
				var dead: int = 0
				var wet: int = 0
				for into: Array in combos:
					for along: Array in combos:
						for a: String in into:  # into the shore first (as far as the lake lets him)
							_hold_action(a, true)
						await _secs(1.2)
						_release_all()
						await _frames(2)
						var p0: Vector3 = _p.global_position
						Patch.shore_trace_start(true)
						for a: String in along:
							_hold_action(a, true)
						await _secs(0.8)
						var mv: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
						var fr2: Basis = cam2.get("frame")
						var wish: Vector3 = fr2.x * mv.x + fr2.z * mv.y
						var uu: Vector3 = _p.global_position.normalized()
						var cl: float = Patch.shore_clamp_at(_p.global_position, uu, wish, 1.2, Callable(_p, "_water_at")).length()
						var went: float = _flat(_p.global_position - p0).length()
						var bumped: bool = not (_p.get("sphere_motor") as SphereMotor).hits.is_empty()  # against the bin or a prop: not the lake's doing
						if bool(_p.call("_water_at", _p.global_position)):
							wet += 1
							print("%s spot %s shore: IN THE LAKE at %s after %s then %s" % [TAG, sp, _yard(_p.global_position).split(" =")[0], str(into), str(along)])
						# [lake] Dead = the shore rule gave him a way and he did not take it. Judged tick by tick
						# from the game's own rule (Patch.shore_stats; ticks on a steep bank or against a prop are
						# left out, that is not the lake's doing). With a way free his speed must close on the
						# speed the rule asks for on every tick, as the motor does (0.0125 m/s a tick at the least):
						# - stalled: 0.2 s on end (24 ticks) more than a quarter off that speed and not closing, or
						# - more than 2 ticks stood still with a way free, or
						# - the slide changed sides more than twice in the hold (a held key keeps its side), or
						# - the ground covered in the whole hold is under a quarter of what the rule allowed
						#   (from a clamp of 0.05 up, as before).
						# Where he ended against where he began (`went`) is printed, not judged: the press "into"
						# leaves him sliding along the shore at up to 3.9 m/s, the next key turns him round, and
						# 0.4 m back then 0.4 m on is 0 m gone with Lumi moving all the time (2 of the 3 failures
						# seen were that); and a way that closes at the end of the hold is no dead key either.
						var st: Dictionary = Patch.shore_stats
						var allowed: PackedFloat32Array = st["allowed"]
						var gap: PackedFloat32Array = st["gap"]
						var ms: float = _p.stat("move_speed")
						var let_all: float = 0.0
						for v: float in allowed:
							let_all += v
						var stall: int = 0
						var run: int = 0
						for i: int in range(1, gap.size()):
							var asked: float = allowed[i] * Engine.physics_ticks_per_second
							if gap[i] >= 0.0 and gap[i - 1] >= 0.0 and gap[i] > maxf(0.25 * asked, 0.05) and gap[i] > gap[i - 1] - 0.002:
								run += 1
								stall = maxi(stall, run)
							else:
								run = 0
						var frozen: bool = stall >= 24 or int(st["still"]) > 2 or int(st["flips"]) > 2 or (let_all > 0.05 * ms * 0.8 and float(st["path"]) < 0.25 * let_all)
						if frozen and not bumped:
							dead += 1
							print("%s spot %s shore: DEAD after pressing %s into the shore, %s held 0.8 s moved %.3f m (path %.3f m of the %.3f m the rule let him, stalled %d ticks on end, %d ticks still, %d side swaps, %d settled) though the shore rule lets him go (clamp at the end %.2f) at %s" % [TAG, sp, str(into), str(along), went, float(st["path"]), let_all, stall, int(st["still"]), int(st["flips"]), int(st["put_backs"]), cl, _yard(_p.global_position).split(" =")[0]])
							_freeze_report("the shore", _p.global_position + wish * 3.0)
							for ln: String in Patch.shore_trace:
								print("%s   tick %s" % [TAG, ln])
						if DevHooks.has("walk-opening-shore-log") and cl > 0.05 and not bumped and (went < 0.15 or int(st["put_backs"]) + int(st["flips"]) + int(st["still"]) + int(st["pocket"]) > 0):
							print("%s spot %s shore: note after %s, %s held 0.8 s moved %.3f m (clamp %.2f) at %s: path %.3f m of %.3f m let, stalled %d ticks, settled %d (stopped %d, slid %d, hopped %d), flips %d, still %d, no way %d (pocket %d), hindered %d" % [TAG, sp, str(into), str(along), went, cl, _yard(_p.global_position).split(" =")[0], float(st["path"]), let_all, stall, int(st["put_backs"]), int(st["stopped"]), int(st["slid"]), int(st["hopped"]), int(st["flips"]), int(st["still"]), int(st["no_way"]), int(st["pocket"]), int(st["hindered"])])
							if DevHooks.has("walk-opening-shore-ticks") and int(st["put_backs"]) + int(st["flips"]) > 3:
								for ln: String in Patch.shore_trace:
									print("%s   tick %s" % [TAG, ln])
						Patch.shore_trace_start(false)
						_release_all()
						await _frames(2)
					_stand(at, _w.call("bench_pos"))
					await _secs(0.3)
				_check(dead == 0, "shore %s: on the lake's edge every key direction moves Lumi or is all lake (%d dead of 64)" % [sp, dead])
				_check(wet == 0, "shore %s: the keys never took him into the lake (%d of 64)" % [sp, wet])
				continue
			if goal.begins_with("pt:"):  # [v9a] to a yard point, "pt:x:z" (the Bot Bay's stand point is 6.0:7.6)
				var gx: PackedStringArray = goal.split(":")
				var gp: Vector3 = _so.globe.terrain.ground((xf * Vector3(float(gx[1]), 0.0, float(gx[2]))).normalized())
				_stand(at, gp)
				await _secs(1.0)
				var tp: float = _gt()
				await _walk_to(func() -> Vector3: return gp, func() -> bool: return _flat(_p.global_position - gp).length() < 1.6, "the point %s" % goal, 1.2)
				print("%s spot %s -> %s: %.1f game s, ends %.1f m from it" % [TAG, sp, goal, _gt() - tp, _flat(gp - _p.global_position).length()])
				continue
			if goal.begins_with("into:"):  # [v14qa] "into:x:z": W held 3 s from the spot straight at yard point x,z (no steering); prints where he stops
				var gi: PackedStringArray = goal.split(":")
				var tp: Vector3 = _so.globe.terrain.ground((xf * Vector3(float(gi[1]), 0.0, float(gi[2]))).normalized())
				_stand(at, tp)
				_so.cam.reset_frame(_p.forward())
				_so.cam.snap()
				await _secs(3.0)  # far spots: the town's colliders stream in round him
				_stand(at, tp)
				await _secs(0.3)
				var best: float = INF
				var t_e: float = _gt() + 3.0
				while _gt() < t_e:
					_hold_action("move_forward", true)
					await _frames(1)
					best = minf(best, _flat(tp - _p.global_position).length())
				_release_all()
				var hits: Array = (_p.get("sphere_motor") as SphereMotor).hits
				var what: String = ""
				for h: Variant in hits:
					var col: Variant = (h as KinematicCollision3D).get_collider() if h is KinematicCollision3D else null
					if col is Node:
						what = str((col as Node).get_path()).get_slice("/root/", 1).right(90)
				print("%s spot %s into %s: closest %.2f m, ends %s, touching %s" % [TAG, sp, goal, best, _yard(_p.global_position).split(" =")[0], what if what != "" else "-"])
				continue
			if goal == "farbale":  # [v14qa] bales left lying far from Lumi stay where they lie (no ground collider out there)
				var fell0: int = int(GameState.stats.get("cubes_fell", 0))
				var put: Array = []
				var fwd0: Vector3 = _flat(_p.global_position - (_w.get("depot") as Node3D).global_position).normalized()  # away from the scale (it would sell the near one)
				if fwd0.length() < 0.5:
					fwd0 = _flat(Vector3(1, 0, 0)).normalized()
				for dist: float in [6.0, 150.0, 300.0, 600.0]:
					var info: Dictionary = Economy.evaluate_cube({"plastic": 6.0, "metal": 2.0}, 10.0)
					var c: JunkCube = JunkCube.create(info["value"], info)
					_w.call("add_cube", c)
					var gp: Vector3 = _so.globe.terrain.ground((_p.global_position + fwd0 * dist).normalized())
					c.global_position = gp + gp.normalized() * 0.4
					put.append([c, gp, dist])
				await _secs(15.0)
				for e: Array in put:
					if not is_instance_valid(e[0]):
						print("%s spot farbale %.0f m: the bale is gone (freed)" % [TAG, e[2]])
						_check(false, "farbale: the bale left %.0f m from Lumi is still there" % e[2])
						continue
					var c2: JunkCube = e[0]
					var moved: float = (c2.global_position - (e[1] as Vector3)).length()
					print("%s spot farbale %.0f m: moved %.2f m, %.1f m from Lumi, parked %s" % [TAG, e[2], moved, c2.global_position.distance_to(_p.global_position), str(c2.get("parked"))])
					_check(moved < 1.5, "farbale: a bale %.0f m from Lumi stays where it lies (moved %.1f m)" % [e[2], moved])
				_check(int(GameState.stats.get("cubes_fell", 0)) == fell0, "farbale: no bale fell into the planet (%d)" % (int(GameState.stats.get("cubes_fell", 0)) - fell0))
				var near: Array = put[1]
				if not is_instance_valid(near[0]):
					continue
				_stand((near[1] as Vector3) - fwd0 * 8.0, near[1])
				await _secs(8.0)
				# [merge] On a busy runner the bales' wake-up pass can come later (the ground's collider
				# streams in round Lumi first): up to 60 s more, checked each second.
				for k: int in 60:
					if not is_instance_valid(near[0]) or not bool((near[0] as JunkCube).get("parked")):
						break
					await _secs(1.0)
				var c3: JunkCube = near[0]
				var moved3: float = (c3.global_position - (near[1] as Vector3)).length()
				print("%s spot farbale: Lumi walked up to the 150 m bale: parked %s, moved %.2f m" % [TAG, str(c3.get("parked")), moved3])
				_check(not bool(c3.get("parked")) and moved3 < 1.5, "farbale: with Lumi near it the bale is a loose bale again, on the ground")
				continue
			if goal == "shackwall":  # [v14qa] the lean-to built: W held into each wall from outside never takes Lumi through it
				var shack: Node3D = null
				for n: Node in _w.find_children("Shack", "Node3D", true, false):
					shack = n as Node3D
				if shack == null:
					_check(false, "shackwall: the lean-to is in the yard")
					continue
				if not YardBuilds.built("shack"):  # not built yet: no wall stands there, none may stop him
					var a0: Vector3 = shack.global_transform * Vector3(1.45, 0, -2.4)
					var b0: Vector3 = shack.global_transform * Vector3(1.45, 0, 0.5)
					_stand(a0, b0)
					_so.cam.reset_frame(_p.forward())  # W is the camera's forward: behind him, facing the wall
					_so.cam.snap()
					await _secs(0.6)
					var past: bool = false
					var t0e: float = _gt() + 2.5
					while _gt() < t0e and not past:
						_hold_action("move_forward", true)
						await _frames(1)
						past = (shack.global_transform.affine_inverse() * _p.global_position).z > -1.0  # the back wall stood at -1.15 (his centre stopped about -1.6)
					_release_all()
					var l0: Vector3 = shack.global_transform.affine_inverse() * _p.global_position
					print("%s spot shackwall unbuilt back: W held from (1.45, -2.4) ends shack-local (%.2f, %.2f)" % [TAG, l0.x, l0.z])
					_check(past, "shackwall: before the lean-to is built no invisible wall stands behind the bench")
				YardBuilds.mark_built("shack")
				YardBuilds.events.built.emit("shack")
				await _secs(1.0)
				# shack-local: [from, toward, the wall's plane test]; the opening faces +Z
				var tries: Array = [
					["side (left)", Vector3(-2.7, 0, -0.45), Vector3(-0.4, 0, -0.45), func(l: Vector3) -> bool: return l.x > -1.75 and l.z < 0.25 and l.z > -1.15],  # (his centre in the panel)
					["back", Vector3(0.0, 0, -2.3), Vector3(0.0, 0, 0.0), func(l: Vector3) -> bool: return l.z > -1.15 and absf(l.x) < 1.6],
				]
				for tr: Array in tries:
					var a: Vector3 = shack.global_transform * (tr[1] as Vector3)
					var b: Vector3 = shack.global_transform * (tr[2] as Vector3)
					_stand(a, b)
					_so.cam.reset_frame(_p.forward())
					_so.cam.snap()
					await _secs(0.6)
					var inside: bool = false
					var t_end: float = _gt() + 3.0
					while _gt() < t_end:
						_hold_action("move_forward", true)  # straight on, no steering round it
						await _frames(1)
						var l: Vector3 = shack.global_transform.affine_inverse() * _p.global_position
						if (tr[3] as Callable).call(l):
							inside = true
					_release_all()
					var lf: Vector3 = shack.global_transform.affine_inverse() * _p.global_position
					print("%s spot shackwall %s: W held 3 s from %s toward %s, ends shack-local (%.2f, %.2f)%s" % [TAG, tr[0], str(tr[1]), str(tr[2]), lf.x, lf.z, " THROUGH THE WALL" if inside else ""])
					_check(not inside, "shackwall: Lumi cannot walk through the lean-to's %s wall" % tr[0])
				continue
			if goal == "bale":  # a bale pressed here: E does what the prompt says (pick it up)
				# [v15qa] Empty hands first. The step before this one (64 key directions on the shore) may
				# or may not carry the bale of the last spot over the scale: with it still in hand (he carries
				# one) the new bale cannot be picked up, the prompt rightly says "place" and E places it, and
				# this step, which expected "pick_up", failed 1 run in 3 ("the prompt said 'place' and E did
				# that (carrying 0)"). What he holds is put down with the game's own call and taken away.
				var held0: int = _p.carried.size()
				while not _p.carried.is_empty():
					var put: JunkCube = _p.carried[_p.carried.size() - 1]
					_p.place_top_cube()
					await _frames(2)
					if is_instance_valid(put) and not put.carried:
						put.queue_free()
				for n0: Node in _tree.get_nodes_in_group("junk_cube"):  # and no loose bale of an earlier spot in reach
					if n0 is JunkCube and not (n0 as JunkCube).carried and _flat((n0 as Node3D).global_position - at).length() < 6.0:
						n0.queue_free()
				await _frames(3)
				if held0 > 0:
					print("%s spot %s bale: Lumi came with %d bale(s) in hand: put down first" % [TAG, sp, held0])
				_stand(at, Objectives.bin_point(_w))
				await _secs(1.0)
				GameState.upgrades["baler"] = maxi(1, GameState.level_of("baler"))
				_p.compartment.fill = 0.0
				_p.compartment.contents.clear()
				_p.compartment.add("metal", _p.capacity())
				await _tap("cube")
				await _wait(func() -> bool: return _p.nearest_loose_cube() != null and float(_p.get("_cubing")) <= 0.0, 8.0)
				await _secs(0.6)
				var parts1: float = GameState.get_currency("parts").to_float()
				var held1: int = _p.carried.size()
				var pr: String = str(_p.prompt)
				print("%s spot %s bale: %s, the prompt says '%s'" % [TAG, sp, "in reach" if _p.nearest_loose_cube() != null else "out of reach", pr])
				await _tap("interact")
				await _secs(2.0)
				_check(held1 == 0, "bale %s: (set-up) Lumi's hands were empty (%d in hand)" % [sp, held1])
				_check(pr == "pick_up" and not _p.carried.is_empty() and GameState.get_currency("parts").to_float() == parts1,
					"bale %s: the prompt said '%s' and E did that (carrying %d, parts %+.0f)" % [sp, pr, _p.carried.size(), GameState.get_currency("parts").to_float() - parts1])
				continue
			if goal == "refuse":  # [v9a] the walk's freeze: loose junk refused at the bin after the Baler, then off to more junk
				GameState.upgrades["baler"] = maxi(1, GameState.level_of("baler"))
				_stand(at, Objectives.bin_point(_w))
				_p.compartment.fill = 0.0
				_p.compartment.contents.clear()
				_p.compartment.add("metal", _p.capacity() * float(DevHooks.get_f("walk-opening-spot-fill", 0.7)))
				await _secs(1.0)
				var tr0: float = _gt()
				await _to_bin()
				await _secs(1.5)
				print("%s spot %s refuse: at the bin %s after %.1f game s, chest %.1f" % [TAG, sp, _yard(_p.global_position).split(" =")[0], _gt() - tr0, _p.compartment.fill])
				await _scoop_load(0.95, 60.0)
				print("%s spot %s refuse -> junk: chest %.1f / %.1f at %s" % [TAG, sp, _p.compartment.fill, _p.capacity(), _yard(_p.global_position).split(" =")[0]])
				continue
			if goal == "scale":
				var dp: Node3D = _w.get("depot") as Node3D
				_stand(at, dp.global_position)
				await _secs(1.0)
				if DevHooks.has("walk-opening-spot-bale"):  # carrying a bale pressed on the spot, as in the walk
					GameState.upgrades["baler"] = maxi(1, GameState.level_of("baler"))
					_p.compartment.fill = 0.0
					_p.compartment.contents.clear()
					_p.compartment.add("metal", _p.capacity())
					await _tap("cube")
					await _secs(1.5)
					await _tap("interact")
					await _secs(0.5)
					print("%s spot %s: carrying %d" % [TAG, sp, _p.carried.size()])
				var ts: float = _gt()
				await _walk_to(func() -> Vector3: return dp.global_position, func() -> bool: return dp.call("pad_contains", _p.global_position), "the scale")
				print("%s spot %s -> scale: %.1f game s, ends %.1f m from it" % [TAG, sp, _gt() - ts, _flat(dp.global_position - _p.global_position).length()])
				continue
			_stand(at, _w.call("bench_pos"))
			await _secs(1.0)
			var tgt: Vector3 = _w.call("bench_pos") if goal == "bench" else Objectives.bin_point(_w)
			var t0: float = _gt()
			if goal == "bench":
				await _walk_to(func() -> Vector3: return tgt, func() -> bool: return bool(_w.call("near_bench")), "the bench")
			else:
				await _to_bin()
			print("%s spot %s -> %s: %.1f game s, ends %.1f m from it" % [TAG, sp, goal, _gt() - t0, _flat(tgt - _p.global_position).length()])
			_p.compartment.fill = _p.capacity()
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	_tree.quit(0 if _fails.is_empty() else 1)


## Binds the walk to a (re)built world once it is up.
static func _bind(so: SliceOrbit) -> bool:
	_so = so
	_w = so.w
	for k: int in 4800:  # the build counts frames: long at a low frame rate
		if is_instance_valid(_w) and not bool(_w.get("building")) and _w.get("objectives") != null and _w.get("patch") != null:
			break
		await _tree.create_timer(0.5, true, false, true).timeout
	_p = _w.get("patch") as Patch
	_ob = _w.get("objectives") as Objectives
	_reach = null  # a new world: a new field
	return _p != null and _ob != null and not bool(_w.get("building"))


## Quits and comes back as a player does. how "menu": Esc, the pause menu's Quit (saves, then the
## title); "close": the window closed (the game saves on the close request) and started again.
## Then Continue on the title screen, a real click.
static func _quit_and_continue(label: String, how: String) -> void:
	_release_all()
	await _frames(3)
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	if how == "menu":
		await _tap("pause")
		await _secs(0.6)
		if pm == null or not pm.is_open:
			how = "close"
	if how == "close":
		print("%s note: %s: no pause menu here (Esc skips); the window is closed and the game started again" % [TAG, label])
	_quit_skipped = false
	# A restart has no --fresh / dev jump; the intro plays again only where a windowed start would.
	for a: String in ["fresh", "objective", "orbit"]:
		DevHooks.args.erase(a)
	DevHooks.args["menu"] = "title"  # any dev flag makes the title skip itself: show it, as a restart does
	if bool(GameState.flags.get("intro_done", false)):
		DevHooks.args.erase("intro")
	if how == "menu":
		var quit: Button = null
		for b: Node in pm.find_children("*", "Button", true, false):
			if (b as Button).text == TranslationServer.translate("Quit") and (b as Button).is_visible_in_tree():
				quit = b
		_check(quit != null, "%s: the pause menu has Quit" % label)
		if quit == null:
			return
		await _click(quit)
	else:
		SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)  # what the OS close does
		Loader.goto(PauseMenu.TITLE_SCENE)  # (the game starts again on its title screen)
	var menu: Node = null
	for k: int in 120:
		var sc: Node = _tree.current_scene
		if sc and sc.get("_continue") is Button and (sc.get("_continue") as Button).is_visible_in_tree():
			menu = sc
			break
		await _secs(0.5)
	_check(menu != null, "%s: back on the title, Continue is offered" % label)
	if menu == null:
		return
	await _secs(1.0)
	_next_so = null
	await _click(menu.get("_continue") as Control)
	DevHooks.args.erase("menu")
	for k: int in 600:
		if _next_so != null:
			break
		await _secs(0.5)
	_check(_next_so != null, "%s: Continue loads the game" % label)
	if _next_so == null:
		return
	await _bind(_next_so)
	_next_so = null
	await _secs(2.5)  # the card refreshes, the beam settles


## Everything a player would notice if a save lost it.
static func _snap() -> Dictionary:
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	var fl: Fleet = _w.get("fleet") as Fleet
	var f: HexField = _w.get("field") as HexField
	var cur: Dictionary = _ob.current()
	return {"card": str(cur.get("id", "")), "checklist": tut.step_id() if tut and not tut.done() else "",
		"count": _progress_label(), "to": str(_ob.step_target(cur).get("to", "")) if not cur.is_empty() else "",
		"beam": _beam(), "chest": snappedf(_p.compartment.fill, 0.1), "carried": _p.carried.size(),
		"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"hex": _ob.target_hex, "clean": snappedf(f.removed_fraction(_ob.target_hex), 0.01) if _ob.target_hex >= 0 else 0.0,
		"bench_ok": Camp.bench_ok(), "tower": SignalTower.tier(), "glim": bool(GameState.flags.get("glim_repaired", false)),
		"bench_tier": BenchTiers.tier(), "robots": fl.robot_total() if fl else 0,
		"upgrades": [GameState.level_of("scoop_speed"), GameState.level_of("compartment_size"), GameState.level_of("multi_lock"), GameState.level_of("baler")],
		"sold": int(GameState.stats.get("cubes_cashed", 0)), "dumps": int(GameState.stats.get("junk_dumps", 0)), "pos": _p.global_position}


## Saves, quits to the title and continues at `label`; the step must be as it was.
static func _reload(label: String) -> void:
	if not _reloads:
		return
	await _secs(2.5)  # a step that just started picks its hex on the card's next refresh
	var a: Dictionary = _snap()
	await _quit_and_continue(label, "menu")
	if _quit_skipped:
		_check(false, "reload at %s: Esc opens no pause menu, so there is no way to quit and save here" % label)
		return
	var b: Dictionary = _snap()
	var diff: Array[String] = []
	# (22 Dec) The outline is not saved: it is picked afresh on load, the most-cleared hex near Lumi: a
	# robot's, or one Lumi cleaned further on the way. On a step any hex counts for, that is right as long as the
	# old hex kept its work and the new one is further along (tools/walk_home.gd has the same rule).
	var kept: float = (_w.get("field") as HexField).removed_fraction(int(a["hex"])) if int(a["hex"]) >= 0 else 0.0
	var repicked: bool = a["card"] == b["card"] and not bool(_ob.current().get("hex", false)) and int(a["hex"]) >= 0 \
		and int(b["hex"]) >= 0 and int(b["hex"]) != int(a["hex"]) and kept >= float(a["clean"]) - 0.01 and float(b["clean"]) >= float(a["clean"])
	if repicked:
		print("%s note: reload at %s: the outline moved from hex %d (%.0f%%, kept %.0f%%) to hex %d (%.0f%%)" % [TAG, label, int(a["hex"]), float(a["clean"]) * 100.0, kept * 100.0, int(b["hex"]), float(b["clean"]) * 100.0])
	# Owner item 110: nothing is earned while the game is closed, however long the quit took: the
	# money and the cleaned ground after Continue are the saved ones.
	for k: String in a:
		var x: Variant = a[k]
		var y: Variant = b[k]
		var same: bool = x == y
		if k in ["cubes", "parts"]:
			same = absf(float(x) - float(y)) < 1.0
		elif k == "chest":
			same = absf(float(x) - float(y)) < 0.35
		elif k in ["hex", "clean"] and repicked:
			continue
		elif k == "clean" and int(a["robots"]) > 0:
			# [v10pace] a robot out keeps cleaning between this look and the save at Quit: a little more is fine
			same = float(y) >= float(x) - 0.001 and float(y) - float(x) <= 0.05
		elif k == "beam":
			# On a cleaning step the marker is the outlined hex ("hex", compared above); its beam to
			# the nearest finishable hex comes and goes with where Lumi stands (main, v9d).
			same = str(a["to"]) == "hex" or (x == null and y == null) or (x is Vector3 and y is Vector3 and (x as Vector3).distance_to(y) < 2.5)
		elif k == "pos":
			continue
		if not same:
			diff.append("%s %s -> %s" % [k, _short(x), _short(y)])
	var moved: float = _flat(b["pos"] - a["pos"]).length() if b["pos"] is Vector3 else -1.0
	_check(diff.is_empty() and _input_on(), "reload at %s: card '%s' %s, beam on %s, chest %.1f, carrying %d: the same after Continue%s (Lumi %.1f m from where he was)" % [
		label, str(b["card"] if b["card"] != "" else b["checklist"]), str(b["count"]), str(b["to"]), float(b["chest"]), int(b["carried"]),
		"" if diff.is_empty() else "; CHANGED: " + ", ".join(diff), moved])
	_guide_check("reload at %s" % label)


static func _short(v: Variant) -> String:
	return _yard(v) if v is Vector3 else str(v)


## Quitting while WREN gives his first brief (before the card shows), then Continue.
static func _brief_reload() -> void:
	if not _reloads or _ob.revealed:
		return
	await _wait(func() -> bool: return bool(GameState.flags.get("onboard_brief", false)) or _ob.revealed or (_w.get("wren") as Wren).queued() > 0, 20.0)
	if _ob.revealed:
		print("%s note: the card came before a brief could be interrupted" % TAG)
		return
	await _secs(1.0)
	await _quit_and_continue("during WREN's first brief", "menu")
	if _quit_skipped:
		return
	await _wait(func() -> bool: return _ob.revealed, 20.0)
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	_check(_ob.revealed or (tut != null and not tut.done()), "quit during the brief: after Continue the card (or the checklist) is up (%s / %s)" % [_card(), tut.current_text() if tut else ""])
	_check(_input_on(), "quit during the brief: Lumi takes input after Continue")


# --- Steps' shared checks ----------------------------------------------------------------------

## Waits for `id` on the card; checks it says something, shows a marker. False if the chain moved on.
static func _on_step(id: String) -> bool:
	await _wait(func() -> bool: return str(_ob.current().get("id", "")) == id or _ob.step > _index(id), 20.0)
	if _stopped:
		return false
	if str(_ob.current().get("id", "")) != id:
		if _ob.step < _index(id):  # the chain is stuck on an earlier step: stop here
			_check(false, "%s: the step never came up (card stuck on %s)" % [id, str(_ob.current().get("id", ""))])
			_stopped = true
		else:
			print("%s note: %s was done before its turn (skipped)" % [TAG, id])
		return false
	_step_start_s = float(GameState.stats.get("time_played", 0.0))
	await _secs(0.5)
	var tgt: Dictionary = _ob.step_target(_ob.current())
	var marked: bool = _ob.waypoint_target() is Vector3 or _ob.target_hex >= 0
	_check(_card() != "" and marked, "%s: card '%s' / '%s', marker %s" % [id, _card(), _card(true), str(tgt.get("to", ""))])
	_guide_check(id)
	return true


static func _done(id: String) -> void:
	await _wait(func() -> bool: return _ob.step > _index(id), 10.0)
	_check(_ob.step > _index(id), "%s: complete, the card moves on" % id)
	# Use the crew-unlock clock. Loading frames and pauses add no play time.
	var played := float(GameState.stats.get("time_played", 0.0))
	var mins := (played - _step_start_s) / 60.0
	_times.append("%s %.1f" % [id, mins])
	if _full:
		print("%s time: %s took %.1f game min (%.1f min in all)" % [TAG, id, mins, played / 60.0])
		var stats := GameState.stats
		print("%s ledger: %s | %d cubes, %d Parts | %d dumps, %d bales (%d perfect, %d overfull), %d sold, %d clean" % [
			TAG, id, _wallet("cubes"), _wallet("parts"), int(stats.get("junk_dumps", 0)), int(stats.get("cubes_made", 0)),
			int(stats.get("perfect_cubes", 0)), int(stats.get("lumpy_cubes", 0)), int(stats.get("cubes_cashed", 0)), int(stats.get("hexes_cleaned", 0))])
	await _secs(1.8)


static func _wallet(id: String) -> int:
	return floori(GameState.get_currency(id).to_float() + 0.0001)


static func _index(id: String) -> int:
	for i: int in _ob.chain.size():
		if str((_ob.chain[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


## Where the purple beam really stands now (the Waypoint's own target, not a fresh computation).
static func _beam() -> Variant:
	var wp: Waypoint = _ob.waypoint
	var r: Variant = wp.get("_raw")
	return r if r is Vector3 else wp.get("_target")


## [v10guide] Critic 5: where the card's current line sends Lumi, worked out from what the card
## says (its situation line and picture, else the step's own target), not from the beam. "skip" =
## a cleaning step (the hex outline is the marker;
## its beam to the nearest finishable hex comes and goes with where Lumi stands).
static func _card_place() -> Variant:
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	if tut and not tut.done():
		return "skip"
	var line: String = _ob.situation
	var rocket: Variant = _ob.away_rocket()
	if line != "" and not _ob.situation_price:
		if _ob.situation_kind == "bale":  # "Carry your bale to the scale" (home: under the tall smoke)
			return rocket if rocket is Vector3 else (_w.get("depot") as Node3D).global_position
		var press: String = TranslationServer.translate("Your chest is full. Press [%s] to make a bale.") % Settings.bale_prompt()
		if _ob.situation_kind == "chest" and line != press:  # "Bring it to the bin" (pressing a bale: no place, the step's target holds)
			return rocket if rocket is Vector3 else Objectives.bin_point(_w)
		if _ob.situation_kind == "lock":  # "Upgrade Lift at the bench"
			return _ob._resolve({"to": "bench", "row": []}).get("pos", null)
		if _ob.situation_kind == "house":  # "Head home: follow the beam" / "The rocket waits on the pad"
			return rocket if rocket is Vector3 else _ob.home_pos()
	var stt: Dictionary = _ob.step_target(_ob.current())
	if str(stt.get("to", "")) in ["hex", ""] and stt.get("pos", null) == null:
		return "skip"
	return stt.get("pos", null)


## [v10guide] Critic 5: the beam stands on the card's place and the trail runs toward it from Lumi.
static func _guide_check(label: String) -> void:
	var want: Variant = _card_place()
	if want is String:
		return
	if want is Vector3:
		want = Bellford.bank_leg(_w, want)  # across the river the beam stands at the bridge first
	var b: Variant = _beam()
	var ok: bool = (want == null and b == null) or (want is Vector3 and b is Vector3 and (want as Vector3).distance_to(b) < 2.5)
	var wp: Waypoint = _ob.waypoint
	var goal: Variant = wp.get("_target")
	var trail_ok: bool = true
	if ok and want is Vector3 and goal is Vector3:  # the trail ends on the beam's open-ground spot by the place
		trail_ok = (goal as Vector3).distance_to(want) < 8.0
	_check(ok and trail_ok, "%s: the beam and trail go where the card says (card '%s' / '%s': %s; beam on %s)" % [
		label, _card(), _ob.situation, _short(want) if want is Vector3 else "no place", _short(b) if b is Vector3 else "nothing"])
	_guide_checks += 1


static var _guide_checks: int = 0


static func _beam_at(at: Variant, m: float = 2.5) -> bool:
	var b: Variant = _beam()
	return b is Vector3 and at is Vector3 and (b as Vector3).distance_to(at) < m


static func _card(why: bool = false) -> String:
	var def: Dictionary = _ob.current()
	return "" if def.is_empty() else Objectives.texts(def)[1 if why else 0]


## [main] The price as the card shows it: cost chips ("cubes 35 / 80  parts 2 / 10"), whatever the
## hint line says (the new card keeps the price as chips and lets the chest / bale line have the hint).
static func _card_costs() -> String:
	var hud: Node = _w.get("hud")
	var gp: Node = hud.get("goals") as Node if hud else null
	var oc: ObjectiveCard = gp.get("objective") as ObjectiveCard if gp else null
	return str(oc.read()[2]) if oc else ""


static func _progress_label() -> String:
	return str(_ob.progress()[1])


# --- Earning ---------------------------------------------------------------------------------

static func _measure_press(info: Dictionary) -> void:
	_grades.made += 1
	for key: String in ["perfect", "pure", "lumpy", "penalized"]:
		if info.get(key, false):
			_grades[key] += 1
	_face_value += info.value.to_float()
	if _answered:
		_grades.answered += 1
		if info.perfect:
			_grades.hit += 1
		else:
			print("%s missed press: %s. Press at %.3f s, fill %.6f" % [TAG, _reading, _gt(), info.fill])
	_answered = false


## A check hidden by radio or a cutscene is not an instruction the player
## could follow. Nothing in the field or the economy is changed by this test.
static func _cue_visible() -> bool:
	if not _rhythm or _answered:
		return false
	var hud := _w.get("hud") as HUD
	var bar := hud.hotbar if hud else null
	return bar != null and bar.press_on_screen()


## Steering is sampled every three ticks. At 4× that can add 100 ms
## to the simulated response. Watch the visible prompt each tick while
## keeping movement, grade checks and the full reaction delay unchanged.
static func _watch_scoop(frames: int) -> bool:
	if not _rhythm:
		await _frames(frames)
		return false
	for frame: int in frames:
		await _tree.physics_frame
		if _cue_visible():
			await _answer_cue()
			return true
	return false


static func _answer_cue() -> void:
	_answered = true
	var bar := (_w.get("hud") as HUD).hotbar
	_reading = "at %.3f s, gauge %.6f, actual %.6f, pending %.6f, next %.3f, held %s" % [
		_gt(), bar._hopper, _p.compartment.reserved_ratio(_p.capacity()), _p.compartment.pending, _p._scoop_timer, _p.input.scoop_held()]
	if _p.input.scoop_held() and _p.compartment.can_accept(_p.capacity()) and _p._scoop_timer < Hotbar.PRESS_LEAD_S:
		print("%s late cue: %s" % [TAG, _reading])
	await _secs(_reaction_ms * 0.001)
	_reading += ", after reaction %.6f" % _p.compartment.reserved_ratio(_p.capacity())
	_hold_action("scoop", false)

## Real loads (or bales) until `cubes`; past two real rounds it's a dev top-up (said in the log).
static func _earn(cubes: float, _bales: bool) -> void:
	var rounds: int = 0
	while GameState.get_currency("cubes").to_float() < cubes and (rounds < 2 or (_full and rounds < 60)):
		rounds += 1
		if _full:
			print("%s earning %d, round %d, wallet %d, parts %d" % [TAG, int(Currencies.price_units(cubes)), rounds, _wallet("cubes"), _wallet("parts")])
		if Pace.baler_unlocked():
			await _make_and_sell_bale()
		else:
			await _scoop_load(1.0, 60.0)
			await _to_bin()
	var have: float = GameState.get_currency("cubes").to_float()
	if have < cubes and _full:
		_check(false, "full grind: %.0f cubes not earned in %d rounds" % [cubes, rounds])
		_tree.quit(1)
		return
	if have < cubes:
		print("%s note: top-up %.0f cubes (saving up)" % [TAG, cubes - have])
		GameState.add_currency("cubes", BigNum.from_float(ceilf(cubes - have)))


static func _earn_parts(cost: Dictionary) -> void:
	var need: float = float(Currencies.fold(cost).get("parts", 0.0)) - GameState.get_currency("parts").to_float()
	var tries: int = 0
	while _full and need > 0.0 and tries < 40:  # bales (Lumi levels pay Parts too)
		tries += 1
		await _make_and_sell_bale()
		if not _fails.is_empty():
			return
		need = float(Currencies.fold(cost).get("parts", 0.0)) - GameState.get_currency("parts").to_float()
	if need > 0.0 and _full:
		_check(false, "full grind: %.0f Parts still missing" % need)
		_tree.quit(1)
		return
	if need > 0.0:
		print("%s note: top-up %.0f parts (salvage)" % [TAG, need])
		GameState.add_currency("parts", BigNum.from_float(ceilf(need)))
	await _earn(float(Currencies.fold(cost).get("cubes", 0.0)), true)


static func _make_and_sell_bale(reload_label: String = "", first_sale: bool = false) -> void:
	await _make_and_lift_bale(reload_label, first_sale)
	if _p.carried.is_empty():
		return  # Pressed on the scale.
	# Actually use Carry Stack I on the way to Juno. The third sale
	# still belongs to the first delivery lesson.
	var pair: bool = DevHooks.has("walk-opening-pairs") and _ob.current().get("id", "") == "glim"
	if pair:
		_check(_p.carry_cap() >= 2, "Carry Stack added a second slot")
		if _p.carry_cap() >= 2:
			await _make_and_lift_bale("", false)
			_check(_p.carried.size() == 2, "Carry Stack holds two bales before the walk home")
	var dp: Node3D = _w.get("depot") as Node3D
	var sales := int(GameState.stats.get("cubes_cashed", 0)) + _p.carried.size()
	await _walk_to(func() -> Vector3: return dp.global_position, func() -> bool: return dp.call("pad_contains", _p.global_position), "the scale")
	await _wait(func() -> bool: return _p.carried.is_empty() and int(GameState.stats.get("cubes_cashed", 0)) >= sales, 6.0)
	_check(_p.carried.is_empty() and int(GameState.stats.get("cubes_cashed", 0)) == sales,
		"Carry Stack sold both bales once at the scale" if pair else "bale: stepping on the scale sells it")


static func _make_and_lift_bale(reload_label: String, first_sale: bool) -> void:
	await _scoop_load(0.95, 60.0)
	if not _answered:
		await _wait(func() -> bool: return _p.compartment.pending <= 0.0, 3.0)  # the last pieces fly in
	var made0: int = int(GameState.stats.get("cubes_made", 0))
	var before: Array[Node] = _tree.get_nodes_in_group("junk_cube")
	await _tap("cube")
	await _wait(func() -> bool: return int(GameState.stats.get("cubes_made", 0)) > made0, 6.0)
	_check(int(GameState.stats.get("cubes_made", 0)) > made0, "bale: the press makes a bale")
	# [main] The bale leaves the press some frames after the count moves; a fixed second was too
	# short on a slow runner (CI: "bale none m away"). Wait for the new bale itself.
	# Cube nodes can be reused, so "a node not there before" can miss it: the loose cube nearest
	# Lumi counts too. Pressed on the scale's plate, a bale sells at once.
	var cashed_at_press: int = int(GameState.stats.get("cubes_cashed", 0))
	var fresh: Callable = func() -> JunkCube:
		for n: Node in _tree.get_nodes_in_group("junk_cube"):
			if not (n in before) and n is JunkCube and is_instance_valid(n) and not (n as JunkCube).carried:
				return n as JunkCube
		var c: JunkCube = _p.nearest_loose_cube()
		if c:
			return c
		for n: Node in _tree.get_nodes_in_group("junk_cube"):
			if n is JunkCube and is_instance_valid(n) and not (n as JunkCube).carried and _flat((n as Node3D).global_position - _p.global_position).length() < 4.0:
				return n as JunkCube
		return null
	await _wait(func() -> bool: return fresh.call() != null or int(GameState.stats.get("cubes_cashed", 0)) > cashed_at_press, 12.0)
	await _secs(1.0)
	if fresh.call() == null and int(GameState.stats.get("cubes_cashed", 0)) > cashed_at_press:
		print("%s note: the bale was pressed on the scale and sold at once" % TAG)
		return
	var bale: JunkCube = fresh.call()
	if bale and _p.nearest_loose_cube() != bale:  # pressed out behind him: turn round to it
		await _walk_to(func() -> Vector3: return bale.global_position, func() -> bool: return _p.nearest_loose_cube() == bale, "the bale", 0.9)
	var price: Dictionary = _ob._step_price()
	if not price.is_empty() and not GameState.can_afford_all(price):
		await _secs(0.6)
		_check(_card_costs().contains(" / "), "%s: saving up with a bale on the ground, the card still shows what is missing (%s)" % [str(_ob.current().get("id", "")), _card_costs()])
	var parts_b: float = GameState.get_currency("parts").to_float()
	await _wait(func() -> bool: return _p.prompt == "pick_up", 3.0)  # as a player: once E is offered
	if first_sale:
		var tip := _card(true)
		_check(tip.contains("[%s]" % Settings.glyph("interact")) and not tip.contains("[%s]" % Settings.bale_prompt()),
			"first sale: the card teaches pickup after a press (%s)" % tip)
	await _tap("interact")
	if not price.is_empty() and not GameState.can_afford_all(price):
		await _secs(0.6)
		_check(_card_costs().contains(" / "), "%s: carrying a bale while saving up, the card keeps the price (%s)" % [str(_ob.current().get("id", "")), _card_costs()])
	if _p.carried.is_empty():  # what held the pick-up
		print("%s debug bale E: prompt '%s' cubing %s input %s fresh %s near_bench %s nearest %s bale carried %s claimed %s parked %s freeze %s parts %+.0f" % [TAG, str(_p.prompt),
			str(_p.get("_cubing")), str(_input_on()), str((_p.input as PlayerInput)._fresh()) if _p.input is PlayerInput else "-",
			str(_w.call("near_bench")), str(_p.nearest_loose_cube() == bale), str(bale.carried) if bale else "-", str(bale.claimed) if bale else "-", str(bale.parked) if bale else "-", str(bale.freeze) if bale else "-",
			GameState.get_currency("parts").to_float() - parts_b])
	_check(not _p.carried.is_empty(), "bale: the use button picks it up (bale %s m away)" % ("%.1f" % _flat(bale.global_position - _p.global_position).length() if bale else "none"))
	if reload_label != "" and not _p.carried.is_empty():
		await _reload(reload_label)
		if _p.carried.is_empty():  # (a FAIL in _reload already) pick the bale up again if it lies about
			var c: JunkCube = _p.nearest_loose_cube()
			if c:
				await _tap("interact")
	await _secs(0.6)  # the card's next refresh
	_guide_check("carrying a bale on %s" % str(_ob.current().get("id", "")))
	if str(_ob.current().get("id", "")) == "power":
		_check(str(_ob.step_target(_ob.current()).get("to", "")) == "depot" and _ob.waypoint_target() is Vector3, "bale: carrying it, the beam goes to the scale (%s)" % str(_ob.step_target(_ob.current()).get("to", "")))


# --- Scooping ---------------------------------------------------------------------------------

## Scoops (walking to the nearest liftable piece, LMB held) until the chest is `frac` full.
static func _scoop_load(frac: float, max_s: float) -> void:
	var f: HexField = _w.get("field") as HexField
	var t0: float = _gt()
	while _p.compartment.reserved_fill() < _p.capacity() * frac * 0.98 and _gt() - t0 < max_s:
		if _answered:
			break
		var pid: int = _liftable(f, -1)
		if pid < 0:
			_check(false, "nothing liftable near Lumi")
			return
		await _scoop_piece(f, pid)
	if _answered:
		_check(_p.compartment.reserved_fill() >= _p.capacity() * frac * 0.9, "scoop: cue committed the incoming load")
		return
	await _wait(func() -> bool: return _p.compartment.pending <= 0.0, 3.0)
	_check(_p.compartment.fill >= _p.capacity() * frac * 0.9, "scoop: holding over the junk fills the chest (%.1f / %.1f, Lumi at %s)" % [_p.compartment.fill, _p.capacity(), _yard(_p.global_position)])


const BACK_OUT := "where he came from (backing out)"
static var _unstick: bool = false
static var _unstick_to: Vector3


static func _town_route() -> bool:
	# The bridge controls and the Garden Row bench have the same tight
	# corners as later towns. Use the full body clearance on the way there.
	return _full and (DevHooks.has("walk-opening-garden")
		or DevHooks.has("walk-opening-gantry") or DevHooks.has("walk-opening-route")
		or DevHooks.has("walk-opening-drive") or DevHooks.has("walk-opening-requests") or DevHooks.has("walk-opening-command"))


static func _scoop_piece(f: HexField, pid: int) -> void:
	await _linger("piece")
	if not is_instance_valid(_p):  # quit to the title meanwhile
		return
	if f.piece_alive[pid] != 1:  # a robot took it while he looked
		return
	var at: Vector3 = f.piece_pos[pid]
	# A marked block can be behind a row of shops. Give the route around
	# them time to finish before backing out and trying another piece.
	var timeout := 8.0
	if _town_route() or (_full and DevHooks.has("walk-opening-assist")):
		timeout += minf(15.0, _flat(at - _p.global_position).length() * 0.6)
	# Stop chasing the last target as soon as nearby pieces have filled
	# the chest. The next move is pressing, even across a pile of bales.
	var close_or_full := func() -> bool:
		return _p.global_position.distance_to(at) < 1.3 or not _p.compartment.can_accept(_p.capacity())
	await _walk_to(func() -> Vector3: return at, close_or_full, "a piece", 1.0, timeout, true)
	if _answered or not is_instance_valid(_p):
		return
	if _cue_visible():
		await _answer_cue()
		return
	if _unstick:  # wedged (the lakeside by the bin bay): go back the way he came, as a player turns round
		_unstick = false
		var c: Vector3 = _unstick_to
		await _walk_to(func() -> Vector3: return c, func() -> bool: return _flat(c - _p.global_position).length() < 1.5, BACK_OUT, 0.0, 30.0)
		return
	_hold_action("scoop", true)
	var t0: float = _gt()
	while f.piece_alive[pid] == 1 and _gt() - t0 < 3.0 and _p.compartment.can_accept(_p.capacity()):
		if await _watch_scoop(3) or not is_instance_valid(_p):
			return
	_hold_action("scoop", false)
	if f.piece_alive[pid] == 1 and _p.compartment.can_accept(_p.capacity()):
		_skip[pid] = true  # bitten or out of reach: the next one
	await _frames(2)


static var _skip: Dictionary = {}
static var _stopped: bool = false


## The nearest liftable piece (in hex `h` if >= 0) that Lumi can see from where he stands (a
## player goes for the junk in view, not the piece behind the bin's wall).
static var _reach: TargetReach


## Whether the straight way from Lumi to `at` crosses water (sampled each metre). A player walks
## to the junk in front of him; the walker went round the lake's edge by the bin bay and lost its
## way back (CI: stuck 15 m west of the bin).
static func _across_water(at: Vector3) -> bool:
	# A dry pickup may be on the far shore of a Tidewell channel.
	if _p.can_hover_water():
		return false
	var a: Vector3 = _p.global_position
	var n: int = int(_flat(at - a).length())
	for i: int in range(1, n):
		var q: Vector3 = a.lerp(at, float(i) / float(n))
		if bool(_p.call("_water_at", q)) or (_reach and _reach.why_ground(q.normalized()) == "water"):
			return true
	return false


static func _liftable(f: HexField, h: int, visible_on_bank := false) -> int:
	if _reach == null:
		_reach = TargetReach.for_world(_w)
	var cand: Array = []
	var pool: PackedInt32Array = f.hex_pieces[h] if h >= 0 else f.pieces_within(_p.global_position, 30.0)
	for pid: int in pool:
		if f.piece_alive[pid] != 1 or _skip.has(pid) or f.locked.has(f.piece_hex[pid]):
			continue
		cand.append([f.piece_pos[pid].distance_squared_to(_p.global_position), pid])
	cand.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var space: PhysicsDirectSpaceState3D = _p.get_world_3d().direct_space_state
	var u: Vector3 = _p.global_position.normalized()
	# Sample the shoreline only until the nearest visible piece is found.
	# Checking every metre to every piece within 30 m can take seconds per scoop.
	var first := -1
	var tried := 0
	for candidate: Array in cand:
		var pid: int = int(candidate[1])
		# On a stalled bank step, keep looking past the nearest piece if
		# it belongs to the other bank or the bridge approach.
		if visible_on_bank and not _ob._bank_allows(f.piece_hex[pid]):
			continue
		if not Pace.can_lift(f, pid) or f.is_water(f.piece_hex[pid]) or _p._water_at(f.piece_pos[pid]):
			continue
		if _reach and _reach.why_ground(f.piece_pos[pid].normalized()) == "water":
			continue
		if _across_water(f.piece_pos[pid]):
			continue
		if first < 0:
			first = pid
		var q := PhysicsRayQueryParameters3D.create(_p.global_position + u * 0.6, f.piece_pos[pid] + u * 0.4, _p.collision_mask)
		q.exclude = [_p.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty() or hit["collider"] is JunkCube:
			return pid
		tried += 1
		if tried == 12:
			break
	return -1 if visible_on_bank else first


## Walks to where the beam points for "empty your chest" (the bin's body) until the chest empties
## or he stands against the bin. A player stops at the bin; so does this.
## A point `m` metres from the bin body on the yard-centre side.
static func _bin_side(m: float) -> Vector3:
	var at: Vector3 = Objectives.bin_point(_w)
	var c: Vector3 = (_so.globe.sites[0]["transform"] as Transform3D).origin
	return at + _flat(c - at).normalized() * m


static func _to_bin() -> void:
	if _p.compartment.is_empty():
		return
	var at: Vector3 = Objectives.bin_point(_w)
	var d0: int = int(GameState.stats.get("junk_dumps", 0))
	var dumped: Callable = func() -> bool: return int(GameState.stats.get("junk_dumps", 0)) > d0
	# From the yard side, as a player walks up to it (its lake side is the shore corner by the
	# scale's post, where the walker wedged on CI): a staging point first if he is round the back.
	var stage: Vector3 = _bin_side(4.0)
	var c: Vector3 = (_so.globe.sites[0]["transform"] as Transform3D).origin
	if _flat(_p.global_position - c).length() > _flat(stage - c).length() + 1.0:
		await _walk_to(func() -> Vector3: return stage, func() -> bool: return bool(dumped.call()) or _flat(stage - _p.global_position).length() < 1.5, "the bin's yard side")
	var front: Vector3 = _bin_side(1.4)
	await _walk_to(func() -> Vector3: return front, dumped, "the bin", 0.6)
	await _wait(dumped, 1.5)
	if not bool(dumped.call()) and Pace.dump_allowed() and not _p.compartment.is_empty():
		var dp: Node3D = _w.get("depot") as Node3D
		_check(false, "bin: at the bin body (%.1f m) the chest did not empty; the dump reach is %.1f m round the scale, %.1f m away" % [_flat(_p.global_position - at).length(), Pace.BIN_RADIUS, _flat(dp.global_position - at).length()])
		await _walk_to(func() -> Vector3: return dp.global_position, dumped, "the scale (dump reach)")
	await _secs(0.6)


# --- The workbench ----------------------------------------------------------------------------

## A loose bale can still take priority within bench range. Walk until
## Lumi's own prompt offers the bench.
static func _bench_action() -> bool:
	if not bool(_w.call("near_bench")) or _p.prompt.is_empty():
		return false
	var camp := _w.get("camp") as Camp
	return _p.prompt == (camp.bench_prompt() if camp else _w.call("interact_prompt", _p))


static func _open_bench() -> void:
	var scr: UpgradesScreen = _w.get("upgrades") as UpgradesScreen
	if scr.is_open:
		return
	for i: int in _p.carried.size():
		await _tap("drop")
	var bench: Vector3 = _w.call("bench_pos")
	if Bellford.active() and Bellford.bridge_fixed() and Bellford.on_east(_p.global_position) != Bellford.on_east(bench):
		await load("res://tools/walk_opening_garden.gd")._cross("east" if Bellford.on_east(bench) else "west")  # as the guide leads a player
	await _walk_to(func() -> Vector3: return _w.call("bench_pos"), _bench_action, "the bench", 0.0, 40.0 + _flat(bench - _p.global_position).length() / 2.0)
	for again: int in 3:  # a fast arrival slides past into the CD player's reach: look at the prompt once he stands still
		await _secs(0.5)
		if _bench_action():
			break
		await _walk_to(func() -> Vector3: return _w.call("bench_pos"), _bench_action, "back to the bench")
	if not Camp.bench_ok():  # only on a dev jump (--objective): the checklist fixes it in a real game
		await _tap("interact")
		var camp: Node = _w.get("camp")
		await _wait(func() -> bool: return Camp.bench_ok() and _input_on() and not (camp != null and bool(camp.get("repairing"))) and "Open" in str(_w.call("interact_prompt", _p)), 30.0)
		await _secs(1.5)
	_toasts.clear()
	var fl0: int = _float_idx()
	var before_use := _p.prompt
	await _tap("interact")
	await _secs(0.8)  # the hologram unfolds
	if not scr.is_open:
		var ia: Interactables = _w.get("interactables") as Interactables
		var ne: Dictionary = ia.nearest(_p.global_position) if ia else {}
		print("%s debug E: player prompt '%s' -> '%s'" % [TAG, before_use, _p.prompt])
		print("%s debug E: toasts %s floats %s ia %s at %s bench %s" % [TAG, str(_toasts), str(_floats_since(fl0)), str((ne.get("node") as Node).name) if not ne.is_empty() else "-", _yard(_p.global_position), _yard(_w.call("bench_pos"))])
		print("%s debug bench prompt '%s' near %s modal %s input %s fresh %s cubing %s carried %d pm %s" % [TAG, str(_w.call("interact_prompt", _p)), str(_w.call("near_bench")), str(_w.call("any_modal_open")),
			str(_input_on()), str((_p.input as PlayerInput)._fresh()), str(_p.get("_cubing")), _p.carried.size(), str(bool((_w.get("pause_menu") as Object).get("is_open")))])
		await _secs(1.0)
		await _tap("interact")
		await _secs(0.8)
		print("%s debug second E: open %s" % [TAG, str(scr.is_open)])
	_check(scr.is_open, "bench: interacting at the bench opens the workbench")
	await _linger("menu")


## [g4pad] The prompt line as the HUD shows it: the world's prompts are written "E   ..." and
## the HUD puts the key or pad button in use in front (ui/hud.gd _prompt_text).
static func _shown_prompt() -> String:
	var hud: Node = _w.get("hud")
	var pl: Label = hud.get("_prompt") as Label if hud else null
	return pl.text if pl else str(_w.call("interact_prompt", _p))


## A story scene waits for the menus and comes the moment one closes: watch it, as a player would.
static func _story() -> void:
	var t0 := _gt()
	while StoryScene.busy(_w) and _gt() - t0 < 90.0:
		await _tree.process_frame
	if _gt() - t0 > 0.5:
		print("%s a story scene played for %.1f game s" % [TAG, _gt() - t0])
		await _secs(0.3)  # its last frame, and the controls are back


static func _close_bench() -> void:
	var scr: UpgradesScreen = _w.get("upgrades") as UpgradesScreen
	if not scr.is_open:
		return
	await _tap("open_globe")  # Tab on the keyboard, Y on a pad
	await _secs(0.6)
	await _story()
	_check(not scr.is_open and _input_on(), "bench: %s closes it and Lumi moves again" % Settings.glyph("open_globe"))


static func _ld(site: int = -1) -> ListDetail:
	var scr: UpgradesScreen = _w.get("upgrades") as UpgradesScreen
	var bay: BotBay = BotBay.of(_w, str(site)) if site >= 0 else BotBay.of(_w)
	if bay and bay.is_open():  # [v10pace] the Bot Bay's own screen
		scr = bay.screen
	return scr.get("_panel") as ListDetail if scr else null


## [v10pace] Walks to the Bot Bay and presses E: its own screen opens.
static func _open_bay(site: int = -1) -> void:
	var bay: BotBay = BotBay.of(_w, str(site)) if site >= 0 else BotBay.of(_w)
	if bay == null or bay.is_open():
		return
	await _walk_to(func() -> Vector3: return bay.stand_point(), func() -> bool: return _p.global_position.distance_to(bay.stand_point()) < 1.6, "the Bot Bay", 1.2)
	await _secs(0.4)
	for i: int in 3:  # fast-forwarded, one drawn frame can be longer than that wait: let the HUD catch up
		await _tree.process_frame
	var prompt := _shown_prompt()
	_check("Bot Bay" in prompt and prompt.begins_with(Settings.glyph("interact") + " "), "Bot Bay: the prompt names it and the interact button (%s)" % prompt)
	await _tap("interact")
	await _secs(0.8)
	if not bay.is_open():
		print("%s debug Bot Bay: %s did not open it, prompt was '%s', now '%s', %s" % [TAG, Settings.glyph("interact"), prompt, _shown_prompt(), PadOnly.screens(_w)])
	await _linger("menu")


## Let the actual fleet clock finish the paid order. Closing the screen
## before waiting also catches orders that accidentally tick only in a menu.
static func _collect_order(model: String, site: int = -1, first: bool = false) -> void:
	var bay := BotBay.of(_w, str(site) if site >= 0 else BotBay.HOME)
	var fleet := _w.get("fleet") as SphereFleet
	var order: Dictionary = fleet.bay_orders().get(bay.key, {})
	if order.get("type") != model or float(order.get("left", 0)) <= 0:
		_check(false, "Bot Bay: missing paid order for " + model)
		return
	await _close_bay(site)
	await _secs(1.0)
	if first:
		_check(_ob.current().has("_assembly") and _ob.step_price().is_empty(), "robot: progress replaces the price")
		_check(not _beam_at(bay.stand_point(), 3.0), "robot: no premature return beacon")
	var survey_hire := DevHooks.get_s("walk-opening-drive", "") == "hire"
	if survey_hire:
		var job: Dictionary = _ob.current().get("_launch_work", {})
		_check(job.get("cue") == "assembling" and not job.has("upgrade_cost"), "survey: countdown replaces the hire price")
		_check(_ob.step_target(_ob.current()).get("to") == "hex", "survey: keep cleaning while the Bay works")
	# Fabricators at other bases may deliver this model during assembly.
	# Observe only this Bay's order and crew, then check manual release.
	var hub := fleet.crew.nearest_hub(fleet.crew.grid.centers[fleet.crew.grid.cell_at(bay.build_point())])
	var local_count := func() -> int:
		var n := 0
		for unit: Dictionary in fleet.crew.hub_robots(hub):
			if unit.type == model:
				n += 1
		return n
	var before: int = local_count.call()
	for tick: int in 75:
		if float(order.left) <= 0.0:
			break
		await _secs(1.0)
	var waiting := is_same(fleet.bay_orders().get(bay.key), order) and float(order.left) <= 0.0
	_check(waiting and local_count.call() == before, "Bot Bay: ready and waiting for release")
	await _secs(1.0)
	if first or survey_hire:
		_check(_beam_at(bay.stand_point(), 3.0), "robot: ready beacon returns to the Bay")
		_guide_check("ready robot pickup")
	await _open_bay(site)
	await _click_tag("build_" + model, site)
	_check(not fleet.bay_orders().has(bay.key), "Bot Bay: release clears the paid order")
	_check(local_count.call() == before + 1, "Bot Bay: release adds exactly one local " + model)


static func _close_bay(site: int = -1) -> void:
	var bay: BotBay = BotBay.of(_w, str(site)) if site >= 0 else BotBay.of(_w)
	if bay == null or not bay.is_open():
		return
	await _tap("open_globe")
	await _secs(0.6)
	await _story()
	_check(not bay.is_open() and _input_on(), "Bot Bay: %s closes it and Lumi moves again" % Settings.glyph("open_globe"))


static func _sel(ld: ListDetail) -> String:
	return str(ld.get("_sel")) if ld else ""


## Clicks the price square of row `id` (the tab must show it).
static func _click_tag(id: String, site: int = -1) -> void:
	var ld: ListDetail = _ld(site)
	if ld == null:
		_check(false, "bench: no open list to buy %s" % id)
		return
	if PadOnly.on:
		await PadOnly.row(ld, id)
		return
	var row: Button = (ld.get("_rows") as Dictionary).get(id) as Button
	if row == null:
		ld.select_id(id)  # its category: a player clicks the category chip; the row then shows
		await _frames(3)
		row = (ld.get("_rows") as Dictionary).get(id) as Button
	if row == null:
		_check(false, "bench: no row %s on the open tab" % id)
		return
	if _pad:
		await _pad_accept(row)
		return
	await _click((row.get_meta("parts") as Array)[3] as Control)


## On a pad: the D-pad moves the bench's focus to `row` (as a player does), then A acts on it.
static func _pad_accept(row: Button) -> void:
	var vp: Viewport = row.get_viewport()
	for dir: String in ["ui_down", "ui_up"]:
		for k: int in 14:
			if vp.gui_get_focus_owner() == row:
				break
			await _tap_ui(dir)
	_check(vp.gui_get_focus_owner() == row, "pad: the D-pad reaches the row (focus on %s)" % str(vp.gui_get_focus_owner()))
	await _tap_ui("ui_accept")
	await _secs(0.3)


static func _tap_ui(action: String) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			for down: bool in [true, false]:
				var e: InputEventJoypadButton = ev.duplicate()
				e.device = PadOnly.device
				e.pressed = down
				if PadOnly.on and down:
					PadOnly.count(e)
				Input.parse_input_event(e)
				Input.flush_buffered_events()
				await _frames(2)
			await _frames(2)
			return
	_check(false, "pad: no joypad button on %s" % action)


## A real left click (motion, press, release) at the middle of `c` on screen.
static func _click(c: Control) -> void:
	if PadOnly.on:
		await PadOnly.press(c)
		return
	if c == null or not c.is_visible_in_tree():
		_check(false, "click: the control is not on screen")
		return
	# Input.parse_input_event wants window pixels. With canvas_items
	# stretch, the canvas position alone can miss a price tag entirely.
	var vp := c.get_viewport()
	var lp := c.get_global_transform_with_canvas() * (c.size * 0.5)
	var pos := vp.get_final_transform() * lp
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	Input.parse_input_event(mm)
	Input.flush_buffered_events()
	await _frames(2)
	# A headless run has no window (size 0), so the window-to-viewport mapping drops mouse events
	# before the GUI sees them; then the same events go straight into the viewport, in its own
	# coordinates (the GUI's real picking, gui_input and button press from there on). The pointer
	# is aimed again until it is over the control: the bench's hologram may still be unfolding.
	var local: bool = DisplayServer.get_name() == "headless"
	var hov: Control = null
	var t0: float = _gt()
	while true:
		lp = c.get_global_transform_with_canvas() * (c.size * 0.5)
		pos = vp.get_final_transform() * lp
		if local:
			var lm := InputEventMouseMotion.new()
			lm.position = lp
			lm.global_position = lp
			vp.push_input(lm, true)
		else:
			var gm := InputEventMouseMotion.new()
			gm.position = pos
			gm.global_position = pos
			Input.parse_input_event(gm)
			Input.flush_buffered_events()
		await _frames(2)
		hov = vp.gui_get_hovered_control()
		if (hov != null and (hov == c or c.is_ancestor_of(hov))) or _gt() - t0 > 3.0:
			break
		await _frames(4)
	if hov == null or not (hov == c or c.is_ancestor_of(hov)):
		_check(false, "click: pointer aimed at %s at %s in window %s hit %s" % [c.name, pos, vp.get_window().position, str(hov)])
		return
	if _slow() > 0.0:
		await _linger("click")
		if not is_instance_valid(c) or not c.is_visible_in_tree():
			_check(false, "click: the control went away while the player read")
			return
	for down: bool in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.position = pos
		mb.global_position = pos
		mb.pressed = down
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(mb)  # Input's own state (is_mouse_button_pressed)
		Input.flush_buffered_events()
		if local:
			var lb: InputEventMouseButton = mb.duplicate()
			lb.position = lp
			lb.global_position = lp
			vp.push_input(lb, true)
		await _frames(2)
	await _secs(0.3)


# --- Walking with the keys --------------------------------------------------------------------

## --slow-player[=1.0]: a person rather than a script. They read each new card, look around now and then,
## read a menu before a click, press a moment late, stop on the way and set off the wrong way one time in
## four. The number stretches every pause (2 = twice as slow). Times are guesses at a first-time player.
static var _rng := RandomNumberGenerator.new()
static var _read_card: String = ""
static var _lingered: float = 0.0  ## game seconds spent on all of it


static func _slow() -> float:
	return DevHooks.get_f("slow-player", 1.0) if DevHooks.has("slow-player") else 0.0


static func _linger(why: String) -> void:
	var k: float = _slow()
	if k <= 0.0 or not is_instance_valid(_ob):
		return
	var s: float = 0.0
	match why:
		"piece":  # find the next piece and aim
			s = _rng.randf_range(0.3, 1.0)
			if _rng.randf() < 0.04:
				s += _rng.randf_range(4.0, 10.0)
		"use":
			s = _rng.randf_range(0.4, 1.2)
		"click":
			s = _rng.randf_range(1.0, 2.5)
		"menu":
			s = _rng.randf_range(3.0, 7.0)
		"walk":
			s = _rng.randf_range(0.5, 2.0)
	var card: String = str(_ob.current().get("id", ""))
	if card != _read_card:
		_read_card = card
		s += _rng.randf_range(4.0, 7.0)
	_lingered += s * k
	_release_all()
	await _secs(s * k)


## The wrong way for a few seconds, then the marker again.
static func _wrong_turn() -> void:
	var s: float = _rng.randf_range(3.0, 7.0) * _slow()
	var way: String = ["move_left", "move_right", "move_back"][_rng.randi() % 3]
	_lingered += s
	_hold_action(way, true)
	await _secs(s)
	_hold_action(way, false)


## Walks Lumi with W/A/S/D (camera frame) toward `to` until `arrived`. Sidesteps when blocked;
## after `max_s` he is put there (a FAIL: the walker could not get there).
static func _walk_to(to: Callable, arrived: Callable, what: String, stop_m: float = 0.0, max_s: float = 40.0, scoop: bool = false) -> void:
	if _slow() > 0.0 and not scoop and what != BACK_OUT and _flat(to.call() - _p.global_position).length() > 15.0:
		await _linger("walk")
		if _rng.randf() < 0.25 and not _across_water(to.call()):
			await _wrong_turn()
	var stop_in: float = _rng.randf_range(5.0, 12.0)  # --slow-player: seconds of walking until the next short stop
	var t0: float = _gt()
	var last: Vector3 = _p.global_position
	var still: float = 0.0
	var side: float = 0.0
	var side_dir: int = 1
	var tries: int = 0
	var detour: Vector3 = Vector3.ZERO
	var best_d: float = INF
	var aimed: Vector3 = to.call()
	var from_pos: Vector3 = _p.global_position
	var path: Array[Vector3] = []
	var plans: int = 0
	# Each local plan covers about 15 m ahead. A trip back across the
	# whole town can encounter more than four rows of yard furniture.
	var max_plans := maxi(4, ceili(_flat(to.call() - from_pos).length() / 12.0)) if _full else 4
	var hop_until := 0.0
	var jump_key := _event("jump")
	var shared_hop := jump_key != null and InputMap.event_is_action(jump_key, "interact")
	var avoid_bales := false
	var dt := 3.0 * _tick_s()
	var town_route := _town_route()
	var boarding := town_route and what == "the rocket boarding ramp"
	var approach_pending := boarding and _flat(to.call() - from_pos).length() > 48.0
	# The first marked block may be beyond an entire dome. A local
	# search can trap the keyboard walker in a courtyard on the way out.
	var distant_block := town_route and scoop and Homeward.current_planet() > 0 and _flat(to.call() - from_pos).length() > 25.0
	# Start from open ground at a landmark. Waiting for a collision can
	# walk the driver into a fenced service lane at Crane Court, where
	# even the first step of a full-width path is already obstructed.
	if distant_block:
		max_s = maxf(max_s, 75.0)
	if distant_block or (boarding and _flat(to.call() - from_pos).length() > 20.0):
		path = _plan_path(to.call(), true, false, boarding)
		print("%s approach to %s, %d points" % [TAG, what, path.size()])
	var corner := Vector3.INF
	_trail.clear()
	var trail_t: float = 0.0
	while is_instance_valid(_p) and not bool(arrived.call()):
		# A Bloom Core film can play midway through a scoop. It owns the
		# controls, so it isn't time spent trying to get around an obstacle.
		if _full and not _input_on():
			_release_all()
			var held := _gt()
			# Leave time for every translated line of the Cradle film.
			await _wait(_input_on, 150.0 if CradleAnswers.playing else 45.0)
			if not _input_on():
				_check(false, "walk: controls never returned on the way to %s (%s)" % [what, PadOnly.screens(_w)])
				if not DevHooks.has("full-run"):  # tools/full_run.gd notes a slip and tries again
					_tree.quit(1)
				return
			t0 += _gt() - held
			print("%s controls returned after %.1f game s" % [TAG, _gt() - held])
		if _gt() - t0 > max_s:
			var at: Vector3 = to.call()
			if _flat(_p.global_position - from_pos).length() < 0.5:  # [v9a] never left the spot: why (keys still held)
				_freeze_report(what, at)
			_release_all()
			if what == "a piece":  # wedged somewhere (across the bin bay's shore): a player goes elsewhere
				print("%s note: a piece at %s out of the walker's way, took junk elsewhere" % [TAG, _yard(at)])
				var f: HexField = _w.get("field") as HexField
				for pid: int in f.pieces_within(at, 5.0):
					_skip[pid] = true
				_unstick = true
				_unstick_to = from_pos
				return
			if _full and what == BACK_OUT:  # only a way to get clear of a mound: from wherever he is now he goes on
				print("%s note: did not get back to where he came from in %.0f s, goes on from %s" % [TAG, max_s, _yard(_p.global_position)])
				return
			_stuck_report(what, at)
			if _full:
				_check(false, "walk: stuck trying to reach %s in %.0f s with the keys (%.1f m left)" % [what, max_s, _flat(at - _p.global_position).length()])
				if not DevHooks.has("full-run"):  # tools/full_run.gd notes a slip and tries again
					_tree.quit(1)
				return
			_check(false, "walk: could not get to %s in %.0f s with the keys (%.1f m left, stuck at %s, target %s; put there)" % [what, max_s, _flat(at - _p.global_position).length(), _yard(_p.global_position), _yard(at)])
			_stand(at - _flat(at - _p.global_position).normalized() * maxf(stop_m, 1.0), at)
			await _frames(4)
			return
		if _slow() > 0.0 and not scoop:
			stop_in -= dt
			if stop_in <= 0.0:
				stop_in = _rng.randf_range(5.0, 12.0)
				var stood: float = _gt()
				await _linger("walk")
				t0 += _gt() - stood
		var tgt: Vector3 = to.call()
		# A guide's next point is a new goal. Measured against the best distance to the last one he
		# never got nearer, and swung left and right beside the Wend Bridge until his time was up.
		if _flat(tgt - aimed).length() > 3.0:
			best_d = INF
			still = 0.0
			tries = 0
			detour = Vector3.ZERO
			path.clear()
		aimed = tgt
		# The first search on a long trip ends before the yard loads.
		# Plan again on open ground once the whole landing site fits.
		if approach_pending and _flat(tgt - _p.global_position).length() < 44.0:
			approach_pending = false
			var approach := _plan_path(tgt, true, false, true)
			if not approach.is_empty():
				path = approach
				still = 0.0
				side = 0.0
				print("%s landing site approach, %d points" % [TAG, path.size()])
		# [v9a] Blocked: look at the ground round him as a player does and take the way round (a path
		# over a 0.5 m map of what stands at knee to chest height, his body's width clear). Pushing
		# straight on and stepping aside left and right paced him along a knee-high salvage prop for
		# 40 s south of the bin bay (CI: "could not get to the scale").
		# The fenced lots at Crane Court can extend beyond a local scan.
		# Follow the street round the whole lot. When pressed into a corner,
		# let a sidestep move us clear before spending another attempt.
		if tries > plans and plans < max_plans and path.is_empty() and (corner == Vector3.INF or corner.distance_to(_p.global_position) > 2.0):
			plans += 1
			var whole_lot := boarding or distant_block or (town_route and not scoop and plans > 1)
			# A picks up a nearby bale instead of jumping over it. Plan
			# around the same solid bales that stopped the controller walk.
			# On foot too once one way round has failed: two bales side by side
			# held the walker in the notch between them until the hex timed out.
			avoid_bales = ((_full and shared_hop) or plans > 1) and _p.nearest_loose_cube() != null
			path = _plan_path(tgt, whole_lot, avoid_bales, boarding)
			corner = _p.global_position if whole_lot and path.is_empty() else Vector3.INF
			print("%s note: %s: blocked at %s, a way round %d points long" % [TAG, what, _yard(_p.global_position).split(" =")[0], path.size()])
		# At 4x with Tread Speed II, three frames cover 1.10 m. Steering
		# that far at each 1 m corner cuts through a wall or overshoots it.
		var precise := (town_route or avoid_bales) and not path.is_empty()
		var frames := 1 if precise else 3
		dt = frames * _tick_s()
		while not path.is_empty() and _flat(path[0] - _p.global_position).length() < (0.32 if precise else 0.7):
			path.pop_front()
			side = 0.0
			still = 0.0  # going round is progress
		if not path.is_empty():
			tgt = path[0]
		# Blocked a while (a wall of the bin's bay, a crate): go round by the open yard first, as a
		# player would: a point 4 m from the target on the yard-centre side, then the target.
		elif tries >= 3 and plans >= max_plans and detour == Vector3.ZERO:
			var yard := _so.sites.rocket_site() if town_route else 0
			var c: Vector3 = (_so.globe.sites[yard]["transform"] as Transform3D).origin
			detour = tgt + _flat(c - tgt).normalized() * 4.0
		if detour != Vector3.ZERO and path.is_empty():
			if _flat(detour - _p.global_position).length() < 0.8:
				detour = Vector3.INF  # reached: the target again
			elif detour != Vector3.INF:
				tgt = detour
		var cam: Node = _p.get("sphere_cam")
		var fr: Basis = cam.get("frame") if cam and "frame" in cam else _p.global_basis
		var d: Vector3 = _flat(tgt - _p.global_position)
		if stop_m > 0.0 and d.length() < stop_m and path.is_empty() and (detour == Vector3.ZERO or detour == Vector3.INF):
			break
		# Steer round what stands in the way, as a player does: the first free direction turning
		# out from the straight line (a ray 1.6 m ahead at knee and chest height).
		var dir: Vector3 = _steer(d.normalized(), minf(d.length(), 1.6), side_dir)
		if side > 0.0 and path.is_empty():  # still wedged: commit to the other side for a moment
			side -= dt
			# A long sidestep lasts longer than the stuck timer. Give the
			# forward stick a chance before turning sideways again.
			still = 0.0
			dir = _steer(dir.rotated(_p.global_position.normalized(), PI * 0.5 * side_dir), 1.2, side_dir)
		var x: float = dir.dot(fr.x)
		var z: float = dir.dot(fr.z)
		var n: float = maxf(absf(x), absf(z))
		if _mouse:
			_mouse.set("aim", dir)
		if PadOnly.on:
			PadOnly.stick(Vector2(x, z).normalized())
		else:
			_hold_action("move_right", x > n * 0.4)
			_hold_action("move_left", x < -n * 0.4)
			_hold_action("move_back", z > n * 0.4)
			_hold_action("move_forward", z < -n * 0.4)
		_hold_action("scoop", scoop and d.length() < 3.0)
		if DevHooks.has("hurry") or DevHooks.has("rusher"):  # a player in a hurry: boost held on open stretches, let go near things
			_hold_action("boost", d.length() > 10.0 and side <= 0.0)
		if _full:
			_hold_action("jump", _gt() < hop_until)
		if scoop:
			if await _watch_scoop(frames):
				break
		else:
			await _frames(frames)
		trail_t += dt
		if trail_t >= 1.0:
			trail_t = 0.0
			_trail.append(_yard(_p.global_position).split(" =")[0].trim_prefix("yard "))
		# Stuck is no progress toward the target (pushing on a thin post he jitters a few mm a tick).
		var dist: float = _flat(to.call() - _p.global_position).length()
		if dist < best_d - 0.3:
			best_d = dist
			still = 0.0
		else:
			still += dt
		last = _p.global_position
		if _full and still > 0.6 and _gt() > hop_until + 0.6 and _p.can_hop():
			# A cleaner can leave a rigid bale on an already planned path.
			for hit: KinematicCollision3D in _p.sphere_motor.hits:
				if hit.get_collider() is JunkCube or _is_solid_trash(hit):
					# With shared A, Use wins. Let the normal side-step and
					# path planner go around rather than lifting or dropping a
					# bale, digging, or opening a station with a jump attempt.
					if shared_hop and _p.has_use_target():
						PadOnly.hops_refused += 1
						break
					hop_until = _gt() + 0.4
					still = 0.0
					print("%s hop over %s on the way to %s at %s" % [TAG, "a loose bale" if hit.get_collider() is JunkCube else "solid trash", what, _yard(_p.global_position)])
					break
		if still > 2.0 and not path.is_empty():
			# At the Fairground bench, planning from the same corner kept
			# choosing the same blocked first step. Move clear before retrying.
			if town_route and not scoop:
				corner = _p.global_position
				var contacts: PackedStringArray = []
				for hit: KinematicCollision3D in _p.sphere_motor.hits:
					var obstacle := hit.get_collider() as Node
					if obstacle and absf(hit.get_normal().dot(corner.normalized())) < 0.8:
						contacts.append(str(obstacle.get_path()))
				print("%s stalled turn toward %s at %s, next %.2f m away, side contacts %s" % [
					TAG, what, _yard(corner), _flat(path[0] - corner).length(), contacts])
			path.clear()
			side = 0.0
		if still > 1.0 and side <= 0.0:
			tries += 1
			side = minf(0.6 + 0.3 * tries, 1.5)  # a bit longer each time (capped), alternating sides
			side_dir = -side_dir
			still = 0.0
	_release_all()
	if not is_instance_valid(_p):  # quit to the title on the way
		return
	await _frames(3)


## A piece or pile of trash in his way (solid since PR 223): a person hops onto it.
static func _is_solid_trash(hit: KinematicCollision3D) -> bool:
	var body := hit.get_collider() as Node
	if body == null or not str(body.get_path()).contains("/Junk/"):
		return false
	return absf(hit.get_normal().dot(_p.global_position.normalized())) < 0.8


static var _steer_log: bool = false


## [v9a] A way round from Lumi toward `target` over a 0.5 m map (31 m across) of what stands from
## knee to chest height, his body's width clear, on land: waypoints (each 1 m or so) to the free
## cell nearest the target. Empty if none gets nearer than he is.
static func _plan_path(target: Vector3, whole_lot := false, avoid_bales := false, boarding := false) -> Array[Vector3]:
	var hover := _p.can_hover_water()
	var out: Array[Vector3] = []
	var space: PhysicsDirectSpaceState3D = _p.get_world_3d().direct_space_state
	var u: Vector3 = _p.global_position.normalized()
	var fr: Basis = SphereGrid.frame(u)
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.5, 0.9)  # his width; from 0.3 m (steps he walks over) to 0.8 m
	q.shape = box
	var height := 0.55
	if _town_route() or avoid_bales:
		# Match the player's cylinder and allow for keyboard cornering.
		var body := CylinderShape3D.new()
		# A tight shortcut beside a sloping glasshouse traps the keyboard walker.
		# Leave room to steer around the whole dome when returning to the ship.
		body.radius = Patch.BODY_R + (0.42 if boarding else 0.15)
		body.height = 0.95
		height = 0.25 + body.height * 0.5
		q.shape = body
	q.collision_mask = _p.collision_mask
	q.exclude = [_p.get_rid()]
	var reach := clampi(ceili(_flat(target - _p.global_position).length() * 2.0) + 16, 48, 100) if whole_lot else 31
	var w: int = 2 * reach + 1
	var at: Callable = func(i: int) -> Vector3:
		return _p.global_position + fr.x * ((i % w - reach) * 0.5) + fr.z * ((i / w - reach) * 0.5)
	var start: int = reach * w + reach
	var prev := PackedInt32Array()
	prev.resize(w * w)
	prev.fill(-2)
	prev[start] = -1
	var queue: Array[int] = [start]
	var best: int = start
	var best_d: float = _flat(target - _p.global_position).length()
	var steps := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
	# Between two bales every cardinal step may touch one. Allow a
	# diagonal first step to back out, then follow the usual grid.
	var exits := steps + [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var head: int = 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		var dd: float = _flat(target - at.call(i)).length()
		if dd < best_d:
			best_d = dd
			best = i
		if dd < 0.6:
			break
		var x: int = i % w
		var z: int = i / w
		for o: Vector2i in (exits if avoid_bales and i == start else steps):
			var nx: int = x + o.x
			var nz: int = z + o.y
			if nx < 0 or nz < 0 or nx >= w or nz >= w:
				continue
			var j: int = nz * w + nx
			if prev[j] != -2:
				continue
			# Query only the reachable frontier, once per cell. A blocked
			# neighbour cannot become free during this synchronous search.
			prev[j] = -3
			var c: Vector3 = at.call(j)
			if not hover and (bool(_p.call("_water_at", c)) or (_reach and _reach.why_ground(c.normalized()) == "water")):
				continue
			q.transform = Transform3D(fr, _so.globe.terrain.ground(c.normalized()) + u * height)
			var clear := true
			for hit: Dictionary in space.intersect_shape(q, 4):
				# The downhill edge of a wide cylinder can intersect the ground
				# on walkable slopes. Only ignore streamed terrain in this route
				# query. The motor, shore test and collision steering still apply.
				if boarding:
					var collider := hit.get("collider") as Node
					if collider and collider.get_parent() and collider.get_parent().get_parent() is SphereStreamer:
						continue
				if avoid_bales or not (hit.get("collider") is JunkCube):
					clear = false
					break
			if clear:
				prev[j] = i
				queue.append(j)
	if best == start:
		return out
	var cells: Array[int] = []
	var k: int = best
	while k != -1:
		cells.push_front(k)
		k = prev[k]
	# A shortcut across the first corner can walk straight back into a bale.
	var stride := 1 if avoid_bales else 2
	for n: int in range(stride, cells.size(), stride):
		out.append(at.call(cells[n]))
	if (cells.size() - 1) % stride != 0:
		out.append(at.call(cells[-1]))
	return out


static func _steer(dir: Vector3, ahead: float, prefer: int) -> Vector3:
	var space: PhysicsDirectSpaceState3D = _p.get_world_3d().direct_space_state
	var u: Vector3 = _p.global_position.normalized()
	var in_water: bool = _p.can_hover_water() or bool(_p.call("_water_at", _p.global_position))
	var why: Array[String] = []  # [v9a] dev --walk-opening-steer-log: what each blocked heading met
	for k: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
		var dd: Vector3 = dir.rotated(u, deg_to_rad(25.0) * k * prefer)
		# On land he stops at the shore (water ahead is a wall); in the water he can always wade out.
		var free: bool = in_water or not bool(_p.call("_water_at", _p.global_position + dd * maxf(ahead, 0.9)))
		for h: float in ([0.35, 0.9] if free else []):
			var from: Vector3 = _p.global_position + u * h
			var q := PhysicsRayQueryParameters3D.create(from, from + dd * maxf(ahead, 0.6), _p.collision_mask)
			q.exclude = [_p.get_rid()]
			var hit: Dictionary = space.intersect_ray(q)
			# [v9a] Ground he can walk up is not a wall: a knee-high ray ran into a rise in the yard's
			# ground south of the bin bay and the walker paced sideways there for 40 s with nothing in
			# its way (CI and a spot test: no contact, only the terrain chunk near).
			if not hit.is_empty() and not (hit["collider"] is JunkCube) and (hit["normal"] as Vector3).dot(u) < 0.7:
				free = false
				if _steer_log:
					why.append("%d:%s@%.2f/%.1fm n%.2f" % [k, str((hit["collider"] as Node).name) if hit["collider"] is Node else "?", h, _flat(hit["position"] - _p.global_position).length(), (hit["normal"] as Vector3).dot(u)])
				break
		if not free and _steer_log and why.size() < 12 and (why.is_empty() or not why[-1].begins_with(str(k) + ":")):
			why.append("%d:water" % k)
		if free:
			if _steer_log and k != 0:
				print("%s steer at %s: k=%d (%s)" % [TAG, _yard(_p.global_position).split(" =")[0], k, ", ".join(why)])
			return dd
	if _steer_log:
		print("%s steer at %s: nothing free (%s)" % [TAG, _yard(_p.global_position).split(" =")[0], ", ".join(why)])
	return dir


## A point in the start yard's own metres (x, z from its centre): readable in the log.
static func _yard(at: Vector3) -> String:
	var l: Vector3 = (_so.globe.sites[0]["transform"] as Transform3D).affine_inverse() * at
	return "yard (%.1f, %.1f) = world %.1f,%.1f,%.1f" % [l.x, l.z, at.x, at.y, at.z]


static func _flat(v: Vector3) -> Vector3:
	var u: Vector3 = _p.global_position.normalized()
	return v - u * v.dot(u)


static func _stand(pos: Vector3, look: Vector3) -> void:
	var gp: Vector3 = _so.globe.terrain.ground(pos.normalized())
	var up: Vector3 = gp.normalized()
	var fwd: Vector3 = look - gp
	fwd = (fwd - up * fwd.dot(up)).normalized()
	_p.place_on_sphere(gp, fwd)


# --- Input ------------------------------------------------------------------------------------

static func _input_on() -> bool:
	return _p.input is PlayerInput and (_p.input as PlayerInput).enabled


static func _event(action: String) -> InputEvent:
	if _harvest_keys and action in ["scoop", "cube"]:
		var code := KEY_X if action == "scoop" else KEY_C
		for key: InputEvent in InputMap.action_get_events(action):
			if key is InputEventKey and key.physical_keycode == code:
				var press := key.duplicate() as InputEventKey
				press.keycode = code
				return press
		return null
	for ev: InputEvent in InputMap.action_get_events(action):
		var pad: bool = ev is InputEventJoypadButton or ev is InputEventJoypadMotion
		if pad == _pad:
			var e: InputEvent = ev.duplicate()
			if pad:
				e.device = PadOnly.device  # (keyboard and mouse events keep the map's own device)
			return e
	return null


static func _send(action: String, down: bool) -> void:
	var ev: InputEvent = _event(action)
	if ev == null:
		_check(false, "no key or button bound to %s" % action)
		return
	if ev is InputEventMouseButton:
		(ev as InputEventMouseButton).pressed = down
	elif ev is InputEventKey:
		(ev as InputEventKey).pressed = down
	elif ev is InputEventJoypadButton:
		(ev as InputEventJoypadButton).pressed = down
	elif ev is InputEventJoypadMotion:  # a stick or trigger: full tilt, or back to rest
		(ev as InputEventJoypadMotion).axis_value = (ev as InputEventJoypadMotion).axis_value if down else 0.0
	if PadOnly.on and down:
		PadOnly.count(_event(action))
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## Another window came to the front (runs side by side open windows of their own): the game let go of
## every key, as it should, and waits for the player to come back. The driver comes back: true if so.
static var _epoch: int = 0

static func _come_back() -> bool:
	if not InputGuard.away and InputGuard.focus_epoch == _epoch:
		return false
	_epoch = InputGuard.focus_epoch
	InputGuard.away = false
	_keys.clear()
	return true


static func _hold_action(action: String, down: bool) -> void:
	_come_back()
	if bool(_keys.get(action, false)) == down:
		return
	_keys[action] = down
	if _mouse:
		_mouse.call("hold", action, down)
		return
	if _pad and action.begins_with("move_"):  # one stick: both directions of an axis share it
		var x: float = (1.0 if bool(_keys.get("move_right", false)) else 0.0) - (1.0 if bool(_keys.get("move_left", false)) else 0.0)
		var y: float = (1.0 if bool(_keys.get("move_back", false)) else 0.0) - (1.0 if bool(_keys.get("move_forward", false)) else 0.0)
		if PadOnly.on:
			PadOnly.stick(Vector2(x, y))
			return
		for ax: Array in [[JOY_AXIS_LEFT_X, x], [JOY_AXIS_LEFT_Y, y]]:
			var m := InputEventJoypadMotion.new()
			m.device = 0
			m.axis = ax[0]
			m.axis_value = ax[1]
			Input.parse_input_event(m)
		Input.flush_buffered_events()
		return
	_send(action, down)


static func _release_all() -> void:
	for a: String in _keys.keys():
		_hold_action(a, false)
	if PadOnly.on:
		PadOnly.stick(Vector2.ZERO)


static func _tap(action: String) -> void:
	if action == "interact":
		await _linger("use")
	if _mouse:
		await _mouse.call("tap", action)
		return
	if _come_back():
		await _frames(6)  # the press that comes back does nothing in play: not this one
	await _tree.physics_frame
	_send(action, true)
	await _frames(6)
	_send(action, false)
	await _frames(3)


static func _key_tap(code: Key) -> void:
	if PadOnly.on:
		await PadOnly.key(code)
		return
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await _frames(6)
	await _frames(3)


# --- Small helpers ----------------------------------------------------------------------------

static func _said(t: String) -> bool:
	for s: String in _toasts:
		if not s.begins_with("Achievement") and t.to_lower() in s.to_lower():
			return true
	return false


## The floating 3D lines (Vfx.float_text) shown since index `i0` of its pool.
static func _float_idx() -> int:
	return int(Vfx.get("_text_idx"))


static func _floats_since(i0: int) -> Array[String]:
	var out: Array[String] = []
	var pool: Array = Vfx.get("_texts")
	var i: int = i0
	while i != _float_idx() and out.size() < pool.size():
		out.append(str((pool[i] as Label3D).text))
		i = (i + 1) % pool.size()
	return out


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


static func _wait(cond: Callable, secs: float) -> void:
	var t0: float = _gt()
	while not bool(cond.call()) and _gt() - t0 < secs:
		await _close_cd_prompt()
		await _frames(6)


## A scratched CD he walks over opens its own question and pauses the game. The driver closes it
## with Esc, as a player can (it goes into the CD case), or the walk waits for ever.
static func _close_cd_prompt() -> void:
	var ui: Node = _w.get_node_or_null("ScratchedCdUI") if is_instance_valid(_w) else null
	if ui == null or str(ui.get("_ask_id")) == "":
		return
	print("%s a scratched CD asks: Esc keeps it" % TAG)
	if PadOnly.on:
		await PadOnly.key(KEY_ESCAPE)
		return
	for down: bool in [true, false]:
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.physical_keycode = KEY_ESCAPE
		esc.pressed = down
		Input.parse_input_event(esc)
	for i: int in 3:  # read on a drawn frame: a second Esc before that would open the pause menu
		await _tree.process_frame


## Game seconds waited by physics frames (a slow or busy machine runs the same game time; a
## wall-clock wait gave it fewer frames, and the walk lost a CI run that way).
static func _secs(s: float) -> void:
	await _frames(maxi(1, int(ceil(s / _tick_s()))))


## Full runs can fast-forward simulation. The fixed scale also keeps the
## intro's pause/resume test advancing while the cinematic itself is paused.
static func _tick_s() -> float:
	return (_ts if _full else 1.0) / float(Engine.physics_ticks_per_second)


## Game seconds since start. Counted up tick by tick at the rate each stretch ran at: on a slow
## picture the game goes from 120 to 60 ticks a second (systems/tick_rate.gd), and all ticks so far
## times the new length jumped a minute ahead, so every walk and wait under way ran out at once.
static func _gt() -> float:
	var f: int = Engine.get_physics_frames()
	_clock += float(f - _clock_f) * _tick_s()
	_clock_f = f
	return _clock


static var _clock: float = 0.0
static var _clock_f: int = 0


static func _frames(n: int) -> void:
	for k: int in n:
		await _tree.physics_frame
		_gt()
