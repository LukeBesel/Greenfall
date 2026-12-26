extends GutTest
## Real endings and the real event card. Count the payment rather than
## rolling a random collection item or changing the wallet.

class Yard extends Node3D:
	var field := HexField.new()
	var patch := Node3D.new()
	var interactables := Interactables.new()
	var covered := false

	func any_modal_open() -> bool:
		return covered


class Visit extends WorldEvents:
	var payments: Array[String] = []

	func _pay(_rw: Dictionary, _at: Vector3, source: String) -> String:
		payments.append(source)
		return "paid"


class Patient extends Robot:
	func _ready() -> void:
		set_physics_process(false)


var _old: Array
var _yard: Yard
var _events: Visit
var _card: EventHUD
var _ends: Array = []


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, Settings.hud_mode, Settings.reduced_motion,
			Subtitles.current, TranslationServer.get_locale()]
	GameState.flags = {}
	GameState.stats = {}
	Settings.hud_mode = Settings.HudMode.MINIMAL
	Settings.reduced_motion = true
	Subtitles.current = null
	TranslationServer.set_locale("en")
	_ends.clear()
	_yard = add_child_autofree(Yard.new())
	_yard.add_child(_yard.patch)
	_yard.add_child(_yard.interactables)
	_yard.patch.position = Vector3.UP * 100.0
	_events = Visit.new()
	_events.world = _yard
	_yard.add_child(_events)
	_events.set_process(false)
	_events.event_ended.connect(func(id: String, handled: bool) -> void: _ends.append([id, handled]))
	_card = _events.hud
	_card.set_process(false)
	watch_signals(EventBus)


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	Settings.hud_mode = _old[2]
	Settings.reduced_motion = _old[3]
	Subtitles.current = _old[4]
	TranslationServer.set_locale(_old[5])


func _begin(id: String) -> void:
	var d := WorldEvents.def(id)
	_events.active = {"id": id, "name": d["name"], "pos": _yard.patch.position,
			"left": 1.0, "hint": d["hud"], "progress": "waiting", "color": Color.html(d["color"])}
	WorldEvents.persist_state()["active"] = {"id": id, "left": 1.0}
	_card._update_banner(0.01)
	assert_false(_card._b_time.text.is_empty())
	_events.active["left"] = 0.0


func _check(id: String, won: bool, reason: String = "") -> void:
	_events.cancel()  # a second cleanup must be harmless
	assert_eq_deep(_ends, [[id, won]])
	assert_true(_events.active.is_empty())
	assert_null(_events.marker_pos())
	var state := WorldEvents.persist_state()
	assert_false(state.has("active"))
	assert_gt(float(state["next_in"]), 0.0)
	assert_eq(int(state["done"].get(id, 0)), 1 if won else 0)
	assert_eq(_events.payments.count(id), 1 if won else 0)
	if won:
		assert_signal_emitted(EventBus, "toast")  # the existing reward channel
	else:
		assert_signal_not_emitted(EventBus, "toast")  # no second copy, even a muted one
	if reason.is_empty():
		assert_eq(_card._reason_left, 0.0)
		return
	assert_true(_card._banner.visible)
	assert_eq(_card._b_time.text, "")
	assert_false(_card._b_prog.visible)
	assert_true(_card._b_hint.visible)
	assert_eq(_card._b_hint.text, reason)
	assert_gt(_card._b_hint.get_combined_minimum_size().y, 15.0, "the reason has room on the card")
	assert_eq(_card._b_hint.max_lines_visible, -1)
	assert_gte(_card._reason_left, 6.0)
	assert_eq(_card._reason_at, _yard.patch.global_position)
	_card._update_banner(_card._reason_left + 1.0)
	assert_false(_card._banner.visible)
	assert_eq(_card._b_hint.max_lines_visible, 2)


func _crate(opened: bool) -> void:
	_begin("supply_drop")  # disabled in the random schedule, still available as a fixed event
	_yard.field.piece_alive = PackedByteArray([1, 1])
	_events.active.merge({"landed": opened, "zone": PackedInt32Array() if opened else PackedInt32Array([0, 1]), "n0": 2})
	_events._update_supply()


func test_crate_open_or_recalled(won: bool = use_parameters([true, false])) -> void:
	_crate(won)
	_check("supply_drop", won, "" if won else "The beacon timed out. A drone took the crate back.")


func test_round_crew_fix_or_recovery(won: bool = use_parameters([true, false])) -> void:
	_begin("robot_hiccup")
	var crew: SphereCrew = autofree(SphereCrew.new())
	var bot := SphereBot.new()
	_yard.add_child(bot)
	bot.set_process(false)
	bot.position = _yard.patch.position
	crew.hiccup = {"bot": bot}
	var anchor := Node3D.new()
	_yard.add_child(anchor)
	var marker := Node3D.new()
	anchor.add_child(marker)
	_events.active.merge({"crew": crew, "unit": crew.hiccup, "robot_name": "Chip", "marker": marker, "anchor": anchor})
	if won:
		_events._fix_hiccup()
	else:
		_events._update_hiccup(0.01)
	assert_true(crew.hiccup.is_empty())
	_check("robot_hiccup", won, "" if won else "Chip shook off its hiccups on its own. It looks embarrassed.")


func test_local_robot_fix_or_recovery(won: bool = use_parameters([true, false])) -> void:
	_begin("robot_hiccup")
	var bot := Patient.new()
	bot.robot_name = "Chip"
	_yard.add_child(bot)
	bot.position = _yard.patch.position
	_events.active["robot"] = bot
	if won:
		_events._fix_hiccup()
	else:
		_events._update_hiccup(0.01)
	assert_true(bot.is_physics_processing())
	bot.set_physics_process(false)
	_check("robot_hiccup", won, "" if won else "Chip shook off its hiccups on its own. It looks embarrassed.")


func test_photo_or_departure(won: bool = use_parameters([true, false])) -> void:
	_begin("wildlife_visit")
	var animal := Node3D.new()
	_yard.add_child(animal)
	animal.position = _yard.patch.position
	var body := Node3D.new()
	body.name = "Body"
	animal.add_child(body)
	_events.active.merge({"animal": animal, "animal_id": "velvet_hare", "animal_name": "Velvet Hare",
			"animal_body": "hare", "goal": animal.position})
	if won:
		_events._photo()
	else:
		_events._update_wildlife(0.01)
	assert_eq(Collection.has("photo_velvet_hare"), won)
	_check("wildlife_visit", won, "" if won else "The Velvet Hare wandered off. It'll be back somewhere green.")


func test_an_unavailable_target_or_cancellation_ends_quietly(cancelled: bool = use_parameters([true, false])) -> void:
	_begin("robot_hiccup")
	if cancelled:
		_events.cancel()
	else:
		_events._update_hiccup(0.01)
	_check("robot_hiccup", false)


func test_hidden_time_does_not_spend_the_reason_and_a_new_job_replaces_it() -> void:
	_crate(false)
	var left := _card._reason_left
	_yard.covered = true
	_card._process(30.0)
	assert_eq(_card._reason_left, left)
	_yard.covered = false
	Settings.hud_mode = Settings.HudMode.HIDDEN
	_card._process(30.0)
	assert_eq(_card._reason_left, left)
	Settings.hud_mode = Settings.HudMode.FULL
	_card._process(1.0)
	assert_almost_eq(_card._reason_left, left - 1.0, 0.001)
	_begin("wildlife_visit")
	assert_eq(_card._reason_left, 0.0)
	assert_eq(_card._b_hint.text, str(WorldEvents.def("wildlife_visit")["hud"]))
	assert_eq(_card._b_hint.max_lines_visible, 2)
	assert_true(_card._b_prog.visible)
	assert_eq(_events.marker_pos(), _yard.patch.global_position)


func test_only_a_clear_marker_position_keeps_the_message_in_the_field() -> void:
	var view := Vector2(1280.0, 720.0)
	var point := Vector2(640.0, 310.0)
	var size := Vector2(EventHUD.BANNER_W, 96.0)
	var at := EventHUD.reason_slot(view, point, size, [])
	assert_eq(at, Vector2(480.0, 206.0))
	assert_eq(EventHUD.reason_slot(view, point, size, [Rect2(at, size)]), Vector2.INF)
	for edge: Vector2 in [Vector2(8, 310), Vector2(1210, 310), Vector2(400, 110), Vector2(400, 620), Vector2(640, 420)]:
		assert_eq(EventHUD.reason_slot(view, edge, size, []), Vector2.INF)
