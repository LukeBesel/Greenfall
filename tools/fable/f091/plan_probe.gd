extends SceneTree
## [F091] Loads the game as a player would, waits for the build to finish, then
##   --bench        times the pieces of the longest unsplittable load frame (tools/fable/f091/plan_bench.gd)
##   --hashes       prints hashes of what the load made (cells, landmarks, placements, routes)
##
##   godot --headless --path . -s tools/fable/f091/plan_probe.gd -- --fresh --orbit --no-intro \
##       [--bench] [--hashes] [--probe-slice-ms=24] [--probe-json=/abs/out.json]
##
## Use a throwaway XDG_DATA_HOME: --fresh starts a new game in the user folder.

var _budget: Script
var _seen: bool = false
var _wait: int = 0
var _slice_us: int = 0
var _json: String = ""
var _done: bool = false


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--probe-slice-ms="):
			_slice_us = int(a.get_slice("=", 1)) * 1000
		elif a.begins_with("--probe-json="):
			_json = a.get_slice("=", 1)
	change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _process(_d: float) -> bool:
	if _done:
		return true
	if _budget == null:
		_budget = load("res://systems/build_budget.gd")
	var cur: Object = _budget.get("current")
	if cur != null:
		_seen = true
		_wait = 0
		if _slice_us > 0 and int(cur.get("play_slice_us")) != _slice_us:
			cur.set("play_slice_us", _slice_us)
			cur.set("_slice_us", _slice_us)
		return false
	if not _seen:
		return false
	_wait += 1
	if _wait < 240:  # the loader is gone: let the first seconds of play settle
		return false
	_done = true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var bench: Script = load("res://tools/fable/f091/plan_bench.gd")
	var res: Dictionary = {}
	if "--bench" in args:
		res["bench"] = bench.call("bench", root, _slice_us if _slice_us > 0 else 24000)
	if "--hashes" in args:
		var h: Dictionary = bench.call("world_hashes", root)
		res["hashes"] = h
		for k: String in h:
			print("[f091] hash %s: %s" % [k, h[k]])
	if _json != "":
		var fa := FileAccess.open(_json, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(res, "\t"))
	return true
