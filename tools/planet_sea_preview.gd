extends Node3D
## [light] Dev: Verdance from orbit (ui/planet_globe.gd, art/shaders/planet_verdance.gdshader) at
## restoration 0, 0.5 and 1, to look at the sea's colours. Top row as in the game, bottom row with
## the cloud layer hidden so the sea shows.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tools/planet_sea_preview.tscn -- --out=/abs/file.png

var _frames: int = 0


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.006, 0.014)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.position = Vector3(0, 0, 11.5)
	cam.make_current()
	for row: int in 2:
		for k: int in 3:
			var g := PlanetGlobe.new()
			add_child(g)
			g.position = Vector3((k - 1) * 3.4, 1.7 - row * 3.4, 0)
			g.radius = 1.45
			g.spin_scale = 0.0
			g.setup("verdance", [0.0, 0.5, 1.0][k])
			if row == 1 and g._clouds:
				g._clouds.visible = false


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 40:
		var out: String = DevHooks.get_s("out", "screenshots/planet_sea.png")
		DevHooks.save_viewport(out)
		get_tree().quit()
