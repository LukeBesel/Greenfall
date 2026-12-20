extends SceneTree
## O089 probe (dev only, never in startup). Boots the real game on a save made by
## --walk-planets --walk-planets-all, then cargo_driver.gd triggers fall recovery,
## the shut-in rescue, a local rocket hop and an interplanet round trip while Lumi
## carries a stack, has bites in flight, a bale mid-lift, a bale being put down,
## a bale just ejected from the press and (on Verdance) a quay scrap in flight.
## godot --headless --path . -s res://tools/opus/o089/cargo_probe.gd -- --orbit --no-intro --save-dir=o089 [--o089-only=fall,rescue,hop,launch,quay]
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o089/cargo_driver.gd") as GDScript).new()
		d.name = "O089Driver"
		root.add_child(d)
	return false
