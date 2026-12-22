extends GutTest
## Juno follows the active card. WREN keeps the story and priority on the shared bar.

class GuideCard extends Objectives:
	var target := {"to": "place", "pos": Vector3(9, 3, 7)}
	var price := {}
	var detour := []
	var metal := false

	func metal_available() -> bool:
		return metal

	func step_target(_def: Dictionary) -> Dictionary:
		return target

	func _step_price() -> Dictionary:
		return price

	func situation_target() -> Array:
		return detour


class GuideWorld extends Node3D:
	var _cubes_root: Node3D
	var objectives: Objectives
	var depot: Depot
	var goals: Goals
	var field: HexField
	var wren: Wren
	var music: Node
	var fleet: SphereFleet
	var hub: Hub
	var outposts: Outposts
	var patch: Patch
	var tutorial: Tutorial
	var intro: Node
	var hud: CanvasLayer
	var orbit: SliceOrbit
	var launching := false
	var modal := false
	var by_bench := false

	func add_cube(cube: JunkCube) -> void:
		_cubes_root.add_child(cube)

	func near_bench() -> bool:
		return by_bench

	func any_modal_open() -> bool:
		return modal or (orbit != null and orbit.any_modal_open())


class RadioListener extends Patch:
	func _ready() -> void:
		pass


class GuideTown extends HubPurpose:
	var task := {"do": "clean", "need": 1, "have": 0}

	func current_step(_site: int) -> Dictionary:
		return task


class FieldBench extends GuideTown:
	func bench_point() -> Variant:
		return Vector3(11, 4, 8)


class LocalFleet extends SphereFleet:
	func here_hub() -> int:
		return 17


var world: GuideWorld
var director: GlimDirector
var bar: Subtitles
var card: GuideCard
var _saved: Dictionary
var _subtitles: bool
var _previous_bar: Subtitles
var _planet: String
var _spoken: Array[String] = []


func before_each() -> void:
	# Digging is off in the game; these older tests still cover the dormant code.
	PartDetector.DIGGING = true
	_saved = GameState.to_dict()
	GameState.new_game()
	_planet = PlanetCfg.current
	PlanetCfg.current = "verdance"
	_subtitles = Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	_previous_bar = Subtitles.current
	_spoken.clear()
	world = GuideWorld.new()
	add_child_autofree(world)
	world.patch = autofree(Patch.new())
	card = autofree(GuideCard.new())
	card.world = world
	card.chain = [{"id": "bench2", "key": "objective_test"}, {"id": "robot", "key": "next_test"}]
	card.revealed = true
	world.objectives = card
	world.wren = autofree(Wren.new())
	world.wren.world = world
	director = GlimDirector.new()
	director.name = "GlimDirector"
	director.world = world
	world.add_child(director)
	director.set_process(false)
	director.bot = autofree(GlimBot.new())
	director.guide_spoke.connect(func(line: String) -> void: _spoken.append(line))
	bar = Subtitles.new()
	world.add_child(bar)
	bar.set_process(false)
	GameState.flags["signal_tower"] = 1
	GameState.flags["wren_briefed"] = true


func after_each() -> void:
	PartDetector.DIGGING = false
	GameState.from_dict(_saved)
	PlanetCfg.current = _planet
	Settings.subtitles_enabled = _subtitles
	Subtitles.current = _previous_bar


func _settle() -> void:
	for i: int in 5:
		director._guide_tick(0.36)


func test_research_guide_leaves_the_cancel_button_and_uses_the_running_clock() -> void:
	var o: Objectives = autofree(Objectives.new())
	o.world = world
	o.revealed = true
	var chain: Array = Economy.read_json(Objectives.PATH)["objectives"]
	o.chain = chain.filter(func(d: Dictionary) -> bool: return d["id"] == "research1")
	GameState.currencies["cubes"] = BigNum.from_float(5000)
	GameState.flags["bench_tier"] = 3
	assert_eq(o.bench_row(), ["research", ""])
	var first := director.guide.task_cue(o.current(), o.step_target(o.current()), o)
	assert_string_contains(first.text, "Pick a project")
	assert_true(Research.start("scoop_beam"))
	var remaining := Research.duration("scoop_beam") * 0.5
	GameState.stats["time_played"] = Research.now() + remaining
	var running := o.current()
	assert_eq(o.progress(), [0.5, Research.time_text(remaining) + " left"])
	assert_eq(o.bench_row(), [])
	assert_eq(o.step_target(running)["to"], "hex")
	var working := director.guide.task_cue(running, o.step_target(running), o)
	assert_eq(working.id, first.id, "a player who already heard the instructions gets no second prompt")
	assert_string_contains(working.text, "next hex")
	assert_true(Research.cancel("scoop_beam"))
	assert_false(o.current().has("_research_active"))
	assert_eq(o.bench_row(), ["research", ""])


func test_remote_bench_distinguishes_landing_yard_from_local_cleanup_and_the_rocket_pad() -> void:
	var o: Objectives = autofree(Objectives.new())
	o.world = world
	o.revealed = true
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites: OrbitSites = autofree(OrbitSites.new())
	world.orbit.sites = sites
	sites.so = world.orbit
	var yard: FieldBench = autofree(FieldBench.new())
	sites.purpose = yard
	var chain: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var goals: Array = Economy.read_json("res://data/goals.json")["goals"]
	for d: Dictionary in chain + goals:
		var id := str(d["id"])
		if id not in ["base3", "base_4", "base_5", "rocket_tier_2", "rocket_tier_3"]:
			continue
		var local := d.duplicate()
		if goals.has(d):
			local["_goal"] = 0
		yard.site = o.plan_site(3 if id in ["base3", "rocket_tier_2"] else (4 if id == "base_4" else 5))
		o.chain = [local]
		var target := o.step_target(o.current())
		assert_eq(target["pos"], yard.bench_point())
		var rocket := id.begins_with("rocket")
		assert_eq(target["row"], ["patch", "rocket_tier" if rocket else "hub_level"])
		var line := str(director.guide.task_cue(o.current(), target, o).text)
		assert_string_contains(line, "bench")
		assert_string_contains(line, "Mk " if rocket else "Landing Yard")


func test_wake_up_has_a_distinct_speaker_and_one_chirp_then_lights_the_way() -> void:
	director._on_yard_built("glim")
	_settle()
	assert_false(bar.is_busy())
	assert_null(card.guide_target())
	director.play_repair()  # the no-pod fallback
	assert_false(GameState.flags.has("glim_repair_pending"))
	director._moment = true
	_settle()
	assert_true(_spoken.is_empty())
	director._moment = false
	world.modal = true
	_settle()
	assert_null(card.guide_target())
	assert_true(_spoken.is_empty())
	world.modal = false
	_settle()
	assert_eq(_spoken.size(), 1)
	assert_true(bar.is_busy("glim"))
	assert_false(bar.is_busy("wren"))
	assert_eq(bar._tag.text, tr("Juno"))
	assert_string_contains(bar.current_text(), "Lumi")
	assert_string_contains(bar.current_text(), Tunes.receiver_control())
	assert_eq(Subtitles.beeps_for("glim", true), 1)
	assert_eq(Subtitles.beeps_for("glim", false), 0)
	assert_eq(card.guide_target(), card.target.pos)
	assert_false(GameState.flags.has("glim_hello"))


func test_radio_goes_first_and_a_changed_card_never_speaks_the_old_instruction() -> void:
	Glim.set_found()
	world.wren.speak("Radio", 0, true)
	_settle()
	assert_false(bar.is_busy())
	world.wren._queue.clear()
	bar.queue_line("Radio", "wren")
	_settle()
	assert_true(_spoken.is_empty())
	card.step = 1
	bar.clear()
	director._guide_tick(0.36)
	assert_true(_spoken.is_empty(), "let the new target settle")
	_settle()
	assert_eq(_spoken.size(), 1)
	assert_string_contains(bar.current_text(), "first helper")
	assert_true(world.wren._bar_busy(), "a fresh radio cue can still expire before its turn")
	assert_false((GameState.flags["glim_guide"] as Dictionary).has("bench2"))
	bar.clear()
	director.guide = GlimDirector.GuideVoice.new()
	_settle()
	assert_eq(_spoken.size(), 1, "a resumed save never repeats the same instruction")


func test_first_helper_hint_returns_if_lumi_takes_longer_to_hire() -> void:
	Glim.set_found()
	card.step = 1
	bar._starts.assign([0.0, 6.0])
	bar._clock = 14.0
	_settle()
	assert_true(_spoken.is_empty(), "leave the last start for a quick purchase")
	assert_string_contains(director.guide.task_cue(card.current(), card.target, card).text, "first helper")
	bar._clock = Subtitles.PACE_WINDOW_S + 0.1
	_settle()
	assert_string_contains(bar.current_text(), "first helper")
	assert_eq(bar._starts.size(), Subtitles.PACE_MAX - 1, "one start remains for the receipt")


func test_first_hire_receipt_precedes_the_radio_and_cleanup_at_the_pace_limit(full: bool = use_parameters([false, true])) -> void:
	Glim.set_found()
	card.step = 1
	bar._starts.assign([0.0, 6.0])
	if full:
		bar._starts.append(12.0)
	bar._clock = 14.0
	_settle()
	assert_true(_spoken.is_empty())
	# The Bay hides the bar when the hire and its receipt arrive together.
	bar._under_screen = true
	world.wren.lines = Economy.read_json("res://data/wren_lines.json")
	world.wren.line_started.connect(world.wren._gate)
	world.wren.line_out.connect(bar.show_line)
	world.wren.say("robot_built", 1.0, true, {"robot": "Dibs-38"})
	bar.queue_toast(tr("Meet %s! Your first Scoopie is on cleanup duty.") % "Dibs-38", "story")
	card.chain.append({"id": "hex3", "key": "cleanup_test"})
	card.step = 2
	bar._under_screen = false
	# Give WREN the first frame after closing, before the bar can redraw.
	world.wren._process(0.1)
	bar._process(0.1)
	assert_eq(world.wren.queued(), 1, "the reaction waits behind the receipt")
	if full:
		assert_eq(bar.current_text(), "", "a full window still holds the receipt")
		assert_eq(bar.starts_total, 0)
		bar._clock = Subtitles.PACE_WINDOW_S + 0.1
		bar._process(0.1)
	assert_string_contains(bar.current_text(), "Dibs-38")
	assert_eq(bar.starts_total, 1)
	_settle()
	assert_true(_spoken.is_empty())
	for i: int in 60:
		bar._process(0.2)
		if not bar.is_busy("toast:story"):
			break
	assert_false(bar.is_busy("toast:story"))
	bar._process(Subtitles.TOAST_GAP_S + 0.1)
	bar._clock += Subtitles.PACE_WINDOW_S
	world.wren._process(0.1)
	assert_eq(bar._cur.get("speaker"), "wren")
	bar.clear()
	_settle()
	assert_eq(_spoken.size(), 1)
	assert_string_contains(bar.current_text(), "three hexes")


func test_hiring_retires_only_the_first_helper_instruction(radio: bool = use_parameters([false, true])) -> void:
	Glim.set_found()
	card.step = 1
	_settle()
	assert_string_contains(bar.current_text(), "first helper")
	bar.queue_line("Second page", "glim", "robot")
	if radio:
		bar.queue_line("A message from home.", "wren")
	EventBus.robot_built.emit("Cog-25")
	bar.queue_toast("Scoopie Cog-25 is built. It starts cleaning.", "story")
	assert_false(bar.is_busy("glim"), "no stale hint or extra page under the Bay")
	if radio:
		assert_eq(bar.current_text(), "A message from home.")
		assert_eq(bar._queue.size(), 1)
		assert_string_contains(str(bar._queue.front().get("text")), "Cog-25")
	else:
		assert_string_contains(bar.current_text(), "Cog-25")
		assert_eq(bar._beeps_left, 0, "no stray chirp over the hire")


func test_live_juno_wren_and_toasts_leave_only_one_short_task_and_cost() -> void:
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(hud)
	hud.goals.visible = true
	hud.goals._head.visible = false
	hud.goals.expanded = true
	var panel := hud.goals.objective
	card.chain[0].merge({"text": "Build the Bay at the workbench", "short": "Build the Bot Bay", "desc": "Choose the Build tab."})
	card.price = {"cubes": 180}
	GameState.currencies["cubes"] = BigNum.zero()
	card.situation = "Sell a bale."
	panel.bind(card)
	hud._process(0.1)
	panel._process(0.1)
	assert_true(panel._why.is_visible_in_tree())
	assert_true(panel._hint_row.is_visible_in_tree())
	assert_ne(panel.chapter_text(), "")
	assert_true(hud._planet_label.is_visible_in_tree())
	assert_true(hud._relay_label.is_visible_in_tree())
	var read_time := panel._step_t
	Glim.set_found()
	_settle()
	assert_true(bar.is_busy("glim"))
	for speaker in ["glim", "wren", "toast"]:
		if speaker == "wren":
			bar.queue_line("Radio check.", "wren")
		elif speaker == "toast":
			bar.queue_toast("Ready.", "info")
		bar._process(0.3)
		assert_ne(bar.current_text(), "", speaker)
		hud._process(0.1)
		panel._process(3.0)
		assert_eq(panel._title.text, "Build the Bot Bay")
		assert_true(panel._chips.is_visible_in_tree())
		assert_false(panel._why.is_visible_in_tree())
		assert_true(panel._hint_row.is_visible_in_tree(), "the live direction stays through speech")
		assert_eq(panel._hint.text, "Sell a bale.")
		assert_eq(panel.chapter_text(), "")
		assert_eq(panel._step_t, read_time, "speech never uses up the briefing")
		assert_false(hud._district_card.is_visible_in_tree())
		assert_false(hud._field_label.is_visible_in_tree())
		assert_false(hud._field_value.is_visible_in_tree())
		assert_false(hud._field_bar.is_visible_in_tree())
		assert_false(hud._planet_label.is_visible_in_tree())
		assert_false(hud._relay_label.is_visible_in_tree())
		bar.clear()
	hud._process(0.1)
	panel._process(0.1)
	assert_true(panel._why.is_visible_in_tree())
	assert_true(panel._hint_row.is_visible_in_tree())
	assert_eq(panel._title.text, "Build the Bay at the workbench")
	assert_true(hud._field_label.is_visible_in_tree())
	assert_true(hud._planet_label.is_visible_in_tree())
	assert_true(hud._relay_label.is_visible_in_tree())
	hud.goals.expanded = false
	panel._process(0.1)
	await get_tree().process_frame
	await get_tree().process_frame
	hud._process(0.1)
	assert_true(hud._field_bar.is_visible_in_tree())
	assert_false(hud._planet_label.is_visible_in_tree())
	assert_false(hud._relay_label.is_visible_in_tree())
	hud.goals.custom_minimum_size.y = HUD.TASK_H_WITH_LOCATION + 1.0
	hud._process(0.1)
	assert_false(hud._district_card.is_visible_in_tree(), "long directions get the space")
	hud.goals.expanded = true
	hud._process(0.1)
	assert_true(hud._district_card.is_visible_in_tree(), "the location stays accessible")


func test_short_card_restores_the_current_action_and_saves_the_explanation() -> void:
	var goals := GoalsPanel.new()
	add_child_autofree(goals)
	goals.visible = true
	card.chain[0].merge({"id": "tower", "text": "Build the signal tower", "desc": "Choose the Build tab."}, true)
	var panel := goals.objective
	panel.bind(card)
	card.situation = "Empty your chest."
	panel._process(0.1)
	assert_true(panel._hint_row.is_visible_in_tree())
	assert_false(panel._why.is_visible_in_tree(), "one instruction at a time")
	bar.queue_line("Radio check.", "wren")
	bar.queue_line("Still here.", "wren")
	card.situation = "Sell a bale."
	panel._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(panel._hint_row.is_visible_in_tree(), "retain the action during radio")
	bar._process(1.0)
	bar._process(10.0)
	bar._process(1.0)
	assert_true(bar.has_continuation())
	panel._process(0.1)
	assert_true(panel._hint_row.is_visible_in_tree(), "keep the action between pages")
	bar.clear()
	panel._process(0.1)
	assert_eq(panel._hint.text, card.situation, "the old action has expired")
	assert_true(panel._hint_row.is_visible_in_tree())
	panel.set_substep("Water the seed E", [-1.0, ""], "drop", "E")
	panel._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(panel._key_chip.is_visible_in_tree())
	assert_false(panel._hint_row.is_visible_in_tree())
	panel.set_substep("")
	card.situation = ""
	panel._process(0.1)
	assert_false(panel._hint_row.is_visible_in_tree())
	assert_true(panel._why.is_visible_in_tree())
	assert_eq(panel._why.text, "Choose the Build tab.")


func test_continue_after_an_interrupted_repair_never_leaves_juno_on_the_pod() -> void:
	Glim.set_found(false)
	GameState.flags["glim_repaired"] = true
	GameState.flags.erase("glim_repair_pending")
	world.modal = true
	director._tick_repair()
	assert_false(Glim.is_found())
	assert_true(GameState.flags.get("glim_repair_pending", false))
	world.modal = false
	director._tick_repair()
	assert_true(Glim.is_found())
	assert_false(GameState.flags.has("glim_repair_pending"))
	_settle()
	assert_true(bar.is_busy("glim"))


func test_guide_obeys_subtitles_pacing_and_the_active_unloading_detour() -> void:
	Glim.set_found()
	card.detour = [Vector3(20, 4, 1)]
	card.situation_to = "depot"
	Settings.subtitles_enabled = false
	_settle()
	assert_true(_spoken.is_empty())
	Settings.subtitles_enabled = true
	for i: int in Subtitles.PACE_MAX:
		bar._starts.append(0.0)
	_settle()
	assert_true(_spoken.is_empty())
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	_settle()
	assert_string_contains(bar.current_text(), "scale")
	assert_eq(card.guide_target(), card.detour[0])
	card.detour.clear()
	assert_eq(card.guide_target(), card.target.pos)
	GameState.stats["objective_test"] = 1
	assert_null(card.guide_target(), "a completed task cannot relight while the card catches up")
	GameState.stats["objective_test"] = 0
	world.launching = true
	assert_null(card.guide_target())
	bar.clear()
	director._guide_tick(14.0)
	_settle()
	assert_eq(_spoken.size(), 1, "quiet during launch")


func test_scanner_lesson_waits_through_a_hand_press() -> void:
	Glim.set_found()
	GameState.flags["glim_guide"] = {"hello": true}
	card.target = {"to": "hex"}
	GameState.upgrades["baler"] = 1
	var pilot := world.patch
	pilot._scoop_busy = 0.2
	_settle()
	assert_true(_spoken.is_empty())
	pilot._scoop_busy = 0.0
	pilot.compartment.pending = 0.2
	_settle()
	assert_true(_spoken.is_empty())
	pilot.compartment.pending = 0.0
	pilot.compartment.fill = pilot.capacity()
	_settle()
	assert_true(_spoken.is_empty())
	pilot.compartment.fill = 0.0
	pilot._cubing = 0.2
	_settle()
	assert_true(_spoken.is_empty())
	assert_false(GameState.flags.glim_guide.has("scan"))
	pilot._cubing = 0.0
	director._guide_tick(0.36)
	assert_eq(_spoken.size(), 1)
	assert_true(GameState.flags.glim_guide.has("scan"))


func _second_scoopie_offer() -> void:
	Glim.set_found()
	Research.grant("salvage_logic")
	_yard_crew().units.pop_back()
	GameState.flags["bench_tier"] = 2
	GameState.flags["glim_guide"] = {"hello": true, "scan": true, "hex3": true}
	GameState.upgrades["baler"] = 1
	GameState.stats.hexes_cleaned = 2
	GameState.currencies = {"cubes": world.fleet.build_cost("scoopie"), "parts": world.fleet.build_parts("scoopie")}
	card.chain = [{"id": "hex3", "type": "stat", "key": "hexes_cleaned", "target": 3}]
	card.target = {"to": "hex"}


func test_second_scoopie_waits_for_free_hands_and_a_quiet_press_then_clears_on_hire() -> void:
	_second_scoopie_offer()
	var pilot := world.patch
	pilot.carried.append(autofree(JunkCube.new()))
	_settle()
	pilot.carried.clear()
	pilot.compartment.fill = pilot.capacity()
	_settle()
	pilot.compartment.fill = 0.0
	pilot._cubing = 0.2
	_settle()
	assert_true(_spoken.is_empty())
	assert_false(GameState.flags.glim_guide.has("hex3/scoopie"))
	pilot._cubing = 0.0
	_settle()
	assert_eq(_spoken, [tr("You can build a second Scoopie at the Bot Bay now.")])
	assert_eq(bar._cur.get("guide"), "hex3/scoopie")
	assert_eq(card.step_target(card.current()).to, "hex")
	assert_eq(card.value_of(card.current()), 2.0)
	world.fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": 17})
	EventBus.robot_built.emit("Crewmate")
	assert_ne(bar._cur.get("guide"), "hex3/scoopie")
	assert_false(card.current().has("_scoopie_offer"))


func test_second_scoopie_requires_live_funds_and_leaves_the_lamp_lesson_after_continue() -> void:
	_second_scoopie_offer()
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var det: PartDetector = autofree(PartDetector.new())
	world.patch.detector = det
	det.field = HexField.new()
	det.field.part_found.append(0)
	det.target = 0
	det.strength = 0.8
	var guide := director.guide
	for key: String in ["cubes", "parts"]:
		var price: BigNum = GameState.currencies[key]
		GameState.currencies[key] = BigNum.from_float(price.to_float() - 1.0)
		assert_eq(guide.next_cue(card).id, "signal", key)
		GameState.currencies[key] = price
	assert_eq(guide.next_cue(card).id, "hex3/scoopie")
	_settle()
	assert_true(GameState.flags.glim_guide.has("hex3/scoopie"))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_true(card.current().has("_scoopie_offer"), "the card keeps the affordable choice")
	assert_eq(guide.next_cue(card).id, "signal", "the invitation does not block the next lesson")
	GameState.stats.hexes_cleaned = 3
	assert_true(guide.next_cue(card).is_empty(), "no suggestion on the completed cleanup step")


func test_scan_hint_survives_a_first_hex_finished_before_the_repair() -> void:
	Glim.set_found()
	GameState.flags["glim_guide"] = {"hello": true}
	card.target = {"to": "hex"}
	assert_eq(director.guide.next_cue(card).id, "scan")
	GameState.stats["glim_scans"] = 1
	card.price = {"parts": 90000}
	var parts := director.guide.next_cue(card)
	assert_eq(parts.id, "parts")
	assert_string_contains(parts.text, "new hexes", "no signal or metal is available")
	card.metal = true
	assert_string_contains(director.guide.next_cue(card).text, "metal")
	card.price = {}
	assert_eq(director.guide.next_cue(card).id, "bench2")


func test_first_hex_leaves_the_lamp_lesson_for_a_quiet_patch_after_celebrating() -> void:
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var det: PartDetector = autofree(PartDetector.new())
	world.patch.detector = det
	det.field = HexField.new()
	det.field.part_found.append(0)
	det.target = 0
	det.strength = 0.8
	card.target = {"to": "hex"}
	card.chain[0]["id"] = "hex"
	GameState.flags["glim_guide"] = {"hello": true, "scan": true}
	assert_true(card.part_signal_available(), "the buried part is still live")
	assert_false(card._radio_signal_due())
	assert_ne(director.guide.next_cue(card).get("id"), "signal")
	card.chain[0]["id"] = "hex3"
	for busy in ["_cubing", "_scoop_busy", "pending"]:
		var target: Object = world.patch.compartment if busy == "pending" else world.patch
		target.set(busy, 0.2)
		assert_false(card._radio_signal_due())
		assert_ne(director.guide.next_cue(card).get("id"), "signal")
		target.set(busy, 0.0)
	assert_false(GameState.flags.has("signal_explained"))
	assert_eq(director.guide.next_cue(card).get("id"), "signal")
	assert_true(card._radio_signal_due())


func test_first_signal_is_visible_and_still_present_when_the_speaker_gets_a_turn() -> void:
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var det: PartDetector = autofree(PartDetector.new())
	world.patch.detector = det
	det.field = HexField.new()
	det.field.part_found.append(0)
	det.target = 0
	det.strength = 0.49
	card._explain_signal()
	assert_eq(world.wren.queued(), 0)
	det.strength = 0.7
	card._explain_signal()
	assert_eq(world.wren.queued(), 1)
	det.field.part_found[0] = 1
	world.wren._process(0.1)
	assert_eq(world.wren.queued(), 0, "a stale introduction is discarded")
	assert_false(GameState.flags.has("signal_explained"))
	Glim.set_found()
	GameState.flags["glim_repaired"] = true
	det.field.part_found[0] = 0
	card.target = {"to": "hex"}
	card._explain_signal()
	assert_eq(world.wren.queued(), 0, "Juno now handles detector directions")
	_settle()
	assert_string_contains(bar.current_text(), "flashes")
	assert_false(bar.current_text().contains("beeps"), "only the lamp speeds up")
	assert_true(GameState.flags.get("signal_explained", false))
	card.price = {"parts": 90000}
	assert_string_contains(director.guide.next_cue(card).text, "collect the part")
	det.field.part_found[0] = 1
	assert_false(director.guide.next_cue(card).text.contains("collect the part"))


func test_first_bot_bay_card_moves_from_prerequisite_to_earnings_to_the_build_tab() -> void:
	var ob: Objectives = autofree(Objectives.new())
	ob.world = world
	ob.revealed = true
	var steps: Array = Economy.read_json(Objectives.PATH)["objectives"]
	ob.chain = steps.filter(func(d: Dictionary) -> bool: return d.id == "bench2")
	GameState.flags["bench_tier"] = 1
	GameState.stats["hexes_cleaned"] = 0
	GameState.currencies["cubes"] = BigNum.zero()
	GameState.currencies["parts"] = BigNum.zero()
	var lock := ob.current()
	assert_string_contains(lock.desc, "hex")
	assert_eq(ob.progress(), [-1.0, ""], "no misleading price bar while locked")
	assert_eq(director.guide.next_cue(ob).text, lock.desc)
	var panel := ObjectiveCard.new()
	add_child_autofree(panel)
	bar.queue_line("Radio check.", "wren")
	panel.bind(ob)
	panel._process(0.1)
	assert_eq(panel._title.text, lock.desc)
	assert_eq(panel._pic.kind, "hex")
	assert_false(panel._why.visible)
	assert_false(panel._chips.visible)
	GameState.stats["hexes_cleaned"] = 1
	panel._process(0.1)
	assert_eq(panel._title.text, "Build the Bot Bay")
	assert_eq(panel._pic.kind, "gear")
	assert_true(panel._chips.visible)
	bar.clear()
	var saving := ob.current()
	assert_true(ObjectiveCard.why_stays(ob, saving))
	assert_string_contains(saving.desc, "new hexes")
	assert_string_contains(saving.desc, "bales")
	assert_eq(ob.step_target(saving).to, "hex")
	assert_eq(director.guide.next_cue(ob).text, saving.desc)
	var bill := BenchTiers.next_cost()
	GameState.currencies["parts"] = BigNum.from_float(bill.parts)
	assert_string_contains(ob.current().desc, "scale")
	GameState.currencies["cubes"] = BigNum.from_float(bill.cubes)
	GameState.currencies["parts"] = BigNum.zero()
	assert_string_contains(ob.current().desc, "new hexes")
	GameState.currencies["parts"] = BigNum.from_float(bill.parts)
	assert_string_contains(ob.current().desc, "Build tab")
	assert_eq(ob.step_target(ob.current()).to, "bench")
	assert_eq(ob.bench_row(), ["build", "bot_bay"])


func test_the_workshop_has_a_reason_while_saving_and_a_destination_when_ready() -> void:
	var steps: Array = Economy.read_json(Objectives.PATH)["objectives"]
	card.chain = steps.filter(func(d: Dictionary) -> bool: return d.id == "base2")
	var workshop: Dictionary = Economy.read_json("res://data/hub.json")["levels"][1]
	card.price = workshop.cost
	GameState.currencies["parts"] = BigNum.zero()
	var saving := director.guide.next_cue(card)
	assert_string_contains(saving.text, workshop.name)
	assert_string_contains(saving.text, "Parts")
	assert_string_contains(saving.text, "bales")
	assert_false(saving.text.contains("collect the part"))
	for key: String in card.price:
		GameState.currencies[key] = BigNum.from_float(card.price[key])
	var ready := director.guide.next_cue(card)
	assert_ne(saving.id, ready.id, "the paid-up instruction is not suppressed by the earlier cue")
	assert_string_contains(ready.text, workshop.name)
	assert_string_contains(ready.text, "workbench")


func test_live_radio_holds_both_speakers_and_rechecks_the_goal_after_close() -> void:
	Glim.set_found()
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var picker := TunesPicker.new()
	picker.world = world
	world.add_child(picker)
	world.wren.line_started.connect(bar.show_line)
	bar.queue_line("Radio", "wren")
	picker.is_open = true
	bar._on_modal(true)
	assert_false(get_tree().paused)
	assert_false(bar.visible, "even the line in progress waits for the radio menu")
	bar._process(8.0)
	assert_eq(bar._beeps_left, 1)
	world.wren.speak("Next", 0, true)
	world.wren._process(8.0)
	assert_eq(world.wren.queued(), 1)
	bar.clear()
	world.wren._process(8.0)
	assert_eq(world.wren.queued(), 1, "no new radio line even with a free slot")
	world.wren._queue.clear()
	_settle()
	assert_true(_spoken.is_empty(), "Juno waits while the game keeps moving")
	card.step = 1
	picker.is_open = false
	bar._check_under_screen(false)
	_settle()
	assert_true(bar.visible)
	assert_string_contains(bar.current_text(), "first helper")
	picker.is_open = true
	bar._on_modal(true)
	bar._process(8.0)
	assert_false(bar.visible)
	assert_eq(bar._beeps_left, 1, "no Juno chirp over the menu")


func test_radio_retains_the_coil_story_and_hands_off_the_walking_directions() -> void:
	Glim.set_found()
	GameState.flags["glim_repaired"] = true
	var cfg: Dictionary = Economy.read_json(Objectives.PATH)
	card.chain = cfg["objectives"]
	for i: int in card.chain.size():
		if card.chain[i].id == "hex":
			card.step = i
			card._narrate()
			assert_eq(world.wren.queued(), 0)
		if card.chain[i].id == "hub_fly_2":
			card.step = i
			card._narrate()
			assert_eq(world.wren.queued(), 1)
			assert_string_contains(world.wren._queue[0].text, "lift coil")
			assert_false(world.wren._queue[0].text.contains("crew"), "no promise of work from an empty yard")
			var line: String = director.guide.next_cue(card).text
			assert_string_contains(line, "Garden Row")
			assert_string_contains(line, "This way")
			return
	fail_test("missing Garden Row walk")


func _yard_crew() -> SphereCrew:
	world.fleet = autofree(LocalFleet.new())
	var crew: SphereCrew = autofree(SphereCrew.new())
	world.fleet.crew = crew
	crew.hub_cell = 17
	crew.units.append({"type": "scoopie", "role": "clean", "hub": 17, "log": {"cells": 0.0}})
	crew.units.append({"type": "haulbug", "role": "haul", "hub": 17})
	return crew


func test_the_wend_jobs_leave_wrens_windpump_reveal_for_the_walk() -> void:
	Glim.set_found()
	GameState.flags["glim_repaired"] = true
	var story: Array = Economy.read_json(Objectives.PATH)["objectives"]
	card.chain = story.filter(func(d: Dictionary) -> bool: return d.id == "hub_fly_2")
	var previous := Bellford.inst
	var town: Bellford = autofree(Bellford.new())
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.bridge = autofree(BellfordBridge.new())
	town.west_cells = PackedInt32Array([1])
	town.east_cells = PackedInt32Array([2])
	Bellford.inst = town
	for job: String in ["wend_approach", "wend_repair", "wend_east"]:
		town.shares.west = 0.0 if job == "wend_approach" else town.bank_goal()
		GameState.flags[Bellford.FLAG_FIXED] = job == "wend_east"
		assert_eq(card.current().id, job)
		# Narration runs before the card refresh picks up a changed river job.
		card._narrate()
		card._river_id = job
		card._narrate()
		assert_eq(world.wren.queued(), 0, "Juno already handles the bank jobs")
		assert_false("hub_fly_2" in GameState.flags.get("wren_steps", []), job)
		assert_true(job in GameState.flags.get("wren_steps", []), job)
		if job != "wend_east":
			var task := card.current()
			var cue := director.guide.task_cue(task, {"to": "hex" if job == "wend_approach" else "place"}, card)
			assert_ne(cue.text, Objectives.texts(task)[1], "leave the instructions on the card")
			assert_string_contains(cue.text, "rocket parts on both banks" if job == "wend_approach" else "crew can cross")
	GameState.flags[Bellford.FLAG_BANKS] = true
	assert_eq(card.current().id, "hub_fly_2")
	_yard_crew()
	card._river_id = ""
	card._narrate()
	card._narrate()
	assert_eq(world.wren.queued(), 1)
	assert_false("hub_fly_2" in GameState.flags.wren_steps)
	world.wren._queue.clear()  # Continue drops the runtime queue.
	card._narrate()
	_settle()
	assert_true(_spoken.is_empty(), "Juno waits for WREN")
	world.wren.line_started.connect(world.wren._gate)
	world.wren.line_out.connect(func(line: String, _stage: int) -> void: bar.queue_line(line, "wren"))
	world.wren._process(0.1)
	assert_string_contains(bar.current_text(), "a spare lift coil")
	assert_string_contains(bar.current_text(), "crew can keep working")
	assert_eq(GameState.flags.wren_steps.count("hub_fly_2"), 1)
	_settle()
	assert_true(_spoken.is_empty(), "directions wait until the line ends")
	bar.clear()
	card._narrate()
	director._guide_tick(12.0)
	_settle()
	assert_eq(world.wren.queued(), 0, "no second reveal on the walk")
	assert_eq(_spoken.size(), 1)
	if not _spoken.is_empty():
		assert_string_contains(_spoken[0], "This way to Garden Row")
		assert_false(_spoken[0].contains("crew"))
	Bellford.inst = previous


class CoastWalk extends GuideCard:
	var left := 1700.0

	func walk_left_m(_def: Dictionary) -> float:
		return left


func test_garden_walk_halfway_reports_only_the_work_done_back_home(work: String = use_parameters(["sale", "clean", "other", "shore"])) -> void:
	var crew := _yard_crew()
	world.wren.lines = Economy.read_json("res://data/wren_lines.json")
	var walk: CoastWalk = autofree(CoastWalk.new())
	walk.world = world
	var job := {"id": "hub_fly_2", "type": "stat", "key": "hubs_seen", "target": 1, "walk_to": 2}
	GameState.flags["walk_from_m"] = 1700.0
	crew.cash(20.0, 17)
	walk._walk_beats(job)
	assert_eq(world.wren.queued(), 0)
	crew.cash(25.0, 18)  # another town is not the home yard
	if work == "sale":
		crew.cash(3.0, 17)
	elif work == "clean":
		crew._cell_done(crew.units[0])
	walk.left = 180.0 if work == "shore" else 840.0
	walk._walk_beats(job)
	walk.left = 1200.0
	walk._walk_beats(job)
	walk.left = 800.0
	walk._walk_beats(job)
	assert_eq(world.wren.queued(), 1, "backtracking cannot repeat the check-in")
	var expected := {"sale": "sold a load", "clean": "turning the yard green", "other": "still hear you", "shore": "sea"}
	assert_string_contains(world.wren._queue[0].text, expected[work])


func test_garden_walk_without_juno_still_names_the_destination_once() -> void:
	_yard_crew()
	GameState.flags.erase("glim_repaired")
	var story: Array = Economy.read_json(Objectives.PATH)["objectives"]
	card.chain = story.filter(func(d: Dictionary) -> bool: return d.id == "hub_fly_2")
	card._narrate()
	assert_eq(world.wren.queued(), 2)
	assert_string_contains(world.wren._queue[0].text, "crew can keep working")
	assert_string_contains(world.wren._queue[1].text, "Walk to Garden Row")
	world.wren._process(0.1)
	world.wren._process(10.0)
	card._narrate()
	assert_eq(world.wren.queued(), 0)
	assert_eq(GameState.flags.wren_steps.count("hub_fly_2"), 1)


func test_the_automatic_boost_lesson_waits_for_the_lane_but_the_controls_are_available_in_town() -> void:
	var walk: CoastWalk = autofree(CoastWalk.new())
	walk.world = world
	walk.revealed = true
	var story: Array = Economy.read_json(Objectives.PATH)["objectives"]
	walk.chain = story.filter(func(d: Dictionary) -> bool: return d.id == "hub_fly_2")
	world.objectives = walk
	world.patch = RadioListener.new()
	world.patch.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(world.patch)
	world.patch.sphere_motor = SphereMotor.new()
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	world.orbit.globe = autofree(OrbitPlanet.new())
	var terrain := SphereTerrain.new(SphereGrid.for_freq(8, GlobeSpec.HEX_M))
	world.orbit.globe.terrain = terrain
	terrain.service_road(Vector3.UP, Vector3.RIGHT, 6.0, 1.0)
	world.patch.position = Vector3.UP * terrain.R
	GameState.flags["walk_from_m"] = walk.left
	Glim.set_found()
	var guide := director.guide
	_settle()
	assert_true(_spoken.is_empty(), "still between the buildings")
	assert_string_contains(guide.task_cue(walk.current(), {}, walk).text, "boost")
	walk.left -= 110.0
	assert_string_contains(guide.next_cue(walk).text, "boost", "side streets also get the lesson")
	walk.left += 110.0
	world.patch.position = terrain.service_mid * terrain.R
	_settle()
	assert_eq(_spoken.size(), 1)
	assert_true(GameState.flags["glim_guide"].has("hub_fly_2"))


func test_garden_walk_teaches_the_bound_boost_once_and_does_not_repeat_wrens_crew_line() -> void:
	var old_pad := Settings.last_input_pad
	var original := InputMap.action_get_events("boost")
	var walk: CoastWalk = autofree(CoastWalk.new())
	walk.world = world
	walk.revealed = true
	var story: Array = Economy.read_json(Objectives.PATH)["objectives"]
	walk.chain = story.filter(func(d: Dictionary) -> bool: return d.id == "hub_fly_2")
	world.objectives = walk
	world.patch.sphere_motor = SphereMotor.new()
	Glim.set_found()
	var guide := director.guide
	var d := walk.current()
	Settings.last_input_pad = false
	assert_string_contains(guide.next_cue(walk).text, "Hold [%s] to boost" % Settings.glyph("boost"))
	var usual := "This way to Garden Row. I'll stay close."
	assert_eq(guide._walk_line(walk, d, "Garden Row", true), usual, "touch has no boost button")
	Settings.last_input_pad = true
	var click := Settings.binding("boost", true) as InputEventJoypadButton
	assert_true(click != null and click.button_index == JOY_BUTTON_LEFT_STICK)
	assert_string_contains(guide._walk_line(walk, d, "Garden Row", true), "Click and hold [%s]" % Settings.glyph("boost"))
	InputMap.action_erase_events("boost")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_RIGHT_SHOULDER
	InputMap.action_add_event("boost", button)
	assert_string_contains(guide.next_cue(walk).text, "Hold [%s] to boost" % Settings.glyph("boost"))
	Settings.last_input_pad = false
	assert_eq(guide.next_cue(walk).text, usual, "never show a controller binding for the keyboard")
	InputMap.action_erase_events("boost")
	for event: InputEvent in original:
		InputMap.action_add_event("boost", event)
	Settings.last_input_pad = old_pad
	world.patch.sphere_motor.boost_t = 1.0
	assert_eq(guide.next_cue(walk).text, usual, "Lumi is already boosting")
	world.patch.sphere_motor.boost_t = 0.0
	walk.left = 180.0
	assert_eq(guide.next_cue(walk).text, usual, "the approach to the Windpump is too late")
	walk.left = 1700.0
	_settle()
	assert_eq(_spoken.size(), 1)
	assert_true(GameState.flags["glim_guide"].has("hub_fly_2"))
	bar.clear()
	director.guide = GlimDirector.GuideVoice.new()
	_settle()
	assert_eq(_spoken.size(), 1, "a Continue keeps the old walking cue key")


func test_juno_recognizes_the_crew_and_the_coil_then_rides_inside_only_on_first_flight() -> void:
	var story: Dictionary = {}
	for task: Dictionary in Economy.read_json(Objectives.PATH).objectives:
		story[task.id] = task
	var guide := director.guide
	assert_string_contains(guide.task_cue(story.hex3, {}, card).text, "three hexes")
	assert_string_contains(guide.task_cue(story.hex10, {}, card).text, "crew")
	assert_false(guide.task_cue(story.shuttle, {}, card).text.contains("found"))
	var pad := card.plan_site(2)
	HubPlan.state(pad)["woken"] = true
	GameState.flags["rocket_piece_repair"] = true
	assert_string_contains(guide._automatic_task(story.shuttle, {}, card).text, "found the coil")
	GameState.flags["wren_steps"] = ["shuttle"]
	assert_true(guide._automatic_task(story.shuttle, {}, card).is_empty())
	assert_string_contains(guide.task_cue(story.shuttle, {}, card).text, "found the coil")
	assert_false(guide.task_cue(story.hub_fly_3, {}, card).text.contains("inside"))
	YardBuilds.mark_built("shuttle")
	GameState.orbit["rocket_site"] = pad
	bar._starts.assign([0.0, 3.0])
	bar._clock = 8.0
	assert_true(guide._automatic_task(story.hub_fly_3, {}, card).is_empty(), "keep a place for the descent warning")
	bar._clock = Subtitles.PACE_WINDOW_S + 1.0
	assert_string_contains(guide._automatic_task(story.hub_fly_3, {}, card).text, "inside")
	var first := guide.task_cue(story.hub_fly_3, {}, card)
	assert_string_contains(first.text, "Gantry Works")
	assert_string_contains(first.text, "inside")
	GameState.orbit["hubs_flown"] = [0]
	var again := guide.task_cue(story.hub_fly_3, {}, card)
	assert_string_contains(again.text, "Gantry Works")
	assert_false(again.text.contains("inside"), "a detour home was already his first ride")
	assert_eq(again.id, first.id, "changing the route must not replay a spoken cue")


func test_paid_robot_cards_never_repeat_the_purchase_instruction() -> void:
	world.fleet = autofree(LocalFleet.new())
	card.chain = [{"id": "robot", "type": "robot", "key": "any", "target": 1}]
	var orders := {BotBay.HOME: {"type": "scoopie", "left": 54.0}}
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = orders
	assert_true(card.current().has("_assembly"))
	assert_eq(director.guide.next_cue(card), {})
	orders[BotBay.HOME].left = 0.0
	assert_eq(card.current().text, "Release Scoopie")
	assert_eq(director.guide.next_cue(card), {})

	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites: OrbitSites = autofree(OrbitSites.new())
	world.orbit.sites = sites
	sites.so = world.orbit
	var town: GuideTown = autofree(GuideTown.new())
	sites.purpose = town
	town.task = {"do": "robot", "need": 1}
	for number: int in [2, 3]:
		town.site = card.plan_site(number)
		card.chain = [{"id": "hub_wake_%d" % number, "type": "stat", "key": "hubs_woken", "target": number - 1}]
		orders[str(town.site)] = {"type": "scoopie", "left": 54.0}
		assert_true(card.current().has("_assembly"))
		assert_eq(director.guide.next_cue(card), {})
		orders[str(town.site)].left = 0.0
		assert_eq(card.current().text, "Release Scoopie")
		for expanded in [false, true]:
			assert_eq(card.progress(expanded), [-1.0, ""], "no inherited town count")
		assert_eq(director.guide.next_cue(card), {})


func test_juno_distinguishes_the_windpump_a_diversion_and_an_ordinary_visit() -> void:
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites: OrbitSites = autofree(OrbitSites.new())
	world.orbit.sites = sites
	sites.so = world.orbit
	var town: GuideTown = autofree(GuideTown.new())
	sites.purpose = town
	town.site = card.plan_site(2)
	var guide := director.guide
	var garden := {"id": "hub_wake_2"}
	var first := guide.town_cue(card, garden)
	assert_string_contains(first.text, "Windpump")
	assert_false(first.text.contains("×"), "the first clear comes before the trade route")
	var cleaning := town.task
	town.task = {"do": "wake"}
	var wake := guide.town_cue(card, garden)
	assert_ne(wake.id, first.id)
	assert_string_contains(wake.text, "Windpump")
	assert_string_contains(wake.text, "3.5×")
	town.task = cleaning
	town.site = card.plan_site(3)
	var task := {"id": "hub_wake_3"}
	assert_false(guide.town_cue(card, task).text.contains("repair crew"))
	GameState.flags["rocket_frame_bent"] = true
	assert_string_contains(guide.town_cue(card, task).text, "still with you")
	town.task["need"] = 4
	assert_false(guide.town_cue(card, task).text.contains("still with you"))
	town.task = {"do": "wake"}
	assert_string_contains(guide.town_cue(card, task).text, "plates")
	GameState.flags.erase("rocket_frame_bent")
	assert_false(guide.town_cue(card, task).text.contains("plates"))


func test_juno_matches_the_rocket_part_and_crew_to_the_current_town() -> void:
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites: OrbitSites = autofree(OrbitSites.new())
	world.orbit.sites = sites
	sites.so = world.orbit
	var town: GuideTown = autofree(GuideTown.new())
	sites.purpose = town
	town.task["need"] = 4
	var guide := director.guide
	var heard := {}
	for n: int in [3, 4, 5, 6]:
		town.site = card.plan_site(n)
		var flight := {"id": "hub_fly_%d" % n, "key": "hubs_seen"}
		var launch := guide.task_cue(flight, {}, card)
		assert_string_contains(launch.text, HubPlan.hub_name("verdance", town.site))
		if n > 3:
			assert_string_contains(launch.text, ["star chart", "fuel cell", "thrusters"][n - 4])
		var cue := guide.town_cue(card, {"id": "hub_wake_%d" % n})
		assert_string_contains(cue.text, ["crane", "mast", "wheel", "thrusters"][n - 3])
		assert_false(heard.has(cue.id))
		heard[cue.id] = true
	PlanetCfg.current = "ochre"
	var other := guide.task_cue({"id": "hub_fly_5", "key": "hubs_seen"}, {}, card)
	assert_string_contains(other.text, "Mirror Field")
	assert_false(other.text.contains("Big Wheel"))
	town.planet = "ochre"
	town.site = card.plan_site(5)
	var local := guide.town_cue(card, {"id": "hub_wake_5"})
	assert_string_contains(local.text, "Sun Mirrors")
	assert_false(local.text.contains("crew"), "a new yard on Ochre may not have a Bot Bay")


func test_garden_chest_tip_reserves_the_windpump_and_reuses_the_saved_crew_cue() -> void:
	Glim.set_found()
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites: OrbitSites = autofree(OrbitSites.new())
	world.orbit.sites = sites
	sites.so = world.orbit
	var town: GuideTown = autofree(GuideTown.new())
	sites.purpose = town
	town.site = card.plan_site(2)
	town.task = {"do": "clean", "have": 1, "need": 4}
	var task := {"id": "hub_wake_2", "key": "hubs_woken", "target": 1}
	card.chain = [task]
	var guide := director.guide
	GameState.upgrades["compartment_size"] = 1
	var wake := HubPlan.wake_cost("verdance")
	var need := float(wake["cubes"]) + Economy.upgrade_cost("compartment_size").to_float()
	GameState.currencies["parts"] = BigNum.from_float(wake["parts"])
	GameState.currencies["cubes"] = BigNum.from_float(need)
	var original := guide.town_cue(card, task)
	assert_false(original.text.contains("Chest Size"), "the local workbench has not been built")
	FarYard.mark_built(town.site, "bench")
	GameState.currencies["cubes"] = BigNum.from_float(need - 1)
	assert_eq(guide.town_cue(card, task), original, "do not spend the Windpump budget")
	GameState.currencies["cubes"] = BigNum.from_float(need)
	var suggestion := guide.town_cue(card, task)
	assert_string_contains(suggestion.text, "Chest Size")
	assert_eq(suggestion.id, original.id)
	assert_eq(card.current().id, "hub_wake_2")
	assert_eq(HubPlan.wake_cost("verdance"), wake)
	GameState.upgrades["compartment_size"] = 2
	assert_eq(guide.town_cue(card, task), original, "already bought")
	GameState.upgrades["compartment_size"] = 1
	GameState.flags["glim_guide"] = {"hub_wake_2/9/clean/4": true}
	_settle()
	assert_true(_spoken.is_empty(), "a save that heard the old crew line hears nothing more")


func test_fleet_tip_keeps_the_repair_and_wake_funded_and_uses_one_crew_line() -> void:
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	world.orbit.sites = autofree(OrbitSites.new())
	world.orbit.sites.so = world.orbit
	var town: GuideTown = autofree(GuideTown.new())
	world.orbit.sites.purpose = town
	town.site = card.plan_site(3)
	town.task = {"do": "clean", "have": 1, "need": 4}
	var task := {"id": "hub_wake_3", "key": "hubs_woken", "target": 2}
	var guide := director.guide
	var normal := guide.town_cue(card, task)
	FarYard.mark_built(town.site, "bot_bay")
	world.outposts = autofree(Outposts.new())
	world.outposts.cfg = Outposts.load_cfg()
	world.outposts.hub_index = town.site
	var repair := world.outposts.repair_cost()
	var wake := HubPlan.wake_cost("verdance")
	var needed := float(wake.cubes) + float(repair.cubes) + Economy.upgrade_cost("bot_scoopie_scoop_rate").to_float()
	GameState.currencies["cubes"] = BigNum.from_float(needed)
	GameState.currencies["parts"] = BigNum.from_float(float(wake.parts) + float(repair.parts))
	world.fleet = autofree(LocalFleet.new())
	var crew: SphereCrew = autofree(SphereCrew.new())
	world.fleet.crew = crew
	crew.units.append({"type": "scoopie", "hub": 8, "role": "clean"})
	crew.units.append({"type": "scoopie", "hub": 17, "role": "clean"})
	crew.units.append({"type": "haulbug", "hub": 8, "role": "haul"})
	assert_eq(guide.town_cue(card, task), normal, "a distant hauler cannot run this yard")
	crew.units.append({"type": "haulbug", "hub": 17, "role": "haul"})
	GameState.currencies["cubes"] = BigNum.from_float(needed - 1)
	assert_true(guide.town_cue(card, task).is_empty(), "wait for crew sales during cleanup")
	town.task["have"] = 3
	assert_eq(guide.town_cue(card, task), normal, "keep enough for the outpost and crane")
	GameState.currencies["cubes"] = BigNum.from_float(needed)
	var tip := guide.town_cue(card, task)
	assert_string_contains(tip.text, "Pick-up speed")
	assert_eq(tip.id, normal.id, "a save that heard the crew line cannot hear a second one")
	GameState.flags["glim_guide"] = {tip.get("topic", ""): true}
	assert_eq(guide.town_cue(card, task), normal, "do not repeat an ignored tip at the next town")
	GameState.upgrades["bot_scoopie_scoop_rate"] = 1
	town.site = card.plan_site(4)
	FarYard.mark_built(town.site, "bot_bay")
	task = {"id": "hub_wake_4", "key": "hubs_woken", "target": 3}
	var model := world.fleet.tier_requirements("scoopie")
	var parts: float = float(wake.parts) + model.parts.to_float()
	GameState.currencies["cubes"] = BigNum.from_float(float(wake.cubes) + model.cost.to_float())
	GameState.currencies["parts"] = BigNum.from_float(parts - 1)
	assert_string_contains(guide.town_cue(card, task).text, "mast", "buying the model would spend the last Part")
	GameState.currencies["parts"] = BigNum.from_float(parts)
	assert_string_contains(guide.town_cue(card, task).text, Economy.tier_name(1))
	assert_eq(HubPlan.wake_cost("verdance"), wake)
	GameState.flags["tier_scoopie"] = 1
	assert_string_contains(guide.town_cue(card, task).text, "mast", "no repeated model purchase")


class PileCrew extends SphereCrew:
	func can_haul(hub: int, cell: int) -> bool:
		return hub == cell


func _saving_at_signal_heights() -> PileCrew:
	Glim.set_found()
	GameState.flags["glim_guide"] = {"earn": true}
	GameState.currencies["cubes"] = BigNum.from_float(30000)
	GameState.currencies["parts"] = BigNum.from_float(1500)
	card.chain = [{"id": "base_4", "key": "solar"}, {"id": "rocket_tier_3", "key": "halo"}, {"id": "base_5", "key": "wind"}]
	card.price = {"cubes": 60000, "parts": 140}
	card.target = {"to": "hex", "row": ["patch", "hub_level"]}
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites: OrbitSites = autofree(OrbitSites.new())
	world.orbit.sites = sites
	sites.so = world.orbit
	sites.purpose = autofree(GuideTown.new())
	sites.sm = autofree(SiteManager.new())
	var here := card.plan_site(4)
	sites.purpose.site = here
	sites.sm.sites.resize(here + 1)
	sites.sm.sites[here] = {"cell": 17}
	HubPlan.state(here)["woken"] = true
	FarYard.mark_built(here, "bot_bay")
	Research.grant("haul_rig")
	world.fleet = autofree(LocalFleet.new())
	var crew: PileCrew = autofree(PileCrew.new())
	world.fleet.crew = crew
	crew.units.append({"type": "scoopie", "role": "clean", "hub": 17})
	crew.short_haul[17] = true  # a one-second-old summary may include bales just claimed
	for i: int in CrewTalk.PILE_NO_HAULER:
		crew.bales.append({"cell": 17, "claimed": ""})
	return crew


func test_selling_advice_follows_the_driver_at_this_base() -> void:
	var crew := _saving_at_signal_heights()
	var guide := director.guide
	crew.short_haul.clear()
	assert_string_contains(guide.next_cue(card).text, "at the scale")
	crew.units.append({"type": "haulbug", "role": "haul", "hub": 21})
	assert_string_contains(guide.next_cue(card).text, "at the scale")
	crew.units.back().hub = 17
	assert_string_contains(guide.next_cue(card).text, "Haul Bug sells")
	PlanetCfg.current = "ochre"
	assert_string_contains(guide.next_cue(card).text, "Haul Bug sells them for glass")
	crew.units.back().hub = 21
	assert_string_contains(guide.next_cue(card).text, "at the scale for glass")


func test_midgame_hire_needs_a_real_local_backlog_and_matches_the_bay() -> void:
	var crew := _saving_at_signal_heights()
	var guide := director.guide
	crew.bales[0].claimed = "already assigned"
	crew.bales.append({"cell": 8})
	assert_eq(guide.next_cue(card).id, "earn", "ignore distant and claimed bales")
	crew.bales[0].claimed = ""
	assert_string_contains(guide.next_cue(card).text, "Add a Haul Bug")
	crew.units.append({"type": "haulbug", "role": "haul", "hub": 17})
	assert_eq(guide.next_cue(card).id, "earn", "a small pile has a hauler")
	for i: int in CrewTalk.PILE_PER_HAULER:
		crew.bales.append({"cell": 17})
	assert_string_contains(guide.next_cue(card).text, "One more Haul Bug")
	assert_eq(BenchBots.opening_row(world.fleet, []), ["bots", "build_haulbug"])
	assert_eq(card.bench_row(), ["patch", "hub_level"], "the workbench still offers the solar upgrade")
	world.orbit.sites.purpose.site = -1
	assert_eq(guide.next_cue(card).id, "earn", "no local bay between towns")


func test_backlog_tip_protects_the_goal_and_runs_once_across_continue() -> void:
	_saving_at_signal_heights()
	var guide := director.guide
	var parts := float(card.price.parts) + world.fleet.build_parts("haulbug").to_float()
	GameState.currencies["parts"] = BigNum.from_float(parts - 1)
	assert_eq(guide.next_cue(card).id, "earn", "keep the solar panels funded")
	GameState.currencies["parts"] = BigNum.from_float(parts)
	GameState.currencies["cubes"] = BigNum.from_float(world.fleet.build_cost("haulbug").to_float() * 10.0 - 1.0)
	assert_eq(guide.next_cue(card).id, "earn", "a hire would take too much of our savings")
	GameState.currencies["cubes"] = BigNum.from_float(54000)
	assert_eq(guide.next_cue(card).id, "earn", "finish the last tenth")
	GameState.currencies["cubes"] = BigNum.from_float(30000)
	card.detour = [Vector3.ZERO]
	card.situation_to = "depot"
	assert_eq(guide.next_cue(card).id, "scale", "a delivery already in hand wins")
	card.detour = []
	_settle()
	assert_eq(_spoken.size(), 1)
	assert_true(GameState.flags.glim_guide.has("fleet/backlog"))
	assert_eq(world.fleet.count("haulbug"), 0)
	assert_true(bar.is_busy("glim"))
	world.fleet.hired_at.emit(17, "haul")
	assert_false(bar.is_busy("glim"), "the driver is already here")
	assert_eq(GameState.get_currency("cubes").to_float(), 30000.0)
	bar.clear()
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	director.guide = GlimDirector.GuideVoice.new()
	for next: int in [1, 2]:
		card.step = next
		_settle()
	assert_eq(_spoken.size(), 1, "no repeated hiring prompts on later cards")
	card.price = {}
	card.target = {"to": "bench", "row": ["patch", "hub_level"]}
	_settle()
	assert_eq(_spoken.size(), 2)
	assert_string_contains(_spoken.back(), "wind turbine")


func test_arrival_keeps_the_kit_plans_at_the_bay_without_announcing_them_again() -> void:
	PlanetCfg.current = "ochre"
	GameState.flags["arrival_crew_levels"] = {}
	Research.grant("salvage_logic")
	world.fleet = autofree(LocalFleet.new())
	world.fleet.crew = autofree(PileCrew.new())
	world.fleet.crew.units.append({"type": "haulbug", "hub": 8, "role": "haul"})
	world.wren = null
	var research: Research = autofree(Research.new())
	research.world = world
	watch_signals(EventBus)
	assert_has(Research.check_story(world), "haul_rig")
	Research.unlock_story("skimmer_rig")
	var active := Loader.active
	var destination := Loader.flight_destination
	Loader.active = true
	Loader.flight_destination = "Ochre"
	research._announce_story("haul_rig")
	research._announce_story("skimmer_rig")
	Loader.active = active
	Loader.flight_destination = destination
	assert_true(Research.has("haul_rig") and bool(GameState.flags.get("haul_rig", false)))
	assert_signal_not_emitted(EventBus, "toast")
	var available := []
	for row: Dictionary in BenchBots.rows(world.fleet, Callable()):
		if row.get("cat") == "build" and row.get("state") != "locked":
			available.append(row.id)
	assert_has(available, "build_haulbug")
	assert_has(available, "build_skimmer")
	research._announce_story("skimmer_rig")
	assert_signal_emit_count(EventBus, "toast", 1, "discovering a missing model still has a voice")
	GameState.flags.erase("arrival_crew_levels")
	research._announce_story("haul_rig")
	assert_signal_emit_count(EventBus, "toast", 2, "first-world plan announcements are unchanged")


func _yard_pile(site: int, planet := "ochre") -> GuideTown:
	PlanetCfg.current = planet
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites := OrbitSites.new()
	sites.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(sites)
	world.orbit.sites = sites
	sites.so = world.orbit
	var hp: GuideTown = autofree(GuideTown.new())
	sites.purpose = hp
	hp.planet = planet
	hp.site = site
	hp.task = {"do": "clean", "have": 1, "need": 6}
	var yard := FarYard.new()
	yard.name = "FarYard"
	sites.add_child(yard)
	var spot := Node3D.new()
	yard.add_child(spot)
	yard._e["%d:bot_bay" % site] = spot
	var crew: PileCrew = autofree(PileCrew.new())
	world.fleet = autofree(LocalFleet.new())
	world.fleet.crew = crew
	crew.world = world
	crew.surface = SphereSurface.new()
	crew.grid = SphereGrid.for_freq(8, 10.0)
	crew.units.append({"type": "haulbug", "hub": 8, "role": "haul"})
	crew.bale_view = autofree(SphereBales.new())
	crew.bale_view.crew = crew
	world._cubes_root = Node3D.new()
	world.add_child(world._cubes_root)
	world._cubes_root.global_position = crew.grid.center(17).normalized() * crew.surface.radius
	crew.focus = world._cubes_root
	Research.grant("haul_rig")
	return hp


func test_signal_driver_can_repay_the_hire_without_using_mast_parts() -> void:
	var town := _yard_pile(card.plan_site(4), "verdance")
	var sites := world.orbit.sites
	sites.sm = autofree(SiteManager.new())
	sites.sm.sites.resize(town.site + 1)
	sites.sm.sites[town.site] = {"cell": 17}
	town.task = {"do": "clean", "have": 1, "need": 4}
	FarYard.mark_built(town.site, "bot_bay")
	var yard := FarYard.of(world)
	var depot := Depot.new()
	depot.bare = true
	yard.add_child(depot)
	yard._depots[town.site] = depot
	var crew := world.fleet.crew
	crew.units.append({"type": "scoopie", "role": "clean", "hub": 17})
	var job := {"id": "hub_wake_4", "key": "hubs_woken", "target": 3}
	var guide := director.guide
	var price := world.fleet.build_cost("haulbug").to_float()
	var parts := float(HubPlan.wake_cost("verdance").parts) + world.fleet.build_parts("haulbug").to_float()
	GameState.currencies.cubes = BigNum.from_float(price)
	GameState.currencies.parts = BigNum.from_float(parts)
	for i: int in 2:
		var bale := JunkCube.new()
		bale.value = BigNum.from_float(price * 0.4 / depot.sell_factor())
		world._cubes_root.add_child(bale)
	crew.bales.append({"id": 1, "cell": 17, "claimed": "", "value": price * 0.1 / Hub.trade_mult()})
	assert_true(guide.town_cue(card, job).is_empty(), "the load would not repay a driver yet")
	crew.bales[0].value = price * 0.3 / Hub.trade_mult()
	crew.bales[0].claimed = "reserved"
	assert_true(guide.town_cue(card, job).is_empty(), "ignore claimed crew stock")
	crew.bales[0].claimed = ""
	crew.bales[0].cell = 8
	assert_true(guide.town_cue(card, job).is_empty(), "ignore unreachable bales")
	crew.bales[0].cell = 17
	var physical := JunkCube.new()
	crew.bale_view.add_child(physical)
	crew.bale_view._cubes[1] = physical
	physical.claimed = true
	assert_true(guide.town_cue(card, job).is_empty(), "the scale took the third bale before the ledger synced")
	physical.claimed = false
	GameState.currencies.parts = BigNum.from_float(parts - 1)
	assert_true(guide.town_cue(card, job).is_empty(), "the mast still needs all its Parts")
	GameState.currencies.parts = BigNum.from_float(parts)
	assert_string_contains(guide.town_cue(card, job).text, "Haul Bug")
	assert_eq(BenchBots.opening_row(world.fleet, []), ["bots", "build_haulbug"])
	crew.units[0].hub = 17
	assert_string_contains(guide.town_cue(card, job).text, "mast", "the local pair is complete")


func test_signal_driver_with_the_mast_funded_uses_one_cleanup_cue_across_continue() -> void:
	var crew := _saving_at_signal_heights()
	var town := world.orbit.sites.purpose as GuideTown
	HubPlan.state(town.site)["woken"] = false
	town.task = {"do": "clean", "have": 1, "need": 4}
	crew.bales.clear()
	card.chain = [{"id": "hub_wake_4", "key": "hubs_woken", "type": "stat", "target": 3, "text": "Restore rocket guidance"}]
	card.target = {"to": "hex", "row": []}
	card.price = {}
	var cash := float(HubPlan.wake_cost("verdance").cubes) + world.fleet.build_cost("haulbug").to_float()
	GameState.currencies.cubes = BigNum.from_float(cash - 1)
	_settle()
	assert_true(_spoken.is_empty(), "leave the cue available while the crew earns")
	GameState.currencies.cubes = BigNum.from_float(cash)
	card.detour = [Vector3.ZERO]
	card.situation_to = "depot"
	assert_eq(director.guide.next_cue(card).id, "scale", "a carried bale takes priority")
	card.detour = []
	_settle()
	assert_eq(_spoken.size(), 1)
	assert_string_contains(_spoken[0], "Haul Bug")
	assert_eq(card.current().id, "hub_wake_4")
	assert_eq(card.step_target(card.current()).to, "hex")
	assert_eq(world.fleet.crew_size("haul"), 0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cash, 0.001)
	bar.clear()
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	director.guide = GlimDirector.GuideVoice.new()
	_settle()
	assert_eq(_spoken.size(), 1, "keep the same cleanup cue through Continue")


func test_wheel_tip_needs_local_loose_bales_and_reserves_both_required_builds() -> void:
	var hp := _yard_pile(1)
	var crew := world.fleet.crew
	var task := {"id": "hub_wake_2"}
	var guide := director.guide
	var normal := guide.town_cue(card, task)
	GameState.flags["glim_guide"] = {normal.id: true}
	GameState.currencies["cubes"] = BigNum.from_float(1740)
	GameState.currencies["parts"] = BigNum.from_float(98)
	for i: int in 3:
		assert_eq(guide.town_cue(card, task), normal, "wait for three loose bales")
		var bale := JunkCube.new()
		world._cubes_root.add_child(bale)
	var last := world._cubes_root.get_child(2) as JunkCube
	last.claimed = true
	assert_eq(guide.town_cue(card, task), normal)
	last.claimed = false
	crew.units[0].hub = 17
	assert_eq(guide.town_cue(card, task), normal, "a local hauler already covers these")
	crew.units[0].hub = 8
	for key: String in ["cubes", "parts"]:
		var saved := GameState.get_currency(key)
		GameState.currencies[key] = BigNum.from_float(saved.to_float() - 1.0)
		assert_eq(guide.town_cue(card, task), normal, "keep the bench and wake funded")
		GameState.currencies[key] = saved
	var help := guide.town_cue(card, task)
	assert_eq(help.id, "wheel_haul")
	assert_string_contains(help.text, Currencies.cost_text({"cubes": 990, "parts": 68}))
	assert_eq(crew.units.size(), 1, "no hire without player action")
	GameState.flags.glim_guide["wheel_haul"] = true
	assert_eq(guide.town_cue(card, task), normal, "return to the already spoken cleanup cue")
	GameState.flags.glim_guide.erase("wheel_haul")
	hp.task.have = 5
	assert_eq(guide.town_cue(card, task), normal, "skip the suggestion on the last block")
	hp.task.have = 2
	FarYard.mark_built(1, "bot_bay")
	assert_eq(guide.town_cue(card, task), normal, "no obsolete build instructions")


func test_mirror_sales_help_fund_the_truck_without_spending_the_repair_parts() -> void:
	_yard_pile(4)
	var sites := world.orbit.sites
	sites.sm = autofree(SiteManager.new())
	sites.sm.planet_id = "ochre"
	for i: int in 8:
		sites.sm.sites.append({"cell": 17 if i == 4 else 8})
	GameState.orbit.merge({"rocket_owned": true, "rocket_site": 4}, true)
	for i: int in range(1, 5):
		HubPlan.state(i).merge({"seen": true, "woken": true}, true)
	GameState.flags["rocket_tier"] = 3
	GameState.upgrades["baler"] = 1
	var yard := FarYard.of(world)
	var depot := Depot.new()
	depot.bare = true
	yard.add_child(depot)
	yard._depots[4] = depot
	card.chain = [{"id": "ochre_power", "text": "Clean 10% of Ochre", "target": 1, "key": "survey"}]
	card.target = {"to": "hex"}
	card.target_hex = 13
	GameState.currencies["cubes"] = BigNum.from_float(4261)
	GameState.currencies["parts"] = BigNum.from_float(128)
	var guide := director.guide
	var hand := guide.next_cue(card)
	assert_string_contains(hand.text, "scale")
	assert_string_contains(hand.text, "Truck Stop OH-7")
	for i: int in 3:
		var bale := JunkCube.new()
		bale.value = BigNum.from_float(1000.0 / depot.sell_factor())
		world._cubes_root.add_child(bale)
	var help := guide.next_cue(card)
	assert_string_contains(help.text, Currencies.cost_text({"cubes": 990, "parts": 68}))
	assert_eq(help.id, hand.id, "one line for this site")
	assert_eq(card.target_hex, 13)
	GameState.currencies["parts"] = BigNum.from_float(127)
	assert_eq(guide.next_cue(card), hand, "the Truck Stop needs all 60 Parts")
	GameState.currencies["parts"] = BigNum.from_float(128)
	var last := world._cubes_root.get_child(2) as JunkCube
	last.set_meta("reserved", true)
	assert_eq(guide.next_cue(card), hand, "only sellable bales count")
	last.remove_meta("reserved")
	for c: JunkCube in world._cubes_root.get_children():
		c.value = BigNum.from_float(0.5)
	assert_eq(guide.next_cue(card), hand, "the pile would not cover a hire")
	world.fleet.crew.units[0].hub = 17
	assert_string_contains(guide.next_cue(card).text, "Haul Bug")
	GameState.currencies["cubes"] = BigNum.from_float(200150)
	var invitation := guide.next_cue(card)
	assert_string_contains(invitation.text, "Keep cleaning or fly to")
	assert_string_contains(invitation.text, card.flight_destination(card.chain[0]))
	assert_eq(card.target_hex, 13, "an optional flight leaves the cleanup marker in place")


func test_wind_pump_prices_help_fund_the_next_repair_without_replacing_the_marker() -> void:
	PlanetCfg.current = "ochre"
	GameState.flags["rocket_tier"] = 3
	GameState.orbit.merge({"rocket_owned": true, "rocket_site": 3}, true)
	for i: int in [1, 2, 3]:
		HubPlan.state(i).merge({"seen": true, "woken": true}, true)
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites := OrbitSites.new()
	sites.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(sites)
	world.orbit.sites = sites
	sites.so = world.orbit
	sites.sm = autofree(SiteManager.new())
	for i: int in 8:
		sites.sm.sites.append({})
	sites.purpose = autofree(GuideTown.new())
	sites.purpose.planet = "ochre"
	sites.purpose.site = 3
	var yard := FarYard.new()
	yard.name = "FarYard"
	sites.add_child(yard)
	var depot := Depot.new()
	depot.bare = true
	yard.add_child(depot)
	yard._depots[3] = depot
	world.fleet = autofree(LocalFleet.new())
	world.fleet.crew = autofree(SphereCrew.new())
	world.fleet.crew.units.append({"type": "haulbug", "hub": 8, "role": "haul"})
	card.chain = [{"id": "ochre_power", "text": "Clean 10% of Ochre", "target": 1, "key": "survey"}]
	card.target = {"to": "hex"}
	card.target_hex = 17
	var guide := GlimDirector.GuideVoice.new()
	var price := float(HubPlan.wake_cost("ochre").cubes) + float(FarYard.cost("ochre", "bench").cubes)
	GameState.currencies["cubes"] = BigNum.from_float(price - 1.0)
	var flight := guide.next_cue(card)
	assert_string_contains(flight.text, "earn", "the 4K gift is not a repair price")
	assert_string_contains(flight.text, Currencies.cost_text({"cubes": 4000}))
	GameState.upgrades["baler"] = 1
	var sale := guide.next_cue(card)
	assert_string_contains(sale.text, "scale")
	assert_string_contains(sale.text, "Mirror Field")
	assert_eq(sale.id, flight.id, "one cue even if the wallet changes")
	assert_eq(card.target_hex, 17)
	card.detour = [depot.global_position]
	card.situation_to = "depot"
	assert_eq(guide.next_cue(card).id, "scale", "a carried bale takes priority over both suggestions")
	card.detour = []
	card.situation_to = ""
	world.fleet.crew.units[0]["hub"] = 17
	assert_string_contains(guide.next_cue(card).text, "Haul Bug", "a local hauler can take the bales we press")
	world.fleet.crew.units[0]["hub"] = 8
	depot.hide()
	assert_eq(guide.next_cue(card), flight, "the local scale must be available")
	depot.show()
	depot.set_physics_process(false)
	assert_eq(guide.next_cue(card), flight)
	depot.set_physics_process(true)
	card.target_hex = -1
	assert_eq(guide.next_cue(card), flight, "no advice to scoop without a block")
	card.target_hex = 17
	GameState.currencies["cubes"] = BigNum.from_float(price)
	assert_eq(guide.next_cue(card), flight, "the pilot has enough for both the bench and the repair")


func test_ochre_has_its_own_crew_and_radio_without_replaying_verdance() -> void:
	PlanetCfg.current = "ochre"
	Glim.set_found()
	GameState.flags["glim_repaired"] = true
	world.wren.lines = Economy.read_json("res://data/wren_lines.json")
	for trigger: String in ["robot_built", "first_robot_hint", "globe", "wake"]:
		world.wren.say(trigger, 1.0, true)
	assert_eq(world.wren.queued(), 0)
	card.chain = PlanetSteps.objectives([], "ochre")
	var radio_lines := 0
	for i: int in card.chain.size():
		var d: Dictionary = card.chain[i]
		card.step = i
		assert_false(Objectives.step_why(d).contains("Tidewell"), "identify the next world only at the exit beat")
		if d.id == "ochre_depot":
			assert_string_contains(director.guide.task_cue(d, {}, card).text, "tracks")
			card._narrate()
			assert_eq(world.wren.queued(), 0, "WREN already has her landing line")
		if d.id in ["ochre_power", "ochre_exit"]:
			card._narrate()
			card._narrate()
			radio_lines += 1
			assert_eq(world.wren.queued(), radio_lines, "one story update per discovery")
			assert_eq(world.wren._queue.back().text, d.lines[0])
	assert_eq(radio_lines, 2)


func test_juno_waits_for_wrens_return_instructions_on_first_landing() -> void:
	var profile := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	PlanetCfg.current = "ochre"
	var landing := HomewardDirector.new()
	landing.name = "HomewardDirector"
	world.add_child(landing)
	landing.set_process(false)
	card.chain = PlanetSteps.objectives([], "ochre")
	assert_eq(card.current().id, "ochre_depot")
	assert_eq(director.guide.next_cue(card), {}, "the cabin has opened but the arrival scene has not played")
	Homeward.state().beats.append("ochre_arrive")
	assert_string_contains(director.guide.next_cue(card).text, "tracks")
	CradleMode.profile = profile


func test_first_ochre_scoop_explains_the_travelling_baler_and_local_sale() -> void:
	var profile := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	PlanetCfg.current = "ochre"
	Glim.set_found()
	card.chain = PlanetSteps.objectives([], "ochre")
	card.target = {"to": "hex"}
	var guide := director.guide
	GameState.upgrades["baler"] = 1
	assert_string_contains(guide.next_cue(card).text, "tracks", "no claim about gear bought here")
	GameState.upgrades.clear()
	CradleMode.profile["travel_upgrades"] = {"baler": 1}
	assert_string_contains(guide.next_cue(card).text, "tracks", "the press must actually work")
	CradleMode._keep_travel_upgrades(CradleMode.profile.travel_upgrades, GameState.upgrades)
	card.target = {"to": "bench", "row": ["patch", Pace.UP_LIFT]}
	assert_eq(guide.next_cue(card).text, card.depot_tip(), "the blocked lift takes priority")
	card.target = {"to": "hex"}
	card.detour = [Vector3.ONE]
	card.situation_to = "depot"
	assert_eq(guide.next_cue(card).id, "scale", "a carried bale gets the live sale instruction")
	card.detour.clear()
	var ochre := CradleMode.current_world()
	var mods: Array = ochre.modifiers
	ochre.modifiers = []
	assert_false(guide.next_cue(card).text.contains("%"), "no bonus when the local modifier is missing")
	ochre.modifiers = mods
	GameState.upgrades["compactor_pressure"] = 2
	_settle()
	assert_string_contains(bar.current_text(), "tools")
	assert_string_contains(bar.current_text(), "scale")
	assert_string_contains(bar.current_text(), "30%")  # local salvage, independent of the gear
	assert_string_contains(bar.current_text(), Currencies.local_unit("ochre"))
	assert_true(GameState.flags.get("glim_guide", {}).has("ochre_depot"), "uses the existing one-time welcome")
	CradleMode.profile = profile


func test_auto_captions_skip_titles_but_keep_extra_help_for_the_same_step() -> void:
	Glim.set_found()
	card.chain = [{"id": "work", "key": "guide_test", "text": "Work at the yard", "short": "Yard work", "desc": "Help the crew."}]
	var guide := director.guide
	assert_true(guide.next_cue(card).is_empty(), "no automatic reading of a title")
	assert_eq(guide.task_cue(card.current(), card.target, card).text, "Work at the yard")
	card.chain[0]["lines"] = ["Yard work"]
	_settle()
	assert_true(_spoken.is_empty(), "the short title is also visible")
	assert_false(GameState.flags.get("glim_guide", {}).has("work"), "silence cannot spend the cue")
	card.chain[0]["lines"] = ["Help the crew."]
	_settle()
	assert_eq(_spoken, ["Help the crew."])


func test_return_to_verdance_explains_the_optional_work_once_without_reading_the_meter() -> void:
	Glim.set_found()
	card.target = {"to": "hex"}
	card.chain = [{"id": "verdance_return_68", "type": "planet_pct", "target": 0.16,
		"text": "Clean Verdance to 16%", "_goal": 0, "desc": "Reward: 20000 cubes"}]
	_settle()
	assert_eq(_spoken, ["Clear marked hexes with your crews. Fly on whenever you like."])
	assert_eq(ObjectiveCard.title_of(card.current()), "Clean 16% of base areas")
	bar.clear()
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	director.guide = GlimDirector.GuideVoice.new()
	card.chain[0].id = "verdance_return_80"
	card.chain[0].text = "Clean Verdance to 69%"
	_settle()
	assert_eq(_spoken.size(), 1, "the next return needs no second explanation")


func test_juno_explains_the_drill_limit_once_on_a_fully_surveyed_return() -> void:
	var profile := CradleMode.profile
	var persist := CradleMode.persist
	var hud := Homeward.hud_override
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	Homeward.state().drive = 5
	Glim.set_found()
	card.target = {"to": "hex"}
	card.chain = [{"id": "home_restore", "type": "planet_pct", "target": 0.35,
		"text": "Clean Verdance to 35%", "_drill_option": StoryArc.tool_goal("deep_drill")}]
	_settle()
	assert_true(GameState.flags.glim_guide.has("home_restore/drill"))
	assert_eq(_spoken.size(), 1)

	Homeward.hud_override = 1.0
	Homeward.store_current(1.0)
	assert_eq(Homeward.clean_share(0), 0.68)
	card._home_route = Objectives._return_trip()
	assert_eq(card.current().text, StoryArc.tool_goal("deep_drill"))
	card.target = {}
	assert_true(director.guide.next_cue(card).is_empty(), "wait for the rocket marker")
	card.target = {"to": "place", "pos": Vector3(8, 3, 12)}
	var line := tr(str(Homeward.tech_def("deep_drill").desc))
	for visit: int in 2:
		bar.clear()
		bar._clock += Subtitles.PACE_WINDOW_S + 1.0
		GameState.flags["glim_guide"] = JSON.parse_string(JSON.stringify(GameState.flags.glim_guide))
		director.guide = GlimDirector.GuideVoice.new()
		_settle()
		assert_eq(_spoken.size(), 2, "Continue %d" % visit)
		assert_eq(_spoken.back(), line)
	assert_true(GameState.flags.glim_guide.has("home_restore/drill_limit"))
	Homeward.state().pct.verdance = 0.82
	assert_true(director.guide.next_cue(card).is_empty(), "preserve legacy restoration above 68%")
	Homeward.state().pct.verdance = 0.68
	CradleMode.profile.current = 1
	Homeward.store_current(0.25)
	CradleMode.profile.current = 0
	assert_true(Homeward.has_tech("deep_drill"))
	assert_true(director.guide.next_cue(card).is_empty(), "the old marker cannot repeat a solved problem")
	assert_eq(Objectives._return_trip().text, StoryArc.tool_goal("tide_pump"))
	Homeward.hud_override = hud
	CradleMode.profile = profile
	CradleMode.persist = persist


func test_last_street_is_a_single_juno_line_while_the_tool_card_stays() -> void:
	var profile := CradleMode.profile
	var persist := CradleMode.persist
	var hud := Homeward.hud_override
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	Homeward.state().drive = 5
	Glim.set_found()
	for town: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(town.site))["woken"] = true
	Homeward.hud_override = 8583.0 / 8584.0
	Homeward.store_current(Homeward.hud_override)
	card._home_route = Objectives._return_trip()
	_settle()
	assert_true(GameState.flags.glim_guide.has("home_restore/drill_limit"))
	assert_false(GameState.flags.glim_guide.has("home_restore/streets"))
	assert_eq(_spoken.size(), 1)
	Homeward.hud_override = 1.0
	Homeward.store_current(1.0)
	for visit: int in 2:
		bar.clear()
		bar._clock += Subtitles.PACE_WINDOW_S + 1.0
		GameState.flags["glim_guide"] = JSON.parse_string(JSON.stringify(GameState.flags.glim_guide))
		director.guide = GlimDirector.GuideVoice.new()
		_settle()
		assert_eq(_spoken.size(), 2, "one thank-you, including Continue %d" % visit)
		assert_eq(_spoken.back(), tr("I checked twice, Lumi. We cleared the streets in all ten towns!"))
		assert_eq(card.current().text, StoryArc.tool_goal("deep_drill"))
		assert_false(Homeward.restored(0))
	assert_true(GameState.flags.glim_guide.has("home_restore/streets"))
	# A crew can finish while Lumi is away. Keep the limit explanation
	# in the same line if this is the first time seeing the tool card.
	GameState.flags["glim_guide"] = {}
	var cue := director.guide.next_cue(card)
	assert_eq(cue.id, "home_restore/streets")
	assert_eq(cue.text, tr("All ten towns are clear, Lumi! Ochre's drill gets us past 68%."))
	Homeward.state().pct.verdance = 1.0
	assert_true(director.guide.next_cue(card).is_empty(), "leave the true finale to WREN")
	Homeward.hud_override = hud
	CradleMode.profile = profile
	CradleMode.persist = persist


func test_identical_launch_work_speaks_once_across_new_cards_and_continue() -> void:
	Glim.set_found()
	var funded := {"why": "Drive funded.", "cue": "funded"}
	card.chain = [
		{"id": "pct_17", "key": "launch_a", "_launch_work": funded},
		{"id": "pct_21", "key": "launch_b", "_launch_work": funded},
		{"id": "pct_25", "key": "launch_c", "_launch_work": funded},
	]
	_settle()
	assert_eq(_spoken.size(), 1)
	bar.clear()
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	director.guide = GlimDirector.GuideVoice.new()
	card.step = 1
	_settle()
	assert_eq(_spoken.size(), 1)
	card.step = 2
	_settle()
	assert_eq(_spoken.size(), 1)
	card.chain[2]["_launch_work"] = {"why": "Sell for the drive.", "cue": "fund_drive"}
	card.price = {"cubes": 999999}
	_settle()
	assert_eq(_spoken.size(), 2)
	assert_eq(_spoken.back(), "Sell for the drive.")
	card.price = {"parts": 9999}
	card.metal = true
	assert_string_contains(director.guide.next_cue(card).text, "scrap metal", "more sales cannot fix a Parts shortfall")


func test_drive_claim_flight_and_signal_take_priority_over_generic_salvage() -> void:
	Glim.set_found()
	card.chain = [{"id": "home_drive_5", "key": "drive_tier", "target": 5}]
	card.price = {"parts": 9999}
	card.metal = true
	card.chain[0]["_launch_work"] = {"cue": "claim", "why": "Claim the Parts."}
	assert_true(director.guide.next_cue(card).is_empty(), "the request already announced its reward")
	card.chain[0]["_launch_work"] = {"cue": "fund_trip", "why": "Next stop, Garden Row."}
	assert_eq(director.guide.next_cue(card).get("text"), "Next stop, Garden Row.")
	card.chain[0]["_launch_work"] = {"cue": "parts", "local_signal": true, "why": "Dig here."}
	assert_eq(director.guide.next_cue(card).get("text"), "Dig here.")


func test_optional_crew_and_tool_advice_never_spends_the_funded_rocket_cue() -> void:
	Glim.set_found()
	GameState.flags["glim_guide"] = {"earn": true}
	card.chain = [{"id": "home_drive_5", "key": "drive_tier", "target": 5}]
	card.price = {"cubes": 1200000}
	card.target = {"to": "hex", "row": []}
	for work: Dictionary in [{"bay": "build_haulbug", "why": "Haul Bug"},
			{"bench": "compartment_size", "why": "Chest Size"},
			{"bench": "multi_lock", "why": "Scoop Size"}]:
		card.chain[0]["_launch_work"] = work
		director.guide = GlimDirector.GuideVoice.new()  # even across Continue
		_settle()
		bar.clear()
		bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	assert_eq(_spoken, ["Haul Bug", "Chest Size"], "a single tool tip for the whole job")
	card.chain[0].erase("_launch_work")
	card.price = {}
	card.target = {"to": "place", "pos": Vector3(1, 3, 5)}
	director.guide = GlimDirector.GuideVoice.new()
	_settle()
	assert_eq(_spoken.size(), 3)
	assert_string_contains(_spoken.back(), "Other planets")


func _cd_finds() -> CdFinds:
	world.music = Node.new()
	world.add_child(world.music)
	var finds := CdFinds.new()
	finds.world = world
	world.music.add_child(finds)
	finds.set_process(false)
	return finds


func test_first_cd_waits_for_speech_then_shows_the_live_replay_controls() -> void:
	var finds := _cd_finds()
	var old_pad := Settings.last_input_pad
	Settings.last_input_pad = false
	bar.queue_line("Still speaking.", "wren")
	finds._show_card(Tunes.first_cd_text("sunbaked"))
	assert_false(CdFinds.reading_first_card(world))
	assert_true(bar.is_busy("wren"))
	assert_string_contains(finds.first_card_text, Settings.glyph("open_radio"))
	Settings.last_input_pad = true
	world.wren.speak("Next line.")
	bar.clear()
	finds._reveal_card()
	assert_true(CdFinds.reading_first_card(world))
	assert_string_contains(finds.first_card_text, "Sunbaked")
	assert_true(finds.first_card_text.ends_with("\nPause > Radio"))
	world.wren._process(0.3)
	assert_eq(world.wren.queued(), 1)
	finds.get_node("FirstCdCard").free()
	world.wren._process(0.3)
	assert_eq(world.wren.queued(), 0)
	Glim.set_found()
	assert_true(Tunes.first_cd_text("sunbaked").ends_with("\nPause > Juno"))
	Settings.last_input_pad = old_pad


func test_the_first_cd_card_holds_new_speech_then_juno_reads_the_current_task() -> void:
	var finds := _cd_finds()
	finds._show_card(Tunes.first_cd_text("sunbaked"))
	assert_true(CdFinds.reading_first_card(world))
	assert_false(Glim.is_found())
	world.wren.speak("Before the robot", 1, false, func() -> bool: return card.step == 0)
	world.wren._process(0.3)
	assert_eq(world.wren.queued(), 1, "finding a CD is enough to read the controls, even before Juno")
	Glim.set_found()
	card.step = 1
	world.wren._process(0.3)
	assert_eq(world.wren.queued(), 0, "an expired cue stays silent")
	_settle()
	assert_true(_spoken.is_empty())
	finds.get_node("FirstCdCard").free()
	_settle()
	assert_eq(_spoken.size(), 1)
	assert_string_contains(_spoken.back(), "first helper")


func test_a_fast_bridge_repair_retires_only_the_finished_bank_instruction() -> void:
	Glim.set_found()
	card.waypoint = autofree(Waypoint.new())
	card.chain = [
		{"id": "wend_repair", "type": "river", "bank": "repair", "text": "Repair", "desc": "Use the controls.", "lines": ["Fix the bridge for our crew."]},
		{"id": "wend_east", "type": "river", "bank": "east", "text": "Clean the east bank", "have": 0, "need": 9},
	]
	card._refresh()
	_settle()
	assert_eq(_spoken.size(), 1)
	assert_true(bar.is_busy("glim"))
	bar.queue_line("On the radio.", "wren")
	card.step = 1
	card._refresh()
	assert_false(bar.is_busy("glim"), "the bridge is already open")
	assert_true(bar.is_busy("wren"), "a new transmission keeps its place")
	bar.clear()
	director.guide = GlimDirector.GuideVoice.new()
	_settle()
	assert_eq(_spoken.size(), 2)
	assert_string_contains(_spoken.back(), "east bank", "Continue picks up the current side")
	director.guide = GlimDirector.GuideVoice.new()
	bar.clear()
	_settle()
	assert_eq(_spoken.size(), 2, "no second announcement after Continue")


func test_last_crew_clear_drops_the_spare_driver_hint_before_the_walk() -> void:
	card.waypoint = autofree(Waypoint.new())
	card.chain = [{"id": "wend_west", "type": "river", "bank": "west", "have": 31, "need": 32},
		{"id": "hub_fly_2", "type": "stat", "key": "hubs_seen", "target": 2}]
	card._refresh()
	bar.queue_line("One more Haul Bug would help.", "glim", "wend_west/haul")
	bar.queue_line("The Windpump has a spare lift coil.", "wren")
	assert_true(bar.is_busy("glim"))
	card.step = 1
	card._refresh()
	assert_false(bar.is_busy("glim"))
	assert_true(bar.is_busy("wren"))


func test_west_bank_offers_the_entire_lift_upgrade_only_while_still_at_the_bench() -> void:
	var previous := Bellford.inst
	var town: Bellford = autofree(Bellford.new())
	Bellford.inst = town
	town.geo = BellfordRiver.frame(Vector3.UP, 2000.0)
	world.patch = RadioListener.new()
	world.patch.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(world.patch)
	world.patch.position = Vector3.UP * 2000.0
	var ob: Objectives = autofree(Objectives.new())
	ob.world = world
	ob.revealed = true
	ob.chain = [{"id": "wend_approach", "type": "river", "bank": "west", "text": "Clean", "desc": "Near home."}]
	world.by_bench = true
	for level: int in [0, 1]:
		GameState.upgrades[Pace.UP_LIFT] = level
		var price := Economy.cost_for_n(Pace.UP_LIFT, 2 - level).to_float()
		GameState.currencies["cubes"] = BigNum.from_float(price - 1.0)
		assert_eq(ob.bench_row(), [])
		var usual := director.guide.next_cue(ob)
		assert_eq(usual.text, "Near home.")
		GameState.currencies["cubes"] = BigNum.from_float(price)
		var offer := director.guide.next_cue(ob)
		assert_string_contains(offer.text, "Lift Strength II")
		assert_eq(offer.id, usual.id, "one cue across both choices and Continue")
		assert_eq(ob.bench_row(), ["patch", Pace.UP_LIFT])
		assert_eq(ob.step_target(ob.current()).to, "hex", "keep the marker on the west bank")
		assert_eq(GameState.level_of(Pace.UP_LIFT), level)
		assert_eq(GameState.get_currency("cubes").to_float(), price)
		world.by_bench = false
		assert_eq(ob.bench_row(), [])
		assert_eq(director.guide.next_cue(ob), usual, "no detour once Lumi has left")
		world.by_bench = true
	GameState.upgrades[Pace.UP_LIFT] = 2
	assert_eq(ob.bench_row(), [])
	assert_eq(director.guide.next_cue(ob).text, "Near home.")
	world.objectives = ob
	var menu := ListDetail.new()
	menu.modules = true
	menu.world = world
	menu.categories = [["lumi", "Lumi"]]
	menu.provider = func() -> Array:
		return [BenchLists._upgrade_item(Pace.UP_LIFT, "lumi"), BenchLists._upgrade_item(Pace.UP_SCOOP_SIZE, "lumi")]
	world.add_child(menu)
	assert_true(menu.select_id(Pace.UP_LIFT))
	var full_cost: float = Economy.cost_for_n(Pace.UP_SCOOP_SIZE, 2).to_float()
	GameState.currencies["cubes"] = BigNum.from_float(full_cost)
	GameState.currencies["parts"] = BigNum.from_float(town.cost().parts - 1)
	assert_eq(ob.bench_row(), [], "keep the bridge first")
	GameState.currencies["parts"] = BigNum.from_float(town.cost().parts)
	for purchased: int in [0, 1]:
		GameState.upgrades[Pace.UP_SCOOP_SIZE] = purchased
		var bill := Economy.cost_for_n(Pace.UP_SCOOP_SIZE, 2 - purchased).to_float()
		GameState.currencies["cubes"] = BigNum.from_float(bill - 1)
		assert_eq(ob.bench_row(), [], "never offer an unaffordable tier")
		menu.refresh()
		assert_false(menu._d_req.visible, "protect the repair and the full tool bill")
		GameState.currencies["cubes"] = BigNum.from_float(bill)
		assert_eq(ob.bench_row(), ["patch", Pace.UP_SCOOP_SIZE])
		var tip := director.guide.next_cue(ob)
		assert_string_contains(tip.text, "three pieces")
		menu.refresh()
		assert_eq(menu._sel, Pace.UP_LIFT, "buying Lift never moves the selection")
		assert_eq(menu._d_req.text, tip.text)
		assert_true(menu._d_req.visible)
		assert_false(menu._d_btn.visible)
		assert_false(menu._d_cost.visible)
		assert_eq(GameState.level_of(Pace.UP_SCOOP_SIZE), purchased)
		assert_eq(tip.id, "wend_approach", "one line for the whole approach")
		assert_eq(ob.step_target(ob.current()).to, "hex")
		world.by_bench = false
		assert_eq(ob.bench_row(), [])
		world.by_bench = true
	GameState.upgrades[Pace.UP_SCOOP_SIZE] = 2
	assert_eq(ob.bench_row(), [])
	menu.refresh()
	assert_false(menu._d_req.visible)
	world.objectives = card
	GameState.upgrades[Pace.UP_LIFT] = 1
	ob.chain = [{"id": "wend_repair", "type": "river", "bank": "repair"}]
	GameState.currencies["parts"] = BigNum.from_float(25.0)
	assert_eq(ob.bench_row(), [])
	assert_eq(ob.step_target(ob.current()).to, "place", "the bridge controls take priority")
	Bellford.inst = previous
	await wait_process_frames(2)  # Let replaced workbench controls exit.


func test_river_progress_fills_one_segment_without_crediting_the_block_early() -> void:
	var previous := Bellford.inst
	var town: Bellford = autofree(Bellford.new())
	Bellford.inst = town
	town.east_cells = PackedInt32Array([0, 1])
	town.west_cells = PackedInt32Array([2])
	var f := HexField.new()
	world.field = f
	f.hex_axial.resize(3)
	f.hex_hub.resize(3)
	f.hex_clean.resize(3)
	f.hex_total = PackedFloat32Array([100, 100, 100])
	f.hex_left = PackedFloat32Array([52.5, 100, 10])
	f.clean_threshold = 0.95
	var task := {"id": "wend_east", "type": "river", "bank": "east", "have": 2, "need": 9}
	card.target_hex = 0
	var shown := card.progress(false, task)
	assert_almost_eq(float(shown[0]), 2.5 / 9.0, 0.00001)
	assert_eq(shown[1], "2 / 9")
	card.target_hex = 2
	assert_eq(card.progress(false, task)[0], 2.0 / 9.0, "other bank excluded")
	world.patch = RadioListener.new()
	world.patch.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(world.patch)
	world.patch._focus_hex = 0
	assert_eq(card.progress(false, task), shown, "working beside the marker still counts")
	f.hex_left[0] = 0.0
	f.hex_clean[0] = 1
	task.have = 3
	assert_eq(card.progress(false, task), [3.0 / 9.0, "3 / 9"], "no double count after the clear")
	card.target_hex = 1
	f.hex_total[1] = 0.0
	assert_eq(card.progress(false, task)[0], 3.0 / 9.0, "no credit for an empty field")
	Bellford.inst = previous


func test_east_bank_direction_gives_way_to_the_cleanup_when_already_across() -> void:
	var step := {"id": "wend_east", "type": "river", "bank": "east", "text": "Clean the east bank"}
	var across := director.guide.task_cue(step, {"to": "place"}, card)
	var local := director.guide.task_cue(step, {"to": "hex"}, card)
	assert_string_contains(across.text, "east bank")
	assert_string_contains(local.text, "rocket parts")
	assert_string_contains(local.text, "east bank")
	assert_eq(across.id, local.id, "no new announcement when the same objective changes marker")


func test_wren_hears_one_real_yard_sale_between_east_bank_clears() -> void:
	var previous := Bellford.inst
	var town: Bellford = autofree(Bellford.new())
	Bellford.inst = town
	town.geo = {"c0": Vector3.UP, "e": Vector3.RIGHT, "s": Vector3.BACK, "R": 2000.0,
		"T": Vector2.DOWN, "N": Vector2.RIGHT, "D": 205.0, "A": 0.0, "L": 500.0, "hw": 15.0}
	GameState.flags[Bellford.FLAG_FIXED] = true
	card.chain = [{"id": "wend_east", "type": "river", "bank": "east", "have": 1, "need": 9}]
	world.patch = RadioListener.new()
	world.patch.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(world.patch)
	var east := BellfordRiver.to_dir(town.geo, BellfordRiver.east_core(town.geo))
	world.patch.position = east
	world.fleet = autofree(SphereFleet.new())
	var crew: SphereCrew = autofree(SphereCrew.new())
	crew.hub_cell = 17
	world.fleet.crew = crew
	var w := world.wren
	w._ready()
	var heard: Array[String] = []
	w.line_out.connect(func(line: String, _stage: int) -> void: heard.append(line))
	crew.hub_bale_cashed.emit(17, 1.0)
	card.chain[0]["have"] = 2
	crew.hub_bale_cashed.emit(19, 2.0)
	crew.hub_bale_cashed.emit(17, 0.0)
	w._process(0.1)
	assert_true(heard.is_empty(), "no arrival, other yard or empty sale")
	world.modal = true
	crew.hub_bale_cashed.emit(17, 1.0)
	w._process(13.0)
	world.modal = false
	w._process(0.1)
	assert_true(heard.is_empty(), "a stale receipt expires")
	crew.hub_bale_cashed.emit(17, 2.0)
	world.patch.position = Vector3.UP
	w._process(0.2)
	world.patch.position = east
	w._process(0.2)
	assert_true(heard.is_empty(), "going home cancels a pending observation")
	bar.queue_line("Cross the bridge.", "glim")
	crew.hub_bale_cashed.emit(17, 3.0)
	w._process(0.2)
	assert_true(heard.is_empty())
	assert_eq(w.queued(), 0, "this optional memory never jumps the radio queue")
	bar.clear()
	w._process(0.2)
	assert_eq(heard.size(), 1)
	assert_string_contains(heard.front(), "your crew")
	assert_string_contains(heard.front(), "yard scale")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	crew.hub_bale_cashed.emit(17, 3.0)
	w._process(20.0)
	assert_eq(heard.size(), 1, "a later sale cannot replay it")
	Bellford.inst = previous


class FirstFleet extends SphereFleet:
	var hired := false

	func crew_size(role: String) -> int:
		return 1 if role == "clean" or (role == "haul" and hired) else 0


func _place_first_crew_bale(real_player := false) -> JunkCube:
	Glim.set_found()
	GameState.flags["glim_guide"] = {"hello": true, "scan": true}
	GameState.flags["signal_explained"] = true
	var p: Patch = Patch.new() if real_player else RadioListener.new()
	p.world = world
	p.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(p)
	world.patch = p
	var fleet: FirstFleet = autofree(FirstFleet.new())
	world.fleet = fleet
	card.chain = [{"id": "hex3", "text": "Clean 3 hexes", "type": "stat", "key": "hexes_cleaned", "target": 3}]
	card.target = {"to": "hex"}
	var bales := SphereBales.new()
	world.add_child(bales)
	var bale := JunkCube.new()
	bales.add_child(bale)
	bale.position.z = -1.0
	return bale


func test_the_first_cleanup_accounts_for_lumi_leaving_the_bay() -> void:
	var bale := _place_first_crew_bale()
	bale.position.z = -12.0
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	var cleaner := Node3D.new()
	world.add_child(cleaner)
	world.fleet.crew = autofree(SphereCrew.new())
	world.fleet.crew.units.append({"bot": cleaner, "role": "clean", "mode": "hello"})
	cleaner.position.z = -3.0
	var guide := director.guide
	assert_string_contains(guide.next_cue(card).text, "Look at it go")
	cleaner.position.z = 4.0
	assert_string_contains(guide.next_cue(card).text, "Scoopie's work counts", "the wave finished out of view")
	card.chain[0].id = "hex10"
	assert_string_contains(guide.next_cue(card).text, "count the crew", "no bale to fetch here")
	bale.position.z = -1.0
	bale.claimed = true
	assert_string_contains(guide.next_cue(card).text, "count the crew", "the scale already owns it")


func test_junos_one_delivery_leads_to_a_real_sale_after_nine_manual_sales(own: bool = use_parameters([false, true])) -> void:
	var bale := _place_first_crew_bale(true)
	bale.value = BigNum.from_float(12.0)
	world._cubes_root = Node3D.new()
	world._cubes_root.name = "Cubes"
	world.add_child(world._cubes_root)
	if own:
		bale.reparent(world._cubes_root)
		for i: int in 12:
			var other := JunkCube.new()
			world._cubes_root.add_child(other)
			other.position.x = 5.0 + i
	var p := world.patch
	var input := FeelProbe.FeelInput.new()
	p.input = input
	world.depot = Depot.new()
	world.depot.patch = p
	world.add_child(world.depot)
	world.depot.position.x = -8.0
	var ob: Objectives = autofree(Objectives.new())
	ob.world = world
	ob.chain = card.chain
	ob.revealed = true
	world.objectives = ob
	GameState.stats["hexes_cleaned"] = 1
	GameState.stats["cubes_cashed"] = 9
	GameState.currencies["cubes"] = BigNum.from_float(111.0)
	_settle()
	assert_eq(bar._cur.get("guide"), "crew_bale")
	assert_eq(p.pickup_target(), bale)
	input.interact = true
	p._handle_interact()
	assert_true(bale in p.carried)
	ob.situation = ob.situation_hint()
	assert_eq(ob.situation_to, "depot")
	assert_eq(ob.guide_target(), world.depot.global_position)
	assert_eq(ob.current().id, "hex3", "the cleanup goal stays on the card")
	assert_true(director.guide.next_cue(ob).is_empty(), "no second spoken delivery lesson")
	p.position = world.depot.position
	world.depot._feed_player(Vector3.ZERO)
	assert_true(p.carried.is_empty())
	assert_eq(float(GameState.stats.cubes_cashed), 10.0)
	assert_eq(world.depot.cashed, 1)
	assert_ne(bar._cur.get("guide"), "crew_bale", "the completed lesson cannot keep asking for a pickup")
	ob.situation = ob.situation_hint()
	assert_eq(ob.situation_target(), [])
	assert_eq(ob.step_target(ob.current()).to, "hex")
	# The next load does not start a series of diversions.
	var next := JunkCube.new()
	world._cubes_root.add_child(next)
	p.pick_up(next)
	ob.situation = ob.situation_hint()
	assert_ne(ob.situation_to, "depot")


func test_continue_keeps_only_the_accepted_bale_on_the_route(drop: bool = use_parameters([false, true])) -> void:
	var bale := _place_first_crew_bale(true)
	bale.value = BigNum.from_float(12.0)
	world._cubes_root = Node3D.new()
	world._cubes_root.name = "Cubes"
	world.add_child(world._cubes_root)
	world.depot = Depot.new()
	world.add_child(world.depot)
	world.depot.position.x = -8.0
	var ob: Objectives = autofree(Objectives.new())
	ob.world = world
	ob.chain = card.chain
	ob.revealed = true
	world.objectives = ob
	GameState.stats["hexes_cleaned"] = 1
	GameState.stats["cubes_cashed"] = 9
	GameState.currencies["cubes"] = BigNum.from_float(111.0)
	_settle()
	assert_eq(ob.offered_bale, bale)
	var pilot := world.patch
	pilot.pick_up(bale)
	var other := JunkCube.create(BigNum.from_float(7.0), {})
	world.add_cube(other)
	pilot.pick_up(other)
	var cargo: Dictionary = JSON.parse_string(JSON.stringify(pilot.to_dict()))
	# Recreate the stack and the mission as on Continue, before another guide tick.
	pilot.free()
	pilot = Patch.new()
	pilot.world = world
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(pilot)
	world.patch = pilot
	world.depot.patch = pilot
	ob = autofree(Objectives.new())
	ob.world = world
	ob.chain = card.chain
	ob.revealed = true
	world.objectives = ob
	pilot.restore_cargo(cargo)
	assert_eq(pilot.carried.size(), 2)
	assert_eq(ob.offered_bale, pilot.carried[0])
	assert_false(pilot.carried[0].has_meta("crew_delivery"))
	assert_eq(float(GameState.stats.cubes_cashed), 9.0, "restoring never sells")
	pilot.position = world.depot.position
	world.depot._feed_player(Vector3.ZERO)
	assert_eq(pilot.carried.size(), 1)
	ob.situation = ob.situation_hint()
	assert_eq(ob.guide_target(), world.depot.global_position, "selling the top bale leaves Juno's delivery active")
	assert_true(director.guide.next_cue(ob).is_empty(), "no repeated pickup line")
	if drop:
		pilot.place_top_cube()
	else:
		world.depot._feed_player(Vector3.ZERO)
	ob.situation = ob.situation_hint()
	assert_eq(ob.situation_target(), [])
	assert_eq(float(GameState.stats.cubes_cashed), 10.0 if drop else 11.0)
	assert_eq(world.depot.cashed, 1 if drop else 2)
	assert_false(pilot.to_dict().has("guided_bale"))
	assert_eq(ob.step_target(ob.current()).to, "hex")


func test_the_first_scoopie_explains_lumis_unpaid_pile_if_the_next_hire_needs_sales() -> void:
	_place_first_crew_bale().claimed = true
	world._cubes_root = Node3D.new()
	world.add_child(world._cubes_root)
	var guide := director.guide
	GameState.currencies["cubes"] = BigNum.from_float(107.0)
	var bale := JunkCube.new()
	world._cubes_root.add_child(bale)
	bale.position.z = -1.0
	assert_eq(guide.next_cue(card).id, "hex3", "one freshly pressed bale is not a pile")
	for i: int in 12:
		var other := JunkCube.new()
		world._cubes_root.add_child(other)
		other.position.x = 5.0 + i
	var price := world.fleet.build_cost("scoopie")
	GameState.currencies["cubes"] = price
	assert_eq(guide.next_cue(card).id, "hex3", "the next cleaner is already affordable")
	GameState.currencies["cubes"] = BigNum.from_float(107.0)
	world.by_bench = true
	assert_eq(guide.next_cue(card).id, "hex3", "the button opens a menu")
	world.by_bench = false
	for step: String in ["hex3", "robot2", "hex10", "haul"]:
		card.chain[0]["id"] = step
		var tip: Dictionary = guide.next_cue(card)
		assert_eq(tip.id, "crew_bale")
		assert_string_contains(tip.text, Settings.glyph("interact"))
		assert_string_contains(tip.text, "Haul Bug")
		assert_false(tip.text.contains("Scoopie"), "Lumi made this bale")
	card.chain[0]["id"] = "hex3"
	(world.fleet as FirstFleet).hired = true
	assert_eq(guide.next_cue(card).id, "hex3", "a hauler can already fetch them")
	(world.fleet as FirstFleet).hired = false
	GameState.flags["glim_guide"]["crew_bale"] = true
	assert_eq(guide.next_cue(card).id, "hex3", "same one-time lesson as a crew bale")


func test_crew_bale_mentions_a_sale_only_one_short_of_a_tracked_unpaid_goal() -> void:
	_place_first_crew_bale()
	var guide = director.guide
	var plain: String = guide.next_cue(card).text
	GameState.stats["cubes_cashed"] = 9
	assert_eq(guide.next_cue(card).text, plain, "no goals")
	world.goals = autofree(Goals.new())
	world.goals.world = world
	world.goals.load_chain()
	world.goals.driven = true
	var pending: Dictionary = guide.next_cue(card)
	assert_eq(pending.id, "crew_bale")
	assert_string_contains(pending.text, Settings.glyph("interact"))
	assert_string_contains(pending.text, "10 sales")
	assert_false("80" in pending.text, "the story can defer payment")
	for count: int in [8, 10, 11]:
		GameState.stats["cubes_cashed"] = count
		assert_eq(guide.next_cue(card).text, plain)
	GameState.stats["cubes_cashed"] = 9
	GameState.flags["goals_done"] = ["cash_10"]
	assert_eq(guide.next_cue(card).text, plain, "a saved completion is final")
	world.goals.load_chain()
	GameState.flags.erase("goals_done")
	assert_eq(guide.next_cue(card).text, plain, "the live goal has already paid")
	world.goals.load_chain()
	world.goals.chain = world.goals.chain.filter(func(d: Dictionary) -> bool: return d.id != "cash_10")
	assert_eq(guide.next_cue(card).text, plain, "the goal is absent from this chain")
	world.goals.load_chain()
	card.chain[0].id = "hex10"
	_settle()
	assert_eq(_spoken, [pending.text])
	assert_true(GameState.flags.glim_guide.has("crew_bale"))
	assert_eq(guide.next_cue(card).id, "hex10", "the milestone replaces the original line")


func test_first_crew_bale_tip_follows_the_real_use_button_and_never_repeats() -> void:
	var bale := _place_first_crew_bale()
	var p := world.patch
	var fleet := world.fleet as FirstFleet
	bale.position = Vector3(0,0,-12)
	var guide = director.guide
	assert_eq(guide.next_cue(card).id, "hex3")
	bale.position.z = -1
	bale.claimed = true
	assert_eq(guide.next_cue(card).id, "hex3", "a sale already in progress owns the bale")
	bale.claimed = false
	world.by_bench = true
	assert_eq(guide.next_cue(card).id, "hex3", "interact opens the bench here")
	world.by_bench = false
	var own := JunkCube.new()
	world.add_child(own)
	own.position.z = -0.5
	assert_eq(guide.next_cue(card).id, "hex3", "the closer bale is Lumi's")
	own.claimed = true
	assert_eq(p.pickup_target(), bale)
	assert_eq(guide.next_cue(card).id, "crew_bale")
	assert_string_contains(guide.next_cue(card).text, Settings.glyph("interact"))
	card.chain[0]["id"] = "hex10"
	assert_string_contains(guide.task_cue(card.current(),card.target,card).text, "Haul the crew")
	fleet.hired = true
	assert_eq(guide.next_cue(card).id, "hex10", "the Haul Bug takes over")
	fleet.hired = false
	card.detour = [Vector3.ZERO]
	card.situation_to = "depot"
	assert_eq(guide.next_cue(card).id, "scale", "follow the delivery before offering a pickup")
	card.detour = []
	_settle()
	assert_true(GameState.flags.glim_guide.has("crew_bale"))
	assert_eq(guide.next_cue(card).id, "hex10")
	bale.position.z = -18.0
	assert_false(card._delivering_offer(p))
	assert_ne(bar._cur.get("guide"), "crew_bale", "walking away clears the abandoned pickup")
	bale.position.z = -1.0
	p.carried.append(bale)
	assert_false(card._delivering_offer(p), "a later pickup cannot revive this detour")


func test_signal_heights_does_not_sell_a_second_driver_while_one_waits() -> void:
	_saving_at_signal_heights()
	var town := world.orbit.sites.purpose as GuideTown
	var guide := director.guide
	var orders := {BotBay.HOME: {"type": "haulbug", "left": 20.0}}
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = orders
	assert_eq(guide._fleet_tip(world, town, "signal_heights").get("hire_role"), "haul")
	for left in [60.0, 0.0]:
		orders[str(town.site)] = {"type": "haulbug", "left": left}
		assert_eq(guide._fleet_tip(world, town, "signal_heights"), {})


func test_side_yard_suggests_the_missing_driver_without_spending_the_wake() -> void:
	var crew := _saving_at_signal_heights()
	var town := world.orbit.sites.purpose as GuideTown
	town.site = card.plan_site(7)
	town.task = {"do": "clean", "have": 1, "need": 4}
	var job := {"id": "visit_5", "_visit": true, "key": "hubs_woken"}
	var guide := director.guide
	var generic := guide.town_cue(card, job)
	FarYard.mark_built(town.site, "bot_bay")
	var wake := HubPlan.wake_cost("verdance")
	var cash := float(wake.cubes) + world.fleet.build_cost("haulbug").to_float()
	var parts := float(wake.parts) + world.fleet.build_parts("haulbug").to_float()
	GameState.currencies.cubes = BigNum.from_float(cash)
	GameState.currencies.parts = BigNum.from_float(parts - 1)
	assert_eq(guide.town_cue(card, job), generic)
	GameState.currencies.parts = BigNum.from_float(parts)
	var offer := guide.town_cue(card, job)
	assert_eq(offer.id, generic.id, "one crew tip per town")
	assert_string_contains(offer.text, "Haul Bug")
	assert_eq(BenchBots.opening_row(world.fleet, []), ["bots", "build_haulbug"])
	crew.units.append({"type": "haulbug", "role": "haul", "hub": 17})
	assert_eq(guide.town_cue(card, job), generic)


func test_local_hire_retires_only_the_matching_bay_instruction(job: String = use_parameters(["robot", "driver", "cleanup"])) -> void:
	var crew := _saving_at_signal_heights()
	var town := world.orbit.sites.purpose as GuideTown
	town.site = card.plan_site(7)
	card._visiting_yard = town.site
	card.price = {}
	FarYard.mark_built(town.site, "bot_bay")
	GameState.currencies.cubes = BigNum.from_float(900000)
	GameState.currencies.parts = BigNum.from_float(2000)
	town.task = {"do": "clean", "have": 1, "need": 4}
	if job == "robot":
		crew.units.clear()
		town.task = {"do": "robot", "have": 0, "need": 1}
	elif job == "cleanup":
		crew.units.append({"type": "haulbug", "role": "haul", "hub": 17})
	var before := card.current()
	_settle()
	var id := str(bar._cur.get("guide", ""))
	assert_true(id.begins_with("visit_5/5/"), str(bar._cur))
	if job == "driver":
		assert_string_contains(bar.current_text(), "Haul Bug")
	bar.queue_line("Another page.", "glim", id)
	bar.queue_line("A message from home.", "wren")
	bar._under_screen = true
	world.fleet.hired_at.emit(21, "haul")
	assert_true(bar.is_busy("glim"), "a different yard cannot complete our job")
	if job == "driver":
		world.fleet.hired_at.emit(17, "clean")
		assert_true(bar.is_busy("glim"), "another cleaner cannot sell the bales")
	if job == "driver":
		world.fleet.order_paid.emit(17, "haul")
	else:
		world.fleet.hired_at.emit(17, "haul")
	assert_eq(bar.is_busy("glim"), job == "cleanup", "the ordinary cleanup reminder stays")
	assert_true(bar.is_busy("wren"))
	bar._under_screen = false
	if job != "cleanup":
		bar._process(0.1)
		assert_eq(bar.current_text(), "A message from home.")
	assert_eq(card.current(), before, "only speech is dismissed")
	assert_true(GameState.flags.glim_guide.has(id))


func _fund_builder_at_gantry() -> void:
	Research.grant("salvage_logic")
	Research.grant("haul_rig")
	Glim.set_found()
	GameState.flags["bench_tier"] = 2
	GameState.world["hub_level"] = 2
	world.hub = autofree(Hub.new())
	world.hub.level = 2
	world.hub.data = Economy.read_json("res://data/hub.json")
	Camp.set_bench_ok(true)
	world.by_bench = true
	var steps: Array = Economy.read_json(Objectives.PATH)["objectives"]
	card.chain = steps.filter(func(d: Dictionary) -> bool: return d.id == "tower2")
	card.target = {"to": "bench", "row": ["patch", "hb_signal_tower"]}
	HubPlan.wake("verdance", card.plan_site(3))
	var table := BotFabricator.cost("verdance")
	var first := BotFabricator.robot_cost("scoopie", "verdance")
	var reserve := BotFabricator.reserve_for(world, "verdance")
	for key: String in table:
		GameState.currencies[key] = BigNum.from_float(table[key] + first[key] + reserve[key])


func test_builder_plans_wait_for_a_funded_workbench_across_continue() -> void:
	_fund_builder_at_gantry()
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	director.guide = GlimDirector.GuideVoice.new()
	var target := card.step_target(card.current()).duplicate(true)
	world.by_bench = false
	_settle()
	world.by_bench = true
	Camp.set_bench_ok(false)
	_settle()
	Camp.set_bench_ok(true)
	world.launching = true
	_settle()
	world.launching = false
	for key: String in ["cubes", "parts"]:
		var balance: BigNum = GameState.currencies[key]
		GameState.currencies[key] = BigNum.from_float(balance.to_float() - 1.0)
		_settle()
		GameState.currencies[key] = balance
	card.price = {"parts": BotFabricator.reserve_for(world, "verdance").parts + 1}
	_settle()
	assert_true(_spoken.is_empty(), "protect the active job as well as the first order and reserve")
	card.price = world.hub.level_def(3).cost
	_settle()
	assert_eq(_spoken, ["Want a bot that builds bots? Look in Build → Machines."] as Array[String])
	assert_eq(card.step_target(card.current()), target)
	assert_false(BotFabricator.built(world))
	bar.clear()
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	director.guide = GlimDirector.GuideVoice.new()
	_settle()
	assert_eq(_spoken.size(), 1, "Continue remembers the spoken tip")


func test_builder_purchase_before_the_tip_keeps_only_the_start_invitation() -> void:
	_fund_builder_at_gantry()
	var steps: Array = Economy.read_json(Objectives.PATH)["objectives"]
	card.chain = steps.filter(func(d: Dictionary) -> bool: return d.id == "research1")
	var cue := director.guide.next_cue(card)
	assert_eq(cue.get("id"), "research1/bench", "teach the required desk first")
	GameState.flags["glim_guide"] = {"research1/bench": true}
	assert_eq(director.guide.next_cue(card).get("id"), "builder_plans")
	director._guide_tick(0.36)
	world.modal = true
	assert_true(BotFabricator.build(world))
	_settle()
	assert_true(_spoken.is_empty())
	world.modal = false
	_settle()
	assert_eq(_spoken, ["Your builder is ready. Start it at the Bot Bay."] as Array[String])
	assert_false(GameState.flags.glim_guide.has("builder_plans"))


func test_new_builder_gets_one_invitation_after_the_workbench_closes() -> void:
	Glim.set_found()
	var fab := BotFabricator.new()
	fab.name = "BotFabricator"
	fab.planet_id = "verdance"
	fab.world = world
	world.add_child(fab)
	fab.set_process(false)
	var st := BotFabricator.state("verdance")
	st.built = true
	st.paused = true
	st.show_controls = true
	var before := card.step_target(card.current())
	world.modal = true
	_settle()
	assert_true(_spoken.is_empty())
	world.modal = false
	world.launching = true
	assert_ne(director.guide.next_cue(card).get("id"), "builder_start")
	world.launching = false
	_settle()
	assert_eq(_spoken, ["Your builder is ready. Start it at the Bot Bay."] as Array[String])
	assert_eq(card.step_target(card.current()), before)
	assert_true(fab.paused())
	assert_same(BotFabricator.pending_intro(world), fab)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_ne(director.guide.next_cue(card).get("id"), "builder_start")
	GameState.flags.glim_guide = {}
	fab.controls_seen()
	assert_ne(director.guide.next_cue(card).get("id"), "builder_start")


func test_first_crew_steering_lesson_uses_the_current_device_and_retires() -> void:
	var bale := _place_first_crew_bale()
	bale.position.z = -12.0
	var old_pad := Settings.last_input_pad
	GameState.stats["robots_built"] = 1
	for pad: bool in [false, true]:
		Settings.last_input_pad = pad
		var cue := director.guide.next_cue(card)
		assert_eq(cue.get("id"), "command_map")
		assert_string_contains(str(cue.get("text")), Settings.glyph("open_command"))
	GameState.flags.glim_guide.command_map = true
	assert_ne(director.guide.next_cue(card).get("id"), "command_map")
	Settings.last_input_pad = old_pad
