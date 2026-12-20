extends Node
## O142 probe driver (see visit_probe.gd). Lines: [o142] ...
## On each planet of the route (and the one Continue lands on), from a clean hub slate (home only):
## for every optional town O, M = the main (required) landmark nearest to O on the globe. Wake the
## main bases before M in plan order (so M is the next required stop), put the card on the first
## hub step and let it catch up, then VISIT O (seen, as HubPurpose._enter) and, second variant, also
## WAKE O (HubPlan.wake, as a repair). After each: read every next-destination the game shows:
##   card       Objectives.current(): its id, the base a hub step names, flight_destination()
##   next       HubPlan.next_site (local "This base is awake. Next: fly to X.", the beam's fallback)
##   rocket     OrbitSites.destinations(): the entry tagged NEXT STOP, and whether M is listed/locked
## A case FAILS when any of them names a base other than M, the card asks to wake a base Lumi never
## visited (it then has no destination), or M is not in the rocket's list.
## State is restored after each planet; nothing is saved.

var _route: Array[int] = []
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _fails := 0
var _cases := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o142-route="):
			for s: String in a.trim_prefix("--o142-route=").split(","):
				_route.append(int(s))


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _pid() -> String:
	return str(Homeward.planet_def(_planet)["id"])


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(get_tree().root.get_node("SaveManager").call("in_flight")):
				if _t > 3.0 and Homeward.current_planet() != _planet:
					_planet = Homeward.current_planet()
					_t = 0.0
					_phase = "run"
			if _t > 600.0:
				print("[o142] FAIL timed out waiting for a world (%s)" % _phase)
				get_tree().quit(1)
		"run":
			if _t > 6.0:
				_run(w)
				_phase = "next"
				_t = 0.0
		"next":
			if _t > 2.0:
				_next_leg(w)


func _next_leg(w: Node) -> void:
	while _leg < _route.size() and _route[_leg] == _planet:
		_leg += 1
	if _leg >= _route.size():
		print("[o142] DONE cases=%d fails=%d" % [_cases, _fails])
		get_tree().quit(0 if _fails == 0 else 1)
		return
	var to := _route[_leg]
	_leg += 1
	var why := SystemMap.launch_blocker(w, to)
	if why != "":
		print("[o142] FAIL launch to %s blocked: %s" % [Homeward.planet_name(to), why])
		get_tree().quit(1)
		return
	HomewardDirector.launch_planet(w, to)
	_phase = "landing"
	_t = 0.0


func _run(w: Node) -> void:
	var p := _pid()
	var os_ := OrbitSites.of(w)
	var ob := w.get("objectives") as Objectives
	var snap_plan: Variant = GameState.orbit.get("hub_plan", {}).duplicate(true)
	var snap_stats := {"hubs_woken": GameState.stats.get("hubs_woken", 0), "hubs_seen": GameState.stats.get("hubs_seen", 0)}
	var snap_step := ob.step
	var snap_flag: Variant = GameState.flags.get("objective_step", 0)
	var main: Array[int] = []
	var opt: Array[int] = []
	for e: Dictionary in HubPlan.entries(p):
		var s := int(e["site"])
		if HubPlan.is_home(p, s):
			continue
		(main if HubPlan.is_main(p, s) else opt).append(s)
	var first_hub := -1
	for i: int in ob.chain.size():
		if PlanetSteps.is_hub_step(ob.chain[i]):
			first_hub = i
			break
	print("[o142] %s: main %s, optional %s, first hub step on the card %d, rocket tier %d (hub limit %s)" % [p, _names(p, main), _names(p, opt), first_hub,
		RocketTiers.tier(), str(RocketTiers.hub_limit())])
	for o: int in opt:
		var m := _nearest(os_, o, main)
		for wake_o: bool in [false, true]:
			_cases += 1
			GameState.orbit["hub_plan"] = {}
			GameState.stats["hubs_woken"] = 0.0
			GameState.stats["hubs_seen"] = 0.0
			for s: int in main:
				if int(HubPlan.entry(p, s)["order"]) < int(HubPlan.entry(p, m)["order"]):
					_mark(p, s, true)
			if first_hub >= 0:
				ob.step = first_hub
				GameState.flags["objective_step"] = first_hub
				ob._catch_up()
			var before := _read(w, p)
			_mark(p, o, wake_o)
			if first_hub >= 0:
				ob._catch_up()
			var after := _read(w, p)
			var bad := _judge(p, m, after)
			var km := _km(os_, o, m)
			print("[o142] %s %s %s (order %d) before %s (order %d, %.2f km away): before {%s} after {%s}%s" % [p, "WAKE" if wake_o else "VISIT",
				HubPlan.hub_name(p, o), int(HubPlan.entry(p, o)["order"]), HubPlan.hub_name(p, m), int(HubPlan.entry(p, m)["order"]), km,
				_fmt(before), _fmt(after), "" if bad.is_empty() else " FAIL " + "; ".join(bad)])
			if not bad.is_empty():
				_fails += 1
	GameState.orbit["hub_plan"] = snap_plan
	GameState.stats["hubs_woken"] = snap_stats["hubs_woken"]
	GameState.stats["hubs_seen"] = snap_stats["hubs_seen"]
	ob.step = snap_step
	GameState.flags["objective_step"] = snap_flag


func _mark(p: String, s: int, wake: bool) -> void:
	if not HubPlan.seen(s):
		HubPlan.state(s)["seen"] = true
		GameState.inc_stat("hubs_seen")
	if wake:
		HubPlan.wake(p, s)


func _nearest(os_: OrbitSites, o: int, main: Array[int]) -> int:
	var best := -1
	var bd := INF
	for s: int in main:
		var d := _km(os_, o, s)
		if d < bd:
			bd = d
			best = s
	return best


func _km(os_: OrbitSites, a: int, b: int) -> float:
	var pa := os_.sm.pad_xf(a).origin
	var pb := os_.sm.pad_xf(b).origin
	return pa.normalized().angle_to(pb.normalized()) * pa.length() / 1000.0


func _read(w: Node, p: String) -> Dictionary:
	var ob := w.get("objectives") as Objectives
	var os_ := OrbitSites.of(w)
	var out := {}
	var d: Dictionary = ob.current()
	out["card"] = str(d.get("id", "<none>"))
	if str(d.get("key", "")) in ["hubs_woken", "hubs_seen"]:
		out["card_names"] = ob.plan_site(int(str(d["id"]).get_slice("_", 2)))
		out["card_value"] = "%s/%s" % [str(ob.value_of(d)), str(d.get("target", ""))]
	out["dest"] = ob.flight_destination(d)
	out["next"] = HubPlan.next_site(p)
	var tagged := -1
	var listed := {}
	for e: Dictionary in os_.destinations():
		listed[int(e["site"])] = str(e.get("locked", ""))
		if bool(e.get("next", false)):
			tagged = int(e["site"])
	out["rocket_next"] = tagged
	out["listed"] = listed
	return out


func _judge(p: String, m: int, r: Dictionary) -> Array[String]:
	var bad: Array[String] = []
	if r.has("card_names") and int(r["card_names"]) != m:
		bad.append("card %s names %s" % [r["card"], HubPlan.hub_name(p, int(r["card_names"]))])
	if r.has("card_names") and str(r["card"]).begins_with("hub_wake_") and not HubPlan.seen(int(r["card_names"])):
		bad.append("card %s asks to wake %s, never visited (no destination)" % [r["card"], HubPlan.hub_name(p, int(r["card_names"]))])
	if str(r["dest"]) != "" and str(r["dest"]) != HubPlan.hub_name(p, m):
		bad.append("card destination %s" % r["dest"])
	if int(r["next"]) != m:
		bad.append("next_site %s" % HubPlan.hub_name(p, int(r["next"])))
	if int(r["rocket_next"]) != m:
		bad.append("rocket NEXT STOP %s" % (HubPlan.hub_name(p, int(r["rocket_next"])) if int(r["rocket_next"]) >= 0 else "none"))
	if not (r["listed"] as Dictionary).has(m) and OrbitSites.of(get_tree().current_scene).rocket_site() != m:
		bad.append("%s not in the rocket list" % HubPlan.hub_name(p, m))
	return bad


func _fmt(r: Dictionary) -> String:
	var p := _pid()
	var s := "card %s" % r["card"]
	if r.has("card_names"):
		s += " names %s %s" % [HubPlan.hub_name(p, int(r["card_names"])), r["card_value"]]
	s += ", dest '%s', next %s, rocket NEXT %s" % [r["dest"], HubPlan.hub_name(p, int(r["next"])) if int(r["next"]) >= 0 else "-",
		HubPlan.hub_name(p, int(r["rocket_next"])) if int(r["rocket_next"]) >= 0 else "-"]
	var locked: Array[String] = []
	for k: int in r["listed"]:
		if str(r["listed"][k]) != "":
			locked.append(HubPlan.hub_name(p, k))
	if not locked.is_empty():
		s += ", locked %s" % str(locked)
	return s


func _names(p: String, a: Array[int]) -> String:
	return str(a.map(func(s: int) -> String: return HubPlan.hub_name(p, s)))
