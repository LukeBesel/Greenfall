extends SceneTree
## Dev, drawn: does any flat card on a robot (its light on the ground, its contact shade) show its square? Each
## kind at each level is drawn from above with and without each card, in thick air and on a see-through picture
## (as the Locker, the shop and the Bot Bay show robots). Along a card's edge the two pictures must be the same.
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/bot_square.gd -- --fresh [--square-out=DIR]
##   (and once with --rendering-driver vulkan)
## [square] lines, exit 1 when a square shows.

const PX := 320
const SPAN := 4.4
const MOST := 3  # of 255

var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _view(clear: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = clear
	vp.size = Vector2i(PX, PX)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR if clear else Environment.BG_COLOR
	env.background_color = Color(0.2, 0.2, 0.2)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	if not clear:
		env.fog_enabled = true
		env.fog_light_color = Color(0.75, 0.8, 0.85)
		env.fog_density = 0.06
		env.volumetric_fog_enabled = str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "forward_plus"
		env.volumetric_fog_density = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	if not clear:
		var floor_ := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(12, 12)
		floor_.mesh = pm
		floor_.position.y = -0.3
		vp.add_child(floor_)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SPAN
	cam.far = 30.0
	cam.position = Vector3(0, 9, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	vp.add_child(cam)
	root.add_child(vp)
	return vp


func _shot(vp: SubViewport) -> Image:
	for k: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _run() -> void:
	for k: int in 3:
		await process_frame
	var hooks := root.get_node("DevHooks")
	var out: String = hooks.call("get_s", "square-out", "")
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	var visual: GDScript = load("res://robots/robot_visual.gd")
	var views := [_view(false), _view(true)]
	for t: Dictionary in root.get_node("Economy").robot_cfg["types"]:
		for look: String in ["salvage", "restored", "modern", "hover"]:
			for v: int in 2:
				var vp: SubViewport = views[v]
				var bot: Node3D = visual.new()
				bot.set("_lod_t", INF)
				vp.add_child(bot)
				bot.call("build", str(t["id"]), look)
				bot.process_mode = Node.PROCESS_MODE_DISABLED
				var cards: Array = _cards(bot)
				if cards.is_empty():
					vp.remove_child(bot)
					bot.queue_free()
					continue
				var with := await _shot(vp)
				var worst := 0
				var at := Vector2i.ZERO
				for c: MeshInstance3D in cards:  # one card away at a time
					var worn := c.material_override
					c.material_override = _clear()
					var bare := await _shot(vp)
					c.material_override = worn
					var half: Vector2 = (c.mesh as PlaneMesh).size * 0.495
					for k: int in 80:
						var s := -1.0 + 2.0 * float(k % 20) / 19.0
						var p: Vector2 = [Vector2(s, 1), Vector2(s, -1), Vector2(1, s), Vector2(-1, s)][k / 20] * half
						var w := c.global_transform * Vector3(p.x, 0, p.y)
						var q := Vector2i((Vector2(w.x, w.z) / SPAN + Vector2(0.5, 0.5)) * PX)
						if not Rect2i(0, 0, PX, PX).has_point(q):
							continue
						var a := with.get_pixelv(q)
						var b := bare.get_pixelv(q)
						var d := int(maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a))) * 255.0)
						if d > worst:
							worst = d
							at = q
				var name := "%s %s %s" % [t["id"], look, ["in thick air", "on a clear picture"][v]]
				if worst > MOST:
					_bad += 1
				print("[square] %s: %d cards, %d of 255 at an edge %s%s" % [name, cards.size(), worst, at, "  SQUARE" if worst > MOST else ""])
				if out != "":
					var shown := with
					if v == 1:  # as a panel shows it
						shown = Image.create(PX, PX, false, Image.FORMAT_RGBA8)
						shown.fill(Color(0.1, 0.22, 0.27))
						shown.blend_rect(with, Rect2i(0, 0, PX, PX), Vector2i.ZERO)
					shown.save_png("%s/%s_%s_%s.png" % [out, t["id"], look, ["air", "clear"][v]])
				vp.remove_child(bot)
				bot.queue_free()
	print("[square] %s" % ("%d SQUARES SHOW" % _bad if _bad > 0 else "PASS: no robot shows a square"))
	quit(1 if _bad > 0 else 0)


func _cards(bot: Node3D) -> Array:
	return bot.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh is PlaneMesh)


func _clear() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0, 0, 0, 0)
	return m
