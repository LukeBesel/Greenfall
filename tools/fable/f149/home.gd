extends Node
## Starts the F149 probe beside the real boot scene. See home_probe.gd.

const Probe := preload("res://tools/fable/f149/home_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "F149Probe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
