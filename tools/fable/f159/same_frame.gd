extends Node
## Starts the F159 probe beside the real boot scene. See same_frame_probe.gd.

const Probe := preload("res://tools/fable/f159/same_frame_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "F159Probe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
