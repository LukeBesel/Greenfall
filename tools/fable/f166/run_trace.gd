extends SceneTree
## [f166] Boots the real game into Verdance on a fresh, isolated profile and quits a while after
## the world is up, so a system-call trace of the run names every file the game asks for.
##   strace -f -e trace=openat,stat,newfstatat,statx,access,faccessat2 -o TRACE \
##     godot --headless --path . -s tools/fable/f166/run_trace.gd -- --fresh --orbit --no-intro --save-dir=f166trace
## Never run it on a player's profile: --fresh with its own --save-dir.

var _t: float = 0.0
var _up: float = -1.0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(delta: float) -> bool:
	_t += delta
	if _up < 0.0 and root.get_node_or_null("Slice") != null and _t > 20.0:
		_up = _t
		print("[f166] world up at %.1f s" % _t)
	if (_up >= 0.0 and _t - _up > 45.0) or _t > 400.0:
		print("[f166] done at %.1f s" % _t)
		return true
	return false
