extends SceneTree
## O240 probe (dev only, never in startup): the smallest missing end-to-end trace.
## Every gate after Verdance in tools/walk_planets.gd --walk-planets-all is crossed with
## Homeward.hud_override, which bypasses the live survey (OrbitSites.planet_fraction). This trace
## crosses Ochre's, Tidewell's and Rime's gates through the live survey instead (counted cells set
## clean on the real globe, as walk_planets already does for Verdance), with real launches.
## Then it takes Anvil to its 25% tech and reloads through the title's Continue.
## godot --headless --path . -s res://tools/opus/o240/gate_trace_probe.gd -- --fresh --orbit --no-intro --save-dir=o240g

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o240/gate_trace_driver.gd") as GDScript).new()
		d.name = "O240Driver"
		root.add_child(d)
	return false
