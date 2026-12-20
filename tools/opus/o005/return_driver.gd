extends Node
## O005 probe driver, added to the tree after the game boots (see return_probe.gd).

var _route: Array[int] = []
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _fails: Array[String] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o005-route="):
			for s: String in a.trim_prefix("--o005-route=").split(","):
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
					print("[o005] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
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
				print("[o005] launch %s -> %s at %.1f s after touchdown" % [Homeward.planet_name(_planet), Homeward.planet_name(to), _t])
				HomewardDirector.launch_planet(w, to)
				_phase = "landing"
				_t = 0.0
	return false


func _report(w: Node) -> void:
	var line: Array[String] = []
	for k: int in Homeward.planets().size():
		var why := SystemMap.launch_blocker(w, k)
		line.append("%s=%s" % [Homeward.planet_def(k)["id"], "ok" if why == "" else why])
	var p := w.get("patch") as Node3D
	var os_ := OrbitSites.of(w)
	var alt: float = os_.so.globe.terrain.altitude(p.global_position)
	var inside: Array = WalkBases._inside(p as Patch)
	print("[o005] on %s (pad repaired: %s, rocket: '%s', Lumi altitude %.2f m, inside %s): %s" % [Homeward.planet_name(_planet),
		str(os_.sm.built[0] != 0) if os_.sm.built.size() > 0 else "?", str(w.call("rocket_status")) if w.has_method("rocket_status") else "?", alt, str(inside), ", ".join(line)])


func _fail(s: String) -> void:
	_fails.append(s)
	print("[o005] FAIL " + s)
