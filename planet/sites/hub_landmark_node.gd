class_name HubLandmarkNode
extends Node3D
## [v6yard] One hub landmark in the scene (models: planet/sites/hub_landmarks.gd, data/landmarks.json).
## Holds the body mesh, the turning part (fan, wheel, radar) and its lights, and swaps them when the
## hub's level changes: level 1 broken and dark, 2 repaired, lit and turning, 3+ restored.
## Origin on the ground, front +Z.

var kind: String = ""
var planet: String = ""
var seed_i: int = 1
var state: String = ""
var powered: bool = false
var data: HubLandmarks.Data
var _body: MeshInstance3D
var _spin: MeshInstance3D
var _gondolas: Array[MultiMeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _angle: float = 0.0
## 0 holds the turning part (turn_to places it), 1 lets it turn: a wake moment uses both (WakeMoments).
var spin_k: float = 1.0
## The wake: when a hub is restored in play (not when a save loads), the landmark comes back to
## life over WAKE_S seconds instead of switching on at once: its work lamps come up one after
## another and the turning part spins up from rest. Calm and physical; nothing pops.
const WAKE_S: float = 2.6
var _wake_t: float = -1.0
var _light_e: Array[float] = []
## The asleep look, kept over the woken one for the first part of the wake and faded out, so rust and
## dirt clear off instead of vanishing in one frame.
const FADE_S: float = 1.6
var _ghosts: Array[GeometryInstance3D] = []


func _ready() -> void:
	set_process(_turning())  # entering the tree switches _process on by itself


func _turning() -> bool:
	return powered and data != null and data.spin_speed != 0.0 and data.spin_mesh != null


func set_level(level: int) -> void:
	set_state(HubLandmarks.state_for_level(level))


func set_state(st: String) -> void:
	if st == state and data != null:
		return
	var waking: bool = state == "broken" and st != "broken" and data != null and is_inside_tree()
	state = st
	powered = st != "broken"
	_clear_ghosts()
	if waking:
		_keep_ghost(_body)
		_keep_ghost(_spin)
	data = HubLandmarks.data_for(kind, st, seed_i, planet)
	if _body == null:
		_body = MeshInstance3D.new()
		_body.name = "Body"
		add_child(_body)
	_body.mesh = data.mesh
	KitMat.apply(_body, st, powered)
	for l: OmniLight3D in _lights:
		l.queue_free()
	_lights.clear()
	if powered:
		for ld: Dictionary in data.lights:
			var o := OmniLight3D.new()
			o.position = ld["pos"]
			o.light_color = ld["color"]
			o.omni_range = float(ld["range"])
			o.light_energy = float(ld["energy"])
			o.omni_attenuation = 1.4
			o.shadow_enabled = false
			o.distance_fade_enabled = true
			o.distance_fade_begin = 70.0
			o.distance_fade_length = 20.0
			add_child(o)
			_lights.append(o)
	if data.spin_mesh:
		if _spin == null:
			_spin = MeshInstance3D.new()
			_spin.name = "Spin"
			add_child(_spin)
		_spin.mesh = data.spin_mesh
		_spin.position = data.spin_at
		KitMat.apply(_spin, st, powered)
	for g: MultiMeshInstance3D in _gondolas:
		g.queue_free()
	_gondolas.clear()
	for k: int in data.gondola_meshes.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = data.gondola_meshes[k]
		var count: int = 0
		for i: int in data.gondola_n:
			if i % data.gondola_meshes.size() == k and not data.gondola_skip.has(i):
				count += 1
		mm.instance_count = count
		var g := MultiMeshInstance3D.new()
		g.name = "Gondolas%d" % k
		g.multimesh = mm
		g.position = data.spin_at
		g.custom_aabb = AABB(Vector3.ONE * -(data.gondola_r + 3.0), Vector3.ONE * (data.gondola_r + 3.0) * 2.0)
		add_child(g)
		for s: int in data.gondola_meshes[k].get_surface_count():  # a MultiMesh draws the mesh's own materials
			data.gondola_meshes[k].surface_set_material(s, KitMat.for_key(data.gondola_meshes[k].surface_get_name(s), st, powered))
		_gondolas.append(g)
	_light_e.clear()
	for o: OmniLight3D in _lights:
		_light_e.append(o.light_energy)
	_wake_t = 0.0 if waking else -1.0
	_wake_pose()
	_pose()
	set_process(_turning() or waking)


## A copy of what stands now (mesh, materials, pose), drawn over the new look while it fades.
func _keep_ghost(src: MeshInstance3D) -> void:
	if src == null or src.mesh == null:
		return
	var g := MeshInstance3D.new()
	g.name = "Asleep" + src.name
	g.mesh = src.mesh
	for i: int in src.get_surface_override_material_count():
		g.set_surface_override_material(i, src.get_surface_override_material(i))
	g.material_override = src.material_override
	# A hair larger, so where the old and new looks share a surface the old one is in front while it fades.
	g.transform = Transform3D(src.transform.basis.scaled(Vector3.ONE * 1.004), src.transform.origin * 1.004)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	_ghosts.append(g)


func _clear_ghosts() -> void:
	for g: GeometryInstance3D in _ghosts:
		if is_instance_valid(g):
			g.queue_free()
	_ghosts.clear()


func waking() -> bool:
	return _wake_t >= 0.0


## 0 at rest .. 1 awake; the lamps follow it one after another, the turning part spins up with it.
func _wake_k() -> float:
	return 1.0 if _wake_t < 0.0 else smoothstep(0.0, WAKE_S, _wake_t)


func _wake_pose() -> void:
	var fade: float = 1.0 if _wake_t < 0.0 else smoothstep(0.0, FADE_S, _wake_t)
	for g: GeometryInstance3D in _ghosts:
		g.transparency = fade
	if fade >= 1.0 and not _ghosts.is_empty():
		_clear_ghosts()
	var n: int = _lights.size()
	for i: int in n:
		var lag: float = 0.45 * float(i) / maxf(1.0, float(n - 1))
		var k: float = 1.0 if _wake_t < 0.0 else smoothstep(lag * WAKE_S, (lag + 0.55) * WAKE_S, _wake_t)
		_lights[i].light_energy = _light_e[i] * k
		_lights[i].visible = k > 0.0


func turn_to(angle: float) -> void:
	_angle = fposmod(angle, TAU)
	_pose()


## Puts the turning part and the gondolas at the current angle (gondolas hang level).
func _pose() -> void:
	if _spin:
		_spin.basis = Basis(data.spin_axis, _angle)
	for k: int in _gondolas.size():
		var mm: MultiMesh = _gondolas[k].multimesh
		var j: int = 0
		for i: int in data.gondola_n:
			if i % _gondolas.size() != k or data.gondola_skip.has(i):
				continue
			var a: float = _angle + TAU * i / data.gondola_n
			mm.set_instance_transform(j, Transform3D(Basis(), Vector3(cos(a), sin(a), 0) * data.gondola_r))
			j += 1


func _process(delta: float) -> void:
	if _wake_t >= 0.0:
		_wake_t += delta
		if _wake_t >= WAKE_S:
			_wake_t = -1.0
		_wake_pose()
		if _wake_t < 0.0 and not _turning():
			set_process(false)
	if _turning():
		_angle = fposmod(_angle + data.spin_speed * spin_k * _wake_k() * delta, TAU)
		_pose()
