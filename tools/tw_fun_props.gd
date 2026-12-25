extends Node3D
## Dev: looks at Tidewell's small props close up, without the globe (about 20 s).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 res://tools/tw_fun_props.tscn -- --props=fun_x_props.gd --out=/tmp/x.png
## The script (in planet/planets/tidewell/) needs `static func board() -> Array` : [[Node3D, "label"]..];
## they stand in rows on sand, y = 0 on the ground. `--props-gap=M`, `--props-row=N`, `--props-night`,
## `--props-only=LABEL` one of them, close.

const DIR: String = "res://planet/planets/tidewell/"


func _ready() -> void:
	var night: bool = DevHooks.has("props-night")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#10202c") if night else Color("#a9c4cf")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#a9c4cf")
	env.environment.ambient_light_energy = 0.15 if night else 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 0.12 if night else 1.3
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(200, 200)
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color("#b9a883")
	sand.roughness = 1.0
	ground.material_override = sand
	add_child(ground)
	var gap: float = DevHooks.get_f("props-gap", 2.4)
	var row: int = int(DevHooks.get_f("props-row", 5))
	var only: String = DevHooks.get_s("props-only", "")
	var all: Array = (load(DIR + DevHooks.get_s("props", "")) as GDScript).call("board")
	if only != "":
		all = all.filter(func(e: Array) -> bool: return str(e[1]) == only)
		row = 1
	var rows: int = ceili(all.size() / float(row))
	for i: int in all.size():
		var n: Node3D = all[i][0]
		add_child(n)
		n.position = Vector3((i % row - (mini(row, all.size()) - 1) * 0.5) * gap, 0, (i / row) * gap)
		var tag := Label3D.new()
		tag.text = str(all[i][1])
		tag.font_size = 40
		tag.pixel_size = 0.0022 * gap
		tag.position = n.position + Vector3(0, 0.03, gap * 0.45)
		tag.rotation_degrees.x = -70
		add_child(tag)
	var cam := Camera3D.new()
	cam.fov = 42.0
	add_child(cam)
	var mid := Vector3(0, gap * 0.15, (rows - 1) * gap * 0.5)
	var away: float = maxf(mini(row, all.size()) * gap * 0.72, rows * gap * 1.05) + gap * 0.6
	cam.look_at_from_position(mid + Vector3(away * 0.12, away * 0.55, away * 0.95), mid)
	cam.make_current()
	for k: int in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(DevHooks.get_s("out", "/tmp/props.png"))
	get_tree().quit()
