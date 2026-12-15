extends GutTest
## F074: a pre-patch crew save (tools/fable/f074/old_orders.gd) loaded by the game's own
## SphereCrew.from_dict. Converting it must be a one-way step that settles: loading the
## converted save again changes nothing, and no load pays, adds or drops anything.

const Replay := preload("res://tools/fable/f071/mode_replay.gd")
const OldOrders := preload("res://tools/fable/f074/old_orders.gd")

var _saved: Array


func before_each() -> void:
	_saved = [GameState.currencies, GameState.stats, JunkCube.planet_radius, SphereCrew.active, GameState._income_log]
	GameState.stats = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.stats = _saved[1]
	JunkCube.planet_radius = _saved[2]
	SphereCrew.active = _saved[3]
	GameState._income_log = _saved[4]


func _world(near: bool) -> Replay:
	var w := Replay.new(self, 74, 0, 0)
	if near:
		w.beside()
	else:
		w.away()
	# Half of the painted patch is already finished, as in a save made mid-order.
	for i: int in range(20, 32):
		w.crew.cells.set_junk(w.region[i], 0.0)
		w.crew.cells.set_state(w.region[i], 1)
	return w


func _old(w: Replay, overload: int = 9) -> Dictionary:
	var dirs := func(c: int) -> Array:
		var v: Vector3 = w.crew.grid.centers[c]
		return [v.x, v.y, v.z]
	return OldOrders.build(w.region, Replay.HOME, dirs, overload)


func _through_file(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


## Facing vectors are re-normalised in 32-bit on every load and move in the 7th decimal
## place. That is not a change of state, so numbers are compared to 5 places.
func _rounded(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _rounded(v[k])
		return out
	if v is Array:
		return (v as Array).map(_rounded)
	if v is float:
		return snappedf(v, 0.00001)
	return v


func _text(d: Dictionary) -> String:
	return JSON.stringify(_rounded(_through_file(d)), "  ", true)


func _wallet() -> float:
	return GameState.get_currency("cubes").to_float()


func _cargo(d: Dictionary) -> Dictionary:
	var carry := 0.0
	var pieces := 0
	var hopper := 0.0
	for r: Dictionary in d["robots"]:
		hopper += float(r.get("hopper", 0.0))
		for v: float in r.get("carry", []):
			carry += v
			pieces += 1
	var lying := 0.0
	for b: Dictionary in d["bales"]:
		lying += float(b["value"])
	return {"robots": (d["robots"] as Array).size(), "hopper": hopper, "carry": carry, "pieces": pieces, "lying": lying,
		"bales": (d["bales"] as Array).size(), "cashed": float(d.get("cashed", 0.0))}


## Old save -> load -> save -> load -> save -> load -> save. The first save is the
## converted form; every later one must be the same text.
func test_conversion_settles_after_one_load(near: bool = use_parameters([false, true])) -> void:
	var w := _world(near)
	var old := _old(w)
	var wallet := _wallet()
	w.crew.from_dict(_through_file(old))
	var first := w.crew.to_dict()
	var texts: Array[String] = [_text(first)]
	var gen := first
	for n: int in 12:
		w.crew.from_dict(_through_file(gen))
		gen = w.crew.to_dict()
		texts.append(_text(gen))
	for n: int in range(1, texts.size()):
		assert_eq(texts[n], texts[0], "save generation %d equals the converted save" % (n + 1))
	assert_eq(_wallet(), wallet, "thirteen loads paid nothing")
	var a := _cargo(old)
	var b := _cargo(first)
	gut.p("F074 %s: old %s" % ["beside" if near else "distant", a])
	gut.p("F074 %s: new %s" % ["beside" if near else "distant", b])
	for k: String in a:
		assert_almost_eq(float(b[k]), float(a[k]), 0.0001, "%s kept by the conversion" % k)
	w.close()


## What each old shape turns into.
func test_each_old_shape_converts_as_intended() -> void:
	var w := _world(false)
	var old := _old(w)
	w.crew.from_dict(_through_file(old))
	var now := w.crew.to_dict()
	var robots: Array = now["robots"]
	assert_eq(str(robots[0]["role"]), "clean", "a Scoopie with no role cleans")
	assert_eq(str(robots[1]["type"]), "scoopie", "a retired type comes back as a Scoopie")
	assert_eq(str(robots[1]["name"]), "Bolt-1", "a repeated old name is kept as saved")
	assert_eq(str(robots[2]["role"]), "haul", "a loaded Multibot with no role keeps hauling")
	assert_eq(str(robots[3]["role"]), "haul", "a Haul Bug hauls")
	assert_eq((robots[3]["carry"] as Array), (old["robots"][3]["carry"] as Array), "the overloaded forks keep every bale, in order")
	assert_eq((robots[2]["carry"] as Array), [11.0, 12.5], "the Multibot's load is kept")
	var zone: Array = now["zones"]["clean"]
	assert_false(zone.has(-3) or zone.has(99999999), "cells that are not on this globe leave the order")
	assert_eq(zone.count(w.region[25]), 1, "a cell painted twice is in the order once")
	for i: int in range(32, 44):
		assert_true(zone.has(w.region[i]), "unfinished painted cell %d stays in the order" % i)
	assert_eq(int((now["zone_n"] as Dictionary).get("clean", -1)), 2, "the head count for cleaning is kept")
	assert_false((now["zone_n"] as Dictionary).has("haul"), "a zero head count by plain role is dropped")
	assert_false((now["zone_n"] as Dictionary).has("skim"), "a negative head count is dropped")
	var lumi_bale: Dictionary = now["bales"][2]
	assert_eq(float(lumi_bale["raw"]), 44.0, "Lumi's bale keeps its own value")
	assert_true(lumi_bale.has("info"), "Lumi's old bale gets a grade from its volume")
	for b: Dictionary in now["bales"]:
		assert_eq((b["dir"] as Array).size(), 3, "every bale has a place now")
	w.close()


## A painted patch stays whole in the order until its last connected cell is done (the
## game's rule). The half-done old order must follow it the same way whether it is
## pruned straight after the first load or after another save and load.
func test_the_half_done_order_ends_the_same_before_or_after_a_resave() -> void:
	var a := _world(false)
	a.crew.from_dict(_through_file(_old(a)))
	var b := _world(false)
	b.crew.from_dict(_through_file(_old(b)))
	b.crew.from_dict(_through_file(b.crew.to_dict()))
	assert_eq(a.crew.prune_zones(), 0, "half done: nothing leaves the order yet")
	assert_eq(b.crew.prune_zones(), 0, "half done after a resave: the same")
	var za: Array = (a.crew.zones["clean"] as Dictionary).keys()
	var zb: Array = (b.crew.zones["clean"] as Dictionary).keys()
	za.sort()
	zb.sort()
	assert_eq(za, zb, "the same cells are ordered")
	assert_eq(za.size(), 24, "all 24 real cells, once each")
	var pa: Array = a.crew._pending_area.keys()
	var pb: Array = b.crew._pending_area.keys()
	pa.sort()
	pb.sort()
	assert_eq(pa, pb, "the same cells still wait for work")
	assert_eq(pa.size(), 12, "exactly the unfinished half waits")
	for w: Replay in [a, b]:
		for i: int in range(32, 44):
			w.crew.cells.set_junk(w.region[i], 0.0)
			w.crew.cells.set_state(w.region[i], 1)
	var dropped_a := a.crew.prune_zones()
	var dropped_b := b.crew.prune_zones()
	gut.p("F074 order finished: %d cells cleared from it straight away, %d after a resave" % [dropped_a, dropped_b])
	assert_eq(dropped_a, 24, "the finished order clears as one patch")
	assert_eq(dropped_b, dropped_a, "the same after a resave")
	assert_false(a.crew.zones.has("clean") or b.crew.zones.has("clean"), "the cleaning order is closed in both")
	assert_eq(a.crew.prune_zones(), 0, "closing twice does nothing")
	a.close()
	b.close()


func _value_held(w: Replay) -> float:
	var v := 0.0
	for u: Dictionary in w.crew.units:
		for x: float in u["carry"]:
			v += x
	for b: Dictionary in w.crew.bales:
		v += float(b["value"])
	return v


## Played on from the old save, with a Continue every 15 s: each old bale (the overload
## included) is paid once, at the crew rate, whichever save generation it rode in.
func test_old_cargo_is_paid_once_across_save_generations(near: bool = use_parameters([false, true])) -> void:
	var w := _world(near)
	var old := _old(w)
	# Only the old cargo: no cleaning robot adds new junk to the sums.
	(old["robots"] as Array).remove_at(1)
	(old["robots"] as Array).remove_at(0)
	(old["zones"] as Dictionary).erase("clean")
	var wallet := _wallet()
	w.crew.from_dict(_through_file(old))
	var owed := _value_held(w)
	var loads := 1
	for n: int in 12:
		w.run(15.0)
		assert_almost_eq((_wallet() - wallet) / Hub.trade_mult() + _value_held(w), owed, 0.01, "paid + still held = the old cargo, after %d s" % ((n + 1) * 15))
		w.crew.from_dict(_through_file(w.crew.to_dict()))
		loads += 1
	var paid := (_wallet() - wallet) / Hub.trade_mult()
	gut.p("F074 %s: old cargo worth %.1f, paid %.1f, still held %.1f after 180 s and %d loads; claims '%s'" % [
		"beside" if near else "distant", owed, paid, _value_held(w), loads, w.claims()])
	assert_gt(paid, 0.0, "the haulers did deliver")
	assert_eq(w.claims(), "", "no claim left over")
	w.close()


## Old layouts (ground version under 5) never get the two-bank river routing, however
## often the flag is applied; asking again is harmless.
func test_old_ground_versions_keep_one_bank_however_often_set() -> void:
	var w := _world(false)
	w.crew.from_dict(_through_file(_old(w)))
	var before := _text(w.crew.to_dict())
	for version: int in [0, 1, 2, 3, 4, 4, 0]:
		w.crew.set_banks(version, null)
		assert_null(w.crew.crossing, "ground version %d has no river crossing" % version)
	w.crew.set_banks(5, null)
	assert_null(w.crew.crossing, "the current ground without a town has none either")
	assert_eq(_text(w.crew.to_dict()), before, "setting the flag changes nothing that is saved")
	w.close()
