extends SceneTree
## O197 probe (dev only, never in startup). Boots the real game; driver.gd then, after every
## compulsory checklist step and each Verdance card step, saves, switches the input device with a
## real input event, Continues (SaveManager.load_game + reload_in_memory + slice.tscn, the path
## CradleMode uses) and checks the step, the card's key badge and the device's binding.
## XDG_*=... godot --headless --path . -s res://tools/opus/o197/probe.gd -- --fresh --orbit --no-intro --save-dir=o197

var _n := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 1 and "--o197-seed" in OS.get_cmdline_user_args():
		# The hand-planting game (data/plants.json player_planting true), so FirstSeed exists.
		var ag: GDScript = load("res://plants/auto_grow.gd")
		ag.set("force", 0)
	if _n == 30:
		var d: Node = (load("res://tools/opus/o197/driver.gd") as GDScript).new()
		d.name = "O197Driver"
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(d)
	return false
