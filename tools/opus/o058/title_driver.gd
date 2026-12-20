extends Node
## O058 title-only loop: Loader.goto(main menu) N times with no game in between
## (run with --menu=none so the title does not auto-start). Prints object counts.

const Census := preload("res://tools/opus/o058/census.gd")
var _n := 0
var _t := 0.0
var _cycles := 10


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o058-cycles="):
			_cycles = int(a.trim_prefix("--o058-cycles="))


func _process(delta: float) -> void:
	_t += delta
	var s := get_tree().current_scene
	if _t > 4.0 and s != null and s.scene_file_path == "res://scenes/main_menu.tscn" and not Loader.busy():
		print("[o058-title] ", JSON.stringify(Census.brief(Census.take(get_tree()))))
		_n += 1
		if _n > _cycles:
			get_tree().quit(0)
			return
		_t = 0.0
		Loader.goto("res://scenes/main_menu.tscn")
