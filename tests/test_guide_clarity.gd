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
	var hub: Hub
	var fleet: SphereFleet
	var events: WorldEvents
	var hud: Node
	var wren: Wren
	var objectives: Objectives
	var tutorial: Tutorial
	var patch: Node3D
	var depot: Node3D
	var field: HexField
	var hex_levels: HexLevels
	var district_name := ""
	var modal: bool = false
	func any_modal_open() -> bool:
		return modal
	func salvage_materials(_type_id: String, _vol: float) -> void:
		pass


## A flat field of three hexes in a row, 20 m apart, with one piece each.
class Field extends HexField:
	var centers: Array[Vector3] = []
	var near_limit := 2147483647
	func hex_count() -> int:
		return centers.size()
	func hex_center(id: int) -> Vector3:
		return centers[id]
	func hexes_near(_pos: Vector3, _ring: int = 1) -> Array[int]:
		var out: Array[int] = []
		for i: int in mini(centers.size(), near_limit):
			out.append(i)
		return out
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


class CrashCard extends Objectives:
	func _ready() -> void:
		set_process(false)

	func _brief_after(_delay: float, heard := 0) -> void:
		_play_brief(heard)

	## What _ready does on a start without the film.
	func super_ready() -> void:
		if GameState.flags.get("onboard_brief", false):
			_reveal()
		else:
			_brief_after(2.0)


func test_crash_radio_resumes_only_the_unheard_lines_and_leaves_repair_to_the_checklist() -> void:
	var old_world := GameState.world
	var old_bar := Subtitles.current
	GameState.world = {}
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	for played: int in [0, 1, 2]:
		GameState.flags = {}
		Camp.set_bench_ok(false)
		var w := _world()
		w.wren = Wren.new()
		w.add_child(w.wren)
		var intro: Intro = autofree(Intro.new())
		for i: int in played:
			intro._say("brief_%d" % i)
		bar.clear()  # A skip clears the film's subtitles.
		var card := CrashCard.new()
		card.world = w
		card.brief_lines = Intro.brief_lines()
		w.add_child(card)
		card._after_intro(intro)
		assert_eq(w.wren.queued(), 2 - played, "heard %d lines in the film" % played)
		if played < 2:
			var heard: Array[String] = []
			w.wren.line_out.connect(func(text: String, _st: int) -> void: heard.append(text))
			if played == 0:
				w.wren._process(0.1)
				assert_eq(heard, [card.brief_lines[0]])
			Camp.set_bench_ok(true)
			GameState.flags["tutorial_step"] = 1
			w.wren._process(8.0)
			assert_eq(heard.size(), 2 - played)
			assert_false("workbench" in heard.back())
			assert_string_contains(heard.back(), "signal tower")
			assert_string_contains(heard.back(), "[glitch]")
		assert_true(card.revealed, "start the card without waiting for its 30 s fallback")
		assert_true(GameState.flags.get("onboard_brief", false))
		assert_eq(w.wren.queued(), 0)
	GameState.world = old_world
	Subtitles.current = old_bar


## The film skipped, the game closed before WREN's last line and continued: she says it all again.
func test_a_game_closed_during_the_first_brief_hears_it_after_continue() -> void:
	var old_world := GameState.world
	GameState.world = {}
	GameState.flags = {}
	for start: String in ["new game", "after Continue"]:
		var w := _world()
		w.wren = Wren.new()
		w.add_child(w.wren)
		var card := CrashCard.new()
		card.world = w
		card.brief_lines = Intro.brief_lines()
		w.add_child(card)
		card.super_ready()
		assert_eq(w.wren.queued(), 2, "%s: both lines wait for their turn" % start)
		w.wren._process(0.1)
		assert_false(GameState.flags.get("onboard_brief", false), "%s: the brief is not over yet" % start)
		assert_false(card.revealed, "%s: the card waits for her last line" % start)
		if start == "after Continue":
			w.wren._process(8.0)
			assert_true(GameState.flags.get("onboard_brief", false), "her last line ends the brief")
			assert_true(card.revealed)
	GameState.world = old_world


## A world that is still loading, as behind the loading screen.
class LoadingWorld extends World:
	var building := true
	var intro: Intro


class NewGameFilm extends Intro:
	var coming := true
	func should_play() -> bool:
		return coming
	func busy() -> bool:
		return false


class LoadingCard extends Objectives:
	var briefs: Array[int] = []
	func _ready() -> void:
		set_process(false)
	func _brief_after(_delay: float, heard := 0) -> void:
		briefs.append(heard)


## New Game from the title: WREN briefed the player while the world was loading, talked over the
## opening film's title and kept the film's song waiting for 45 s.
func test_wrens_brief_waits_for_a_film_that_is_made_after_the_card() -> void:
	for coming: bool in [true, false]:
		var w := LoadingWorld.new()
		add_child_autofree(w)
		var card := LoadingCard.new()
		card.world = w
		card.brief_lines = Intro.brief_lines()
		w.add_child(card)
		card._brief_when_built()
		await wait_process_frames(4)
		assert_eq(card.briefs, [] as Array[int], "nothing while the world loads")
		w.intro = autofree(NewGameFilm.new())
		(w.intro as NewGameFilm).coming = coming
		w.building = false
		await wait_process_frames(3)
		if coming:
			assert_eq(card.briefs, [] as Array[int], "nothing while the film plays")
			w.intro.brief_spoken = 1
			w.intro.finished.emit()
			assert_eq(card.briefs, [1] as Array[int], "after the film, only the line it did not say")
		else:
			assert_eq(card.briefs, [0] as Array[int], "no film: the whole brief once the world stands")


# --- A1: the tower is one ordered sequence -----------------------------------------------------------

func test_tower_moment_is_wake_then_brief_then_the_step_line() -> void:
	var w: World = _world()
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	GameState.flags["wren_backlog"] = ["Old news one.", "Old news two.", "Old news three."]
	var o: Objectives = _objectives(w, [
		{"id": "tower", "text": "Build the signal tower", "type": "tower", "target": 1, "lines": ["never said"]},
		{"id": "glim", "text": "Repair Juno", "type": "flag", "key": "clarity_glim", "target": 1, "lines": ["Patch him up."]}])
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
	assert_false(w.wren._stale(w.wren._queue.back()))
	GameState.flags["clarity_glim"] = true
	assert_true(w.wren._stale(w.wren._queue.back()), "the repair beats the card refresh while the briefing plays")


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
		{"id": "power", "text": "Burn 3 bales", "desc": "Press {cube} for a bale.", "type": "stat", "key": "cubes_cashed", "target": 3}])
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


func test_task_completion_only_keeps_the_result_and_progress_flash() -> void:
	var o: Objectives = _objectives(_world(), [{"id": "power", "text": "Burn 3 bales", "desc": "Reach the bin.", "type": "stat", "key": "cubes_cashed", "target": 3}])
	for bonus: int in [0, 40]:
		var card := ObjectiveCard.new()
		add_child_autofree(card)
		card.set_process(false)
		card.bind(o)
		card.modulate.a = 1.0
		o.press_bonus = bonus
		card._hint_now = "Carry your bale to the scale by the bin."
		card._process(0.01)
		var step_title := card._title.text
		var step_icon := card._pic.kind
		card._hint_row.visible = true
		card._why.visible = true
		card._chips.visible = true
		card._key_chip.visible = true
		card._on_completed(0)
		card._process(0.01)
		assert_eq(card._title.text, step_title)
		assert_eq(card._pic.kind, Currencies.local_icon() if bonus else step_icon)
		assert_eq(card._count.text, tr("PERFECT BALE  %s") % "+40" if bonus else tr("DONE"))
		assert_true(card._count.visible)
		assert_eq(card._hint_now, "")
		assert_eq(card._hint.text, "")
		assert_false(card._hint_row.visible or card._why.visible or card._chips.visible or card._key_chip.visible)


func test_early_poll_shows_payments_during_card_fade_without_repeating_actions() -> void:
	for kind: String in ["power", "hex", "baler"]:
		var o := _objectives(_world(), [{"id": kind, "text": "Objective", "type": "stat", "key": "cubes_cashed", "target": 3}])
		var card := ObjectiveCard.new()
		add_child_autofree(card)
		card.set_process(false)
		card.bind(o)
		card.modulate.a = 0.2
		if kind == "power":
			o.press_bonus = 40
		elif kind == "hex":
			o.clear_receipt = BigNum.from_float(121)
		o.completed.emit(0)
		assert_eq(card._busy, kind != "baler", "skip an unread task only when no receipt is due")
		if kind != "baler":
			var amount := "+40" if kind == "power" else "+121"
			assert_string_contains(card._count.text, amount)
			assert_eq(card._pic.kind, Currencies.local_icon())
			assert_false(card._key_chip.visible or card._chips.visible)
			card.refresh(true)
			assert_string_contains(card._count.text, amount)


func test_first_clean_names_the_real_payment_once_on_the_same_card() -> void:
	for shown: String in ["hex", "hex3"]:
		for reward: int in [0, 137]:
			var o := _objectives(_world(), [{"id": shown, "text": "Clean the glowing hex", "type": "stat", "key": "hexes_cleaned", "target": 1}])
			var card := ObjectiveCard.new()
			add_child_autofree(card)
			card.set_process(false)
			card.bind(o)
			card.modulate.a = 1.0
			o.clear_receipt = BigNum.from_float(reward)
			var balance := GameState.get_currency("cubes").to_float()
			o.complete()
			if shown == "hex" and reward > 0:
				assert_eq(card._title.text, tr("First hex clean!"))
				assert_eq(card._pic.kind, Currencies.local_icon())
				assert_eq(card._count.text, "+137 " + Currencies.local_unit())
			else:
				assert_eq(card._count.text, tr("DONE"))
			assert_null(o.clear_receipt)
			assert_eq(GameState.get_currency("cubes").to_float(), balance, "receipt never pays twice")
			assert_false(card._hint_row.visible or card._chips.visible or card._key_chip.visible)


class CleanYard extends Node3D:
	var objectives: Objectives


func test_tenth_clean_card_keeps_the_actual_gain_even_for_a_distant_crew(quiet: bool = use_parameters([false, true])) -> void:
	var saved_orbit := GameState.orbit
	var saved_income := GameState._income_log
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	GameState._income_log = []
	GameState.orbit = {"hexes_paid": {}}
	for i: int in 9:
		GameState.orbit.hexes_paid[str(i)] = true
	GameState.stats.hexes_cleaned = 9
	GameState.currencies.cubes = BigNum.from_float(0.75)
	var yard: CleanYard = autofree(CleanYard.new())
	var ob: Objectives = autofree(Objectives.new())
	yard.objectives = ob
	ob.world = yard
	ob.chain = [{"id": "hex10", "text": "Clean 10 hexes", "type": "stat", "key": "hexes_cleaned", "target": 10}]
	ob.revealed = true
	var card: ObjectiveCard = add_child_autofree(ObjectiveCard.new())
	card.set_process(false)
	card.bind(ob)
	card.modulate.a = 0.2
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = yard
	orbit.globe = autofree(OrbitPlanet.new())
	var grid := SphereGrid.for_hex_size(2, 10.0)
	orbit.globe.cells = SphereCells.new(grid.cell_count())
	orbit.globe.field = SphereField.new(grid, SphereTerrain.new(grid, 17), orbit.globe.cells, 17)
	orbit.globe.field.hex_total[9] = 2.0
	var report := {"bonus": 0.0}
	orbit.on_hex_clean(9, quiet, report)
	assert_almost_eq(float(report.bonus), 20.5, 0.001)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 21.25, 0.001)
	# Another crew may finish a block before the next objective poll.
	orbit.on_hex_clean(10, true)
	var balance := GameState.get_currency("cubes").to_float()
	ob.complete()
	assert_true(card._busy)
	assert_eq(card._title.text, tr("Milestone: %d hexes clean!") % 10)
	assert_eq(card._count.text, "+21 " + Currencies.local_unit())
	assert_eq(card._pic.kind, Currencies.local_icon())
	assert_null(ob.clear_receipt)
	assert_eq(GameState.get_currency("cubes").to_float(), balance, "the card only reports the deposit")
	GameState.orbit = saved_orbit
	GameState._income_log = saved_income
	PlanetCfg.current = planet


func _step_def(id: String) -> Dictionary:
	for d: Dictionary in Economy.read_json(Objectives.PATH)["objectives"]:
		if d["id"] == id:
			return d
	return {}


## The step asked for 10 hexes until 22 Dec 2026 and for 5 since: the moment follows the data.
func test_the_milestone_of_clean_5_hexes_names_its_own_number_and_reward(quiet: bool = use_parameters([false, true])) -> void:
	var saved_orbit := GameState.orbit
	var saved_income := GameState._income_log
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	GameState._income_log = []
	GameState.orbit = {"hexes_paid": {}}
	var step := _step_def("hex10")
	var goal := int(step["target"])
	assert_string_contains(str(step["text"]), str(goal))
	for i: int in goal - 1:
		GameState.orbit.hexes_paid[str(i)] = true
	GameState.stats.hexes_cleaned = goal - 1
	GameState.currencies.cubes = BigNum.from_float(0.75)
	var yard: CleanYard = autofree(CleanYard.new())
	var ob: Objectives = autofree(Objectives.new())
	yard.objectives = ob
	ob.world = yard
	ob.chain = [step]
	ob.revealed = true
	var card: ObjectiveCard = add_child_autofree(ObjectiveCard.new())
	card.set_process(false)
	card.bind(ob)
	card.modulate.a = 0.2
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = yard
	orbit.globe = autofree(OrbitPlanet.new())
	var grid := SphereGrid.for_hex_size(2, 10.0)
	orbit.globe.cells = SphereCells.new(grid.cell_count())
	orbit.globe.field = SphereField.new(grid, SphereTerrain.new(grid, 17), orbit.globe.cells, 17)
	orbit.globe.field.hex_total[9] = 2.0
	var report := {"bonus": 0.0}
	orbit.on_hex_clean(9, quiet, report)
	assert_almost_eq(float(report.bonus), 20.5, 0.001)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 21.25, 0.001)
	# Another crew may finish a block before the next objective poll.
	orbit.on_hex_clean(10, true)
	var balance := GameState.get_currency("cubes").to_float()
	ob.complete()
	assert_true(card._busy)
	assert_eq(card._title.text, tr("Milestone: %d hexes clean!") % goal)
	assert_eq(card._count.text, "+21 " + Currencies.local_unit())
	assert_eq(card._pic.kind, Currencies.local_icon())
	assert_null(ob.clear_receipt)
	assert_eq(GameState.get_currency("cubes").to_float(), balance, "the card only reports the deposit")
	GameState.orbit = saved_orbit
	GameState._income_log = saved_income
	PlanetCfg.current = planet


func test_why_line_waits_while_a_menu_is_open() -> void:
	var w: World = _world()
	var o: Objectives = _objectives(w, [{"id": "power", "text": "Burn 3 bales", "desc": "Press {cube} for a bale.", "type": "stat", "key": "cubes_cashed", "target": 3}])
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	card.set_process(false)
	card.bind(o)
	w.modal = true
	card._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(card._why.visible, "bought at the bench: the why line is still there when the menu closes")
	w.modal = false
	card._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(card._why.visible, "keep the direction after closing the menu")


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


func test_full_chest_words_stop_once_bales_are_known() -> void:
	var o: Objectives = _objectives(_world(), [])
	var at := Node3D.new()
	add_child_autofree(at)
	var was: Variant = GameState.stats.get("cubes_made", 0)
	GameState.stats["cubes_made"] = Objectives.BALES_LEARNT - 1
	o._full_cue(at, "Your chest is full.", true)
	assert_eq(o.full_floats, 1)
	GameState.stats["cubes_made"] = Objectives.BALES_LEARNT
	o._full_float_t = 0.0
	o._full_cue(at, "Your chest is full.", true)
	assert_eq(o.full_floats, 1, "no more words")
	assert_gt(o._full_float_t, 0.0, "the sound keeps its gap")
	o._full_float_t = 0.0
	o._full_cue(at, "Your chest is full. Bring it to the bin.", false)
	assert_eq(o.full_floats, 2, "where the bale key does not help, the words stay")
	GameState.stats["cubes_made"] = was


## Lines floated since index `i0` of the pool.
func _floated(i0: int) -> int:
	return wrapi(Vfx._text_idx - i0, 0, Vfx._texts.size())


func _line_gone() -> void:
	var until: int = Time.get_ticks_msec() + int(Vfx.LINE_S * 1000.0) + 200
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func test_full_chest_text_and_the_scoop_hint_take_turns() -> void:
	var saved := GameState.upgrades
	var hint_t := Pace._hint_t
	GameState.upgrades = {Pace.UP_BALER: 1}
	var w: World = _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	lumi.compartment.fill = lumi.capacity()
	var o: Objectives = _objectives(w, [])
	Pace._hint_t = -5000
	assert_true(Pace.press_ready(lumi, null), "the scoop has its own line for a full chest")
	var i0: int = Vfx._text_idx
	o._bale_reminder(0.1)
	var hinted: bool = Pace.press_hint(lumi, null)  # the same frame
	assert_eq(_floated(i0), 1, "both true at once: one line over Lumi")
	assert_eq(o.full_floats, 1)
	assert_false(hinted)
	await _line_gone()
	assert_true(Pace.press_hint(lumi, null), "the scoop's hint comes once the line is gone")
	assert_eq(_floated(i0), 2)
	o._full_float_t = 0.0
	o._bale_nag_t = 0.0
	o._bale_reminder(0.1)
	assert_eq(_floated(i0), 2, "the other way round: the reminder waits for the hint")
	await _line_gone()
	o._bale_nag_t = 0.0
	o._bale_reminder(0.1)
	assert_eq(_floated(i0), 3, "and comes back later")
	Pace._hint_t = hint_t
	GameState.upgrades = saved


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
	assert_eq(Objectives.nearest_trash_hex(f, Vector3.ZERO, 14, null, {0: true, 2: true}), -1, "the adjacent yard cannot advance this cleanup")
	assert_eq(Objectives.nearest_trash_hex(f, Vector3.ZERO, 14, null, {1: true}), 1, "a local piece still gets a beam")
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


func test_goals_that_need_a_build_first_point_at_its_row() -> void:
	var w: World = _world()
	w.set("hub", autofree(Hub.new()))
	var o: Objectives = _objectives(w, [])
	GameState.world.erase("hub_scrubbers")
	GameState.flags.erase("research")
	assert_eq(o.step_target({"id": "air_1k", "type": "stat", "key": "air_filtered", "target": 1000, "_goal": 0}).get("row"), ["build", "air_scrubber"])
	var recycle: Dictionary = {"id": "recycle_5", "type": "stat", "key": "bales_recycled", "target": 5, "_goal": 0}
	assert_eq(o.step_target(recycle).get("row"), ["research", "recycler"], "the plans first: the Build list has no Recycler yet")
	GameState.flags["research"] = {"done": ["recycler"]}
	assert_eq(o.step_target(recycle).get("row"), ["patch", "recycler"])


# --- C: the calm nudge -------------------------------------------------------------------------------

func _tick(o: Objectives, seconds: float) -> void:
	var n: int = int(seconds / Objectives.REFRESH_S)
	for i: int in n:
		o._nudge_tick(Objectives.REFRESH_S, o.current())


func test_nudge_after_a_still_minute_and_not_again_soon() -> void:
	var w: World = _world()
	var o: Objectives = _objectives(w, [{"id": "power", "text": "Burn 3 bales", "desc": "Press {cube} for a bale.", "type": "stat", "key": "cubes_cashed", "target": 3}])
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
	var o: Objectives = _objectives(w, [{"id": "power", "text": "Burn 3 bales", "desc": "d", "type": "stat", "key": "cubes_cashed", "target": 3}])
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


func test_nudge_keeps_the_why_and_swells_the_beam() -> void:
	var w: World = _world()
	var o: Objectives = _objectives(w, [{"id": "power", "text": "Burn 3 bales", "desc": "Press {cube} for a bale.", "type": "stat", "key": "cubes_cashed", "target": 3}])
	o.waypoint = Waypoint.new()
	add_child_autofree(o.waypoint)
	o.waypoint.set_process(false)
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	card.set_process(false)
	card.bind(o)
	card._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(card._why.visible, "keep the instruction before a nudge")
	_tick(o, Objectives.NUDGE_S + 1.0)
	card._process(0.1)
	assert_true(card._why.visible, "the nudge leaves it in place")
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
	assert_eq(line, tr("Scoop electronics and metal to find Parts."), "the hint says how to get parts: '%s'" % line)
	assert_false(o.situation_price, "it is a hint, not the price sentence the chips replace")


# --- D ------------------------------------------------------------------------------------------------

func test_baler_before_first_dump_retires_both_bin_lessons_on_load() -> void:
	var saved: Dictionary = GameState.upgrades
	GameState.upgrades = {}
	var w := _world()
	GameState.flags["tutorial_step"] = 2
	GameState.stats["junk_scooped"] = 15.0
	var t := Tutorial.new()
	t.world = w
	w.add_child(t)
	t._process(0.25)
	assert_eq(t.step_id(), "dump", "loose loads still go to the bin")
	w.goals.absorb()
	assert_eq(w.goals.chain[w.goals.current()[0]]["id"], "dump_1")
	t.free()

	# A save with the press already fitted, even without any lifetime counters.
	GameState.upgrades[Pace.UP_BALER] = 1
	var loaded := Tutorial.new()
	loaded.world = w
	w.add_child(loaded)
	loaded._process(0.25)
	assert_eq(loaded.step_id(), "upgrade")
	loaded._process(0.25)
	assert_true(loaded.done())
	w.goals.absorb()
	assert_eq(w.goals.chain[w.goals.current()[0]]["id"], "upgrade_1")
	assert_false(GameState.stats.has("junk_dumps"))
	GameState.upgrades = saved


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


## The scripted player, 25 Dec 2026: a heavy piece on the way kept the bin silent for five seconds.
func test_the_buzz_of_a_heavy_piece_does_not_hold_back_the_line_at_the_bin() -> void:
	var saved := GameState.upgrades
	var was: Array = [Pace._hint_t, Pace._buzz_t, Pace.heavy_at, Pace.heavy_need, Pace.heavy_hex, JunkCube.planet_radius]
	GameState.upgrades = {Pace.UP_BALER: 1}
	JunkCube.planet_radius = 0.0
	var field := HexField.new(3, 3.2, 99)
	field.generate(Economy.junk_ids.map(func(id: String) -> Variant: return Economy.junk_types[id]))
	field.piece_size.resize(field.piece_count())
	field.piece_size.fill(Pace.SIZE_LARGE)
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	lumi.position = Vector3(0, 10, 0)
	lumi.compartment.fill = lumi.capacity() * 0.7
	Pace._hint_t = -5000
	Pace._buzz_t = -5000
	Pace.heavy_hint(lumi, field, field.piece_pos[0] + Vector3(0, 0, 1), Vector3.FORWARD, 3.0, 3.0)
	var buzzed: int = Pace._buzz_t
	assert_gt(buzzed, -5000, "it is too heavy")
	var i0: int = Vfx._text_idx
	Pace.bin_refused_hint(lumi, lumi.global_position)
	assert_eq(_floated(i0), 1, "the bin says at once what to do")
	Pace._buzz_t = -5000
	Pace.heavy_hint(lumi, field, field.piece_pos[0] + Vector3(0, 0, 1), Vector3.FORWARD, 3.0, 3.0)
	assert_eq(Pace._buzz_t, -5000, "and no buzz right after a line")
	GameState.upgrades = saved
	Pace._hint_t = was[0]
	Pace._buzz_t = was[1]
	Pace.heavy_at = was[2]
	Pace.heavy_need = was[3]
	Pace.heavy_hex = was[4]
	JunkCube.planet_radius = was[5]


func test_new_stack_slot_is_optional_and_keeps_the_scale_marked() -> void:
	var original := GameState.upgrades
	GameState.upgrades = {"baler": 1, "carry_stack": 1}
	GameState.stats = {"cubes_cashed": 3}
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	w.depot = Node3D.new()
	w.add_child(w.depot)
	w.depot.position = Vector3.RIGHT * 12
	var chain: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var ob := _objectives(w, chain.filter(func(d: Dictionary) -> bool: return d.id == "glim"))
	GameState.currencies = {"parts": BigNum.from_float(50), "cubes": BigNum.zero()}
	lumi.carried.append(autofree(JunkCube.new()))
	var line := tr("Stack another bale or take this one to the scale.")
	assert_eq(Objectives.texts(ob.current())[1], line)
	assert_eq(ob.situation_hint(), line)
	assert_eq(ob.waypoint_target(), w.depot.global_position)
	lumi.carried.append(autofree(JunkCube.new()))
	assert_ne(Objectives.texts(ob.current())[1], line)
	assert_eq(ob.situation_hint(), tr("Carry bales to the scale by the bin for cubes."))
	assert_eq(ob.waypoint_target(), w.depot.global_position)
	GameState.stats.cubes_cashed = 5
	lumi.carried.pop_back()
	assert_eq(ob.situation_hint(), tr("Carry your bale to the scale by the bin."))
	GameState.upgrades = original


func test_first_bay_and_hire_follow_a_stack_to_the_scale_after_an_optional_purchase(job: String = use_parameters(["bench2", "robot", "robot2"])) -> void:
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	w.depot = Node3D.new()
	w.add_child(w.depot)
	w.depot.position = Vector3.RIGHT * 12
	w.fleet = autofree(SphereFleet.new())
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	Glim.set_found()
	GameState.stats = {"hexes_cleaned": 1, "cubes_cashed": 8}
	GameState.flags["signal_tower"] = 1
	GameState.flags["bench_tier"] = 1 if job == "bench2" else 2
	if job in ["robot", "robot2"]:
		Research.grant("salvage_logic")
	if job == "robot2":
		var fleet := w.fleet as SphereFleet
		fleet.crew = autofree(SphereCrew.new())
		fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": 17})
		GameState.stats["hexes_cleaned"] = 3
	var chain: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var ob := _objectives(w, chain.filter(func(d: Dictionary) -> bool: return d.id == job))
	var price := ob.step_price()
	assert_gt(float(price.get("cubes", 0)), 0.0)
	GameState.currencies["parts"] = BigNum.from_float(68)
	GameState.currencies["cubes"] = BigNum.from_float(float(price.cubes) - 4.821)
	var row := ob.bench_row()
	assert_eq(ob.step_target(ob.current()).to, "hex")
	assert_eq(Objectives.texts(ob.current())[1], tr("Carry bales to the scale by the bin for cubes."))
	lumi.carried.append(autofree(JunkCube.new()))
	assert_eq(Objectives.texts(ob.current())[1], tr("Carry your bale to the scale by the bin."))
	lumi.carried.append(autofree(JunkCube.new()))
	assert_eq(ob.current().get("_bay_action"), "sell")
	assert_true(ObjectiveCard.why_stays(ob, ob.current()))
	assert_eq(ob.guide_target(), w.depot.global_position)
	assert_eq(ob.bench_row(), row)
	assert_eq(ob.step_price(), price, "unpaid cargo does not count as cash")
	lumi.carried.clear()
	assert_eq(ob.step_target(ob.current()).to, "hex", "putting the stack down does not pay")
	GameState.currencies["cubes"] = BigNum.from_float(float(price.cubes) + 4.551)
	assert_false(ob.current().has("_bay_action"))
	assert_eq(ob.step_target(ob.current()).to, "bench", "after the sale, return to the build or hire")
	assert_eq(ob.bench_row(), row)
	# A fresh bale still takes priority over opening a fully funded station.
	lumi.carried.append(autofree(JunkCube.new()))
	assert_eq(ob.current().get("_bay_action"), "sell", job)
	assert_eq(ob.guide_target(), w.depot.global_position, job)
	assert_eq(ob.bench_row(), row)
	assert_eq(ob.step_price(), price)
	lumi.carried.clear()
	assert_eq(ob.step_target(ob.current()).to, "bench")
	GameState.currencies["parts"] = BigNum.zero()
	lumi.carried.append(autofree(JunkCube.new()))
	assert_eq(ob.current().get("_bay_action"), "save", "more cube sales cannot pay the Parts bill")
	PlanetCfg.current = planet


func test_early_purchases_keep_their_row_until_the_last_bale_sells(job: String = use_parameters(["tower", "glim", "haul", "base2"])) -> void:
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	GameState.stats = {"hexes_cleaned": 10, "cubes_cashed": 8}
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	w.depot = Node3D.new()
	w.add_child(w.depot)
	w.depot.position = Vector3.LEFT * 12
	w.hub = autofree(Hub.new())
	w.hub.data = Economy.read_json("res://data/hub.json")
	var fleet := autofree(SphereFleet.new()) as SphereFleet
	w.fleet = fleet
	fleet.crew = autofree(SphereCrew.new())
	var chain: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var ob := _objectives(w, chain.filter(func(d: Dictionary) -> bool: return d.id == job))
	if job == "haul":
		Glim.set_found()
		Research.grant("salvage_logic")
		GameState.flags["bench_tier"] = 2
		lumi.carried.append(autofree(JunkCube.new()))
		assert_eq(ob.step_target(ob.current()).to, "hex", "the driver still needs plans")
		Research.unlock_story("haul_rig")
		lumi.carried.clear()
	var price := ob.step_price()
	assert_gt(float(price.get("cubes", 0)), 0.0)
	var row := ob.bench_row()
	GameState.currencies = {"parts": BigNum.from_float(price.get("parts", 0)), "cubes": BigNum.from_float(price.cubes - 1)}
	lumi.carried.append(autofree(JunkCube.new()))
	lumi.carried.append(autofree(JunkCube.new()))
	assert_eq(ob.waypoint_target(), w.depot.global_position, job)
	GameState.currencies.cubes = BigNum.from_float(price.cubes)
	lumi.carried.pop_back()
	assert_eq(ob.waypoint_target(), w.depot.global_position, "the first sale covers the bill but E still drops")
	var heavy := [Pace.heavy_at, Pace.heavy_need]
	Pace.heavy_at = Time.get_ticks_msec()
	Pace.heavy_need = 2
	ob.situation = ob.situation_hint()
	assert_eq(ob.situation_kind, "bale")
	assert_eq(ob.situation_to, "depot")
	assert_eq(ob.waypoint_target(), w.depot.global_position, "nearby heavy scrap cannot interrupt the last sale")
	Pace.heavy_at = heavy[0]
	Pace.heavy_need = heavy[1]
	assert_true(ObjectiveCard.why_stays(ob, ob.current()))
	assert_eq(Objectives.texts(ob.current())[1], tr("Carry your bale to the scale by the bin."))
	assert_eq(ob.bench_row(), row)
	assert_eq(ob.step_price(), price)
	lumi.carried.clear()
	ob.situation = ob.situation_hint()
	assert_ne(ob.situation_to, "depot")
	assert_eq(ob.step_target(ob.current()).to, "bench")
	assert_false(ob.current().has("_bay_action"))
	assert_eq(ob.bench_row(), row)
	PlanetCfg.current = planet


class HireYard extends World:
	var interactables := Interactables.new()

	func interact_prompt(p: Patch) -> String:
		return interactables.prompt(p.global_position, p.prompt_bill)

	func try_interact(p: Patch) -> void:
		interactables.try_use(p.global_position)


class HireBay extends BotBay:
	var opened := false

	func open() -> void:
		opened = true


class HireVisitor extends Lumi:
	func place_top_cube() -> void:
		carried.pop_back() # Exercise input priority without animating the drop.


func test_first_hire_budget_warns_on_junos_upgrades_and_clears_with_spare_cubes() -> void:
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	Glim.set_found()
	Research.grant("salvage_logic")
	GameState.flags["bench_tier"] = 2
	GameState.stats = {"hexes_cleaned": 1, "cubes_cashed": 8}
	var w := _world()
	w.fleet = autofree(SphereFleet.new())
	var chain: Array = Economy.read_json(Objectives.PATH)["objectives"]
	w.objectives = _objectives(w, chain.filter(func(d: Dictionary) -> bool: return d.id == "robot"))
	GameState.currencies["parts"] = BigNum.from_float(40)
	var kit := float(w.objectives.step_price().cubes)
	var note := tr("After buying, you’ll need %s more for Scoopie.")
	for extra: int in [0, 60, 90]:
		GameState.currencies["cubes"] = BigNum.from_float(kit + extra)
		var found := 0
		for row: Dictionary in BenchLists.upgrades(w):
			if row.id not in ["glim_scan", "glim_light"]:
				continue
			found += 1
			assert_eq(row.state, "ready")
			var gap := float(row.price.cubes) - extra
			if gap > 0:
				assert_true(row.desc.contains(note % Currencies.local_amount(gap)), row.id)
			else:
				assert_false(row.desc.contains("Scoopie"), row.id)
		assert_eq(found, 2)
	PlanetCfg.current = planet


func test_funded_first_scoopie_waits_for_empty_hands_before_marking_the_bay() -> void:
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	Glim.set_found()
	Research.grant("salvage_logic")
	GameState.flags["bench_tier"] = 2
	GameState.stats["cubes_cashed"] = 8 # The ordinary scale lesson has ended.
	var w := HireYard.new()
	add_child_autofree(w)
	w.add_child(w.interactables)
	w.fleet = autofree(SphereFleet.new())
	w.depot = Node3D.new()
	w.add_child(w.depot)
	w.depot.position = Vector3.LEFT * 12
	var bay := HireBay.new()
	w.add_child(bay)
	bay.setup(w)
	var lumi := HireVisitor.new()
	w.add_child(lumi)
	lumi.world = w
	w.patch = lumi
	lumi.position = bay.stand_point()
	var controls := FeelProbe.FeelInput.new()
	lumi.input = controls
	var chain: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var ob := _objectives(w, chain.filter(func(d: Dictionary) -> bool: return d.id == "robot"))
	var price := ob.step_price()
	GameState.currencies = {"cubes": BigNum.from_float(price.cubes), "parts": BigNum.from_float(price.parts)}
	var row := ob.bench_row()
	lumi.carried.append(autofree(JunkCube.new()))
	lumi.carried.append(autofree(JunkCube.new()))
	assert_eq(ob.guide_target(), w.depot.global_position)
	assert_eq(ob.bench_row(), row)
	assert_eq(ob.step_price(), price)
	controls.interact = true
	lumi._handle_interact()
	assert_true(bay.opened, "a deliberate stop at the console can open the Bay before selling")
	assert_eq(lumi.carried.size(), 2)
	assert_eq(ob.guide_target(), w.depot.global_position, "the delivery remains the next job")
	bay.opened = false
	lumi.position += Vector3.RIGHT * 2.0
	controls.interact = true
	lumi._handle_interact()
	assert_false(bay.opened, "outside the center, interact still places the top bale")
	assert_eq(lumi.carried.size(), 1)
	lumi.position = bay.stand_point()
	assert_eq(Objectives.texts(ob.current())[1], tr("Carry your bale to the scale by the bin."))
	assert_eq(ob.guide_target(), w.depot.global_position)
	lumi.carried.clear()
	assert_eq(ob.guide_target(), bay.stand_point())
	assert_false(ob.current().has("_bay_action"))
	controls.interact = true
	lumi._handle_interact()
	assert_true(bay.opened, "the same button can now open the marked Bay")
	PlanetCfg.current = planet


func test_recycler_pays_the_last_bridge_part_between_guide_updates() -> void:
	var previous := Bellford.inst
	var w := _world()
	w.patch = Lumi.new()
	w.add_child(w.patch)
	w.patch.position = Vector3.UP * 1840.0
	var town: Bellford = autofree(Bellford.new())
	Bellford.inst = town
	town.geo = BellfordRiver.frame(Vector3.UP, 1840.0)
	# [o072] A real Bellford always has its river line (BellfordRiver.carve); the bank checks need it.
	# Lumi stands at the site centre, on the pad's (west) bank, 160 m short of the river.
	town.geo.merge({"N": Vector2.RIGHT, "T": Vector2.DOWN, "D": 160.0, "A": 0.0, "L": 520.0, "hw": 15.0})
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.west_cells = PackedInt32Array([1])
	town.east_cells = PackedInt32Array([2])
	town.shares.west = town.west_needed()
	town.bridge = autofree(BellfordBridge.new())
	town.bridge.repair_anchor = Node3D.new()
	w.add_child(town.bridge.repair_anchor)
	town.bridge.repair_anchor.position = w.patch.position + Vector3.RIGHT * 10
	GameState.currencies.parts = BigNum.from_float(town.cost().parts - 1)
	GameState.flags.onboard_brief = true
	var o := Objectives.new()
	o.world = w
	w.add_child(o)
	o.chain = [{"id": "hub_fly_2", "walk_to": 2}]
	o.step = 0
	o._process(0.016)
	var card := ObjectiveCard.new()
	w.add_child(card)
	card.bind(o)
	card._process(0.016)
	assert_true(card._hint.visible and card._chips.visible)
	assert_eq(o.step_target(o.current()).to, "hex")
	var recycler: Recycler = autofree(Recycler.new())
	var bale := JunkCube.create(BigNum.zero(), {"fill": 1.0})
	w.add_child(bale)
	recycler.recycle(bale)
	# The HUD can draw before Objectives gets its next process callback.
	card._process(0.016)
	assert_false(card._hint.visible)
	assert_true(card._why.visible and card._reward_row.visible)
	assert_eq(o.step_target(o.current()).pos, Bellford.repair_spot())
	o._process(0.016)
	assert_true(o.waypoint.points_to(Bellford.repair_spot()))
	assert_false(Bellford.bridge_fixed(), "the player still chooses when to pay")
	Bellford.inst = previous


func test_workshop_only_suggests_salvage_that_can_actually_pay_parts() -> void:
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	w.hub = autofree(Hub.new())
	w.hub.data = Economy.read_json("res://data/hub.json")
	w.fleet = autofree(SphereFleet.new())
	w.fleet.crew = autofree(SphereCrew.new())
	w.fleet.crew.units.append({"mode": "to_depot", "role": "haul"})
	var f := _field([Pace.SIZE_SMALL])
	f.piece_type.append(Economy.junk_ids.find("metal"))
	w.field = f
	lumi.position = f.centers[0]
	var o := _objectives(w, [{"id": "base2", "text": "Workshop", "type": "hub_level", "target": 2}])
	GameState.currencies["parts"] = BigNum.zero()
	GameState.currencies["cubes"] = BigNum.zero()
	assert_string_contains(o.situation_hint(), "metal", "the crew sells bales, Lumi can salvage Parts")
	w.fleet.crew.units[0]["mode"] = "idle"
	assert_eq(o.situation_hint(), "")
	GameState.currencies["cubes"] = BigNum.from_float(o.step_price()["cubes"])
	assert_eq(o.situation_hint(), tr("Scoop up scrap metal for Parts."), "no credit for an idle hauler")
	GameState.currencies["cubes"] = BigNum.zero()
	w.fleet.crew.units[0]["mode"] = "to_bale"
	f.locked[0] = true
	assert_eq(o.situation_hint(), "")
	f.locked.clear()
	var rate: float = w.hub.data["materials"]["metal"]["per_unit"]
	w.hub.data["materials"]["metal"]["per_unit"] = 0.0
	assert_eq(o.situation_hint(), "")
	w.hub.data["materials"]["metal"]["per_unit"] = rate
	f.piece_alive[0] = 0
	assert_eq(o.situation_hint(), "")
	GameState.currencies["parts"] = BigNum.from_float(o.step_price()["parts"])
	GameState.currencies["cubes"] = BigNum.from_float(o.step_price()["cubes"])
	assert_eq(o.situation_hint(), "")
	assert_eq(o.step_target(o.current())["to"], "bench")


func _check_scan_bindings(juno: GlimDirector, o: Objectives) -> void:
	var old_pad := Settings.last_input_pad
	var old := InputMap.action_get_events("open_juno")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_MIDDLE
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.0
	InputMap.action_erase_events("open_juno")
	assert_ne(juno.guide.next_cue(o).get("id", ""), "base2/metal", "never ask to tap an unbound control")
	InputMap.action_add_event("open_juno", mouse)
	InputMap.action_add_event("open_juno", trigger)
	for pad: bool in [false, true]:
		Settings.last_input_pad = pad
		var button := PadGlyphs.event_name(trigger) if pad else Settings.event_label(mouse)
		var tip := juno.guide.next_cue(o)
		assert_eq(tip.get("id"), "base2/metal")
		assert_string_contains(tip.get("text", ""), button)
	InputMap.action_erase_events("open_juno")
	for ev: InputEvent in old:
		InputMap.action_add_event("open_juno", ev)
	Settings.last_input_pad = old_pad


class LandingFleet extends SphereFleet:
	func here_hub() -> int:
		return crew.hub_cell


func test_manual_scan_marks_only_liftable_metal_while_saving_for_parts(job: String = use_parameters(["base2", "bench2", "haul", "hex10", "wend_repair"])) -> void:
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	w.hub = autofree(Hub.new())
	w.hub.data = Economy.read_json("res://data/hub.json")
	var f := _field([Pace.SIZE_SMALL, Pace.SIZE_LARGE, Pace.SIZE_SMALL, Pace.SIZE_SMALL])
	f.centers[0] = Vector3.ZERO
	f.axial_to_id[Vector2i.ZERO] = 0
	f.hex_pieces[0] = PackedInt32Array([0, 1, 2])
	f.hex_pieces[1].clear()
	f.hex_pieces[2].clear()
	var metal := Economy.junk_ids.find("metal")
	for pid: int in 4:
		f.piece_type.append(Economy.junk_ids.find("paper") if pid == 2 else metal)
		if pid < 3:
			f.piece_pos[pid] = Vector3.RIGHT * (pid + 1)
			f.piece_hex[pid] = 0
	w.field = f
	var old := [GameState.upgrades, PlanetCfg.current]
	GameState.upgrades = {}
	PlanetCfg.current = "verdance"
	GameState.currencies["parts"] = BigNum.zero()
	GameState.currencies["cubes"] = BigNum.zero()
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	GameState.flags["glim_guide"] = {"hello": true, "scan": true, "base2/save": true}
	Glim.set_found()
	GameState.flags["signal_tower"] = 1
	var steps: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var o := _objectives(w, steps.filter(func(d: Dictionary) -> bool: return d.id == job))
	w.objectives = o
	var previous := Bellford.inst
	if job in ["haul", "hex10"]:
		GameState.flags["bench_tier"] = 2
		Research.grant("salvage_logic")
		w.fleet = autofree(LandingFleet.new())
		w.fleet.crew = autofree(SphereCrew.new())
		w.fleet.crew.hub_cell = 17
		if job == "hex10":
			GameState.stats["hexes_cleaned"] = 4
			for i: int in 2:
				w.fleet.crew.units.append({"hub": 17, "type": "scoopie", "role": "clean"})
		assert_eq(o.parts_metal(), -1, "WREN has yet to send plans")
		Research.unlock_story("haul_rig")
	elif job == "bench2":
		GameState.flags["bench_tier"] = 1
		assert_eq(o.parts_metal(), -1, "still requires the first clean block")
		GameState.stats["hexes_cleaned"] = 1
	if job == "wend_repair":
		var town: Bellford = autofree(Bellford.new())
		Bellford.inst = town
		town.geo = BellfordRiver.frame(Vector3.UP, 1840.0)
		o.chain = [{"id": job, "type": "river", "bank": "repair"}]
		GameState.currencies.parts = BigNum.from_float(town.cost().parts - 1)
		assert_eq(o.situation_hint(), tr("Scoop up scrap metal for Parts."))
	elif job == "hex10":
		GameState.currencies.parts = BigNum.from_float(39)
		assert_eq(o.parts_metal(), -1, "the optional hire still needs cubes")
		GameState.currencies.cubes = BigNum.from_float(400)
		assert_true(o.step_price().is_empty(), "the cleanup counter stays visible")
		assert_true(o.current().has("_haul_price"))
	elif job != "base2":
		assert_eq(o.parts_metal(), -1, "the early purchases still need cubes")
		var price := o.step_price()
		assert_true(price.has("cubes") and price.has("parts"))
		GameState.currencies["cubes"] = BigNum.from_float(price.get("cubes", 0))
		GameState.currencies["parts"] = BigNum.from_float(34 if job == "bench2" else 27)
		assert_true(Objectives.parts_only_short(o.step_price()))
	var juno := GlimDirector.new()
	juno.name = "GlimDirector"
	juno.world = w
	juno.bot = autofree(GlimBot.new())
	juno.scan = GlimScan.new()
	juno.scan.field = f
	juno.scan.world = w
	w.add_child(juno)
	w.add_child(juno.scan)
	juno.set_process(false)
	juno.scan.set_process(false)
	var half := lumi.capacity() * 0.5
	lumi.compartment.add("paper", half)
	lumi.compartment.reserve(half)
	assert_false(juno.parts_scan_ready(o), "incoming pieces already fill the chest")
	assert_ne(juno.guide.next_cue(o).get("id", ""), "base2/metal")
	assert_eq(juno.do_scan(), 3)
	assert_eq(juno.scan._metal.count(1), 0)
	for frame: int in 100:
		juno.scan._process(0.1)
		if not juno.scan.active():
			break
	juno._cooldown = 0.0
	lumi.compartment.pending = 0.0
	assert_true(juno.parts_scan_ready(o), "a half-full chest can still pick up metal")
	_check_scan_bindings(juno, o)
	var cue := juno.guide.next_cue(o)
	assert_eq(cue.get("id"), "base2/metal", "a general saving tip does not preempt the active option")
	assert_string_contains(cue.get("text", ""), Settings.glyph("open_juno"))
	GameState.flags["glim_guide"]["base2/metal"] = true
	assert_ne(juno.guide.next_cue(o).get("id", ""), "base2/metal", "one introduction is enough")
	if job == "base2":
		assert_true(juno.guide.next_cue(o).is_empty())
	GameState.flags["glim_guide"].erase("base2/metal")
	assert_eq(o.step_target(o.current()).to, "hex")
	juno._cooldown = 1.0
	assert_false(juno.parts_scan_ready(o))
	juno._cooldown = 0.0
	f.locked[0] = true
	assert_false(juno.parts_scan_ready(o), "metal in a different block is outside the first scanner")
	f.locked.clear()
	f.piece_alive[0] = 0
	assert_false(juno.parts_scan_ready(o), "the only metal left here is too large")
	f.piece_alive[0] = 1
	assert_true(juno.parts_scan_ready(o))
	var before := GameState.get_currency("parts").to_float()
	assert_eq(juno.do_scan(), 3)
	assert_eq(juno.scan._metal, PackedByteArray([1, 0, 0]))
	assert_eq(juno.scan.last_big, 1)
	for tick: int in 10:
		juno.scan._process(0.1)
	assert_eq(juno.scan._mm.visible_instance_count, 4, "one diamond plus the heavy and ordinary chevrons")
	f.piece_alive[0] = 0
	juno.scan._process(0.1)
	assert_eq(juno.scan._mm.visible_instance_count, 2, "both halves leave with the collected piece")
	f.piece_alive[0] = 1
	assert_eq(juno.do_scan(false), 3)
	assert_eq(juno.scan._metal.count(1), 0, "an automatic scan keeps ordinary marks")
	assert_eq(GameState.get_currency("parts").to_float(), before, "only scooping the piece earns Parts")
	GameState.currencies["parts"] = w.fleet.build_parts("haulbug") if job == "hex10" else BigNum.from_float(o.step_price().parts)
	assert_eq(juno.do_scan(), 3)
	assert_eq(juno.scan._metal.count(1), 0, "stop as soon as the Parts are covered")
	Bellford.inst = previous
	GameState.upgrades = old[0]
	PlanetCfg.current = old[1]


func test_workshop_scan_keeps_the_piece_budget_in_a_dense_block() -> void:
	var size := GlimScan.MAX_MARKERS + 1
	var sizes := []
	sizes.resize(size)
	sizes.fill(Pace.SIZE_SMALL)
	var f := _field(sizes)
	f.hex_pieces[0] = PackedInt32Array(range(size))
	f.piece_pos.fill(Vector3.RIGHT)
	f.piece_type.resize(size)
	f.piece_type.fill(0)
	f.piece_type[-1] = 1
	var scan := GlimScan.new()
	scan.field = f
	add_child_autofree(scan)
	var block: Array[int] = [0]
	assert_false(scan.can_mark_metal(block, 1), "never suggest metal beyond the marker budget")
	f.piece_alive[0] = 0
	assert_true(scan.can_mark_metal(block, 1), "a pickup makes room for the final piece")
	f.piece_type.fill(1)
	assert_eq(scan.pulse(Vector3.ZERO, block, 1), GlimScan.MAX_MARKERS)
	for tick: int in 5:
		scan._process(0.1)
	assert_eq(scan._mm.visible_instance_count, GlimScan.MAX_MARKERS * 2, "both halves of every diamond fit")


func test_each_base_name_appears_once_even_when_the_minimal_hud_fades() -> void:
	var w := _world()
	w.field = _field([1])
	w.field.hex_hub[0] = 1
	var lumi := Lumi.new()
	w.add_child(lumi)
	lumi._focus_hex = 0
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	hud.patch = lumi
	w.add_child(hud)
	hud.world = w
	var entries := HubPlan.entries("verdance")
	for i: int in HubPlan.main_total("verdance"):
		w.district_name = HubPlan.hub_name("verdance", int(entries[i]["site"]))
		var here := w.district_name.to_upper()
		hud._set_row(hud._field_label, hud._field_value, tr("%s   %d%% CLEAN") % [here, 2])
		hud._district_card.visible = true
		hud._district_card.modulate.a = 1.0
		for minimal: bool in [false, true]:
			hud._update_context(1.0, minimal)
			assert_eq(hud._context.text, "", "%s is already shown in the corner" % here)
		hud._district_card.modulate.a = 0.0
		hud._update_context(1.0, true)
		assert_eq(hud._context.text, tr("%s  BASE") % here)
		assert_gt(hud._context.modulate.a, 0.1)
	hud._district_card.modulate.a = 1.0
	hud._field_label.text = "VERDANCE"
	assert_ne(hud._ground_line(), "", "a planet alone cannot identify the base")
	w.field.hex_hub[0] = 0
	assert_eq(hud._ground_line(), tr("HEX  %d%% CLEAN") % 0, "keep the working hex readout")


func test_cleaning_and_regrowth_share_the_dock() -> void:
	var was := AutoGrow.force
	AutoGrow.force = 1
	var w := _world()
	w.field = _field([1])
	w.field.hex_left[0] = 0.25
	w.hex_levels = autofree(HexLevels.new())
	w.hex_levels.cfg = Economy.read_json("res://data/hex_levels.json")
	var lumi := Lumi.new()
	w.add_child(lumi)
	lumi._focus_hex = 0
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	hud.patch = lumi
	w.add_child(hud)
	hud.world = w
	hud._update_context(1.0, false)
	assert_eq(hud.hotbar.ground_status, tr("HEX  %d%% CLEAN") % 75)
	w.field.hex_left[0] = 1.0
	hud._update_context(1.0, true)
	assert_eq(hud.hotbar.ground_status, tr("HEX  %d%% CLEAN") % 0)
	assert_false(hud.hotbar.ground_clean)
	assert_eq(hud._context.text, "", "no second text above the dock")
	w.field.hex_clean[0] = 1
	w.hex_levels.levels[0] = 3
	w.hex_levels._ring_n[0] = 12
	hud._update_context(1.0, true)
	assert_eq(hud.hotbar.ground_status, tr("Blooming"))
	assert_true(hud.hotbar.ground_clean)
	assert_eq(hud._short_level(0), tr("HEX  %s") % tr("Blooming").to_upper())
	AutoGrow.force = was


func test_the_base_name_gives_way_while_scooping_and_running_to_the_bin() -> void:
	var upgrades := GameState.upgrades
	var was := AutoGrow.force
	AutoGrow.force = 1
	GameState.upgrades = {}
	GameState.currencies["parts"] = BigNum.zero()
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var w := _world()
	w.field = _field([1])
	w.field.hex_left[0] = 0.75
	var lumi := Lumi.new()
	w.add_child(lumi)
	lumi._focus_hex = 0
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	hud.patch = lumi
	w.add_child(hud)
	hud.world = w
	lumi.compartment.reserve(3.0)
	hud._update_context(0.5, true)
	assert_eq(hud.hotbar.ground_status, tr("HEX  %d%% CLEAN") % 25, "keep cleaning progress while scooping")
	lumi.compartment.add("metal", 3.0)
	w.field.hex_hub[0] = 1
	w.district_name = "Landing Yard"
	hud._district_card.visible = false
	hud._update_context(0.5, true)
	assert_eq(hud._context.text, "", "keep the bin run clear of the base name")
	hud._update_context(0.5, false)
	assert_eq(hud._context.text, tr("%s  BASE") % "LANDING YARD", "the full HUD keeps it")
	GameState.upgrades = upgrades
	AutoGrow.force = was


func test_720p_press_key_shares_space_with_radio_and_gives_way_to_a_prompt() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	add_child_autofree(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.make_current()
	var lumi := Lumi.new()
	view.add_child(lumi)
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	hud.patch = lumi
	view.add_child(hud)
	var ob: Objectives = autofree(Objectives.new())
	hud.goals.objective.objectives = ob
	var speech := Subtitles.new()
	speech.process_mode = Node.PROCESS_MODE_DISABLED
	view.add_child(speech)
	await get_tree().process_frame
	# The occupied regions in the 720p play view, with both WREN and music.
	speech._phase = 2
	speech._cur = {"text": "Watch your red lamp."}
	var bubble := speech.pill()
	bubble.visible = true
	bubble.modulate.a = 1.0
	var canvas := Vector2(view.size)
	bubble.size = Vector2(Subtitles.radio_width(canvas.x), 72)
	hud.now_playing.visible = true
	var deck := preload("res://ui/now_playing.gd").placement(canvas)
	hud.now_playing.size = deck.size
	hud.now_playing.global_position = deck.position
	bubble.global_position = Subtitles.message_with_music(canvas, Subtitles.radio_origin(canvas, bubble.size), bubble.size, deck)
	var upgrades := GameState.upgrades
	GameState.upgrades = {"baler": 1}
	lumi.input = PlayerInput.new()
	lumi.compartment.add("metal", lumi.capacity() * 0.94)
	hud.hotbar.set_hopper(lumi.compartment.fill, lumi.capacity())
	hud.hotbar._perfect_age = 0.0
	hud._refresh_prompt()
	hud.hotbar._process(0.016)
	assert_true(hud.hotbar.press_on_screen())
	# The key and check borrow the interaction line while the radio hides the dock.
	hud._refresh_prompt()
	hud.hotbar._process(0.016)
	var prompt := hud.hotbar.press_prompt
	assert_eq(prompt.text, "")
	assert_true(hud.hotbar.press_on_screen())
	var bounds := prompt.get_global_rect()
	assert_false(bounds.intersects(bubble.get_global_rect()))
	assert_has(hud.guide_panels(), bounds, "keep sale receipts and mission badges off the timed press")
	var frame := Rect2(Vector2.ZERO, canvas).grow(-Waypoint.EDGE_INSET)
	var badge := Waypoint.Badge.clear_position(bounds.get_center(), frame, hud.guide_panels())
	assert_true(badge.is_finite())
	assert_false(bounds.grow(Waypoint.EDGE_INSET).has_point(badge))
	hud.now_playing.global_position = bounds.get_center() - deck.size * 0.5
	hud.hotbar._process(0.016)
	assert_false(prompt.press_painter.is_valid(), "keep the timed key clear of the music controls")
	hud.now_playing.global_position = deck.position
	hud.hotbar._process(0.016)
	assert_true(hud.hotbar.press_on_screen())
	for kind: String in [tr("E   Open the workbench"), "shard"]:
		lumi.prompt = kind
		hud._refresh_prompt()
		hud.hotbar._process(0.016)
		assert_false(prompt.press_painter.is_valid(), "the interaction takes priority")
		assert_eq(prompt.text, hud._prompt_text(kind))
		assert_has(hud.guide_panels(), prompt.get_global_rect())
		hud.hotbar._process(1.1)
		assert_false(hud.hotbar.press_on_screen())
	lumi.prompt = ""
	hud._refresh_prompt()
	hud.hotbar._process(0.016)
	assert_true(hud.hotbar.press_on_screen(), "the same load still has visible cue time left")
	hud.hotbar._process(1.01)
	assert_false(hud.hotbar.press_on_screen(), "one visible second is enough")
	lumi.compartment.take_all()
	hud.hotbar.set_hopper(0, lumi.capacity())
	hud.hotbar._process(0.016)
	assert_false(hud.guide_panels().has(prompt.get_global_rect()), "a free prompt line releases its space")
	GameState.upgrades = upgrades


func test_local_and_field_salvage_each_count_once_towards_streak() -> void:
	var w := _world()
	w.events = autofree(WorldEvents.new())
	w.events.streak = Streak.new()
	var lumi := Lumi.new()
	lumi.world = w
	w.add_child(lumi)
	lumi._reserve_piece(0.5)
	lumi._reserve_piece(1.0, 42)
	assert_eq(lumi.compartment.pending, 1.5)
	assert_eq(w.events.streak.points, 2.0)


func test_quay_save_marks_the_piece_swept_only_when_it_reaches_the_chest() -> void:
	const Quay = preload("res://planet/sites/quay_salvage.gd")
	var swept := {}
	for id: int in range(1, Quay.SCRAPS.size()):
		swept[str(id)] = true
	GameState.flags[Quay.SWEPT] = swept
	var w := World.new()
	add_child_autofree(w)
	var deck := Quay.new()
	w.add_child(deck)
	assert_true(deck.is_in_group("local_salvage"))
	var lumi := Patch.new()
	lumi.world = w
	w.add_child(lumi)
	lumi.set_physics_process(false)
	var row: Array = Quay.SCRAPS[0]
	lumi.position = Vector3(row[1], 0.0, row[2] + Patch.SCOOP_AHEAD + 0.2)
	assert_true(lumi._take_local_salvage())
	assert_false(deck.is_in_group("local_salvage"), "a cleared deck leaves the targeting path")
	var volume := lumi.compartment.pending
	assert_gt(volume, 0.0)
	assert_false(lumi._take_local_salvage(), "a second beam cannot take the same piece")
	assert_eq(lumi.to_dict()["compartment"]["fill"], 0.0)
	assert_false(swept.has("0"), "reloading mid-flight puts the piece back on the deck")
	await get_tree().create_timer(0.6, false).timeout
	assert_eq(lumi.to_dict()["compartment"]["fill"], volume)
	assert_true(swept.has("0"), "a saved chestful cannot also respawn on the deck")
	var restored := Quay.new()
	w.add_child(restored)
	assert_false(restored.is_in_group("local_salvage"), "a cleared deck stays out on Continue")


func test_quay_pickups_before_bench_repair_count_towards_checklist() -> void:
	var w := _world()
	var t := Tutorial.new()
	t.world = w
	w.add_child(t)
	for i: int in 3:
		EventBus.junk_scooped.emit("metal", Vector3.ZERO)
	assert_eq(t.step_id(), "repair")
	t._advance()
	assert_eq(t.step_progress()[1], "3 / 8")
	assert_eq(GameState.flags["tutorial_count"], 3)
	for i: int in 5:
		EventBus.junk_scooped.emit("metal", Vector3.ZERO)
	assert_eq(t.step_id(), "dump")


func test_full_chest_at_bench_repair_goes_straight_to_bin() -> void:
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	lumi.compartment.fill = lumi.capacity()
	var t := Tutorial.new()
	t.world = w
	w.add_child(t)
	t._advance()
	assert_eq(t.step_id(), "dump")
	assert_eq(GameState.flags["tutorial_count"], 0)


func test_aggregate_cleanup_does_not_pull_lumi_from_a_workable_tile() -> void:
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	w.field = _field([Pace.SIZE_SMALL, Pace.SIZE_SMALL])
	Glim.set_found()
	GameState.stats["hexes_cleaned"] = 8
	var o := _objectives(w, [{"id": "hex10", "type": "stat", "key": "hexes_cleaned", "target": 10}])
	o.target_hex = 0
	lumi.position = w.field.hex_center(1)
	assert_null(o.waypoint_target())
	assert_null(o.guide_target())
	lumi.position = Vector3.ZERO
	assert_eq(o.waypoint_target(), w.field.hex_center(0))
	assert_eq(o.guide_target(), w.field.hex_center(0))


func test_juno_lights_a_stable_sweep_in_the_outline_without_moving_the_sky_beacon() -> void:
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	var f := _field([Pace.SIZE_SMALL, Pace.SIZE_SMALL])
	w.field = f
	f.piece_pos[0] = Vector3(16.0, 0.2, -0.3)
	f.piece_pos[1] = Vector3(12.0, 0.0, 0.0)  # closer, but it belongs to another block
	for pos: Vector3 in [Vector3(16.0, 0.4, 0.3), Vector3(22.0, 0.1, 0.0), Vector3(16.0, 0.2, 2.0)]:
		f.hex_pieces[0].append(f.piece_pos.size())
		f.piece_pos.append(pos)
		f.piece_hex.append(0)
		f.piece_alive.append(1)
		f.piece_size.append(Pace.SIZE_SMALL)
		f.piece_vol.append(1.0)
	Glim.set_found()
	var o := _objectives(w, [{"id": "hex", "type": "stat", "key": "hexes_cleaned", "target": 1}])
	o.target_hex = 0
	assert_eq(o.guide_target(), f.hex_center(0), "from afar Juno keeps the mission's location")
	lumi.position = Vector3.RIGHT * 10.0
	assert_null(o.waypoint_target(), "a local gesture never creates a mission beacon on loose trash")
	var sweep := Vector3.RIGHT * 16.0
	assert_eq(o.guide_target(), sweep, "point at ground between two pieces, away from the empty centre")
	f.piece_alive[0] = 0
	lumi.position = Vector3.RIGHT * 25.0
	lumi.rotate_y(PI)
	assert_eq(o.guide_target(), sweep, "turning and removing one piece keep the gesture steady")
	f.piece_alive[2] = 0
	assert_eq(o.guide_target(), Vector3.RIGHT * 22.0, "work here is done, choose the next patch")
	f.piece_alive[3] = 0
	assert_eq(o.guide_target(), Vector3(16.0, 0.0, 2.0), "the last piece is still easy to find")
	f.piece_alive[4] = 0
	assert_null(o.guide_target(), "nothing to shine at before the field announces the clear")
	assert_null(o.waypoint_target())


class SweepYard extends Node3D:
	var field: SphereField
	var patch: Node3D


func test_juno_sweep_stays_on_liftable_open_ground_inside_the_actual_cell() -> void:
	var yard := SweepYard.new()
	add_child_autofree(yard)
	yard.patch = Node3D.new()
	yard.add_child(yard.patch)
	var grid := SphereGrid.for_hex_size(3, 10.0)
	var terrain := SphereTerrain.new(grid)
	terrain.reserve_site(0, 10.0, 1.0)
	var f := SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()))
	yard.field = f
	var centre := f.hex_center(0)
	var east := SphereGrid.frame(centre).x
	yard.patch.position = centre - east * 3.0
	for pos: Vector3 in [centre, centre - east * 3.0, centre + east * 4.0, f.hex_center(1)]:
		var pid := f._add_piece(0, pos.normalized(), Basis.IDENTITY, 0.35, 0, "", 0, 0.5, 1.0, 0.0)
		f.hex_pieces[0].append(pid)
	f.piece_size[1] = Pace.SIZE_LARGE
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	yard.add_child(wall)
	wall.position = centre + centre.normalized() * TargetReach.PROBE_Y
	await get_tree().physics_frame
	var upgrades := GameState.upgrades
	GameState.upgrades = {}
	var sweep := preload("res://systems/glim/glim_sweep.gd").new()
	var aim: Variant = sweep.point(yard, 0)
	assert_true(aim is Vector3)
	if aim is Vector3:
		assert_eq(f.hex_at_exact(aim), 0)
		assert_lt(aim.distance_to(terrain.ground(f.piece_pos[2])), 0.05, "open ground, below the liftable piece")
	f.piece_alive[2] = 0
	assert_null(sweep.point(yard, 0), "no gesture at a wall, a heavy object, or scrap dragged over the line")
	GameState.upgrades = upgrades


func test_pressing_in_the_field_keeps_juno_and_the_marker_on_the_block() -> void:
	var saved := GameState.upgrades
	var heavy_at := Pace.heavy_at
	GameState.upgrades = {}
	Pace.heavy_at = 0
	var w := _world()
	w.depot = Node3D.new()
	w.add_child(w.depot)
	w.depot.position = Vector3.LEFT * 235.0
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	w.field = _field([Pace.SIZE_SMALL])
	Glim.set_found()
	var o := _objectives(w, [{"id": "hex10", "type": "stat", "key": "hexes_cleaned", "target": 10}])
	o.target_hex = 0
	o._was_full = true
	lumi.compartment.fill = lumi.capacity()
	assert_true(o.is_lost())
	o.situation = o.situation_hint()
	assert_eq(o.situation_to, "bin")
	assert_eq(o.guide_target(), w.depot.global_position, "loose trash still goes to the bin")
	GameState.upgrades[Pace.UP_BALER] = 1
	o.situation = o.situation_hint()
	assert_string_contains(o.situation, Settings.bale_prompt())
	assert_false(o.needs_home())
	assert_eq(o.waypoint_target(), w.field.hex_center(0))
	assert_eq(o.guide_target(), w.field.hex_center(0))
	lumi.compartment.fill = 0.0
	lumi.carried.append(autofree(JunkCube.new()))
	o.situation = o.situation_hint()
	assert_true(o.needs_home())
	assert_eq(o.guide_target(), w.depot.global_position, "a bale in hand still goes to the scale")
	Pace.heavy_at = heavy_at
	GameState.upgrades = saved


class ScaleWorld extends World:
	var outposts: Outposts
	var orbit: SliceOrbit


class GantryYard extends FarYard:
	func site() -> int:
		return 7
	func bin_point() -> Variant:
		return depot(7).bin_world()


func _open_scale(parent: Node, lumi: Patch) -> Depot:
	var pad := Depot.new()
	pad.bare = true
	pad.patch = lumi
	parent.add_child(pad)
	return pad


func test_a_bale_can_go_to_the_nearby_paid_scale_but_loose_trash_cannot(site: int = use_parameters([0, 7])) -> void:
	var saved := GameState.upgrades
	var heavy_at := Pace.heavy_at
	GameState.upgrades = {}
	Pace.heavy_at = 0
	Glim.set_found()
	GameState.stats["cubes_cashed"] = 8
	var w: ScaleWorld = add_child_autofree(ScaleWorld.new())
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	lumi.position = Vector3.RIGHT * 150
	var center := _open_scale(w, lumi)
	w.depot = center
	if site > 0:
		w.orbit = autofree(SliceOrbit.new())
		w.orbit.sites = OrbitSites.new()
		w.orbit.sites.process_mode = Node.PROCESS_MODE_DISABLED
		w.add_child(w.orbit.sites)
		var yard := GantryYard.new()
		yard.name = "FarYard"
		yard._depots[site] = center
		w.orbit.sites.add_child(yard)
		# A stale home pad must not win the comparison in another town.
		w.depot = _open_scale(w, lumi)
		w.depot.position = lumi.position
	w.outposts = Outposts.new()
	w.outposts.hub_index = site
	w.add_child(w.outposts)
	var post := Outpost.new()
	w.outposts.add_child(post)
	w.outposts.items.append(post)
	post.position = Vector3.RIGHT * 158
	post.level = 1
	post.scale_depot = _open_scale(post, lumi)
	post.scale_depot.position = Outpost.PAD
	var o := _objectives(w, [{"id": "hex10", "type": "stat", "key": "hexes_cleaned", "target": 10}])
	lumi.carried.append(autofree(JunkCube.new()))
	o.situation = o.situation_hint()
	assert_eq(o.situation, tr("Carry your bale onto the outpost scale."))
	assert_eq(o.waypoint_target(), post.scale_depot.global_position)
	assert_eq(o.guide_target(), post.scale_depot.global_position)
	post.busy = true
	assert_eq(o.waypoint_target(), center.global_position, "closed during repair")
	post.busy = false
	post.level = 0
	assert_eq(o.waypoint_target(), center.global_position, "unpaid ruin")
	post.level = 1
	post.hide()
	assert_eq(o.waypoint_target(), center.global_position, "inactive town")
	post.show()
	post.scale_depot.set_physics_process(false)
	assert_eq(o.waypoint_target(), center.global_position, "no sales while parked")
	post.scale_depot.set_physics_process(true)
	w.outposts.hub_index += 1
	assert_eq(o.waypoint_target(), center.global_position, "do not borrow a pad on a hub change")
	w.outposts.hub_index = site
	lumi.position = Vector3.RIGHT * 10
	assert_eq(o.waypoint_target(), center.global_position, "the yard is closer")
	lumi.position = Vector3.RIGHT * 150
	lumi.carried.clear()
	lumi.compartment.fill = lumi.capacity()
	o._was_full = true
	o.situation = o.situation_hint()
	assert_eq(o.situation_to, "bin")
	assert_eq(o.guide_target(), center.bin_world(), "a field scale only accepts bales")
	if site == 0:
		# A nearer point across the Wend would still require the bridge.
		var previous := Bellford.inst
		var town: Bellford = autofree(Bellford.new())
		Bellford.inst = town
		town.geo = BellfordRiver.frame(Vector3.UP, 1840.0)
		town.geo.merge({"T": Vector2.DOWN, "N": Vector2.RIGHT, "D": 200.0, "A": 0.0, "L": 1.0})
		center.position = Vector3.UP * 1840.0
		lumi.position = BellfordRiver.to_dir(town.geo, Vector2(170, 100)) * 1840.0
		lumi.carried.append(autofree(JunkCube.new()))
		post.position = BellfordRiver.to_dir(town.geo, Vector2(230, 100)) * 1840.0
		assert_null(Outposts.nearer_player_scale(w, null))
		post.position = BellfordRiver.to_dir(town.geo, Vector2(150, 100)) * 1840.0
		assert_eq(Outposts.nearer_player_scale(w, null), post.scale_depot)
		Bellford.inst = previous
	Pace.heavy_at = heavy_at
	GameState.upgrades = saved


class DepotWorld extends World:
	func bench_pos() -> Vector3:
		return Vector3(4, 0, 3)


func test_leaving_for_the_first_glowing_hex_defers_only_the_incidental_bench_label() -> void:
	var mode := Settings.hud_mode
	Settings.hud_mode = Settings.HudMode.MINIMAL
	var w: DepotWorld = add_child_autofree(DepotWorld.new())
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	w.objectives = _objectives(w, [{"id": "hex"}, {"id": "bench2"}])
	w.objectives.target_hex = 0
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	hud.patch = lumi
	w.add_child(hud)
	hud.world = w
	var radio := Subtitles.new()
	radio.process_mode = Node.PROCESS_MODE_DISABLED
	w.add_child(radio)
	radio._phase = 2
	radio._cur = {"text": "Follow my light!", "speaker": "glim"}
	radio.pill().visible = true
	radio.pill().modulate.a = 1.0
	radio._root.modulate.a = 1.0
	assert_true(Hotbar.radio_active())
	lumi.prompt = tr("E   Open the workbench")
	# The earned controller walk rounding the back of the pegboard.
	lumi.position = w.bench_pos() + Vector3(0.112, 0.0, -0.961)
	var outward := Vector3(-0.135, 0.0, -0.032) * 30.0
	lumi.sphere_motor = SphereMotor.new()
	lumi.sphere_motor.hv = -outward
	hud._refresh_prompt()
	var label := hud._prompt as WorldPrompt
	label._process(0.2)
	assert_eq(label._alpha, 1.0, "show the key on approach")
	lumi.sphere_motor.hv = outward
	hud._refresh_prompt()
	assert_eq(hud._prompt.text, "")
	label._process(0.2)
	assert_eq(label._alpha, 0.0, "gone within six frames at 30 fps")
	assert_eq(lumi.prompt, tr("E   Open the workbench"), "interaction stays live")
	hud.prompt_override = "shard"
	assert_eq(hud._prompt.text, hud._prompt_text("shard"))
	hud.prompt_override = ""
	for speed: Vector3 in [Vector3.ZERO, -outward, Vector3.UP]:
		lumi.sphere_motor.hv = speed
		hud._refresh_prompt()
		assert_eq(hud._prompt.text, hud._prompt_text(lumi.prompt), "available on approach or at rest")
	lumi.sphere_motor.hv = outward
	w.objectives.situation_to = "bench"
	hud._refresh_prompt()
	assert_ne(hud._prompt.text, "", "keep an explicit upgrade direction")
	w.objectives.situation_to = ""
	w.objectives.step = 1
	hud._refresh_prompt()
	assert_ne(hud._prompt.text, "", "a different objective with a stale outline")
	w.objectives.step = 0
	radio.pill().visible = false
	hud._refresh_prompt()
	assert_ne(hud._prompt.text, "", "return the label as soon as the radio clears")
	radio.pill().visible = true
	for other: int in [Settings.HudMode.FULL, Settings.HudMode.HIDDEN]:
		Settings.hud_mode = other
		hud._refresh_prompt()
		assert_ne(hud._prompt.text, "", "retain the workbench in Full and prompts-only modes")
	Settings.hud_mode = mode


class DepotCrew extends SphereFleet:
	func crew_size(role: String) -> int:
		return 3 if role == "clean" else 1


func test_ochre_points_to_an_affordable_lift_only_while_every_nearby_block_is_too_heavy() -> void:
	var saved := [GameState.world, GameState.upgrades, PlanetCfg.current, Pace.heavy_at, Pace.heavy_need]
	GameState.world = {}
	GameState.upgrades = {}
	PlanetCfg.current = "ochre"
	Camp.set_bench_ok(true)
	Glim.set_found()
	var w: DepotWorld = add_child_autofree(DepotWorld.new())
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	w.field = _field([Pace.SIZE_LARGE, Pace.SIZE_LARGE, Pace.SIZE_LARGE])
	w.fleet = autofree(DepotCrew.new())
	w.fleet.world = w
	var bench: UpgradesScreen = autofree(UpgradesScreen.new())
	bench.fleet = w.fleet
	var o := _objectives(w, PlanetSteps.objectives([], "ochre"))
	w.objectives = o
	var guide := GlimDirector.GuideVoice.new()
	GameState.currencies["cubes"] = BigNum.from_float(4000.0)
	assert_eq(o.current().id, "ochre_depot")
	assert_eq(o.bench_row(), [], "do not suggest a tool before looking at the ground")
	for level: int in [0, 1]:
		GameState.upgrades[Pace.UP_LIFT] = level
		o._set_hex(o._pick_hex(true))
		assert_eq(o.target_hex, -1)
		var cost := Economy.cost_for_n(Pace.UP_LIFT, 2 - level).to_float()
		GameState.currencies["cubes"] = BigNum.from_float(cost - 1.0)
		assert_eq(bench.objective_row(), [], "one Glass short of the whole upgrade")
		GameState.currencies["cubes"] = BigNum.from_float(cost)
		assert_eq(bench.objective_row(), ["patch", Pace.UP_LIFT])
		assert_eq(o.guide_target(), w.bench_pos())
		var cue := guide.next_cue(o)
		assert_eq(cue.id, "ochre_depot", "only one line for the job")
		assert_string_contains(cue.text, "crew")
		assert_string_contains(cue.text, "Lift Strength II")
		assert_eq(GameState.get_currency("cubes").to_float(), cost)
		assert_eq(GameState.level_of(Pace.UP_LIFT), level)
		Pace.heavy_at = Time.get_ticks_msec()
		Pace.heavy_need = 2
		assert_eq(o.situation_hint(), cue.text, "the heavy alert still gives the crew option")
		o._was_full = true
		lumi.compartment.fill = lumi.capacity()
		o.situation_hint()
		assert_eq(o.situation_to, "bin")
		lumi.compartment.fill = 0.0
		o.situation_hint()
	w.field.piece_size[0] = Pace.SIZE_SMALL
	o._set_hex(o._pick_hex(true))
	assert_eq(o.target_hex, 0, "the crew freed a block Lumi can finish")
	assert_eq(o.bench_row(), [])
	w.field.piece_size[0] = Pace.SIZE_LARGE
	GameState.upgrades[Pace.UP_LIFT] = 2
	o._set_hex(o._pick_hex(true))
	assert_eq(o.target_hex, 0)
	assert_eq(o.bench_row(), [])
	assert_eq(o.situation_hint(), "", "a heavy pulse cannot outlast the purchase")
	GameState.world = saved[0]
	GameState.upgrades = saved[1]
	PlanetCfg.current = saved[2]
	Pace.heavy_at = saved[3]
	Pace.heavy_need = saved[4]


class RocketBuilder extends Objectives:
	var pad := Vector3(0, 0, 1780)

	func far_pad_point(_def: Dictionary) -> Variant:
		return pad

	func walk_point(_def: Dictionary) -> Variant:
		return pad


func test_brushing_heavy_scrap_keeps_the_long_walk_and_funded_rocket_on_course() -> void:
	var saved := [GameState.upgrades, GameState.orbit, PlanetCfg.current, Pace.heavy_at, Pace.heavy_need]
	PlanetCfg.current = "verdance"
	GameState.orbit = {}
	GameState.upgrades = {"lift_strength": 1, "baler": 1}
	Glim.set_found()
	var w: DepotWorld = add_child_autofree(DepotWorld.new())
	w.patch = Lumi.new()
	w.add_child(w.patch)
	var o: RocketBuilder = autofree(RocketBuilder.new())
	o.world = w
	o.revealed = true
	for d: Dictionary in Economy.read_json(Objectives.PATH)["objectives"]:
		if d.id in ["hub_fly_2", "shuttle"]:
			o.chain.append(d)
	var price: Dictionary = YardBuilds.def("shuttle").cost
	for key: String in price:
		GameState.currencies[key] = BigNum.from_float(float(price[key]))
	Pace.heavy_at = Time.get_ticks_msec()
	Pace.heavy_need = 2
	assert_true(o.walking(o.current()))
	o.situation = o.situation_hint()
	assert_eq(o.guide_target(), o.pad, "a tyre on the roadside does not send Lumi home")
	(w.patch as Lumi).carried.append(autofree(JunkCube.new()))
	o.situation = o.situation_hint()
	assert_string_contains(o.situation, "Garden Row")
	assert_eq(o.guide_target(), o.pad)
	(w.patch as Lumi).carried.clear()
	o.step = 1
	o.situation = o.situation_hint()
	assert_eq(o.guide_target(), o.pad, "keep the launch budget for the rocket")
	GameState.upgrades = saved[0]
	GameState.orbit = saved[1]
	PlanetCfg.current = saved[2]
	Pace.heavy_at = saved[3]
	Pace.heavy_need = saved[4]


func test_earned_coil_keeps_its_destination_after_lumi_walks_home() -> void:
	var saved := [PlanetCfg.current, GameState.orbit, GameState.world, JunkCube.planet_radius]
	PlanetCfg.current = "verdance"
	GameState.orbit = {}
	GameState.world = {}
	JunkCube.planet_radius = 0.0
	var w := _world()
	w.patch = Lumi.new()
	w.add_child(w.patch)
	var o: RocketBuilder = autofree(RocketBuilder.new())
	o.world = w
	o.revealed = true
	var rocket := {"id": "shuttle", "type": "build", "key": "shuttle", "target": 1, "far_pad": 2}
	o.chain = [rocket]
	assert_eq(ObjectiveCard.picture_of(rocket), "rocket")
	GameState.currencies["cubes"] = BigNum.zero()
	GameState.currencies["parts"] = BigNum.zero()
	assert_false(str(o.progress(false, rocket)[1]).contains("Garden Row"), "save up first")
	for k: String in YardBuilds.def("shuttle").cost:
		GameState.currencies[k] = BigNum.from_float(float(YardBuilds.def("shuttle").cost[k]))
	assert_eq(o.progress(false, rocket), [-1.0, "Garden Row  ·  1.8 km"])
	w.patch.position = Vector3(0, 0, 1774)
	assert_eq(o.progress(true, rocket)[1], "Garden Row  ·  6 m")
	w.patch.position = o.pad
	assert_eq(o.progress(false, rocket)[1], "Garden Row", "no zero distance under the prompt")
	PlanetCfg.current = saved[0]
	GameState.orbit = saved[1]
	GameState.world = saved[2]
	JunkCube.planet_radius = saved[3]


class ReadyFlight extends Objectives:
	func step_target(_def: Dictionary) -> Dictionary:
		return {"to": "place", "pos": Vector3(11, 0, 0)}


func test_recent_heavy_piece_does_not_steer_a_ready_flight_back_to_the_bench() -> void:
	var saved := [GameState.upgrades, Pace.heavy_at, Pace.heavy_need, PlanetCfg.current]
	PlanetCfg.current = "ochre"
	GameState.upgrades = {}
	Pace.heavy_at = Time.get_ticks_msec()
	Pace.heavy_need = 2
	Glim.set_found()
	var w: DepotWorld = add_child_autofree(DepotWorld.new())
	w.patch = Lumi.new()
	w.add_child(w.patch)
	var o: ReadyFlight = autofree(ReadyFlight.new())
	o.world = w
	o.revealed = true
	o.chain = PlanetSteps.objectives([], "ochre")
	while o.current().id != "hub_fly_2":  # wherever the route has its first flight
		o.step += 1
	o.situation = o.situation_hint()
	assert_eq(o.situation_to, "")
	assert_eq(o.guide_target(), Vector3(11, 0, 0))
	o.step = 0
	o.situation = o.situation_hint()
	assert_eq(o.situation_to, "bench", "ordinary pickup advice still works on a cleaning task")
	GameState.upgrades = saved[0]
	Pace.heavy_at = saved[1]
	Pace.heavy_need = saved[2]
	PlanetCfg.current = saved[3]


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


func test_partial_cleanup_moves_the_first_crew_bar_without_awarding_a_block() -> void:
	var w := _world()
	var f := _field([Pace.SIZE_SMALL, Pace.SIZE_SMALL])
	w.field = f
	f.clean_threshold = 1.0
	f.hex_left[0] = 0.75
	f.hex_left[1] = 0.25
	var lumi := Lumi.new()
	w.patch = lumi
	w.add_child(lumi)
	lumi._focus_hex = 1
	var o := _objectives(w, [])
	o.target_hex = 0
	for goal: int in [3, 10]:
		var d := {"id": "hex%d" % goal, "key": "hexes_cleaned", "type": "stat", "target": goal}
		o.chain = [d]
		GameState.stats.hexes_cleaned = goal - 1
		f.hex_clean[1] = 0
		assert_eq(o.progress(false, d), [(goal - 0.25) / goal, "%d / %d" % [goal - 1, goal]])
		assert_eq(o.value_of(d), float(goal - 1))
		var hud := ObjectiveCard.new()
		w.add_child(hud)
		hud.bind(o)
		hud._process(0.3)
		assert_eq(hud._bank_slots, goal)
		assert_eq(hud._bank_done, goal - 1)
		assert_almost_eq(hud._bank_work, 0.75, 0.001)
		assert_true(hud._bar.visible and not hud._pips.visible)
		assert_eq(hud._count.text, "%d / %d" % [goal - 1, goal])
		hud.set_substep("Press", [0.5, "1 / 2"])
		hud._process(0.3)
		assert_eq(hud._bank_slots, 0)
		assert_true(hud._pips.visible)
		hud.set_substep("")
		f.hex_clean[1] = 1
		assert_eq(o.progress(false, d)[0], (goal - 0.75) / goal, "never reuse a finished block")
		GameState.stats.hexes_cleaned = goal
		assert_eq(o.progress(false, d), [1.0, "%d / %d" % [goal, goal]])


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

class QuietAudit extends ClarityLog:
	func _say(_s: String) -> void:
		pass


func test_clarity_log_matches_the_map_shortcut_in_the_cradle_message() -> void:
	var previous := Subtitles.current
	var bar: Subtitles = autofree(Subtitles.new())
	Subtitles.current = bar
	var audit := QuietAudit.new()
	add_child_autofree(audit)
	audit.set_process(false)
	var notice := "Check the solar map ({open_globe}) to see which worlds still need you."
	EventBus.toast.emit(notice, "story")
	assert_eq(audit._toasts, 1)
	var shown := Objectives.glyphs(notice)
	assert_ne(shown, notice)
	bar._cur = {"speaker": "toast:story", "notice": shown, "text": "Check the solar map"}
	audit._bar_toast()
	assert_eq(audit._toasts, 1, "the HUD substituted a key on the original notice")
	Subtitles.current = previous


func test_clarity_log_counts_a_direct_goal_once_across_request_and_display() -> void:
	var audit: QuietAudit = autofree(QuietAudit.new())
	var previous := Subtitles.current
	var bar: Subtitles = autofree(Subtitles.new())
	Subtitles.current = bar
	var notice := "Goal complete  ·  Fly to the next base    +1K cubes"
	bar._queue.append({"speaker": "toast:goal", "text": notice})
	audit._goal_notice(notice)
	audit._bar_toast()
	assert_eq(audit._toasts, 1, "the request counts while it waits")
	assert_eq(audit._bar_starts, 0, "a queued request has no display start")
	bar._cur = bar._queue.pop_front()
	bar._cur["notice"] = notice
	bar._cur["text"] = "Goal complete"
	audit._bar_toast()
	audit._bar_toast()
	assert_eq(audit._toasts, 1, "displaying the first page does not repeat the request")
	bar._cur = {"speaker": "toast:goal", "text": notice}
	audit._bar_toast()
	assert_eq(audit._toasts, 2, "a later identical goal can reach the bar first")
	audit._goal_notice(notice)
	assert_eq(audit._toasts, 2, "the deferred signal follows that same display")
	bar._cur = {}
	bar._queue.append({"speaker": "toast:goal", "text": notice})
	audit._goal_notice(notice)
	bar._queue.clear()
	audit._bar_toast()
	bar._cur = {"speaker": "toast:goal", "text": notice}
	audit._bar_toast()
	assert_eq(audit._toasts, 4, "an expired request cannot hide a future identical toast")
	Subtitles.current = previous


func test_flying_and_returning_keeps_the_departure_audit() -> void:
	var prior := ClarityLog.run_faults
	var departure := QuietAudit.new()
	departure._fault("burst", "at the chart")
	assert_eq(departure.fault_count(), 1)
	departure.free()
	var landed := QuietAudit.new()
	assert_eq(landed.fault_count(), 0)
	assert_eq(ClarityLog.run_faults, prior + 1)
	landed._fault("late", "on landing")
	assert_eq(ClarityLog.run_faults, prior + 2)
	landed.free()
	ClarityLog.run_faults = prior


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


func test_shore_tutorial_chooses_dry_salvage_over_closer_floating_junk() -> void:
	var field := _field([0, 0])
	field.hex_water = PackedByteArray([1, 0])
	field.piece_pos[0] = Vector3.RIGHT * 2.0
	field.piece_pos[1] = Vector3.RIGHT * 5.0
	var tutorial: Tutorial = autofree(Tutorial.new())
	assert_eq(tutorial._pickup_target(field, Vector3.ZERO).get("pos"), field.piece_pos[1])
	field.hex_water[1] = 1
	assert_true(tutorial._pickup_target(field, Vector3.ZERO).is_empty())


## With no money for the tower and clean ground as far as the usual look, there was no arrow at all.
func test_a_step_that_needs_money_points_past_clean_ground_to_the_nearest_dirt() -> void:
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	var f := RingField.new()
	for k: String in ["centers", "hex_pieces", "piece_pos", "piece_alive", "piece_size", "piece_hex", "piece_vol", "hex_total", "hex_left", "hex_clean", "hex_hub", "hex_size"]:
		f.set(k, _field([0, 0, 0, 0], [0, 1]).get(k))
	f.centers = [Vector3(20, 0, 0), Vector3(40, 0, 0), Vector3(400, 0, 0), Vector3(700, 0, 0)]
	for i: int in 4:
		f.piece_pos[i] = f.centers[i]
	w.field = f
	GameState.flags["signal_tower"] = 1
	GameState.currencies.cubes = BigNum.from_float(0.0)
	var ob := _objectives(w, [_step_def("tower2")])
	assert_eq(ob.step_target(ob.current()).get("to"), "hex", "earn it first")
	assert_eq(ob.waypoint_target(), f.centers[2])
	f.hex_clean[2] = 1
	assert_eq(ob.waypoint_target(), f.centers[3], "a crew cleaned it meanwhile")
	f.hex_clean[0] = 0
	f.piece_size[0] = Pace.SIZE_LARGE
	f.hex_clean[3] = 1
	assert_null(ob.waypoint_target(), "only heavy junk beside him: the card names the Lift")


class RingField extends Field:
	func hexes_near(pos: Vector3, ring: int = 1) -> Array[int]:
		var out: Array[int] = []
		for i: int in centers.size():
			if centers[i].distance_to(pos) <= ring * 17.0:
				out.append(i)
		return out


func test_yard_beam_recovers_when_a_robot_clears_the_last_nearby_target() -> void:
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	var f := _field([Pace.SIZE_SMALL, Pace.SIZE_SMALL, Pace.SIZE_SMALL, Pace.SIZE_SMALL])
	w.field = f
	f.near_limit = 2
	var ob := _objectives(w, [])
	ob._yard_cells = {1: true, 2: true, 3: true}
	assert_eq(ob.trash_beam(), f.hex_center(1))
	ob.target_hex = 1
	assert_eq(ob.hex_beam(), f.hex_center(1))
	f.hex_clean[1] = 1
	assert_null(ob.hex_beam(), "stale outline cannot win over the fallback")
	# No simulated wait. A crew can finish while the old beam is cached.
	assert_eq(ob.trash_beam(), f.hex_center(2))
	f.locked[2] = true
	assert_eq(ob.trash_beam(), f.hex_center(3))
	f.hex_clean[3] = 1
	assert_null(ob.trash_beam(), "unrelated work outside the repair stays unmarked")
	assert_eq(Objectives.nearest_trash_hex(f, Vector3.ZERO, 14), 0)


## The Bot Bay card used to swap "scrap metal" and "new hexes" every few seconds.
func test_the_parts_hint_holds_one_answer_while_scrap_comes_and_goes() -> void:
	var was: Variant = GameState.stats.get("time_played", 0.0)
	var o := FlickerMetal.new()
	add_child_autofree(o)
	o.set_process(false)
	o.near = true
	GameState.stats["time_played"] = 100.0
	assert_true(o.metal_available())
	o.near = false
	GameState.stats["time_played"] = 104.0
	await get_tree().process_frame
	assert_true(o.metal_available(), "one scoop does not change the plan")
	GameState.stats["time_played"] = 100.0 + Objectives.METAL_HOLD_S
	await get_tree().process_frame
	assert_false(o.metal_available())
	GameState.stats["time_played"] = was


class FlickerMetal extends Objectives:
	var near := false
	func _ready() -> void:
		pass
	func _metal_near() -> bool:
		return near


class LightField extends Field:
	var small_only: Dictionary = {}


func test_heavy_ground_leads_to_the_towns_light_blocks_and_only_then_blames_the_lift() -> void:
	var w := _world()
	var lumi := Lumi.new()
	w.add_child(lumi)
	w.patch = lumi
	var f := LightField.new()
	var far: int = Objectives.HEAVY_BLOCKS + 1
	for i: int in far + 1:
		f.centers.append(Vector3(20.0 * (i + 1), 0.0, 0.0))
		f.hex_pieces.append(PackedInt32Array([i]))
		f.piece_pos.append(f.centers[i])
		f.piece_alive.append(1)
		f.piece_size.append(Pace.SIZE_SMALL if i == far else Pace.SIZE_LARGE)
		f.piece_hex.append(i)
		f.piece_vol.append(1.0)
		f.hex_total.append(1.0)
		f.hex_left.append(1.0)
		f.hex_clean.append(0)
		f.hex_hub.append(0)
	f.hex_size = 4.0
	f.small_only = {far: true}
	f.near_limit = far  # the light block lies past what the outline looks at
	w.field = f
	var ob := _objectives(w, [])
	assert_eq(ob._pick_hex(), -1)
	assert_eq(ob._heavy_near, Objectives.HEAVY_BLOCKS)
	assert_eq(ob.trash_beam(), f.hex_center(far), "on to the block that can be finished")
	f.hex_clean[far] = 1
	assert_eq(ob._light_hex(f, Vector3.ZERO), -1, "none left: now it is a Lift problem")
	f.hex_clean[far] = 0
	f.near_limit = far + 1
	assert_eq(ob._pick_hex(), far, "in sight: outlined")
	ob._set_hex(far)
	assert_eq(ob._heavy_near, 0)
