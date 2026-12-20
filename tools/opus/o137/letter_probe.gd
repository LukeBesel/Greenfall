extends SceneTree
## O137 probe (dev only, never in startup): the Homeward ending with an outstanding restoration
## letter (Rime restored by its crews, its notice never shown, the five-worlds report pending).
## Boots a Verdance save, sets that state, plants the last seed and launches home at once (E-E),
## and logs, with times, every story toast, WREN line, subtitle page, film hold and ending phase
## through the Homecoming, the credits and 20 s of free play. --o137-kill=takeoff|done kills the
## process there (OS.kill, no quit save); --o137-inspect boots the same save and logs 25 s.
## godot --headless --path . -s res://tools/opus/o137/letter_probe.gd -- --orbit --no-intro --save-dir=NAME --open-planets --home-pct=verdance:1,ochre:1,tidewell:1,rime:1,anvil:1 [--o137-wait=S] [--o137-kill=takeoff|done]
## godot --headless --path . -s res://tools/opus/o137/letter_probe.gd -- --orbit --no-intro --save-dir=NAME --open-planets --o137-inspect

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		root.add_child((load("res://tools/opus/o137/letter_driver.gd") as GDScript).new())
	return false
