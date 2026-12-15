extends Node
## Starts the F137 probe beside the real boot scene. See reach_probe.gd.

const Probe := preload("res://tools/fable/f137/reach_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "F137Probe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
