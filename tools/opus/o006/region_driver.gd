extends Node
## O006 probe driver, added to the tree after the game boots (see return_probe.gd).

var _route: Array[int] = []
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _fails: Array[String] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o006-route="):
			for s: String in a.trim_prefix("--o006-route=").split(","):
				_route.append(int(s))


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _process(delta: float) -> void:
	_step(delta)


func _step(delta: float) -> bool:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(get_tree().root.get_node("SaveManager").call("in_flight")):
				if _t > 3.0 and Homeward.current_planet() != _planet:
					_planet = Homeward.current_planet()
					_t = 0.0
					_phase = "settle"
			if _t > 600.0:
				_fail("timed out waiting for a world (%s)" % _phase)
				get_tree().quit(1)
				return true
		"settle":
			if _t > 12.0:
				_report(w)
				if _leg >= _route.size():
					print("[o006] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
					get_tree().quit(0 if _fails.is_empty() else 1)
					return true
				var to := _route[_leg]
				_leg += 1
				var why := SystemMap.launch_blocker(w, to)
				if why != "":
					_fail("%s -> %s blocked: %s" % [Homeward.planet_name(_planet), Homeward.planet_name(to), why])
					_phase = "settle"
					_t = 0.0
					return false
				print("[o006] launch %s -> %s at %.1f s after touchdown" % [Homeward.planet_name(_planet), Homeward.planet_name(to), _t])
				HomewardDirector.launch_planet(w, to)
				_phase = "landing"
				_t = 0.0
	return false


func _report(w: Node) -> void:
	var os_ := OrbitSites.of(w)
	var sm := os_.sm
	var pid := str(Homeward.planet_def(_planet)["id"])
	var live: Vector2i = sm.live_counts()
	var main := 0
	var opt := 0
	var rows: Array[String] = []
	for e: Dictionary in HubPlan.entries(pid):
		var s := int(e["site"])
		var rc: Vector2i = sm.region_counts(s)
		var tag := "home" if HubPlan.is_home(pid, s) else ("main" if HubPlan.is_main(pid, s) else "opt")
		if tag == "opt":
			opt += rc.y
		else:
			main += rc.y
		rows.append("%s[%s] %d" % [HubPlan.hub_name(pid, s), tag, rc.y])
	var tot := maxi(1, live.y)
	print("[o006] %s: survey %d land cells (all_regions %s), leave gate %.0f%%; home+main regions %d (%.1f%%), optional regions %d (%.1f%%), outside hub regions %d; now %.1f%% clean" % [
		pid, live.y, str(sm.all_regions_count()), Homeward.leave_pct(_planet) * 100.0, main, 100.0 * main / tot, opt, 100.0 * opt / tot, live.y - main - opt, 100.0 * sm.planet_fraction()])
	print("[o006] %s regions: %s" % [pid, ", ".join(rows)])


func _fail(s: String) -> void:
	_fails.append(s)
	print("[o006] FAIL " + s)
