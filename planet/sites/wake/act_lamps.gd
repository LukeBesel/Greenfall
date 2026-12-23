extends WakeAct
## The base's own lamps and windows come on one after another, outward from the landmark, each with
## the tick of its switch. One lamp in view is late: it tries, thinks about it, and comes on last.
## It starts with everything dark, so give it "when": 0. A town whose street lamps are still earned
## block by block (StreetPower) keeps them dark; there, lanterns on crooks stand up round the
## landmark, and stay.
## opts: "wait" s in the dark, "run" s for the wave, "far" m at most, "lanterns" (-1: as needed),
## "late" false for no late lamp.

const STAYS: bool = true
const WakeGround := preload("res://planet/sites/wake/wake_ground.gd")
const SHADER: Shader = preload("res://planet/sites/wake/wake_lamp.gdshader")
const TRIM: String = "res://art/kit/kit_trim.gdshader"
const SASH: String = "res://art/kit/sash.gdshader"
const HALO_FADE_S: float = 1.1
const FEW: int = 5             # fewer working lamps than this: lanterns
const LANTERNS: int = 9
const REAL_LIGHTS: int = 4     # of the lanterns, how many also light the ground
const TICK_S: float = 0.09     # ticks nearer than this to each other are one
const LATE_AFTER_S: float = 0.35
const LATE_R: float = 1.3
## The late lamp: [seconds, level], eased between. It comes up, sinks back, thinks, tries again.
const LATE: Array = [[0.0, 0.0], [0.22, 0.42], [0.55, 0.0], [0.95, 0.0], [1.1, 0.2], [1.4, 0.0], [2.05, 0.0], [2.2, 1.2], [2.6, 1.0]]
const HANG := Vector3(0.0, 1.62, -0.42)   # where a lantern's flame is, from its foot
const CROOKS: Array[float] = [24.0, -31.0, 62.0, -70.0, 8.0, 98.0, -104.0, 43.0, -50.0, 80.0, -86.0, 118.0, -12.0, -125.0]

var _mid := Vector3.ZERO
var _wait: float = 0.6
var _run: float = 2.3
var _far: float = 10.0
var _of: Node                          # the base's content the lamps were read from
var _skins: Array[Dictionary] = []     # {"node", "i" (-1: material_override), "was", "mine"}
var _mats: Array[ShaderMaterial] = []
var _lamps: Array[Dictionary] = []     # {"at", "d", "light", "e", "on"}, nearest first
var _halo: Array[Sprite3D] = []  # the light the damp air holds round each lamp, one a lamp
var _halo_a: float = 0.7
var _late: int = -1
var _tick_t: float = -1.0
var _tried: int = 0
var _late_done: bool = false


func begin() -> void:
	_wait = float(opt("wait", 0.6))
	_run = float(opt("run", 2.3))
	_mid = WakeGround.middle(self)
	_read()


func rest() -> void:
	_mid = WakeGround.middle(self)
	# The base's bodies are in the physics world a moment after it is built.
	for k: int in 3:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	var p: SitePrefab = purpose.sm.prefab(site)
	if p and p.content:
		_put_lanterns(_lantern_count(p.content, FEW))


func seconds() -> float:
	return _wait + _run + (LATE_AFTER_S + float((LATE[-1] as Array)[0]) if _late >= 0 else 0.6) + HALO_FADE_S


func step(dt: float) -> void:
	_read()
	var k: float = clampf((t - _wait) / _run, 0.0, 1.0)
	var front: float = -1.0 if t < _wait else lerpf(0.0, _far + 1.5, k * (0.72 + 0.28 * k))
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("front", front)
	_tick_t += dt
	for i: int in _lamps.size():
		var l: Dictionary = _lamps[i]
		if i == _late or front < float(l["d"]):
			continue
		if float(l["on"]) < 0.0:
			l["on"] = 0.0
			if _tick_t >= TICK_S:
				_tick_t = 0.0
				if not sound("wake_lamp", l["at"], randf_range(0.92, 1.1), -5.0):
					sound("tick", l["at"], randf_range(0.7, 0.9), -4.0)
		l["on"] = float(l["on"]) + dt
		var s: float = l["on"]
		_light(l, smoothstep(0.0, 0.12, s) * (1.0 + 0.3 * exp(-s * 3.0)))
		_show_halo(i, smoothstep(0.0, 0.12, s) * (0.6 + 0.5 * exp(-s * 1.6)))
	if _late >= 0 and k >= 1.0:
		_step_late(t - _wait - _run - LATE_AFTER_S)
	if done():
		_give_back()
		_drop_halo()


func _step_late(s: float) -> void:
	if s < 0.0:
		return
	var level: float = float((LATE[-1] as Array)[1])
	for i: int in LATE.size() - 1:
		if s < float(LATE[i + 1][0]):
			level = lerpf(float(LATE[i][1]), float(LATE[i + 1][1]), smoothstep(float(LATE[i][0]), float(LATE[i + 1][0]), s))
			break
	var l: Dictionary = _lamps[_late]
	_light(l, level)
	_show_halo(_late, level * 1.1)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("late_k", level)
	if (_tried == 0) or (_tried == 1 and s > float(LATE[3][0])):
		_tried += 1
		if not sound("wake_lamp_tries", l["at"], 1.0 if _tried == 1 else 0.86, -6.0):
			sound("tick", l["at"], 0.6 if _tried == 1 else 0.5, -3.0)
	elif not _late_done and s > float(LATE[6][0]):
		_late_done = true
		if not sound("wake_lamp_late", l["at"], 1.0, -3.0):
			sound("clunk", l["at"], 1.7, -9.0)


func _light(l: Dictionary, k: float) -> void:
	if is_instance_valid(l["light"]):
		(l["light"] as Light3D).light_energy = float(l["e"]) * k


## The glow goes again at the end: a lamp that stays lit has only its own.
func _show_halo(i: int, k: float) -> void:
	if i >= _halo.size():
		return
	var a: float = k * _halo_a * (1.0 - smoothstep(seconds() - HALO_FADE_S, seconds(), t))
	_halo[i].visible = a > 0.005
	_halo[i].modulate.a = minf(a, 1.0)


## A soft dot at each lamp, a little nearer the eye than its lamp head and larger far off, so the
## wave is seen across the base also by day.
func _make_halo() -> void:
	_drop_halo()
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	_halo_a = lerpf(0.85, 0.7, sky.daylight if sky else 0.0)
	var eye: Vector3 = _eye().origin
	for l: Dictionary in _lamps:
		var at: Vector3 = l["at"]
		var s := Sprite3D.new()
		s.texture = _dot()
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.pixel_size = (1.0 + at.distance_to(eye) * 0.022) / 64.0
		s.modulate = Color(1.0, 0.76, 0.45, 0.0)
		s.visible = false
		add_child(s)
		s.global_position = at + (eye - at).normalized() * 0.4
		_halo.append(s)


func _drop_halo() -> void:
	for s: Sprite3D in _halo:
		s.queue_free()
	_halo.clear()


static func _dot() -> Texture2D:
	return KitMesh.cached("wake_halo", func() -> Resource:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.1, 0.22, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.36), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		return tex) as Texture2D


## Where the moment is watched from.
func _eye() -> Transform3D:
	if moment and moment.get("view"):
		return (moment.get("view") as WakeView)._at
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam.global_transform if cam else Transform3D.IDENTITY


func _exit_tree() -> void:
	_give_back()


# --- The base's own lamps -------------------------------------------------------------------------

## Reads the lamps and darkens them. Again when the base was built anew (some are, at a new level).
func _read() -> void:
	var p: SitePrefab = purpose.sm.prefab(site)
	if p == null or not p.is_built or p.content == null or p.content == _of:
		return
	_give_back()
	_of = p.content
	_lamps.clear()
	_mats.clear()
	var most: float = float(opt("far", 70.0))
	for n: Node in p.find_children("*", "OmniLight3D", true, false):
		var o := n as OmniLight3D
		if o.is_visible_in_tree() and o.light_energy > 0.05 and not _landmarks_own(o) and _off(o.global_position) < most:
			_lamps.append({"at": o.global_position, "d": _off(o.global_position), "light": o, "e": o.light_energy, "on": -1.0})
	_put_lanterns(_lantern_count(_of, FEW))
	_lamps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	_far = 12.0
	for l: Dictionary in _lamps:
		_light(l, 0.0)
		_far = maxf(_far, float(l["d"]))
	_far = minf(_far, most)
	_late = _pick_late() if bool(opt("late", true)) else -1
	_make_halo()
	var made: Dictionary = {}   # the kit's material -> its stand-in
	for n: Node in p.find_children("*", "MeshInstance3D", true, false):
		_skin(n as MeshInstance3D, made)
	for c: Node in get_children():
		if c is MeshInstance3D:
			_skin(c as MeshInstance3D, made)


func _off(at: Vector3) -> float:
	return (at - _mid).slide(up).length()


## The landmark brings its own lights up by itself (hub_landmark_node.gd).
static func _landmarks_own(n: Node) -> bool:
	var a: Node = n.get_parent()
	while a and not (a is SitePrefab):
		if a is HubLandmarkNode:
			return true
		a = a.get_parent()
	return false


func _skin(mi: MeshInstance3D, made: Dictionary) -> void:
	if mi.mesh == null or not mi.is_visible_in_tree() or _landmarks_own(mi):
		return
	if mi.material_override:
		var one: ShaderMaterial = _stand_in(mi.material_override, made)
		if one:
			_skins.append({"node": mi, "i": -1, "was": mi.material_override, "mine": one})
			mi.material_override = one
		return
	for i: int in mi.mesh.get_surface_count():
		var own: ShaderMaterial = _stand_in(mi.get_active_material(i), made)
		if own:
			_skins.append({"node": mi, "i": i, "was": mi.get_surface_override_material(i), "mine": own})
			mi.set_surface_override_material(i, own)


func _stand_in(m: Material, made: Dictionary) -> ShaderMaterial:
	if m == null:
		return null
	if made.has(m):
		return made[m]
	var out: ShaderMaterial = null
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var sm := m as ShaderMaterial
		var path: String = sm.shader.resource_path
		if path == TRIM and float(sm.get_shader_parameter("powered")) > 0.5:
			out = _new_mat(0)
			var e: Variant = sm.get_shader_parameter("energy")
			out.set_shader_parameter("energy", e if e != null else 2.2)
		elif path == SASH and bool(sm.get_shader_parameter("powered")):
			out = _new_mat(2)
	elif m is StandardMaterial3D:
		var st := m as StandardMaterial3D
		if st.emission_enabled and st.albedo_texture == null and st.emission_texture == null and st.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			out = _new_mat(1)
			out.set_shader_parameter("albedo", st.albedo_color)
			out.set_shader_parameter("emission", st.emission)
			out.set_shader_parameter("energy", st.emission_energy_multiplier)
			out.set_shader_parameter("rough", st.roughness)
			out.set_shader_parameter("metal", st.metallic)
			out.set_shader_parameter("spec", st.metallic_specular)
	made[m] = out
	return out


func _new_mat(look: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("look", look)
	m.set_shader_parameter("foot", _mid)
	m.set_shader_parameter("up_dir", up)
	m.set_shader_parameter("front", -1.0)
	if _late >= 0:
		m.set_shader_parameter("late_at", _lamps[_late]["at"])
		m.set_shader_parameter("late_r", LATE_R)
	_mats.append(m)
	return m


## Everything has its own material and brightness again.
func _give_back() -> void:
	for s: Dictionary in _skins:
		if not is_instance_valid(s["node"]):
			continue
		var mi := s["node"] as MeshInstance3D
		var i: int = s["i"]
		if i < 0:
			if mi.material_override == s["mine"]:
				mi.material_override = s["was"]
		elif mi.mesh and i < mi.mesh.get_surface_count() and mi.get_surface_override_material(i) == s["mine"]:
			mi.set_surface_override_material(i, s["was"])
	_skins.clear()
	for l: Dictionary in _lamps:
		_light(l, 1.0)


## The lamp that is late: a far one, but well inside the picture.
func _pick_late() -> int:
	var eye: Transform3D = _eye()
	var best: int = -1
	var score: float = 0.0
	for i: int in _lamps.size():
		var q: Vector3 = eye.affine_inverse() * (_lamps[i]["at"] as Vector3)
		if q.z > -4.0:
			continue
		var side := Vector2(q.x / -q.z / 1.1, q.y / -q.z / 0.6)
		if maxf(absf(side.x), absf(side.y)) > 0.95:
			continue
		var clear: bool = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye.origin, eye.origin.lerp(_lamps[i]["at"], 0.95), PhysLayers.WORLD)).is_empty()
		var s: float = (2.0 if clear else 0.3) - side.length() * 0.5 - absf(-q.z - 16.0) * 0.045
		if s > score:
			score = s
			best = i
	return best


# --- Lanterns -------------------------------------------------------------------------------------

## A town with street lamps of its own that are not lit yet gets lanterns, and so does a dark base.
func _lantern_count(content: Node, few: int) -> int:
	var n: int = int(opt("lanterns", -1))
	if n >= 0:
		return n
	for c: Node in content.get_children():
		if c.get("city") != null:
			return LANTERNS
	var lit: int = 0
	for o: Node in content.find_children("*", "OmniLight3D", true, false):
		if (o as Node3D).is_visible_in_tree() and not _landmarks_own(o):
			lit += 1
	return LANTERNS if lit < few else 0


func _put_lanterns(n: int) -> void:
	_drop_halo()
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	if n <= 0:
		return
	var spots: Array[Transform3D] = _spots(n)
	var mesh: ArrayMesh = KitMesh.cached("wake_lantern", _lantern) as ArrayMesh
	for i: int in spots.size():
		var mi := MeshInstance3D.new()
		mi.name = "Lantern%d" % i
		mi.mesh = mesh
		mi.visibility_range_end = 160.0
		mi.set_meta("no_collide", true)
		add_child(mi)
		mi.global_transform = spots[i]
		KitMat.apply(mi, "repaired", true)
		var at: Vector3 = spots[i] * HANG
		var l: OmniLight3D = null
		if i < REAL_LIGHTS:
			l = OmniLight3D.new()
			l.light_color = KitMat.GLOW["warm"]
			l.light_energy = 1.5
			l.omni_range = 6.5
			l.omni_attenuation = 1.4
			l.shadow_enabled = false
			l.distance_fade_enabled = true
			l.distance_fade_begin = 45.0
			l.distance_fade_length = 15.0
			mi.add_child(l)
			l.position = HANG + Vector3(0, -0.1, -0.1)
		_lamps.append({"at": at, "d": _off(at), "light": l, "e": 1.5, "on": -1.0})


## Free places round the landmark, most of them on the pad's side, off the pad and the ways to doors.
func _spots(n: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var p: SitePrefab = purpose.sm.prefab(site)
	var keep: Array[Vector3] = []
	for nm: String in p.anchor_names():
		keep.append(p.anchor_xf(nm).origin)
	# Those seen from in front of the landmark first, where the moment is mostly watched from.
	var eye: Vector3 = _mid + WakeGround.way(self, 0.0) * clampf(tall() * 1.45, 13.0, 38.0) + up * clampf(tall() * 0.35, 3.0, 12.0)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for seen_only: bool in [true, false]:
		for ring: float in [8.5, 12.0, 15.5, 19.0, 22.5, 28.0]:
			for deg: float in CROOKS:
				if out.size() >= n:
					return out
				var at: Vector3 = _mid + WakeGround.way(self, deg + ring * 3.0) * ring
				if keep.any(func(k: Vector3) -> bool: return (k - at).slide(up).length() < 3.5):
					continue
				if out.any(func(o: Transform3D) -> bool: return o.origin.distance_to(at) < 5.5):
					continue
				if out.filter(func(o: Transform3D) -> bool: return absf(_off(o.origin) - ring) < 1.0).size() >= 3:
					continue
				var f: Dictionary = WakeGround.floor_at(self, at)
				if bool(f["water"]) or not WakeGround.is_free(self, f["pos"], 0.7, 2.2):
					continue
				var top_at: Vector3 = (f["pos"] as Vector3) + up * 1.8
				if seen_only and not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, top_at, PhysLayers.WORLD)).is_empty():
					continue
				out.append(facing(f["pos"], _mid).rotated_local(Vector3.UP, deg_to_rad(fmod(deg * 7.0, 70.0))))
	return out


## A storm lantern on a bent iron crook, in a bucket of stones. The hook reaches along -z.
static func _lantern() -> ArrayMesh:
	var b := KitMesh.Builder.new(774, {}, "repaired")
	b.add("paint:#3f6a6c", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.17, 0, 1), Vector3(0.23, 0.3, 0), Vector3(0.25, 0.31, 1), Vector3(0.25, 0.34, 1), Vector3(0.21, 0.34, 0), Vector3(0.2, 0.27, 0), Vector3(0, 0.27, 0)]), 18))
	b.tube("steel", PackedVector3Array([Vector3(-0.24, 0.3, 0), Vector3(-0.29, 0.2, 0.07), Vector3(-0.24, 0.12, 0.13), Vector3(0, 0.08, 0.27), Vector3(0.24, 0.12, 0.13), Vector3(0.29, 0.2, 0.07), Vector3(0.24, 0.3, 0)]), 0.009, 5)
	for k: int in 9:
		var a: float = k * 2.4
		var r: float = 0.05 + 0.1 * float(k % 3) * 0.5
		b.add("concrete", KitMesh.pebble(k % 3), Transform3D(Basis.from_euler(Vector3(k, a, k * 0.7)).scaled(Vector3.ONE * (0.075 + 0.012 * (k % 4))), Vector3(cos(a) * r, 0.28 + 0.012 * (k % 2), sin(a) * r)))
	var pole := PackedVector3Array([Vector3(0, 0.06, 0), Vector3(0.012, 0.7, 0), Vector3(-0.01, 1.35, 0.01), Vector3(0, 1.85, 0)])
	for k: int in 8:
		var a: float = PI * k / 7.0
		pole.append(Vector3(0, 1.93 + sin(a) * 0.17, -0.21 + cos(a) * 0.21))
	pole.append(Vector3(0, 1.88, -0.4))
	b.tube("dark_steel", pole, 0.022, 8)
	# The lantern: tank, burner collar, four guard wires, chimney cap and bail.
	var o := HANG
	b.add("paint:#c98a2b", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.19, 0), Vector3(0.11, -0.19, 1), Vector3(0.12, -0.17, 1), Vector3(0.12, -0.11, 0), Vector3(0.09, -0.085, 0), Vector3(0.055, -0.075, 0), Vector3(0, -0.075, 0)]), 16), KitMesh.xf(o))
	b.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.076, 0), Vector3(0.05, -0.074, 0), Vector3(0.078, -0.02, 0), Vector3(0.076, 0.03, 0), Vector3(0.05, 0.085, 0), Vector3(0, 0.086, 0)]), 14), KitMesh.xf(o))
	b.add("paint:#c98a2b", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.082, 0), Vector3(0.092, 0.082, 1), Vector3(0.092, 0.1, 1), Vector3(0.05, 0.135, 0), Vector3(0.045, 0.165, 1), Vector3(0.06, 0.17, 1), Vector3(0.03, 0.195, 0), Vector3(0, 0.198, 0)]), 16), KitMesh.xf(o))
	for k: int in 4:
		var c := Vector3(cos(TAU * (k + 0.5) / 4.0), 0, sin(TAU * (k + 0.5) / 4.0))
		b.tube("steel", PackedVector3Array([o + c * 0.09 + Vector3(0, -0.09, 0), o + c * 0.1, o + c * 0.085 + Vector3(0, 0.09, 0)]), 0.006, 5)
	var bail := PackedVector3Array()
	for k: int in 9:
		var a: float = PI * k / 8.0
		bail.append(o + Vector3(cos(a) * 0.115, -0.02 + sin(a) * 0.29, 0))
	b.tube("steel", bail, 0.007, 5)
	return b.commit()
