extends SceneTree
## O143 probe (dev only, never in startup). Boots a fresh game on Verdance (Bellford, the Wend) and
## runs bridge_driver.gd: Lumi walks the repaired Wend Bridge with real keys while the live robot crew
## (SphereCrew.work_cell, the crews' own write) finishes the last block of a named bank district.
## godot --headless --path . -s res://tools/opus/o143/bridge_probe.gd -- --fresh --orbit --no-intro --save-dir=NAME --o143-case=A|B|C|D

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var sc := load("res://tools/opus/o143/bridge_driver.gd") as GDScript
		if sc == null or not sc.can_instantiate():
			print("[o143] FAIL driver did not compile")
			quit(1)
			return false
		var d: Node = sc.new()
		root.add_child(d)
	return false
