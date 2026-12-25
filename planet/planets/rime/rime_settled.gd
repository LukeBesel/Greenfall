extends MeshInstance3D
## What the cold has laid on a Rime base while nobody was there: a pillow of snow on every lamp post,
## lamp, table, drum and lantern, and a lip of ice with icicles along the eaves of the cabins. Once the
## base is woken it goes, from the middle of the yard outwards; the chimneys breathe instead
## (rime_breath.gdshader).
##
## The builders of a base say where (RimeHubSite.settled); bake() makes one mesh with one material out of
## it: one draw for the whole base, none once all has melted. Melting is one number in the shader, eased
## for THAW_S seconds and then still, and set at once when a base goes up or a save is loaded.

const SHADER := preload("res://planet/planets/rime/rime_settled.gdshader")
const BREATH := preload("res://planet/planets/rime/rime_breath.gdshader")
const THAW_S: float = 7.0
const SEE_M: float = 90.0          # from the base's middle (its edge is 44 m out): nothing is bigger than a table
const SEE_LOW_M: float = 62.0
const REACH_M: float = 46.0        # what lies this far from the middle melts last
const SPREAD: float = 0.3          # share of the thaw one pillow takes (as in the shader)
const ICICLE_GAP_M: float = 0.42
const PUFFS: int = 5
const PUFFS_LOW: int = 2


## Where snow and ice may lie: filled by the base's builders in site-local metres. Only things that stand
## there in every state of the base; what leaves with the ruin takes its own snow along.
class Spots:
	extends RefCounted
	var caps: Array = []       # [middle of the top, basis, half size, round, depth]
	var eaves: Array = []      # [from, to, outwards]
	var chimneys := PackedVector3Array()

	## The flat top of something: `size` across and along (metres), `depth` of snow in its middle.
	func top(o: Vector3, bs: Basis, pos: Vector3, size: Vector2, depth: float) -> void:
		caps.append([o + bs * pos, bs, size * 0.5, false, depth])

	func disc(p: Vector3, radius: float, depth: float) -> void:
		caps.append([p, Basis(), Vector2.ONE * radius, true, depth])

	## TideProps.lamp with the same numbers: on the head of the lamp.
	func lamp(o: Vector3, bs: Basis, pos: Vector3, out: Vector3) -> void:
		disc(o + bs * (pos + out * 0.42 + Vector3(0, 0.055, 0)), 0.15, 0.11)

	## RimeMoreBases._table with the same numbers: the table and its two benches.
	func table(o: Vector3, bs: Basis, pos: Vector3, ln: float) -> void:
		top(o, bs, pos + Vector3(0, 0.773, 0), Vector2(ln, 0.8), 0.15)
		for sd: float in [-1.0, 1.0]:
			top(o, bs, pos + Vector3(0, 0.468, sd * 0.72), Vector2(ln, 0.3), 0.1)

	## Along the upper edge of a wall whose outside is `out`; `gap`: x from and to (metres along), left free.
	func eave(o: Vector3, bs: Basis, from: Vector3, to: Vector3, out: Vector3, gap: Vector2 = Vector2.ZERO) -> void:
		var ln: float = from.distance_to(to)
		var along: Vector3 = (to - from) / maxf(ln, 0.001)
		for part: Vector2 in ([Vector2(0, ln)] if gap.y <= gap.x else [Vector2(0, gap.x), Vector2(gap.y, ln)]):
			if part.y - part.x > 0.5:
				eaves.append([o + bs * (from + along * part.x), o + bs * (from + along * part.y), bs * out])


var melt: float = 0.0
var breath: MeshInstance3D
var at_once: bool = false  # never eased: a film's set changes between two shots
## For checks: how much there is.
var pillows: int = 0
var icicles: int = 0
var triangles: int = 0

var _mat: ShaderMaterial
var _latest: float = 0.0  # the order() of what melts last
var _want: float = -1.0  # the melt that dress() last asked for
var _easing: Tween


## How far a base in this state has thawed: a ruin not at all, a woken one wholly. Not by how clean the
## land is: a standing base is not told when that changes.
static func thawed(stage: int) -> float:
	return 1.0 if stage >= 1 else 0.0


## Makes the meshes of `spots`. Nothing here draws from the site's own random numbers: the layout of the
## bases hangs on them.
func bake(spots: Spots, seed_v: int) -> void:
	name = "Settled"
	set_meta("no_collide", true)
	var low: bool = Settings.quality <= 0
	var made: Array = shape(spots, seed_v, low)
	pillows = spots.caps.size()
	for c: Color in made[2]:
		_latest = maxf(_latest, c.g)
	icicles = made[1]
	var arrays: Array = made[0]
	if not arrays.is_empty():
		@warning_ignore("integer_division")
		triangles = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh = am
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("snow_tex", AssetLib.tex("snow_02", "diff"))
		material_override = _mat
	_quiet(self, SEE_LOW_M if low else SEE_M)
	if not spots.chimneys.is_empty():
		breath = MeshInstance3D.new()
		breath.name = "Breath"
		breath.mesh = puffs(spots.chimneys, PUFFS_LOW if low else PUFFS)
		var m := ShaderMaterial.new()
		m.shader = BREATH
		breath.material_override = m
		breath.set_meta("no_collide", true)
		breath.extra_cull_margin = 4.0  # the puffs rise and drift in the shader
		breath.visible = false
		_quiet(breath, SEE_LOW_M if low else SEE_M)


## The snow's own node hides when all has melted, so the breath stands beside it, not under it.
func stand_in(group: Node3D) -> void:
	group.add_child(self)
	if breath != null:
		group.add_child(breath)


static func _quiet(mi: MeshInstance3D, see_m: float) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = see_m
	mi.visibility_range_end_margin = 6.0


## The base's state. At once the first time and behind the loading screen (the home base goes up as a ruin
## on every load and gets its saved level a little later), eased after that.
func dress(stage: int) -> void:
	if breath != null:
		breath.visible = stage >= 1
	var want: float = thawed(stage)
	var now: bool = _want < 0.0 or at_once or Loader.active or not is_inside_tree()
	if not now and is_equal_approx(want, _want):
		return  # the next level comes seconds after the waking: a thaw under way goes on
	_want = want
	if _easing != null:
		_easing.kill()
		_easing = null
	if now:
		_melt_to(want)
	else:
		_easing = create_tween()
		_easing.tween_method(_melt_to, melt, want, THAW_S).set_trans(Tween.TRANS_SINE)


func _melt_to(v: float) -> void:
	melt = v
	visible = mesh != null and v * (1.0 + SPREAD) - _latest < SPREAD - 0.0001
	if _mat != null:
		_mat.set_shader_parameter("melt", v)


# --- The shapes ---------------------------------------------------------------------------------------

class Made:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()     # r 1 for ice, g when it melts, b a number of its own, a its shade
	var uv := PackedVector2Array()
	var from := PackedFloat32Array()  # how far each corner is from where its piece shrinks to
	var i := PackedInt32Array()

	func add(p: Vector3, nrm: Vector3, foot: Vector3, col: Color, at: Vector2) -> void:
		v.append(p)
		n.append(nrm)
		c.append(col)
		uv.append(at)
		from.append_array([p.x - foot.x, p.y - foot.y, p.z - foot.z])


## [the arrays of one surface ([] when there is nothing), how many icicles, the corners' colours].
static func shape(spots: Spots, seed_v: int, low: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 31 + 77
	var m := Made.new()
	for cap: Array in spots.caps:
		_pillow(m, cap[0], cap[1], cap[2], cap[3], cap[4], rng)
	var hung: int = 0
	for e: Array in spots.eaves:
		hung += _eave(m, e[0], e[1], e[2], low, rng)
	if m.v.is_empty():
		return [[], 0, m.c]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = m.v
	arrays[Mesh.ARRAY_NORMAL] = m.n
	arrays[Mesh.ARRAY_COLOR] = m.c
	arrays[Mesh.ARRAY_TEX_UV] = m.uv
	arrays[Mesh.ARRAY_CUSTOM0] = m.from
	arrays[Mesh.ARRAY_INDEX] = m.i
	return [arrays, hung, m.c]


## 0 in the middle of the yard .. 1 at the base's edge: the order in which it melts.
static func order(p: Vector3) -> float:
	return clampf(Vector2(p.x, p.z).length() / REACH_M, 0.0, 1.0)


## A pillow of snow on a flat top: square with soft corners or round, a little over the edge, higher on
## one side as the wind left it.
static func _pillow(m: Made, at: Vector3, bs: Basis, half: Vector2, is_round: bool, depth: float, rng: RandomNumberGenerator) -> void:
	const RINGS: Array[Vector2] = [Vector2(0.98, -0.12), Vector2(1.05, 0.42), Vector2(0.84, 0.86), Vector2(0.45, 1.0)]
	var turns: int = 8 if maxf(half.x, half.y) < 0.4 else 16
	var first: int = m.v.size()
	var wind: float = rng.randf() * TAU
	var col := Color(0.0, order(at), rng.randf(), 1.0)
	var over: float = minf(0.05, minf(half.x, half.y) * 0.3)
	for r: int in RINGS.size():
		for k: int in turns:
			var a: float = TAU * k / turns
			var c := Vector2(cos(a), sin(a))
			var e: float = 1.0 if is_round else pow(pow(absf(c.x), 6.0) + pow(absf(c.y), 6.0), -1.0 / 6.0)
			var flat: Vector2 = c * e * half * RINGS[r].x
			if r == 1:
				flat = c * e * (half + Vector2.ONE * over * rng.randf_range(0.3, 1.0))
			var h: float = depth * RINGS[r].y * (1.0 + 0.22 * cos(a - wind) * RINGS[r].x + rng.randf_range(-0.07, 0.07))
			if r == 0:
				h = -0.012
			var p: Vector3 = at + bs * Vector3(flat.x, h, flat.y)
			m.add(p, Vector3.ZERO, at, Color(col.r, col.g, col.b, 0.72 if r == 0 else 1.0), Vector2(p.x + p.y, p.z + p.y))
	var mid: Vector3 = at + bs * Vector3(0, depth, 0)
	m.add(mid, Vector3.ZERO, at, col, Vector2(mid.x + mid.y, mid.z + mid.y))
	var from_i: int = m.i.size()
	for r: int in RINGS.size() - 1:
		for k: int in turns:
			var o0: int = first + r * turns + k
			var o1: int = first + r * turns + (k + 1) % turns
			m.i.append_array([o0 + turns, o0, o1, o0 + turns, o1, o1 + turns])
	var last: int = first + (RINGS.size() - 1) * turns
	for k: int in turns:
		m.i.append_array([m.v.size() - 1, last + k, last + (k + 1) % turns])
	for t: int in range(from_i, m.i.size(), 3):
		var a: Vector3 = m.v[m.i[t]]
		var n: Vector3 = (m.v[m.i[t + 2]] - a).cross(m.v[m.i[t + 1]] - a)
		for j: int in 3:
			m.n[m.i[t + j]] += n
	for j: int in range(first, m.v.size()):
		m.n[j] = m.n[j].normalized()


## A lip of ice along the edge p0 -> p1 and the icicles on it, unequal and in groups. Returns how many.
static func _eave(m: Made, p0: Vector3, p1: Vector3, out: Vector3, low: bool, rng: RandomNumberGenerator) -> int:
	if (p1 - p0).cross(Vector3.UP).dot(out) < 0.0:
		var p: Vector3 = p0
		p0 = p1
		p1 = p
	var ln: float = p0.distance_to(p1)
	var along: Vector3 = (p1 - p0) / ln
	var n: int = maxi(2, int(ln / ICICLE_GAP_M))
	var phase: float = rng.randf() * TAU
	var first: int = m.v.size()
	for k: int in n + 1:
		var foot: Vector3 = p0 + along * ln * k / n
		var fat: float = 0.0 if k == 0 or k == n else rng.randf_range(0.6, 1.15)
		var col := Color(1.0, order(foot), rng.randf(), 1.0)
		var at := Vector2(ln * k / n, 0.0)
		m.add(foot + Vector3(0, 0.045 * fat, 0), (out * 0.35 + Vector3.UP).normalized(), foot, col, at)
		m.add(foot + out * 0.055 * fat + Vector3(0, -0.02, 0), out, foot, col, at + Vector2(0, 0.06))
		m.add(foot + out * 0.02 * fat + Vector3(0, -0.02 - 0.07 * fat, 0), (out * 0.5 + Vector3.DOWN).normalized(), foot, col, at + Vector2(0, 0.12))
	for k: int in n:
		for j: int in 2:
			var a: int = first + k * 3 + j
			m.i.append_array([a, a + 3, a + 1, a + 1, a + 3, a + 4])
	var hung: int = 0
	for k: int in n:
		var r: float = rng.randf()
		var swell: float = 0.6 + 0.4 * sin(phase + k * 0.83)
		var side: float = rng.randf_range(0.25, 0.75)
		var own: float = rng.randf()
		if low and k % 2 == 1:
			continue
		var foot: Vector3 = p0 + along * ln * (k + side) / n + out * 0.022 + Vector3(0, -0.02, 0)
		var deep: float = lerpf(0.13, 0.66, r * r) * swell + 0.05
		_icicle(m, foot, deep, 0.014 + deep * 0.05, Color(1.0, clampf(order(foot) + 0.12 * own, 0.0, 1.0), own, 1.0))
		hung += 1
	return hung


static func _icicle(m: Made, foot: Vector3, deep: float, r: float, col: Color) -> void:
	const TURNS := 5
	var first: int = m.v.size()
	var lean := Vector3(cos(col.b * 40.0), 0, sin(col.b * 40.0)) * deep * 0.03
	for ring: Vector2 in [Vector2(1.0, 0.0), Vector2(0.56, 0.42)]:
		for k: int in TURNS:
			var c := Vector3(cos(TAU * k / TURNS), 0, sin(TAU * k / TURNS))
			m.add(foot + c * r * ring.x + Vector3(0, -deep * ring.y, 0) + lean * ring.y, (c + Vector3(0, -r / deep, 0)).normalized(), foot, col, Vector2(k * 0.03, deep * ring.y))
	m.add(foot + Vector3(0, -deep, 0) + lean, Vector3.DOWN, foot, col, Vector2(0, deep))
	for k: int in TURNS:
		var a: int = first + k
		var b: int = first + (k + 1) % TURNS
		m.i.append_array([a, a + TURNS, b, b, a + TURNS, b + TURNS, a + TURNS, m.v.size() - 1, b + TURNS])


## The puffs over the chimneys: squares with no size of their own, all four corners in one point. The
## shader spreads them towards the eye and lets them rise. Colour: r where in its rise a puff starts,
## g a number of its own, b the chimney's.
static func puffs(chimneys: PackedVector3Array, each: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i: int in chimneys.size():
		for k: int in each:
			var a: int = v.size()
			var col := Color(float(k) / each, fposmod(i * 0.37 + k * 0.618, 1.0), fposmod(i * 0.41 + 0.13, 1.0), 1.0)
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				v.append(chimneys[i])
				uv.append(q)
				c.append(col)
			idx.append_array([a, a + 2, a + 1, a, a + 3, a + 2])  # clockwise to the eye: the back of a face turns its normal round
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am
