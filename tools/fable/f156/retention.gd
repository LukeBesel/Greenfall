extends Node
## Starts the F156 probe beside the real boot scene. See retention_probe.gd.

const Probe := preload("res://tools/fable/f156/retention_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "F156Probe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
