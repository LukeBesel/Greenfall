extends Node
## Says whether a long frame built graphics pipelines (shader work) or was slow for another reason.
## It changes nothing in the game. Add it to a test copy only, with a file override.cfg next to
## project.godot:
##
##   [autoload]
##   PipeWatch="*res://tools/pipe_watch.gd"
##
## A line for every frame over 1 s, and a sum every minute. Compare a first and a second run: long
## frames with pipelines that go away in the second run were first-time shader work.

const LONG_MS: int = 1000
const SAY_MS: int = 60000

var _last: int = 0
var _said: int = 0
var _play_from: int = -1
var _was: Array[int] = []
var _built: int = 0
var _long: int = 0
var _long_ms: int = 0
var _long_built: int = 0
var _long_built_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was = PerfBench._compiled()
	_last = Time.get_ticks_msec()
	print("[pipe-watch] on, renderer %s" % RenderingServer.get_current_rendering_method())


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	var ms: int = now - _last
	_last = now
	var all: Array[int] = PerfBench._compiled()
	var new: Array[int] = []
	var sum: int = 0
	for i: int in all.size():
		new.append(all[i] - _was[i])
		sum += new[i]
	_was = all
	var scene: Node = get_tree().current_scene
	if _play_from < 0 and not Loader.active and scene and scene.scene_file_path != "res://scenes/main_menu.tscn" and now > 15000:
		_play_from = now
		_said = now
		print("[pipe-watch] play starts at %d s, pipelines so far %s" % [now / 1000, all])
	elif _play_from >= 0:
		_built += sum
		if ms >= LONG_MS:
			_long += 1
			_long_ms += ms
			if sum > 0:
				_long_built += 1
				_long_built_ms += ms
	if ms >= LONG_MS:
		print("[pipe-watch] %s, minute %.1f: frame of %d ms, pipelines [canvas, mesh, surface, draw, special] %s" % [
			"play" if _play_from >= 0 else "loading", (now - maxi(_play_from, 0)) / 60000.0, ms, new])
	if _play_from >= 0 and now - _said >= SAY_MS:
		_said = now
		print("[pipe-watch] %d minutes of play: %d pipelines built; %d frames over 1 s (%d s together), %d of them built pipelines (%d s)" % [
			(now - _play_from) / 60000, _built, _long, _long_ms / 1000, _long_built, _long_built_ms / 1000])
