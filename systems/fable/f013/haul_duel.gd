extends "res://systems/fable/f012/west_bank.gd"
## F013. The same seed and the same player up to the second Scoopie, then
## one of three ways to deal with the bales two cleaners leave behind:
##   "ignore"  Lumi keeps scooping and sells only his own bales.
##   "manual"  Lumi fetches the crew's bales himself, a stack at a time.
##   "driver"  Lumi hires the first Haul Bug as soon as the Bay sells it.
## The crew, its queue and the driver are the game's own (SphereCrew.run_far).
## Lumi's fetching is this file's model on the real bale positions.

const Route := preload("res://systems/fable/f013/bale_route.gd")

var arm := "ignore"
var drops: Array[Dictionary] = []  # the first crew bales: {x, z, value}, metres from the pad

var _t0 := -1.0
var _start: Dictionary = {}
var _idle := {"scoopie": 0.0, "haulbug": 0.0}
var _queue_s := 0.0
var _queue_max := 0
var _seen: Dictionary = {}
var _own: Dictionary = {}
var _haul_trips := 0
var _hauled := 0
var _hauled_value := 0.0
var _haul_s := 0.0
var _scoop_s := 0.0
var _left_for_driver := 0
var _hire_t := -1.0


static func duel_policy(overrides: Dictionary = {}) -> Dictionary:
	var p := {
		## Crew bales that must be waiting before Lumi walks out for them.
		## 0 means a full stack (his carry cap).
		"haul_at": 0,
		## Before the driver is hired: "scoop" (sell only his own bales) or
		## "manual" (fetch the crew's as well).
		"until_hired": "scoop",
	}
	p.merge(overrides, true)
	return p


## Plays to the second Scoopie, then `horizon_s` game seconds of the arm.
func run_duel(p: Dictionary, which: String, horizon_s: float = 1200.0) -> Dictionary:
	arm = which
	var first := run(duel_policy(p))
	if not first["hired"]:
		return duel_report()
	attach_bellford()
	var guard := 0
	while fleet.count("scoopie") < 2 and now() < float(_policy["limit_s"]) and guard < 4000:
		guard += 1
		if not _field_trip():
			break
		_buy_story()
	if fleet.count("scoopie") < 2:
		return duel_report()
	_t0 = now()
	_start = _snapshot()
	_note("duel " + arm)
	guard = 0
	while now() < _t0 + horizon_s and guard < 20000:
		guard += 1
		if arm == "driver" and fleet.count("haulbug") == 0 and _buy_story():
			_hire_t = now()
		var fetch: bool = arm == "manual" or (arm == "driver" and fleet.count("haulbug") == 0 and _policy["until_hired"] == "manual")
		var want := int(_policy["haul_at"]) if int(_policy["haul_at"]) > 0 else maxi(1, player.carry_cap())
		if fetch and crew.bales.size() >= want:
			_haul_trip()
		elif not _scoop_trip():
			_advance(10.0)
	return duel_report()


func _snapshot() -> Dictionary:
	return {
		"earned": BigNum.from_serialized(GameState.stats["cubes_earned_total"]).to_float(),
		"cubes": _wallet("cubes"), "parts": _wallet("parts"), "crew_sold": crew.cashed,
		"robot_bales": float(GameState.stats.get("robot_bales", 0.0)),
		"clean": int(GameState.stats["hexes_cleaned"]), "loads": loads, "ledger": ledger.duplicate(true),
	}


func duel_report() -> Dictionary:
	var r := report()
	r["arm"] = arm
	r["duel"] = _t0 >= 0.0
	if _t0 < 0.0:
		return r
	var end := _snapshot()
	var minutes := (now() - _t0) / 60.0
	var waiting_value := 0.0
	for b: Dictionary in crew.bales:
		waiting_value += float(b["value"]) * Hub.trade_mult()
	var by_source := {}
	for key: String in end["ledger"]:
		var before: Dictionary = _start["ledger"].get(key, {})
		var gained := float(end["ledger"][key]["cubes"]) - float(before.get("cubes", 0.0))
		if gained > 0.005:
			by_source[key] = snappedf(gained, 0.1)
	var driven := 0.0
	for u: Dictionary in crew.units:
		if str(u["type"]) == "haulbug":
			driven += float(u["log"].get("hauled", 0.0))
	r.merge({
		"t0_min": _t0 / 60.0, "minutes": minutes,
		"cubes_t0": _start["cubes"], "parts_t0": _start["parts"], "parts_end": end["parts"],
		"driven": driven, "driven_per_min": driven / maxf((now() - _hire_t) / 60.0, 0.01) if _hire_t >= 0.0 else 0.0,
		"earned": end["earned"] - _start["earned"],
		"wallet_gain": end["cubes"] - _start["cubes"],
		"parts_gain": end["parts"] - _start["parts"],
		"by_source": by_source,
		"crew_bales": end["robot_bales"] - _start["robot_bales"],
		"crew_sold_cubes": end["crew_sold"] - _start["crew_sold"],
		"clean": end["clean"] - _start["clean"],
		"lumi_loads": end["loads"] - _start["loads"],
		"haul_trips": _haul_trips, "hauled": _hauled, "hauled_cubes": _hauled_value,
		"haul_min": _haul_s / 60.0, "scoop_min": _scoop_s / 60.0,
		"left_for_driver": _left_for_driver,
		"idle_scoopie_min": float(_idle["scoopie"]) / 60.0, "idle_driver_min": float(_idle["haulbug"]) / 60.0,
		"queue_avg": _queue_s / maxf(now() - _t0, 1.0), "queue_max": _queue_max,
		"waiting": crew.bales.size(), "waiting_cubes": waiting_value,
		"hire_after_min": (_hire_t - _t0) / 60.0 if _hire_t >= 0.0 else -1.0,
		"drivers": fleet.count("haulbug"),
	}, true)
	return r


# --- Lumi's two jobs ------------------------------------------------------------

## A stack of his own bales. With a driver they are left where they were
## pressed and join the crew's queue, as SphereBales.adopt does; without
## one he walks them to the scale.
func _scoop_trip() -> bool:
	var before := now()
	while _carried.size() < maxi(1, player.carry_cap()):
		if not _fill():
			if _carried.is_empty():
				return false
			break
	if fleet.count("haulbug") > 0:
		for info: Dictionary in _carried:
			_leave_for_driver(info)
		_carried.clear()
		_check_steps()
	else:
		var there_and_back := 2.0 * _walk_s()
		trips += 1
		walk_s += there_and_back
		_advance(there_and_back)
		_sell_carried()
	_scoop_s += now() - before
	return true


func _leave_for_driver(info: Dictionary) -> void:
	crew._bale_seq += 1
	var value: BigNum = info["value"]
	var mult: float = world.depot.sell_factor() / maxf(Hub.trade_mult(), 0.0001)
	var at := _at.normalized()
	crew.bales.append({"id": crew._bale_seq, "cell": grid.cell_at(at), "dir": at, "value": value.to_float() * mult,
		"units": float(info.get("volume", float(info.get("fill", 1.0)) * 12.0)), "claimed": "", "info": info, "raw": value.to_float()})
	_own[crew._bale_seq] = true
	_seen[crew._bale_seq] = true
	_left_for_driver += 1


## Out from the scale to the nearest waiting bales, one stack, and back.
## Each is lifted and weighed with the opening loop's fitted sale_s.
func _haul_trip() -> void:
	var cap := maxi(1, player.carry_cap())
	var from := _drop_point().normalized()
	var stops: Array[Vector3] = []
	for b: Dictionary in crew.bales:
		stops.append(b["dir"])
	var order := Route.nearest_first(from, stops, cap)
	var picked: Array[Dictionary] = []
	for i: int in order:
		picked.append(crew.bales[i])
	var metres := Route.loop_m(from, stops, order, grid.radius_m)
	var seconds := metres / maxf(player.stat("move_speed") * float(_policy["walk"]), 0.1)
	_advance(seconds)
	for b: Dictionary in picked:
		if not crew.bales.has(b):
			continue  # a driver got there first
		crew.bale_taken(b)
		_source = "haul"
		var cube := JunkCube.create(BigNum.from_float(float(b.get("raw", b["value"]))), b.get("info", {}))
		var before := _wallet("cubes")
		world.depot._cash(cube)
		cube.free()
		_hauled_value += _wallet("cubes") - before
		_hauled += 1
		seconds += float(_policy["sale_s"])
		_advance(float(_policy["sale_s"]))
	_haul_trips += 1
	_haul_s += seconds
	walk_s += seconds
	_check_steps()


# --- the queue, sampled ----------------------------------------------------------

func _advance(seconds: float) -> void:
	if _t0 < 0.0:
		super(seconds)
		return
	while seconds > 0.0:
		var dt := minf(seconds, 5.0)
		seconds -= dt
		super(dt)
		for u: Dictionary in crew.units:
			if str(u["mode"]) == "idle" and _idle.has(str(u["type"])):
				_idle[str(u["type"])] += dt
		_queue_s += crew.bales.size() * dt
		_queue_max = maxi(_queue_max, crew.bales.size())
		if drops.size() < 30:
			var home := grid.centers[HOME]
			var frame := SphereGrid.frame(home)
			for b: Dictionary in crew.bales:
				var id := int(b["id"])
				if _seen.has(id) or drops.size() >= 30:
					continue
				_seen[id] = true
				var v: Vector3 = ((b["dir"] as Vector3) - home) * grid.radius_m
				drops.append({"x": v.dot(frame.x), "z": v.dot(frame.z), "value": float(b["value"])})
