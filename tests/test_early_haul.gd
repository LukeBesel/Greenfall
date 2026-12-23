extends GutTest
## The first Haul Bug can start selling before the ten-hex objective finishes.
## Check Juno against the Bay's actual unlock, local crew slots and prices.

const Guide := preload("res://systems/glim/glim_guide.gd")
const HOME := 17

class HomeFleet extends SphereFleet:
	var local := HOME

	func here_hub() -> int:
		return local


class YardCrew extends SphereCrew:
	func can_haul(hub: int, cell: int) -> bool:
		return cell == hub


class Card extends Objectives:
	func step_target(_def: Dictionary) -> Dictionary:
		return {"to": "hex", "row": []}

	func situation_target() -> Array:
		return []

	func _step_price() -> Dictionary:
		return {}


class Yard extends Node3D:
	var fleet: HomeFleet
	var objectives: Card
	var patch: Patch
	var hud: CanvasLayer
	var wren: Wren
	var music: Node
	var tutorial: Tutorial
	var intro: Node
	var orbit: SliceOrbit
	var launching := false


var yard: Yard
var guide: Guide
var _save: Dictionary
var _planet: String
var _subtitles: bool
var _previous_bar: Subtitles


func before_each() -> void:
	_save = GameState.to_dict()
	GameState.new_game()
	_planet = PlanetCfg.current
	PlanetCfg.current = "verdance"
	_subtitles = Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	_previous_bar = Subtitles.current
	yard = Yard.new()
	add_child_autofree(yard)
	yard.patch = autofree(Patch.new())
	yard.fleet = autofree(HomeFleet.new())
	yard.fleet.crew = autofree(YardCrew.new())
	yard.fleet.crew.hub_cell = HOME
	yard.fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": HOME})
	yard.fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": HOME})
	yard.objectives = autofree(Card.new())
	yard.objectives.world = yard
	yard.objectives.chain = [{"id": "hex10", "type": "stat", "key": "hexes_cleaned", "target": 10}]
	yard.objectives.revealed = true
	guide = Guide.new()
	Glim.set_found()
	GameState.flags["glim_guide"] = {"hello": true, "scan": true, "hex10": true}
	GameState.flags["signal_explained"] = true
	GameState.flags["bench_tier"] = 2
	GameState.flags["first_robot_t"] = 390.0
	GameState.stats["time_played"] = 810.0
	GameState.stats["hexes_cleaned"] = 5
	Research.grant("salvage_logic")
	GameState.currencies["parts"] = yard.fleet.build_parts("haulbug")
	GameState.currencies["cubes"] = yard.fleet.build_cost("haulbug")


func after_each() -> void:
	GameState.from_dict(_save)
	PlanetCfg.current = _planet
	Settings.subtitles_enabled = _subtitles
	Subtitles.current = _previous_bar


func test_affordable_partner_opens_the_right_row_only_at_the_bay() -> void:
	var ob := yard.objectives
	ob.chain = [{"id": "hex3", "type": "stat", "key": "hexes_cleaned", "target": 3}]
	var second: Dictionary = yard.fleet.crew.units.pop_back()
	GameState.stats.hexes_cleaned = 2
	yard.fleet.world = yard
	var menu: UpgradesScreen = autofree(UpgradesScreen.new())
	menu.fleet = yard.fleet
	menu.solo = "bots"
	GameState.currencies.parts = BigNum.zero()
	assert_eq(menu.objective_row(), [])
	GameState.currencies.parts = yard.fleet.build_parts("scoopie")
	assert_eq(ob.bench_row(), [])
	assert_eq(BenchBots.opening_row(yard.fleet, menu.objective_row(), false), ["bots", "build_scoopie"])
	menu.solo = ""
	assert_eq(menu.objective_row(), [], "leave ordinary workbench browsing alone")
	menu.solo = "bots"
	yard.fleet.crew.units.append(second)
	assert_eq(menu.objective_row(), [], "the offer ends without changing the street objective")
	assert_eq(ob.current().id, "hex3")


func test_clarity_log_keeps_the_cleanup_count_then_only_the_visible_hire_price() -> void:
	var plan: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	ob.revealed = true
	ob.chain = plan.filter(func(d: Dictionary) -> bool: return d.id in ["hex3", "robot2"])
	yard.fleet.crew.units.pop_back()
	GameState.stats.hexes_cleaned = 2
	GameState.currencies.cubes = BigNum.from_float(107)
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	hud.patch = yard.patch
	yard.add_child(hud)
	yard.hud = hud
	var card := hud.goals.objective
	card.bind(ob)
	card._process(0.1)
	assert_true(card._count.visible)
	assert_string_contains(ClarityLog.card_text(yard), "[2 / 3]")
	GameState.stats.hexes_cleaned = 3
	ob._catch_up()
	card.refresh(false)
	card._process(0.1)
	assert_true(card._chips.visible)
	assert_false(card._count.visible)
	var fields := card.read()
	assert_string_contains(fields[2], "cubes ")
	assert_ne(fields[3], "", "tools can still read the underlying savings progress")
	var shown := ClarityLog.card_text(yard)
	assert_string_contains(shown, "> " + fields[2])
	assert_false(shown.contains("[" + fields[3] + "]"), "the price appears only once")


func test_three_hexes_offer_a_second_scoopie_then_count_an_early_hire() -> void:
	var plan: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	ob.revealed = true
	ob.chain = plan.filter(func(d: Dictionary) -> bool: return d.id in ["hex3", "robot2", "hex10"])
	var second: Dictionary = yard.fleet.crew.units.pop_back()
	GameState.stats["hexes_cleaned"] = 1
	# Controller 22 after one hire, before selling the thirteen loose bales.
	GameState.currencies = {"cubes": BigNum.from_float(107.81), "parts": BigNum.from_float(53)}
	var price := ob._price_for(ob.chain[1])
	var saving := ob.current()
	assert_eq(saving._hire_gap, {"cubes": 96.0})
	assert_string_contains(saving.desc, tr("Carry bales to the scale by the bin for cubes."))
	assert_string_contains(saving.desc, L10nFmt.amount("cubes", 96))
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	hud.patch = yard.patch
	yard.add_child(hud)
	var panel := hud.goals
	var card := panel.objective
	card.bind(ob)
	card._process(12.0)
	assert_true(card._reward_row.visible, "the gap survives the normal fold timer")
	assert_eq(card._reward_row.get_child(1).currency, "cubes")
	assert_eq(card._reward_row.get_child(2).text, "96")
	assert_eq(card._count.text, "1 / 3")
	assert_false(card._chips.visible)
	GameState.add_currency("cubes", BigNum.from_float(10))
	card._process(0.1)
	assert_eq(card._reward_row.get_child(2).text, "86")
	assert_true(card._why.visible, "keep selling instructions beside the live shortfall")
	yard.hud = hud
	var shown := ClarityLog.card_text(yard)
	assert_string_contains(shown, L10nFmt.amount("cubes", 86))
	assert_true(shown.contains(tr("Carry bales to the scale by the bin for cubes.")), "the log records the visible action")
	var radio := Subtitles.new()
	radio.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(radio)
	radio._phase = 2
	radio._cur = {"text": "Follow my light!", "speaker": "glim"}
	radio.pill().visible = true
	card._process(0.1)
	assert_true(Hotbar.radio_active())
	assert_false(card._reward_row.visible, "radio leaves the task and its progress")
	assert_false(ClarityLog.card_text(yard).contains(L10nFmt.amount("cubes", 86)))
	radio.pill().visible = false
	card._process(0.1)
	assert_true(card._reward_row.visible, "the shortfall returns after radio")
	yard.hud = null
	panel.expanded = true
	card._process(0.1)
	assert_true(card._why.visible, "opening Goals brings back the selling tip")
	panel.expanded = false
	GameState.currencies.parts = BigNum.from_float(price.parts - 2.0)
	card._process(0.1)
	assert_eq(card._reward_row.get_child(3).currency, "parts")
	assert_eq(card._reward_row.get_child(4).text, "2")
	var locale := TranslationServer.get_locale()
	for lang: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		card._process(0.1)
		assert_lte(card.get_combined_minimum_size().x, ObjectiveCard.W, lang)
		assert_true(card._reward_row.visible or card._why.visible, lang)
		if card._reward_row.visible:
			assert_eq(card._reward_row.get_child(4).text, "2")
	TranslationServer.set_locale(locale)
	card._process(0.1)
	ob.situation = "Carry a bale"
	card._process(0.1)
	assert_false(card._reward_row.visible, "one direction while carrying")
	ob.situation = ""
	card._process(4.0)
	assert_true(ob.step_price().is_empty(), "the three hexes have no price")
	assert_eq(ob.step_target(ob.current()).to, "hex")
	assert_eq(ob.value_of(ob.current()), 1.0)
	assert_eq(ob.target_of(ob.current()), 3.0)
	GameState.currencies["cubes"] = yard.fleet.build_cost("scoopie")
	GameState.currencies["parts"] = BigNum.from_float(price.parts - 1.0)
	assert_string_contains(ob.current().desc, tr("Clean new hexes for Parts."))
	assert_eq(ob.current()._hire_gap, {"parts": 1.0})
	card._process(0.1)
	assert_eq(card._reward_row.get_child_count(), 3)
	assert_eq(card._reward_row.get_child(1).currency, "parts")
	assert_eq(card._reward_row.get_child(2).text, "1")
	GameState.currencies["parts"] = yard.fleet.build_parts("scoopie")
	assert_eq(ob.current().desc, tr("You can build a second Scoopie at the Bot Bay now."))
	card._process(12.0)
	assert_false(card._reward_row.visible)
	assert_true(card._why.visible)
	assert_eq(ob.step_target(ob.current()).to, "hex", "the affordable hire stays optional")
	assert_true(GameState.spend_all(price))
	yard.fleet.crew.units.append(second)
	GameState.stats["hexes_cleaned"] = 2
	assert_eq(ob.current().desc, tr("Carry bales to the scale while your crew cleans."))
	assert_eq(ob.current().id, "hex3")
	yard.fleet.crew.units.append({"type": "haulbug", "role": "haul", "hub": HOME})
	assert_eq(ob.current().desc, tr("Your crew can clean and burn bales without you."))
	yard.fleet.crew.units.pop_back()
	GameState.stats["hexes_cleaned"] = 3
	ob._catch_up()
	assert_eq(ob.current().id, "hex10", "the second robot is already working")


func test_cleanup_moves_straight_past_an_already_working_hire(job: String = use_parameters(["robot2", "haul"])) -> void:
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	ob.revealed = true
	var plan: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var ids := ["hex3", "robot2", "hex10"] if job == "robot2" else ["hex10", "haul", "base2"]
	ob.chain = plan.filter(func(d: Dictionary) -> bool: return d.id in ids)
	GameState.stats.hexes_cleaned = 3 if job == "robot2" else 10
	var units := yard.fleet.crew.units
	var hire: Dictionary = units.pop_back() if job == "robot2" else {"type": "haulbug", "role": "haul", "hub": HOME}
	if job == "haul":
		Research.unlock_story("haul_rig")
	ob.complete()
	assert_eq(ob.current().id, job, "a missing hire still needs a visit to the Bay")
	ob.step = 0
	ob._hold = 0.0
	units.append(hire)
	var count := ob.chimes
	var handoff := []
	ob.completed.connect(func(_i: int) -> void: handoff.append(ob.current().id))
	ob.complete()
	assert_eq(handoff, [ids[2]], "the next marker never leads back to the worker we own")
	assert_eq(ob.chimes, count + 1)
	assert_eq(GameState.flags.objective_step, 2)
	assert_eq(ob.current().id, ids[2])
	assert_false(ob.bench_row().has("bots"))
	ob._catch_up()
	assert_eq(ob.current().id, ids[2], "Continue agrees with the live handoff")


func test_the_paid_robot_dismisses_junos_bay_direction(job: String = use_parameters(["robot2", "haul"])) -> void:
	var plan: Array = Economy.read_json(Objectives.PATH)["objectives"]
	yard.objectives.chain = plan.filter(func(d: Dictionary) -> bool: return d.id == job)
	if job == "robot2":
		yard.fleet.crew.units.pop_back()
	else:
		assert_has(Research.check_story(yard), "haul_rig")
	var bar := Subtitles.new()
	yard.add_child(bar)
	bar.set_process(false)
	for tick: int in 5:
		guide.tick(0.36, yard)
	assert_eq(bar._cur.get("guide"), job)
	yard.fleet.crew.units.append({"type": "scoopie" if job == "robot2" else "haulbug", "role": "clean" if job == "robot2" else "haul", "hub": HOME})
	EventBus.robot_built.emit("Crewmate")
	assert_ne(bar._cur.get("guide"), job)


func test_waiting_until_ten_hexes_replaces_the_early_haul_instruction() -> void:
	GameState.stats["hexes_cleaned"] = 4  # the plans need four, the card asks for five
	assert_has(Research.check_story(yard), "haul_rig")
	var plan: Array = Economy.read_json(Objectives.PATH)["objectives"]
	yard.objectives.chain = plan.filter(func(d: Dictionary) -> bool: return d.id in ["hex10", "haul"])
	var bar := Subtitles.new()
	yard.add_child(bar)
	bar.set_process(false)
	var listeners := EventBus.robot_built.get_connections().size()
	for tick: int in 5:
		guide.tick(0.36, yard)
	assert_eq(bar._cur.get("guide"), "hex10/haul")
	assert_eq(EventBus.robot_built.get_connections().size(), listeners + 1)

	# Finish the ten blocks without hiring. The first suggestion expires
	# naturally before Juno gives directions for the actual purchase.
	GameState.stats["hexes_cleaned"] = 10
	yard.objectives._catch_up()
	for tick: int in 60:
		bar._process(0.36)
		if not guide.tick(0.36, yard).is_empty():
			break
	assert_eq(bar._cur.get("guide"), "haul")
	assert_eq(EventBus.robot_built.get_connections().size(), listeners + 1)
	bar.queue_line("A message from home.", "wren")
	EventBus.robot_built.emit("Crewmate")
	assert_false(bar.is_busy("glim"), "the hire dismisses the current direction")
	assert_true(bar.is_busy("wren"), "unrelated radio stays queued")
	assert_eq(EventBus.robot_built.get_connections().size(), listeners)


func test_a_busy_home_crew_earns_plans_from_a_collectible_pile_before_the_timer() -> void:
	GameState.stats.time_played = 530.0
	GameState.stats.hexes_cleaned = 3
	var crew := yard.fleet.crew
	for i in CrewTalk.PILE_NO_HAULER:
		crew.bales.append({"cell": HOME})
	assert_false(Research.story_ready("haul_rig", yard), "finish four blocks first")
	GameState.stats.hexes_cleaned = 4
	crew.bales.back()["cell"] = HOME + 1
	assert_false(Research.story_ready("haul_rig", yard), "an isolated pile cannot start a route")
	crew.bales.back()["cell"] = HOME
	crew.bales.back()["claimed"] = "on the way"
	assert_false(Research.story_ready("haul_rig", yard), "a claimed load is not waiting")
	crew.bales.back().erase("claimed")
	crew.units.back().hub = HOME + 1
	assert_false(Research.story_ready("haul_rig", yard), "both cleaners must work at home")
	crew.units.back().hub = HOME
	PlanetCfg.current = "ochre"
	assert_false(Research.story_ready("haul_rig", yard), "only the Verdance tutorial uses this shortcut")
	PlanetCfg.current = "verdance"
	assert_eq(Research.story_progress("haul_rig", yard), 1.0)
	assert_has(Research.check_story(yard), "haul_rig")
	assert_true(Research.check_story(yard).is_empty(), "plans arrive just once")
	assert_true(yard.fleet.can_build("haulbug"))
	assert_eq(yard.fleet.count("haulbug"), 0, "unlocking never auto-buys")
	assert_eq(crew.bales.size(), CrewTalk.PILE_NO_HAULER)


func test_driver_savings_follow_both_wallets_while_the_street_stays_marked() -> void:
	Research.unlock_story("haul_rig")
	var ob := yard.objectives
	GameState.currencies = {"cubes": BigNum.from_float(289.95), "parts": BigNum.from_float(30)}
	var saving := ob.current()
	assert_eq(saving._hire_gap, {"cubes": 111.0, "parts": 10.0})
	assert_string_contains(saving.desc, tr("Clean new hexes for Parts. Burn bales for cubes."))
	assert_false(saving.has("_haul_price"), "the lamp waits for sales")
	var panel: GoalsPanel = add_child_autofree(GoalsPanel.new())
	panel.process_mode = Node.PROCESS_MODE_DISABLED
	var card := panel.objective
	card.bind(ob)
	card._process(12.0)
	assert_eq(card._count.text, "5 / 10")
	assert_true(card._reward_row.visible)
	assert_eq(card._reward_row.get_child(1).currency, "cubes")
	assert_eq(card._reward_row.get_child(2).text, "111")
	assert_eq(card._reward_row.get_child(3).currency, "parts")
	assert_eq(card._reward_row.get_child(4).text, "10")
	assert_false(card._chips.visible)
	var locale := TranslationServer.get_locale()
	for lang: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		card._process(0.1)
		assert_lte(card.get_combined_minimum_size().x, ObjectiveCard.W, lang)
		assert_true(card._reward_row.visible or card._why.visible, lang)
		assert_string_contains(card._why.text, tr("Haul Bug"))
		assert_string_contains(card._why.text, L10nFmt.amount("cubes", 111))
		assert_string_contains(card._why.text, L10nFmt.amount("parts", 10))
	TranslationServer.set_locale(locale)
	card._process(0.1)  # The language change starts a new reading interval.
	card._process(12.0)
	assert_true(card._why.visible, "keep the translated instruction")
	GameState.add_currency("cubes", BigNum.from_float(20))
	card._process(0.1)
	assert_eq(card._reward_row.get_child(2).text, "91")
	assert_true(card._why.visible, "a payment updates the count without losing the action")
	GameState.add_currency("parts", BigNum.from_float(10))
	card._process(0.1)
	assert_eq(ob.current()._hire_gap, {"cubes": 91.0})
	assert_eq(card._reward_row.get_child_count(), 3)
	GameState.add_currency("cubes", BigNum.from_float(91))
	card._process(0.1)
	assert_true(ob.current().has("_haul_offer"))
	assert_false(card._reward_row.visible)
	assert_eq(ob.step_target(ob.current()).to, "hex")
	assert_true(ob.step_price().is_empty())


func test_the_last_cube_reveals_where_to_earn_the_drivers_final_part() -> void:
	Research.unlock_story("haul_rig")
	Settings.subtitles_enabled = false
	GameState.currencies = {"cubes": BigNum.from_float(399), "parts": BigNum.from_float(39)}
	var panel: GoalsPanel = add_child_autofree(GoalsPanel.new())
	panel.process_mode = Node.PROCESS_MODE_DISABLED
	var card := panel.objective
	card.bind(yard.objectives)
	card._process(12.0)
	assert_true(card._why.visible, "keep the sales instruction until funded")
	GameState.add_currency("cubes", BigNum.from_float(1))
	card._process(0.1)
	assert_true(card._why.visible, "one fresh instruction after the sale")
	assert_string_contains(card._why.text, tr("Clean new hexes for Parts."))
	assert_true(card._reward_row.visible)
	assert_eq(card._reward_row.get_child(1).currency, "parts")
	assert_eq(card._reward_row.get_child(2).text, "1")
	assert_eq(card._count.text, "5 / 10")
	card._process(12.0)
	assert_true(card._why.visible, "show how to find the remaining part")
	assert_true(card._reward_row.visible)
	GameState.add_currency("parts", BigNum.from_float(1))
	card._process(0.1)
	assert_false(card._reward_row.visible)
	assert_true(yard.objectives.current().has("_haul_offer"))


func test_early_driver_parts_quote_leaves_the_ten_block_job_in_charge() -> void:
	GameState.stats["hexes_cleaned"] = 4  # the plans need four, the card asks for five
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	ob.revealed = true
	var plan: Array = Economy.read_json(Objectives.PATH)["objectives"]
	ob.chain = plan.filter(func(d: Dictionary) -> bool: return d.id == "hex10")
	GameState.currencies = {"cubes": BigNum.from_float(400), "parts": BigNum.from_float(39)}
	assert_false(ob.current().has("_haul_price"), "wait for the plans")
	Research.unlock_story("haul_rig")
	var saving := ob.current()
	assert_eq(saving.get("_haul_price"), {"cubes": 400.0, "parts": 40.0})
	assert_true(ObjectiveCard.why_stays(ob, saving))
	assert_eq(saving._hire_gap, {"parts": 1.0})
	assert_gt(HexSalvage.per_hex(), 0.0)
	assert_string_contains(Objectives.texts(saving)[1], tr("Clean new hexes for Parts."))
	assert_string_contains(Objectives.texts(saving)[1], tr("Haul Bug"))
	assert_string_contains(Objectives.texts(saving)[1], L10nFmt.amount("parts", 1))
	assert_eq(ob.value_of(saving), 4.0)
	assert_eq(ob.target_of(saving), float(plan.filter(func(d: Dictionary) -> bool: return d.id == "hex10")[0]["target"]))
	assert_eq(ob.step_target(saving).to, "hex")
	assert_true(ob.step_price(saving).is_empty())
	assert_false(ob.chain.front().has("_haul_price"))
	GameState.currencies.cubes = BigNum.from_float(399)
	assert_false(ob.current().has("_haul_price"), "sales still needed")
	GameState.currencies.cubes = BigNum.from_float(400)
	yard.fleet.local = HOME + 1
	assert_false(ob.current().has("_haul_price"), "outside the landing yard")
	yard.fleet.local = HOME
	GameState.flags["bench_tier"] = 1
	assert_false(ob.current().has("_haul_price"), "no local Bay")
	GameState.flags["bench_tier"] = 2
	GameState.currencies.parts = BigNum.from_float(40)
	assert_false(ob.current().has("_haul_price"))
	assert_true(ob.current().get("_haul_offer", false), "offer the hire now")
	GameState.currencies.parts = BigNum.zero()
	yard.fleet.crew.units.append({"type": "haulbug", "role": "haul", "hub": HOME})
	assert_false(ob.current().has("_haul_price"), "the driver is already working")


func test_the_optional_hire_is_readable_after_continue_without_stealing_the_cleanup_step() -> void:
	Research.unlock_story("haul_rig")
	GameState.flags.glim_guide["hex10/haul"] = true
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var ob := yard.objectives
	var offer := ob.current()
	assert_true(offer.get("_haul_offer", false))
	assert_true(ObjectiveCard.why_stays(ob, offer))
	assert_eq(Objectives.texts(offer)[1], tr("A Haul Bug from the Bot Bay can carry your bales too."))
	assert_eq(ob.step_target(offer).to, "hex")
	assert_true(ob.step_price().is_empty())
	assert_eq(ob.value_of(offer), 5.0)
	assert_eq(ob.target_of(offer), 10.0)
	assert_false(ob.chain[0].has("_haul_offer"))
	var paid := yard.fleet.build_cost("haulbug")
	GameState.currencies["cubes"] = BigNum.from_float(paid.to_float() - 1.0)
	assert_false(ob.current().has("_haul_offer"))
	assert_string_contains(ob.current().desc, tr("Carry bales to the scale while your crew cleans."))
	assert_eq(ob.current()._hire_gap, {"cubes": 1.0})
	GameState.currencies["cubes"] = paid
	yard.fleet.crew.units.append({"type": "haulbug", "role": "haul", "hub": HOME})
	assert_false(ob.current().has("_haul_offer"))
	assert_eq(ob.current().desc, tr("Your crew can clean and burn bales without you."))
	assert_eq(ob.current().id, "hex10")


func test_expanded_goals_explain_the_last_scale_sale_without_replacing_cleanup() -> void:
	var goals: Goals = autofree(Goals.new())
	goals.world = yard
	goals.load_chain()
	goals.driven = true
	var screen := SubViewport.new()
	screen.size = Vector2i(1280, 720)
	add_child_autofree(screen)
	var panel := GoalsPanel.new()
	screen.add_child(panel)
	panel.process_mode = Node.PROCESS_MODE_DISABLED
	panel._goals = goals
	panel.visible = true
	panel.objective.bind(yard.objectives)
	panel.expanded = true
	GameState.stats.cubes_cashed = 9
	panel._process(0.1)
	assert_false(panel.objective.scale_hint.visible, "no driver yet")
	yard.fleet.crew.units.append({"type": "haulbug", "role": "haul", "hub": HOME})
	panel.expanded = false
	panel._process(0.1)
	assert_false(panel.objective.scale_hint.visible)
	panel.expanded = true
	panel._process(0.1)
	panel.objective._process(0.1)
	assert_true(panel.objective.scale_hint.is_visible_in_tree())
	assert_string_contains(panel.objective.scale_hint.text, "9/10")
	assert_false(panel.objective.scale_hint.text.contains("80"), "the story can defer payment")
	assert_eq(panel.objective.scale_hint.focus_mode, Control.FOCUS_NONE)
	assert_eq(panel.visible_rows(), 0)
	assert_false(panel._head.visible)
	assert_eq(panel.objective._count.text, "5 / 10")
	assert_eq(yard.objectives.current().id, "hex10")
	var locale := TranslationServer.get_locale()
	var label := panel.objective.scale_hint
	for lang: String in ["en", "de", "es", "fr", "pt_BR", "ja", "zh_CN"]:
		TranslationServer.set_locale(lang)
		panel._process(0.1)
		panel.objective._process(0.1)
		panel.reset_size()
		await wait_process_frames(3)
		assert_true(panel.objective.get_global_rect().encloses(label.get_global_rect()), lang)
		assert_lte(label.get_line_count(), 5, lang)
		assert_lte(panel.size.x, 320.0, lang)
		assert_lte(panel.size.y, 300.0, lang)
		if panel.objective._why.visible:
			assert_false(label.get_global_rect().intersects(panel.objective._why.get_global_rect()), lang)
	TranslationServer.set_locale(locale)
	for sales: int in [10, 8]:
		GameState.stats.cubes_cashed = sales
		panel._process(0.1)
		assert_false(panel.objective.scale_hint.visible)
	GameState.stats.cubes_cashed = 9
	PlanetCfg.current = "ochre"
	panel._process(0.1)
	assert_false(panel.objective.scale_hint.visible)
	PlanetCfg.current = "verdance"
	goals.driven = false
	panel._process(0.1)
	assert_false(panel.objective.scale_hint.visible)
	goals.driven = true
	GameState.flags.goals_done = ["cash_10"]
	goals.load_chain()
	panel._process(0.1)
	assert_false(panel.objective.scale_hint.visible, "Continue respects a paid goal")
	GameState.flags.goals_done = []
	goals.load_chain()
	for goal: Dictionary in goals.chain:
		if goal.id == "cash_10":
			goal.target = 12
	panel._process(0.1)
	assert_false(panel.objective.scale_hint.visible, "the tenth sale must actually finish this goal")
	goals.chain = goals.chain.filter(func(d: Dictionary) -> bool: return d.id != "cash_10")
	panel._process(0.1)
	assert_false(panel.objective.scale_hint.visible, "never advertise a missing goal")


func test_two_personal_sales_offer_one_voluntary_upgrade_at_the_home_bench() -> void:
	var screen := autofree(UpgradesScreen.new()) as UpgradesScreen
	screen.fleet = yard.fleet
	yard.fleet.world = yard
	yard.objectives.chain = [{"id": "power", "type": "stat", "key": "cubes_cashed", "target": 3}]
	GameState.flags["bench_tabs"] = ["patch"]
	GameState.upgrades.baler = 1
	GameState.stats.cubes_cashed = 1
	assert_eq(screen.objective_row(), [])
	GameState.stats.cubes_cashed = 2
	GameState.currencies.cubes = BigNum.from_float(7.99)
	assert_eq(screen.objective_row(), [])
	GameState.currencies.cubes = BigNum.from_float(8)
	assert_eq(screen.objective_row(), ["patch", "carry_stack"])
	assert_eq(yard.objectives.bench_row(), [], "no required detour")
	screen.solo = "bots"
	assert_eq(screen.objective_row(), [])
	screen.solo = ""
	screen._offered_sale_tool = true
	assert_eq(screen.objective_row(), [], "reopening preserves the last selection")
	screen._offered_sale_tool = false
	GameState.currencies.cubes = BigNum.from_float(30)
	for id: String in ["carry_stack", "compactor_pressure"]:
		GameState.upgrades[id] = 1
		assert_eq(screen.objective_row(), [], "either upgrade ends the offer")
		GameState.upgrades.erase(id)
	GameState.stats.cubes_cashed = 3
	assert_eq(screen.objective_row(), [])


func test_first_sale_can_focus_a_useful_upgrade_without_replacing_the_street_or_bay() -> void:
	var screen := autofree(UpgradesScreen.new()) as UpgradesScreen
	screen.fleet = yard.fleet
	yard.fleet.world = yard
	GameState.flags["bench_tabs"] = ["patch"]
	yard.fleet.crew.units.append({"type": "haulbug", "role": "haul", "hub": HOME})
	assert_eq(screen.objective_row(), [], "the driver has not sold a bale yet")
	GameState.add_crew_sale(BigNum.from_float(30))
	assert_eq(screen.objective_row(), ["patch", "multi_lock"])
	assert_eq(yard.objectives.bench_row(), [], "no new mission or marker")
	assert_eq(yard.objectives.step_target(yard.objectives.current()).to, "hex")
	assert_eq(GameState.get_currency("cubes").to_float(), 430.0)
	screen.solo = "bots"
	assert_eq(screen.objective_row(), [])
	screen.solo = ""
	GameState.currencies.cubes = BigNum.from_float(54)
	assert_eq(screen.objective_row(), [], "never focus an unaffordable tool")
	GameState.currencies.cubes = BigNum.from_float(55)
	assert_eq(screen.objective_row(), ["patch", "multi_lock"])
	screen._offered_crew_tool = true
	assert_eq(screen.objective_row(), [], "leave the next visit alone")
	screen._offered_crew_tool = false
	GameState.stats.hexes_cleaned = 10
	assert_eq(screen.objective_row(), [], "the Workshop is next")


func test_tip_requires_plans_both_prices_and_a_working_local_bay() -> void:
	GameState.stats["time_played"] = 809.9
	assert_false(Research.story_ready("haul_rig", yard))
	assert_eq(guide.next_cue(yard.objectives).id, "hex10")
	GameState.stats["time_played"] = 810.0
	assert_true(Research.story_ready("haul_rig", yard))
	Research.grant("haul_rig")
	for key: String in ["cubes", "parts"]:
		var cost: BigNum = GameState.currencies[key]
		GameState.currencies[key] = BigNum.from_float(cost.to_float() - 1)
		assert_eq(guide.next_cue(yard.objectives).id, "hex10", key)
		GameState.currencies[key] = cost
	assert_eq(guide.next_cue(yard.objectives).id, "hex10/haul")
	assert_eq(BenchBots.opening_row(yard.fleet, []), ["bots", "build_haulbug"])
	yard.fleet.local = HOME + 1
	assert_eq(guide.next_cue(yard.objectives).id, "hex10")
	yard.fleet.local = HOME
	GameState.flags["bench_tier"] = 1
	assert_eq(guide.next_cue(yard.objectives).id, "hex10")
	GameState.flags["bench_tier"] = 2
	yard.fleet.crew.units.append({"type": "haulbug", "role": "haul", "hub": HOME})
	assert_eq(guide.next_cue(yard.objectives).id, "hex10", "no second hauler request")


func test_tip_waits_for_free_hands_and_speaks_once_without_changing_the_goal() -> void:
	Research.grant("haul_rig")
	yard.patch.carried.append(autofree(JunkCube.new()))
	assert_ne(guide.next_cue(yard.objectives).id, "hex10/haul")
	yard.patch.carried.clear()
	var bar := Subtitles.new()
	yard.add_child(bar)
	bar.set_process(false)
	var heard: Array[String] = []
	for i: int in 5:
		var line := guide.tick(0.36, yard)
		if not line.is_empty():
			heard.append(line)
	assert_eq(heard, [tr("A Haul Bug from the Bot Bay can carry your bales too.")])
	assert_true(GameState.flags.glim_guide.has("hex10/haul"))
	assert_eq(bar._cur.get("guide"), "hex10/haul")
	EventBus.robot_built.emit("Crewmate")
	assert_ne(bar._cur.get("guide"), "hex10/haul", "a fast hire clears the old direction")
	bar.clear()
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	guide = Guide.new()
	for i: int in 5:
		assert_eq(guide.tick(0.36, yard), "", "no repeat on Continue")
	assert_eq(yard.objectives.current().id, "hex10")
	assert_eq(yard.objectives.step_target(yard.objectives.current()).to, "hex")
	GameState.stats["hexes_cleaned"] = 10
	assert_true(guide.next_cue(yard.objectives).is_empty())
