extends Node
## [g7] Dev: renders the picture of each thing a screen sells (workbench builds, robots, Lumi for
## her upgrades) from the real model, lit like the world (a warm key, a cool fill), on a clear
## background: ui/pictures/<id>.png. The screens show these (ui/item_picture.gd), so the game
## pays nothing at run time and a headless run builds no meshes for them.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##     res://tools/item_pictures.tscn -- --fresh [--only=id,id] [--out=res://ui/pictures]
## Run it again after a model changes. An id whose model cannot be built is reported and skipped
## (the screen keeps its icon).

const SIZE := Vector2i(512, 384)


func _ready() -> void:
	_run.call_deferred()


## id -> the model (a Node3D, not yet in a tree). Yard things come from the same factories the
## yard uses.
func _make(id: String) -> Node3D:
	match id:
		"signal_tower":
			var m: MeshInstance3D = ((YardArt.signal_tower(1) as Dictionary)["kit"] as YardArt.Kit).mi(0.15)
			YardArt.set_powered(m, true)
			return m
		"locker":
			var lk: MeshInstance3D = YardArt.locker().mi(0.12, "Locker")
			YardArt.set_powered(lk, true)
			return lk
		"bot_bay":
			var root := Node3D.new()
			root.add_child(YardArt.bot_bay_pad().mi(0.15))
			var bb: MeshInstance3D = YardArt.bot_bay().mi(0.15)
			root.add_child(bb)
			YardArt.set_powered(bb, true)
			return root
		"composter":
			var cp: Dictionary = YardArt.composter()
			var c := Node3D.new()
			c.add_child((cp["body"] as YardArt.Kit).mi(0.2))
			for pair: Array in [["drum", Vector3(1.0, 1.1, 0)], ["head", Vector3(1.0, 1.15, -0.55)]]:
				var part: MeshInstance3D = (cp[pair[0]] as YardArt.Kit).mi(0.2)
				part.position = pair[1]
				c.add_child(part)
			return c
		"radio":
			var st: MeshInstance3D = YardArt.radio_stand().mi(0.15)
			YardArt.set_powered(st, true)
			return st
		"generator":
			return YardArt.generator().mi(0.15)
		"lamps":
			var lamp: MeshInstance3D = YardArt.street_lamp().mi(0.15)
			YardArt.set_powered(lamp, true)
			return lamp
		"nursery":
			var n := Node3D.new()
			var g: MeshInstance3D = YardArt.nursery(Vector2(5.0, 3.4)).mi(0.15)
			n.add_child(g)
			YardArt.set_powered(g, true)
			n.add_child(YardArt.nursery_grass(Vector2(5.0, 3.4)))
			return n
		"air_scrubber":
			var su: MeshInstance3D = YardArt.scrubber().mi(0.15)
			YardArt.set_powered(su, true)
			return su
		"bot_fabricator":
			return FabricatorModel.new()
		"conveyor":
			var cv := Conveyor.new()
			cv.process_mode = Node.PROCESS_MODE_DISABLED
			return cv
		"auto_baler":
			var ab := AutoBaler.new()
			ab.process_mode = Node.PROCESS_MODE_DISABLED
			return ab
		"recycler":
			var rc := Recycler.new()
			rc.process_mode = Node.PROCESS_MODE_DISABLED
			return rc
		"lumi":
			return PatchModel.new()
	if id in ["scoopie", "haulbug", "seedling", "drip", "skimmer", "multibot"]:
		var rv := RobotVisual.new()
		rv.build(id, "salvage")
		return rv
	return null


const IDS: Array[String] = ["lumi", "signal_tower", "bot_bay", "locker", "composter", "radio", "generator", "lamps", "nursery",
	"air_scrubber", "bot_fabricator", "conveyor", "auto_baler", "recycler", "scoopie", "haulbug", "seedling", "drip", "skimmer", "multibot"]


func _run() -> void:
	var out: String = DevHooks.get_s("out", "res://ui/pictures")
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var made: int = 0
	for id: String in IDS:
		if not only.is_empty() and not (id in only):
			continue
		var model: Node3D = _make(id)
		if model == null:
			print("[pictures] %s: no model" % id)
			continue
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = SIZE * 2
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#8fa0b8")  # the sky's cool fill (docs/ART_DIRECTION.md 5)
		env.ambient_light_energy = 0.55
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		var key := DirectionalLight3D.new()
		key.light_color = Color("#fff0d8")  # the day's warm key, about 35 degrees up
		key.light_energy = 1.35
		key.rotation_degrees = Vector3(-35, 40, 0)
		key.shadow_enabled = true
		vp.add_child(key)
		vp.add_child(model)
		if model is FabricatorModel:
			# Face the open bay. Its side panels hide the builder from the usual angle.
			key.light_energy = 0.72
			env.tonemap_exposure = 0.8
			model.set_level(2)
			model.set_building(true)
			model.set_process(false)
		await get_tree().process_frame
		await get_tree().process_frame
		var box: AABB = _bounds(model)
		var cam := Camera3D.new()
		cam.fov = 30.0
		vp.add_child(cam)
		var c: Vector3 = box.get_center()
		var r: float = maxf(box.size.length() * 0.5, 0.2)
		var dist: float = r / tan(deg_to_rad(cam.fov * 0.5)) * 1.08
		var dir: Vector3 = Vector3(0.62, 0.36, 0.7).normalized()
		if model is RobotVisual:
			# Crew faces point toward -Z. Keep the eyes visible in every shop thumbnail.
			key.rotation_degrees = Vector3(-35, 165, 0)
			env.ambient_light_energy = 0.85
			dir = Vector3(0.44, 0.32, -1.0).normalized()
			dist *= 0.9
		if model is FabricatorModel:
			dir = Vector3(-0.28, 0.23, 1.0).normalized()
			dist *= 0.81
		cam.look_at_from_position(c + dir * dist, c, Vector3.UP)
		cam.current = true
		for i: int in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = vp.get_texture().get_image()
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		var path: String = "%s/%s.png" % [out, id]
		img.save_png(ProjectSettings.globalize_path(path))
		print("[pictures] %s -> %s  (model %.1f x %.1f x %.1f m)" % [id, path, box.size.x, box.size.y, box.size.z])
		made += 1
		vp.queue_free()
		await get_tree().process_frame
	print("[pictures] done: %d" % made)
	get_tree().quit(0)


## The model's box in its viewport's world (every visible mesh under it).
func _bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	for n: Node in [root] + root.find_children("*", "VisualInstance3D", true, false):
		var vi := n as VisualInstance3D
		if vi == null or not vi.is_visible_in_tree() or vi is Light3D:
			continue
		var b: AABB = vi.global_transform * vi.get_aabb()
		if b.size.length() < 0.001 or b.size.length() > 60.0:
			continue
		if b.size.y < 0.04 and maxf(b.size.x, b.size.z) > 0.8:
			vi.visible = false  # a flat shadow / glow plate on the ground: black on a clear picture
			continue
		box = b if first else box.merge(b)
		first = false
	return box if not first else AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
