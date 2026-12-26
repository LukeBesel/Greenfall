extends Node
## Late save bench launcher. See tools/late_save/bench_probe.gd.
const Probe := preload("res://tools/late_save/bench_probe.gd")


func _ready() -> void:
	if DevHooks.has("ls-planet"):
		var k := int(DevHooks.get_f("ls-planet", 0.0))
		if k < CradleMode.worlds().size():
			CradleMode.profile["current"] = k
			CradleMode.apply_current()
	Probe.reads()
	var probe := Probe.new()
	probe.name = "LateSaveBench"
	get_tree().root.add_child.call_deferred(probe)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
