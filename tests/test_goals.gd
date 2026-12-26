extends GutTest

class FakeFleet:
	extends Node
	var counts: Dictionary = {}
	func count(type_id: String) -> int:
		return int(counts.get(type_id, 0))
	func robots() -> Array:
		return []

class FakeWorld:
	extends Node
	var fleet: FakeFleet
	var hex_levels: HexLevels

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_world = GameState.world
	GameState.flags = {}
	GameState.currencies = {}
	GameState.stats = {}
	GameState.world = {}


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world


func _make() -> Goals:
	var w := FakeWorld.new()
	w.fleet = FakeFleet.new()
	w.add_child(w.fleet)
	add_child_autofree(w)
	var g := Goals.new()
	g.world = w
	w.add_child(g)
	g.set_process(false)
	return g


func test_chain_is_long_and_ids_unique() -> void:
	var g: Goals = _make()
	assert_gte(g.chain.size(), 40)
	var ids: Dictionary = {}
	for e: Dictionary in g.chain:
		assert_false(ids.has(e["id"]), "duplicate goal id " + str(e["id"]))
		ids[e["id"]] = true
		assert_true(e.has("text") and e.has("type") and e.has("reward"))
	assert_eq(g.current().size(), 3)


func test_complete_pays_reward_and_advances() -> void:
	var g: Goals = _make()
	var first: int = g.current()[0]
	assert_eq(g.check(), -1, "nothing done yet")
	GameState.stats["junk_scooped"] = 100.0
	assert_eq(g.check(), first)
	assert_true(g.is_done(first))
	var r: Dictionary = g.reward_of(first)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(r["cubes"]), 0.01)
	assert_false(g.current().has(first))
	assert_eq(g.current().size(), 3, "next goal slides in")
	assert_eq((GameState.flags["goals_done"] as Array).size(), 1)


func test_one_completion_per_beat() -> void:
	var g: Goals = _make()
	GameState.stats["junk_scooped"] = 100.0
	GameState.stats["cubes_made"] = 5.0
	GameState.stats["cubes_cashed"] = 5.0
	GameState.stats["junk_dumps"] = 5.0  # [pace] the second goal empties the chest
	GameState.stats["upgrades_bought"] = 5.0
	assert_gte(g.check(), 0)
	assert_eq(g.done_count(), 1)
	g.check()
	g.check()
	assert_eq(g.done_count(), 3)


func test_progress_persists_via_flags() -> void:
	var g: Goals = _make()
	GameState.stats["junk_scooped"] = 100.0
	g.check()
	var g2: Goals = _make()
	assert_eq(g2.done_count(), 1)
	assert_eq(g2.current()[0], g.current()[0])


func test_value_types() -> void:
	var g: Goals = _make()
	var by_id: Dictionary = {}
	for i: int in g.chain.size():
		by_id[str(g.chain[i]["id"])] = i
	(g.world as FakeWorld).fleet.counts["scoopie"] = 1
	assert_eq(g.value_of(by_id["scoopie_1"]), 1.0)
	GameState.world["hub_level"] = 2
	assert_eq(g.value_of(by_id["base_2"]), 2.0)
	GameState.world["orders"] = {"groups": {"clean": {"zone": [3, 4], "mode": "stay"}}, "bots": {"Bolt-01": {"zone": [4, 5]}}}
	assert_eq(Goals.zone_hex_count(), 3, "painted zones still count (the zone goal type stays for data that wants it)")  # [v8bot] no zone goal in the chain
	assert_false(by_id.has("zone_1"), "the game does not ask for a work zone")
	GameState.flags["tier_drip"] = 2
	assert_eq(g.value_of(by_id["tier_1"]), 2.0)
	GameState.add_currency("cubes", BigNum.from_float(1500))
	assert_gte(g.value_of(by_id["earn_1k"]), 1500.0)
	assert_almost_eq(g.progress(by_id["earn_1k"]), 1.0, 0.001)


## One thing at a time: the first clean hex already brings "Hex clean!" and WREN's next step, so
## the line that points at the map waits for the second clean hex.
func test_map_hint_waits_for_the_second_clean_hex() -> void:
	var was_flags: Dictionary = GameState.flags.duplicate(true)
	var was_stats: Dictionary = GameState.stats.duplicate(true)
	GameState.flags.erase("map_hint")
	GameState.flags.erase("map_seen")
	var said: Array[String] = []
	var on_toast := func(text: String, _kind: String = "") -> void: said.append(text)
	EventBus.toast.connect(on_toast)
	var ol := OrbitLayers.new()
	GameState.stats["hexes_cleaned"] = 1
	ol._map_hint(0, Vector3.ZERO, BigNum.zero())
	assert_eq(said.size(), 0, "nothing at the first clean hex")
	assert_false(bool(GameState.flags.get("map_hint", false)))
	GameState.stats["hexes_cleaned"] = 2
	ol._map_hint(0, Vector3.ZERO, BigNum.zero())
	assert_eq(said.size(), 1, "one line at the second")
	ol._map_hint(0, Vector3.ZERO, BigNum.zero())
	assert_eq(said.size(), 1, "and only once")
	EventBus.toast.disconnect(on_toast)
	ol.free()
	GameState.flags = was_flags
	GameState.stats = was_stats


## Anvil's and Rime's late goals fit the wallet of the hour they are made for. A planet cleaned far ahead of
## its bases must not get the rest for nothing.
func test_a_late_goal_pays_no_more_than_a_tenth_of_what_was_earned() -> void:
	var g: Goals = _make()
	g.chain = [{"id": "x_pct25", "type": "planet_pct", "target": 0.25, "pay_least": 40000, "reward": {"cubes": 5.0e12, "parts": 200}}]
	GameState.stats["cubes_earned_total"] = BigNum.from_float(2.0e14).serialize()
	assert_eq(float(g.reward_of(0)["cubes"]), 5.0e12, "at its hour: all of it")
	GameState.stats["cubes_earned_total"] = BigNum.from_float(1.234e10).serialize()
	assert_almost_eq(float(g.reward_of(0)["cubes"]), 1.2e9, 1.0, "far too early: a tenth, on two digits")
	assert_eq(int(g.reward_of(0)["parts"]), 200, "Parts stay")
	GameState.stats["cubes_earned_total"] = [0.0, 0]
	assert_almost_eq(float(g.reward_of(0)["cubes"]), 40000.0, 0.01, "never under what it always paid")
	assert_eq(float(g.chain[0]["reward"]["cubes"]), 5.0e12, "the list itself is left alone")


func test_the_late_goals_of_rime_and_anvil_grow() -> void:
	for id: String in ["rime", "anvil"]:
		var last: float = 0.0
		var n: int = 0
		for d: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/%s/route.json" % id)) as Dictionary)["goals"]:
			assert_eq(d.has("pay_least"), (d["reward"] as Dictionary).has("cubes"), str(d["id"]))
			if d.has("pay_least"):
				var cap := float(d["reward"]["cubes"])
				assert_gt(float(d["pay_least"]), 0.0, str(d["id"]))
				assert_gt(cap, float(d["pay_least"]), str(d["id"]))
				# Anvil's small jobs can still pay during the story. Only its seven
				# cleanup milestones follow the late price curve.
				if id == "anvil" and d["type"] != "planet_pct":
					assert_lte(cap, 80000.0, str(d["id"]))
					continue
				n += 1
				assert_gt(cap, last, str(d["id"]))
				last = cap
		assert_eq(n, 15 if id == "rime" else 7, id)
