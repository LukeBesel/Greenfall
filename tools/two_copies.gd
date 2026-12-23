extends SceneTree
## Two copies of the game on one save folder, as real processes without a scene (quick).
## Start A, then B, with the same user folder:
##   godot --headless --path . -s tools/two_copies.gd -- --save-dir=two --who=A
##   godot --headless --path . -s tools/two_copies.gd -- --save-dir=two --who=B
## A: new game, saves "A0", waits for B to load it and play on for hours, then autosaves.
## B: loads A0, plays 2 h, saves. At the end A prints what is on disk and beside it.
## The rule is systems/save_guard.gd; tests/test_save_guard.gd has the cases.

var _who: String = "A"


func _arg(k: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.get_slice("=", 1)
	return ""


func _initialize() -> void:
	_who = _arg("who")
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var sm: Node = root.get_node("SaveManager")
	var gs: Node = root.get_node("GameState")
	var cradle: GDScript = load("res://systems/cradle_mode.gd")
	var dir: String = sm.save_dir()
	if _who == "A":
		gs.new_game()
		_play(gs, "A0", 100.0)
		print("A saves: ", cradle.save_profile(), " ", sm.save_game(false))
		_mark(dir, "a_saved")
		await _wait(dir, "b_saved")
		_play(gs, "A-old", 60.0)
		print("A autosaves: ", sm.save_game(false, true))
		sm.finish_write()
		print("A autosaves again: ", sm.save_game(false, true))
		sm.finish_write()
	else:
		await _wait(dir, "a_saved")
		cradle.load_profile()
		print("B loads: ", sm.load_game(), " ", gs.flags.get("who"))
		_play(gs, "B-new", 7200.0)
		print("B saves: ", sm.save_game(false))
		_mark(dir, "b_saved")
		quit()
		return
	for nm: String in DirAccess.get_files_at(dir):
		if nm.begins_with("slot_"):
			var d: Dictionary = sm.read_dict(dir.path_join(nm))
			print("  %s: %s, %d s played" % [nm, d.get("flags", {}).get("who"), int(d.get("stats", {}).get("time_played", 0))])
	quit()


func _play(gs: Node, who: String, s: float) -> void:
	gs.flags["who"] = who
	gs.stats["time_played"] = float(gs.stats["time_played"]) + s


func _mark(dir: String, nm: String) -> void:
	FileAccess.open(dir.path_join(nm), FileAccess.WRITE).store_string("1")


func _wait(dir: String, nm: String) -> void:
	while not FileAccess.file_exists(dir.path_join(nm)):
		await create_timer(0.1).timeout
