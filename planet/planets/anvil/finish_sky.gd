extends RefCounted
## [anvil-finish] What is in Anvil's sky once it is clear (finish_scene.gd): the other four worlds as
## this save has them (Homeward.stored_pct), each a picture of the game's own globe (ui/planet_globe.gd)
## taken once while the set is built, and two skeins of cranes (fauna's own model and shader).
## Numbers: finish.json.

const WORLD: Shader = preload("res://planet/planets/anvil/finish_world.gdshader")
const BIRD: Shader = preload("res://art/shaders/fauna.gdshader")
const AWAY_M: float = 2900.0
## The globe's picture is this many of its radii across (Ochre's and Rime's rings fit in it).
const FRAME_R: float = 6.2
const PICTURE_PX: int = 512
## Frames each picture is drawn before it is kept.
const SHOOT_FRAMES: int = 4

var film: AnvilFinish
## [{id, node, mat, dir (site), view}]
var worlds: Array[Dictionary] = []
var _flocks: Array[MultiMeshInstance3D] = []
var _shown: float = 0.0


func _init(f: AnvilFinish) -> void:
	film = f


func steps() -> Array[Callable]:
	var out: Array[Callable] = []
	if film.sky_director:
		for w: Dictionary in (film.cfg["worlds"] as Dictionary)["list"]:
			out.append(_world.bind(w))
	out.append(_birds)
	return out


## How green world `id` is in this save (the preview may say).
func restored(id: String) -> float:
	var said: Dictionary = film.opts.get("worlds", {})
	return float(said[id]) if said.has(id) else clampf(Homeward.stored_pct(Homeward.planet_index(id)), 0.0, 1.0)


func _world(w: Dictionary) -> void:
	var vp := SubViewport.new()
	vp.name = "World_" + str(w["id"])
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i.ONE * (PICTURE_PX / 2 if film.low else PICTURE_PX)
	var rehearsal: bool = bool(film.opts.get("rehearsal", false))
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if rehearsal else SubViewport.UPDATE_ALWAYS
	film.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	vp.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = FRAME_R
	cam.position = Vector3(0.0, 0.0, 10.0)
	vp.add_child(cam)
	cam.current = true
	var g := PlanetGlobe.new()
	g.spin_scale = 0.0
	vp.add_child(g)
	g.setup(str(w["id"]), restored(str(w["id"])))
	g.set_lod(1 if film.low else 2)
	# Lit from the left like the land under it, most of its face in the light.
	g.set_sun_dirs(Vector3(-0.62, 0.12, 0.78), Vector3(-0.45, 0.2, 0.87))
	var m := ShaderMaterial.new()
	m.shader = WORLD
	m.render_priority = -10  # right on the sky, under the lid
	m.set_shader_parameter("globe", vp.get_texture())
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0 * AWAY_M * tan(deg_to_rad(float(w["size"]) * 0.5)) * FRAME_R * 0.5
	var mi := MeshInstance3D.new()
	mi.name = "Sky_" + str(w["id"])
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.site().add_child(mi)
	worlds.append({"id": w["id"], "node": mi, "mat": m, "dir": film.toward(float(w["dir"][0]), float(w["dir"][1])), "view": vp, "left": 0 if rehearsal else SHOOT_FRAMES})


## Called every drawn frame: the pictures are taken once, then their little worlds are put away.
func settle() -> void:
	for w: Dictionary in worlds:
		if int(w["left"]) <= 0:
			continue
		w["left"] = int(w["left"]) - 1
		if int(w["left"]) == 0:
			var vp: SubViewport = w["view"]
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			for c: Node in vp.get_children():
				c.queue_free()
			(w["node"] as Node3D).visible = _shown > 0.002


func _birds() -> void:
	var c: Dictionary = film.cfg["birds"]
	for f: Array in c["flocks"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true  # the Compatibility renderer reads custom data wrongly without them
		mm.use_custom_data = true
		mm.mesh = FaunaModels.mesh("crane_fly")
		mm.instance_count = int(f[4])
		for i: int in mm.instance_count:
			mm.set_instance_color(i, Color.WHITE)
		var m := ShaderMaterial.new()
		m.shader = BIRD
		var white := PackedVector3Array()
		white.resize(8)
		white.fill(Vector3.ONE)
		m.set_shader_parameter("coats", white)
		FaunaModels.dress(m, mm.mesh)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Cranes%d" % _flocks.size()
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-200, 0, -200), Vector3(400, 120, 400))
		film.site().add_child(mi)
		_flocks.append(mi)


func apply(t: float) -> void:
	var c: Dictionary = film.cfg["worlds"]
	var up: float = smoothstep(float(c["show"][0]), float(c["show"][1]), t)
	var show: float = lerpf(float(c["early"]), 1.0, up) * float(c["bright"])
	if t < float(film.shot_start(AnvilFinish.SHOTS.size() - 1)):
		show = 0.0
	_shown = show
	for w: Dictionary in worlds:
		var mi: MeshInstance3D = w["node"]
		# Drawn (as nothing) while its picture is taken, so its shader is ready when its hour comes.
		mi.visible = show > 0.002 or int(w["left"]) > 0
		(w["mat"] as ShaderMaterial).set_shader_parameter("show", show)
		if mi.visible:
			var eye: Vector3 = film.site().global_transform.affine_inverse() * film.camera.global_position
			var dir: Vector3 = w["dir"]
			mi.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), eye + dir * AWAY_M)
	for k: int in _flocks.size():
		_fly(_flocks[k], (film.cfg["birds"] as Dictionary)["flocks"][k], t, k)


## A skein: two ragged arms behind the first bird, each beating in its own time, gliding now and then.
func _fly(mi: MultiMeshInstance3D, f: Array, t: float, k: int) -> void:
	mi.visible = t > float(f[0]) and t < float(f[1])
	if not mi.visible:
		return
	var a := Vector3(f[2][0], f[2][1], f[2][2])
	var b := Vector3(f[3][0], f[3][1], f[3][2])
	var u: float = (t - float(f[0])) / (float(f[1]) - float(f[0]))
	var dir: Vector3 = (b - a).normalized()
	var side: Vector3 = dir.cross(Vector3.UP).normalized()
	var s: float = float((film.cfg["birds"] as Dictionary)["scale"])
	var turn: Basis = Basis.looking_at(dir, Vector3.UP).scaled(Vector3.ONE * s)
	for i: int in int(f[4]):
		var arm: float = 1.0 if i % 2 == 1 else -1.0
		var back: int = int((i + 1) / 2.0)
		var own: float = float(i) * 1.9 + k
		var at: Vector3 = a.lerp(b, u) - dir * back * 3.4 + side * arm * back * 2.9 + Vector3.UP * (sin(t * 0.8 + own) * 0.5 - back * 0.25)
		mi.multimesh.set_instance_transform(i, Transform3D(turn, at))
		var beat: float = 0.42 * (0.55 + 0.45 * sin(t * 0.55 + own))
		mi.multimesh.set_instance_custom_data(i, _pack(t * 5.2 + own, beat))


## The rig's four numbers (fauna/fauna.gd pack_custom): wing phase, beat, head straight on, no coat tint.
static func _pack(phase: float, beat: float) -> Color:
	return Color(fmod(phase, TAU * 64.0), beat, 100.0 + 0.396, 0.35)
