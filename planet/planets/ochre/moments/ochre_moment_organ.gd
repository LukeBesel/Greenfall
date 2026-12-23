extends OchreMoment
## The wind organ at Bench Cut. B shift bolted seven old drill pipes upright at the edge of the yard
## for the wind to play. Three have fallen: Lumi puts them up again. Then the organ plays the shift's
## song in four phrases of 3 to 6 notes, and he plays each one back by going to the pipes and pressing E.
##
## A sounding pipe can be seen as well as heard: its ring glows, its cloth streams, its lid lifts and
## dust puffs from its mouth. No note is a failure: what counts is that the last notes played are the
## phrase; after a wrong one the organ plays the phrase again, softly.
##
## Saved in state(): "up" ("1010101", which pipes stand) and "phrases" (how many were played back).
## Everything that moves is moved by _step(), so nothing outlives clear().

const N: int = 7
const FALLEN: Array[int] = [1, 3, 5]
const LIE_YAW: Dictionary = {1: 0.2, 3: -0.16, 5: 0.24}
const CENTER := Vector2(-13.0, 21.0)            # in the base's frame, on the open side of the yard
const YAW: float = -0.554                       # +Z away from the yard: Lumi comes in by the open side
const BOW_R: float = 5.0
const BOW_STEP: float = 0.454                   # 26 degrees: 2.25 m from pipe to pipe
const FRONT_M: float = 1.05                     # where Lumi stands to play a pipe
const POST_H: float = 2.3
const RING_Y: float = 1.62
const CLOTH_Y: float = 2.12
const CLOTH_L: float = 1.35
const VANE := Vector3(0.0, 0.0, -1.0)
const PAINT: Array[String] = ["#9c3b2a", "#c4702c", "#d3a63a", "#6f8b45", "#3f8a86", "#4a6a9a", "#83558a"]  # low to high

## The song: [pipe, beats]. Pipes are the steps of one pentatonic scale from A3 (Audio.scale_pitch).
const SONG: Array = [
	[[2, 1.0], [3, 1.0], [5, 2.0]],
	[[4, 1.0], [3, 1.0], [1, 1.0], [2, 2.0]],
	[[2, 1.0], [3, 1.0], [5, 1.0], [6, 1.0], [5, 2.0]],
	[[2, 1.0], [4, 1.0], [3, 1.0], [1, 1.0], [2, 1.0], [0, 3.0]],
]
const BEAT_S: float = 0.74
const TONE: String = "ochre_organ_pipe"
const RATE: int = 22050

const LISTEN_M: float = 13.0                    # nearer than this he hears a phrase
const NEAR_M: float = 60.0                      # and nearer than this things move
const RISE_S: float = 1.5
const PENNANTS: int = 5                         # between two pipes, when the song is whole

static var _tone_job: int = -1
static var _tone: PackedByteArray

var _f: Transform3D                             # the bow's middle, +Z away from the yard
var _p: Array[Transform3D] = []                 # each pipe's foot, +Z to the middle
var _loose: Dictionary = {}                     # pipe -> its Node3D, for one that lies or is being raised
var _lie_solid: Dictionary = {}                 # pipe -> StaticBody3D
var _uses: Dictionary = {}                      # pipe -> [Node3D], what has its prompt
var _rise: Dictionary = {}                      # pipe -> 0..1 on its way up
var _caps: Array[MeshInstance3D] = []
var _rings: MultiMesh
var _cloths: MultiMesh
var _light: OmniLight3D
var _vane: Node3D
var _vane_turn: float = 0.0                     # turns still to go
var _plants: MultiMeshInstance3D
var _grow: float = 1.0
var _shown_done: bool = false

var _clock: float = 0.0
var _queue: Array[Vector2] = []                 # [when, pipe]: what the organ is about to play
var _queue_db: float = 0.0
var _since: PackedFloat32Array = []             # seconds since each pipe sounded
var _level: PackedFloat32Array = []             # what is shown of it, 0..1
var _next: float = -1.0                         # seconds until the organ plays again by itself, -1: it waits
var _offers: int = 0                            # times it played again unasked since Lumi did something
var _here: bool = false
var _played: Array[int] = []                    # Lumi's last notes
var _misses: int = 0
var _swept: int = 0                             # the site node whose scatter was cleared away


func base() -> int:
	return 3


func parts() -> int:
	return FALLEN.size() + SONG.size()


func plan() -> void:
	var xf: Transform3D = on_ground(CENTER.x, CENTER.y, YAW)
	keep_free("bow", xf.translated_local(Vector3(0.0, 0.0, 2.5)), Vector2(9.5, 9.0))


# --- What is saved ---------------------------------------------------------------------------------

func is_up(i: int) -> bool:
	return _bits()[i] == "1"


func _bits() -> String:
	var all_but_fallen: String = ""
	for i: int in N:
		all_but_fallen += "0" if i in FALLEN else "1"
	var s: String = str(state().get("up", all_but_fallen))
	return s if s.length() == N else all_but_fallen


func phrases() -> int:
	return clampi(int(state().get("phrases", 0)), 0, SONG.size())


## All seven stand and none is still on its way up.
func _whole() -> bool:
	return not _bits().contains("0") and _rise.is_empty()


func _done_parts() -> int:
	return FALLEN.size() - _bits().count("0") + phrases()


func finish_all() -> void:
	state()["up"] = "1".repeat(N)
	state()["phrases"] = SONG.size()
	set_count(parts())


# --- Building --------------------------------------------------------------------------------------

func build() -> void:
	clear()
	_start_tone()
	set_count(maxi(count(), _done_parts()))
	_f = on_ground(CENTER.x, CENTER.y, YAW)
	for i: int in N:
		var a: float = (i - 3) * BOW_STEP
		var at: Vector3 = _f * Vector3(-sin(a) * BOW_R, 0.0, cos(a) * BOW_R)  # the low pipes on his left
		_p.append(ground_xf(at.normalized(), _f.origin - at))
		_since.append(99.0)
		_level.append(0.0)
	_sweep()
	var inv: Transform3D = _f.affine_inverse()
	put(kit(1, func(b: KitMesh.Builder) -> void:
		for i: int in N:
			_stand_into(b, inv * _p[i], i)
			if is_up(i):
				_pipe_into(b, inv * _p[i], i)
			if i > 0:
				b.rod("rusty", inv * _p[i - 1] * Vector3(_fork(i - 1), POST_H - 0.12, 0.0), inv * _p[i] * Vector3(-_fork(i), POST_H - 0.12, 0.0), 0.05)
		_bench_into(b)), _f)
	var cap: Mesh = _cap_mesh()
	for i: int in N:
		solid(_p[i], Vector3(_fork(i) * 2.0 + 0.14, POST_H, 0.72))
		var c := MeshInstance3D.new()
		c.mesh = cap
		KitMat.apply(c, "repaired", false)
		_caps.append(c)
		if is_up(i):
			add_child(c)
			_set_cap(i, 0.0)
			_play_use(i)
		else:
			_lay(i)
	solid(_f * Transform3D(Basis(), VANE), Vector3(0.36, 1.7, 0.36))
	solid(_f * _bench_xf(), Vector3(2.3, 0.56, 0.5))
	_build_shown()
	_build_vane()
	if is_done():
		_show_done(false)
	_show(true)
	_here = false
	_next = -1.0
	set_process(false)


func clear() -> void:
	for c: MeshInstance3D in _caps:
		if is_instance_valid(c) and c.get_parent() == null:
			c.free()
	super()
	for a: Array in [_p, _caps, _queue, _played]:
		a.clear()
	for d: Dictionary in [_loose, _lie_solid, _uses, _rise]:
		d.clear()
	_since.clear()
	_level.clear()
	_shown_done = false
	_vane = null
	_light = null
	_plants = null
	_swept = 0
	_misses = 0
	_vane_turn = 0.0
	set_process(false)


static func pipe_h(i: int) -> float:
	return lerpf(5.3, 2.75, float(i) / (N - 1))


static func pipe_r(i: int) -> float:
	return lerpf(0.2, 0.135, float(i) / (N - 1))


## How far each of the two posts stands beside its pipe's middle.
static func _fork(i: int) -> float:
	return pipe_r(i) + 0.13


## The footing and the two posts a pipe is clamped between.
func _stand_into(b: KitMesh.Builder, t: Transform3D, i: int) -> void:
	var w: float = _fork(i)
	b.box("concrete", Vector3(w * 2.0 + 0.4, 0.5, 0.74), t * KitMesh.xf(Vector3(0, 0.08, 0)), 0.05)
	for s: float in [-1.0, 1.0]:
		b.box("paint:#a8803a", Vector3(0.1, POST_H - 0.3, 0.16), t * KitMesh.xf(Vector3(s * w, 0.3 + (POST_H - 0.3) * 0.5, 0)), 0.012)
		b.box("dark_steel", Vector3(0.16, 0.05, 0.34), t * KitMesh.xf(Vector3(s * w, 0.355, 0)), 0.01)
		for z: float in [-0.125, 0.125]:
			b.cyl("steel", 0.022, 0.06, t * KitMesh.xf(Vector3(s * w, 0.37, z)), 0.004, 6)


## An old drill pipe: thick threaded joints at its ends, a mouth cut in its front as in an organ
## pipe, a painted band, and the two clamps that hold it.
func _pipe_into(b: KitMesh.Builder, t: Transform3D, i: int) -> void:
	var r: float = pipe_r(i)
	var h: float = pipe_h(i)
	var y0: float = 0.34
	b.cyl("rusty", r, h - y0, t * KitMesh.xf(Vector3(0, y0, 0)), 0.015, 18)
	b.cyl("dark_steel", r + 0.03, 0.34, t * KitMesh.xf(Vector3(0, y0, 0)), 0.02, 18)
	b.cyl("dark_steel", r + 0.03, 0.3, t * KitMesh.xf(Vector3(0, h - 0.3, 0)), 0.02, 18)
	for k: int in 3:
		b.cyl("steel", r + 0.012, 0.022, t * KitMesh.xf(Vector3(0, y0 + 0.37 + k * 0.04, 0)), 0.004, 18)
	b.cyl("paint:" + PAINT[i], r + 0.008, 0.3, t * KitMesh.xf(Vector3(0, RING_Y - 0.15, 0)), 0.004, 18)
	b.box("rubber", Vector3(r * 1.1, 0.13, 0.06), t * KitMesh.xf(Vector3(0, 0.98, r - 0.018)), 0.004)
	b.box("steel", Vector3(r * 1.35, 0.17, 0.02), t * KitMesh.xf(Vector3(0, 1.12, r + 0.012), Vector3(14, 0, 0)), 0.004)
	for y: float in [0.8, POST_H - 0.28]:
		for z: float in [-1.0, 1.0]:
			b.box("steel", Vector3(_fork(i) * 2.0 + 0.16, 0.075, 0.03), t * KitMesh.xf(Vector3(0, y, z * (r + 0.02))), 0.006)
		for s: float in [-1.0, 1.0]:
			b.rod("dark_steel", t * Vector3(s * (_fork(i) + 0.02), y, -r - 0.07), t * Vector3(s * (_fork(i) + 0.02), y, r + 0.07), 0.016)


## Where the shift sat: two sleepers on blocks, by the way in.
func _bench_xf() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.62), Vector3(-4.3, 0.0, -3.6))


func _bench_into(b: KitMesh.Builder) -> void:
	var t: Transform3D = _bench_xf()
	for x: float in [-0.8, 0.8]:
		b.box("concrete", Vector3(0.34, 0.5, 0.42), t * KitMesh.xf(Vector3(x, 0.19, 0)), 0.03)
	for z: float in [-0.13, 0.13]:
		b.box("paint:#5a4030", Vector3(2.3, 0.13, 0.23), t * KitMesh.xf(Vector3(0, 0.5, z)), 0.018)


## The rain lid on a pipe's top, one unit in radius, its hinge at the origin.
func _cap_mesh() -> Mesh:
	var b := KitMesh.Builder.new(5231, OchreSites.KIT_PALETTE, "repaired")
	b.cyl("paint:#b8452c", 1.14, 0.14, KitMesh.xf(Vector3(0, 0.0, 1.0)), 0.03, 18)
	b.box("dark_steel", Vector3(0.6, 0.34, 0.5), KitMesh.xf(Vector3(0, 0.02, -0.25)), 0.04)
	return b.commit()


func _set_cap(i: int, open: float) -> void:
	var r: float = pipe_r(i)
	var hinge := Transform3D(Basis(Vector3.RIGHT, -1.05 * open) * Basis.from_scale(Vector3.ONE * r), Vector3(0, pipe_h(i) + 0.005, -r))
	_caps[i].global_transform = _pipe_xf(i) * hinge


## Where a pipe's foot is now: in its clamp, or on the ground behind it, or between the two.
func _pipe_xf(i: int) -> Transform3D:
	if not _loose.has(i):
		return _p[i]
	var k: float = smoothstep(0.0, 1.0, float(_rise.get(i, 0.0)))
	var lie: float = 1.0 - k
	var at := Vector3(0.0, (pipe_r(i) + 0.03) * lie, -0.72 * lie)
	return _p[i] * Transform3D(Basis(Vector3.UP, float(LIE_YAW[i]) * lie) * Basis(Vector3.RIGHT, -PI * 0.5 * lie), at) * Transform3D(Basis(), Vector3(0, -0.34 * lie, 0))


func _lay(i: int) -> void:
	var n := Node3D.new()
	n.add_child(kit(10 + i, func(b: KitMesh.Builder) -> void: _pipe_into(b, Transform3D.IDENTITY, i)))
	add_child(n)
	add_child(_caps[i])
	_loose[i] = n
	n.global_transform = _pipe_xf(i)
	_set_cap(i, 0.0)
	var mid: Transform3D = _p[i] * Transform3D(Basis(Vector3.UP, float(LIE_YAW[i])), Vector3.ZERO)
	mid = mid.translated_local(Vector3(0, 0, -0.72 - pipe_h(i) * 0.5))
	_lie_solid[i] = solid(mid, Vector3(0.46, 0.42, pipe_h(i)))
	var words: String = tr("%s   put the pipe up")
	_uses[i] = [use_at(_p[i], words, _raise.bind(i), 2.4), use_at(mid, words, _raise.bind(i), 2.4)]


func _play_use(i: int) -> void:
	_uses[i] = [use_at(_p[i], tr("%s   play the pipe"), play_pipe.bind(i), 1.9)]


## The rings, the cloths (and the pennants between the pipes for later) and the one light.
func _build_shown() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.2
	torus.rings = 24
	torus.ring_segments = 8
	_rings = _many(torus, preload("res://planet/planets/ochre/moments/ochre_moment_organ_ring.gdshader"), N)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 12:
		for v: Vector2 in [Vector2(0, k), Vector2(1, k), Vector2(1, k + 1), Vector2(0, k), Vector2(1, k + 1), Vector2(0, k + 1)]:
			st.set_uv(Vector2(v.x, v.y / 12.0))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3((v.x - 0.5) * 0.15, -v.y / 12.0, 0.0))
	_cloths = _many(st.commit(), preload("res://planet/planets/ochre/moments/ochre_moment_organ_cloth.gdshader"), N + (N - 1) * PENNANTS)
	_cloths.visible_instance_count = N
	for i: int in N:
		_rings.set_instance_color(i, Color(PAINT[i]).srgb_to_linear())
		_cloths.set_instance_color(i, Color(PAINT[i]).lightened(0.12).srgb_to_linear())
	_light = OmniLight3D.new()
	_light.light_color = OchreLampLine.WARM
	_light.omni_range = 4.5
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)


func _many(mesh: Mesh, shader: Shader, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = shader
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-8, -1, -8), Vector3(16, 9, 16))
	mmi.visibility_range_end = 260.0
	put(mmi, _f)
	return mm


## The small wind vane in the middle: the organ's own voice. E at it plays the phrase once more.
func _build_vane() -> void:
	put(kit(2, func(b: KitMesh.Builder) -> void:
		b.cyl("concrete", 0.24, 0.3, KitMesh.xf(Vector3(0, -0.12, 0)), 0.03, 14)
		b.cyl("paint:#a8803a", 0.04, 1.45, KitMesh.xf(Vector3(0, 0.15, 0)), 0.006, 10)
		b.cyl("steel", 0.065, 0.1, KitMesh.xf(Vector3(0, 1.52, 0)), 0.01, 12)), _f * Transform3D(Basis(), VANE))
	_vane = kit(3, func(b: KitMesh.Builder) -> void:
		b.rod("steel", Vector3(-0.42, 0, 0), Vector3(0.5, 0, 0), 0.02)
		b.box("paint:#b8452c", Vector3(0.38, 0.34, 0.016), KitMesh.xf(Vector3(0.42, 0.02, 0)), 0.004)
		b.box("paint:#e3d3b0", Vector3(0.1, 0.342, 0.018), KitMesh.xf(Vector3(0.42, 0.02, 0)), 0.004)
		b.add("paint:#b8452c", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 1), Vector3(0.1, 0, 1), Vector3(0, 0.24, 1)]), 12), KitMesh.xf(Vector3(-0.42, 0, 0), Vector3(0, 0, 90)))
		b.cyl("steel", 0.03, 0.1, KitMesh.xf(Vector3(0, -0.05, 0)), 0.005, 10))
	_set_vane()
	if _whole():
		_vane_use()


func _vane_use() -> void:
	use_at(_f * Transform3D(Basis(), VANE), _vane_words, _ask_again, 1.9)


func _vane_words() -> String:
	return (tr("%s   let the wind play") if is_done() else tr("%s   play it again")) % "E"


func _set_vane() -> void:
	if _vane != null:
		put(_vane, _f * Transform3D(Basis(Vector3.UP, 0.25 - TAU * smoothstep(0.0, 1.0, _vane_turn)), VANE + Vector3(0, 1.68, 0)))


## What stays: pennants in the pipes' colours from top to top, and green at their feet.
func _show_done(grow: bool) -> void:
	if _shown_done:
		return
	_shown_done = true
	var inv: Transform3D = _f.affine_inverse()
	var ends: Array[Vector3] = []
	for i: int in N:
		ends.append(inv * _p[i] * Vector3(0, pipe_h(i) - 0.36, 0))
	put(kit(4, func(b: KitMesh.Builder) -> void:
		for i: int in range(1, N):
			var pts := PackedVector3Array()
			for k: int in 9:
				pts.append(_hang(ends[i - 1], ends[i], k / 8.0))
			b.tube("rubber", pts, 0.012, 5)), _f)
	var j: int = N
	for i: int in range(1, N):
		var along: Vector3 = (ends[i] - ends[i - 1]).slide(Vector3.UP).normalized()
		for k: int in PENNANTS:
			var basis_ := Basis(along, Vector3.UP, along.cross(Vector3.UP)) * Basis.from_scale(Vector3.ONE * 0.42)
			_cloths.set_instance_transform(j, Transform3D(basis_, _hang(ends[i - 1], ends[i], (k + 0.5) / PENNANTS)))
			_cloths.set_instance_color(j, Color(PAINT[(i + k * 2) % N]).lightened(0.12).srgb_to_linear())
			_cloths.set_instance_custom_data(j, Color(0.12, fmod(j * 0.37, 1.0), 1.0, 0.0))
			j += 1
	_cloths.visible_instance_count = _cloths.instance_count
	_plants = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = OchreProps.agave(2)
	mm.instance_count = (N - 1) * 2
	_plants.multimesh = mm
	put(_plants, _f)
	_grow = 0.0 if grow else 1.0
	_set_plants()


static func _hang(a: Vector3, b: Vector3, k: float) -> Vector3:
	return a.lerp(b, k) - Vector3(0, 0.22 * 4.0 * k * (1.0 - k), 0)


func _set_plants() -> void:
	var inv: Transform3D = _f.affine_inverse()
	for k: int in _plants.multimesh.instance_count:
		@warning_ignore("integer_division")
		var i: int = k / 2
		var mid: Transform3D = (inv * _p[i]).interpolate_with(inv * _p[i + 1], 0.5)
		var s: float = (0.52 + 0.13 * (k % 3)) * maxf(smoothstep(0.0, 1.0, _grow), 0.01)
		var at: Vector3 = mid * Vector3(-0.32 + 0.64 * (k % 2), -0.04, -0.75 - 0.35 * (k % 2))
		_plants.multimesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, k * 1.7) * Basis.from_scale(Vector3.ONE * s), at))


## The base strews scrap, stones and palms over its outer ground, anew at every level: none in the bow.
func _sweep() -> void:
	var p: SitePrefab = _site()
	if p == null or p.content == null or p.content.get_instance_id() == _swept:
		return
	_swept = p.content.get_instance_id()
	var mid: Vector3 = _f * Vector3(0, 0, 2.5)
	for n: Node in p.content.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
			continue
		for i: int in mm.instance_count:
			var xf: Transform3D = mm.get_instance_transform(i)
			if ((n as Node3D).global_transform * xf.origin).distance_to(mid) < 10.0:
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), xf.origin - Vector3(0, 6, 0)))


func _site() -> SitePrefab:
	return all.sites().sm.prefab(base()) if can_build() else null


# --- Playing ---------------------------------------------------------------------------------------

func _raise(i: int) -> void:
	if is_up(i):
		return
	var bits: String = _bits()
	bits[i] = "1"
	state()["up"] = bits
	set_count(maxi(count(), _done_parts()))
	for n: Node3D in _uses[i]:
		drop_use(n)
	_uses.erase(i)
	(_lie_solid[i] as Node).queue_free()
	_lie_solid.erase(i)
	_rise[i] = 0.0001
	Audio.play_at("servo", _p[i].origin, 0.7, -8.0)
	Vfx.burst("dust", _p[i] * Vector3(0, 0.3, -1.6), Color(0.78, 0.54, 0.38, 0.6), 1.0)
	set_process(true)


func _landed(i: int) -> void:
	_rise.erase(i)
	(_loose[i] as Node3D).global_transform = _p[i]
	_loose.erase(i)
	_set_cap(i, 0.0)
	_play_use(i)
	Audio.play_at("clank", _p[i].origin, 0.7, -7.0)
	_sound(i, -4.0)
	did_part(count(), _p[i] * Vector3(0, 0.5, 0.4), "")
	if _whole():
		_vane_use()
		say(tr("B shift built this for the wind. It plays a line. Watch the cloths, then play it back."))
		_misses = 0
		_next = 3.5


## The phrase the organ asks for now (-1: none).
func _phrase() -> int:
	return phrases() if _whole() and phrases() < SONG.size() else -1


static func notes(phrase: int) -> Array[int]:
	var out: Array[int] = []
	for n: Array in SONG[phrase]:
		out.append(int(n[0]))
	return out


## Lumi presses E at a pipe. It always sounds; what counts is whether his last notes are the phrase.
func play_pipe(i: int) -> void:
	_queue.clear()
	_offers = 0
	_sound(i, -3.0)
	set_process(true)
	var ph: int = _phrase()
	if ph < 0:
		_next = randf_range(70.0, 120.0) if is_done() else -1.0
		return
	var want: Array[int] = notes(ph)
	var before: int = _right(want)
	_played.append(i)
	if _played.size() > want.size():
		_played.pop_front()
	var n: int = _right(want)
	if n == want.size():
		_phrase_done(ph, i)
	elif n <= before:
		_misses += 1
		_next = 1.7
	else:
		_next = 14.0


## How many of the phrase's first notes his last notes are.
func _right(want: Array[int]) -> int:
	for n: int in range(mini(_played.size(), want.size()), 0, -1):
		if _played.slice(_played.size() - n) == want.slice(0, n):
			return n
	return 0


func _phrase_done(ph: int, i: int) -> void:
	state()["phrases"] = ph + 1
	_played.clear()
	_misses = 0
	_next = 4.5
	did_part(maxi(count(), _done_parts()), _p[i] * Vector3(0, 0.5, 0.4), tr("The wind organ plays again."))
	if is_done():
		_show_done(true)
		_next = 3.5
		say(tr("That is the whole song. Sam never gave it a name. The wind knows it now."))


## E at the vane.
func _ask_again() -> void:
	if not _whole():
		return
	_offers = 0
	_played.clear()
	_perform(-5.0)


## The organ plays: the phrase it asks for, or the whole song once that is known.
func _perform(db: float) -> void:
	_queue.clear()
	_queue_db = db
	_played.clear()
	_vane_turn = 1.0
	_next = -1.0
	set_process(true)
	var t: float = _clock + 0.9
	var ph: int = _phrase()
	for k: int in SONG.size():
		if ph >= 0 and k != ph:
			continue
		for n: Array in SONG[k]:
			_queue.append(Vector2(t, n[0]))
			t += float(n[1]) * BEAT_S


func _sound(i: int, db: float) -> void:
	_take_tone()
	_since[i] = 0.0
	Audio.play_at(TONE, _p[i].origin, Audio.scale_pitch(i), db, 0.0)
	Vfx.burst("dust", _p[i] * Vector3(0, 1.0, pipe_r(i) + 0.12), Color(0.85, 0.64, 0.46, 0.45), 0.5)
	_light.global_position = _p[i] * Vector3(0, RING_Y, 0.75)
	_light.set_meta("pipe", i)


# --- Time ------------------------------------------------------------------------------------------

func tend(lumi: Vector3) -> void:
	_sweep()
	var d: float = lumi.distance_to(_f.origin)
	var near: bool = d < NEAR_M
	if not near and is_processing():
		_queue.clear()
	if near != is_processing():
		set_process(near)
	var here: bool = d < LISTEN_M
	if here and not _here and _whole() and _next < 0.0 and _queue.is_empty():
		_offers = 0
		_next = 1.2 if not is_done() else 8.0
	_here = here


func _process(delta: float) -> void:
	_step(minf(delta, 0.25))


func _step(delta: float) -> void:
	if _p.is_empty():
		return
	_clock += delta
	for i: int in _rise.keys():
		_rise[i] = float(_rise[i]) + delta / RISE_S
		if float(_rise[i]) >= 1.0:
			_landed(i)
		else:
			(_loose[i] as Node3D).global_transform = _pipe_xf(i)
			_set_cap(i, 0.0)
	while not _queue.is_empty() and _queue[0].x <= _clock:
		_sound(int(_queue.pop_front().y), _queue_db)
		if _queue.is_empty():
			_next = randf_range(70.0, 120.0) if is_done() else 26.0
	if _next >= 0.0 and _queue.is_empty() and _whole():
		_next -= delta
		if _next < 0.0:
			_offer()
	if _vane_turn > 0.0:
		_vane_turn = maxf(0.0, _vane_turn - delta / 2.2)
		_set_vane()
	if _grow < 1.0 and _plants != null:
		_grow = minf(1.0, _grow + delta / 2.5)
		_set_plants()
	_show(false, delta)


## It plays unasked: the next phrase, one Lumi missed, or the whole song now and then. If he only
## stands about it plays a phrase twice more, then waits for the vane or for him to come back.
func _offer() -> void:
	if is_done():
		_perform(-11.0)
	elif _here and _offers < 3:
		_offers += 1
		_perform(-7.0)
	else:
		_next = -1.0


## What can be seen of each pipe's sound. `all_`: every one, also those that have not changed.
func _show(all_: bool, delta: float = 1.0) -> void:
	var by: int = _beside() if is_processing() else -1
	var hint: int = _due() if _misses >= 2 and _queue.is_empty() else -1
	var rest: float = 0.16 if is_done() else 0.0
	var inv: Transform3D = _f.affine_inverse()
	for i: int in N:
		_since[i] += delta
		var blow: float = smoothstep(0.0, 0.14, _since[i]) * (1.0 - smoothstep(0.55, 1.5, _since[i]))
		var glow: float = maxf(maxf(blow, rest), 0.5 if i == hint else (0.26 if i == by else 0.0))
		var up: float = 0.0 if _loose.has(i) else 1.0
		var level: float = blow * 2.0 + glow + up * 8.0
		if not all_ and is_equal_approx(level, _level[i]):
			continue
		_level[i] = level
		var at: Transform3D = inv * _p[i]
		_rings.set_instance_transform(i, at * Transform3D(Basis.from_scale(Vector3.ONE * maxf((pipe_r(i) + 0.012) * up, 0.0001)), Vector3(0, RING_Y, 0)))
		_rings.set_instance_custom_data(i, Color(glow, 0, 0, 0))
		# They stream along the bow, so that each shows its whole face to the middle.
		var knot := Vector3(_fork(i) + 0.16, CLOTH_Y, 0.06)
		_cloths.set_instance_transform(i, at * Transform3D(Basis.from_scale(Vector3.ONE * maxf(CLOTH_L * up, 0.0001)), knot))
		_cloths.set_instance_custom_data(i, Color(maxf(blow, 0.34 if is_done() else 0.08), i * 0.31, 0, 0))
		if not _loose.has(i):
			_set_cap(i, blow)
		if _light.get_meta("pipe", -1) == i:
			_light.light_energy = 1.3 * blow
			_light.visible = blow > 0.01


## The standing pipe Lumi would play with E now.
func _beside() -> int:
	var focus: Node3D = all.land.focus
	if not is_instance_valid(focus):
		return -1
	var best: int = -1
	var best_m: float = 1.9
	for i: int in N:
		var d: float = (_p[i].origin - focus.global_position).slide(_f.basis.y).length()
		if d < best_m and not _loose.has(i):
			best = i
			best_m = d
	return best


# --- What the card asks ----------------------------------------------------------------------------

## The next right pipe (-1: no phrase is asked for).
func _due() -> int:
	var ph: int = _phrase()
	return notes(ph)[_right(notes(ph))] if ph >= 0 else -1


## Where Lumi stands to use a pipe.
func front(i: int) -> Vector3:
	return _p[i] * Vector3(0, 0, FRONT_M)


func target() -> Variant:
	if not built or _p.is_empty() or is_done():
		return null
	var best: Variant = null
	var lumi: Vector3 = all.land.focus.global_position
	for i: int in FALLEN:
		if not is_up(i) and (best == null or front(i).distance_to(lumi) < (best as Vector3).distance_to(lumi)):
			best = front(i)
	if best != null:
		return best
	return front(_due()) if _due() >= 0 else _f.origin


## Not while a pipe is on its way up or the organ plays: then he watches. And only once the pipe that is
## due is the nearest, or his E would play the one he walks past.
func wants_press() -> bool:
	if _bits().contains("0"):
		return true
	return _whole() and _queue.is_empty() and (_due() < 0 or _nearest() == _due())


func _nearest() -> int:
	var lumi: Vector3 = all.land.focus.global_position
	var best: int = 0
	for i: int in N:
		if front(i).distance_squared_to(lumi) < front(best).distance_squared_to(lumi):
			best = i
	return best


# --- The sound of a pipe ---------------------------------------------------------------------------

## One soft pipe note, A3: a little breath, then the tone, then it fades. Made once, on a worker.
func _start_tone() -> void:
	if _tone_job < 0 and not Audio.has_sound(TONE):
		_tone_job = WorkerThreadPool.add_task(_make_tone)


func _take_tone() -> void:
	if _tone_job < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_tone_job)
	_tone_job = -1
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = _tone
	_tone = PackedByteArray()
	Audio.override(TONE, [w])


func _exit_tree() -> void:
	_take_tone()


static func _make_tone() -> void:
	var secs: float = 2.3
	var n: int = int(secs * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7261
	var low: float = 0.0
	var phase: float = 0.0
	for k: int in n:
		var t: float = float(k) / RATE
		phase += TAU * 220.0 * (1.0 + 0.0022 * sin(TAU * 4.6 * t) * minf(t, 1.0)) / RATE
		var env: float = smoothstep(0.0, 0.075, t) * (1.0 - smoothstep(0.7, secs, t))
		var bright: float = 1.0 - 0.45 * t / secs
		var x: float = sin(phase) + bright * (0.3 * sin(phase * 2.0) + 0.17 * sin(phase * 3.0) + 0.05 * sin(phase * 5.0))
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.22
		var breath: float = low * (0.05 + 0.3 * exp(-t * 22.0))
		data.encode_s16(k * 2, int(clampf((x * 0.24 + breath * 0.5) * env, -1.0, 1.0) * 32000.0))
	_tone = data


# --- For the preview (tools/ochre_moment_preview.gd) -----------------------------------------------

class Legs extends InputSource:
	var world_space: bool = true
	var enabled: bool = true
	var way := Vector3.ZERO

	func get_world_move(_cam_yaw: float) -> Vector3:
		return way


## Plays it as a person does: walks to the pipes, watches what the organ shows, plays that back. One
## wrong note and one look at the vane are part of it.
func demo(preview: Node) -> void:
	await preview.call("go", _f * Vector3(0, 0, -6.0))
	if not DevHooks.has("ochre-moment-shots"):
		for i: int in N:
			await _walk(preview, front(i))
	for i: int in FALLEN:
		await _walk(preview, front(i))
		await preview.call("press")
		await preview.call("wait", 2.2)
		preview.call("check", "pipe %d stands" % i, is_up(i) and not _loose.has(i))
	await preview.call("picture", self)
	for ph: int in SONG.size():
		var seen: Array[int] = await _watch(preview, ph == 0)
		preview.call("check", "phrase %d is shown: %s" % [ph + 1, seen], seen == notes(ph))
		if ph == 0:
			await _walk(preview, front(6))
			await preview.call("press")
			preview.call("check", "a wrong note solves nothing", phrases() == 0)
			preview.call("check", "and it is shown again", await _watch(preview, false) == notes(0))
		if ph == 1:
			await _walk(preview, _f * (VANE + Vector3(0, 0, 1.2)))
			await preview.call("press")
			preview.call("check", "the vane plays it again", await _watch(preview, false) == notes(1))
		for i: int in seen:
			await _walk(preview, front(i))
			preview.call("check", "the marker is at the next pipe", (target() as Vector3).distance_to(front(i)) < 0.1)
			var words: String = (all.world.get("interactables") as Interactables).prompt(all.land.focus.global_position)
			preview.call("check", "a prompt there: %s" % words, words != "")
			await preview.call("press")
		preview.call("check", "phrase %d is played back" % (ph + 1), phrases() == ph + 1)
	await preview.call("wait", 7.0)
	preview.call("check", "the wind plays the whole song", not _queue.is_empty())


## What a player sees: the pipes in the order in which they sound.
func _watch(preview: Node, shots: bool) -> Array[int]:
	var seen: Array[int] = []
	var coming: Array[Vector2] = []
	var pictured: bool = not shots
	for k: int in 900:
		await preview.call("wait", 0.03)
		for n: Vector2 in coming.slice(0, maxi(0, coming.size() - _queue.size())):
			seen.append(int(n.y))
		coming = _queue.duplicate()
		if not pictured and seen.size() == 1:
			pictured = true
			await preview.call("picture", self)
		elif not seen.is_empty() and _queue.is_empty():
			break
	await preview.call("wait", 0.6)
	return seen


## On his own wheels, so a way that is shut shows here.
func _walk(preview: Node, to: Vector3) -> void:
	var lumi: Patch = all.world.get("patch") as Patch
	if DevHooks.has("ochre-moment-shots"):  # drawing is slow: no walks in between
		lumi.place_on_sphere(to + _f.basis.y * 0.6, _f.basis.z)
		await preview.call("wait", 0.6)
		return
	var own: InputSource = lumi.input
	var legs := Legs.new()
	lumi.input = legs
	var off: Vector3 = Vector3.INF
	for k: int in 400:
		off = (to - lumi.global_position).slide(_f.basis.y)
		if off.length() < 0.35:
			break
		var via: Vector3 = off
		var here: Vector3 = _f.affine_inverse() * lumi.global_position
		var there: Vector3 = _f.affine_inverse() * to
		var near_vane: Vector3 = Geometry3D.get_closest_point_to_segment(VANE, Vector3(here.x, 0, here.z), Vector3(there.x, 0, there.z))
		if near_vane.distance_to(VANE) < 0.95 and Vector2(here.x, here.z).distance_to(Vector2(VANE.x, VANE.z)) < 2.2 and off.length() > 1.3:
			via = (_f.basis * Vector3(0, 0, 1.6) + off.normalized())
		legs.way = via.normalized() * clampf(off.length(), 0.35, 1.0)
		await get_tree().physics_frame
	legs.way = Vector3.ZERO
	lumi.input = own
	await preview.call("wait", 0.3)
	preview.call("check", "Lumi walks there (%.1f m off)" % (to - lumi.global_position).slide(_f.basis.y).length(), off.length() < 0.7)
