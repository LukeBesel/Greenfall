extends WakeAct
## A chase of small warm bulbs runs round the landmark's wheel, or up lines hung from its crown when
## it has none, to a music box that starts too slow and drags itself up to speed. Something rides past.
## Then the bulbs settle to a calm glow and stay on, all but one.
## opts: "rider": "teddy", "gnome", "cone" or "" ; "on": "wheel" or "lines" (else it looks for a wheel);
## "wheel": name of the turning node, "radius" of the ring there; "lines" how many, "high" the share
## of the height they hang from, "wide" metres from the middle to their pegs; "bulb" "#rrggbb";
## "tune" [half tones]; "dark" which bulb stays out.

const STAYS: bool = true
const Ground := preload("res://planet/sites/wake/wake_ground.gd")
const Riders := preload("res://planet/sites/wake/carousel_riders.gd")
const SLOW_S: float = 0.62      # between two notes at first, and at speed
const QUICK_S: float = 0.22
const TUNE: Array[int] = [0, 7, 4, 9, 7, 4, 5, 9, 12, 11, 7, 4, 2, 5, 9, 7, 4, 2, 0]
const SETTLE_S: float = 1.5
const CALM: float = 0.62        # how bright they stay
const GAP_M: float = 0.7       # between two bulbs
const BULBS_MOST: int = 260

const BULB := "shader_type spatial;
uniform float head = 2.0;
uniform float chase = 0.0;
uniform float calm = 1.0;
uniform float glow = 1.0;
uniform float waves = 4.0;
uniform bool socket = false;
uniform vec4 warm : source_color = vec4(1.0, 0.55, 0.2, 1.0);
varying float lit;
void vertex() {
	float at = INSTANCE_CUSTOM.x;
	VERTEX *= smoothstep(at - 0.004, at + 0.03, head);
	float wave = pow(0.5 + 0.5 * cos(6.28318 * (at * waves - chase)), 3.0);
	lit = mix(0.12 + 0.88 * wave, glow * (0.86 + 0.14 * INSTANCE_CUSTOM.z), calm) * (1.0 - INSTANCE_CUSTOM.y);
}
void fragment() {
	if (socket) {
		ALBEDO = vec3(0.035, 0.033, 0.03);
		ROUGHNESS = 0.6;
	} else {
		float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		ALBEDO = mix(vec3(0.2, 0.17, 0.13), warm.rgb * 0.45, min(lit, 1.0));
		ROUGHNESS = 0.18;
		EMISSION = mix(warm.rgb, vec3(1.0, 0.62, 0.26), 0.5 * (1.0 - rim)) * lit * (2.7 - 1.2 * rim);
	}
}"
## The cord grows with the bulbs: UV.x is how far along it a point lies.
const CORD := "shader_type spatial;
render_mode cull_back;
uniform float head = 2.0;
void fragment() {
	if (UV.x > head) { discard; }
	ALBEDO = vec3(0.045, 0.042, 0.038);
	ROUGHNESS = 0.8;
}"


## Keeps its children on a turning part, and what hangs from it upright. Lives as long as the bulbs do.
class Follow:
	extends Node3D
	var target: Node3D
	var turns: bool = true          # false: it stays with the part but does not turn with it
	var hang: Node3D                # hangs from `at` (in this node's space), level
	var at := Vector3.ZERO
	var cabin: int = -1             # of a HubLandmarkNode's gondolas
	var up := Vector3.UP

	func _process(_dt: float) -> void:
		pose()

	func pose() -> void:
		if not is_instance_valid(target) or not target.is_inside_tree():
			set_process(false)
			return
		if turns:
			global_transform = target.global_transform.orthonormalized()
		if hang == null:
			return
		var mark: HubLandmarkNode = target.get_parent() as HubLandmarkNode
		if cabin >= 0 and mark != null and mark.data != null and mark.data.gondola_n > 0:
			var a: float = mark._angle + TAU * cabin / mark.data.gondola_n
			hang.global_transform = mark.global_transform * Transform3D(Basis(), mark.data.spin_at + Vector3(cos(a), sin(a), 0) * mark.data.gondola_r)
		else:
			hang.global_position = global_transform * at


var _mats: Array[ShaderMaterial] = []
var _lamps: Array[OmniLight3D] = []
var _notes := PackedFloat32Array()   # when each note falls
var _next: int = 0
var _chase: float = 0.0
var _long: float = 10.0
var _tune: Array[int] = []
var _rider: Node3D
var _track := PackedVector3Array()   # the rider's way along its cord (this node's space)
var _trolley: Node3D
var _hub: Follow
var _voice := Vector3.ZERO


func begin() -> void:
	_build()
	var at: float = 0.45
	for i: int in _tune.size():
		_notes.append(at)
		at += lerpf(SLOW_S, QUICK_S, smoothstep(0.0, 1.0, i / maxf(1.0, _tune.size() * 0.62)))
	_look(0.0, 0.0)
	_ride(0.0)
	sound("click", _voice, 0.7, -14.0)


func rest() -> void:
	_build()
	_look(1.2, 1.0)
	_ride(1.0)


func seconds() -> float:
	return (_notes[-1] if not _notes.is_empty() else 6.0) + SETTLE_S


func step(dt: float) -> void:
	var play_s: float = _notes[-1]
	var k: float = smoothstep(0.0, play_s * 0.7, t)  # how near it is to its proper speed
	while _next < _notes.size() and t >= _notes[_next]:
		var drag: float = lerpf(0.84, 1.0, smoothstep(0.0, 0.62, float(_next) / _notes.size()))
		var pitch: float = pow(2.0, _tune[_next] / 12.0) * drag
		var db: float = -9.0 if _next % 3 == 0 else -12.0
		if Audio.has_sound("wake_musicbox"):
			Audio.play_at("wake_musicbox", _voice, pitch, db, 0.0)
		elif Audio.has_sound("chime"):
			Audio.play_at("chime", _voice, pitch * 1.3, db - 3.0, 0.0)
		_next += 1
	_chase += dt * lerpf(0.25, 1.15, k)
	_look(smoothstep(0.0, 1.0, t / (play_s * 0.62)) * 1.06, smoothstep(play_s - 0.3, play_s + SETTLE_S * 0.8, t))
	_ride(smoothstep(0.0, 1.0, t / (play_s + SETTLE_S * 0.6)))


func done() -> bool:
	if t < seconds():
		return false
	_look(1.2, 1.0)
	_ride(1.0)
	return true


func _look(head: float, calm: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("head", head)
		m.set_shader_parameter("chase", _chase)
		m.set_shader_parameter("calm", 1.0 if Settings.calm_light() else calm)
	for i: int in _lamps.size():
		_lamps[i].light_energy = 1.5 * smoothstep(0.15 + 0.3 * i, 0.6 + 0.3 * i, head)


# --- Where the bulbs go -------------------------------------------------------------------------

func _build() -> void:
	_tune.clear()
	for n: Variant in opt("tune", TUNE):
		_tune.append(int(n))
	_voice = lumi.global_position.lerp(top, 0.5) if lumi else top
	var w: Dictionary = {} if str(opt("on", "")) == "lines" else _wheel()
	if w.is_empty():
		_lines()
	else:
		_round(w)


## The landmark's own wheel: {node, centre, axis, radius, z [face offsets], turns, slow, cabins}.
func _wheel() -> Dictionary:
	var root: Node = purpose.sm.prefab(site)
	if root == null:
		return {}
	var named: String = str(opt("wheel", ""))
	var best: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not n is Node3D or (n as Node3D).global_position.distance_to(top) > 45.0:
			continue
		var w: Dictionary = {}
		if n is HubLandmarkNode:
			var mark: HubLandmarkNode = n
			if mark._spin and mark.data and absf(mark.data.spin_axis.y) < 0.5:
				if mark.kind == "ferris_wheel":
					var r: float = float(HubLandmarks.kind_cfg(mark.kind, mark.planet).get("radius", 8.5)) - 1.85
					w = {"node": mark._spin, "axis": Vector3.BACK, "radius": r, "z": [0.75, -0.75], "turns": true, "cabins": true}
				else:  # a quick rotor: the ring stands still in front of it
					var box: AABB = mark._spin.mesh.get_aabb()
					w = {"node": mark._spin, "axis": Vector3.BACK, "radius": box.size.y * 0.5 + 0.3, "z": [0.5], "turns": false}
		elif n is OchreMotion and (n as OchreMotion).mode == OchreMotion.Mode.SPIN and absf((n as OchreMotion).axis.y) < 0.5:
			w = _measured(n as Node3D, (n as OchreMotion).axis)
		elif named != "" and String(n.name) == named:
			w = _measured(n as Node3D, Vector3.ZERO)
		if not w.is_empty() and (best.is_empty() or float(w["radius"]) > float(best["radius"])):
			best = w
	if best.has("radius") and opts.has("radius"):
		best["radius"] = float(opts["radius"])
	return best if float(best.get("radius", 0.0)) > 0.8 else {}


## A wheel nobody described: its size from what it is made of, its axle the way it is thinnest.
func _measured(n: Node3D, axis: Vector3) -> Dictionary:
	var home: Transform3D = n.global_transform.affine_inverse()
	var box := AABB()
	var any: bool = false
	for c: Node in [n] + n.find_children("*", "VisualInstance3D", true, false):
		if not (c is MeshInstance3D or c is MultiMeshInstance3D):
			continue
		var b: AABB = (home * (c as Node3D).global_transform) * (c as VisualInstance3D).get_aabb()
		box = box.merge(b) if any else b
		any = true
	if not any:
		return {}
	var s: Vector3 = box.size
	if axis == Vector3.ZERO:
		axis = Vector3.RIGHT if s.x < minf(s.y, s.z) else (Vector3.BACK if s.z < s.y else Vector3.UP)
	axis = axis.abs().normalized()
	if absf((n.global_basis * axis).normalized().dot(up)) > 0.6:
		return {}
	var thick: float = s.dot(axis) * 0.5
	var across: float = (s - axis * s.dot(axis)).length() * 0.5 / sqrt(2.0)
	return {"node": n, "axis": axis, "radius": across * 0.8, "z": [thick + 0.06, -thick - 0.06], "turns": true}


func _round(w: Dictionary) -> void:
	var node: Node3D = w["node"]
	_hub = Follow.new()
	_hub.target = node
	_hub.turns = bool(w["turns"])
	_hub.up = up
	add_child(_hub)
	_hub.global_transform = node.global_transform.orthonormalized()
	if not _hub.turns:
		_hub.global_basis = (node.get_parent() as Node3D).global_basis.orthonormalized()
	var axis: Vector3 = w["axis"]
	var u: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = u.cross(axis)
	var r: float = w["radius"]
	var n: int = maxi(24, int(TAU * r / 0.16))
	var paths: Array[PackedVector3Array] = []
	for z: float in w["z"]:
		var p := PackedVector3Array()
		for k: int in n + 1:
			var a: float = -PI * 0.5 + TAU * k / n
			p.append(axis * z + (u * cos(a) + v * sin(a)) * r)
		paths.append(p)
	_string(_hub, paths, Vector3.ZERO)
	_lamp(_hub, axis * (absf(float(w["z"][0])) + 1.6) + v * r * 0.55)
	_lamp(_hub, axis * (absf(float(w["z"][0])) + 1.6) - v * r * 0.55)
	_seat(w, r, axis, u, v)
	_hub.pose()
	_hub.set_process(_hub.turns)


## Lines from the crown down to pegs round the foot, the pad's side left open.
func _lines() -> void:
	var mid: Vector3 = Ground.middle(self)
	var h: float = minf(tall() * float(opt("high", 0.96)), 26.0)
	var wide: float = float(opt("wide", clampf(h * 0.52, 5.0, 10.0)))
	var n: int = int(opt("lines", 5))
	var paths: Array[PackedVector3Array] = []
	var peg := MultiMesh.new()
	peg.transform_format = MultiMesh.TRANSFORM_3D
	peg.mesh = KitMesh.cached("wake:peg", _peg_mesh) as Mesh
	peg.instance_count = n
	for i: int in n:
		var deg: float = -44.0 - (360.0 - 88.0) * i / maxf(1.0, n - 1.0)
		var at: Vector3 = mid + Ground.way(self, deg) * wide
		var low: Dictionary = Ground.floor_at(self, at)
		for k: int in 5:  # over the edge of a deck: a shorter line
			if not low["water"] and absf(((low["pos"] as Vector3) - foot).dot(up)) < 2.5:
				break
			at = mid + Ground.way(self, deg) * wide * (0.88 - 0.12 * k)
			low = Ground.floor_at(self, at)
		var a: Vector3 = to_local((low["pos"] as Vector3))
		var out: Vector3 = to_local(mid)
		out = (a - out).slide(Vector3.UP).normalized()
		peg.set_instance_transform(i, Transform3D(Basis(Vector3.UP.cross(-out).normalized(), Vector3.UP, -out), a))
		a += Vector3.UP * 1.02
		var e: Vector3 = to_local(mid + up * h) + out * 0.12
		var p := PackedVector3Array()
		var steps: int = 26
		for k: int in steps + 1:
			var f: float = float(k) / steps
			p.append(a.lerp(e, f) + Vector3.DOWN * 4.0 * f * (1.0 - f) * a.distance_to(e) * 0.055)
		paths.append(p)
	var pegs := MultiMeshInstance3D.new()
	pegs.multimesh = peg
	for s: int in peg.mesh.get_surface_count():
		peg.mesh.surface_set_material(s, KitMat.for_key((peg.mesh as ArrayMesh).surface_get_name(s), "repaired", true))
	pegs.visibility_range_end = 90.0
	add_child(pegs)
	_string(self, paths, Vector3.DOWN)
	_lamp(self, paths[0][5] + Vector3(0, -0.4, 0))
	_lamp(self, paths[n - 1][13] + Vector3(0, -0.4, 0))
	_track = paths[n - 1]
	_seat({}, 0.0, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)


func _lamp(to: Node3D, at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.64, 0.32)
	l.omni_range = 9.0
	l.omni_attenuation = 1.5
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	l.position = at
	to.add_child(l)
	_lamps.append(l)


## Cords along the paths (all grow at once) and their bulbs. hang: which way a bulb points; none:
## outward from the ring.
func _string(to: Node3D, paths: Array[PackedVector3Array], hang: Vector3) -> void:
	var thick: float = clampf(tall() * 0.0016, 0.014, 0.03)
	var total: float = 0.0
	for p: PackedVector3Array in paths:
		total += _length(p)
	var gap: float = maxf(GAP_M, total / BULBS_MOST)
	_long = total / paths.size()
	var cord := SurfaceTool.new()
	cord.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots: Array[Transform3D] = []
	var along := PackedFloat32Array()
	for p: PackedVector3Array in paths:
		var l: float = _length(p)
		_cord(cord, p, thick)
		var n: int = int(l / gap)
		var closed: bool = p[0].distance_to(p[p.size() - 1]) < 0.01
		for i: int in n:
			var f: float = (i + 0.5) / n
			var at: Vector3 = _on(p, f)
			var down: Vector3 = hang
			if hang == Vector3.ZERO:  # on a wheel: off its face
				var x: Vector3 = (p[1] - p[0]).cross(p[p.size() / 4] - p[0]).normalized()
				down = x * (1.0 if x.dot(at) >= 0.0 else -1.0)
			spots.append(Transform3D(KitMesh.look_y(Vector3.ZERO, -down).basis, at))
			along.append(f if not closed else f * 0.98)
	cord.generate_normals()
	var rope := MeshInstance3D.new()
	rope.mesh = cord.commit()
	rope.material_override = _material(CORD, false)
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rope.visibility_range_end = 180.0
	to.add_child(rope)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _bulb_mesh()
	mm.instance_count = spots.size()
	var size: float = float(opt("bulb_size", clampf(tall() * 0.0085, 0.1, 0.17)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + site
	var dark: int = int(opt("dark", int(spots.size() * 0.13))) % maxi(1, spots.size())
	for i: int in spots.size():
		mm.set_instance_transform(i, spots[i].scaled_local(Vector3.ONE * size))
		mm.set_instance_custom_data(i, Color(along[i], 1.0 if i == dark else 0.0, rng.randf(), 0))
	var bulbs := MultiMeshInstance3D.new()
	bulbs.multimesh = mm
	bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulbs.visibility_range_end = 180.0
	to.add_child(bulbs)
	mm.mesh.surface_set_material(0, _material(BULB, true))
	mm.mesh.surface_set_material(1, _material(BULB, false))


func _material(code: String, socket: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(code)
	if code == BULB:
		m.set_shader_parameter("socket", socket)
		m.set_shader_parameter("waves", maxf(2.0, roundf(_long / 7.0)))
		m.set_shader_parameter("glow", CALM)
		m.set_shader_parameter("warm", Ground.colour(opt("bulb", null), Color(1.0, 0.55, 0.2)))
	_mats.append(m)
	return m


static var _shaders: Dictionary = {}


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


## A bulb in its socket, 1 = the glass's radius, hanging from the origin along -y.
static func _bulb_mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	for part: Array in [[[Vector2(0, -0.62), Vector2(0.44, -0.62), Vector2(0.5, -0.5), Vector2(0.5, 0.1), Vector2(0.34, 0.24), Vector2(0, 0.26)], 10],
			[[Vector2(0, -2.55), Vector2(0.4, -2.46), Vector2(0.76, -2.2), Vector2(0.98, -1.82), Vector2(0.98, -1.46), Vector2(0.74, -1.02), Vector2(0.46, -0.72), Vector2(0.42, -0.6)], 12]]:
		var p := PackedVector3Array()
		for v: Vector2 in part[0]:
			p.append(Vector3(v.x, v.y, 0))
		var a: Array = KitMesh.lathe(p, int(part[1]))
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = a[0]
		arrays[Mesh.ARRAY_NORMAL] = a[1]
		arrays[Mesh.ARRAY_INDEX] = a[4]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## A post with an eye, its foot in stones.
static func _peg_mesh() -> Mesh:
	var b := KitMesh.Builder.new(321, {}, "repaired")
	b.box("wood:#66503a", Vector3(0.13, 1.16, 0.13), KitMesh.xf(Vector3(0, 0.48, 0.03), Vector3(-5, 0, 0)), 0.02, 2)
	b.box("paint:#33302d", Vector3(0.15, 0.05, 0.15), KitMesh.xf(Vector3(0, 0.94, -0.01), Vector3(-5, 0, 0)), 0.01)
	var ring := PackedVector3Array()
	for k: int in 13:
		ring.append(Vector3(0, 1.05 + sin(TAU * k / 12.0) * 0.045, cos(TAU * k / 12.0) * 0.045 - 0.02))
	b.tube("paint:#33302d", ring, 0.011, 6)
	for k: int in 5:
		var a: float = TAU * k / 5.0
		b.add("concrete", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a * 1.7).scaled(Vector3.ONE * 0.11), Vector3(cos(a) * 0.13, -0.02, sin(a) * 0.13)))
	return b.commit(null, true)


func _cord(st: SurfaceTool, p: PackedVector3Array, r: float) -> void:
	var a: Array = KitMesh.sweep(p, r, 5)
	var v: PackedVector3Array = a[0]
	var idx: PackedInt32Array = a[4]
	var n: int = p.size()
	var near: int = 0
	var uv := PackedFloat32Array()
	for q: Vector3 in v:  # the sweep runs along the path, so the nearest point is never far from the last
		var best: float = INF
		var from: int = near
		for k: int in range(maxi(0, from - 2), mini(n, from + 4)):
			var d: float = q.distance_squared_to(p[k])
			if d < best:
				best = d
				near = k
		uv.append(float(near) / (n - 1))
	for i: int in idx:
		st.set_uv(Vector2(uv[i], 0))
		st.add_vertex(v[i])


static func _length(p: PackedVector3Array) -> float:
	var l: float = 0.0
	for i: int in range(1, p.size()):
		l += p[i].distance_to(p[i - 1])
	return l


static func _on(p: PackedVector3Array, f: float) -> Vector3:
	var x: float = clampf(f, 0.0, 1.0) * (p.size() - 1)
	var i: int = mini(int(x), p.size() - 2)
	return p[i].lerp(p[i + 1], x - i)


# --- Who rides ----------------------------------------------------------------------------------

func _seat(w: Dictionary, r: float, axis: Vector3, u: Vector3, v: Vector3) -> void:
	var kind: String = str(opt("rider", "teddy"))
	if kind == "":
		return
	_rider = Node3D.new()
	add_child(_rider)
	var who: Node3D = Riders.build(kind)
	if bool(w.get("cabins", false)):  # up on a cabin's roof, where the view is
		who.scale *= 1.5
		who.position = Vector3(0, 0.78, 0.1)
		_rider.add_child(who)
		_hub.hang = _rider
		var mark: HubLandmarkNode = (w["node"] as Node3D).get_parent() as HubLandmarkNode
		var n: int = maxi(1, mark.data.gondola_n)
		_hub.cabin = posmod(roundi((deg_to_rad(float(opt("seat", -8.0))) - mark._angle) / TAU * n), n)
		return
	var size: float = float(opt("rider_size", clampf(tall() / 7.5, 1.3, 2.1)))
	_rider.scale = Vector3.ONE * size
	_rider.add_child(Riders.pail())
	who.position = Vector3(0, Riders.sits_at(kind), 0)
	_rider.add_child(who)
	if w.is_empty():
		_rider.rotation.y = 0.0
		return
	var z: float = float(w["z"][0])
	if _hub.turns:  # hung from the rim, going round with it
		_hub.at = axis * (z + 0.42 * size) + (u * 0.96 + v * 0.28) * r
		_hub.hang = _rider
		return
	for k: int in 49:  # one lap of the ring, home to just past its foot
		var a: float = -PI * 0.5 + deg_to_rad(-20.0 + 372.0 * k / 48.0)
		_track.append(to_local(_hub.to_global(axis * z + (u * cos(a) + v * sin(a)) * r)))


## Along its cord: hauled up a line to where it can see, or once round a ring.
func _ride(k: float) -> void:
	if _rider == null or _track.is_empty() or (_hub != null and _hub.hang != null):
		return
	var far: float = k if _hub != null else lerpf(0.12, 0.56, k)
	_rider.position = _on(_track, far)
	var sway: float = sin(t * 2.6) * 0.07 * (1.0 - smoothstep(0.8, 1.0, k))
	_rider.rotation = Vector3(0, float(opt("rider_yaw", 0.0)), sway)
