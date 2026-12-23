extends Node
## Late world launcher: adds the probe beside the real boot scene. See docs/qa/late_world.md.
const Probe := preload("res://tools/late_world/bench_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "LateWorldProbe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
