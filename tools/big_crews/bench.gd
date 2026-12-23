extends Node
## Big crews launcher: adds the probe beside the real boot scene. See docs/qa/big_crews.md.
const Probe := preload("res://tools/big_crews/bench_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "BigCrewsProbe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
