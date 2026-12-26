extends GutTest
## Exercise the same press, hatch, input and carry stack as the player.

class Yard extends Node3D:
	var bench := false
	var bench_at := Vector3.FORWARD
	var interactions := 0
	var interactables: Interactables
	var objectives: Objectives
	var field = null
	var view = null
	var events = null
	var litter = null
	var depot = null

	func add_cube(cube: JunkCube) -> void:
		add_child(cube)

	func near_bench() -> bool:
		return bench

	func bench_pos() -> Vector3:
		return bench_at

	func try_interact(_player: Patch) -> void:
		interactions += 1
		if interactables:
			interactables.try_use(_player.global_position)

	func interact_prompt(p: Patch) -> String:
		if bench:
			return "E   Open the workbench"
		return interactables.prompt(p.global_position) if interactables else ""

	func salvage_materials(_kind: String, _volume: float) -> void:
		pass


class ScoopProbe extends Patch:
	var in_reach := true

	# One ordinary bite per lock. Deliver it by hand to check the window
	# before and after its flight, independent of frame rate.
	func _take_local_salvage() -> bool:
		if not in_reach:
			return false
		_reserve_piece(SphereField.FLAT_BITE_VOL)
		return true


var yard: Yard
var player: Patch
var controls: FeelProbe.FeelInput
var _stats: Dictionary
var _upgrades: Dictionary


func before_each() -> void:
	_stats = GameState.stats.duplicate(true)
	_upgrades = GameState.upgrades.duplicate()
	GameState.upgrades = {"baler": 1}
	yard = Yard.new()
	add_child_autofree(yard)
	controls = FeelProbe.FeelInput.new()
	player = ScoopProbe.new()
	player.world = yard
	player.input = controls
	yard.add_child(player)
	player.set_physics_process(false)


func after_each() -> void:
	GameState.stats = _stats
	GameState.upgrades = _upgrades


func _use() -> void:
	controls.interact = true
	player._handle_interact()


func _press() -> void:
	player.compartment.add("metal", player.capacity())
	player.start_cube()
	player._crunched = true # keep the camera still
	player._handle_cubing(Patch.CUBE_TIME * 0.65)


func _almost_full() -> void:
	GameState.upgrades["compartment_size"] = 1
	yard.field = HexField.new()
	yard.field.hex_size = 10.0
	player.compartment.add("probe", 15.0)
	controls.scoop = true
	player._handle_scoop(0.016)


func test_manual_perfect_cue_matches_the_incoming_bite_even_with_multi_lock() -> void:
	GameState.upgrades["multi_lock"] = 1
	_almost_full()
	assert_almost_eq(player.compartment.pending, SphereField.FLAT_BITE_VOL, 0.0001)
	assert_eq(player.model._flash, 1.0, "the cue starts at reservation")
	assert_gt(player.model._hopper_pulse, 0.3)
	var expected := player.compartment.reserved_fill() / player.capacity()
	var rear := player.model._hatch_screen
	assert_lt(player.compartment.ratio(player.capacity()), 0.9, "last bite has not landed")
	assert_almost_eq(float(rear.get_shader_parameter("fill")), expected, 0.0001)
	assert_true(LumiStyle._close(rear.get_shader_parameter("gauge_color"), Color(1.0, 0.8, 0.3)), "gold before the bite lands, even during radio")
	assert_eq(player._cubing, 0.0)
	player._handle_scoop(0.4)
	player.model._flash = 0.0
	player._piece_arrived("probe", SphereField.FLAT_BITE_VOL, Callable())
	assert_eq(player.model._flash, 0.0, "no second flash on arrival")
	assert_almost_eq(float(rear.get_shader_parameter("fill")), expected, 0.0001, "no backward step or double count")
	player._handle_scoop(0.13)
	assert_eq(player.compartment.pending, 0.0, "no second pulse while deciding")
	controls.cube = true
	player._handle_cubing(0.01)
	player._handle_scoop(0.01)
	assert_eq(player._cubing, Patch.CUBE_TIME)
	player._crunched = true
	player._handle_cubing(1.2)
	assert_true(player._ejected_bale.info.perfect)
	assert_eq(float(rear.get_shader_parameter("fill")), 0.0)


func test_gauge_matches_a_restored_load_and_a_new_chest_before_another_pickup() -> void:
	var cap := player.capacity()
	var cargo := {"compartment": {"contents": {"metal": cap * 0.8}, "fill": cap * 0.8}, "incoming": [["metal", cap * 0.15]]}
	player.restore_cargo(cargo)
	var rear := player.model._hatch_screen
	assert_almost_eq(float(rear.get_shader_parameter("fill")), 0.95, 0.0001, "use the same cue before the first physics frame")
	assert_almost_eq(player.compartment.fill, cap * 0.8, 0.0001, "no early collection credit")
	GameState.upgrades["compartment_size"] = 1
	EventBus.upgrade_bought.emit("compartment_size", 1)
	assert_almost_eq(float(rear.get_shader_parameter("fill")), cap * 0.95 / player.capacity(), 0.0001)
	assert_false(LumiStyle._close(rear.get_shader_parameter("gauge_color"), Color(1.0, 0.8, 0.3)), "loses gold after fitting a larger chest")
	player.restore_cargo({})


func test_held_scoop_resumes_and_retapping_can_skip_the_window() -> void:
	_almost_full()
	var first := player.compartment.reserved_fill()
	player.model._flash = 0.0
	player._handle_scoop(0.60)
	assert_almost_eq(player.compartment.reserved_fill(), first, 0.0001, "a 520 ms response plus two input frames still fits")
	player._handle_scoop(float(Economy.cube_rules.perfect_window_s) - 0.60 + 0.01)
	assert_gt(player.compartment.reserved_fill(), first, "holding still allows overfill")
	assert_eq(player.model._flash, 0.0)
	player.compartment.from_dict({})
	player._pulse_left = 0.0  # [O082] a new chest comes a bale press later, longer than one pulse
	controls.scoop = false
	player._handle_scoop(0.01)
	_almost_full()
	controls.scoop = false
	player._handle_scoop(0.01)
	controls.scoop = true
	player._handle_scoop(0.01)
	assert_gt(player.compartment.reserved_fill(), first, "a new tap acts immediately")


func test_no_manual_perfect_cue_or_delay_before_the_baler_or_with_auto_bale() -> void:
	for setup: Dictionary in [{}, {"baler": 1, "auto_compactor": 1}]:
		GameState.upgrades = setup
		player.compartment.from_dict({})
		player._pulse_left = 0.0  # [O082] each setup is a fresh start
		controls.scoop = false
		player._handle_scoop(0.01)
		_almost_full()
		assert_eq(player.model._flash, 0.0)
		assert_almost_eq(player._scoop_timer, 1.0 / player.stat("scoop_rate"), 0.0001)


class Holding extends PlayerInput:
	var held := true

	func scoop_held() -> bool:
		return held


func test_live_hand_press_can_borrow_the_prompt_during_speech_without_restoring_xp() -> void:
	var old := Subtitles.current
	var radio := Subtitles.new()
	radio.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(radio)
	radio._phase = 2
	radio._cur = {"text": "Follow my light!", "speaker": "glim"}
	radio.pill().visible = true
	radio.pill().modulate.a = 1.0
	radio.pill().size = Vector2(300, 72)
	assert_true(Hotbar.radio_active())
	var bar := Hotbar.new()
	bar.patch = player
	bar.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(bar)
	bar.press_prompt = WorldPrompt.make(18, Color.WHITE)
	yard.add_child(bar.press_prompt)
	var prompt := bar.press_prompt
	prompt.size = Vector2(300, 30)
	prompt.global_position = radio.pill().get_global_rect().end + Vector2(0, 32)
	bar.prompt_available = true
	player.input = Holding.new()
	player.compartment.reserve(player.capacity() * 0.95)
	player._scoop_timer = float(Economy.cube_rules.perfect_window_s)
	bar._process(0.016)
	assert_eq(bar.modulate.a, 0.0, "the XP and Core dock stays hidden")
	assert_true(bar.press_on_screen())
	assert_true(prompt.press_painter.is_valid())
	# At 4x the radio can take the whole first frame before the player
	# has a chance to see the borrowed badge. A new offer needs full lead.
	player._scoop_timer = 0.640
	bar._process(0.016)
	var clear := prompt.global_position
	prompt.global_position = radio.pill().get_global_rect().get_center() - prompt.size * 0.5
	assert_false(bar.press_on_screen())
	bar._verify_press_offer()
	assert_false(bar._press_visible)
	prompt.global_position = clear
	player._scoop_timer = 0.507
	bar._process(0.016)
	assert_false(bar.press_on_screen(), "an obscured first frame cannot start a late offer")
	player._scoop_timer = 0.640
	bar._process(0.016)
	assert_true(bar.press_on_screen(), "a fresh offer with enough lead can start")
	await get_tree().process_frame
	player._scoop_timer = 0.12
	bar._process(0.016)
	assert_true(bar.press_on_screen(), "the same live check can finish counting down")
	bar.prompt_available = false
	bar._process(0.016)
	assert_false(prompt.press_painter.is_valid(), "a station or dig action has priority")
	bar._process(1.2)
	assert_false(bar.press_on_screen(), "no key while reading a long interaction")
	bar.prompt_available = true
	bar._process(0.016)
	assert_false(bar.press_on_screen(), "no late offer when the line returns")
	player._scoop_timer = float(Economy.cube_rules.perfect_window_s)
	var speech := radio.pill().get_global_rect()
	var pad := Settings.last_input_pad
	for device: bool in [false, true]:
		Settings.last_input_pad = device
		prompt.global_position = speech.get_center() - prompt.size * 0.5
		bar._process(0.016)
		assert_false(bar.press_on_screen(), "no overlap with dialogue")
		prompt.global_position.x = speech.end.x - 80.0
		assert_true(prompt.get_global_rect().intersects(speech))
		bar._process(0.016)
		assert_true(bar.press_on_screen(), "the radio only covers an empty end of the prompt")
	Settings.last_input_pad = pad
	prompt.global_position = radio.pill().get_global_rect().end + Vector2(0, 32)
	bar._process(0.016)
	assert_true(bar.press_on_screen())
	player.start_cube()
	bar._process(0.016)
	assert_false(prompt.press_painter.is_valid(), "a committed load clears the borrowed line immediately")
	Subtitles.current = old


func test_fading_radio_does_not_offer_a_late_press_or_an_overfilled_bonus() -> void:
	var live := Holding.new()
	player.input = live
	var bar: Hotbar = autofree(Hotbar.new())
	bar.patch = player
	var cap := player.capacity()
	player.compartment.reserve(cap * 0.99)
	player._scoop_timer = float(Economy.cube_rules.perfect_window_s) - 0.02
	bar._restore_delay = 0.18
	bar.modulate.a = 0.0
	bar._process(0.033)
	assert_false(bar._press_visible, "an invisible button has not yet been offered")
	player._scoop_timer = 0.167
	bar._restore_delay = 0.0
	bar.modulate.a = 0.60
	bar._process(0.033)
	assert_false(bar._press_cue(), "the next bite beats a 220 ms response")
	player._scoop_timer = 0.517
	bar._process(0.033)
	assert_false(bar._press_cue(), "a new press needs 520 ms and time for input sampling")
	player._scoop_timer = 0.167
	assert_true(bar._show_perfect_check(), "the load itself still earns Perfect")
	live.held = false
	assert_true(bar._press_cue(), "releasing Scoop freezes the load")
	live.held = true
	player._scoop_timer = Hotbar.PRESS_LEAD_S
	bar._process(0.033)
	assert_true(bar._press_visible)
	player._scoop_timer = 0.11
	assert_true(bar._press_cue(), "an existing countdown stays through the last frames")
	player.compartment.reserve(cap * 0.07)
	assert_false(bar._press_cue(), "live reservations outrank the prior frame")
	assert_false(bar._show_perfect_check())


func test_restarting_scoop_with_no_countdown_retires_a_frozen_press_key() -> void:
	var live := Holding.new()
	player.input = live
	var bar: Hotbar = autofree(Hotbar.new())
	bar.patch = player
	player.compartment.reserve(player.capacity() * 0.939791)
	player._scoop_timer = 0.0
	live.held = false
	bar._process(0.033)
	assert_true(bar._press_visible)
	live.held = true
	assert_false(bar._press_cue(), "the next pickup needs no delay after restarting Scoop")
	assert_true(bar._show_perfect_check(), "the current load still grades Perfect")
	bar._process(0.033)
	assert_false(bar._press_visible)
	live.held = false
	bar._process(0.033)
	assert_true(bar._press_visible, "stopping before the bite still allows a hand press")


func test_another_pulse_inside_the_band_cannot_inherit_the_frozen_prompt() -> void:
	var live := Holding.new()
	player.input = live
	var bar: Hotbar = autofree(Hotbar.new())
	bar.patch = player
	var cap := player.capacity()
	player.compartment.reserve(cap * 0.9078)
	live.held = false
	bar._process(0.033)
	assert_true(bar._press_visible, "no next bite when Scoop is released")
	# After a turn toward new junk the next reservation still fits, but
	# holding again means the next pickup is only 317 ms away.
	player.compartment.reserve(cap * 0.0751)
	player._scoop_timer = 0.317
	live.held = true
	assert_false(bar._press_cue(), "the 90.78% offer belonged to a different load")
	bar._process(0.033)
	assert_false(bar._press_visible)
	assert_true(bar._show_perfect_check(), "98.29% still earns the bonus")
	live.held = false
	bar._process(0.033)
	assert_true(bar._press_visible)


func test_perfect_prompt_is_brief_and_only_offers_a_working_press() -> void:
	var bar: Hotbar = autofree(Hotbar.new())
	bar.patch = player
	var live := PlayerInput.new()
	player.input = live
	GameState.upgrades["compartment_size"] = 6
	player.compartment.add("plastic", 34.0)
	bar.set_hopper(player.compartment.fill, player.capacity())
	bar._process(0.016)
	assert_false(bar._press_cue())
	player.compartment.reserve(4.0)
	bar._process(0.016)
	assert_true(bar._press_cue(), "a player can commit the incoming pieces")
	assert_false(bar._can_take_input(), "the cue does not unlock tool cycling")
	player.cine_hold = true
	assert_false(bar._press_cue())
	player.cine_hold = false
	GameState.upgrades["auto_compactor"] = 1
	assert_false(bar._press_cue())
	GameState.upgrades.erase("auto_compactor")
	GameState.upgrades.erase("baler")
	assert_false(bar._press_cue())
	GameState.upgrades["baler"] = 1
	var bindings := InputMap.action_get_events("cube")
	InputMap.action_erase_events("cube")
	var unbound := bar._press_cue()
	for ev: InputEvent in bindings:
		InputMap.action_add_event("cube", ev)
	assert_false(unbound, "an unbound action keeps the check without a phantom key")
	live.enabled = false
	assert_false(bar._press_cue())
	live.enabled = true
	assert_false(bar._press_cue(), "the input that closed the menu is still swallowed")
	player.input = PlayerInput.new()
	assert_true(bar._press_cue())
	bar._process(1.1)
	assert_false(bar._press_cue())
	assert_eq(bar._hopper_color(), UITheme.meter_colors()["good"], "the reading stays")
	player.compartment.reserve(6.0)
	bar._process(0.016)
	assert_false(bar._press_cue(), "overfull")
	player.compartment.from_dict({})
	player.compartment.add("plastic", 40.0)
	bar.set_hopper(player.compartment.fill, player.capacity())
	bar._process(0.016)
	assert_true(bar._press_cue(), "a fresh opportunity")
	player.start_cube()
	assert_false(bar._press_cue(), "a busy ram cannot accept another tap")


func test_held_multi_lock_allows_half_a_second_to_press_before_the_last_flight_lands() -> void:
	yard.field = HexField.new()
	yard.field.hex_size = 10.0
	controls.scoop = true
	var bar: Hotbar = autofree(Hotbar.new())
	bar.patch = player
	var dt := 1.0 / 120.0
	for setup: Array in [[1, 0, 1], [3, 2, 2], [6, 3, 5], [6, 4, 15]]:
		GameState.upgrades = {"baler": 1, "compartment_size": setup[0],
			"multi_lock": setup[1], "scoop_speed": setup[2]}
		for i in 480:
			player._handle_scoop(dt)
			bar._process(dt)
			if bar._in_band():
				break
			player.compartment.add("plastic", player.compartment.pending)
		assert_true(bar._in_band(), str(setup))
		assert_lt(player.compartment.ratio(player.capacity()), 0.9, "last pickup still incoming")
		for i in 60:
			player._handle_scoop(dt)
		controls.cube = true
		player._handle_cubing(dt)
		assert_eq(player._cubing, Patch.CUBE_TIME)
		player.compartment.add("plastic", player.compartment.pending)
		player._crunched = true
		player._handle_cubing(1.2)
		assert_true(player._ejected_bale.info.perfect, str(setup))
		player._handle_cubing(0.6)


func test_grab_the_fresh_bale_on_release_even_beside_an_older_one() -> void:
	var older := JunkCube.create(BigNum.from_float(1.0), {})
	yard.add_cube(older)
	older.position = Vector3(0, 0, -0.35)
	_press()
	assert_false(player._cube_spawned)
	_use()
	assert_true(player.carried.is_empty())
	player._handle_cubing(Patch.CUBE_TIME * 0.04)
	player._handle_interact()
	assert_true(player.carried.is_empty(), "the earlier tap was not queued")
	assert_gt(player._cubing, 0.5)
	var fresh := player._ejected_bale
	assert_not_null(fresh)
	assert_same(player.pickup_target(), fresh)
	player._update_hints(0.01)
	assert_eq(player.prompt, "pick_up")
	_use()
	assert_eq(player.carried.size(), 1)
	assert_true(fresh.carried)
	assert_false(older.carried)
	_use()
	assert_true(fresh.carried, "no repeat, drop or extra pickup as the hatch closes")
	assert_eq(yard.interactions, 0)
	player._handle_cubing(0.6)
	assert_true(player.carried.has(fresh))
	assert_null(player._ejected_bale)
	assert_eq(player.compartment.fill, 0.0)


func test_lifting_a_crew_bale_transfers_the_delivery_to_lumi() -> void:
	var bale := JunkCube.create(BigNum.from_float(16.0), {"perfect": true})
	yard.add_cube(bale)
	bale.position = Vector3(0, 0.45, -0.5)
	bale.set_meta("crew_delivery", true)
	assert_same(player.pickup_target(), bale)
	assert_true(bale.has_meta("crew_delivery"), "looking at a belt delivery leaves it alone")
	_use()
	assert_true(player.carried.has(bale))
	assert_false(bale.has_meta("crew_delivery"))
	if not player.carried.is_empty():
		assert_false(player.to_dict().carried[0].crew_delivery)


func test_old_or_invalid_guide_slot_cannot_redirect_an_ordinary_bale(slot: Variant = use_parameters([null, "0", -1, 0.5, 1])) -> void:
	var cargo := {"carried": [{"value": BigNum.from_float(16.0).serialize()}]}
	if slot != null:
		cargo["guided_bale"] = slot
	yard.objectives = autofree(Objectives.new())
	player.restore_cargo(cargo)
	assert_eq(player.carried.size(), 1)
	assert_null(yard.objectives.offered_bale)
	assert_false(player.to_dict().has("guided_bale"))


func test_continue_clears_an_old_crew_tag_on_lumis_stack() -> void:
	var cargo := {"carried": [{"value": BigNum.from_float(16.0).serialize(), "perfect": true, "crew_delivery": true}]}
	player.restore_cargo(cargo)
	assert_eq(player.carried.size(), 1)
	if player.carried.is_empty():
		return
	var bale := player.carried[0]
	assert_false(bale.has_meta("crew_delivery"))
	assert_true(bale.info.perfect)
	assert_eq(bale.value.to_float(), 16.0)
	assert_false(player.to_dict().carried[0].crew_delivery)


func test_step_in_to_use_bench_then_turn_to_lift_a_bale_inside_its_reach() -> void:
	yard.bench = true
	var bale := JunkCube.create(BigNum.from_float(10.0), {})
	yard.add_cube(bale)
	bale.position = Vector3(1.0, 0.5, 0.2)
	player._update_hints(0.01)
	assert_eq(player.prompt, "E   Open the workbench")
	_use()
	assert_eq(yard.interactions, 1)
	assert_true(player.carried.is_empty())
	yard.bench_at = Vector3.FORWARD * 1.45
	assert_same(player.pickup_target(), bale, "the bale is nearer at the edge of the bench")
	yard.bench_at = Vector3.FORWARD
	bale.position = Vector3(0.08, 0.65, 0.12)
	assert_same(player.pickup_target(), bale, "a load directly underneath Lumi is always reachable")
	bale.position = Vector3(0.0, 0.45, 1.12)
	player.rotate_y(PI)
	player._update_hints(0.01)
	assert_eq(player.prompt, "pick_up")
	_use()
	assert_true(player.carried.has(bale))
	assert_eq(yard.interactions, 1)


func test_facing_the_bench_does_not_pick_up_the_bale_behind_lumi() -> void:
	# First Bot Bay purchase. Project the recorded poses into Lumi's ground plane.
	yard.bench = true
	yard.bench_at = Vector3(-0.97, 0.0, -2.45)
	var bale := JunkCube.create(BigNum.from_float(16.12), {})
	yard.add_cube(bale)
	bale.position = Vector3(0.87, 0.3, -0.91)
	assert_same(player.pickup_target(), bale, "a nearer bale in front is still available")
	bale.position = Vector3(0.87, 0.3, 0.91)
	assert_same(player.nearest_loose_cube(), bale)
	player._update_hints(0.01)
	assert_eq(player.prompt, "E   Open the workbench")
	_use()
	assert_eq(yard.interactions, 1)
	assert_true(player.carried.is_empty())
	if not player.carried.is_empty():
		return
	player.rotate_y(PI)
	player._update_hints(0.01)
	assert_eq(player.prompt, "pick_up")
	_use()
	assert_true(player.carried.has(bale))
	assert_eq(yard.interactions, 1)


class BayProbe extends BotBay:
	var used := 0

	func open() -> void:
		used += 1


class HireOffer extends Objectives:
	var offer: Dictionary

	func current() -> Dictionary:
		return offer


func test_bot_bay_keeps_partial_and_full_stacks_while_the_rim_and_drop_still_work() -> void:
	GameState.upgrades["carry_stack"] = 1
	assert_eq(player.carry_cap(), 2)
	var cubes := Node3D.new()
	cubes.name = "Cubes"
	yard.add_child(cubes)
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	var bay := BayProbe.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.place(Transform3D(Basis.IDENTITY, Vector3(0, 0, -2)))
	bay.visible = true
	var first := JunkCube.create(BigNum.from_float(10.0), {})
	var loose := JunkCube.create(BigNum.from_float(12.0), {})
	yard.add_cube(first)
	yard.add_cube(loose)
	player.position = bay.stand_point()
	player.pick_up(first)
	loose.position = bay.stand_point()
	player._update_hints(0.01)
	assert_eq(player.prompt, tr("E   open the Bot Bay"))
	assert_null(player.pickup_target(), "a spare slot must not steal the hire button")
	_use()
	assert_eq(bay.used, 1)
	assert_eq(player.carried, [first])
	player.position = bay.stand_point() + Vector3(1.8, 0, 0)
	player._update_hints(0.01)
	assert_eq(player.prompt, "pick_up")
	assert_same(player.pickup_target(), loose)
	_use()
	assert_eq(player.carried, [first, loose])
	assert_eq(bay.used, 1)
	player.position = bay.stand_point()
	player._update_hints(0.01)
	assert_eq(player.prompt, tr("E   open the Bot Bay"))
	_use()
	assert_eq(bay.used, 2)
	assert_eq(player.carried, [first, loose], "opening the Bay must not drop the top bale")
	controls.drop = true
	player._handle_interact()
	assert_eq(player.carried, [first], "the dedicated drop button still unloads one bale")
	assert_same(loose.get_parent(), cubes)
	assert_eq(bay.used, 2)


## A MacBook's play, 26 Dec 2026: a bale pressed right beside the Bay could not be picked up, E opened the Bay.
func test_a_bale_beside_the_bot_bay_goes_first_when_he_looks_at_it_or_it_is_nearer() -> void:
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	var bay := BayProbe.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.place(Transform3D(Basis.IDENTITY, Vector3(0, 0, -2)))
	bay.visible = true
	var bale := JunkCube.create(BigNum.from_float(10.0), {})
	yard.add_cube(bale)
	player.position = bay.stand_point()
	var ahead := player.forward()
	bale.position = player.position + ahead * 1.1
	assert_same(player.pickup_target(), bale, "he looks at it")
	bale.position = player.position - ahead * 1.1
	assert_null(player.pickup_target(), "behind him: the console")
	player.position = bay.stand_point() + ahead.cross(Vector3.UP) * 0.9
	bale.position = player.position + ahead.cross(Vector3.UP) * 0.5
	assert_same(player.pickup_target(), bale, "nearer than the console")
	bale.position = bay.stand_point()
	assert_null(player.pickup_target(), "on the console: the Bay")


func test_optional_hire_works_through_a_pile_with_the_beam_still_on_the_street(job: String = use_parameters(["hex3", "hex10"])) -> void:
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	var card := HireOffer.new()
	card.offer = {"id": job}
	var flag := "_scoopie_offer" if job == "hex3" else "_haul_offer"
	card.offer[flag] = true
	yard.objectives = autofree(card)
	yard.objectives.waypoint = autofree(Waypoint.new())
	yard.objectives.waypoint.set_target(Vector3(13, 0, 0))
	var bay := BayProbe.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.place(Transform3D(Basis.IDENTITY, Vector3(0, 0, -2)))
	bay.visible = true
	var bale := JunkCube.create(BigNum.from_float(10.0), {})
	yard.add_cube(bale)
	bale.position = bay.stand_point()
	player.position = bale.position + Vector3(1.55, 0, 0)
	player._update_hints(0.01)
	assert_eq(player.prompt, tr("E   open the Bot Bay"))
	_use()
	assert_true(player.carried.is_empty())
	assert_eq(bay.used, 1)
	player.position = bale.position + Vector3(1.8, 0, 0)
	player._update_hints(0.01)
	assert_eq(player.prompt, "pick_up")
	assert_same(player.pickup_target(), bale, "still reachable from the edge")
	card.offer.erase(flag)
	player.position = bale.position + Vector3(1.55, 0, 0)
	player._update_hints(0.01)
	assert_eq(player.prompt, "pick_up", "the wider pad ends with the offer")
	_use()
	assert_true(player.carried.has(bale))
	assert_eq(bay.used, 1)


func test_second_hire_with_a_bale_on_the_marked_pad_at_home_and_away() -> void:
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	yard.objectives = autofree(Objectives.new())
	yard.objectives.waypoint = autofree(Waypoint.new())
	var bale := JunkCube.create(BigNum.from_float(10.0), {})
	yard.add_cube(bale)
	for key in [BotBay.HOME, "9"]:
		var bay := BayProbe.new()
		yard.add_child(bay)
		bay.setup(yard, key)
		bay.place(Transform3D(Basis.IDENTITY, Vector3(0, 0, -2)))
		bale.position = bay.stand_point()
		player.position = bale.position + Vector3(1.48, 0, 0)
		bay.visible = false
		assert_same(player.pickup_target(), bale, "unbuilt Bays take no input")
		bay.visible = true
		yard.objectives.waypoint.set_target(Vector3(13, 0, 0))
		assert_same(player.pickup_target(), bale, "a different job doesn't take over the rim")
		yard.objectives.waypoint.set_target(bay.stand_point())
		player._update_hints(0.01)
		assert_eq(player.prompt, tr("E   open the Bot Bay"))
		assert_null(player.pickup_target(), "Juno and the button agree on the pad")
		_use()
		assert_true(player.carried.is_empty())
		assert_eq(bay.used, 1)
		if not player.carried.is_empty():
			return
		player.position = bale.position + Vector3(1.8, 0, 0)
		player._update_hints(0.01)
		assert_eq(player.prompt, "pick_up")
		assert_same(player.pickup_target(), bale, "the same bale is reachable from beside the pad")
		bay.visible = false
	_use()
	assert_true(player.carried.has(bale))


func test_claimed_distant_or_removed_bale_cannot_be_taken_during_release() -> void:
	_press()
	player._handle_cubing(0.1)
	var fresh := player._ejected_bale
	yard.bench = true
	_use()
	player._update_hints(0.01)
	assert_eq(player.prompt, "")
	assert_true(player.carried.is_empty())
	yard.bench = false
	fresh.claimed = true
	_use()
	assert_true(player.carried.is_empty())
	fresh.claimed = false
	var at := fresh.position
	fresh.position = Vector3(7, 0, 0)
	_use()
	assert_true(player.carried.is_empty())
	fresh.position = at
	fresh.queue_free()
	_use()
	assert_true(player.carried.is_empty())
	assert_eq(yard.interactions, 0)


func test_full_signal_once_per_load_even_with_a_held_scoop() -> void:
	watch_signals(EventBus)
	controls.scoop = true
	var cap := player.capacity()
	player.compartment.reserve(cap)
	player._handle_scoop(0.1)
	assert_signal_emit_count(EventBus, "compartment_changed", 0, "still flying")
	player.compartment.add("paper", cap)
	player._scoop_busy = 0.4
	for tick in 40:
		player._handle_scoop(0.1)
	assert_eq(player._scoop_busy, 0.0)
	assert_signal_emit_count(EventBus, "compartment_changed", 1)
	controls.scoop = false
	player._handle_scoop(0.1)
	controls.scoop = true
	player._handle_scoop(0.1)
	assert_signal_emit_count(EventBus, "compartment_changed", 1, "a second tap is the same load")
	player.compartment.take_all()
	controls.scoop = false
	player._handle_scoop(0.1)
	player.compartment.add("metal", cap)
	controls.scoop = true
	player._handle_scoop(0.1)
	assert_signal_emit_count(EventBus, "compartment_changed", 2)


func test_press_still_holds_until_ejection_then_walking_resumes() -> void:
	player.enable_sphere(SphereSurface.new(1840.0), null)
	player.place_on_sphere(Vector3.UP * 1840.0, Vector3.FORWARD)
	controls.world_space = true
	controls.stick = Vector3.RIGHT
	_press()
	controls.boost = true
	player._move(0.016)
	assert_almost_eq(player.global_position.x, 0.0, 0.0001)
	controls.boost = false
	player._handle_cubing(0.1)
	player._move(0.016)
	assert_gt(player.global_position.x, 0.0)
	assert_eq(player.sphere_motor.boost_t, 0.0, "a boost released before ejection is never replayed")
	assert_false(player.can_hop(), "controller use cannot accidentally jump on ejection")


func test_short_boost_during_hatch_close_reaches_the_motor(pad: bool = use_parameters([false, true])) -> void:
	var device := Settings.last_input_pad
	player.enable_sphere(SphereSurface.new(1840.0), null)
	player.place_on_sphere(Vector3.UP * 1840.0, Vector3.FORWARD)
	var live := SphereInput.new()
	player.input = live
	_press()
	if pad:
		InputProbe.axis(JOY_AXIS_LEFT_Y, -1.0)
		InputProbe.pad_btn(JOY_BUTTON_LEFT_STICK, true)
	else:
		InputProbe.key(KEY_W, true)
		InputProbe.key(KEY_SHIFT, true)
	var dt := 1.0 / 120.0
	live.update(dt)
	assert_true(live.boost_held())
	player._move(dt)
	var motor := player.sphere_motor
	assert_eq(motor.boost_t, 0.0, "the active ram still locks the drive")
	player._handle_cubing(0.10)
	assert_true(player._cube_spawned)
	assert_gt(player._cubing, 0.4)
	for i: int in 48:
		live.update(dt)
		player._move(dt)
		player._handle_cubing(dt)
	assert_gt(player._cubing, 0.0, "the whole boost fits inside the closing animation")
	assert_almost_eq(motor.boost_t, 0.4 / motor.boost_ramp, 0.0001)
	assert_false(player.can_hop(), "the shared use button still picks up the fresh bale")
	if pad:
		InputProbe.pad_btn(JOY_BUTTON_LEFT_STICK, false)
	else:
		InputProbe.key(KEY_SHIFT, false)
	var ramp := motor.boost_t
	live.update(dt)
	player._move(dt)
	assert_lt(motor.boost_t, ramp, "release ramps down even before the hatch shuts")
	InputProbe.all_up()
	Settings.last_input_pad = device
	await wait_process_frames(2)  # SphereInput installs InputGuard on the next frame.


func test_held_scoop_starts_a_separate_load_on_perfect_ejection() -> void:
	GameState.upgrades["multi_lock"] = 2
	GameState.upgrades["compartment_size"] = 4
	yard.field = HexField.new()
	yard.field.hex_size = 10.0
	var bite := SphereField.FLAT_BITE_VOL
	var initial := player.capacity() * 0.9 - 0.3
	player.compartment.add("plastic", initial)
	controls.scoop = true
	player._handle_scoop(0.01)
	assert_gt(player._scoop_timer, 0.5, "the manual Perfect window is still running")
	controls.cube = true
	player._handle_cubing(0.01)
	player._crunched = true
	controls.cube = true  # second tap while the first load's last piece is still arriving
	player._handle_cubing(1.2)
	player._handle_scoop(1.2)  # [O082] the scoop ticks through the 1.2 s press too (the ram blocks it)
	assert_null(player._ejected_bale)
	assert_almost_eq(player.compartment.pending, bite, 0.0001, "the ram blocks any extra scoop")
	player._piece_arrived("plastic", bite, Callable())
	var expected := Economy.evaluate_cube(player.compartment.contents, player.capacity())
	watch_signals(EventBus)
	player._handle_cubing(0.01)
	var bale := player._ejected_bale
	assert_not_null(bale)
	assert_gt(player._cubing, 0.0)
	assert_eq(player.compartment.fill, 0.0)
	player._handle_scoop(0.01)
	assert_almost_eq(player.compartment.pending, 3.0 * bite, 0.0001, "first pulse on the ejection frame")
	assert_true(bale.info.perfect)
	assert_almost_eq(float(bale.info.volume), initial + bite, 0.0001)
	assert_almost_eq(bale.value.to_float(), (expected.value as BigNum).to_float(), 0.0001)
	assert_signal_emit_count(EventBus, "compartment_changed", 1, "one empty chest signal")
	player._piece_arrived("paper", 3.0 * bite, Callable())
	player._handle_cubing(0.6)
	player._handle_cubing(0.01)
	assert_lte(player._cubing, 0.0, "no tap saved for a second press")
	assert_almost_eq(player.compartment.fill, 3.0 * bite, 0.0001)


func test_scoop_tap_must_still_be_held_or_repeated_after_ejection() -> void:
	yard.field = HexField.new()
	yard.field.hex_size = 10.0
	_press()
	controls.scoop = true
	player._handle_scoop(0.01)
	controls.scoop = false
	player._handle_cubing(0.1)
	player._handle_scoop(0.01)
	assert_eq(player.compartment.reserved_fill(), 0.0)
	controls.scoop = true
	player._handle_scoop(0.01)
	assert_almost_eq(player.compartment.pending, SphereField.FLAT_BITE_VOL, 0.0001)


func test_auto_bale_starts_the_new_load_on_ejection_without_shortening_the_ram_cycle() -> void:
	GameState.upgrades["auto_compactor"] = 1
	yard.field = HexField.new()
	yard.field.hex_size = 10.0
	_press()
	controls.scoop = true
	player._handle_scoop(0.01)
	assert_eq(player.compartment.reserved_fill(), player.capacity(), "the first load is sealed")
	player._handle_cubing(0.1)
	var first := player._ejected_bale
	player._handle_scoop(0.01)
	assert_almost_eq(player.compartment.pending, SphereField.FLAT_BITE_VOL, 0.0001)
	assert_almost_eq(float(first.info.volume), player.capacity(), 0.0001)
	assert_gt(player._cubing, 0.0)
	player._piece_arrived("paper", SphereField.FLAT_BITE_VOL, Callable())
	controls.scoop = false
	player._handle_cubing(0.6)
	player._handle_scoop(0.01)
	assert_lte(player._cubing, 0.0, "a part load stays with Lumi")
	assert_almost_eq(player.compartment.fill, SphereField.FLAT_BITE_VOL, 0.0001)


func test_auto_bale_restarts_once_if_a_second_full_load_lands_before_the_hatch_closes() -> void:
	GameState.upgrades["auto_compactor"] = 1
	_press()
	player._handle_cubing(0.1)
	var first := player._ejected_bale
	var cap := player.capacity()
	player._reserve_piece(cap)
	player._piece_arrived("paper", cap, Callable())
	controls.scoop = true
	player._handle_scoop(0.01)
	assert_same(player._ejected_bale, first)
	assert_true(player._cube_spawned)
	assert_false(player._full_feedback_sent, "no manual full-chest buzz between automatic presses")
	controls.scoop = false
	player._handle_cubing(0.6)
	player._handle_scoop(0.01)
	assert_eq(player._cubing, Patch.CUBE_TIME)
	assert_false(player._cube_spawned)
	player._crunched = true
	player._handle_cubing(1.2)
	var second := player._ejected_bale
	assert_ne(first, second)
	assert_almost_eq(float(second.info.volume), cap, 0.0001)
	player._handle_cubing(0.6)
	player._handle_scoop(0.01)
	assert_lte(player._cubing, 0.0)
	assert_eq(player.compartment.reserved_fill(), 0.0)
	assert_eq(yard.get_child_count(), 3, "Lumi and exactly two bales")


func test_auto_bale_recovers_a_full_load_after_continue_once_controls_return() -> void:
	GameState.upgrades["auto_compactor"] = 1
	var keys := PlayerInput.new()
	keys.enabled = false
	player.input = keys
	player.compartment.add("metal", player.capacity())
	var saved := player.compartment.to_dict()
	player.compartment.from_dict(saved)
	player._handle_scoop(0.01)
	assert_eq(player._cubing, 0.0)
	keys.enabled = true
	player.cine_hold = true
	player._handle_scoop(0.01)
	assert_eq(player._cubing, 0.0)
	player.cine_hold = false
	player._handle_scoop(0.01)
	assert_eq(player._cubing, Patch.CUBE_TIME)


func test_menu_and_film_input_do_not_trigger_a_scoop_or_later_press() -> void:
	yard.field = HexField.new()
	yard.field.hex_size = 10.0
	_press()
	player._handle_cubing(0.1)
	var keys := PlayerInput.new()
	keys.enabled = false
	player.input = keys
	Input.action_press("scoop")
	Input.action_press("cube")
	player._handle_scoop(0.01)
	player._handle_cubing(0.01)
	Input.action_release("scoop")
	Input.action_release("cube")
	keys.enabled = true
	assert_eq(player.compartment.reserved_fill(), 0.0)
	player.compartment.add("paper", 2.0)
	player._handle_cubing(0.6)
	player._handle_cubing(0.01)
	assert_lte(player._cubing, 0.0)
	player.input = controls
	controls.scoop = true
	controls.cube = true
	player.cine_hold = true
	player._handle_scoop(0.01)
	player._handle_cubing(0.01)
	controls.scoop = false
	player.cine_hold = false
	player._handle_cubing(0.01)
	assert_lte(player._cubing, 0.0)
	assert_eq(player.compartment.reserved_fill(), 2.0, "cinematic input stays in the film")


func test_paid_scoop_speed_levels_stay_distinct_on_the_physics_clock() -> void:
	# Continuous loose salvage. Empty between pulses to measure the tool
	# by itself, without waiting on delivery, a full chest or a press.
	yard.field = HexField.new()
	yard.field.hex_size = 10.0
	for hz: int in [60, 120]:
		var last := 0
		var dt := 1.0 / hz
		for level: int in range(16):
			GameState.upgrades["scoop_speed"] = level
			controls.scoop = false
			player._handle_scoop(dt)
			controls.scoop = true
			var count := 0
			for tick in 3 * hz:
				player._handle_scoop(dt)
				if player.compartment.pending > 0.0:
					count += 1
					player.compartment.from_dict({})
			var rate := player.stat("scoop_rate")
			var label := "Scoop Speed %d at %d Hz" % [level, hz]
			assert_almost_eq(float(count), rate * 3.0, 1.0, label)
			assert_gt(count, last, label)
			last = count


func test_scoop_never_banks_a_pulse_across_gaps_or_a_hitch() -> void:
	yard.field = HexField.new()
	yard.field.hex_size = 10.0
	controls.scoop = true
	GameState.upgrades["scoop_speed"] = 13
	var probe := player as ScoopProbe
	var interval := 1.0 / player.stat("scoop_rate")
	var bite := SphereField.FLAT_BITE_VOL
	probe._handle_scoop(0.01)
	probe.in_reach = false
	for i in 15:
		probe._handle_scoop(0.01)
	probe.in_reach = true
	probe._handle_scoop(0.01)
	assert_almost_eq(probe._scoop_timer, interval, 0.0001)
	assert_almost_eq(probe.compartment.pending, bite * 2.0, 0.0001)
	probe._handle_scoop(1.0)
	assert_almost_eq(probe._scoop_timer, interval, 0.0001)
	assert_almost_eq(probe.compartment.pending, bite * 3.0, 0.0001)


func test_press_shows_grade_and_leaves_the_money_receipt_to_the_sale() -> void:
	var cash := GameState.get_currency("cubes").to_float()
	var plain := Economy.evaluate_cube({"plastic": 5.0, "metal": 3.0}, 10.0, 7.0)
	var sorted := Economy.evaluate_cube({"plastic": 5.0}, 10.0, 7.0)
	var perfect := Economy.evaluate_cube({"plastic": 5.0, "metal": 4.5}, 10.0, 7.0)
	var both := Economy.evaluate_cube({"plastic": 9.5}, 10.0, 7.0)
	var last_bite := Economy.evaluate_cube({"plastic": 5.0, "metal": 5.5}, 10.0, 7.0)
	var stuffed := Economy.evaluate_cube({"plastic": 5.0, "metal": 7.0}, 10.0, 7.0)
	assert_eq(player.press_grade(plain), tr("BALE READY"))
	assert_eq(player.press_grade(last_bite), player.press_grade(plain), "no penalty inside the tolerance")
	assert_true(last_bite.lumpy, "collection credit stays unchanged")
	assert_string_contains(player.press_grade(sorted), "×2")
	assert_string_contains(player.press_grade(perfect), "×1.5")
	assert_string_contains(player.press_grade(both), "×3")
	assert_eq(player.press_grade(stuffed), "OVERSTUFFED", "no bonus, no loss against a loose load")
	both["streak_bonus"] = 0.15
	assert_string_contains(player.press_grade(both), "×3.45")
	plain["streak_bonus"] = 0.06
	assert_string_contains(player.press_grade(plain), "×1.06")
	_press()
	player._handle_cubing(0.1)
	assert_eq(GameState.get_currency("cubes").to_float(), cash, "the fresh bale is unpaid")
	var grade := player.press_grade(player._ejected_bale.info)
	assert_string_contains(grade, "×3")
	assert_false(grade.contains("+"))


func test_hand_mode_restores_a_real_perfect_cue_and_never_duplicates_a_queued_load() -> void:
	var prior := CradleMode.profile
	var writing := CradleMode.persist
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.persist = false
	GameState.upgrades["auto_compactor"] = 1
	player.input = PlayerInput.new()
	var bar: Hotbar = autofree(Hotbar.new())
	bar.patch = player
	player.compartment.add("metal", player.capacity())
	bar.set_hopper(player.compartment.fill, player.capacity())
	bar._process(0.016)
	assert_false(bar._press_cue())
	assert_true(Pace.set_automatic_press(false))
	player._handle_scoop(0.01)
	assert_eq(player._cubing, 0.0)
	assert_true(bar._press_cue(), "the Perfect cue returns for a full chest")
	assert_true(Pace.set_automatic_press(true))
	player._handle_scoop(0.01)
	assert_eq(player._cubing, Patch.CUBE_TIME)
	assert_true(Pace.set_automatic_press(false))
	assert_false(bar._press_cue(), "a paid load is already committed")
	player._crunched = true
	player._handle_cubing(Patch.CUBE_TIME * 0.75)
	var bale := player._ejected_bale
	assert_not_null(bale)
	if bale:
		assert_true(bale.info.perfect)
		assert_eq(float(bale.info.volume), player.capacity())
	player._handle_cubing(Patch.CUBE_TIME)
	player._handle_scoop(0.01)
	assert_true(player.compartment.is_empty())
	assert_lte(player._cubing, 0.0)
	CradleMode.profile = prior
	CradleMode.persist = writing


func _street_with_one_heavy_piece() -> SphereField:
	var grid := SphereGrid.for_freq(2)
	grid.radius_m = 1840.0
	var f := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	yard.field = f
	player.enable_sphere(SphereSurface.new(grid.radius_m), null)
	player.place_on_sphere(Vector3.UP * grid.radius_m, Vector3.FORWARD)
	var at := player.scoop_origin() + player.forward() * 0.45
	var cell := f.hex_at(at)
	f.hex_pieces[cell] = PackedInt32Array([0])
	f.materialized[cell] = 1
	f.piece_alive.append(1)
	f.piece_size.append(2)
	f.piece_pos.append(at)
	return f


func test_going_past_a_heavy_piece_does_not_scrub_across_it_on_the_next_step() -> void:
	var f := _street_with_one_heavy_piece()
	player.position.z = 2.0
	player._trail_step(0.11)
	player.position.z = 1.8
	player._trail_step(0.11)
	assert_almost_eq(player.trail_m, 0.2, 0.001)
	for z: float in [0.5, 0.0, -0.5, -1.4]:
		player.position.z = z
		player._trail_step(0.11)
	assert_almost_eq(player.trail_m, 0.2, 0.001, "walking away cannot scrub through a blocked stretch")
	player.position.z = -1.65
	player._trail_step(0.11)
	assert_almost_eq(player.trail_m, 0.45, 0.001, "a fresh strip starts as soon as the mouth is clear")
	assert_eq(f.piece_alive[0], 1)


func test_waiting_for_a_real_pickup_keeps_a_continuous_strip() -> void:
	var f := _street_with_one_heavy_piece()
	player.position.z = 0.7
	player._trail_step(0.11)
	player.position.z = 0.5
	player._trail_step(0.11)
	assert_eq(player.trail_m, 0.0)
	f.piece_alive[0] = 0
	player.position.z = 0.4
	player._trail_step(0.11)
	assert_almost_eq(player.trail_m, 0.3, 0.001)


func test_restarting_scoop_rechecks_the_ground_under_the_mouth() -> void:
	_street_with_one_heavy_piece()
	player.position.z = 2.0
	player._trail_step(0.11)
	controls.scoop = false
	player._handle_scoop(0.005)
	player.position.z = 0.1
	player._trail_step(0.01)
	player.position.z = 0.0
	player._trail_step(0.01)
	assert_eq(player.trail_m, 0.0)
