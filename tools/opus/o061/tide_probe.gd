extends SceneTree
## O061 probe (dev only, never in startup). Boots the real game fresh on Verdance, flies the
## production first-arrival path to Tidewell (Homeward.travel_to_planet(2)), then tide_driver.gd
## plays the opening with no purchased extras and buys only the card's chain, each the moment
## production says it is allowed and affordable: signal tower (radio) -> Bot Bay -> Dredger order
## -> release. Every wallet change is logged with its cause (independent ledger).
## godot --headless --path . -s res://tools/opus/o061/tide_probe.gd -- --fresh --orbit --no-intro \
##   --save-dir=o061 [--o061-scale=4] [--o061-minutes=20] [--o061-lumi=0|1] [--o061-hold=S]
## --o061-lumi=1: Lumi cleans hexes and sells bales herself (production pickup/press/sell calls).
## --o061-hold=S: buy nothing for S game seconds (an idle player), then follow the chain.
## The driver is loaded after boot so the game's autoloads exist when it compiles.

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o061/tide_driver.gd") as GDScript).new()
		root.add_child(d)
	return false
