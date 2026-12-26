class_name StreetScene
extends Node3D
## One of the street's small moments (planet/bellford/street_wakes.gd): its props, the few seconds it
## plays, and what stays behind. Built in the spot's own frame, metres, +Y up:
##   pigeons, light   a traffic light's pole, -z out along its arm
##   hydrant          the hydrant's foot, +z the way the water goes
##   tune, cat, shutter  the middle of a window or door, y 0 at that floor, +z out of the wall
##   washing          the seam between two houses, y 0 on the ground, +z out of the wall
## build() makes the finished look (also after a load); play() winds it back and runs the scene.
## Nothing runs while Lumi is far (`near`, set by the director).

const BIRDS: int = 5
const BIRD_K: float = 1.8  # a little larger than the wild ones: they sit high up
const ARM_M: float = 4.2
const FLY_S: float = 2.6
const FLY_GAP_S: float = 0.35
const TUNE_S: float = 7.4
const RED_S: float = 6.0
## Hydrant water: out of the side cap and down to the ground.
const SPOUT := Vector3(0, 0.5, 0.2)
const SPLASH := Vector3(0, 0.02, 1.75)
const DROPS: int = 9

## The moment of the line.
var id: String = ""
var spot: Dictionary = {}
var near: bool = false
var playing: bool = false
## Town-local metres -> this node's: where Lumi and Juno are, set by the director.
var lumi := Vector3(0, 0, 9)
var juno := Vector3.INF
## The Scoopie the traffic light stops (light only).
var waiting: Robot = null
var release_ok: Callable  # func(Robot) -> bool: nobody else holds this robot now

var _t: float = 0.0
var _wait: float = 0.0
var _perched: MultiMesh
var _flying: MultiMesh
var _from := PackedVector3Array()
var _look := PackedFloat32Array()
var _lens: Array[MeshInstance3D] = []
var _hang: Node3D
var _drops: MultiMesh
var _parts: Dictionary = {}
var _mewed: float = 0.0
var _rng := RandomNumberGenerator.new()


static func make(p_id: String, p_spot: Dictionary) -> StreetScene:
	var s := StreetScene.new()
	s.name = "Wake_" + p_id
	s.id = p_id
	s.spot = p_spot
	s.transform = p_spot["xf"]
	s._rng.seed = hash(p_id)
	s.build()
	return s


func _ready() -> void:
	set_process(near or playing)  # here: entering the tree turns it on


func _exit_tree() -> void:
	_release()
	Audio.unhush_music("street_tune")


func build() -> void:
	match id:
		"pigeons": _build_pigeons()
		"hydrant": _build_hydrant()
		"light": _build_light()
		"tune": _build_tune()
		"washing": _build_washing()
		"cat": _build_cat()
		"shutter": _build_shutter()
	for n: Node in find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		g.visibility_range_end = 90.0
		g.visibility_range_end_margin = 8.0


## The point Lumi should have in view.
static func focus(p_id: String) -> Vector3:
	match p_id:
		"pigeons": return Vector3(0, 4.4, -ARM_M * 0.5)
		"light": return Vector3(0, 3.4, -ARM_M * 0.8)
		"hydrant": return Vector3(0, 0.6, 0.6)
		"tune": return Vector3(0, 1.4, 0.4)
		"washing": return Vector3(0, 4.3, 1.0)
		"cat": return Vector3(0, 0.5, 0.8)
	return Vector3(0, 1.4, 0.4)


func play() -> void:
	playing = true
	set_process(true)
	if Settings.reduced_motion:  # it is simply there
		_done_in(2.0)
		return
	match id:
		"pigeons": _play_pigeons()
		"hydrant": _play_hydrant()
		"light": _play_light()
		"tune": _play_tune()
		"washing": _play_washing()
		"cat": _play_cat()
		"shutter": _play_shutter()


func set_near(on: bool) -> void:
	near = on
	set_process(near or playing)


func _done_in(s: float) -> void:
	var tw := create_tween()
	tw.tween_interval(s)
	tw.tween_callback(func() -> void:
		playing = false
		set_process(near))


func _process(delta: float) -> void:
	_t += delta
	match id:
		"hydrant": _run_water()
		"washing": _swing()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	match id:
		"pigeons":
			if not playing:
				_look_round()
		"light":
			if not playing:
				_cycle()
		"cat":
			if not playing:
				_cat_idle()


func _sound(sound: String, at: Vector3, pitch: float = 1.0, db: float = 0.0) -> void:
	Audio.play_at(sound, to_global(at), pitch, db, 0.04, "", 14.0, 45.0)


# --- Animals ------------------------------------------------------------------------------------

## A small batch of one animal, drawn as the wild ones are (fauna/fauna.gd _batch).
func _animals(model: String, n: int, coat: Color = Color.WHITE) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = FaunaModels.mesh(model)
	mm.instance_count = n
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/fauna.gdshader")
	var pal := PackedVector3Array()
	for k: int in 8:
		pal.append(Vector3(coat.r, coat.g, coat.b))
	mat.set_shader_parameter("coats", pal)
	FaunaModels.dress(mat, mm.mesh, model)
	var mi := MultiMeshInstance3D.new()
	mi.name = model
	mi.multimesh = mm
	mi.material_override = mat
	mi.layers = 1 | FaunaRig.LAYER
	mi.custom_aabb = AABB(Vector3(-14, -1, -14), Vector3(28, 14, 28))
	add_child(mi)
	for i: int in n:
		mm.set_instance_color(i, Color.WHITE)
		_put(mm, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
	return mm


func _put(mm: MultiMesh, i: int, xf: Transform3D, phase: float = 0.0, gait: float = 0.0, yaw: float = 0.0, pitch: float = 0.0, tail: float = 0.0) -> void:
	mm.set_instance_transform(i, xf)
	mm.set_instance_custom_data(i, Fauna.pack_custom(phase, gait, yaw, pitch, 0, tail))


func _hide(mm: MultiMesh, i: int) -> void:
	mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))


## Animals look along -z: the turn that points one at `to`.
static func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


# --- 1 Pigeons on the traffic light -------------------------------------------------------------

func _perch(i: int) -> Vector3:
	var k: float = 0.24 + 0.135 * i + (0.03 if i == 3 else 0.0)
	return Vector3(0, lerpf(4.4, 4.55, k) + 0.055, -ARM_M * k)


func _side() -> float:
	return -PI * 0.5 if lumi.x > 0.0 else PI * 0.5


func _build_pigeons() -> void:
	_perched = _animals("pigeon", BIRDS)
	_flying = _animals("pigeon_fly", BIRDS)
	_look.resize(BIRDS)
	for i: int in BIRDS:
		_sit(i, 0.0)


func _sit(i: int, head: float, pitch: float = 0.0) -> void:
	_look[i] = head
	_put(_perched, i, Transform3D(Basis(Vector3.UP, _side() + 0.12 * sin(i * 2.3)).scaled(Vector3.ONE * BIRD_K), _perch(i)), 0.0, 0.0, head, pitch)


func _play_pigeons() -> void:
	_from.clear()
	for i: int in BIRDS:
		_hide(_perched, i)
		_from.append(Vector3(-signf(lumi.x) * (15.0 + i), 9.5 + 0.5 * (i % 3), -ARM_M * 0.5 + (i - 2) * 1.6))
	if juno.is_finite():  # the last one comes over Juno and lets go of something
		_from[BIRDS - 1] = juno + (juno - _perch(BIRDS - 1)) * Vector3(1, 0, 1) * 0.8 + Vector3.UP * 5.5
	var last: float = FLY_GAP_S * (BIRDS + 2)
	var tw := create_tween()
	tw.tween_method(_fly, 0.0, last + FLY_S, last + FLY_S)
	tw.tween_callback(func() -> void:
		for i: int in BIRDS:
			_sit(i, 0.0)
		_sound("coo", _perch(2), 1.0, -4.0))
	for i: int in [2, 0, 4, 1, 3]:  # one after another they turn and look at him
		tw.tween_interval(0.16)
		tw.tween_callback(func() -> void: _sit(i, _head_to(i, lumi), 0.25))
	_done_in(last + FLY_S + 4.0)
	if juno.is_finite():
		var drop := create_tween()
		drop.tween_interval(last + FLY_S * 0.42)
		drop.tween_callback(_drop_button)
	_sound("flutter", Vector3(0, 5, 0), 1.0, -5.0)


func _head_to(i: int, at: Vector3) -> float:
	return clampf(wrapf(_yaw_to(_perch(i), at) - _side(), -PI, PI), -1.3, 1.3)


func _path(i: int, k: float) -> Vector3:
	var to: Vector3 = _perch(i)
	var from: Vector3 = _from[i]
	var e: float = 1.0 - pow(1.0 - k, 1.8)
	var p: Vector3 = from.lerp(to, e)
	p.y = lerpf(from.y, to.y, smoothstep(0.0, 0.85, k)) + sin(k * PI) * 0.5
	return p


func _fly(t: float) -> void:
	for i: int in BIRDS:
		var start: float = FLY_GAP_S * (i if i < BIRDS - 1 else i + 2)
		var k: float = clampf((t - start) / FLY_S, 0.0, 1.0)
		if k <= 0.0:
			continue
		if k >= 1.0:
			if _look[i] != -9.0:
				_look[i] = -9.0
				_hide(_flying, i)
				_put(_perched, i, Transform3D(Basis(Vector3.UP, _side()).scaled(Vector3.ONE * BIRD_K), _perch(i)))
				_sound("flutter", _perch(i), 1.1, -10.0)
			continue
		_look[i] = 0.0
		var p: Vector3 = _path(i, k)
		var way: Vector3 = _path(i, minf(k + 0.03, 1.0)) - p
		var b := Basis.looking_at(way.normalized() if way.length() > 0.001 else Vector3.FORWARD, Vector3.UP)
		b = b * Basis(Vector3.RIGHT, smoothstep(0.75, 1.0, k) * 0.6)  # it brakes with its feet out
		_put(_flying, i, Transform3D(b.scaled(Vector3.ONE * BIRD_K), p), t * lerpf(15.0, 24.0, smoothstep(0.7, 1.0, k)) + i, 0.9, 0.0, 0.0, 0.3)


func _drop_button() -> void:
	var b := MeshInstance3D.new()
	b.mesh = ProcMesh.cyl(0.055, 0.055, 0.018, 14)
	b.material_override = Mats.metal("brass")
	b.position = _path(BIRDS - 1, 0.42)
	add_child(b)
	var to: Vector3 = juno + Vector3.UP * 0.12
	var a: Vector3 = b.position
	var tw := b.create_tween()
	tw.tween_method(func(k: float) -> void:
		b.position = Vector3(lerpf(a.x, to.x, k), lerpf(a.y, to.y, k * k), lerpf(a.z, to.z, k))
		b.rotation = Vector3(k * 9.0, k * 4.0, 0), 0.0, 1.0, 0.75)
	tw.tween_callback(func() -> void: _sound("clink", to, 1.5, -4.0))
	tw.tween_property(b, "position", to + Vector3(0.12, 0.22, 0.05), 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector3.ONE * 0.01, 0.25)
	tw.tween_callback(b.queue_free)


func _look_round() -> void:
	for i: int in BIRDS:
		if _rng.randf() < 0.12:
			var at_him: bool = _rng.randf() < 0.5 and lumi.length() < 16.0
			_sit(i, _head_to(i, lumi) if at_him else _rng.randf_range(-1.1, 1.1), 0.25 if at_him else _rng.randf_range(-0.1, 0.2))


# --- 2 The hydrant ------------------------------------------------------------------------------

func _arc(k: float) -> Vector3:
	var p: Vector3 = SPOUT.lerp(SPLASH, k)
	p.y = SPOUT.y + 0.62 * k - (SPOUT.y - SPLASH.y + 0.62) * k * k
	return p


func _build_hydrant() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 14
	for i: int in rings:
		for s: int in 6:
			for q: Array in [[i, s], [i + 1, s], [i + 1, s + 1], [i, s], [i + 1, s + 1], [i, s + 1]]:
				var k: float = float(q[0]) / rings
				var a: float = TAU * float(q[1]) / 6.0
				var along: Vector3 = (_arc(minf(k + 0.02, 1.0)) - _arc(maxf(k - 0.02, 0.0))).normalized()
				var n: Vector3 = Vector3.RIGHT * cos(a) + along.cross(Vector3.RIGHT) * sin(a)
				st.set_normal(n)
				st.add_vertex(_arc(k) - SPOUT + n * lerpf(0.028, 0.05, k))
	var jet := MeshInstance3D.new()
	jet.name = "Jet"
	jet.mesh = st.commit()
	jet.material_override = Mats.glass(Color(0.72, 0.86, 0.92, 0.5))
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.position = SPOUT
	add_child(jet)
	_parts["jet"] = jet
	_drops = MultiMesh.new()
	_drops.transform_format = MultiMesh.TRANSFORM_3D
	_drops.mesh = ProcMesh.sphere(0.03, 6, 3)
	_drops.instance_count = DROPS * 2
	var dm := MultiMeshInstance3D.new()
	dm.multimesh = _drops
	dm.material_override = Mats.glass(Color(0.85, 0.94, 0.98, 0.8))
	dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dm)
	_parts["drops"] = dm
	var pool := EventProps.puddle(0.75)
	pool.position = SPLASH + Vector3(0, 0.025, 0.1)
	add_child(pool)
	_parts["pool"] = pool
	_perched = _animals("sparrow", 1)
	_parts["bird"] = 1.0
	_run_water()


func _run_water() -> void:
	var jet: Node3D = _parts["jet"]
	var on: float = jet.scale.x if jet.visible else 0.0
	(_parts["drops"] as Node3D).visible = on > 0.9
	if on > 0.9:
		for i: int in DROPS:
			var k: float = fposmod(_t * 1.7 + float(i) / DROPS, 1.0)
			_drops.set_instance_transform(i, Transform3D(Basis.IDENTITY, _arc(k) + Vector3(0.02 * sin(i * 5.0), 0.03, 0)))
			var a: float = i * 2.4  # the splash where it lands
			var s: float = fposmod(_t * 2.6 + i * 0.37, 1.0)
			_drops.set_instance_transform(DROPS + i, Transform3D(Basis.from_scale(Vector3.ONE * (0.8 - 0.6 * s)), SPLASH + Vector3(cos(a) * 0.26 * s, 0.03 + 0.55 * s * (1.0 - s), sin(a) * 0.26 * s)))
	var b: float = _parts["bird"]
	if b <= 0.0:
		_hide(_perched, 0)
		return
	# It bathes: a few seconds of ducking and shaking, then it stands and looks about.
	var c: float = fmod(_t, 7.0)
	var bath: float = 1.0 if c < 3.2 else 0.0
	var at := SPLASH + Vector3(0.34, 0.0, 0.18)
	var land: Vector3 = at + Vector3(1.6, 2.6, -1.4) * (1.0 - b)
	_put(_perched, 0, Transform3D(Basis.from_euler(Vector3(0.22 * bath * sin(_t * 9.0), 1.1 + 0.16 * bath * sin(_t * 31.0), 0)).scaled(Vector3.ONE * 1.5), land), 0.0, 0.0, 0.0 if bath > 0.0 else 0.9 * sin(_t * 0.9), -0.2 * bath)


func _play_hydrant() -> void:
	var jet: Node3D = _parts["jet"]
	var pool: Node3D = _parts["pool"]
	jet.visible = false
	jet.scale = Vector3.ONE * 0.02
	pool.scale = Vector3(0.05, 1, 0.05)
	_parts["bird"] = 0.0
	var tw := create_tween()
	tw.tween_callback(_cough.bind(0.7, 0.62, false))
	tw.tween_interval(1.5)
	tw.tween_callback(_cough.bind(1.0, 1.25, true))
	tw.tween_interval(1.1)
	tw.tween_callback(_cough.bind(1.2, 1.45, true))
	tw.tween_interval(1.3)
	tw.tween_callback(func() -> void:
		jet.visible = true
		_sound("steam", SPOUT, 1.5, -12.0))
	tw.tween_property(jet, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pool, "scale", Vector3.ONE, 2.4).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func() -> void: _sound("chirp", Vector3(1, 2, 1), 1.0, -4.0)).set_delay(0.9)
	tw.parallel().tween_method(func(k: float) -> void: _parts["bird"] = k, 0.01, 1.0, 1.1).set_delay(1.1).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _t = 0.0)
	_done_in(9.0)


## A dry cough of dust, or a sneeze with a few drops in it. The whole hydrant is part of the street's
## mesh and stays put; what comes out does the acting.
func _cough(size: float, pitch: float, wet: bool) -> void:
	var at: Vector3 = to_global(SPOUT + Vector3(0, 0, 0.12))
	_sound("squeak" if wet else "groan", SPOUT, pitch, -8.0 if wet else -14.0)
	_sound("pop", SPOUT, pitch, -8.0)
	Vfx.burst("dust", at, FxPalette.dust(0.55), size)
	if wet:
		Vfx.burst("steam", at, Color(0.85, 0.92, 0.95, 0.5), size * 0.5)


# --- 3 The traffic light ------------------------------------------------------------------------

func _build_light() -> void:
	var inv: Transform3D = (spot["xf"] as Transform3D).affine_inverse()
	var cols: Array[Color] = [Color(1.0, 0.05, 0.03), Color(1.0, 0.5, 0.04), Color(0.06, 0.95, 0.3)]
	var mats: Array = cols.map(func(c: Color) -> StandardMaterial3D: return Mats.lamp(c, 1.3))
	var dome := ProcMesh.sphere(0.115, 12, 6)  # stands out of the dead lens (its face is at -0.19), to show from the side too
	for h: Transform3D in spot["heads"]:
		for k: int in 3:
			var m := EggProps.mesh(dome, mats[k])
			m.transform = inv * h * ProcMesh.xf(Vector3(0, 0.3 - k * 0.3, -0.185), Vector3.ZERO, Vector3(1, 1, 0.6))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
			_lens.append(m)
	_show_light(0)


## 0 red, 1 amber, 2 green over the road, the lower head the other way round; -1 all dark.
func _show_light(k: int) -> void:
	for i: int in _lens.size():
		_lens[i].visible = k >= 0 and i % 3 == (k if i < 3 else [2, 1, 0][k])


func _cycle() -> void:
	var t: float = fmod(_t, 16.0)
	_show_light(0 if t < 7.0 else (2 if t < 14.5 else 1))


func _play_light() -> void:
	_show_light(-1)
	var tw := create_tween()
	for k: int in 3:
		tw.tween_callback(func() -> void:
			_show_light(1)
			_sound("tick", Vector3(0, 3.6, -3.9), 0.8, -4.0))
		tw.tween_interval([0.12, 0.3, 0.5][k])
		tw.tween_callback(_show_light.bind(-1))
		tw.tween_interval(0.28)
	tw.tween_callback(func() -> void:
		_show_light(0)
		_sound("clunk", Vector3(0, 3.6, -3.9), 1.7, -12.0)
		if is_instance_valid(waiting) and waiting.is_physics_processing():
			waiting.set_physics_process(false)
		else:
			waiting = null)
	tw.tween_interval(RED_S)
	tw.tween_callback(func() -> void:
		_show_light(2)
		_sound("ding", Vector3(0, 3.6, -3.9), 1.3, -12.0)
		if is_instance_valid(waiting):
			_sound("beep", to_local(waiting.global_position), 1.2, -10.0)
		_release()
		_t = 7.0)
	_done_in(9.0)


func _release() -> void:
	if waiting != null and is_instance_valid(waiting) and (not release_ok.is_valid() or release_ok.call(waiting)):
		waiting.set_physics_process(true)
	waiting = null


# --- 4 The window with the tune -----------------------------------------------------------------

## The panes of the window (the kit's glass lets no light through): their middle, a hair in front, and size.
func _panes() -> Array:
	var bb: AABB = glass_of(spot["mesh"])
	var c: Vector3 = bb.get_center()
	return [Vector3(c.x - float(spot["x"]), c.y, bb.end.z + 0.006), Vector2(bb.size.x, bb.size.y)]


static func glass_of(m: Mesh) -> AABB:
	var bb := AABB()
	for i: int in m.get_surface_count():
		if "glass" in m.surface_get_material(i).resource_name:
			var v: PackedVector3Array = m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			bb = AABB(v[0], Vector3.ZERO)
			for p: Vector3 in v:
				bb = bb.expand(p)
	return bb


func _build_tune() -> void:
	var panes: Array = _panes()
	var w: float = (panes[1] as Vector2).x
	var h: float = (panes[1] as Vector2).y
	var room := Node3D.new()
	room.position = panes[0]
	add_child(room)
	_parts["room"] = room
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var glow := EggProps.mesh(q, Mats.lamp(Color(1.0, 0.72, 0.38), 0.85))
	room.add_child(glow)
	# The gramophone on the sill, dark against the lamp.
	var dark := EggProps.vc(0.8)
	var ink := Color(0.12, 0.07, 0.05)
	var gram := EggProps.mesh(ProcMesh.merge([
		ProcMesh.part(ProcMesh.box(Vector3(0.36, 0.2, 0.006)), ProcMesh.xf(Vector3(0, -h * 0.5 + 0.1, 0.004)), ink),
		ProcMesh.part(ProcMesh.cyl(0.24, 0.02, 0.4, 14), ProcMesh.xf(Vector3(0.1, -h * 0.5 + 0.38, 0.004), Vector3(0, 0, -38), Vector3(1, 1, 0.01)), ink),
	]), dark)
	room.add_child(gram)
	_parts["gram"] = gram
	for side: float in [-1.0, 1.0]:
		var c := Node3D.new()
		c.position = Vector3(side * w * 0.5, 0, 0.012)
		room.add_child(c)
		var folds: Array = []
		for k: int in 5:
			folds.append(ProcMesh.part(ProcMesh.cyl(w * 0.055, w * 0.055, h, 8), ProcMesh.xf(Vector3(-side * w * 0.05 * (1 + 2 * k), 0, 0), Vector3.ZERO, Vector3(1, 1, 0.2)), Color(0.42, 0.13, 0.1) if k % 2 == 0 else Color(0.34, 0.1, 0.08)))
		var cloth := EggProps.mesh(ProcMesh.merge(folds), _curtain())
		cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.add_child(cloth)
		_parts["curtain%d" % int(side)] = c


## The lamp behind shows through it.
static var _curtain_mat: StandardMaterial3D
static func _curtain() -> StandardMaterial3D:
	if _curtain_mat == null:
		_curtain_mat = StandardMaterial3D.new()
		_curtain_mat.vertex_color_use_as_albedo = true
		_curtain_mat.roughness = 0.9
		_curtain_mat.emission_enabled = true
		_curtain_mat.emission = Color(0.85, 0.3, 0.14)
		_curtain_mat.emission_energy_multiplier = 0.16
	return _curtain_mat


func _play_tune() -> void:
	var room: Node3D = _parts["room"]
	var gram: Node3D = _parts["gram"]
	var left: Node3D = _parts["curtain-1"]
	var right: Node3D = _parts["curtain1"]
	left.scale.x = 0.14
	right.scale.x = 0.14
	room.visible = false
	var player := AudioStreamPlayer3D.new()
	player.bus = "Jukebox"  # the Music slider, without the hush it asks for
	player.unit_size = 9.0
	player.max_distance = 60.0
	player.volume_db = -2.0
	player.pitch_scale = 0.92  # an old spring
	player.position = Vector3(0, 1.2, 0.3)
	player.stream = StorySfx.music_box()
	add_child(player)
	var tw := create_tween()
	for on: bool in [true, false, true]:
		tw.tween_callback(func() -> void: room.visible = on)
		tw.tween_interval(0.16)
	tw.tween_callback(func() -> void:
		_sound("click", Vector3(0, 1.2, 0.2), 0.8, -6.0)
		Audio.hush_music("street_tune")
		player.play())
	for k: int in 8:  # it nods along
		tw.tween_property(gram, "rotation:z", 0.05 if k % 2 == 0 else -0.05, TUNE_S / 8.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(gram, "rotation:z", 0.0, 0.1)
	tw.tween_property(player, "volume_db", -40.0, 0.7)
	tw.parallel().tween_property(left, "scale:x", 1.0, 0.8).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(right, "scale:x", 1.0, 0.8).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_callback(func() -> void: _sound("sweep", Vector3(0, 1.2, 0.2), 1.4, -14.0))
	tw.tween_callback(func() -> void:
		player.queue_free()
		Audio.unhush_music("street_tune"))
	_done_in(TUNE_S + 3.0)


# --- 5 The washing line -------------------------------------------------------------------------

const LINE_Y: float = 4.75  # over the shops' awnings
const LINE_Z: float = 0.95
const LINE_M: float = 2.7

func _build_washing() -> void:
	var steel: StandardMaterial3D = Mats.metal("dark_steel")
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * LINE_M, LINE_Y, 0)
		add_child(arm)
		arm.add_child(EggProps.strut(Vector3.ZERO, Vector3(0, 0, LINE_Z + 0.06), 0.022, steel))
		arm.add_child(EggProps.strut(Vector3(0, -0.45, 0), Vector3(0, -0.02, LINE_Z * 0.7), 0.014, steel))
		arm.add_child(EggProps.mesh(ProcMesh.cyl(0.07, 0.07, 0.03, 12), steel, Vector3(0, 0, LINE_Z), Vector3(90, 0, 0)))
		_parts["arm%d" % int(side)] = arm
	var line := Node3D.new()
	line.position = Vector3(0, LINE_Y + 0.03, LINE_Z)
	line.scale.x = LINE_M * 2.0
	line.add_child(EggProps.mesh(ProcMesh.cyl(0.009, 0.009, 1.0, 5), EggProps.vc(0.9), Vector3.ZERO, Vector3(0, 0, 90)))
	add_child(line)
	_parts["line"] = line
	_hang = Node3D.new()
	_hang.position = Vector3(0, LINE_Y + 0.03, LINE_Z)
	add_child(_hang)
	for i: int in WASH.size():
		var m := EggProps.mesh(_wash(WASH[i]), EggProps.vc(0.92))
		m.position.x = WASH_X[i]
		_hang.add_child(m)


const WASH: Array[String] = ["sheet", "shirt", "sock", "trousers", "towel"]
const WASH_X: Array[float] = [-1.85, -0.85, -0.1, 0.65, 1.7]

static func _wash(kind: String) -> ArrayMesh:
	var p: Array = []
	var box := func(size: Vector3, pos: Vector3, col: Color, roll: float = 0.0) -> void:
		p.append(ProcMesh.part(ProcMesh.box(size), ProcMesh.xf(pos, Vector3(0, 0, roll)), col))
	var peg := Color(0.78, 0.6, 0.36)
	match kind:
		"sheet":
			for k: int in 4:  # soft folds
				box.call(Vector3(0.27, 0.95, 0.03), Vector3(-0.39 + k * 0.26, -0.48, 0.012 * (k % 2)), Color(0.66, 0.64, 0.57) if k % 2 == 0 else Color(0.6, 0.59, 0.53))
			box.call(Vector3(1.05, 0.05, 0.045), Vector3(0, -0.9, 0.006), Color(0.42, 0.55, 0.62))
		"shirt":
			var c := Color(0.25, 0.37, 0.48)
			box.call(Vector3(0.46, 0.62, 0.05), Vector3(0, -0.36, 0), c)
			box.call(Vector3(0.17, 0.42, 0.05), Vector3(-0.31, -0.27, 0), c.darkened(0.1), -24.0)
			box.call(Vector3(0.17, 0.42, 0.05), Vector3(0.31, -0.27, 0), c.darkened(0.1), 24.0)
			box.call(Vector3(0.03, 0.58, 0.056), Vector3(0, -0.37, 0), c.lightened(0.35))
			box.call(Vector3(0.18, 0.06, 0.06), Vector3(0, -0.05, 0), c.lightened(0.2))
		"sock":  # the odd one: long, striped, alone
			for k: int in 6:
				p.append(ProcMesh.part(ProcMesh.cyl(0.075, 0.075, 0.09, 10), ProcMesh.xf(Vector3(0, -0.05 - k * 0.09, 0), Vector3.ZERO, Vector3(1, 1, 0.55)), Color(0.83, 0.24, 0.22) if k % 2 == 0 else Color(0.93, 0.89, 0.78)))
			p.append(ProcMesh.part(ProcMesh.capsule(0.078, 0.31), ProcMesh.xf(Vector3(0.09, -0.59, 0), Vector3(0, 0, 80), Vector3(1, 1, 0.55)), Color(0.83, 0.24, 0.22)))
		"trousers":
			var t := Color(0.45, 0.38, 0.28)
			box.call(Vector3(0.44, 0.2, 0.05), Vector3(0, -0.11, 0), t)
			box.call(Vector3(0.19, 0.72, 0.05), Vector3(-0.125, -0.53, 0), t, -3.0)
			box.call(Vector3(0.19, 0.72, 0.05), Vector3(0.125, -0.53, 0), t.darkened(0.08), 3.0)
			box.call(Vector3(0.46, 0.05, 0.056), Vector3(0, -0.03, 0), t.darkened(0.35))
		_:
			box.call(Vector3(0.5, 0.66, 0.035), Vector3(0, -0.34, 0), Color(0.62, 0.44, 0.18))
			for y: float in [-0.5, -0.58]:
				box.call(Vector3(0.506, 0.035, 0.041), Vector3(0, y, 0), Color(0.93, 0.89, 0.78))
	for x: float in ([0.0] if kind == "sock" else [-0.17, 0.17]):
		box.call(Vector3(0.025, 0.1, 0.07), Vector3(x, 0.0, 0), peg)
	return ProcMesh.merge(p)


func _swing() -> void:
	if Settings.reduced_motion:
		return
	for i: int in _hang.get_child_count():
		(_hang.get_child(i) as Node3D).rotation.x = 0.07 * sin(_t * 1.5 + i * 0.9) + 0.03 * sin(_t * 3.7 + i)


func _play_washing() -> void:
	var line: Node3D = _parts["line"]
	line.scale.x = 0.02
	line.position.x = -LINE_M
	var tw := create_tween()
	for side: int in [-1, 1]:  # the two arms fold out of the wall
		var arm: Node3D = _parts["arm%d" % side]
		arm.rotation.y = side * PI * 0.48
		tw.parallel().tween_property(arm, "rotation:y", 0.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sound("squeak", Vector3(0, LINE_Y, 1), 0.7, -8.0)
	tw.tween_property(line, "scale:x", LINE_M * 2.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(line, "position:x", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	for i: int in range(WASH.size() - 1, -1, -1):  # the last to come out hangs farthest along
		var m: Node3D = _hang.get_child(i)
		m.position.x = -LINE_M + 0.05
		m.scale = Vector3.ONE * 0.01
		var late: float = 1.7 + 0.62 * (WASH.size() - 1 - i) + (0.5 if i < 2 else 0.0)
		if WASH[i] == "sock":  # it takes its time
			late = 1.7 + 0.62 * 4 + 1.0
		var go := create_tween()
		go.tween_interval(late)
		go.tween_property(m, "scale", Vector3.ONE, 0.25)
		go.parallel().tween_property(m, "position:x", WASH_X[i], 0.9 if WASH[i] != "sock" else 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		go.parallel().tween_callback(func() -> void: _sound("squeak", Vector3(0, LINE_Y, 1), 1.0 + 0.1 * i, -16.0))
	_done_in(8.0)


# --- 6 The cat on the doorstep ------------------------------------------------------------------

const CAT_COAT := Color(0.88, 0.54, 0.24)
const CAT_K: float = 1.5

## Where he settles: on a mat at the door, or on a bench.
var _seat := Vector3(0, 0.045, 0.52)

func _build_cat() -> void:
	for m: String in ["cat_stand", "cat_sit", "cat_curl"]:
		_parts[m] = _animals(m, 1, CAT_COAT)
	if spot.has("bench"):
		_seat = Vector3(0.3, 0.47, -0.02)
		_curl()
		return
	var mat_col := Color(0.36, 0.26, 0.16)
	add_child(EggProps.mesh(ProcMesh.merge([
		ProcMesh.part(ProcMesh.box(Vector3(0.95, 0.035, 0.6)), ProcMesh.xf(Vector3.ZERO), mat_col),
		ProcMesh.part(ProcMesh.box(Vector3(0.83, 0.038, 0.48)), ProcMesh.xf(Vector3(0, 0.0005, 0)), mat_col.lightened(0.12)),
	]), EggProps.vc(0.95), Vector3(0, 0.025, 0.52)))
	_curl()
	# He is not moving for a robot.
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var ball := CylinderShape3D.new()
	ball.radius = 0.28
	ball.height = 0.5
	cs.shape = ball
	cs.position = _seat + Vector3(0, 0.25, 0)
	body.add_child(cs)
	add_child(body)
	_parts["solid"] = cs


func _curl() -> void:
	_cat("cat_curl", _seat, 0.6, 0.0)


func _cat(pose: String, at: Vector3, yaw: float, head: float, gait: float = 0.0, tail: float = 0.25, pitch: float = 0.0) -> void:
	for m: String in ["cat_stand", "cat_sit", "cat_curl"]:
		if m == pose:
			_put(_parts[m], 0, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * CAT_K), at), _t * 11.0, gait, head, pitch, tail)
		elif _parts.get("pose", "") != pose:
			_hide(_parts[m], 0)
	_parts["pose"] = pose


func _play_cat() -> void:
	var solid: CollisionShape3D = _parts.get("solid")
	if solid:
		solid.disabled = true
	var tw := create_tween()
	if spot.has("bench"):  # out from under the bench, and up
		var hole := Vector3(0.3, 0.02, -0.1)
		var kerb := Vector3(0.3, 0.02, 1.0)
		_cat("cat_stand", hole, PI, 0.0)
		_sound("meow", hole, 1.05, -3.0)
		tw.tween_interval(1.2)
		tw.tween_method(func(k: float) -> void: _cat("cat_stand", hole.lerp(kerb, k), PI, 0.5 * sin(k * 7.0), 0.45, 0.5), 0.0, 1.0, 1.5)
		tw.tween_method(func(k: float) -> void: _cat("cat_stand", kerb, PI + k * PI, 0.0, 0.4, 0.5), 0.0, 1.0, 0.6)
		tw.tween_interval(0.3)
		_leap(tw, kerb, _seat, 0.0, 0.55)
	else:  # down from the ledge over the door
		var ledge := Vector3(1.5, 3.12, 0.22)
		var land := Vector3(1.25, 0.03, 1.5)
		_cat("cat_sit", ledge, PI, 0.0)
		_sound("meow", ledge, 1.05, -3.0)
		tw.tween_interval(1.3)
		_leap(tw, ledge, land, PI + 0.2, 0.65)
		tw.tween_interval(0.35)
		tw.tween_method(func(k: float) -> void: _cat("cat_stand", land.lerp(_seat, k), _yaw_to(land, _seat), 0.3 * sin(_t * 2.0), 0.45, 0.5), 0.0, 1.0, 1.7)
	# Once round, a look at the robot, and down.
	tw.tween_method(func(k: float) -> void: _cat("cat_stand", _seat, k * TAU * 0.9, 0.0, 0.4, 0.5), 0.0, 1.0, 1.1)
	tw.tween_callback(_cat_sit_up)
	tw.tween_interval(1.6)
	tw.tween_callback(func() -> void: _sound("mew", _seat, 0.95, -6.0))
	tw.tween_interval(1.2)
	tw.tween_callback(_curl)
	_done_in(9.0)


func _leap(tw: Tween, from: Vector3, to: Vector3, yaw: float, secs: float) -> void:
	tw.tween_method(func(k: float) -> void:
		var p: Vector3 = from.lerp(to, k)
		p.y = lerpf(from.y, to.y, k * k if to.y < from.y else k) + (0.25 if to.y < from.y else 0.35) * sin(k * PI)
		_cat("cat_stand", p, yaw, 0.0, 0.5, 0.6), 0.0, 1.0, secs)
	tw.tween_callback(func() -> void: _sound("thud", to, 1.8, -14.0))


func _cat_sit_up() -> void:
	_cat("cat_sit", _seat, PI, clampf(wrapf(_yaw_to(_seat, lumi) - PI, -PI, PI), -1.3, 1.3), 0.0, 0.5, 0.35)


## Lumi close by: he sits up, looks at him, and stays exactly where he is.
func _cat_idle() -> void:
	var d: float = Vector2(lumi.x - _seat.x, lumi.z - _seat.z).length()
	var solid: CollisionShape3D = _parts.get("solid")
	if solid and solid.disabled and d > 1.2:
		solid.disabled = false
	if d < 2.6:
		_cat_sit_up()
		if _t > _mewed:
			_mewed = _t + 25.0
			_sound("mew", _seat, 0.9, -7.0)
	elif d > 3.2 and _parts.get("pose", "") != "cat_curl":
		_curl()


# --- 7 The shop that opens ----------------------------------------------------------------------

## The closed shutter over a shop window: slats in one piece, y 0 its lower edge, 1 x 1 m.
static var _slats: ArrayMesh
static func slats() -> ArrayMesh:
	if _slats == null:
		var p: Array = []
		for k: int in 12:
			p.append(ProcMesh.part(ProcMesh.box(Vector3(1.0, 1.0 / 12.0 - 0.012, 0.03)), ProcMesh.xf(Vector3(0, (k + 0.5) / 12.0, 0), Vector3(-9, 0, 0)), Color(0.42, 0.47, 0.46) if k % 2 == 0 else Color(0.39, 0.44, 0.43)))
		p.append(ProcMesh.part(ProcMesh.box(Vector3(1.0, 1.0, 0.01)), ProcMesh.xf(Vector3(0, 0.5, -0.012)), Color(0.2, 0.23, 0.23)))
		_slats = ProcMesh.merge(p)
	return _slats


static func shutter_xf(box: Rect2) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(box.size.x + 0.1, box.size.y + 0.04, 1.0)), Vector3(0, box.position.y - 0.02, 0.235))


## The box it rolls into, and the rails (closed shops have these too).
static func shutter_box(box: Rect2) -> ArrayMesh:
	var top: float = box.end.y
	var grey := Color(0.3, 0.34, 0.34)
	var p: Array = [ProcMesh.part(ProcMesh.box(Vector3(box.size.x + 0.26, 0.26, 0.26)), ProcMesh.xf(Vector3(0, top + 0.13, 0.13)), grey)]
	for side: float in [-1.0, 1.0]:
		p.append(ProcMesh.part(ProcMesh.box(Vector3(0.06, box.size.y + 0.04, 0.09)), ProcMesh.xf(Vector3(side * (box.size.x * 0.5 + 0.08), box.position.y + box.size.y * 0.5 - 0.02, 0.19)), grey.darkened(0.15)))
	return ProcMesh.merge(p)


func _build_shutter() -> void:
	var box: Rect2 = spot["box"]
	var roll := EggProps.mesh(slats(), EggProps.vc(0.55, 0.3))
	roll.transform = shutter_xf(box)
	add_child(roll)
	_parts["roll"] = roll
	add_child(EggProps.mesh(shutter_box(box), EggProps.vc(0.55, 0.3)))
	var panes: Array = _panes()
	var q := QuadMesh.new()
	q.size = panes[1]
	add_child(EggProps.mesh(q, Mats.lamp(Color(1.0, 0.76, 0.45), 0.6), panes[0]))
	# The sign on two strings in the window.
	var words: Dictionary = StreetWakes.cfg().get("sign", {})
	var sign := Node3D.new()
	sign.position = Vector3(0, box.end.y - 0.12, 0.18)  # behind the slats
	add_child(sign)
	var w: float = minf(1.3, box.size.x - 0.1)
	sign.add_child(EggProps.mesh(ProcMesh.merge([
		ProcMesh.part(ProcMesh.box(Vector3(w, 0.6, 0.03)), ProcMesh.xf(Vector3(0, -0.62, 0)), Color(0.2, 0.28, 0.24)),
		ProcMesh.part(ProcMesh.box(Vector3(w - 0.06, 0.54, 0.034)), ProcMesh.xf(Vector3(0, -0.62, 0)), Color(0.9, 0.86, 0.74)),
		ProcMesh.part(ProcMesh.cyl(0.006, 0.006, 0.36, 4), ProcMesh.xf(Vector3(-w * 0.35, -0.16, 0)), Color(0.3, 0.25, 0.2)),
		ProcMesh.part(ProcMesh.cyl(0.006, 0.006, 0.36, 4), ProcMesh.xf(Vector3(w * 0.35, -0.16, 0)), Color(0.3, 0.25, 0.2)),
	]), EggProps.vc(0.8)))
	for row: int in 2:
		var l := EggProps.label(tr(str(words.get(["label", "text"][row], ""))), 40 if row == 0 else 52, Color(0.5, 0.16, 0.12) if row == 0 else Color(0.13, 0.22, 0.18), Vector3(0, -0.5 if row == 0 else -0.71, 0.021))
		var wide: float = ThemeDB.fallback_font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size
		l.pixel_size *= minf(1.0, (w - 0.14) / maxf(wide, 0.01))
		sign.add_child(l)
	_parts["sign"] = sign
	_roll_to(1.0)


## 0 shut, 1 rolled up into its box.
func _roll_to(k: float) -> void:
	var box: Rect2 = spot["box"]
	var roll: Node3D = _parts["roll"]
	var xf := shutter_xf(box)
	var tall: float = xf.basis.y.y
	roll.visible = k < 0.97
	roll.scale.y = tall * maxf(1.0 - k, 0.02)
	roll.position.y = xf.origin.y + tall * minf(k, 0.98)


func _play_shutter() -> void:
	var sign: Node3D = _parts["sign"]
	_roll_to(0.0)
	var tw := create_tween()
	_sound("clunk", Vector3(0, 1.0, 0.3), 1.2, -8.0)
	tw.tween_method(_roll_to, 0.0, 0.12, 0.25)
	tw.tween_interval(0.9)  # stuck, for a moment
	tw.tween_callback(func() -> void: _sound("clunk", Vector3(0, 1.0, 0.3), 0.9, -6.0))
	tw.tween_method(func(k: float) -> void:
		var was: int = int(_t * 9.0 - 0.3)
		if was != int(_parts.get("rattle", -1)):
			_parts["rattle"] = was
			_sound("tick", Vector3(0, 1.4, 0.3), 0.7 + 0.5 * k, -9.0)
		_roll_to(k), 0.12, 1.0, 2.2).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: _sound("thunk", Vector3(0, 2.4, 0.3), 1.2, -8.0))
	for a: float in [0.16, -0.12, 0.08, -0.04, 0.0]:
		tw.tween_property(sign, "rotation:z", a, 0.3).set_trans(Tween.TRANS_SINE)
	_done_in(8.0)
