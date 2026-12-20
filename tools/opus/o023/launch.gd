extends SceneTree
## [O023] Runs the game's own all-planets walk (tools/walk_planets.gd, --walk-planets-all) and adds
## tools/opus/o023/world_counts.gd to the root, which records each planet's counted land the moment
## its globe is up: SiteManager.planet_counts(), cells per hub region, lake cells, hub count, crew
## region rings and the crew it lands with.
##
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/opus/o023/launch.gd -- \
##       --fresh --orbit --no-intro --save-dir=o023 --walk-planets --walk-planets-all --o023-out=/abs/worlds.json

var _probe: Node


func _initialize() -> void:
	change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))
	_probe = (load("res://tools/opus/o023/world_counts.gd") as Script).new()
	root.add_child.call_deferred(_probe)


func _process(_d: float) -> bool:
	return false
