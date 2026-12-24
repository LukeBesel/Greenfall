extends GutTest
## [v3clear] Owner item 41: Verdance clarity pass (bin in its bay, situation hints, plain texts).


func test_bin_body_stands_on_its_bay_anchor() -> void:
	# The start yard's depot anchor and the "bin" anchor the marked bay is drawn round
	# (planet/sites/verdance_site.gd START_YARD_ANCHORS): the bin body must stand on the latter.
	var root := Node3D.new()
	add_child_autofree(root)
	var sp := SitePrefab.new()
	root.add_child(sp)
	var dep_a: Array = VerdanceSite.START_YARD_ANCHORS["depot"]
	var bin_a: Array = VerdanceSite.START_YARD_ANCHORS["bin"]
	sp.set_anchor("depot", dep_a[0], dep_a[1])
	sp.set_anchor("bin", bin_a[0], bin_a[1])
	var d := Depot.new()
	root.add_child(d)
	d.transform = sp.anchor_local("depot")
	var before: float = d.bin_world().distance_to(bin_a[0])
	d.seat_bin(sp)
	assert_gt(before, 3.0, "the old chute stood ~4.3 m off its anchor")
	assert_lt(d.bin_world().distance_to(bin_a[0]), 0.05, "the bin body stands on the bin anchor")
	assert_lt(d.mouth_world().distance_to(bin_a[0]), 2.0, "its mouth is right above it")


func test_short_price_says_what_is_missing_and_how() -> void:
	var had: BigNum = GameState.get_currency("cubes")
	GameState.currencies["cubes"] = BigNum.from_float(10.0)
	var t: String = ListDetail.short_text({"cubes": 50.0})
	assert_true(t.contains("40"), "the missing amount: %s" % t)
	assert_true(t.to_lower().contains("trash"), "and how to get it: %s" % t)
	assert_eq(ListDetail.short_text({"cubes": 1.0}), "", "nothing missing: no line")
	GameState.currencies["cubes"] = had


func test_shopping_and_guidance_count_one_cube_or_part_from_the_displayed_balance() -> void:
	var old := GameState.currencies.duplicate(true)
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	GameState.currencies["cubes"] = BigNum.from_float(49.6)
	GameState.currencies["parts"] = BigNum.from_float(3)
	assert_eq(ListDetail.need_text({"cubes": 50}), "You still need 1 cube.")
	assert_eq(ListDetail.need_text({"parts": 4}), "You still need 1 Part.")
	assert_string_contains(ListDetail.short_text({"cubes": 55}), "6 cubes.")
	assert_string_contains(ListDetail.short_text({"cubes": 50, "parts": 4}), "1 cube, 1 Part.")
	assert_eq(ListDetail.need_text({"cubes": 40}), "")
	PlanetCfg.current = planet
	GameState.currencies = old


func test_card_shows_the_situation_hint_under_the_why() -> void:  # [v6story] the reason stays (owner item 60)
	var o := Objectives.new()
	o.chain = [{"id": "dump3", "text": "Fill the trash bin 3 times", "desc": "Hold {scoop} to pick up trash.", "type": "stat", "key": "junk_dumps", "target": 3}]
	o.revealed = true
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	card.objectives = o
	card.refresh(false)
	card._process(0.1)
	assert_false(card._why.text.contains("{"), "key glyphs filled in: %s" % card._why.text)
	o.situation = "Your chest is full. Bring it to the bin."
	card._process(0.1)
	assert_eq(card._hint.text, o.situation)
	assert_true(card._hint.visible)
	assert_eq(card._hint.get_theme_color("font_color"), ObjectiveCard.HINT)
	assert_true(card._why.text.begins_with("Hold"), "the reason stays on the card")
	o.situation = ""
	card._process(ObjectiveCard.HINT_HOLD_S)  # [v9d] a hint holds a moment, then goes
	card._process(2.0)
	assert_false(card._hint.visible)
	assert_true(card._why.text.begins_with("Hold"))
	o.free()


func test_early_texts_are_short_and_verb_first() -> void:
	var cfg: Dictionary = Economy.read_json("res://data/objectives.json")
	for d: Dictionary in cfg["objectives"]:
		assert_lt(str(d["text"]).split(" ").size(), 8, "short title: %s" % d["text"])
	for s: Dictionary in Tutorial.STEPS:
		assert_false(str(s["text"]).to_lower().contains("junk"), "plain words: %s" % s["text"])


class Pilot extends Patch:
	func _ready() -> void:
		process_mode = PROCESS_MODE_DISABLED


class OpeningYard extends Node:
	var patch := Pilot.new()
	var depot := Node3D.new()
	func bench_pos() -> Vector3:
		return Vector3(2, 0, 3)


func test_baler_and_juno_instructions_follow_the_price_and_the_load() -> void:
	var old := [GameState.upgrades, GameState.currencies, GameState.flags, GameState.stats, Pace.heavy_at, PlanetCfg.current]
	GameState.upgrades = {"compartment_size": 1}
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {"cubes_cashed": 3}
	Pace.heavy_at = 0
	PlanetCfg.current = "verdance"
	var yard := OpeningYard.new()
	add_child_autofree(yard)
	yard.add_child(yard.patch)
	yard.add_child(yard.depot)
	var o: Objectives = autofree(Objectives.new())
	o.world = yard
	o.revealed = true
	for task: Dictionary in Economy.read_json("res://data/objectives.json").objectives:
		if task.id in ["baler", "glim"]:
			o.chain.append(task)
	var panel: GoalsPanel = add_child_autofree(GoalsPanel.new())
	panel.process_mode = Node.PROCESS_MODE_DISABLED
	var card := panel.objective
	card.objectives = o
	card.refresh(false)
	var cost := o.step_price()
	GameState.currencies["cubes"] = BigNum.from_float(cost.cubes - 1.0)
	card._process(ObjectiveCard.WHY_S + 1.0)
	assert_eq(o.step_target(o.current()).to, "hex")
	assert_eq(card._title.text, tr("Save up for the Baler"))
	assert_true(card._chips.visible)
	GameState.currencies["cubes"] = BigNum.from_float(cost.cubes)
	card._process(0.1)
	assert_eq(o.step_target(o.current()).row, ["patch", "baler"])
	assert_eq(o.step_target(o.current()).to, "bench")
	assert_eq(card._title.text, tr("Buy the Baler"))
	assert_true(card._why.visible and not card._chips.visible)
	assert_string_contains(card._why.text, tr("Upgrades"))
	panel.expanded = true
	card._process(0.1)
	assert_eq(card._why.text, tr("Workbench") + "  ·  " + tr("Upgrades"))
	# A different purchase can put the price out of reach again.
	GameState.currencies["cubes"] = BigNum.from_float(1.0)
	card._process(0.1)
	assert_eq(card._title.text, tr("Save up for the Baler"))
	assert_true(card._chips.visible)
	assert_eq(card._why.text, tr("Earn cubes at the bin, then buy the Baler at the workbench."))
	panel.expanded = false

	GameState.upgrades["baler"] = 1
	o.step = 1
	card.refresh(false)
	cost = o.step_price()
	GameState.currencies["parts"] = BigNum.from_float(cost.parts - 1.0)
	GameState.currencies["cubes"] = BigNum.from_float(cost.cubes - 1.0)
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_eq(card._why.text, tr("Scoop electronics and metal to find Parts."))
	GameState.currencies["parts"] = BigNum.from_float(cost.parts)
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_eq(card._why.text, tr("Carry bales to the scale by the bin for cubes."))
	yard.patch.compartment.fill = yard.patch.capacity()
	o._was_full = true
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_string_contains(card.read()[2], Settings.bale_prompt())
	var pad := Settings.last_input_pad
	var held := card._hint_t
	var first := o.situation
	Settings.last_input_pad = not pad
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_ne(o.situation, first)
	assert_eq(card._hint.text, o.situation, "use the new bale key on the same full chest")
	assert_gt(card._hint_t, held, "changing the key does not restart the hold")
	assert_lt(card._hint_t, ObjectiveCard.HINT_HOLD_S)
	Settings.last_input_pad = pad
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_eq(card._hint.text, first)
	yard.patch._cubing = 0.3
	card._process(0.1)
	assert_false(card._hint_row.visible, "the press started between objective checks")
	yard.patch._cubing = 0.0
	yard.patch.compartment.fill = 0.0
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_false(card._hint_row.visible, "no second press requested after ejection")
	assert_true(card._chips.visible)
	yard.patch.carried.append(autofree(JunkCube.new()))
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_eq(o.step_target(o.current()).to, "depot")
	assert_eq(card._why.text, tr("Carry your bale to the scale by the bin."))
	assert_true(card._why.visible and card._chips.visible)
	assert_false(card._hint_row.visible, "one delivery instruction beside the price")
	GameState.upgrades["carry_stack"] = 1
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_true(card._why.visible and not card._hint_row.visible)
	assert_eq(card._why.text, tr("Stack another bale or take this one to the scale."))
	yard.patch.carried.append(autofree(JunkCube.new()))
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_true(card._why.visible and card._chips.visible and not card._hint_row.visible)
	assert_eq(card._why.text, tr("Carry bales to the scale by the bin for cubes."))
	card._process(ObjectiveCard.WHY_S - 1.5)
	yard.patch.carried.clear()
	GameState.currencies["cubes"] = BigNum.from_float(cost.cubes)
	o.situation = o.situation_hint()
	card._process(0.1)
	assert_eq(o.step_target(o.current()).row, ["patch", "glim"])
	assert_eq(o.step_target(o.current()).to, "bench")
	card._process(2.0)
	assert_true(card._why.visible and not card._chips.visible)
	assert_eq(card._why.text, tr(str(o.current().desc)))
	GameState.upgrades = old[0]
	GameState.currencies = old[1]
	GameState.flags = old[2]
	GameState.stats = old[3]
	Pace.heavy_at = old[4]
	PlanetCfg.current = old[5]
