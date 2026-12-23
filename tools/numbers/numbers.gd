extends Node
## Dev: plays a save whose balances and counters are far past anything a person reaches, and reads every
## text the screens show. Starts the real boot scene beside the probe (numbers_probe.gd).
const Probe := preload("res://tools/numbers/numbers_probe.gd")


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "NumbersProbe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
