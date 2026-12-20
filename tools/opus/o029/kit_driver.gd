extends Node
## O029 probe driver, added to the tree after the game boots (see kit_probe.gd).

var _route: Array[int] = []
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _seen_scene: Node = null
var _seed_parts := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o029-route="):
			for s: String in a.trim_prefix("--o029-route=").split(",", false):
				_route.append(int(s))
		if a.begins_with("--o029-parts="):
			_seed_parts = float(a.trim_prefix("--o029-parts="))


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	if _phase == "boot" and "--o029-title" in OS.get_cmdline_user_args():
		var sc := get_tree().current_scene
		if sc != null and sc.has_method("_on_continue") and _t > 3.0 and not bool(sc.get("_leaving")):
			print("[o029] title: Continue (%s)" % ("a save" if not (sc.get("_save") as Dictionary).is_empty() else "no save"))
			sc.call("_on_continue")
	match _phase:
		"boot", "landing":
			if w != null and w != _seen_scene and not Loader.active and not bool(w.get("launching")):
				if _t > 2.0:
					_seen_scene = w
					_planet = Homeward.current_planet()
					_t = 0.0
					_phase = "settle"
			if _t > 900.0:
				print("[o029] FAIL timed out waiting for a world (%s)" % _phase)
				get_tree().quit(1)
		"settle":
			if _t > 8.0:
				if _seed_parts >= 0.0:
					GameState.currencies["parts"] = BigNum.from_float(_seed_parts)
					_seed_parts = -1.0
				_report(w)
				if not SaveManager.save_game():
					print("[o029] note: save refused at touchdown")
				if _leg >= _route.size():
					print("[o029] DONE")
					SaveManager.finish_write()
					get_tree().quit(0)
					return
				var to := _route[_leg]
				_leg += 1
				print("[o029] travel %s -> %s" % [Homeward.planet_name(_planet), Homeward.planet_name(to)])
				if Homeward.world_of(1) < 0:
					# The first flight needs Verdance's gate, drive and map. Skip that gate only
					# (Homeward.first_launch_allowed); the kit code does not read it.
					GameState.flags.erase("verdance_repair_route")
				if not Homeward.travel_to_planet(to, get_tree()):
					print("[o029] FAIL travel refused")
					get_tree().quit(1)
					return
				if "--o029-crash-after-travel" in OS.get_cmdline_user_args() and _leg >= _route.size():
					print("[o029] crash right after the hop (no touchdown save)")
					get_tree().quit(0)
					return
				_phase = "landing"
				_t = 0.0


func _report(w: Node) -> void:
	var fl: Variant = w.get("fleet")
	var n: int = (fl as Fleet).robot_total() if fl is Fleet else -1
	var heirs := 0
	var types: Array[String] = []
	if fl is SphereFleet and (fl as SphereFleet).crew != null:
		for u: Dictionary in (fl as SphereFleet).crew.robots():
			if str(u.get("name", "")).begins_with("Heir-"):
				heirs += 1
				types.append("%s/Mk%d" % [str(u.get("type", "")), int(u.get("tier", 0)) + 1])
	var wc: Dictionary = {}
	for rec: Dictionary in CradleMode.worlds():
		var p := str(rec.get("planet", "verdance" if int(rec.get("index", -1)) == 0 else "?"))
		wc[p] = int(wc.get(p, 0)) + 1
	print("[o029] on %s slot %d: parts=%.2f local=%.2f robots=%d heirs=%d %s late_new_world=%s late_start_robots=%s receipt=%s research=%d worlds=%s flights=%d" % [
		Homeward.planet_name(_planet), SaveManager.slot, GameState.get_currency("parts").to_float(), GameState.get_currency("cubes").to_float(),
		n, heirs, str(types), str(GameState.flags.get("late_new_world", false)), str(GameState.flags.get("late_start_robots", [])),
		str(GameState.flags.get("arrival_crew_levels", "none")), Research.done_list().size(), str(wc), int(GameState.stats.get("planet_flights", 0))])
