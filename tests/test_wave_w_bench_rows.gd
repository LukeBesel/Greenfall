extends GutTest
## Workbench rows say what really stands in the way, and a finished upgrade offers nothing more.

var _keep: Dictionary
var _profile: Dictionary
var _building: bool


func before_each() -> void:
	_keep = {}
	for key: String in ["currencies", "flags", "stats", "upgrades", "world", "districts", "orbit", "_income_log"]:
		_keep[key] = GameState.get(key)
	_profile = CradleMode.profile
	_building = ShuttleBuild.building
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
