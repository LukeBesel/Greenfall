extends SceneTree
## O215 probe (dev only, never in startup). Boots the real game on an arrival (--orbit-arrive), then
## arrive_driver.gd replays the production interplanet arrival (OrbitSites._arrive -> HubHop.arrive_with)
## once per trial and injects real input events (Input.parse_input_event) around the skip and the
## touchdown, sampling what Lumi's input source, motor, camera, HUD, GUI focus and pause state did.
## godot --headless --path . -s res://tools/opus/o215/arrive_probe.gd -- --fresh --orbit --no-intro --orbit-arrive --save-dir=o215 [--o215-only=name1,name2]
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o215/arrive_driver.gd") as GDScript).new()
		d.name = "O215Driver"
		root.add_child(d)
	return false
