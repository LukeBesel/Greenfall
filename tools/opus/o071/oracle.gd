extends RefCounted
## [O071] Guidance trace oracle. Reads what the game SHOWS the player at one instant (the card from
## Objectives.current(), its step_target "to"/row, the beam from Objectives.waypoint_target(), the
## outlined hex, the situation line, the interact prompt kind under Lumi) and what he HAS (wallets,
## the card's own price, chest, carried bales, lift class, robots). Then asks, with production
## predicates only, whether at least one SHOWN action can advance the card:
##   bench / bay / place-with-row  -> the shown purchase is payable now (GameState.can_afford_all of
##                                    Objectives.step_price) and the row is not blocked
##   hex                           -> a dirty hex Lumi can finish with his lift exists where the card
##                                    points (target_hex, else the hex/trash beam), and cleaning can
##                                    supply what is missing (cubes via bales, Parts via finds, counts)
##   depot / scale                 -> Lumi carries a bale;  bin -> his chest holds something
##   place (no row)                -> the beam has a position
##   "" (no target)                -> only legal for timers / key presses / waits named below
## and flags a "stale" card when the card's own value_of >= target_of while it stays up.
## Each verdict: {ok: bool, why: String, ...the shown/has fields}. No state is changed, except in
## judge_broke(), which zeroes the wallets for one synchronous evaluation and restores them exactly.

const WAIT_KEYS: Array[String] = ["map", "time_played", "research_done"]


static func _f(v: Variant) -> float:
	if v is BigNum:
		return (v as BigNum).to_float()
	return float(v)


static func _wallets() -> Dictionary:
	var out := {}
	for k: String in GameState.currencies.keys():
		out[k] = snappedf(_f(GameState.currencies[k]), 0.01)
	return out


static func _price_str(price: Dictionary) -> Dictionary:
	var out := {}
	for k: String in price.keys():
		out[k] = snappedf(_f(price[k]), 0.01)
	return out


## What cleaning by hand can supply on this planet (cubes via bales, the local unit via bales,
## Parts via finds in junk; all three are earned by picking junk up).
static func _cleaning_supplies(cur: String) -> bool:
	return cur in ["cubes", "parts"] or Currencies.local_unit(PlanetSteps.planet()) == cur


static func _liftable_near(ob: Objectives, w: Node, rings: int) -> int:
	var f: HexField = w.get("field") as HexField
	var p: Patch = w.get("patch") as Patch
	if f == null or p == null:
		return -1
	if ob.target_hex >= 0 and ob._hex_ok(ob.target_hex):
		return ob.target_hex
	var best := -1
	var bd := INF
	for h: int in f.hexes_near(p.global_position, rings):
		var dd: float = p.global_position.distance_to(f.hex_center(h))
		if dd >= bd:
			continue
		if ob._hex_ok(h):
			bd = dd
			best = h
	return best


static func _dirty_near(w: Node, rings: int) -> int:
	var f: HexField = w.get("field") as HexField
	var p: Patch = w.get("patch") as Patch
	if f == null or p == null:
		return 0
	var n := 0
	for h: int in f.hexes_near(p.global_position, rings):
		if not f.is_clean(h) and not f.is_water(h) and f.hex_hub[h] == 0:
			n += 1
	return n


static func judge(w: Node) -> Dictionary:
	var ob: Objectives = w.get("objectives") as Objectives
	var p: Patch = w.get("patch") as Patch
	var out := {"ok": true, "why": ""}
	if ob == null or p == null:
		out["why"] = "no world"
		return out
	var def: Dictionary = ob.current()
	out["card"] = str(def.get("id", ""))
	out["text"] = str(def.get("text", ""))
	out["desc"] = str(def.get("desc", "")).left(140)
	out["type"] = str(def.get("type", ""))
	out["key"] = str(def.get("key", ""))
	out["revealed"] = ob.revealed
	if def.is_empty():
		out["why"] = "no card"
		return out
	var st: Dictionary = ob.step_target(def)
	var to: String = str(st.get("to", ""))
	var row: Array = st.get("row", [])
	var beam: Variant = null if ob.guide_off() else ob.waypoint_target()
	var price: Dictionary = ob.step_price(def)
	var afford: bool = price.is_empty() or GameState.can_afford_all(price)
	var v: float = ob.value_of(def)
	var tgt: float = ob.target_of(def)
	out["to"] = to
	out["row"] = row.map(func(x: Variant) -> String: return str(x))
	out["beam"] = beam is Vector3
	out["beam_d"] = snappedf(p.global_position.distance_to(beam), 0.1) if beam is Vector3 else -1.0
	out["hex"] = ob.target_hex
	out["sit"] = ob.situation.left(100)
	out["sit_to"] = ob.situation_to
	out["prompt"] = str(p.prompt)
	out["price"] = _price_str(price)
	out["afford"] = afford
	out["wallet"] = _wallets()
	out["value"] = snappedf(v, 0.01)
	out["target"] = snappedf(tgt, 0.01)
	out["carried"] = p.carried.size()
	out["chest"] = snappedf(p.compartment.fill / maxf(p.capacity(), 0.001), 0.01) if p.compartment else 0.0
	out["lift"] = Pace.lift_class()
	out["robots"] = int(GameState.stats.get("robots_built", 0))
	out["planet"] = PlanetSteps.planet()
	if v >= tgt and tgt > 0.0 and not def.has("_home_route") and not def.has("_ending"):
		out["ok"] = false
		out["why"] = "stale: value %.2f >= target %.2f while the card stays up" % [v, tgt]
		out["stale"] = true
		return out
	# The situation line overrides the beam (sell a bale, empty the chest, too heavy...).
	var sit_to: String = ob.situation_to if ob.situation != "" else ""
	match sit_to:
		"depot":
			if p.carried.is_empty():
				return _bad(out, "situation says scale, nothing carried")
			return out
		"bin":
			if p.compartment == null or p.compartment.fill <= 0.0:
				return _bad(out, "situation says bin, chest empty")
			return out
	match to:
		"bench", "place":
			if def.has("_assembly") or def.has("_research_active"):
				return out
			if to == "place" and row.is_empty():
				if not (beam is Vector3) and not ob.guide_off():
					return _bad(out, "place target with no beam position")
				return out
			if not afford:
				return _bad(out, "%s shown for a purchase that cannot be paid (%s)" % [to, str(out.price)])
			if to == "bench" and not (beam is Vector3) and not ob.guide_off():
				return _bad(out, "bench shown with no beam position")
			return out
		"depot":
			if p.carried.is_empty():
				return _bad(out, "scale shown, nothing carried")
			return out
		"bin":
			if p.compartment == null or p.compartment.fill <= 0.0:
				return _bad(out, "bin shown, chest empty")
			return out
		"hex":
			var h: int = _liftable_near(ob, w, 6)
			out["liftable"] = h
			if h < 0:
				var far: int = _liftable_near(ob, w, 14)
				out["liftable_far"] = far
				if far < 0 and not (beam is Vector3):
					out["dirty_near"] = _dirty_near(w, 6)
					return _bad(out, "clean shown, no finishable hex within 14 rings and no beam (dirty within 6: %d)" % out.dirty_near)
				if not (beam is Vector3) and target_hex_missing(ob):
					return _bad(out, "clean shown, no outline and no beam (finishable hex %d is 7-14 rings out)" % far)
			for c: String in price.keys():
				if not GameState.can_afford_all({c: price[c]}) and not _cleaning_supplies(c):
					return _bad(out, "earn shown but %s does not come from cleaning" % c)
			return out
		"":
			if def.has("_assembly") or def.has("_research_active") or def.has("_await_yard") or def.has("_ending") \
					or str(def.get("key", "")) in WAIT_KEYS or def.has("wait_flag") or def.has("_home_route"):
				return out
			if beam is Vector3:
				return out
			return _bad(out, "no target and no beam for card type %s key %s" % [out.type, out.key])
	return out


static func target_hex_missing(ob: Objectives) -> bool:
	return ob.target_hex < 0


static func _bad(out: Dictionary, why: String) -> Dictionary:
	out["ok"] = false
	out["why"] = why
	return out


## The same judgement with every wallet at zero (the cheapest "available resource" counterfactual):
## does the card fall back to an earning action that can advance? Restores the wallets exactly.
static func judge_broke(w: Node) -> Dictionary:
	var saved := {}
	for k: String in GameState.currencies.keys():
		saved[k] = GameState.currencies[k]
		GameState.currencies[k] = BigNum.from_float(0.0)
	var r: Dictionary = judge(w)
	for k: String in saved.keys():
		GameState.currencies[k] = saved[k]
	r["broke"] = true
	return r
