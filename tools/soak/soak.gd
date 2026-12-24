extends Node
## Growth soak launcher: adds the probe beside the real boot scene (tools/soak/soak_probe.gd).
const Probe := preload("res://tools/soak/soak_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "SoakProbe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
