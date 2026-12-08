extends GutTest
## [clarity] Owner, 8 Dec: "It should guide you easily through the game." "Far too many messages at
## once." One card, one beam, no bursts, short plain text said once. Each test here failed before
## its fix (story/objectives.gd, story/wren.gd, story/goals.gd, story/tutorial.gd, ui/subtitles.gd,
## ui/objective_card.gd, ui/goals_panel.gd, planet/sites/hub_purpose.gd, tools/clarity_log.gd).

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate()
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	Objectives.quiet_until_ms = 0


class Hud extends Node:
	var said: Array[String] = []
	func notify(text: String, _kind: String = "info") -> void:
		said.append(text)


class World extends Node:
	var goals: Goals
	var hud: Node
	var wren: Wren
	var objectives: Objectives
	var tutorial: Tutorial
	var patch: Node3D
	var field: HexField
	var modal: bool = false
	func any_modal_open() -> bool:
		return modal


## A flat field of three hexes in a row, 20 m apart, with one piece each.
class Field extends HexField:
	var centers: Array[Vector3] = []
	func hex_count() -> int:
		return centers.size()
	func hex_center(id: int) -> Vector3:
		return centers[id]
	func hexes_near(_pos: Vector3, _ring: int = 1) -> Array[int]:
		var out: Array[int] = []
		for i: int in centers.size():
			out.append(i)
		return out
	func is_water(_id: int) -> bool:
		return false
	func pieces_within(pos: Vector3, r: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		for pid: int in piece_pos.size():
			if piece_pos[pid].distance_to(pos) <= r:
				out.append(pid)
		return out


func _field(sizes: Array, clean: Array = []) -> Field:
	var f := Field.new()
	f.hex_size = 4.0
	for i: int in sizes.size():
		f.centers.append(Vector3(20.0 * (i + 1), 0.0, 0.0))
		f.hex_pieces.append(PackedInt32Array([i]))
		f.piece_pos.append(f.centers[i])
		f.piece_alive.append(1)
		f.piece_size.append(int(sizes[i]))
		f.piece_hex.append(i)
		f.piece_vol.append(1.0)
		f.hex_total.append(1.0)
		f.hex_left.append(1.0)
		f.hex_clean.append(1 if i in clean else 0)
		f.hex_hub.append(0)
	return f


func _world() -> World:
	var w := World.new()
	add_child_autofree(w)
	w.hud = Hud.new()
	w.add_child(w.hud)
	w.goals = Goals.new()
	w.add_child(w.goals)
	w.goals.world = w
	return w


func _objectives(w: World, chain: Array) -> Objectives:
	var o: Objectives = autofree(Objectives.new())
	o.world = w
	o.chain = chain
	o.revealed = true
	return o


func _texts(q: Array) -> Array:
	return q.map(func(l: Dictionary) -> String: return str(l["text"]))


# --- A1: the tower is one ordered sequence -----------------------------------------------------------

func test_tower_moment_is_wake_then_brief_then_the_step_line() -> void:
	var w: World = _world()
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	GameState.flags["wren_backlog"] = ["Old news one.", "Old news two.", "Old news three."]
	var o: Objectives = _objectives(w, [
		{"id": "tower", "text": "Build the signal tower", "type": "tower", "target": 1, "lines": ["never said"]},
		{"id": "glim", "text": "Repair Glim", "type": "flag", "key": "clarity_glim", "target": 1, "lines": ["Patch him up."]}])
	o.wren_brief = ["Brief one.", "Brief two."]
	GameState.flags["signal_tower"] = 1
	w.wren.on_signal_raised(1)
	assert_eq(w.wren._queue.size(), 1, "her first line alone: no replay of what she couldn't send")
	assert_eq(GameState.flags["wren_backlog"], [])
	var wake: String = str(w.wren._queue[0]["text"])
	o.complete()
	o._hold = 0.0
	o._narrate()
	o._narrate()
	o._narrate()
	assert_eq(_texts(w.wren._queue), [wake, "Brief one.", "Brief two.", "Patch him up."], "wake, the two-line brief, then the next step's line, each once")
	assert_eq((w.hud as Hud).said.size(), 0, "the card says the step is done: no toast repeats its title")


func test_wren_does_not_ask_for_what_cannot_be_done_yet() -> void:
	var w: World = _world()
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	GameState.flags["signal_tower"] = 1
	GameState.flags["wren_briefed"] = true
	var o: Objectives = _objectives(w, [{"id": "haul", "text": "Build a Haul Bug", "desc": "Bot Bay.", "hint": "Keep cleaning. WREN is looking for Haul Bug plans.",
		"wait_flag": "cl_haul_rig", "type": "robot", "key": "haulbug", "target": 1, "lines": ["Build one at the Bot Bay."]}])
	o._narrate()
	assert_eq(w.wren._queue.size(), 0, "the card says 'keep cleaning': she does not say 'build one' before the plans are there")
	assert_eq(Objectives.texts(o.chain[0])[1], "Keep cleaning. WREN is looking for Haul Bug plans.")


func test_wren_waits_for_the_bar() -> void:
	var s := Subtitles.new()
	add_child_autofree(s)
	var wr := Wren.new()
	add_child_autofree(wr)
	wr.set_process(false)
	wr.line_out.connect(s.show_line)
	GameState.flags["signal_tower"] = 1
	wr.speak("The first line she says.")
	wr.speak("The second line she says.")
	wr._process(0.0)
	assert_eq(s.current_text(), "The first line she says.")
	wr._cooldown = 0.0  # her own timer says go (a toast held the bar up)
	wr._process(0.0)
	assert_eq(wr._queue.size(), 1, "the second line waits until the bar has shown the first")
	s.clear()
	wr._process(0.0)
	assert_eq(wr._queue.size(), 0, "then it comes")


func test_too_much_speech_never_drops_the_next_line() -> void:
	var s := Subtitles.new()
	add_child_autofree(s)
	s.set_process(false)
	for i: int in Subtitles.MAX_QUEUE + 4:
		s.queue_line("Line number %d." % i, "wren")
	assert_eq(s.current_text(), "Line number 0.")
	var waiting: Array = _texts(s._queue)
	assert_lte(waiting.size(), Subtitles.MAX_QUEUE)
	assert_eq(str(waiting[0]), "Line number 1.", "the line that is next is kept (the oldest used to go)")
	assert_true("Line number %d." % (Subtitles.MAX_QUEUE + 3) in waiting, "and the newest")


# --- A2: the Baler ------------------------------------------------------------------------------------

func test_baler_howto_is_said_once_by_the_card() -> void:
	var toasts: Array = []
	var cb := func(t: String, _k: String) -> void: toasts.append(t)
	EventBus.toast.connect(cb)
	var w: World = _world()
	var o: Objectives = _objectives(w, [
		{"id": "baler", "text": "Save up for the Baler", "desc": "x", "type": "upgrade", "key": "baler", "target": 1},
		{"id": "power", "text": "Sell 3 bales", "desc": "Press {cube} for a bale.", "type": "stat", "key": "cubes_cashed", "target": 3}])
	o._on_upgrade_bought(Pace.UP_BALER, 1)
	assert_eq(toasts, [], "the next card's why line says how to press a bale: no toast says it again")
	assert_true(GameState.flags.get("bale_howto", false))
	GameState.flags.erase("bale_howto")
	o.chain = [{"id": "hex", "text": "Clean a hex", "desc": "Clear the outline.", "type": "stat", "key": "hexes_cleaned", "target": 1}]
	o._on_upgrade_bought(Pace.UP_BALER, 1)
	EventBus.toast.disconnect(cb)
	assert_eq(toasts.size(), 1, "bought out of order: the toast is the one instruction")
	for def: Dictionary in Economy.read_json(Objectives.PATH).get("objectives", []):
		if str(def.get("id", "")) == "power":
			assert_true("{cube}" in str(def.get("desc", "")), "data: the step after the Baler names the bale key")


func test_why_line_waits_while_a_menu_is_open() -> void:
	var w: World = _world()
	var o: Objectives = _objectives(w, [{"id": "power", "text": "Sell 3 bales", "desc": "Press {cube} for a bale.", "type": "stat", "key": "cubes_cashed", "target": 3}])
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	card.set_process(false)
	card.bind(o)
	w.modal = true
	card._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(card._why.visible, "bought at the bench: the why line is still there when the menu closes")
	w.modal = false
	card._process(ObjectiveCard.WHY_S + 1.0)
	assert_false(card._why.visible, "then it folds away as before")


# --- A3: one "chest is full" text ---------------------------------------------------------------------

func test_full_chest_text_floats_once() -> void:
	var w: World = _world()
	var o: Objectives = _objectives(w, [])
	var at := Node3D.new()
	add_child_autofree(at)
	assert_true(o._float_full(at, "Your chest is full."))
	assert_false(o._float_full(at, "Your chest is full."), "the reminder and the situation line share one text")
	assert_eq(o.full_floats, 1)
	o._full_float_t = 0.0
	assert_true(o._float_full(at, "Your chest is full."))


# --- A4: a far base's wake ---------------------------------------------------------------------------

func test_wake_is_one_line_and_one_sound() -> void:
	var gave: Array[String] = ["Rocket piece: Hull plates", "+500 cubes", "Robots work 10% faster", "Everything sells for x1.2 now."]
	var line: String = HubPurpose.wake_line("The Crane is awake.", gave)
	assert_eq(line.split("\n").size(), 2, "the line and the rocket piece, not a row of everything")
	assert_true(line.contains("Rocket piece"))
	assert_eq(HubPurpose.wake_line("The Crane is awake.", []), "The Crane is awake.")
	var w: World = _world()
	var o: Objectives = _objectives(w, [{"id": "hub_wake_2", "text": "Wake base 2 of 6", "type": "stat", "key": "hubs_woken", "target": 1}])
	GameState.stats["hubs_woken"] = 1.0
	Objectives.quiet_until_ms = Time.get_ticks_msec() + 3000  # HubPurpose.wake sets this beside its sting
	o.complete()
	assert_eq(o.chimes, 0, "the finished step plays no chime under the base's sting")
	assert_eq((w.hud as Hud).said.size(), 0, "and no second toast")
	Objectives.quiet_until_ms = 0
	GameState.stats["hubs_woken"] = 0.0
	var o2: Objectives = _objectives(w, [{"id": "x", "text": "X", "type": "stat", "key": "cl_x", "target": 1}])
	o2.complete()
	assert_eq(o2.chimes, 1, "any other step keeps its chime")


# --- A6: goals that already hold ---------------------------------------------------------------------

func test_goals_that_already_hold_fold_in_quietly() -> void:
	var w: World = _world()
	var g: Goals = w.goals
	g.driven = true
	g.chain = [
		{"id": "g0", "text": "G0", "type": "stat", "key": "cl_a", "target": 1, "reward": {"cubes": 10}},
		{"id": "g1", "text": "G1", "type": "stat", "key": "cl_a", "target": 1, "reward": {"cubes": 10}},
		{"id": "g2", "text": "G2", "type": "stat", "key": "cl_b", "target": 1, "reward": {"cubes": 10}},
		{"id": "g3", "text": "G3", "type": "stat", "key": "cl_a", "target": 1, "reward": {"cubes": 10}},
		{"id": "g4", "text": "G4", "type": "stat", "key": "cl_c", "target": 1, "reward": {"cubes": 10}},
	]
	g._done.clear()
	GameState.stats["cl_a"] = 1.0
	GameState.currencies["cubes"] = BigNum.zero()
	var o: Objectives = _objectives(w, [{"id": "a", "text": "A", "type": "stat", "key": "cl_a", "target": 1}])
	o.complete()  # the last story step
	assert_true(g.is_done(0) and g.is_done(1), "the goals the story already covered are paid")
	assert_eq(int(o.current().get("_goal", -1)), 2, "the card goes straight to the first goal still to do")
	assert_eq((w.hud as Hud).said.size(), 0, "no toast for the step (the card says DONE) and none per goal: %s" % str((w.hud as Hud).said))
	assert_eq(GameState.get_currency("cubes").to_float(), 20.0, "the folded goals are paid all the same")
	assert_false(g.is_done(3), "a met goal behind an unmet one waits (no windfall)")
	# The player does the goal on the card: that one is announced, the met ones behind it are not.
	(w.hud as Hud).said.clear()
	o._goal_seen = 2
	GameState.stats["cl_b"] = 1.0
	o.complete()
	assert_true(g.is_done(2) and g.is_done(3), "the goal, and the one behind it that already held")
	assert_eq((w.hud as Hud).said.size(), 1, "one 'Goal complete', not two: %s" % str((w.hud as Hud).said))
	assert_true((w.hud as Hud).said[0].contains("G2"))
	assert_eq(int(o.current().get("_goal", -1)), 4)
	assert_eq(GameState.get_currency("cubes").to_float(), 40.0, "every reward is paid")


# --- B: the beam -------------------------------------------------------------------------------------

func test_beam_leads_to_trash_when_nothing_is_in_reach() -> void:
	var w: World = _world()
	w.patch = Node3D.new()
	w.add_child(w.patch)
	# Hex 0 (20 m) holds only a piece too big to lift, hex 1 (40 m) a small one, hex 2 (60 m) is clean.
	var f: Field = _field([Pace.SIZE_LARGE, Pace.SIZE_SMALL, Pace.SIZE_SMALL], [2])
	assert_eq(Objectives.nearest_trash_hex(f, Vector3.ZERO, 14), 1, "the nearest hex with a piece Lumi can lift")
	f.piece_alive[1] = 0
	assert_eq(Objectives.nearest_trash_hex(f, Vector3.ZERO, 14), -1, "none: no beam")


func test_goals_with_no_place_get_no_beam_and_no_outline() -> void:
	var w: World = _world()
	var o: Objectives = _objectives(w, [])
	for def: Dictionary in [
		{"id": "pet_cat", "type": "stat", "key": "cats_petted", "target": 1, "_goal": 0},
		{"id": "spot_deer", "type": "flag", "key": "seen_deer", "target": 1, "_goal": 0},
		{"id": "air_1k", "type": "stat", "key": "air_filtered", "target": 1000, "_goal": 0},
		{"id": "perfect_1", "type": "stat", "key": "perfect_cubes", "target": 1, "_goal": 0},
		{"id": "late_eggs_30", "type": "stat", "key": "eggs_found", "target": 30, "_goal": 0},
		{"id": "late_garden_1", "type": "stat", "key": "decor_placed", "target": 1, "_goal": 0}]:
		var t: Dictionary = o.step_target(def)
		assert_eq(str(t.get("to", "?")), "", "%s: no dirty hex outlined, no bench" % str(def["id"]))
		assert_eq(t.get("pos", null), null, "%s: no beam" % str(def["id"]))
		assert_ne(Objectives.goal_reason(def), "", "%s: the card says why" % str(def["id"]))
	assert_eq(str(o.step_target({"id": "hex_5", "type": "stat", "key": "hexes_cleaned", "target": 5, "_goal": 0}).get("to", "")), "hex", "cleaning goals keep their hex")


# --- C: the calm nudge -------------------------------------------------------------------------------

func _tick(o: Objectives, seconds: float) -> void:
	var n: int = int(seconds / Objectives.REFRESH_S)
	for i: int in n:
		o._nudge_tick(Objectives.REFRESH_S, o.current())


func test_nudge_after_a_still_minute_and_not_again_soon() -> void:
	var w: World = _world()
	var o: Objectives = _objectives(w, [{"id": "power", "text": "Sell 3 bales", "desc": "Press {cube} for a bale.", "type": "stat", "key": "cubes_cashed", "target": 3}])
	watch_signals(o)
	_tick(o, Objectives.NUDGE_S - 2.0)
	assert_eq(o.nudges, 0, "not before %d s" % int(Objectives.NUDGE_S))
	_tick(o, 4.0)
	assert_eq(o.nudges, 1)
	assert_signal_emit_count(o, "nudged", 1)
	_tick(o, Objectives.NUDGE_GAP_S - 6.0)
	assert_eq(o.nudges, 1, "at most once per %d s" % int(Objectives.NUDGE_GAP_S))
	_tick(o, Objectives.NUDGE_S + 8.0)
	assert_eq(o.nudges, 2)


func test_nudge_resets_on_work_and_waits_in_menus() -> void:
	var w: World = _world()
	var o: Objectives = _objectives(w, [{"id": "power", "text": "Sell 3 bales", "desc": "d", "type": "stat", "key": "cubes_cashed", "target": 3}])
	_tick(o, Objectives.NUDGE_S - 5.0)
	GameState.stats["junk_scooped"] = 3.0  # Lumi picked something up
	_tick(o, Objectives.NUDGE_S - 5.0)
	assert_eq(o.nudges, 0, "work toward the step starts the wait again")
	GameState.stats["cubes_cashed"] = 1.0  # the step's own count
	_tick(o, Objectives.NUDGE_S - 5.0)
	assert_eq(o.nudges, 0)
	w.modal = true
	_tick(o, 300.0)
	assert_eq(o.nudges, 0, "time in a menu does not count")
	w.modal = false
	_tick(o, 10.0)
	assert_eq(o.nudges, 1)


func test_nudge_unfolds_the_why_and_swells_the_beam() -> void:
	var w: World = _world()
	var o: Objectives = _objectives(w, [{"id": "power", "text": "Sell 3 bales", "desc": "Press {cube} for a bale.", "type": "stat", "key": "cubes_cashed", "target": 3}])
	o.waypoint = Waypoint.new()
	add_child_autofree(o.waypoint)
	o.waypoint.set_process(false)
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	card.set_process(false)
	card.bind(o)
	card._process(ObjectiveCard.WHY_S + 1.0)
	assert_false(card._why.visible, "the why folded away")
	_tick(o, Objectives.NUDGE_S + 1.0)
	card._process(0.1)
	assert_true(card._why.visible, "the nudge brings it back")
	assert_eq(o.waypoint.pulses, 1, "and the beam swells once")
	assert_eq((w.hud as Hud).said.size(), 0, "no toast")


func test_card_says_how_to_get_parts_when_only_parts_are_short() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(400.0)
	GameState.currencies["parts"] = BigNum.from_float(24.0)
	assert_true(Objectives.parts_only_short({"cubes": 400.0, "parts": 40.0}), "cubes covered, parts missing")
	assert_false(Objectives.parts_only_short({"cubes": 500.0, "parts": 40.0}), "cubes missing too: the chips and 'pick up trash' hold")
	assert_false(Objectives.parts_only_short({"cubes": 400.0, "parts": 20.0}), "nothing missing")
	var w: World = _world()
	var lumi := Lumi.new()
	w.patch = lumi
	w.add_child(lumi)
	var chain: Array = Economy.read_json(Objectives.PATH).get("objectives", [])
	var o: Objectives = _objectives(w, chain)
	o.step = chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("glim")
	var cost: Dictionary = YardBuilds.def("glim").get("cost", {})
	GameState.currencies["cubes"] = BigNum.from_float(float(cost.get("cubes", 0.0)) + 5.0)
	GameState.currencies["parts"] = BigNum.zero()
	var line: String = o.situation_hint(0.25)
	assert_true(line.contains("parts"), "the hint says how to get parts: '%s'" % line)
	assert_false(o.situation_price, "it is a hint, not the price sentence the chips replace")


# --- D ------------------------------------------------------------------------------------------------

func test_checklist_count_survives_a_reload() -> void:
	var w: World = _world()
	GameState.flags["tutorial_step"] = 1  # "Pick up trash: 0 / 8"
	var t := Tutorial.new()
	t.world = w
	w.add_child(t)
	t.set_process(false)
	for i: int in 3:
		t._progress("scoop")
	assert_eq(str(t.step_progress()[1]), "3 / 8")
	t.free()
	var t2 := Tutorial.new()
	t2.world = w
	w.add_child(t2)
	t2.set_process(false)
	assert_eq(str(t2.step_progress()[1]), "3 / 8", "after a reload")
	for i: int in 5:
		t2._progress("scoop")
	assert_eq(t2.step, 2)
	assert_eq(int(GameState.flags.get("tutorial_count", -1)), 0, "the next counted step starts at zero")
	GameState.flags.erase("tutorial_count")  # a save from before
	GameState.flags["tutorial_step"] = 1
	var t3 := Tutorial.new()
	t3.world = w
	w.add_child(t3)
	assert_eq(str(t3.step_progress()[1]), "0 / 8")


class Lumi extends Patch:
	func _ready() -> void:
		pass
	func _process(_d: float) -> void:
		pass
	func _physics_process(_d: float) -> void:
		pass


func test_hex_step_bar_is_the_hex_being_finished() -> void:
	var w: World = _world()
	var f: Field = _field([Pace.SIZE_SMALL, Pace.SIZE_SMALL, Pace.SIZE_SMALL])
	f.hex_left[0] = 0.75  # the outlined hex: 25% clean
	f.hex_left[1] = 0.25  # the hex Lumi is finishing next to it: 75% clean
	w.field = f
	var lumi := Lumi.new()
	w.patch = lumi
	w.add_child(lumi)
	lumi._focus_hex = 1
	var o: Objectives = _objectives(w, [{"id": "hex", "text": "Clean the glowing hex", "desc": "d", "type": "stat", "key": "hexes_cleaned", "target": 1, "hex": true}])
	o.target_hex = 0
	assert_eq(str(o.progress()[1]), "75%", "any clean hex finishes the step, so the bar follows the one nearest to done")
	lumi._focus_hex = 0
	assert_eq(str(o.progress()[1]), "25%")


func test_reward_text_shows_parts() -> void:
	var txt: String = GoalsPanel.reward_text({"cubes": 300, "parts": 60}, 1.0)
	assert_true(txt.contains("300") and txt.contains("60"), "cubes and parts: %s" % txt)
	for g: Dictionary in Economy.read_json("res://data/goals.json").get("goals", []):
		for k: String in (g.get("reward", {}) as Dictionary):
			assert_true(k in ["cubes", "parts", "seeds"], "%s pays %s: reward_text must show it" % [str(g["id"]), k])


func test_no_step_line_is_needed_before_the_tower() -> void:
	# WREN is silent until the tower (owner). The steps before it carry the whole instruction on the card.
	var chain: Array = Economy.read_json(Objectives.PATH).get("objectives", [])
	for def: Dictionary in chain:
		if str(def.get("id", "")) == "tower":
			break
		assert_ne(str(def.get("desc", "")), "", "%s: its why is on the card, not only in a WREN line" % str(def["id"]))


# --- The clarity log's flags ---------------------------------------------------------------------------

func test_clarity_log_knows_when_nothing_points() -> void:
	var w: World = _world()
	var f: Field = _field([Pace.SIZE_SMALL])
	w.field = f
	var lumi := Lumi.new()
	w.patch = lumi
	w.add_child(lumi)
	w.objectives = _objectives(w, [{"id": "hex10", "text": "Clean 10 hexes", "desc": "d", "type": "stat", "key": "hexes_cleaned", "target": 10}])
	assert_true(ClarityLog.nothing_points(w, "none", ""), "no beam, no hint, no prompt, the nearest trash 20 m off")
	assert_false(ClarityLog.nothing_points(w, "bench", ""), "a beam points")
	assert_false(ClarityLog.nothing_points(w, "none", "E   Open the workbench"), "a prompt says what to do")
	w.objectives.situation = "Your chest is full. Bring it to the bin."
	assert_false(ClarityLog.nothing_points(w, "none", ""), "the card's hint says it")
	w.objectives.situation = ""
	f.piece_pos[0] = Vector3(3, 0, 0)
	assert_false(ClarityLog.nothing_points(w, "none", ""), "trash in reach: picking up here needs no pointer")
	assert_eq(ClarityLog.STUCK_S, 60.0)
