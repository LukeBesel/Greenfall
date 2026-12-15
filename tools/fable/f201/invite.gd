extends Node
## Starts the F201 probe beside the real boot scene. See invite_probe.gd.

const Probe := preload("res://tools/fable/f201/invite_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "F201Probe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
