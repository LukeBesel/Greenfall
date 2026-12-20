extends Node
## O066 probe driver, added after boot (see roundtrip_probe.gd).
## Route: wherever the save is -> Rime (settle, ledger A, leave at once) -> Anvil (stay S s,
## research list) -> Rime (ledger B at the first ready frame, then again after 5 s).

const RIME := 3
const ANVIL := 4
var _route: Array[int] = [RIME, ANVIL, RIME]
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _stay := 12.0
var _a: Dictionary = {}
var _rime_away_at_leave_anvil := -1.0
var _fails: Array[String] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o066-stay="):
			_stay = float(a.trim_prefix("--o066-stay="))


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _ready_world(w: Node) -> bool:
	return w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying \
		and not bool(get_tree().root.get_node("SaveManager").call("in_flight"))


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if _ready_world(w) and _t > 1.0 and Homeward.current_planet() != _planet:
				_planet = Homeward.current_planet()
				_t = 0.0
				_phase = "settle"
				if _planet == RIME and _leg == 3:
					var b := _ledger(w)
					print("[o066] RIME B0 (first ready frame after return; the crew restores a few frames later): %s" % JSON.stringify(b))
			elif _t > 600.0:
				_fail("timed out waiting for a world")
				get_tree().quit(1)
		"settle":
			var wait := 12.0
			if _planet == ANVIL:
				wait = _stay
			if _planet == RIME and _leg == 3:
				wait = 5.0
			if _t < wait:
				return
			if _planet == ANVIL:
				_research(w)
				var wi := Homeward.world_of(RIME)
				_rime_away_at_leave_anvil = float(CradleMode.worlds()[wi].get("away_s", 0.0)) if wi >= 0 else -1.0
				print("[o066] Rime away_s in the profile as Lumi leaves Anvil: %.1f s (min_away_s %.0f)" % [_rime_away_at_leave_anvil, RemoteProgress.min_away_s()])
			if _planet == RIME and _leg == 3:
				var b5 := _ledger(w)
				print("[o066] RIME B5 (5 s after return): %s" % JSON.stringify(b5))
				_compare(_a, b5, "B5")
				var wr: Dictionary = CradleMode.current_world()
				print("[o066] Rime record after landing: away_s %s, landing_claim %s, claim id flag %s" % [str(wr.get("away_s", "erased")), str(wr.get("landing_claim", "none")), str(GameState.flags.get("landing_claim_id", 0))])
				print("[o066] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
				get_tree().quit(0 if _fails.is_empty() else 1)
				return
			if _leg >= _route.size():
				get_tree().quit(0)
				return
			var to := _route[_leg]
			if to == _planet:  # already there: count the leg as flown
				_leg += 1
				to = _route[_leg]
			if _planet == RIME and to == ANVIL:
				_a = _ledger(w)
				print("[o066] RIME A (just before leaving): %s" % JSON.stringify(_a))
			var why := SystemMap.launch_blocker(w, to)
			if why != "":
				_fail("%s -> %s blocked: %s" % [Homeward.planet_name(_planet), Homeward.planet_name(to), why])
				get_tree().quit(1)
				return
			_leg += 1
			print("[o066] launch %s -> %s at %.1f s after touchdown (play time %.1f)" % [Homeward.planet_name(_planet), Homeward.planet_name(to), _t, float(GameState.stats.get("time_played", 0.0))])
			HomewardDirector.launch_planet(w, to)
			_phase = "landing"
			_t = 0.0


func _ledger(w: Node) -> Dictionary:
	var fl: Variant = w.get("fleet")
	var units: Array = []
	var per_hub: Dictionary = {}
	if fl is SphereFleet and (fl as SphereFleet).crew:
		for u: Dictionary in (fl as SphereFleet).crew.robots():
			units.append("%s/%s/t%d/h%d/%s" % [u["name"], u["type"], int(u["tier"]), int(u["hub"]), u["role"]])
			per_hub[str(u["hub"])] = int(per_hub.get(str(u["hub"]), 0)) + 1
	units.sort()
	var r: Dictionary = Research.state()
	return {
		"planet": Homeward.planet_def(Homeward.current_planet())["id"],
		"ice": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"robots": units.size(), "units": units, "per_hub": per_hub,
		"hexes_cleaned": float(GameState.stats.get("hexes_cleaned", 0.0)),
		"junk_scooped": float(GameState.stats.get("junk_scooped", 0.0)),
		"time_played": float(GameState.stats.get("time_played", 0.0)),
		"hud_pct": Homeward.stored_pct(RIME), "woken": HubPlan.woken_count("rime"),
		"research_done": (r.get("done", []) as Array).size(), "research_active": r.get("active", {}),
		"bay_orders": GameState.flags.get("bay_orders_rime", {}),
		"remote_cubes": float(GameState.stats.get("remote_cubes", 0.0)),
	}


func _compare(a: Dictionary, b: Dictionary, tag: String) -> void:
	if a.is_empty():
		_fail("no ledger A")
		return
	if a["units"] != b["units"]:
		_fail("%s crew changed: before %s after %s" % [tag, str(a["units"]), str(b["units"])])
	for k: String in ["ice", "parts", "remote_cubes", "hexes_cleaned", "junk_scooped", "time_played", "hud_pct", "woken", "research_done"]:
		print("[o066] %s delta %s: %s -> %s (%+.3f)" % [tag, k, str(a[k]), str(b[k]), float(b[k]) - float(a[k])])
	if float(b["parts"]) < float(a["parts"]) - 0.001:
		_fail("%s Parts fell %.1f -> %.1f" % [tag, a["parts"], b["parts"]])
	if float(b["ice"]) < float(a["ice"]) - 0.001:
		_fail("%s Ice fell %.1f -> %.1f" % [tag, a["ice"], b["ice"]])
	if int(b["woken"]) != int(a["woken"]) or int(b["research_done"]) < int(a["research_done"]):
		_fail("%s bases or research went back" % tag)
	if str(a["research_active"]) != str(b["research_active"]):
		print("[o066] %s research active changed: %s -> %s" % [tag, str(a["research_active"]), str(b["research_active"])])


func _research(w: Node) -> void:
	var money := GameState.get_currency("cubes").to_float()
	var lines: PackedStringArray = []
	var open: Array = []
	for id: String in Research.shown_ids():
		var st := Research.status(id)
		if st == "researched":
			continue
		var why := Research.reason(id)
		lines.append("%s t%d %s cost %.0f %ds: %s" % [id, int(Research.def(id).get("tier", 0)), st, Research.cost(id).to_float(), int(Research.duration(id)), why if why != "" else "OK"])
		if why == "":
			open.append([Research.cost(id).to_float(), id])
	open.sort()
	print("[o066] ANVIL research (Ingots %.0f, Parts %.0f, hub level %d, done %d of %d shown): %s" % [money, GameState.get_currency("parts").to_float(), int(GameState.world.get("hub_level", 1)),
		Research.shown_done(), Research.shown_ids().size(), " | ".join(lines)])
	print("[o066] ANVIL first research affordable now: %s" % (str(open[0]) if not open.is_empty() else "none"))
	print("[o066] ANVIL arrival receipt: %s, kit robots pending %s" % [str(GameState.flags.get("arrival_crew_levels", "none")), str(GameState.flags.get("late_start_robots", []))])


func _fail(s: String) -> void:
	_fails.append(s)
	print("[o066] FAIL " + s)
