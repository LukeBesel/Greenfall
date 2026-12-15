extends RefCounted
## F062: can a player who upgraded early ever be made to pay for the same thing twice?
##
## A seeded random walk over everything that touches upgrade levels before the bridge,
## on the real GameState with the real Economy, Glim, SaveManager.migrate and Pace code:
## buying Lumi's upgrades and Juno's tiers in any legal order, earning, saving and loading,
## base level changes, walking to a second yard (base level 1 again), research arriving,
## Juno being found late, the bridge being fixed.
##
## After every step it checks:
##   R1 no level or tier went down
##   R2 a purchase charged exactly the listed price of that one level
##   R3 the same level of the same thing was never charged twice
##   R4 money only moved on a purchase or an earning
##   R5 an owned level still has its effect when its gate is closed again
##   R6 every "buy this upgrade" goal already owned reads as done and asks no price

const OPS := ["earn", "buy", "buy", "buy", "juno", "save_load", "base_up", "other_yard", "home_yard",
	"research", "find_juno", "bridge"]

var objectives: Objectives      # not in the tree: only value_of / _price_for are used
var steps: Array = []           # goal definitions of type "upgrade"
var seen := {}                  # op name -> times it really did something
var tamper: Callable            # tests only: a planted fault, called after each step
var _paid := {}                 # "id@level" -> true
var _levels := {}
var _tiers := {}


func _init() -> void:
	objectives = Objectives.new()
	for d: Variant in Economy.read_json("res://data/objectives.json").get("steps", []):
		_collect(d)
	if steps.is_empty():
		_collect(Economy.read_json("res://data/objectives.json"))


func free_nodes() -> void:
	objectives.free()


func _collect(x: Variant) -> void:
	if x is Dictionary:
		if str((x as Dictionary).get("type", "")) == "upgrade" and (x as Dictionary).has("key"):
			steps.append(x)
			return
		for v: Variant in (x as Dictionary).values():
			_collect(v)
	elif x is Array:
		for v: Variant in x:
			_collect(v)


static func _ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in Economy.upgrade_order:
		if str(Economy.upgrade_defs[id].get("tab", "patch")) == "patch":
			out.append(id)
	return out


func _wallet() -> Array:
	return [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]


func _snapshot() -> void:
	_levels = GameState.upgrades.duplicate()
	_tiers = (Glim.st()["tiers"] as Dictionary).duplicate()


## Runs `count` random steps from a fresh game. Returns {index, fault, op} (index -1 = clean).
func run(rng_seed: int, count: int, old_save: bool = false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	GameState.new_game()
	_paid.clear()
	if old_save:
		# A save from before the slow start: a few levels, then the real migration grants.
		var ids := _ids()
		for i: int in 4:
			var id: String = ids[rng.randi_range(0, ids.size() - 1)]
			GameState.upgrades[id] = rng.randi_range(1, maxi(1, mini(4, Economy.upgrade_max(id))))
		var before: Dictionary = GameState.upgrades.duplicate()
		var d: Dictionary = GameState.to_dict()
		d["version"] = 2
		GameState.from_dict(SaveManager.migrate(JSON.parse_string(JSON.stringify(d))))
		for id: String in before:
			if GameState.level_of(id) < int(before[id]):
				return {"index": 0, "fault": "R1 %s fell from %d to %d in the old-save migration" % [id, int(before[id]), GameState.level_of(id)], "op": "migrate"}
		for id: String in GameState.upgrades:
			for lv: int in GameState.level_of(id):
				_paid["%s@%d" % [id, lv]] = true
	_snapshot()
	for i: int in count:
		var op: String = OPS[rng.randi_range(0, OPS.size() - 1)]
		var fault := _step(op, rng)
		if fault != "":
			return {"index": i, "fault": fault, "op": op}
	return {"index": -1, "fault": "", "op": ""}


func _step(op: String, rng: RandomNumberGenerator) -> String:
	var money := _wallet()
	var charged := false
	match op:
		"earn":
			GameState.add_currency("cubes", BigNum.from_float(float(rng.randi_range(20, 3000))))
			GameState.add_currency("parts", BigNum.from_float(float(rng.randi_range(0, 60))))
			seen[op] = int(seen.get(op, 0)) + 1
			_snapshot()
			return ""
		"buy":
			var ids := _ids()
			var id: String = ids[rng.randi_range(0, ids.size() - 1)]
			var lv := GameState.level_of(id)
			var price := Economy.upgrade_cost(id, lv).to_float()
			if Economy.buy_upgrade(id, 1) > 0:
				charged = true
				seen[op] = int(seen.get(op, 0)) + 1
				var spent: float = money[0] - _wallet()[0]
				if absf(spent - price) > 0.01:
					return "R2 %s level %d listed %.0f, charged %.2f" % [id, lv + 1, price, spent]
				var key := "%s@%d" % [id, lv]
				if _paid.has(key):
					return "R3 %s level %d was paid for twice" % [id, lv + 1]
				_paid[key] = true
				if GameState.level_of(id) != lv + 1:
					return "R2 %s paid one level, got %d" % [id, GameState.level_of(id) - lv]
		"juno":
			var tracks := Glim.tracks()
			var tid := str((tracks[rng.randi_range(0, tracks.size() - 1)] as Dictionary).get("id", ""))
			var tier := Glim.tier(tid)
			var cost := Glim.next_cost(tid)
			if Glim.buy(tid):
				charged = true
				seen[op] = int(seen.get(op, 0)) + 1
				var now := _wallet()
				if absf(money[0] - now[0] - float(cost.get("cubes", 0.0))) > 0.01 or absf(money[1] - now[1] - float(cost.get("parts", 0.0))) > 0.01:
					return "R2 Juno %s tier %d listed %s, charged %.2f cubes %.2f parts" % [tid, tier + 1, str(cost), money[0] - now[0], money[1] - now[1]]
				var key := "juno:%s@%d" % [tid, tier]
				if _paid.has(key):
					return "R3 Juno %s tier %d was paid for twice" % [tid, tier + 1]
				_paid[key] = true
		"save_load":
			var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
			GameState.from_dict(SaveManager.migrate(d))
			seen[op] = int(seen.get(op, 0)) + 1
		"base_up":
			GameState.world["hub_level"] = mini(3, int(GameState.world.get("hub_level", 1)) + 1)
			seen[op] = int(seen.get(op, 0)) + 1
		"other_yard":
			# A second yard that is still a lean-to: its bench gates by its own level.
			if GameState.districts.has(0) and GameState.current_hub == 0:
				GameState.districts[1] = {"hub_level": 1}
				GameState.current_hub = 1
				GameState.world = GameState.districts[1]
				seen[op] = int(seen.get(op, 0)) + 1
		"home_yard":
			if GameState.current_hub == 1 and GameState.districts.has(0):
				GameState.current_hub = 0
				GameState.world = GameState.districts[0]
				seen[op] = int(seen.get(op, 0)) + 1
		"research":
			if not Research.has("auto_baler"):
				Research.grant("auto_baler")
				seen[op] = int(seen.get(op, 0)) + 1
		"find_juno":
			if not Glim.is_found():
				Glim.set_found(true)
				seen[op] = int(seen.get(op, 0)) + 1
		"bridge":
			GameState.flags[Bellford.FLAG_FIXED] = true
			seen[op] = int(seen.get(op, 0)) + 1
	if tamper.is_valid():
		tamper.call(op)
	var fault := _check(money, charged)
	_snapshot()
	return fault


func _check(money: Array, charged: bool) -> String:
	for id: String in _levels:
		if GameState.level_of(id) < int(_levels[id]):
			return "R1 %s fell from %d to %d" % [id, int(_levels[id]), GameState.level_of(id)]
	var tiers: Dictionary = Glim.st()["tiers"]
	for id: String in _tiers:
		if int(tiers.get(id, 0)) < int(_tiers[id]):
			return "R1 Juno %s fell from %d to %d" % [id, int(_tiers[id]), int(tiers.get(id, 0))]
	if not charged:
		var now := _wallet()
		if absf(now[0] - float(money[0])) > 0.01 or absf(now[1] - float(money[1])) > 0.01:
			return "R4 money moved without a purchase: %s to %s" % [str(money), str(now)]
	for id: String in _ids():
		var lv := GameState.level_of(id)
		if lv <= 0:
			continue
		var u: Dictionary = Economy.upgrade_defs[id]
		if u.has("chart_levels"):
			continue
		var without: Dictionary = GameState.upgrades.duplicate()
		without[id] = 0
		var stat_id := str(u["stat"])
		if Economy.stat(stat_id) <= Economy.stat(stat_id, without):
			return "R5 %s level %d has no effect (unlocked: %s)" % [id, lv, str(Economy.is_unlocked(id))]
	for def: Dictionary in steps:
		var key := str(def.get("key", ""))
		var target := int(def.get("target", 1))
		if GameState.level_of(key) >= target:
			if objectives.value_of(def) < float(target):
				return "R6 goal '%s' not done although %s is level %d" % [str(def.get("id", "")), key, GameState.level_of(key)]
			if not objectives._price_for(def).is_empty():
				return "R6 goal '%s' still asks %s although owned" % [str(def.get("id", "")), str(objectives._price_for(def))]
	return ""
