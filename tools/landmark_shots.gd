extends SceneTree
## Dev tool: a hub's landmark in the real game, from the play camera, in several lights and states,
## all in one rendered run (the world is built once). No game code is touched: this main loop
## starts the game's own boot scene and then drives it from outside.
##
## Rendered (one render at a time on the box, hence the lock; about 3 min + 10 s a frame):
##   flock -o /tmp/gf-render.lock timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --resolution 960x540 -s tools/landmark_shots.gd -- \
##     --fresh --quality=0 --orbit --no-intro --no-hud --lm-site=0 --lm-out=screenshots/lm0
## Headless (positions only, no frames): godot --headless --path . -s tools/landmark_shots.gd -- \
##     --fresh --orbit --no-intro --lm-site=0 --lm-dry
##
##   --lm-site=N       the SITE index (not the hub's place in data/planets.json; `--hub-report` lists
##                     both). 0 = the start yard; others are reached with the rocket hop.
##   --lm-out=PREFIX   frames are PREFIX_<view>_<state>_<light>.png
##   --lm-states=broken,repaired,restored   hub level 1 / 2 / 5 (default broken,repaired)
##   --lm-times=day:0.42,dusk:0.76,night:0.95   local time at the landmark (0.5 noon, dusk 0.76)
##   --lm-views=NAME:BACK:YAW:CAMD:CAMP;...   where Lumi stands and the follow camera's distance
##                     and pitch. BACK metres from the landmark's foot toward the pad, turned YAW
##                     degrees round the landmark; BACK 0 = the open ground by its wake console. The
##                     spot is moved to the nearest open ground; a building may still stand in the way,
##                     so try a few YAWs.
##                     Default "near:0:0:11:-0.08;far:24:0:9:-0.1".
##   --lm-settle=S     wall seconds before each frame (default 8)
##   --lm-dry          print where things are and quit

var _so: Node
var _started: bool = false
var _hooks: Node


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_run()


func _arg(k: String, d: String) -> String:
	return str(_hooks.call("get_s", k, d)) if _hooks and _hooks.call("has", k) else d


func _find(n: Node) -> Node:
	if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with("/slice_orbit.gd"):
		return n
	for c: Node in n.get_children():
		var r: Node = _find(c)
		if r:
			return r
	return null


func _wall(s: float) -> void:
	var until: int = Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _run() -> void:
	for k: int in 3:  # DevHooks reads the command line in its _ready, after _initialize
		await process_frame
	_hooks = root.get_node("DevHooks")
	var site: int = int(_arg("lm-site", "0"))
	var out: String = _arg("lm-out", "screenshots/lm%d" % site)
	var settle: float = float(_arg("lm-settle", "8"))
	var dry: bool = _hooks.call("has", "lm-dry")
	# the world: a SliceOrbit with its sites up and the start hub's town built
	var t0: int = Time.get_ticks_msec()
	var so: Node = null  # SliceOrbit. No game class names in this file: a -s script compiles before the autoloads exist
	while true:
		await process_frame
		if so == null:
			so = _find(root)
		if so and so.sites and so.sites.sm and so.sites.purpose and so.w and so.w.get("patch") != null and not so.sites.purpose.landmark(0).is_empty():
			break
		if Time.get_ticks_msec() - t0 > 600000:
			print("[lmshots] FAIL: no world after 600 s")
			quit(1)
			return
	print("[lmshots] world up after %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	await _wall(3.0 if dry else 20.0)
	var sm: Object = so.sites.sm
	var hp: Object = so.sites.purpose
	var reach: Script = load("res://planet/sites/target_reach.gd")
	var skyd: Script = load("res://planet/sky_director.gd")
	if site > 0:
		_hooks.get("args")["hop-skip"] = "1"
		var ok: Variant = await so.sites.hop_to(site)
		print("[lmshots] hop to site %d: %s" % [site, ok])
		var t1: int = Time.get_ticks_msec()
		while hp.landmark(site).is_empty() or sm.prefab(site) == null or not sm.prefab(site).is_built:
			await process_frame
			if Time.get_ticks_msec() - t1 > 300000:
				print("[lmshots] FAIL: site %d has no landmark after 300 s" % site)
				quit(1)
				return
		await _wall(3.0 if dry else 25.0)
	var lmd: Dictionary = hp.call("landmark", site)
	var lp: Vector3 = lmd["pos"]
	var patch: Node3D = so.w.get("patch") as Node3D
	var up: Vector3 = lp.normalized()
	var pad_d: Vector3 = sm.pad_xf(site).origin.normalized()
	var away: Vector3 = (pad_d - up * pad_d.dot(up)).normalized()
	if away.length() < 0.5:
		away = up.cross(Vector3.UP).normalized()
	var node: Node = _lm_node(sm.prefab(site))
	print("[lmshots] site %d: landmark console at %s, top %.1f m up, %.0f m from the pad, level %d, node %s kind %s state %s" % [
		site, str(lp), (lmd["top"] as Vector3).length() - lp.length(), lp.distance_to(sm.pad_xf(site).origin), sm.levels[site],
		str(node), str(node.get("kind")) if node else "?", str(node.get("state")) if node else "?"])
	if dry:
		await _end(0)
		return
	var sky: Object = so.w.get("sky_director")
	if _hooks.call("has", "no-hud") and hp.get("_layer") != null:  # the hub's own card is not under --no-hud
		(hp.get("_layer") as CanvasLayer).visible = false
	var levels: Dictionary = {"broken": 1, "repaired": 2, "restored": 5}
	for st: String in _arg("lm-states", "broken,repaired").split(",", false):
		sm.set_level(site, int(levels.get(st, 1)))
		for vw: String in _arg("lm-views", "near:0:0:11:-0.08;far:24:0:9:-0.1").split(";", false):
			var v: PackedStringArray = vw.split(":")
			var back: float = float(v[1])
			var spot: Vector3
			if back <= 0.0:
				spot = so.globe.terrain.ground((reach.call("beacon_point", so.w, lp) as Vector3).normalized())
			else:
				# the nearest open ground to that point: never on a roof, in a hedge or inside a prop
				spot = so.globe.terrain.ground((lp + away.rotated(up, deg_to_rad(float(v[2]))) * back).normalized())
				spot = so.globe.terrain.ground((reach.call("beacon_point", so.w, spot) as Vector3).normalized())
			var to_lm: Vector3 = lp - spot
			var sup: Vector3 = spot.normalized()
			var north: Vector3 = (to_lm - sup * to_lm.dot(sup)).normalized() if to_lm.length() > 1.0 else -away
			patch.call("place_on_sphere", spot, north)
			so.cam.distance = float(v[3])
			so.cam.pitch = float(v[4])
			so.cam.reset_frame(north)
			so.cam.snap()
			for tm: String in _arg("lm-times", "day:0.42,dusk:0.76,night:0.95").split(",", false):
				var tv: PackedStringArray = tm.split(":")
				if sky:
					sky.time_of_day = float(tv[1])
					sky.spin = skyd.call("spin_for_local_time", float(tv[1]), patch.global_position)
					sky.frozen = true
				await _wall(settle)
				if _hooks.call("has", "no-hud") and hp.call("title_node") != null:  # the arrival title
					(hp.call("title_node") as Control).visible = false
				await RenderingServer.frame_post_draw
				var path: String = "%s_%s_%s_%s.png" % [out, v[0], st, tv[0]]
				_hooks.call("save_viewport", path)
				print("[lmshots] %s: Lumi %.1f m from the console, level %d, node state %s, local time %s" % [path, patch.global_position.distance_to(lp), sm.levels[site], str(node.get("state")) if node else "?", tv[1]])
	print("[lmshots] done")
	await _end(0)


## quit() from this coroutine does not always end the run (the game keeps processing), so the
## process is ended by hand if it is still alive 3 s later (runs are --fresh: nothing to save).
func _end(code: int) -> void:
	quit(code)
	await _wall(3.0)
	OS.kill(OS.get_process_id())


func _lm_node(n: Node) -> Node:
	if n == null:
		return null
	if n.name == "Landmark" or (n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with("/hub_landmark_node.gd")):
		return n
	for c: Node in n.get_children():
		var r: Node = _lm_node(c)
		if r:
			return r
	return null
