extends SceneTree
## O141 probe (dev only, never in startup). Boots the real game on a save where every planet has
## been landed on and runs legacy_driver.gd after the autoloads exist.
## make (run on an UNPATCHED tree): on each planet of --o141-route, put the card on its first hub
##   step, wake a per-planet out-of-order script with the production HubPurpose._enter/wake calls,
##   let the card settle, save world + profile. This is the legacy save with wrong towns credited.
## load (run on the same save, PATCHED or not): Continue, visit each planet, record the card right
##   after load and over 6 s, then wake the sleeping main bases in order and check the hub steps.
## godot --headless --path . -s res://tools/opus/o141/legacy_probe.gd -- --orbit --no-intro --save-dir=NAME --o141-route=1,2,3,4 --o141-phase=make|load

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o141/legacy_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
