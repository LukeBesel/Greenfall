extends Node3D
## Dev: quick look at the models of one of Anvil's small surprises on flat ground, without the game:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##       res://planet/planets/anvil/fun/fun_preview.tscn -- --fun-look=PART --fun-shot=/abs/FILE.png
##   --fun-gap=M    metres between two of them (default 3)
##   --fun-cols=N   in a row (default 6)
##   --fun-only=A,B  only these
##   --fun-night=1   dusk, to judge lights
## The part's script has: static func looks() -> Dictionary  (name -> Node3D).

func _ready() -> void:
	var night: bool = DevHooks.get_f("fun-night", 0.0) > 0.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.08, 0.1) if night else Color(0.6, 0.55, 0.52)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.45, 0.6) if night else Color(0.85, 0.82, 0.8)
	env.ambient_light_energy = 0.35 if night else 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_color = Color(1.0, 0.93, 0.84)
	sun.light_energy = 0.12 if night else 1.5
	sun.shadow_enabled = true
	add_child(sun)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	floor_.mesh = plane
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.42, 0.26, 0.18)
	floor_.material_override = soil
	add_child(floor_)
	var script: GDScript = load("res://planet/planets/anvil/fun/%s.gd" % DevHooks.get_s("fun-look", "")) as GDScript
	var looks: Dictionary = script.call("looks")
	var only: PackedStringArray = DevHooks.get_s("fun-only", "").split(",", false)
	var names: Array = looks.keys().filter(func(n: String) -> bool: return only.is_empty() or n in only)
	var cols: int = mini(int(DevHooks.get_f("fun-cols", 6.0)), names.size())
	var gap: float = DevHooks.get_f("fun-gap", 3.0)
	var rows: int = ceili(names.size() / float(cols))
	for k: int in names.size():
		var node: Node3D = looks[names[k]]
		add_child(node)
		@warning_ignore("integer_division")
		node.position = Vector3((k % cols - (cols - 1) * 0.5) * gap, 0, (k / cols - (rows - 1) * 0.5) * gap)
		var tag := Label3D.new()
		tag.text = names[k]
		tag.font_size = 40
		tag.pixel_size = 0.004 * gap / 3.0
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = node.position + Vector3(0, 0.12, gap * 0.42)
		add_child(tag)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 42.0
	var wide: float = maxf(cols * gap / 1.55, rows * gap * 1.05)
	cam.look_at_from_position(Vector3(0, wide * 0.72 + 0.6, wide * 1.12 + 0.8), Vector3(0, gap * 0.14, 0))
	cam.make_current()
	for k: int in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DevHooks.save_viewport(DevHooks.get_s("fun-shot", "/tmp/fun.png"))
	get_tree().quit()
