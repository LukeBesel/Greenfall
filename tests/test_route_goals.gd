extends GutTest
## A crew can take over before Lumi has personally sold ten bales.

class Yard extends Node3D:
	var goals: Goals
	var hub: Hub
	var fleet: Node
	var orbit: SliceOrbit
	var patch: Patch

	func bench_pos() -> Vector3:
		return Vector3(8.0, 0.0, 3.0)

class Crew extends Node:
	func count(kind: String) -> int:
		return 4 if kind in ["haulbug", "scoopie"] else 0

var _saved: Array
var _yard: Yard
var _card: Objectives


func before_each() -> void:
	_saved = [GameState.flags, GameState.world, GameState.stats, GameState.currencies,
		GameState._income_log, GameState.orbit, GameState.upgrades, PlanetCfg.current,
		CradleMode.persist, CradleMode.profile]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	PlanetCfg.current = "verdance"
	GameState.world = {"hub_level": 3}
	GameState.orbit = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState._income_log = []
	GameState.upgrades = {"baler": 1, "lift_strength": 2, "compartment_size": 6}
	# The 1x Signal Heights checkpoint. The early reward queue stopped at
	# cash_10 even after four yards, 274 robot bales and 130 cleared blocks.
	GameState.flags = {"goals_done": ["scoop_15", "dump_1", "upgrade_1", "bale_1",
		"baler_1", "cash_1", "lift_1", "hex_1", "upgrades_5"]}
	GameState.stats = {"cubes_cashed": 9, "robot_bales": 274, "hexes_cleaned": 130,
		"research_done": 1, "hubs_seen": 3, "hubs_woken": 3, "cubes_earned_total": [5.0, 4]}
	_yard = autofree(Yard.new())
	_yard.hub = autofree(Hub.new())
	_yard.hub.level = 3
	_yard.hub.data = Economy.read_json("res://data/hub.json")
	_yard.fleet = autofree(Crew.new())
	_yard.goals = autofree(Goals.new())
	_yard.goals.world = _yard
	_yard.goals.load_chain()
	_yard.goals.driven = true
	_card = autofree(Objectives.new())
	_card.world = _yard
	_card.chain = Economy.read_json("res://data/objectives.json").objectives
	_card.step = _card.chain.size()
	_card.revealed = true


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.world = _saved[1]
	GameState.stats = _saved[2]
	GameState.currencies = _saved[3]
	GameState._income_log = _saved[4]
	GameState.orbit = _saved[5]
	GameState.upgrades = _saved[6]
	PlanetCfg.current = _saved[7]
	CradleMode.persist = _saved[8]
	CradleMode.profile = _saved[9]


func _at_third_sale(perfect: int) -> void:
	GameState.flags = {}
	GameState.stats = {"cubes_cashed": 3, "cubes_made": 3, "perfect_cubes": perfect}
	_yard.goals.load_chain()
	_card.step = _card.chain.find_custom(func(d: Dictionary) -> bool: return d.id == "power")
	assert_gte(_card.step, 0)


func test_perfect_tip_tracks_actual_sales_and_retires_on_continue() -> void:
	_at_third_sale(0)
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	GameState.stats.cubes_cashed = 0
	var view := ObjectiveCard.new()
	add_child_autofree(view)
	view.bind(_card)
	var bonus := _yard.goals.first_perfect_index()
	assert_gte(bonus, 0)
	var before := view._why.text
	assert_string_contains(before, "40 cubes after 3 bales")
	assert_eq(_card.value_of(_card.current()), 0.0)
	view._step_t = ObjectiveCard.WHY_S - 0.1
	GameState.stats.perfect_cubes = 1
	view._set_texts(_card.current())
	assert_string_contains(view._why.text, "Perfect!")
	assert_eq(view._step_t, 0.0, "give the new sales direction its own reading time")
	GameState.stats.cubes_cashed = 2
	view._set_texts(_card.current())
	assert_string_contains(view._why.text, "Burn one more")
	assert_eq(_card.value_of(_card.current()), 2.0)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0, "the hint pays nothing")
	GameState.flags.goals_done = ["perfect_1"]
	_yard.goals.load_chain()
	assert_eq(_card.current().desc, _card.chain[_card.step].desc, "an already paid goal gets the normal control hint")
	GameState.flags.goals_done = []
	_yard.goals.load_chain()
	PlanetCfg.current = "ochre"
	assert_eq(_card.current().desc, _card.chain[_card.step].desc)
	TranslationServer.set_locale(locale)


func test_fresh_bale_teaches_pickup_instead_of_another_empty_press() -> void:
	_at_third_sale(0)
	GameState.stats.cubes_cashed = 0
	_yard.patch = autofree(Patch.new())
	var pilot := _yard.patch
	pilot.prompt = "pick_up"
	var pad := Settings.last_input_pad
	var locale := TranslationServer.get_locale()
	for lang: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		for use_pad: bool in [false, true]:
			Settings.last_input_pad = use_pad
			for perfect: int in [0, 1]:
				GameState.stats.perfect_cubes = perfect
				var lesson := Objectives.texts(_card.current())[1]
				assert_string_contains(lesson, "[%s]" % Settings.glyph("interact"))
				assert_false(lesson.contains("[%s]" % Settings.bale_prompt()))
				assert_eq(lesson.contains("40"), perfect == 1)
	Settings.last_input_pad = pad
	TranslationServer.set_locale(locale)
	pilot.carried.append(autofree(JunkCube.new()))
	assert_eq(_card.current().desc, tr("Carry your bale to the scale by the bin."), "pickup retires the press immediately")
	pilot.carried.clear()
	pilot.compartment.pending = 1.0
	assert_string_contains(_card.current().desc, "{cube}")
	pilot.compartment.pending = 0.0
	pilot.prompt = "shard"
	assert_string_contains(_card.current().desc, "{cube}")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)


func test_held_scoop_keeps_pickup_and_delivery_during_hatch_close(perfect: int = use_parameters([0, 1])) -> void:
	_at_third_sale(perfect)
	GameState.stats.cubes_cashed = 0
	_yard.patch = autofree(Patch.new())
	var pilot := _yard.patch
	pilot._cubing = Patch.CUBE_TIME * 0.3
	pilot._cube_spawned = true
	pilot.prompt = "pick_up"
	pilot.compartment.pending = 1.0
	var lesson := str(_card.current().desc)
	assert_string_contains(lesson, "{interact}")
	assert_false(lesson.contains("{cube}"), "another press would be discarded")
	pilot.compartment.pending = 0.0
	pilot.compartment.fill = 1.0
	assert_eq(_card.current().desc, lesson, "the next bite arrives before the hatch shuts")
	pilot.carried.append(autofree(JunkCube.new()))
	pilot.prompt = ""
	assert_eq(_card.current().desc, tr("Carry your bale to the scale by the bin."))
	pilot._cubing = 0.0
	assert_true(_card.current().desc.contains("{cube}"), "the new load can now be pressed")


func test_two_sale_choices_stay_in_expanded_goals_and_follow_the_wallet() -> void:
	_at_third_sale(1)
	GameState.stats.cubes_cashed = 2
	var panel: GoalsPanel = add_child_autofree(GoalsPanel.new())
	panel.process_mode = Node.PROCESS_MODE_DISABLED
	var view := panel.objective
	view.bind(_card)
	var original := TranslationServer.get_locale()
	for lang: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		GameState.currencies.cubes = BigNum.from_float(10)
		panel.expanded = false
		view._set_texts(_card.current())
		var compact := view._why.text.get_slice("\n", 0)
		assert_string_contains(view._why.text, tr("Optional bench upgrades"))
		assert_false(view._why.text.contains(tr("Carry Stack")))
		panel.expanded = true
		view._set_texts(_card.current())
		assert_true(view._why.text.begins_with(compact))
		assert_string_contains(view._why.text, tr("Carry Stack"))
		assert_string_contains(view._why.text, tr("Bale Pressure"))
		assert_lte(view.get_combined_minimum_size().x, ObjectiveCard.W, lang)
		GameState.currencies.cubes = BigNum.from_float(9.99)
		view._set_texts(_card.current())
		assert_string_contains(view._why.text, tr("Carry Stack"))
		assert_false(view._why.text.contains(tr("Bale Pressure")))
		GameState.currencies.cubes = BigNum.from_float(7.99)
		view._set_texts(_card.current())
		assert_eq(view._why.text, compact)
	TranslationServer.set_locale(original)


func test_720p_sale_tip_fits_with_the_current_button_and_translation() -> void:
	_at_third_sale(0)
	var locale := TranslationServer.get_locale()
	var was_pad := Settings.last_input_pad
	var bindings := InputMap.action_get_events("cube")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_Y
	InputMap.action_erase_events("cube")
	InputMap.action_add_event("cube", key)
	InputMap.action_add_event("cube", button)
	GameState.currencies.cubes = BigNum.from_float(10)
	var screen := SubViewport.new()
	screen.size = Vector2i(1280, 720)
	add_child_autofree(screen)
	var view := ObjectiveCard.new()
	screen.add_child(view)
	view.bind(_card)
	view.set_process(false)
	for lang: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		for sale: Array in [[0, 0], [1, 1], [2, 1], [2, 0]]:
			var sold := int(sale[0])
			GameState.stats.cubes_cashed = sold
			GameState.stats.perfect_cubes = sale[1]
			Settings.last_input_pad = sold != 1
			view._set_texts(_card.current())
			view.reset_size()
			await wait_process_frames(2)
			var label := view._why
			var glyph := PadGlyphs.event_name(button) if Settings.last_input_pad else Settings.event_label(key)
			assert_true(label.visible)
			assert_eq(label.text.contains(tr("Optional bench upgrades")), sold == 2)
			assert_string_contains(label.text, "[%s]" % glyph)
			assert_string_contains(label.text, "40")
			assert_lte(label.get_line_count(), 4, lang)
			assert_lte(view.size.x, screen.size.x * 0.25, lang)
			assert_lte(view.size.y, screen.size.y * 0.25, lang)
	InputMap.action_erase_events("cube")
	for event: InputEvent in bindings:
		InputMap.action_add_event("cube", event)
	Settings.last_input_pad = was_pad
	TranslationServer.set_locale(locale)


func test_final_deposit_stops_the_press_tip_before_the_completion_flash() -> void:
	_at_third_sale(1)
	GameState.stats.cubes_cashed = 2
	var view := ObjectiveCard.new()
	add_child_autofree(view)
	view.bind(_card)
	assert_true(view._why.visible)
	GameState.stats.cubes_cashed = 3
	view._hint_now = "Carry a bale"
	view._set_texts(_card.current())
	assert_false(view._why.visible or view._hint_row.visible)
	assert_eq(view._why.text, "")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	view.modulate.a = 1.0
	_card.complete()
	assert_string_contains(view._count.text, "+40")


func test_three_sales_fold_an_earned_perfect_into_the_existing_card_exactly_once() -> void:
	_at_third_sale(1)
	var g := _yard.goals
	var receipts := []
	g.completed.connect(func(i: int) -> void: receipts.append([g.chain[i].id, g.quiet]))
	var view := ObjectiveCard.new()
	add_child_autofree(view)
	view.bind(_card)
	view.modulate.a = 1.0
	var chapter_line := Chapters.done_text(_card.chapter())
	_card.complete()
	assert_eq(_card.press_bonus, 40)
	assert_eq(GameState.get_currency("cubes").to_float(), 40.0)
	assert_eq(receipts, [["perfect_1", true]], "no second announcement or unrelated reward")
	assert_eq(_card.last_notice, chapter_line, "only the existing story line goes out on the radio")
	assert_string_contains(view._count.text, "+40", "the current card shows the bonus")
	assert_false(view._why.visible, "the press instruction has finished")
	assert_eq(_card.chain[_card.step].id, "tower")
	assert_false(g.quiet)
	g.load_chain()
	assert_eq(g.fold_first_perfect(), 0, "Continue does not pay again")
	assert_eq(GameState.flags.goals_done.count("perfect_1"), 1)
	assert_eq(GameState.get_currency("cubes").to_float(), 40.0)
	_card.complete()
	assert_eq(_card.press_bonus, 0, "the next handoff loses the bonus label")


func _saved_sale(perfect: int) -> void:
	_at_third_sale(perfect)
	GameState.flags = {"objective_step": _card.step, "objectives_v2": true, "objectives_v3": true,
		"objectives_v4": true, "objectives_v5": true, "objectives_journey": true, "onboard_brief": true,
		"signal_tower": 0, "goals_done": ["scoop_15", "dump_1", "upgrade_1"]}


func _continue_sale() -> Objectives:
	# SliceOrbit loads the saved goals before the tower and objective migrations.
	_yard.goals = Goals.new()
	_yard.goals.world = _yard
	add_child_autofree(_yard.goals)
	SignalTower.migrate(_yard)
	var resumed := Objectives.new()
	resumed.world = _yard
	add_child_autofree(resumed)
	return resumed


func test_continue_between_third_sale_and_card_refresh(legacy: bool = use_parameters([false, true])) -> void:
	_saved_sale(1)
	if legacy:
		GameState.flags.objective_step = Objectives.ORDER_V4.find("power")
		GameState.flags.erase("objectives_v5")
		GameState.flags.erase("objectives_journey")
	var resumed := _continue_sale()
	assert_eq(resumed.current().id, "power")
	assert_eq(GameState.flags.objective_step, _card.step)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0, "loading itself pays nothing")
	resumed._refresh()
	assert_eq(resumed.press_bonus, 40)
	assert_eq(resumed.current().id, "tower")
	assert_eq(GameState.get_currency("cubes").to_float(), 85.0, "the usual three starter goals plus Perfect")
	var again := _continue_sale()
	assert_eq(again.current().id, "tower")
	assert_eq(_yard.goals.fold_first_perfect(), 0)
	assert_eq(GameState.flags.goals_done.count("perfect_1"), 1)
	assert_eq(GameState.get_currency("cubes").to_float(), 85.0)


func test_continue_silently_skips_a_finished_lesson_without_an_unpaid_perfect(
		paid: bool = use_parameters([false, true])) -> void:
	_saved_sale(1 if paid else 0)
	if paid:
		GameState.flags.goals_done.append("perfect_1")
	var resumed := _continue_sale()
	assert_eq(resumed.current().id, "tower")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_eq(GameState.flags.goals_done.count("perfect_1"), 1 if paid else 0)


func test_older_save_without_an_active_lesson_keeps_the_optional_goal() -> void:
	_saved_sale(1)
	GameState.flags.erase("objective_step")
	GameState.stats.junk_dumps = 3
	var resumed := _continue_sale()
	assert_eq(resumed.current().id, "tower", "no replay of old steps")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_gte(_yard.goals.first_perfect_index(), 0)


func test_three_ordinary_bales_keep_the_next_step_and_future_perfect_eligible() -> void:
	_at_third_sale(0)
	_card.complete()
	assert_eq(_card.press_bonus, 0)
	assert_false(_yard.goals._done.has("perfect_1"))
	assert_eq(_card.chain[_card.step].id, "tower")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	GameState.stats.perfect_cubes = 1
	PlanetCfg.current = "ochre"
	assert_eq(_yard.goals.fold_first_perfect(), 0, "no advance for a different planet")
	PlanetCfg.current = "verdance"
	var target := _yard.goals.chain.find_custom(func(d: Dictionary) -> bool: return d.id == "perfect_1")
	_yard.goals.complete(target)
	assert_eq(GameState.get_currency("cubes").to_float(), 40.0, "normal late reward is still available")


func test_signal_handoff_and_continue_keep_the_route_ahead_of_unmet_starter_jobs() -> void:
	var g := _yard.goals
	_card.step -= 1
	assert_eq(_card.current().id, "hub_wake_4")
	assert_false(_card._fold_front(), "the story still owns the card")
	assert_true(g.absorb().is_empty(), "the starter payout cadence has not changed")
	_card.step += 1
	assert_eq(_card.current().id, "base_4")
	assert_true(_card._fold_front())
	assert_true(g._done.has("hex_20") and g._done.has("base_3"))
	assert_false(g._done.has("cash_10"))
	assert_eq(GameState.stats.cubes_cashed, 9)
	g.load_chain()
	assert_eq(_card.current().id, "base_4")
	assert_eq(_card.step_target(_card.current()).to, "hex", "save for the upgrade")
	var cost: Dictionary = _yard.hub.level_def(4).cost
	for key: String in cost:
		GameState.currencies[key] = BigNum.from_float(cost[key])
	var ready := _card.step_target(_card.current())
	assert_eq(ready.to, "bench")
	assert_eq(ready.row, ["patch", "hub_level"])
	assert_eq(ready.pos, _yard.bench_pos())
	GameState.world.hub_level = 4
	_yard.hub.level = 4
	assert_true(_card._fold_front())
	assert_eq(_card.current().id, "hub_fly_5")
	GameState.stats.hubs_seen = 4
	assert_true(_card._fold_front())
	assert_eq(_card.current().id, "hub_wake_5")
	GameState.stats.hubs_woken = 4
	assert_true(_card._fold_front())
	assert_eq(_card.current().id, "rocket_tier_3")


class FieldYard extends FarYard:
	func site() -> int:
		return sites.purpose.site

	func bench_point() -> Variant:
		return Vector3(-8, 0, 7)


class Tray extends Control:
	var expanded := false


func _restored_yard(id: String) -> Depot:
	GameState.orbit.rocket_owned = true
	GameState.flags.rocket_tier = 3 if id == "base_5" else 2
	if id != "base_4":
		GameState.flags.goals_done.append_array(["base_4", "hub_fly_5", "hub_wake_5"])
		GameState.world.hub_level = 4
		_yard.hub.level = 4
	if id == "base_5":
		GameState.flags.goals_done.append("rocket_tier_3")
	_yard.goals.load_chain()
	_yard.orbit = autofree(SliceOrbit.new())
	_yard.orbit.w = _yard
	var sites: OrbitSites = autofree(OrbitSites.new())
	_yard.orbit.sites = sites
	sites.so = _yard.orbit
	sites.sm = autofree(SiteManager.new())
	sites.purpose = autofree(HubPurpose.new())
	sites.purpose.sites = sites
	sites.purpose.site = _card.plan_site(4 if id == "base_4" else 5)
	var yard := FieldYard.new()
	yard.name = "FarYard"
	yard.sites = sites
	sites.add_child(yard)
	_yard.patch = autofree(Patch.new())
	var scale := Depot.new()
	scale.bare = true
	scale.patch = _yard.patch
	add_child_autofree(scale)
	yard._depots[yard.site()] = scale
	return scale


func test_saving_in_a_restored_yard_then_returning_to_its_bench(
		id: String = use_parameters(["base_4", "rocket_tier_3", "base_5"])) -> void:
	var scale := _restored_yard(id)
	var goal := _card.current()
	assert_eq(goal.id, id)
	var rocket := id == "rocket_tier_3"
	var bill: Dictionary = RocketTiers.next_def().cost if rocket else _yard.hub.level_def(_yard.hub.level + 1).cost
	var row := ["patch", "rocket_tier" if rocket else "hub_level"]
	GameState.currencies.cubes = BigNum.from_float(bill.cubes - 1)
	GameState.currencies.parts = BigNum.from_float(bill.get("parts", 0))
	assert_eq(_card.step_price(), bill)
	assert_eq(_card.step_target(goal).to, "hex")
	assert_eq(_card.step_target(goal).row, row)
	var tray := Tray.new()
	add_child_autofree(tray)
	var view := ObjectiveCard.new()
	tray.add_child(view)
	view.bind(_card)
	view._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(view._chips.visible and view._why.visible)
	assert_false(view._reward_row.visible)
	assert_eq(view._why.text, tr("Carry bales to the scale by the bin for cubes."))
	tray.expanded = true
	view._process(0.1)
	assert_eq(view._why.text, goal.desc, "the reason and reward remain available")
	assert_true(view._reward_row.visible)
	assert_eq(view._reward_row.get_child_count(), 3, "one cube payout")
	tray.expanded = false
	scale.set_physics_process(false)
	view._process(0.1)
	assert_false(view._why.visible, "no direction to a closed scale")
	scale.set_physics_process(true)
	view._process(120.0)
	assert_true(view._why.visible)
	GameState.currencies.cubes = BigNum.from_float(bill.cubes)
	view._process(0.1)
	assert_false(view._chips.visible)
	assert_true(view._why.visible)
	assert_eq(view._why.text.get_slice("\n", 0), str(goal.desc).get_slice("\n", 0))
	assert_eq(view._step_t, 0.0, "a crew sale gives the bench instruction a full reading")
	var quote := view._reward_row
	assert_true(quote.visible)
	assert_eq(quote.get_child(0).text, tr("Workbench"))
	assert_eq(quote.get_child(1).currency, "cubes")
	assert_eq(quote.get_child(2).text, Currencies.exact_text(bill.cubes))
	if not rocket:
		assert_eq(quote.get_child(3).currency, "parts")
		assert_eq(quote.get_child(4).text, Currencies.exact_text(bill.parts))
	var paid := _card.step_target(goal)
	assert_eq(paid.to, "bench")
	assert_eq(paid.row, row)
	assert_eq(paid.pos, _card.field_bench())
	assert_ne(paid.pos, _yard.bench_pos())
	view._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(view._why.visible, "keep the funded workbench directions")
	assert_true(quote.visible, "the workbench price stays available")
	var original := TranslationServer.get_locale()
	for lang: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		view._process(0.1)
		assert_true(quote.visible, "%s bench bill should fit, width %s" % [lang, quote.get_combined_minimum_size().x])
		assert_lte(view.get_combined_minimum_size().x, ObjectiveCard.W, lang)
	TranslationServer.set_locale(original)
	tray.expanded = true
	view._process(0.1)
	assert_eq(view._why.text, goal.desc)
	assert_eq(quote.get_child(0).text, tr("Reward"))
	assert_true(quote.get_child(2).text.begins_with("+"))


func test_yard_savings_leave_priority_to_deliveries_parts_and_radio() -> void:
	_restored_yard("base_5")
	var cost: Dictionary = _yard.hub.level_def(5).cost
	var view := ObjectiveCard.new()
	add_child_autofree(view)
	view.bind(_card)
	assert_eq(view._why.text, tr("Clean new hexes for Parts. Burn bales for cubes."))
	GameState.currencies.parts = BigNum.from_float(cost.parts)
	_yard.patch.carried.append(autofree(JunkCube.new()))
	_card.situation_kind = "bale"
	_card.situation = "Delivery"
	view._process(0.1)
	assert_true(view._hint.visible and not view._why.visible)
	_yard.patch.carried.clear()
	_card.situation_kind = "part"
	_card.situation = "Metal"
	GameState.currencies.cubes = BigNum.from_float(cost.cubes)
	GameState.currencies.parts = BigNum.from_float(cost.parts - 1)
	view._process(0.1)
	assert_eq(view._hint.text, "Metal")
	assert_false(view._why.visible)
	var old := Subtitles.current
	var radio := Subtitles.new()
	radio.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(radio)
	radio._phase = 2
	radio._cur = {"text": "Hello", "speaker": "glim"}
	radio.pill().visible = true
	radio.pill().modulate.a = 1.0
	assert_true(Hotbar.radio_active())
	_card.situation_kind = ""
	_card.situation = ""
	GameState.currencies.parts = BigNum.from_float(cost.parts)
	view._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(view._why.visible and not view._hint.visible, "the paid instruction replaces the expired signal even during radio")
	assert_false(view._reward_row.visible)
	Subtitles.current = old
	view._process(0.1)
	assert_true(view._why.visible)
	assert_true(view._reward_row.visible)
	assert_eq(view._reward_row.get_child(0).text, tr("Workbench"))
	assert_eq(view._reward_row.get_child(2).text, Currencies.exact_text(cost.cubes))
	assert_eq(view._reward_row.get_child(4).text, Currencies.exact_text(cost.parts))


func _funded_survey() -> void:
	for goal: Dictionary in _yard.goals.chain:
		if goal.id == "pct_25":
			break
		_yard.goals._done[goal.id] = true
	for town: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(town.site).woken = true
	for id: String in Currencies.IDS:
		GameState.currencies[id] = BigNum.from_float(1e9)


func test_saving_for_the_drive_shows_one_bill_until_the_last_part() -> void:
	_funded_survey()
	var cost: Dictionary = Homeward.next_drive().cost
	GameState.currencies.cubes = BigNum.from_float(cost.cubes - 1)
	GameState.currencies.parts = BigNum.from_float(cost.parts - 1)
	var tray := Tray.new()
	add_child_autofree(tray)
	var view := ObjectiveCard.new()
	tray.add_child(view)
	view.bind(_card)
	view._process(ObjectiveCard.WHY_S + 1.0)
	assert_true(view._chips.visible and view._why.visible)
	assert_eq(view._why.text, tr("Burn full bales to pay for the Orbital drive."))
	assert_false(view._reward_row.visible)
	GameState.add_currency("cubes", BigNum.from_float(1))
	view._process(0.5)
	assert_true(view._chips.visible and view._hint.visible)
	assert_false(view._why.visible, "live digging instructions take priority")
	assert_eq(view._why.text, tr("Clean new hexes for Parts."))
	assert_false(view._reward_row.visible)
	tray.expanded = true
	view._process(0.1)
	assert_true(view._reward_row.visible)
	assert_eq(view._why.text, _card.current().desc)
	tray.expanded = false
	GameState.add_currency("parts", BigNum.from_float(1))
	view._process(0.5)
	assert_false(view._chips.visible)
	assert_true(view._reward_row.visible)
	assert_eq(view._reward_row.get_child(0).text, tr("Reward"))


func test_survey_arm_price_replaces_the_bonus_only_while_the_offer_is_visible() -> void:
	_funded_survey()
	var tray := Tray.new()
	add_child_autofree(tray)
	var view := ObjectiveCard.new()
	tray.add_child(view)
	view.set_process(false)
	view.bind(_card)
	var locale := TranslationServer.get_locale()
	var price := {"cubes": 200000.0, "parts": 500.0}
	var row := view._reward_row
	for lang: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		var goal := _card.current()
		var msg := tr("Add an arm at the Bot Bay. %s → %s per robot.") % [tr("%ds") % 90, tr("%ds") % 60]
		goal.id = "pct_21"
		goal._launch_work = {"why": msg, "bay": "fabricator_upgrade", "upgrade_cost": price}
		goal.desc = msg + "\n" + tr("Reward: %s") % GoalsPanel.reward_text(goal.reward, 1.0)
		tray.expanded = false
		view._set_texts(goal)
		assert_true(view._price.is_empty(), "no survey paywall")
		assert_true(row.visible and view._why.visible, lang)
		assert_eq(view._why.text.left(view._why.visible_characters), msg, lang)
		assert_lte(row.get_combined_minimum_size().x, view._why.custom_minimum_size.x, lang)
		assert_eq(row.get_child_count(), 5, lang)
		if row.get_child_count() == 5:
			assert_eq(row.get_child(0).text, tr("Cost"), lang)
			assert_eq(row.get_child(1).currency, "cubes")
			assert_eq(row.get_child(2).text, Currencies.exact_text(price.cubes))
			assert_eq(row.get_child(3).currency, "parts")
			assert_eq(row.get_child(4).text, Currencies.exact_text(price.parts))
		tray.expanded = true
		view._set_texts(goal)
		assert_eq(view._why.text, goal.desc, lang)
		assert_eq(row.get_child(0).text, tr("Reward"), lang)
	TranslationServer.set_locale(locale)


func test_departure_reward_fits_one_line_and_yields_to_live_instructions() -> void:
	_funded_survey()
	var view := ObjectiveCard.new()
	add_child_autofree(view)
	view.set_process(false)
	view.bind(_card)
	assert_eq(_card.current().id, "pct_25")
	var row := view._reward_row
	var locale := TranslationServer.get_locale()
	for lang: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		var goal := _card.current()
		view._set_texts(goal)
		view.reset_size()
		await wait_process_frames(2)
		assert_eq(view.read()[1], goal.desc, lang)
		assert_eq(view._why.text.left(view._why.visible_characters), tr("The drive is covered. Help your crew clean the next hex."), lang)
		assert_true(row.visible, lang)
		assert_lte(row.get_combined_minimum_size().x, view._why.custom_minimum_size.x, lang)
		assert_eq(row.get_child_count(), 5, lang)
		if row.get_child_count() == 5:
			assert_eq(row.get_child(0).text, tr("Reward"), lang)
			assert_eq(row.get_child(1).currency, "cubes")
			assert_eq(row.get_child(2).text, "+" + Currencies.have_text(40000.0))
			assert_eq(row.get_child(3).currency, "parts")
			assert_eq(row.get_child(4).text, "+100")
	TranslationServer.set_locale(locale)
	var request := _card.current()
	request.desc = tr("Claim a reward at the workbench. Open Requests.")
	view._set_texts(request)
	assert_false(row.visible)
	assert_eq(view._why.visible_characters, -1)
	assert_eq(view._why.text, request.desc)
	view._set_texts(_card.current())
	assert_true(row.visible)
	view.set_substep("Delivery")
	view._set_texts(_card.current())
	assert_false(row.visible)
	assert_eq(row.get_child_count(), 0)
	view.set_substep("")
	view._why.custom_minimum_size.x = 100.0
	view._set_texts(_card.current())
	assert_false(row.visible, "a narrow card wraps the original reward text")
	assert_eq(view._why.visible_characters, -1)
	assert_eq(view._why.text, _card.current().desc)


func test_tenth_personal_sale_pays_once_without_displacing_the_visible_task() -> void:
	_card._fold_front()
	_card._goal_seen = _card._goal_index()
	var before := GameState.get_currency("cubes").to_float()
	GameState.stats.robot_bales += 100
	assert_false(_card._fold_front())
	assert_eq(GameState.get_currency("cubes").to_float(), before)
	GameState.stats.cubes_cashed = 10
	assert_eq(_card.current().id, "base_4")
	assert_true(_card._fold_front())
	assert_eq(_card.current().id, "base_4")
	assert_eq(GameState.get_currency("cubes").to_float(), before + 80.0)
	_yard.goals.load_chain()
	assert_false(_card._fold_front())
	assert_eq(GameState.flags.goals_done.count("cash_10"), 1)
	assert_eq(GameState.get_currency("cubes").to_float(), before + 80.0)


func test_unfinished_opportunities_are_restored_in_free_play() -> void:
	GameState.flags.goals_done.erase("lift_1")
	GameState.upgrades.erase("lift_strength")
	_yard.goals.load_chain()
	_card._fold_front()
	assert_eq(_card.current().id, "base_4")
	for goal: Dictionary in _yard.goals.chain:
		if goal.id not in ["lift_1", "cash_10"] and goal.id not in GameState.flags.goals_done:
			GameState.flags.goals_done.append(goal.id)
		if goal.id == "home_land_1":
			break
	_yard.goals.load_chain()
	assert_eq(_card.current().id, "lift_1")
	GameState.upgrades.lift_strength = 1
	assert_true(_card._fold_front())
	assert_eq(_card.current().id, "cash_10")
	assert_eq(_card.value_of(_card.current()), 9.0)


func test_survey_receipt_is_separate_from_income_during_junos_line() -> void:
	_funded_survey()
	var old := Subtitles.current
	var radio := Subtitles.new()
	radio.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(radio)
	radio._phase = 2
	radio._cur = {"text": "Hello", "speaker": "glim"}
	radio.pill().visible = true
	radio.pill().modulate.a = 1.0
	var view := ObjectiveCard.new()
	add_child_autofree(view)
	view.bind(_card)
	view.modulate.a = 1.0
	assert_true(Hotbar.radio_active())
	assert_false(view._reward_row.visible)
	_card._goal_seen = _card._goal_index()
	GameState.add_currency("parts", BigNum.from_float(7))
	_card.complete()
	view._process(0.1)
	assert_true(_card.survey_payment.is_empty())
	assert_true(view._busy and view._reward_row.visible)
	assert_false(view._why.visible or view._hint.visible)
	assert_eq(view._count.text, tr("DONE"))
	assert_eq(view._reward_row.get_child(2).text, "+" + Currencies.have_text(40000.0))
	assert_eq(view._reward_row.get_child(4).text, "+100")
	assert_almost_eq(GameState.get_currency("parts").to_float(), 1e9 + 107.0, 0.01)
	assert_eq(_card.last_notice, "", "leave the radio to WREN")
	assert_eq(view.read()[0], tr("We've charted a route to Ochre."), "the card carries the chapter handoff")
	Subtitles.current = old
	view._busy = false
	view.refresh(false)
	assert_ne(view._displayed_step, "pct_25")
	assert_false(view._why.text.contains("+100 "), "the previous payment retires")


func test_hidden_survey_receipt_keeps_the_normal_payment_notice() -> void:
	_funded_survey()
	var view := ObjectiveCard.new()
	add_child_autofree(view)
	view.bind(_card)
	view.visible = false
	_card._goal_seen = _card._goal_index()
	_card.complete()
	assert_string_contains(_card.last_notice, GoalsPanel.reward_text({"cubes": 40000, "parts": 100}, 1.0))
	assert_string_contains(_card.last_notice, tr("We've charted a route to Ochre."))
	assert_true(_card.survey_payment.is_empty())
