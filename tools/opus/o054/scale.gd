extends Node
## O054 launcher: adds the probe beside the real boot scene.

const Probe := preload("res://tools/opus/o054/scale_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "O054Probe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
