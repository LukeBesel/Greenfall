extends SceneTree
## O112 repro: AssetLib.model_part with an id that does not resolve (a case-folded id such as
## "fire_Hydrant" that a macOS/Windows editor would load) dereferences a null PackedScene.
## godot --headless --path . -s tools/opus/o112/model_part_repro.gd
func _init() -> void:
	var ok: Mesh = AssetLib.model_part("fire_hydrant", "fire_hydrant_aged")
	print("[o112] exact id -> ", ok != null)
	var m: Mesh = AssetLib.model_part("Fire_hydrant", "fire_hydrant_aged")
	print("[o112] folded id -> ", m)
	quit()
