extends GutTest
## The rocket's row on the workbench names the research it waits for, also while money is short.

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
	GameState.orbit = {"rocket_owned": true}
	GameState._income_log = []


func after_each() -> void:
	for key: String in _keep:
		GameState.set(key, _keep[key])
	CradleMode.profile = _profile
	ShuttleBuild.building = _building


func _know(ids: Array) -> void:
	GameState.flags["research"] = {"done": ids, "queue": [], "active": {}}


func _rocket_row() -> Dictionary:
	for row: Dictionary in BenchLists._rocket(null):
		if row.id == "rocket_tier":
			return row
	fail_test("the rocket has no row on the workbench")
	return {}


func test_the_last_rocket_names_its_research_before_the_price_is_saved_up() -> void:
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
	for id: String in row.get("price", {}):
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
