extends SceneTree
## O118 probe (headless, real autoloads): open the title through the Loader, then ask the Loader
## for a scene that will not open, from the title and from a covered scene. Prints one JSON line:
## whether the cover ever came down, how long it took and which scene is current afterwards.
##   godot --headless --path . -s res://tools/opus/o118/loader_fail_probe.gd [-- --bad=res://x.tscn]
##   [-- --limit=SECONDS] (default 20)
## A run is bounded by LIMIT_S per step: "stuck" means the Loader was still busy at the limit.

const TITLE := "res://scenes/main_menu.tscn"
var LIMIT_S := 20.0


func _initialize() -> void:
	_run.call_deferred()


func _wait_loader() -> Dictionary:
	var loader: Node = root.get_node("Loader")
	var t0 := Time.get_ticks_msec()
	while loader.call("busy") and (Time.get_ticks_msec() - t0) < LIMIT_S * 1000.0:
		await process_frame
	var cs: Node = current_scene
	return {"busy": bool(loader.call("busy")), "ms": Time.get_ticks_msec() - t0, "stage": int(loader.get("_stage")),
		"scene": cs.scene_file_path if cs else "<none>"}


func _run() -> void:
	var loader: Node = root.get_node("Loader")
	var bad := "res://o118_no_such_scene.tscn"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--bad="):
			bad = a.trim_prefix("--bad=")
		if a.begins_with("--limit="):
			LIMIT_S = float(a.trim_prefix("--limit="))
	var out := {"patched": loader.has_method("_load_failed"), "bad": bad}
	loader.call("goto", TITLE)
	out["title"] = await _wait_loader()
	loader.call("goto", bad)
	out["after_bad"] = await _wait_loader()
	print("O118_PROBE " + JSON.stringify(out))
	quit(0 if not out["after_bad"]["busy"] else 3)
