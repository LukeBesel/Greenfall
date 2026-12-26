extends Node
## Late save maker, step 1: picks the planet to fill and starts the real game beside the probe.
## See tools/late_save/make.sh.
const Probe := preload("res://tools/late_save/fill_probe.gd")


func _ready() -> void:
	var k := int(DevHooks.get_f("ls-planet", 0.0))
	if k < CradleMode.worlds().size():
		CradleMode.profile["current"] = k
		CradleMode.apply_current()
	var probe := Probe.new()
	probe.name = "LateSaveProbe"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
