extends WakeAct
## The landmark's light comes on and its beam goes slowly round, over the base and the land or sea
## beyond. A lighthouse shines through the two ring lenses of its own optic, which turns with the
## light; on any other landmark a searchlight comes up at the top, and stays there, dark, afterwards.
## opts: "turns" rounds, "round_s" seconds a round, "reach" m (0: from the height), "spread" degrees
## from its middle to its edge, "land" how far out it meets the ground (landmark heights), "color",
## "power", "from" degrees from the view where it starts (a searchlight).

const STAYS: bool = true
const WakeGround := preload("res://planet/sites/wake/wake_ground.gd")
const WakeSpots := preload("res://planet/sites/wake/wake_spots.gd")
const SHADER: Shader = preload("res://planet/sites/wake/wake_beam.gdshader")
const RISE_S: float = 0.9      # the searchlight comes up
const ON_S: float = 1.3        # the lamp warms up, and at the end cools down
const STAND_M: float = 1.25    # the searchlight's lens over its foot, at least
const MOST_POLE_M: float = 6.5 # and at most: it looks over the landmark's top (a windpump's wheel)
const OPTIC_YAW: float = -0.5  # HubLandmarks' lighthouse: where its first lens stands on the optic
const OPTIC_UP: float = 1.3    # the lenses' middle over the optic's foot

var _own: bool = true          # the landmark is a lighthouse, with a lamp of its own
var _turn := Node3D.new()      # turns round the landmark's up, at the lamp
var _head: Node3D
var _tilt: Node3D               # the drum in its yoke
var _pole: MeshInstance3D
var _stand := STAND_M
var _ready_t: float = -1.0     # its time starts once it knows where to stand
var _lens: MeshInstance3D
var _optic: HubLandmarkNode    # a lighthouse, whose lenses turn with the light
var _beams: Array[MeshInstance3D] = []
var _mat: ShaderMaterial
var _glow: OmniLight3D
var _from: float = 0.0
var _spread: float = 0.1
var _near: float = 0.45
var _turns: float = 1.0
var _round_s: float = 6.0
var _lift: float = 0.0


func begin() -> void:
	_turns = float(opt("turns", 1.0))
	_round_s = float(opt("round_s", 6.0))
	await _make_head()
	if not is_inside_tree():
		return
	_ready_t = t
	_make_beam()
	_lift = 0.0 if _own else RISE_S
	if _optic:  # from where its lenses stand now
		var l: Vector3 = Basis(Vector3.UP, float(_optic.get("_angle")) + OPTIC_YAW).z
		var w: Vector3 = global_basis.inverse() * (_optic.global_basis * l)
		_from = atan2(-w.x, -w.z)
		_pose(0.0)
		return
	# It starts on the far side, so the first thing seen is the beam coming round, not at the eye.
	var eye: Vector3 = lumi.global_position if lumi else pad()
	if moment and moment.get("view"):
		eye = (moment.get("view") as WakeView)._at.origin
	var to_eye: Vector3 = global_basis.inverse() * (eye - global_position)
	_from = atan2(-to_eye.x, -to_eye.z) + deg_to_rad(float(opt("from", 150.0)))
	_pose(0.0)
	_raise(0.0)
	if not sound("wake_searchlight", _turn.global_position, 1.0, -8.0):
		sound("servo", _turn.global_position, 0.7, -10.0)


func rest() -> void:
	await _make_head()
	if is_inside_tree() and not _own:
		_turn.rotation.y = deg_to_rad(38.0)
		_tilt.rotation.x = deg_to_rad(-6.0)


func seconds() -> float:
	return maxf(_ready_t, 0.0) + _lift + _turns * _round_s


func done() -> bool:
	return _ready_t >= 0.0 and t >= seconds()


## The pole slides out of its sleeve and carries the head up.
func _raise(k: float) -> void:
	var h: float = lerpf(0.75, _stand, k)
	_head.position.y = h - _stand
	_pole.scale.y = maxf(h - 0.62, 0.05)


func step(_dt: float) -> void:
	if _ready_t < 0.0:
		return
	var now: float = t - _ready_t
	if _head and now < RISE_S + 0.2:
		_raise(smoothstep(0.0, RISE_S, now))
	var s: float = now - _lift
	if s < 0.0:
		return
	if s - _dt <= 0.0:
		if not sound("wake_beam", _turn.global_position, 1.0, -6.0):
			sound("hydraulic", _turn.global_position, 0.55, -13.0)
	var all: float = _turns * _round_s
	var k: float = smoothstep(0.0, ON_S, s) * (1.0 - smoothstep(all - ON_S, all, s))
	_pose(s)
	_mat.set_shader_parameter("power", k * float(opt("power", 1.0)))
	var glare: float = 0.0
	for b: MeshInstance3D in _beams:
		b.visible = k > 0.001
		glare = maxf(glare, _in_eye(b))
	_mat.set_shader_parameter("glare", glare)
	_glow.light_energy = 1.6 * k
	if _lens:
		(_lens.material_override as ShaderMaterial).set_shader_parameter("powered", k)
	if done():
		for b: MeshInstance3D in _beams:
			b.queue_free()
		_beams.clear()
		_glow.queue_free()


## How far the camera is into a beam, 0..1: the haze is kept thin there, so its passing is no flash.
func _in_eye(b: MeshInstance3D) -> float:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	var q: Vector3 = b.global_transform.affine_inverse() * cam.global_position
	if q.z > 0.0:
		return 0.0
	return 1.0 - smoothstep(0.5, 1.8, Vector2(q.x, q.y).length() / (_near - q.z * _spread))


## The drive picks up speed and slows down again; it does not start with a jerk.
func _pose(s: float) -> void:
	var all: float = _turns * _round_s
	var ease_s: float = minf(1.6, all * 0.3)
	var way: float
	if s < ease_s:
		way = s * s / (2.0 * ease_s)
	elif s < all - ease_s:
		way = s - ease_s * 0.5
	else:
		way = all - ease_s - pow(maxf(all - s, 0.0), 2.0) / (2.0 * ease_s)
	_turn.rotation.y = _from + TAU * _turns * way / (all - ease_s)
	if _optic:
		var w: Vector3 = _optic.global_basis.inverse() * -_turn.global_basis.z
		_optic.set("_angle", atan2(w.x, w.z) - OPTIC_YAW)


func _make_head() -> void:
	var p: SitePrefab = purpose.sm.prefab(site)
	if p:
		for n: Node in p.find_children("*", "HubLandmarkNode", true, false):
			if (n as HubLandmarkNode).kind == "lighthouse":
				_optic = n as HubLandmarkNode
	_own = _optic != null and _optic.data != null
	add_child(_turn)
	if _own:
		_near = 0.85
		_turn.global_position = _optic.to_global(_optic.data.spin_at + Vector3(0, OPTIC_UP, 0))
		return
	await _find_roost()
	if not is_inside_tree():
		return
	_head = Node3D.new()
	_turn.add_child(_head)
	_build_searchlight()


## The landmark's highest sturdy ledge with nothing over it, turning parts included, and a pole that
## lifts the light over the top.
func _find_roost() -> void:
	var spots := WakeSpots.new()
	add_child(spots)
	await spots.scan(self, false)
	if not is_inside_tree():
		return
	var best := Vector3(0, spots.high, 0)
	var score: float = -INF
	for q: Vector3 in spots.ledges:
		var h: float = _pole_for(spots.high, q)
		var s: float = q.y - Vector2(q.x, q.z).length() * 0.6
		if s <= score:
			continue
		var clear: bool = true
		for k: int in 7:
			clear = clear and not spots._swept(q + Vector3(0, (h + 0.6) * k / 6.0, 0))
		if clear and spots.clear_way(q + Vector3(0, h + 0.7, 0), q + Vector3(0, 0.15, 0), false):
			score = s
			best = q
	_stand = _pole_for(spots.high, best)
	_turn.global_position = spots.frame * (best + Vector3(0, _stand, 0))
	spots.queue_free()


static func _pole_for(high: float, q: Vector3) -> float:
	return clampf(high - q.y + 0.6, STAND_M, MOST_POLE_M)


func _build_searchlight() -> void:
	var f := KitMesh.Builder.new(770, {}, "repaired")
	f.cyl("dark_steel", 0.4, 0.1, KitMesh.xf(Vector3(0, -_stand - 0.03, 0)), 0.03, 16)
	f.cyl("paint:#3a3f44", 0.17, 0.55, KitMesh.xf(Vector3(0, -_stand + 0.05, 0)), 0.03, 14)
	f.cyl("steel", 0.2, 0.06, KitMesh.xf(Vector3(0, -_stand + 0.54, 0)), 0.02, 14)
	for k: int in 3:
		var c := Vector3(cos(TAU * k / 3.0), 0, sin(TAU * k / 3.0))
		f.rod("steel", c * 0.34 + Vector3(0, -_stand + 0.05, 0), c * 0.14 + Vector3(0, -_stand + 0.5, 0), 0.03, 6)
	_turn.add_child(KitMesh.instance(f, "repaired", true))
	var pb := KitMesh.Builder.new(773, {}, "repaired")
	pb.cyl("paint:#d6d1c4", 0.095, 1.0, Transform3D.IDENTITY, 0.02, 14)
	_pole = KitMesh.instance(pb, "repaired", true)
	_pole.position.y = -_stand
	_pole.scale.y = _stand - 0.62
	_turn.add_child(_pole)
	var b := KitMesh.Builder.new(771, {}, "repaired")
	# Turntable and a yoke; the lens looks along -z, its middle at the origin.
	var y := KitMesh.Builder.new(776, {}, "repaired")
	y.cyl("steel", 0.3, 0.1, KitMesh.xf(Vector3(0, -0.72, 0)), 0.03, 16)
	y.box("paint:#c98a2b", Vector3(1.28, 0.1, 0.26), KitMesh.xf(Vector3(0, -0.6, 0)), 0.03)
	for x: float in [-1.0, 1.0]:
		y.box("paint:#c98a2b", Vector3(0.09, 0.78, 0.24), KitMesh.xf(Vector3(x * 0.61, -0.26, 0)), 0.03)
		y.cyl("dark_steel", 0.1, 0.12, KitMesh.xf(Vector3(x * 0.6 - 0.06, 0, 0), Vector3(0, 0, -90)), 0.02, 12)
	var tilt: Transform3D = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, 0.42))  # y up becomes -z
	var drum := PackedVector3Array([Vector3(0, -0.06, 0), Vector3(0.26, -0.04, 0), Vector3(0.44, 0.1, 0), Vector3(0.5, 0.26, 0), Vector3(0.5, 0.8, 1), Vector3(0.56, 0.8, 1), Vector3(0.56, 0.9, 1), Vector3(0.47, 0.9, 1), Vector3(0.45, 0.76, 0), Vector3(0, 0.74, 0)])
	b.add("paint:#d6d1c4", KitMesh.lathe(drum, 24), tilt)
	for k: int in 3:
		b.cyl("dark_steel", 0.525, 0.035, tilt * KitMesh.xf(Vector3(0, 0.34 + k * 0.1, 0)), 0.01, 24)
	for k: int in 3:  # the guard over the glass
		b.rod("dark_steel", tilt * Vector3(-0.5 * cos((k - 1) * 0.6), 0.9, 0.5 * sin((k - 1) * 0.6)), tilt * Vector3(0.5 * cos((k - 1) * 0.6), 0.9, 0.5 * sin((k - 1) * 0.6)), 0.013, 5)
	b.box("dark_steel", Vector3(0.3, 0.14, 0.36), KitMesh.xf(Vector3(0, 0.52, 0.1)), 0.03)
	b.tube("rubber", PackedVector3Array([Vector3(0.12, -0.08, 0.46), Vector3(0.2, -0.3, 0.62), Vector3(0.16, -0.6, 0.46), Vector3(0.1, -0.78, 0.2)]), 0.03, 6)
	_head.add_child(KitMesh.instance(y, "repaired", true))
	_tilt = Node3D.new()
	_head.add_child(_tilt)
	_tilt.add_child(KitMesh.instance(b, "repaired", true))
	var g := KitMesh.Builder.new(772, {}, "repaired")
	g.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.745, 0), Vector3(0.44, 0.745, 0), Vector3(0.36, 0.81, 0), Vector3(0.2, 0.85, 0), Vector3(0, 0.865, 0)]), 24), tilt)
	_lens = KitMesh.instance(g, "repaired", false)
	var m: ShaderMaterial = KitMat.trim_vc(false).duplicate() as ShaderMaterial
	_lens.material_override = m
	_tilt.add_child(_lens)
	for part: Node in _turn.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).visibility_range_end = 180.0


func _make_beam() -> void:
	var high: float = maxf((_turn.global_position - WakeGround.middle(self)).dot(up), 4.0)
	var reach: float = float(opt("reach", 0.0))
	if reach <= 0.0:
		reach = clampf(high * 5.0, 55.0, 110.0)
	_spread = tan(deg_to_rad(float(opt("spread", 6.0))))
	# Down to the ground a way out, the planet's bend included, so its light is seen to land.
	var d: float = minf(high * float(opt("land", 2.3)), reach * 0.6)
	var dip: float = atan((high + d * d / (2.0 * foot.length())) / d)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var day: float = sky.daylight if sky else 0.0
	_mat.set_shader_parameter("near_r", _near)
	_mat.set_shader_parameter("spread", _spread)
	_mat.set_shader_parameter("reach", reach)
	_mat.set_shader_parameter("haze", lerpf(0.26, 0.22, day))
	_mat.set_shader_parameter("surface", lerpf(1.7, 0.4, day))
	_mat.set_shader_parameter("color", Color(str(opt("color", "ffcf8c"))))
	_mat.set_shader_parameter("power", 0.0)
	_mat.render_priority = 20
	var cone: ArrayMesh = _cone(_near, _near + _spread * reach, reach)
	for k: int in (2 if _own else 1):
		var b := MeshInstance3D.new()
		b.mesh = cone
		b.material_override = _mat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.set_meta("no_collide", true)
		b.basis = Basis(Vector3.UP, PI * k) * Basis(Vector3.RIGHT, -dip)
		b.position = b.basis * Vector3(0, 0, -1.3 if _own else -0.4)  # it leaves the lens
		b.visible = false
		_turn.add_child(b)
		_beams.append(b)
	if _tilt:
		_tilt.rotation.x = -dip
	_glow = OmniLight3D.new()
	_glow.light_color = Color(str(opt("color", "ffcf8c")))
	_glow.omni_range = 7.0
	_glow.light_energy = 0.0
	_glow.shadow_enabled = false
	_glow.position = Vector3(0, 0.2, 0.0 if _own else -1.0)
	_turn.add_child(_glow)


## A closed cone along -z, a touch wider than the light so its flat sides do not cut it.
static func _cone(r0: float, r1: float, l: float) -> ArrayMesh:
	const N: int = 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide: float = 1.02 / cos(PI / N)
	for i: int in N:
		var a := Vector3(cos(TAU * i / N), sin(TAU * i / N), 0) * wide
		var b := Vector3(cos(TAU * (i + 1) / N), sin(TAU * (i + 1) / N), 0) * wide
		var far := Vector3(0, 0, -l)
		for v: Vector3 in [b * r1 + far, a * r1 + far, a * r0, b * r0, b * r1 + far, a * r0, a * r1 + far, b * r1 + far, far, b * r0, a * r0, Vector3.ZERO]:
			st.add_vertex(v)
	return st.commit()
