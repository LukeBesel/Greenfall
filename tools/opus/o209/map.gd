extends Node
## [O209] Launcher: adds the probe beside the real boot scene (O054's pattern).
##   godot --headless --path . res://tools/opus/o209/map.tscn -- --orbit --no-intro \
##       --no-steam --save-dir=o209_X [--o209-reps=5] (a profile with saved worlds: see run.sh)

const Probe := preload("res://tools/opus/o209/map_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "O209Probe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
