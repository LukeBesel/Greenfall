extends WakeAct
## The landmark finds its voice: a pipe clears its throat (two coughs of old soot), then toots, and
## every toot sends up a slow round ring of steam. After the last one something far off answers.
## A stack does it from its own mouth. Any other landmark gets a small horn pipe with a flap for a
## lid, which stays.
##   "beats"   the toots in seconds, one after another; a negative number is a rest. [0.7] by itself
##   "answer"  false: nobody answers
##   "coughs"  0 to 3
##   "at"      [x, y, z] of the pipe's foot in the landmark's frame (metres, +z its front); with
##             "bare": true it is the mouth itself and no pipe is built
##   "wide"    the mouth's radius (m); "tall": the horn pipe's length; "pitch": the toot's
##   "steam", "soot", "main", "accent": colours

const STAYS: bool = true
const Kit := preload("res://planet/sites/wake/act_kit.gd")
const PUFF := preload("res://planet/sites/wake/act_horn_puff.gdshader")
const COUGHS: Array[float] = [0.35, 1.05, 1.45]
const GAP_S: float = 0.24       # between two toots
const RING_S: float = 4.4       # a ring's life (act_horn_puff.gdshader)
const FAR_M: float = 160.0
## Where a horn pipe stands on each art-kit landmark that has no mouth of its own (planet/sites/
## hub_landmarks.gd), in its frame, for the sizes in data/landmarks.json.
const MOUNTS: Dictionary = {
	"water_tower": Vector3(2.55, 11.06, 2.75), "windpump": Vector3(-4.1, 1.93, 0.75),
	"crane": Vector3(3.6, 12.7, 0.2), "radio_mast": Vector3(1.15, 17.2, 0.95),
	"old_bus": Vector3(-2.7, 3.02, -0.85), "lighthouse": Vector3(-2.05, 0.6, 1.0),
}

var _f := Node3D.new()
var _node: HubLandmarkNode
var _kind: String = ""
var _mouth := Vector3.ZERO      # in the landmark's frame
var _wide: float = 1.0
var _lid: Node3D
var _iron: Array[GeometryInstance3D] = []
var _mat: ShaderMaterial
var _puffs: MultiMeshInstance3D
var _toots: Array[Vector2] = [] # when, how long
var _said: Dictionary = {}
var _last: float = 0.0          # the last toot's end
var _end: float = 6.0


func begin() -> void:
	_set_up()
	for g: GeometryInstance3D in _iron:
		g.transparency = 1.0
	_make_puffs()


func rest() -> void:
	_set_up()


func seconds() -> float:
	return float(opt("seconds", _end))


func _set_up() -> void:
	add_child(_f)
	_node = Kit.node_of(self)
	_kind = Kit.kind_of(self, _node)
	_f.global_transform = Kit.frame(self, _node)
	var stack: bool = _kind == "smokestack"
	var at: Vector3 = _f.to_local(top)
	if stack and _node:
		at = Vector3(0, float(HubLandmarks.kind_cfg(_kind, purpose.planet if purpose else "").get("height", 26.0)) + 0.35, 0)
	var own: Variant = opt("at", null)
	if own is Array and (own as Array).size() == 3:
		at = Vector3(float(own[0]), float(own[1]), float(own[2]))
		stack = stack and bool(opt("bare", false))
	elif not stack:
		at = MOUNTS[_kind] if _node and MOUNTS.has(_kind) else Vector3(2.6, 0.0, (foot - _f.global_position).slide(up).length() - 1.6)
	if stack or bool(opt("bare", false)):
		_wide = float(opt("wide", 1.1 if _node else 0.65))
		_mouth = at
	else:
		_wide = float(opt("wide", 0.34))
		_make_pipe(at, float(opt("tall", 2.5)))
	_plan()


func _plan() -> void:
	var s: float = 2.1 if int(opt("coughs", 2)) > 0 else 0.5
	var beats: Variant = opt("beats", [0.7])
	for b: Variant in (beats if beats is Array else [0.7]):
		var len_: float = float(b)
		if len_ < 0.0:
			s -= len_
			continue
		_toots.append(Vector2(s, clampf(len_, 0.1, 2.0)))
		s += _toots[-1].y + GAP_S
	_last = s
	_end = _last + (RING_S - 0.4 if not bool(opt("answer", true)) else maxf(RING_S - 0.4, 1.4 + _last - _first_toot()))


func _first_toot() -> float:
	return _toots[0].x if not _toots.is_empty() else _last


# --- The horn pipe ------------------------------------------------------------------------------

func _make_pipe(at: Vector3, long: float) -> void:
	var b := KitMesh.Builder.new(site + 61, Kit.palette(self, _kind), "repaired")
	var r: float = _wide * 0.62
	b.cyl("paint:frame", r * 1.9, 0.12, KitMesh.xf(at), 0.03, 16)
	for k: int in 6:
		b.add("steel", KitMesh.bolt(0.028, 0.035), KitMesh.xf(at + Basis(Vector3.UP, TAU * k / 6.0) * Vector3(r * 1.55, 0.12, 0)))
	# A foot, a waist and a trumpet mouth, turned in one piece; dark inside.
	var skin := PackedVector3Array([Vector3(r * 1.25, 0.1, 0), Vector3(r * 1.1, 0.3, 0), Vector3(r * 0.92, 0.55, 0), Vector3(r * 0.92, long * 0.62, 0), Vector3(r * 1.0, long * 0.76, 0), Vector3(r * 1.2, long * 0.88, 0), Vector3(r * 1.5, long * 0.97, 0), Vector3(r * 1.62, long, 1), Vector3(r * 1.52, long + 0.02, 1), Vector3(r * 1.36, long - 0.05, 0)])
	b.add("paint:accent", KitMesh.lathe(skin, 24), KitMesh.xf(at))
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(r * 1.38, long - 0.04, 0), Vector3(r * 1.0, long * 0.84, 0), Vector3(r * 0.8, long * 0.7, 0), Vector3(0, long * 0.68, 0)]), 24), KitMesh.xf(at))
	for y: float in [0.56, long * 0.6]:
		b.cyl("paint:frame", r * 1.12, 0.1, KitMesh.xf(at + Vector3(0, y, 0)), 0.02, 18)
	# The steam line in, with its valve and a pull rod, on the side away from the front.
	var in_: Vector3 = at + Vector3(0, 0.8, -r * 0.9)
	b.tube("paint:pipe", PackedVector3Array([in_, in_ + Vector3(0, 0, -0.26), in_ + Vector3(0, -0.72, -0.26)]), 0.055, 10, 0.12)
	b.cyl("paint:frame", 0.11, 0.16, KitMesh.xf(in_ + Vector3(0, -0.34, -0.26)), 0.03, 12)
	b.rod("dark_steel", in_ + Vector3(0.1, -0.26, -0.26), in_ + Vector3(0.22, 0.1, -0.26), 0.014, 6)
	b.add("paint:main", KitMesh.bevel_cylinder(0.035, 0.09, 0.012, 10), KitMesh.xf(in_ + Vector3(0.22, 0.08, -0.26)))
	# The hinge the lid turns on.
	var hinge: Vector3 = at + Vector3(0, long + 0.03, -r * 1.66)
	b.box("paint:frame", Vector3(0.16, 0.14, 0.1), KitMesh.xf(hinge + Vector3(0, -0.05, 0.01)), 0.02)
	_iron.append(Kit.part(b, "HornPipe", _f))
	_lid = Node3D.new()
	_lid.name = "Lid"
	_lid.position = hinge
	_f.add_child(_lid)
	var l := KitMesh.Builder.new(site + 62, Kit.palette(self, _kind), "repaired")
	var dome := PackedVector3Array([Vector3(0, -0.005, 0), Vector3(r * 1.6, -0.005, 0), Vector3(r * 1.72, 0.0, 1), Vector3(r * 1.7, 0.035, 1), Vector3(r * 1.2, 0.085, 0), Vector3(r * 0.5, 0.115, 0), Vector3(0, 0.12, 0)])
	l.add("paint:main", KitMesh.lathe(dome, 24), KitMesh.xf(Vector3(0, 0.02, r * 1.66)))
	l.box("paint:frame", Vector3(0.09, 0.05, r * 1.9), KitMesh.xf(Vector3(0, 0.12, r * 0.75)), 0.015)
	l.rod("paint:frame", Vector3(-0.1, 0.02, 0), Vector3(0.1, 0.02, 0), 0.03, 10)
	l.box("paint:frame", Vector3(0.05, 0.05, 0.3), KitMesh.xf(Vector3(0, 0.03, -0.16)), 0.012)
	l.add("dark_steel", KitMesh.bevel_cylinder(0.075, 0.12, 0.025, 12), KitMesh.xf(Vector3(-0.06, 0.03, -0.32), Vector3(0, 0, -90)))
	_iron.append(Kit.part(l, "LidPlate", _lid))
	for g: GeometryInstance3D in _iron:
		g.visibility_range_end = 160.0
	_mouth = at + Vector3(0, long, 0)


# --- Soot and steam -------------------------------------------------------------------------------

func _make_puffs() -> void:
	var few: float = Settings.particle_scale()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1903 + site
	var rows: Array[Color] = []  # born, angle, chance, what it is
	var blows: PackedFloat32Array = []
	var coughs: int = clampi(int(opt("coughs", 2)), 0, 3)
	for k: int in coughs:
		var blow: float = [0.6, 1.0, 0.45][k]
		for i: int in int(26 * lerpf(few, 1.0, 0.5) * (0.5 + 0.5 * blow)):
			rows.append(Color(COUGHS[k] + rng.randf() * 0.2, rng.randf(), rng.randf(), 2))
			blows.append(blow)
		for i: int in int(12 * few * blow):
			rows.append(Color(COUGHS[k] + rng.randf() * 0.12, rng.randf(), rng.randf(), 3))
			blows.append(blow)
	for o: Vector2 in _toots:
		var blow: float = clampf(o.y / 0.7, 0.3, 1.3)
		var cards: int = int(44 * lerpf(few, 1.0, 0.6))
		for i: int in cards:
			rows.append(Color(o.x + 0.06, (i + rng.randf() * 0.5) / cards, fposmod(i * 0.618 + rng.randf() * 0.1, 1.0), 0))
			blows.append(blow)
		for i: int in int(16 * o.y * few) + 5:
			rows.append(Color(o.x + rng.randf() * o.y, rng.randf(), rng.randf(), 1))
			blows.append(blow)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = rows.size()
	for i: int in rows.size():
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, rows[i])
		mm.set_instance_color(i, Color(blows[i], 0, 0))
	_mat = ShaderMaterial.new()
	_mat.shader = PUFF
	_mat.set_shader_parameter("wide", _wide)
	_mat.set_shader_parameter("rise", clampf(0.45 + _wide * 0.55, 0.5, 1.2))
	# From the ground a stack's ring is seen from below, a horn pipe's from the side.
	_mat.set_shader_parameter("lean", -0.12 if _iron.is_empty() else 0.5)
	_mat.set_shader_parameter("wind", Vector3(-0.3 if _mouth.x < -0.5 else 0.35, 0.0, 0.1))  # away from the landmark
	for key: String in ["steam", "soot"]:
		if opts.has(key):
			_mat.set_shader_parameter(key, Color(str(opts[key])))
	_puffs = MultiMeshInstance3D.new()
	_puffs.name = "Puffs"
	_puffs.multimesh = mm
	_puffs.material_override = _mat
	_puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puffs.custom_aabb = AABB(Vector3(-9, -6, -9), Vector3(18, 22, 18))
	_puffs.position = _mouth
	_f.add_child(_puffs)


# --- Playing it --------------------------------------------------------------------------------------

func step(_dt: float) -> void:
	_mat.set_shader_parameter("t", t)
	if not _iron.is_empty() and _iron[0].transparency > 0.0:
		for g: GeometryInstance3D in _iron:
			g.transparency = 1.0 - smoothstep(0.0, 0.6, t)
	if _lid:
		_lid.rotation.x = -_open()
	_sounds()
	if done() and _puffs:
		_puffs.queue_free()
		_puffs = null
		if _lid:
			_lid.rotation.x = 0.0


## The flap (radians): blown up by each breath, and it drops back with one small clap.
func _open() -> float:
	var a: float = 0.0
	for k: int in clampi(int(opt("coughs", 2)), 0, 3):
		a = maxf(a, 0.75 * smoothstep(0.0, 0.09, t - COUGHS[k]) * (1.0 - smoothstep(0.16, 0.5, t - COUGHS[k])))
	for o: Vector2 in _toots:
		a = maxf(a, (1.15 + 0.04 * sin(t * 21.0)) * smoothstep(0.0, 0.1, t - o.x) * (1.0 - smoothstep(0.0, 0.3, t - o.x - o.y)))
	return a


func _sounds() -> void:
	var at: Vector3 = _f.global_transform * _mouth
	for k: int in clampi(int(opt("coughs", 2)), 0, 3):
		if _once("cough%d" % k, COUGHS[k]):
			Kit.say(self, ["wake_cough", "engine_cough"], at, 0.72 + 0.1 * k, -3.0 if k == 1 else -7.0)
	var pitch: float = float(opt("pitch", 1.0 if _wide > 0.5 else 1.3))
	for i: int in _toots.size():
		var o: Vector2 = _toots[i]
		if _once("toot%d" % i, o.x):
			Kit.say(self, ["wake_toot" if o.y > 0.4 else "wake_toot_short", "wake_toot", "steam"], at, pitch, -2.0)
		if bool(opt("answer", true)) and _once("far%d" % i, _last + 1.0 + o.x - _first_toot()):
			_answer(pitch, o.y)


## Somewhere past the horizon, behind the landmark, the same tune comes back lower.
func _answer(pitch: float, long: float) -> void:
	var away: Vector3 = -_f.global_basis.z
	var at: Vector3 = _f.global_position + away * FAR_M
	# play_at takes 6 dB off for each doubling past 14 m: the level says the rest.
	Kit.say(self, ["wake_toot_far", "wake_toot", "steam"], at, pitch * (0.74 if long > 0.4 else 0.78), 9.0)


func _once(what: String, when: float) -> bool:
	if t < when or _said.has(what):
		return false
	_said[what] = true
	return true
