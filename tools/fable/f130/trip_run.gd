extends Node
## [F130] Repeated short trips from Verdance to the next planet and back, on the loaded game.
##
## Every trip is the game's own Homeward.travel_to_planet (out) and CradleMode.switch_world
## (home). For each trip the runner keeps:
##   D  the save file Verdance was left with (written by the game on the way out)
##   L  the game state straight after the game loaded that file again on the way home
##   U  a save gathered once the home scene is up again and has run for a moment
## and the same pair for the other planet. D against L shows what a round trip through the file
## changes; D against U shows what coming back to a live scene changes; the series over the trips
## shows anything that creeps. docs/fable/F130.md.
##
## Fixture, declared: 6,000 cubes, one level of every upgrade the game will sell, two robots at the
## home yard, a painted clean zone of 7 cells, and one flight to the third base and back.

const Diff := preload("res://systems/fable/f130/snapshot_diff.gd")

var done: bool = false
var fails: PackedStringArray = []
var out: Dictionary = {}
var w: Node
var sites: OrbitSites
var crew: SphereCrew
var _args: Dictionary = {}
var _budget: Script = load("res://systems/build_budget.gd")


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f130-"):
			_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	if not ok:
		fails.append(what)
		print("[f130] FAIL %s" % what)
	return ok


func _handles() -> bool:
	w = get_tree().current_scene
	sites = OrbitSites.of(w)
	var so := w.get("orbit") as SliceOrbit
	if sites == null or sites.sm == null or so == null or so.crews == null or so.crews.crew == null:
		return false
	crew = so.crews.crew
	return true


## Waits until the scene that replaces `old_id` is up and its loader is gone, plus `settle` frames.
func _world_up(old_id: int, settle: int = 90) -> void:
	var quiet := 0
	var guard := 0
	while quiet < settle and guard < 200000:
		await get_tree().process_frame
		guard += 1
		var sc: Node = get_tree().current_scene
		if sc == null or sc.get_instance_id() == old_id or _budget.get("current") != null or Loader.active:
			quiet = 0
		else:
			quiet += 1


## The numbers a player would notice, from a save dictionary.
func _digest(d: Dictionary) -> Dictionary:
	var orbit: Dictionary = d.get("orbit", {})
	var cr: Dictionary = orbit.get("robots", {})
	var robots: Array = []
	var hopper := 0.0
	for r: Dictionary in cr.get("robots", []):
		robots.append("%s/%s/%d/%s/%d" % [str(r.get("name")), str(r.get("type")), int(r.get("tier", 0)), str(r.get("role")), int(r.get("hub", -1))])
		hopper += float(r.get("hopper", 0.0))
		for c: Variant in r.get("carry", []):
			hopper += float(c) if (c is float or c is int) else 0.0
	robots.sort()
	var zones: Dictionary = {}
	for role: String in cr.get("zones", {}):
		var cells: Array = (cr["zones"][role] as Array).duplicate()
		cells.sort()
		zones[role] = cells
	var bale_value := 0.0
	for b: Dictionary in cr.get("bales", []):
		bale_value += float(b.get("value", 0.0))
	var ups: Dictionary = d.get("upgrades", {})
	var up_sum := 0
	for k: String in ups:
		up_sum += int(ups[k])
	var flown: Array = (orbit.get("hubs_flown", []) as Array).duplicate()
	var st: Dictionary = d.get("stats", {})
	var cur: Dictionary = d.get("currencies", {})
	var money: Dictionary = {}
	for k: String in cur:
		money[k] = BigNum.from_serialized(cur[k]).to_float()
	var ss: Dictionary = orbit.get("site_state", {})
	var growth := 0.0
	for g: Variant in ss.get("growth", []):
		growth += float(g)
	var marks: Dictionary = {}
	for k: String in ["field", "cells", "hex_levels", "hubs", "planet", "sites", "hexes_paid"]:
		marks[k] = JSON.stringify(orbit.get(k, null)).md5_text().left(10)
	return {"base_built": ss.get("built", []), "base_levels": ss.get("levels", []), "base_growth_m": growth, "marks": marks,
		"world_mark": JSON.stringify(d.get("world", null)).md5_text().left(10), "planet_state_mark": JSON.stringify(d.get("planet_state", null)).md5_text().left(10),
		"money": money, "upgrade_levels": up_sum, "upgrade_kinds": ups.size(), "robots": robots, "robot_load": hopper,
		"zones": zones, "zone_n": cr.get("zone_n", {}), "bales": (cr.get("bales", []) as Array).size(), "bale_value": bale_value, "cashed": float(cr.get("cashed", 0.0)),
		"hubs_flown": flown, "rocket_site": int(orbit.get("rocket_site", -1)), "hubs_seen": float(st.get("hubs_seen", 0.0)),
		"planet_flights": float(st.get("planet_flights", 0.0)), "remote_cubes": float(st.get("remote_cubes", 0.0)),
		"flags": (d.get("flags", {}) as Dictionary).size(), "stats": st.size(), "parts": d.get("parts", {}),
		"objective_step": int((d.get("flags", {}) as Dictionary).get("objective_step", -1)),
		"landing_claim_id": int((d.get("flags", {}) as Dictionary).get("landing_claim_id", 0))}


func _json(v: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(v))


func _gather() -> Dictionary:
	get_tree().call_group("persist", "persist_save")
	return _json(GameState.to_dict())


func _show(d: Array, cap: int = 40) -> Array:
	var rows: Array = []
	for e: Array in d.slice(0, cap):
		rows.append("%s: %s -> %s" % [str(e[0]), str(e[1]).left(60), str(e[2]).left(60)])
	return rows


func _record(i: int) -> Dictionary:
	var rec: Dictionary = (CradleMode.worlds()[i] as Dictionary).duplicate(true)
	rec.erase("stats")
	return rec


func _run() -> void:
	if not _handles():
		_check(false, "the loaded scene has sites and a crew")
		_end()
		return
	var stays: Array = []
	for s: String in str(_args.get("--f130-stays", "15,15,15,135")).split(","):
		stays.append(float(s))
	var home_s: float = float(_args.get("--f130-home", "10"))
	var planet: String = sites.sm.planet_id

	# --- Fixture ---
	GameState.add_currency("cubes", BigNum.from_float(6000.0))
	var bought: Dictionary = {}
	for id: String in Economy.upgrade_defs:
		if Economy.buy_upgrade(id, 1) > 0:
			bought[id] = GameState.level_of(id)
	out["bought"] = bought
	var ring: PackedInt32Array = crew.grid.cells_around(crew.hub_cell, 2)
	crew.spawn("scoopie", 0, ring[1])
	crew.spawn("haulbug", 0, ring[2])
	var far_ring: PackedInt32Array = crew.grid.cells_around(crew.hub_cell, 3)
	var painted: Array = []
	for j: int in range(far_ring.size() - 1, -1, -1):
		if painted.size() >= 7:
			break
		if crew.cells != null and crew.cells.is_dirty(far_ring[j]):
			crew.set_zone_cell("clean", far_ring[j], true)
			painted.append(far_ring[j])
	out["painted"] = painted
	var home := -1
	var far := -1
	var lvl_before: Array = Array(sites.sm.levels)
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_home(planet, int(e["site"])):
			home = int(e["site"])
		if int(e.get("order", -1)) == 3:
			far = int(e["site"])
	var flew_out: bool = await sites.hop_to(far)
	await get_tree().create_timer(1.0).timeout
	var flew_back: bool = await sites.hop_to(home)
	_check(flew_out and flew_back, "the fixture's flight to base %d and back to %d (%s, %s)" % [far, home, flew_out, flew_back])
	sites.sm.set_level(home, 2)
	out["levels"] = {"before": lvl_before, "after": Array(sites.sm.levels)}
	# The launch gate (planet %, the Mk V drive, restored bases) is F126's ground. Here the next
	# planet's record is made first, which is the state after a paid launch that was cut short.
	if Homeward.world_of(1) < 0:
		Homeward.make_planet_world(1)
		CradleMode.save_profile()
	await get_tree().create_timer(3.0).timeout
	var start: Dictionary = _gather()
	out["start"] = _digest(start)
	_check(bought.size() > 0, "the fixture bought upgrades")
	_check((out["start"]["robots"] as Array).size() == 2, "the fixture's two robots are in the save")

	# --- Trips ---
	var home_world: int = CradleMode.current_index()
	var trips: Array = []
	var away_first: Dictionary = {}
	for t: int in stays.size():
		var trip: Dictionary = {"n": t + 1, "stay_s": stays[t]}
		var home_path: String = SaveManager.slot_path()
		var before_live: Dictionary = _gather()
		var old_id: int = get_tree().current_scene.get_instance_id()
		var went: bool = Homeward.travel_to_planet(1, get_tree())
		if not _check(went, "trip %d left Verdance" % (t + 1)):
			break
		SaveManager.finish_write()
		var d_home: Dictionary = SaveManager.read_dict(home_path)
		trip["left_file_vs_live"] = _show(Diff.diff(before_live, d_home))
		trip["home_left"] = _digest(d_home)
		await _world_up(old_id)
		_check(Homeward.current_planet() == 1, "trip %d is on the next planet (planet %d)" % [t + 1, Homeward.current_planet()])
		var away_up: Dictionary = _gather()
		trip["away_arrived"] = _digest(away_up)
		if t == 0:
			away_first = away_up
		await get_tree().create_timer(stays[t]).timeout
		trip["home_record_before_return"] = _record(home_world)
		var away_path: String = SaveManager.slot_path()
		old_id = get_tree().current_scene.get_instance_id()
		var back: bool = CradleMode.switch_world(home_world, get_tree())
		if not _check(back, "trip %d returned to Verdance" % (t + 1)):
			break
		# L: the state the game holds straight after loading the file it left.
		var loaded: Dictionary = _json(GameState.to_dict())
		var dl: Array = Diff.diff(d_home, loaded)
		trip["file_vs_loaded"] = _show(dl)
		trip["file_vs_loaded_n"] = dl.size()
		SaveManager.finish_write()
		trip["away_left"] = _digest(SaveManager.read_dict(away_path))
		await _world_up(old_id)
		_check(Homeward.current_planet() == 0 and _handles(), "trip %d is back on Verdance with its crew" % (t + 1))
		var up: Dictionary = _gather()
		var du: Array = Diff.diff(d_home, up, 1e-6)
		trip["file_vs_up_n"] = du.size()
		trip["file_vs_up_areas"] = Diff.by_area(du)
		trip["file_vs_up"] = _show(du, 120)
		trip["home_up"] = _digest(up)
		trip["home_record_after_return"] = _record(home_world)
		trip["away_record"] = _record(CradleMode.worlds().size() - 1)
		# What must not move across a trip.
		var a: Dictionary = trip["home_left"]
		var b: Dictionary = trip["home_up"]
		_check(a["upgrade_levels"] == b["upgrade_levels"] and a["upgrade_kinds"] == b["upgrade_kinds"], "trip %d kept every upgrade level (%s -> %s)" % [t + 1, a["upgrade_levels"], b["upgrade_levels"]])
		_check(a["robots"] == b["robots"], "trip %d kept the robots, their roles and bases (%s -> %s)" % [t + 1, a["robots"], b["robots"]])
		_check(a["hubs_flown"] == b["hubs_flown"] and a["hubs_seen"] == b["hubs_seen"] and a["rocket_site"] == b["rocket_site"], "trip %d kept the bases seen and the rocket's place" % (t + 1))
		_check(a["base_built"] == b["base_built"] and a["base_levels"] == b["base_levels"], "trip %d kept every base's built state and level (%s -> %s)" % [t + 1, str(a["base_levels"]), str(b["base_levels"])])
		_check(float(b["base_growth_m"]) + 1e-6 >= float(a["base_growth_m"]), "trip %d did not shrink a base's regrowth (%.3f -> %.3f)" % [t + 1, a["base_growth_m"], b["base_growth_m"]])
		_check(a["zone_n"] == b["zone_n"], "trip %d kept the zone crew sizes" % (t + 1))
		for role: String in a["zones"]:
			for c: Variant in (b["zones"] as Dictionary).get(role, []):
				_check((a["zones"][role] as Array).has(c), "trip %d: zone cell %s was not painted before" % [t + 1, str(c)])
		_check(float(b["money"].get("cubes", 0.0)) + 1e-6 >= float(a["money"].get("cubes", 0.0)), "trip %d lost no cubes (%.3f -> %.3f)" % [t + 1, a["money"].get("cubes", 0.0), b["money"].get("cubes", 0.0)])
		_check(a["objective_step"] <= b["objective_step"], "trip %d did not move the story back" % (t + 1))
		trips.append(trip)
		print("[f130] trip %d: file vs loaded %d leaves, file vs live scene %d leaves %s" % [t + 1, dl.size(), du.size(), str(trip["file_vs_up_areas"])])
		await get_tree().create_timer(home_s).timeout
	out["trips"] = trips

	# --- Series over the trips ---
	var series: Dictionary = {}
	for key: String in ["base_growth_m", "upgrade_levels", "robot_load", "bales", "bale_value", "cashed", "hubs_seen", "planet_flights", "remote_cubes", "flags", "stats", "landing_claim_id"]:
		var home_vals: Array = []
		var away_vals: Array = []
		for trip: Dictionary in trips:
			home_vals.append(trip["home_up"][key])
			away_vals.append(trip["away_arrived"][key])
		series[key] = {"home": home_vals, "home_trend": Diff.trend(home_vals), "away": away_vals, "away_trend": Diff.trend(away_vals)}
	var cubes_home: Array = []
	var cubes_away: Array = []
	for trip: Dictionary in trips:
		cubes_home.append(trip["home_up"]["money"].get("cubes", 0.0))
		cubes_away.append(trip["away_arrived"]["money"].get("cubes", 0.0))
	series["cubes"] = {"home": cubes_home, "home_trend": Diff.trend(cubes_home), "away": cubes_away, "away_trend": Diff.trend(cubes_away)}
	out["series"] = series
	_check(series["cubes"]["away_trend"] == "steady", "the other planet's wallet does not move with each arrival (%s)" % str(cubes_away))
	_check(series["upgrade_levels"]["away_trend"] == "steady", "the other planet's upgrades do not move with each arrival (%s)" % str(series["upgrade_levels"]["away"]))
	if not away_first.is_empty() and Homeward.current_planet() == 0:
		out["end"] = _digest(_gather())
	_end()


func _end() -> void:
	out["fails"] = fails
	print("[f130] %d failed checks" % fails.size())
	if _args.has("--f130-out"):
		var fa := FileAccess.open(str(_args["--f130-out"]), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(out, "\t"))
	SaveManager.finish_write()
	done = true
