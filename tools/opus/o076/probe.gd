extends SceneTree
## O076 probe (dev only, never in startup). Boots the real game, then driver.gd beats the
## current objective while an unrelated screen is open and checks the card, beam, outline and
## WREN on close. godot --headless --path . -s res://tools/opus/o076/probe.gd -- --fresh --orbit
## --no-intro --glim-music --o076-screens=none,bench,bay,open_codex,open_radio,open_globe,pause
## [--o076-mode=complete|clean] [--o076-hold=4]

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 30:
		var d: Node = (load("res://tools/opus/o076/driver.gd") as GDScript).new()
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(d)
	return false
