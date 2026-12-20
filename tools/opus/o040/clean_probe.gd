extends SceneTree
## O040 (docs/opus/O040.md): a fully clean world across streaming, a return flight and reloads.
## Runs the shipped boot scene and drives the real game:
##
##   phase fresh:  a new Verdance; wakes the six launch towns (as tools/walk_planets.gd stages it),
##                 cleans every dirty cell on the globe with the game's own writers (Lumi's
##                 SliceOrbit.collect_piece on every made cell, SphereWork.write_cell, the crews'
##                 one writer, on the rest, lakes included), lets HomewardDirector store the 100%,
##                 snapshots the finished world (--o040-ref=FILE), then streams Lumi round every
##                 hub, saves, flies to Ochre and back with OrbitSites.launch_planet (the rocket's
##                 own path), checks again, tours again, saves and quits.
##   phase reload: Continue from the same --save-dir; checks the finished world against the
##                 snapshot at load and after a streaming tour; saves and quits.
##
## godot --headless --path . -s res://tools/opus/o040/clean_probe.gd -- --fresh --orbit --no-intro \
##     --save-dir=o040 --o040-phase=fresh --o040-ref=/tmp/o040/ref.json [--o040-no-flight] [--o040-tech]
## godot --headless --path . -s res://tools/opus/o040/clean_probe.gd -- --orbit --no-intro \
##     --save-dir=o040 --o040-phase=reload --o040-ref=/tmp/o040/ref.json
##
## --o040-tech gives Verdance's needs_tech techs first (a fixture: they come from later planets),
## so the stored % can reach 100% and the finish moment fires. Lines: [o040] ...; the last is
## "[o040] RESULT phase=P fail=N" (exit 1 when N > 0, 2 on a timeout).

var _t0: int = 0
var _driver: RefCounted = null
var _started: bool = false


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(_arg_f("o040-quit", 1500.0) * 1000.0):
		print("[o040] TIMEOUT fails so far: %s" % (str(_driver.get("_fails")) if _driver else "-"))
		quit(2)
		return true
	if not _started:
		var so := _find_slice(root)
		if so != null and _ready_world(so):
			_started = true
			_driver = load("res://tools/opus/o040/clean_driver.gd").new(self, _t0)
			_driver.call_deferred("_run", so)
	return false



func _find_slice(n: Node) -> Node:
	var sc: Script = n.get_script()
	if sc and sc.get_global_name() == &"SliceOrbit" and not n.is_queued_for_deletion():
		return n
	for c: Node in n.get_children():
		var r: Node = _find_slice(c)
		if r:
			return r
	return null


func _ready_world(so: Node) -> bool:
	var g: Variant = so.get("globe")
	if g == null or not is_instance_valid(g) or g.get("site_manager") == null or g.get("field") == null:
		return false
	if so.get("sites") == null or so.get("w") == null or bool(so.w.get("building")):
		return false
	var tidy: Node = so.get_node_or_null("StartJunkTidy")
	if tidy and tidy.has_method("done") and not bool(tidy.call("done")):
		return false
	return true


static func _arg_f(k: String, d: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=", true, 1)[1])
	return d
