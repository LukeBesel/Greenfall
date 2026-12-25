extends GutTest
## Rows of the workbench, the Bot Bay and the Locker with nothing to sell. A finished upgrade still
## offered "Buy level 11" and a value after buying it, and pressing it, a look that is worn already,
## the built telescope or a busy Bay blamed the money: "Not enough cubes or Parts."

const KEPT: Array[String] = ["flags", "stats", "upgrades", "world", "currencies"]

var _was: Dictionary = {}
var _said: Array[String] = []


func before_each() -> void:
	for key: String in KEPT:
		_was[key] = GameState.get(key)
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.world = {"hub_level": 1, "stations": {"conveyor": true, "recycler": true, "baler": {}}}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	BenchLists.amount = 1
	_said.clear()
	Refuse._last.clear()
	EventBus.toast.connect(_heard)


func after_each() -> void:
	EventBus.toast.disconnect(_heard)
	Refuse._last.clear()
	for key: String in KEPT:
		GameState.set(key, _was[key])


func _heard(text: String, _kind: String) -> void:
	_said.append(text)


func _press(row: Dictionary) -> void:
	var menu := ListDetail.new()
	menu.provider = func() -> Array: return [row]
	menu.categories = [[row.cat, "Page"]]
	add_child_autofree(menu)
	menu._do(row.id)


func test_a_finished_upgrade_offers_no_further_level() -> void:
	var seen := 0
	for id: String in Economy.upgrade_order:
		var d: Dictionary = Economy.upgrade_defs[id]
		var rid := str(d.get("robot", ""))
		if Economy.upgrade_max(id) <= 0 or d.get("retired", false):
			continue
		GameState.upgrades = {id: Economy.upgrade_max(id)}
		var row := BenchLists._upgrade_item(id, "fleet" if rid != "" else "machines")
		if row.state != "done":
			continue  # still behind a lock, or a switch now
		seen += 1
		if rid != "":
			BenchBots._quote_fleet(row, rid, 0)
		var shown: Array = ListDetail.squeeze_table(row.table)
		assert_eq(shown[2], "", "%s: no value after buying it" % id)
		assert_ne(shown[0], "", "%s: its level" % id)
		for line: Array in shown[3]:
			assert_false(str(line[1]).contains("→"), "%s: %s does not grow" % [id, line[0]])
		assert_eq(row.action, "", "%s: no button" % id)
		assert_true(row.price.is_empty(), "%s: no price" % id)
	assert_gt(seen, 5, "the machines and the robots")


func test_pressing_a_finished_upgrade_says_it_is_finished() -> void:
	GameState.upgrades = {"belt_speed": Economy.upgrade_max("belt_speed")}
	var row := BenchLists._upgrade_item("belt_speed", "machines")
	assert_eq(row.state, "done")
	_press(row)
	assert_eq(_said, [tr("Fully upgraded.")] as Array[String])


func test_nothing_for_sale_never_blames_the_money(state: String = use_parameters(["done", "busy"])) -> void:
	_press({"id": "worn", "cat": "a", "name": "Red paint", "state": state, "tag": "WORN", "price": {}, "action": ""})
	assert_eq(_said, [] as Array[String])


func test_a_bay_that_is_busy_says_what_it_is_doing(left: float = use_parameters([12.0, 0.0])) -> void:
	var fleet: SphereFleet = autofree(SphereFleet.new())
	var bay: BotBay = autofree(BotBay.new())
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = {bay.key: {"type": "scoopie", "left": left}}
	var row := {"id": "build_haulbug", "cat": "build", "name": "Haul Bug", "state": "ready", "price": {"cubes": 5.0}, "action": "Build a Haul Bug", "table": []}
	BenchBots._assembly_row(row, fleet, bay, "haulbug")
	assert_eq(row.state, "busy")
	_press(row)
	assert_eq(_said, [tr("Keep cleaning. Come back when your robot is ready.") if left > 0.0 else tr("%s is ready.") % tr(str(Economy.robots["scoopie"].name))] as Array[String])
