extends GutTest
## A finished machine or robot upgrade shows what it does now and offers nothing more.

var _keep: Dictionary
var _profile: Dictionary
var _amount: int


func before_each() -> void:
	_keep = {}
	for key: String in ["currencies", "flags", "stats", "upgrades", "world", "districts", "orbit", "_income_log"]:
		_keep[key] = GameState.get(key)
	_profile = CradleMode.profile
	_amount = BenchLists.amount
	BenchLists.amount = 1
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.world = {}
	GameState.districts = {}
	GameState.orbit = {}
	GameState._income_log = []


func after_each() -> void:
	for key: String in _keep:
		GameState.set(key, _keep[key])
	CradleMode.profile = _profile
	BenchLists.amount = _amount


func test_a_finished_machine_upgrade_offers_no_further_level() -> void:
	GameState.world = {"hub_level": 5, "stations": {"conveyor": true, "recycler": true, "baler": {}}}
	GameState.currencies["cubes"] = BigNum.from_float(1.0e9)
	var panel := ListDetail.new()
	panel.categories = BenchLists.UPGRADE_CATS
	panel.provider = BenchLists.upgrades.bind(null)
	add_child_autofree(panel)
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
