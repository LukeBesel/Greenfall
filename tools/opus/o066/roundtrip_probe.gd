extends SceneTree
## O066 probe (dev only, never in startup). Boots the real game on a save made by
## --walk-planets --walk-planets-all, then roundtrip_driver.gd flies Rime -> Anvil -> Rime
## with the production launch path (HomewardDirector.launch_planet) and prints a ledger of
## Rime's local crew, money and progress before leaving and right after the return, plus
## Anvil's research list with costs and blockers.
## godot --headless --path . -s res://tools/opus/o066/roundtrip_probe.gd -- --orbit --no-intro --save-dir=NAME [--o066-stay=S]

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		root.add_child((load("res://tools/opus/o066/roundtrip_driver.gd") as GDScript).new())
	return false
