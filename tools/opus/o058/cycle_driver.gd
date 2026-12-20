extends Node
## O058 driver: see cycle_probe.gd. Prints one [o058] line per sample and a final summary.

const Census := preload("res://tools/opus/o058/census.gd")

var _cycles := 8
var _cycle := 0
var _phase := "wait_game"
var _t := 0.0
var _settle := 20.0
var _samples: Array[Dictionary] = []
var _last: Dictionary = {}
var _linger := 0.0
var _inner := 0
var _inner_done := false
var _k := 0
var _builder: Node
var _next_linger := 0.0


var saves := 0
var loads := 0
var scene_changes := 0


func _ready() -> void:
	EventBus.game_saved.connect(func() -> void: saves += 1)
	EventBus.game_loaded.connect(func() -> void: loads += 1)
	get_tree().scene_changed.connect(func() -> void: scene_changes += 1)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o058-cycles="):
			_cycles = int(a.trim_prefix("--o058-cycles="))
		if a.begins_with("--o058-inner="):
			_inner = int(a.trim_prefix("--o058-inner="))
		if a.begins_with("--o058-linger="):
			_linger = float(a.trim_prefix("--o058-linger="))
		if a.begins_with("--o058-settle="):
			_settle = float(a.trim_prefix("--o058-settle="))


func _game() -> Node:
	var s := get_tree().current_scene
	if s == null or s.scene_file_path != "res://scenes/slice.tscn":
		return null
	return s


func _pause_menu() -> PauseMenu:
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n is PauseMenu:
			return n
	return null


func _process(delta: float) -> void:
	_t += delta
	match _phase:
		"wait_game":
			var g := _game()
			if g != null and not Loader.busy():
				if _t > 900.0:
					_done("timed out")
				_phase = "settle"
				_t = 0.0
			elif _t > 900.0:
				_done("timed out waiting for the game")
		"settle":
			if _t > _settle and _inner > 0 and not _inner_done:
				_inner_done = true
				_sample("inner_before")
				_phase = "inner"
				_t = 0.0
				_k = 0
				return
			if _t > _settle:
				_sample("game")
				var pm := _pause_menu()
				if pm == null:
					_done("no pause menu")
					return
				pm.open_menu()
				_phase = "paused"
				_t = 0.0
		"inner":
			# one step every 0.3 s: pause -> settings -> back -> close, codex, upgrades, Lumi builder
			if _t < 0.3:
				return
			_t = 0.0
			var g := _game()
			var pm := _pause_menu()
			match _k % 10:
				0: pm.open_menu()
				1: pm._open_settings()
				2: pm._settings.close_panel()
				3: pm.close_menu()
				4: (g.get("codex") as Node).call("open_screen")
				5: (g.get("codex") as Node).call("close_screen")
				6: (g.get("upgrades") as Node).call("open_screen")
				7: (g.get("upgrades") as Node).call("close_screen")
				8: _builder = LumiBuilder.open(g, g)
				9:
					if is_instance_valid(_builder):
						_builder.call("_close")
			_k += 1
			if _k % 10 == 0:
				print("[o058] round %d nodes=%d objects=%d orphans=%d settings_changed=%d" % [_k / 10, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), Settings.changed.get_connections().size()])
			if _k >= _inner * 10:
				_phase = "inner_wait"
		"inner_wait":
			if _t > 3.0:
				_sample("inner_after")
				_phase = "settle"
				_t = _settle + 1.0
		"paused":
			if _t > 1.0:
				var pm := _pause_menu()
				pm._open_settings()
				_phase = "settings"
				_t = 0.0
		"settings":
			if _t > 1.0:
				var pm := _pause_menu()
				pm._settings.close_panel()
				_phase = "back"
				_t = 0.0
		"back":
			if _t > 1.0:
				var pm := _pause_menu()
				pm.close_menu()
				_phase = "resumed"
				_t = 0.0
		"resumed":
			if _t > 2.0:
				_sample("resumed")
				var pm := _pause_menu()
				pm.open_menu()
				_phase = "quit"
				_t = 0.0
		"quit":
			if _t > 1.0:
				_pause_menu()._quit_to_title()
				_phase = "wait_title"
				_t = 0.0
		"linger":
			if _t >= _next_linger:
				print("[o058] linger t=%d objects=%d" % [int(_t), int(Performance.get_monitor(Performance.OBJECT_COUNT))])
				_next_linger += 30.0
				if _t > _linger:
					_done("")
		"wait_title":
			var s := get_tree().current_scene
			if s != null and s.scene_file_path == "res://scenes/main_menu.tscn":
				# The title auto-continues (--menu=round-continue) one deferred call later: sample now.
				_sample("title")
				_cycle += 1
				if _cycle >= _cycles:
					if _linger > 0.0:
						_phase = "linger"
						_t = 0.0
						return
					_done("")
					return
				if _cycle == _cycles - 1 and _linger > 0.0:
					DevHooks.args["menu"] = "none"  # the last title stays up
				_phase = "wait_game"
				_t = 0.0
			elif _t > 600.0:
				_done("timed out waiting for the title")


func _sample(where: String) -> void:
	var c: Dictionary = Census.take(get_tree())
	c["cycle"] = _cycle
	c["where"] = where
	print("[o058] events %s cycle=%d saves=%d loads=%d scene_changes=%d" % [where, _cycle, saves, loads, scene_changes])
	c["containers"] = Census.containers(get_tree())
	var prev: Dictionary = {}
	for i: int in range(_samples.size() - 1, -1, -1):
		if _samples[i]["where"] == where:
			prev = _samples[i]
			break
	_samples.append(c)
	print("[o058] ", JSON.stringify(Census.brief(c)))
	if not _last.is_empty():
		print("[o058] conn-diff ", where, " ", JSON.stringify(Census.diff_keys(_last, c)))
	if not prev.is_empty():
		var grew := {}
		for k: String in c["containers"]:
			if int(c["containers"][k]) != int(prev["containers"].get(k, 0)):
				grew[k] = [prev["containers"].get(k, 0), c["containers"][k]]
		print("[o058] container-diff ", where, " ", JSON.stringify(grew))
	_last = c


func _done(why: String) -> void:
	print("[o058] SUMMARY ", JSON.stringify(Census.summary(_samples)))
	if why != "":
		print("[o058] FAIL ", why)
	get_tree().quit(1 if why != "" else 0)
