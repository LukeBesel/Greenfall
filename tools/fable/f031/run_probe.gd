extends SceneTree
## [f031] Boots the real game and attaches tools/fable/f031/yard_probe.gd once the world is up.
##   godot --headless --path . -s tools/fable/f031/run_probe.gd -- --fresh --orbit --no-intro \
##       --save-dir=f031probe [--f031-out=/abs/report.json] [--f031-pairs=40]
## Never run it on a player's profile: --fresh with its own --save-dir.

var _t: float = 0.0
var _probe: Node


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(delta: float) -> bool:
	_t += delta
	if _probe != null or _t < 40.0:
		return false
	var slice: Node = root.get_node_or_null("Slice")
	var crews: Node = slice.get_node_or_null("Crews") if slice != null else null
	if crews == null or crews.get("crew") == null:
		return false
	_probe = (load("res://tools/fable/f031/yard_probe.gd") as GDScript).new()
	_probe.set("world", slice)
	_probe.set("crews", crews)
	root.add_child(_probe)
	return false
