extends Node
## O073 driver (see probe.gd). A "literal novice": reads only the goal card (title, why, the
## situation line, price chips, the beam) and never opens a menu the card does not name.
## For each step of the planet's real card chain (Objectives.chain on the real arrival state;
## planets after Verdance reached with Homeward.travel_to_planet, the rocket's own call), the
## state just before the step is the minimal witness of the earlier steps (as tests/test_opus_003.gd
## on opus/O003-6762a034 writes it), no currency added. The live Objectives then shows the card,
## and the step's verb is judged with production predicates. A step is a MISSING PREREQUISITE
## when its verb is blocked (locked, unaffordable, or no finishable hex for Lumi's lift) and nothing
## the novice can see (title, why, situation line, price chips with a way to earn, beam) names a
## way past the block. Prints one [o073] row per step and the first missing prerequisite.

const TAG := "[o073]"
var _w: Node
var _ob: Objectives
var _rows: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.split("=", true, 1)[1]
	return d


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _world(prev: Node) -> bool:
	for k: int in 1200:
		var s := get_tree().current_scene
		if s != null and s != prev and is_instance_valid(s) and s.get("orbit") is SliceOrbit and s.get("objectives") != null and not bool(s.get("building")):
			_w = s
			WalkHome._bind(_w.get("orbit") as SliceOrbit)
			await WalkHome._wait_world()
			return true
		await _secs(0.5)
	return false


func _run() -> void:
	var k := int(_arg("o073-planet", "0"))
	if not await _world(null):
		print("%s FAIL no world" % TAG)
		get_tree().quit(2)
		return
	# --o073-gear=id:lvl,...: Lumi's travelling gear bought on Verdance before the flight (a card-only
	# player has bought exactly the card's upgrades there: compartment_size 1 and baler 1).
	for g: String in _arg("o073-gear", "").split(",", false):
		var kv := g.split(":")
		GameState.upgrades[kv[0]] = int(kv[1])
	if k > 0:
		await _secs(2.0)
		var old := _w
		DevHooks.args["soak-planet"] = true  # the campaign gate is O001/O004's subject: lifted for this one call
		var flew := Homeward.travel_to_planet(k, get_tree())
		DevHooks.args.erase("soak-planet")
		if not flew or not await _world(old):
			print("%s FAIL could not reach planet %d" % [TAG, k])
			get_tree().quit(2)
			return
	await _secs(4.0)
	_ob = _w.get("objectives") as Objectives
	if _arg("o073-diag", "") != "":
		await _diag(float(_arg("o073-diag", "60")))
		get_tree().quit(0)
		return
	# The card shows once the opening checklist and the brief are done (a player who read nothing
	# still gets them: they run by themselves).
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
	_ob.revealed = true
	var planet := PlanetSteps.planet()
	var wallet := "cubes=%s parts=%s local=%s" % [str(GameState.get_currency("cubes").to_float()), str(GameState.get_currency("parts").to_float()), Currencies.local_unit()]
	print("%s planet %d %s, %d card steps, arrival wallet %s" % [TAG, k, planet, _ob.chain.size(), wallet])
	var first := ""
	var missing := 0
	for i: int in _ob.chain.size():
		var d: Dictionary = _ob.chain[i]
		_ob.step = i
		GameState.flags["objective_step"] = i
		_ob._hold = 0.0
		_ob._t = 0.0
		await _secs(0.8)
		if _ob.step != i:
			# The card folded it (already met by the witness): note and put the witness on.
			print("%s %02d %-16s folded by the card (met on arrival of the step)" % [TAG, i, str(d.get("id", ""))])
			_apply(d)
			continue
		var cur: Dictionary = _ob.current()
		var tx: Array[String] = Objectives.texts(cur)
		var sit: String = _ob.situation
		var price: Dictionary = _ob.step_price(cur)
		var afford: bool = price.is_empty() or GameState.can_afford_all(price)
		var beam: Variant = _ob.waypoint_target()
		var block := _verb(cur, planet)
		if block == "" and not afford:
			block = "unaffordable %s" % str(price)
		var hexy: bool = str(_ob.step_target(cur).get("to", "")) == "hex" or bool(cur.get("hex", false))
		if block == "" and hexy and _ob.target_hex < 0 and not (beam is Vector3):
			block = "no finishable hex for lift %d" % GameState.level_of("lift_strength")
		var seen := "%s / %s / %s" % [tx[0], tx[1], sit]
		var named := _names_way(block, seen, price, beam)
		var verdict := "ok" if block == "" else ("named" if named else "MISSING")
		if verdict == "MISSING":
			missing += 1
			if first == "":
				first = "%s (%s): %s; card shows '%s'" % [str(cur.get("id", "")), str(d.get("id", "")), block, seen]
		print("%s %02d %-16s card=%-16s %-7s block='%s' | title='%s' why='%s' sit='%s' price=%s afford=%s hex=%d beam=%s" % [
			TAG, i, str(d.get("id", "")), str(cur.get("id", "")), verdict, block, tx[0], tx[1].left(90), sit.left(90), str(price), str(afford), _ob.target_hex, "yes" if beam is Vector3 else "no"])
		_apply(d)
	print("%s planet %s: %d missing; first missing prerequisite: %s" % [TAG, planet, missing, first if first != "" else "none"])
	get_tree().quit(0)


## Does what the novice sees give a way past `block`? A price shown with an earning line, or a line
## naming the blocker's own object (bench, Bay, tower, lift, research, robot, base, rocket).
func _names_way(block: String, seen: String, price: Dictionary, beam: Variant) -> bool:
	if block == "":
		return true
	var low := seen.to_lower()
	if block.begins_with("unaffordable"):
		# Chips alone say "you need N". A novice who reads only the card needs where N comes from.
		for w: String in ["scoop", "clean", "sell", "bale", "incinerat", "earn", "collect", "pick up", "salvage", "crew", "robot"]:
			if w in low:
				return true
		return false
	var keys := {"no Bot Bay": ["bay", "bot bay"], "needs base level": ["base level", "level"], "needs research": ["research"],
		"robot locked": ["research", "plans"], "Juno": ["juno", "radio"], "no rocket": ["rocket"], "above the offer": ["rocket"],
		"needs flag": [], "no finishable hex": ["lift", "heavy", "workbench", "crew", "robot"], "needs ": ["workbench", "bench"],
		"build the signal": ["tower"], "tower": ["tower"]}
	for k: String in keys:
		if k in block:
			for w: String in keys[k]:
				if w in low:
					return true
	return false


## Earlier steps' targets written where production reads them (from O003's minimal witness).
func _apply(d: Dictionary) -> void:
	var t: Variant = d.get("target", 1)
	match str(d.get("type", "")):
		"stat":
			var key := str(d.get("key", ""))
			GameState.stats[key] = maxf(float(GameState.stats.get(key, 0.0)), float(t))
			if key == "rocket_tier":
				GameState.flags["rocket_tier"] = maxi(int(GameState.flags.get("rocket_tier", 1)), int(t))
		"upgrade":
			GameState.upgrades[str(d.key)] = maxi(GameState.level_of(str(d.key)), int(t))
		"bench":
			GameState.flags["bench_tier"] = maxi(BenchTiers.tier(), int(t))
		"tower":
			GameState.flags["signal_tower"] = maxi(int(GameState.flags.get("signal_tower", 0)), int(t))
		"hub_level":
			GameState.world["hub_level"] = maxi(int(GameState.world.get("hub_level", 1)), int(t))
		"robot":
			GameState.stats["robots_built"] = maxf(float(GameState.stats.get("robots_built", 0.0)), float(t))
			YardBuilds.mark_built("bot_bay")
			if str(d.get("key")) != "any":
				GameState.stats["built_" + str(d.key)] = float(t)
		"flag":
			GameState.flags[str(d.key)] = true
		"build":
			YardBuilds.mark_built(str(d.key))
		_:
			var key := str(d.get("key", ""))
			if key != "":
				GameState.stats[key] = maxf(float(GameState.stats.get(key, 0.0)), float(t) if t is float or t is int else 1.0)


## "" when the verb has an open interaction, else why not (O003's production predicates).
func _verb(d: Dictionary, p: String) -> String:
	var key := str(d.get("key", ""))
	match str(d.get("type", "")):
		"upgrade":
			var u: Dictionary = Economy.upgrade_defs.get(key, {})
			if u.is_empty():
				return ""
			for r: String in u.get("requires", {}):
				if GameState.level_of(r) < int(u.requires[r]):
					return "needs %s %d" % [r, int(u.requires[r])]
			if int(u.get("min_base_level", 1)) > int(GameState.world.get("hub_level", 1)):
				return "needs base level %d" % int(u.min_base_level)
			if str(u.get("requires_research", "")) != "" and not Research.has(str(u.requires_research)):
				return "needs research " + str(u.requires_research)
		"bench":
			return BenchTiers.block_reason(null) if BenchTiers.tier() < int(d.get("target", 2)) else ""
		"robot":
			if key != "any":
				if not Research.robot_unlocked(key) and not (d.has("wait_flag") and Research.is_story(Research.robot_requirement(key))):
					return "robot locked: " + Research.robot_requirement(key)
				if not PlanetRobots.allowed_here(key, 0, p):
					return key + " not allowed on " + p
			if not BotBay.built():
				var bay := BenchTiers.block_reason(null)
				return "no Bot Bay" + ("" if bay == "" else " (%s)" % bay)
		"build":
			var b: Dictionary = YardBuilds.def(key)
			var rf := str(b.get("requires_flag", ""))
			if rf != "" and not GameState.flags.get(rf, false):
				return "build %s needs flag %s" % [key, rf]
		"flag":
			if key == "glim_repaired" and not GameState.flags.get("glim_ready", false):
				return "Juno not found yet"
		"stat":
			if key == "rocket_tier":
				if not RocketTiers.can_refit():
					return "no rocket to refit"
				if int(d.get("target", 1)) > RocketsPanel.offer_limit():
					return "Mk %d above the offer limit" % int(d.target)
				var nd := RocketTiers.next_def()
				if str(nd.get("requires_research", "")) != "" and not Research.has(str(nd.requires_research)):
					return "needs research " + str(nd.requires_research)
			if key == "research_done" and int(d.get("needs_bench", 0)) > BenchTiers.tier():
				return BenchTiers.block_reason(null)
	return ""


## --o073-diag=S: on arrival, every 10 s for S s: the card, its outline and beam, and what the
## dirty hexes near Lumi hold (laid or not, clearable at Lumi's lift class and above).
func _diag(span: float) -> void:
	GameState.flags["onboard_brief"] = true
	_ob.revealed = true
	var f: HexField = _w.get("field") as HexField
	var p: Patch = _w.get("patch") as Patch
	var fl: Variant = _w.get("fleet")
	var t := 0.0
	var played0 := float(GameState.stats.get("time_played", 0.0))
	while t <= span:
		print("%s diag game time %.0f s since arrival; survey=%s funding=%s unlaid_in_6_rings=%d none_near=%s to=%s field_bench=%s bench_pos=%s away_rocket=%s hold=%.1f carried=%d full=%s" % [TAG, float(GameState.stats.get("time_played", 0.0)) - played0, str(_ob._survey), str(_ob._funding), _unlaid6(f, p),
			str(_ob._none_near), str(_ob.step_target(_ob.current()).get("to", "")), str(_ob.field_bench() is Vector3), str(_ob._bench_pos() is Vector3), str(_ob.away_rocket() is Vector3), _ob._hold, p.carried.size(), str(p.compartment.is_full() if p.compartment and p.compartment.has_method("is_full") else "?")])
		var near: PackedInt32Array = f.pieces_within(p.global_position, 120.0)
		var hexes: Dictionary = {}
		for pid: int in near:
			if f.piece_alive[pid] == 1:
				hexes[f.piece_hex[pid]] = true
		var dirty := 0
		var unlaid := 0
		var ok := [0, 0, 0]
		var sizes := [0, 0, 0]
		for pid: int in near:
			if f.piece_alive[pid] == 1:
				sizes[clampi(Pace.piece_size(f, pid), 0, 2)] += 1
		var mz: Variant = f.get("materialized")
		for h: int in hexes:
			if f.is_clean(h) or f.hex_hub[h] != 0 or f.is_water(h):
				continue
			dirty += 1
			if mz is PackedByteArray and h < (mz as PackedByteArray).size() and (mz as PackedByteArray)[h] == 0:
				unlaid += 1
			for lc: int in 3:
				if Pace.hex_clearable(f, h, lc):
					ok[lc] += 1
		var beam: Variant = _ob.waypoint_target()
		print("%s diag +%3.0fs card=%s hex=%d beam=%s sit='%s' lift_class=%d lift_lvl=%d | within 120 m: %d dirty hexes (%d not laid), clearable at small/medium/large %s; live pieces by size small/medium/large %s; robots %s; hexes cleaned %s" % [
			TAG, t, str(_ob.current().get("id", "")), _ob.target_hex, ("%.0f m" % p.global_position.distance_to(beam)) if beam is Vector3 else "no", _ob.situation.left(80), Pace.lift_class(), GameState.level_of("lift_strength"),
			dirty, unlaid, str(ok), str(sizes), str(fl.call("robot_total")) if fl != null and (fl as Object).has_method("robot_total") else "?", str(GameState.stats.get("hexes_cleaned", 0))])
		var step := float(_arg("o073-every", "10"))
		await _secs(step)
		t += step


func _unlaid6(f: HexField, p: Patch) -> int:
	var mz: Variant = f.get("materialized")
	var n := 0
	for hid: int in f.hexes_near(p.global_position, 6):
		if mz is PackedByteArray and (mz as PackedByteArray)[hid] == 0 and not f.is_clean(hid) and f.hex_hub[hid] == 0 and not f.is_water(hid):
			n += 1
	return n
