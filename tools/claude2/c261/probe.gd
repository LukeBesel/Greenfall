extends SceneTree
## C261 block harness (dev only, never in startup). Boots the real game and, after the autoloads
## exist, adds driver.gd. Modes (--c261-mode=):
##   stage   fresh Verdance -> production first arrival on Tidewell (Homeward.travel_to_planet(2)),
##           then a FORCED checkpoint: base upgrades, crew, every main base woken free, counted cells
##           cleaned nearest-first round each base up to an exact survey share, a production hop to the
##           last main yard, a save. Everything forced is printed as [c261] force lines.
##   watch   Continue an existing save (no staging) and log survey/clears/sales/bales every game second
##           (use beside the production keyboard driver: --walk-opening-full --walk-opening-drive=...).
## godot --headless --path . -s res://tools/claude2/c261/probe.gd -- --fresh --orbit --no-intro \
##   --save-dir=c261a --c261-mode=stage --c261-pct=0.14 [--c261-spread=bases|home]

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/claude2/c261/driver.gd") as GDScript).new()
		d.name = "C261Driver"
		root.add_child(d)
	return false
