extends GutTest
## Workbench rows say what really stands in the way, and a finished upgrade offers nothing more.

var _keep: Dictionary
var _profile: Dictionary
var _building: bool
var _amount: int


func before_each() -> void:
	_keep = {}
	for key: String in ["currencies", "flags", "stats", "upgrades", "world", "districts", "orbit", "_income_log"]:
		_keep[key] = GameState.get(key)
	_profile = CradleMode.profile
	_building = ShuttleBuild.building
	_amount = BenchLists.amount
	BenchLists.amount = 1
	CradleMode.profile = CradleMode.default_profile()
	ShuttleBuild.building = false
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.world = {}
	GameState.districts = {}
	GameState.orbit = {}
	GameState._income_log = []
	Research.now_override = 1000.0


func after_each() -> void:
	for key: String in _keep:
		GameState.set(key, _keep[key])
	CradleMode.profile = _profile
	ShuttleBuild.building = _building
	BenchLists.amount = _amount
	Research.now_override = -1.0


func _know(ids: Array) -> void:
	GameState.flags["research"] = {"done": ids, "queue": [], "active": {}}


func _set_cubes(n: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(n)


func _panel(cats: Array, rows: Callable) -> ListDetail:
	var panel := ListDetail.new()
	panel.categories = cats
	panel.provider = rows
	add_child_autofree(panel)
	return panel


func test_a_project_names_the_base_level_before_the_player_saves_up_for_it() -> void:
	_know(["salvage_logic", "soil_survey"])
	GameState.world = {"hub_level": 2}
	_set_cubes(100.0)
	var base: String = tr("Needs base level %d") % 3
	var panel := _panel(BenchLists.research_cats(), BenchLists.research)
	assert_true(panel.select_id("seedling_blueprint"))
	var row: Dictionary = panel._find("seedling_blueprint")
	assert_eq(row.state, "short", "price, effect and description stay in view")
	assert_eq(row.requires, base)
	assert_eq(panel._d_req.text, tr("REQUIRES   %s") % base)
	assert_true(panel._d_req.visible)
	assert_true(panel._d_cost.visible)
	assert_eq(panel._d_btn.tooltip_text, base, "the dim button gives the same reason")
	# Enough money: the same requirement, now the only one left.
	_set_cubes(50000.0)
	panel.refresh()
	row = panel._find("seedling_blueprint")
	assert_eq(row.state, "locked")
	assert_eq(row.requires, base)
	# Enough base, no money: the price alone.
	GameState.world = {"hub_level": 3}
	_set_cubes(100.0)
	panel.refresh()
	row = panel._find("seedling_blueprint")
	assert_eq(row.state, "short")
	assert_eq(row.requires, "")
	assert_eq(panel._d_req.text, ListDetail.need_text(row.price))
	assert_eq(Research.reason("seedling_blueprint"), tr("Not enough %s") % Currencies.local_unit())
	_set_cubes(50000.0)
	panel.refresh()
	assert_eq(panel._find("seedling_blueprint").state, "ready")
	assert_false(panel._d_btn.disabled)
	await get_tree().process_frame  # release the replaced rows


func test_a_full_queue_is_named_while_the_money_is_short() -> void:
	_set_cubes(100000.0)
	for id: String in ["scoop_beam", "field_notebook", "soil_survey", "water_testing"]:
		assert_true(Research.start(id), id)
	_set_cubes(0.0)
	var rows := BenchLists.research().filter(func(r: Dictionary) -> bool: return r.id == "hardy_weeds")
	assert_eq(rows.size(), 1)
	if rows.is_empty():
		return
	assert_eq(rows[0].state, "short")
	assert_eq(rows[0].requires, tr("Queue is full"))
	assert_false(rows[0].act.call())


func _rocket_row() -> Dictionary:
	for row: Dictionary in BenchLists._rocket(null):
		if row.id == "rocket_tier":
			return row
	fail_test("the rocket has no row on the workbench")
	return {}


func test_the_last_rocket_names_its_research_before_the_price_is_saved_up() -> void:
	GameState.orbit = {"rocket_owned": true}
	_know([])
	for tier: int in [1, 2]:
		GameState.flags["rocket_tier"] = tier
		var early := _rocket_row()
		assert_eq(early.get("state"), "short")
		assert_eq(early.get("requires"), "", "Mk %d only costs money" % (tier + 1))
	GameState.flags["rocket_tier"] = 3
	var need: String = tr("Needs the Rocket Cargo research")
	var row := _rocket_row()
	assert_eq(row.get("state"), "short")
	assert_eq(row.get("requires"), need)
	assert_eq(ListDetail.block_reason(row), need)
	for id: String in row.price:
		GameState.currencies[id] = BigNum.from_float(float(row.price[id]))
	assert_eq(_rocket_row().get("state"), "locked")
	assert_eq(_rocket_row().get("requires"), need)
	assert_false(RocketTiers.upgrade())
	_know(["rocket_cargo"])
	assert_eq(_rocket_row().get("state"), "ready")
	assert_eq(RocketTiers.blocker(), "")
	GameState.currencies = {}
	assert_eq(_rocket_row().get("state"), "short")
	assert_eq(_rocket_row().get("requires"), "", "only the price is left")
	assert_ne(RocketTiers.blocker(), "")


func test_a_finished_machine_upgrade_offers_no_further_level() -> void:
	GameState.world = {"hub_level": 5, "stations": {"conveyor": true, "recycler": true, "baler": {}}}
	_set_cubes(1.0e9)
	var panel := _panel(BenchLists.UPGRADE_CATS, BenchLists.upgrades.bind(null))
	for id: String in ["belt_speed", "baler_speed", "recycler_yield"]:
		var top: int = Economy.upgrade_max(id)
		GameState.upgrades[id] = top - 1
		assert_true(panel.select_id(id))
		assert_true(panel._d_btn.visible, "%s: the last level is for sale" % id)
		assert_eq(panel._d_btn.text, tr("Buy level %d") % top)
		assert_eq(Economy.buy_upgrade(id, 1), 1)
		panel.refresh()
		var row: Dictionary = panel._find(id)
		assert_eq(row.state, "done", id)
		assert_eq(row.action, "", id)
		assert_eq(row.price, {}, id)
		assert_eq(row.table.size(), 2, "%s: level and value, no next one" % id)
		assert_false(panel._d_btn.visible, id)
		assert_eq(panel._d_line.get_child_count(), 2, "%s: the icon and today's value, no arrow" % id)
		assert_eq(Economy.buy_upgrade(id, 1), 0)
	await get_tree().process_frame  # release the replaced rows


func test_a_finished_robot_upgrade_offers_no_further_level() -> void:
	for id: String in ["bot_scoopie_speed", "bot_scoopie_scoop_rate", "bot_haulbug_speed", "bot_haulbug_carry"]:
		GameState.upgrades[id] = Economy.upgrade_max(id)
		var row := BenchLists._upgrade_item(id, "fleet")
		assert_eq(row.state, "done", id)
		assert_eq(row.action, "", id)
		assert_eq(row.price, {}, id)
		# The Bot Bay still fills in what this model really does with it.
		BenchBots._quote_fleet(row, str(Economy.upgrade_defs[id].robot), 0)
		assert_gt(row.table.size(), 2, id)
		assert_false(str(row.table).contains("→"), id)
		assert_false(str(row.table).contains(tr("Next")), id)
