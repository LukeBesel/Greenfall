class_name OchreFinishLife
extends Node3D
## [ochre-finish] Everything on the set of Ochre's finish film that is not rock or water
## (story/finish/ochre_finish_set.gd builds it and tells it the hour):
##   what grows      grass, flowers, reeds, palms: MultiMeshes that come up as the green follows the
##                   water (ochre_finish_plant.gdshader), so growing costs the processor nothing;
##   what was there  the dead digger and trucks, blowing sand; the same digger at work afterwards;
##   who helped      the player's robots along the stream, Lumi and Juno where the shot wants them;
##   the birds       white cranes over the pit, herons at the pond;
##   the lamp line   Sam's 332 lamps up the haul roads, round the rim and out to the other seven
##                   bases, waking from the lamp Lumi stands at (`wave`, metres along the roads).
## Numbers: data/planets/ochre/finish_shots.json "life", "machines", "robots", "birds", "lamps".

const PLANT := preload("res://story/finish/ochre_finish_plant.gdshader")
const DUST := preload("res://story/finish/ochre_finish_dust.gdshader")
const GLOW := preload("res://planet/planets/ochre/ochre_lamp_glow.gdshader")
const BEAM := preload("res://planet/planets/ochre/ochre_lamp_beam.gdshader")
const FAUNA := preload("res://art/shaders/fauna.gdshader")
const BEAM_M: float = 260.0

var set_: OchreFinishSet

var _rng := RandomNumberGenerator.new()
var _grown: Dictionary = {}   # mesh name -> [transforms, custom colours]
var _rocks: Dictionary = {}   # boulder seed -> transforms
var _lamps: Array = []        # [transform, metres along the roads from the lookout, metres outside the rim]
var _bases: Array = []        # [place, metres along the roads, landmark]
var _plant_mats: Array[ShaderMaterial] = []
var _before: Array[Node3D] = []
var _after: Array[Node3D] = []
var _dust: Array[ShaderMaterial] = []
var _glow_mat: ShaderMaterial
var _beams: Array = []        # [material, metres along the roads]
var _lamp_light: OmniLight3D
var _crew: Array = []         # [RobotVisual, from, to]
var _lumi: PatchModel
var _juno: GlimBot
var _flock: MultiMeshInstance3D
var _seats: Array[Vector4] = []
var _wheel: Node3D
var _shot: Dictionary = {}
var _dark: float = 0.0


func _cfg(key: String) -> Dictionary:
	return set_.cfg.get(key, {})


func _n(key: String, fallback: float) -> float:
	return float(_cfg("life").get(key, fallback))


# --- Planning (worker thread: numbers only) ----------------------------------------------------

func plan() -> void:
	_rng.seed = 4021
	var few: float = 0.5 if Settings.quality <= Settings.Quality.LOW else 1.0
	_plan_meadow(few)
	_plan_benches(few)
	_plan_pond(few)
	_plan_groves()
	_plan_lookout(few)
	_plan_rocks()
	_plan_lamps()


func _put(mesh: String, at: Vector3, big: float, metres: float, tall: float = 1.0) -> void:
	if not _grown.has(mesh):
		_grown[mesh] = [[], PackedColorArray()]
	var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(big, big * tall, big))
	(_grown[mesh][0] as Array).append(Transform3D(b, at))
	var cols: PackedColorArray = _grown[mesh][1]
	cols.append(Color(metres, _rng.randf(), _rng.randf(), 1.0))
	_grown[mesh][1] = cols


## The ground at an angle off the stream's own line and a pit radius: [place, metres from the stream, flat, across, level].
func _at(off: float, rho: float) -> Array:
	var th: float = set_._th0 + off
	var g: Array = set_.ground(th, rho)
	var w: Vector2 = set_.pit.world_at(th, rho)
	return [Vector3(w.x, float(g[0]), w.y), absf(angle_difference(set_.path_th(rho), th)) * rho * OchrePit.squash(th), g[2], g[3], g[1]]


func _clear(p: Vector3) -> bool:
	for e: Array in [["pump", 5.5], ["pump_wheel", 0.0]]:
		if e[1] > 0.0 and set_.anchors.has(e[0]) and p.distance_to((set_.anchors[e[0]] as Transform3D).origin) < e[1]:
			return false
	for c: Array in _cfg("life").get("keep_clear", []):  # [x, z, radius] from the pit's middle
		var q: Vector3 = set_.world_point("pit", Vector3(float(c[0]), 0.0, float(c[1])))
		if Vector2(p.x - q.x, p.z - q.z).length() < float(c[2]):
			return false
	return true


const FLOWERS: Array[String] = ["flower_poppy", "flower_daisy", "flower_lupin", "flower_aster", "flower_umbel"]


## Grass and flowers over the wide bench, thick by the stream and thinner away from it.
func _plan_meadow(few: float) -> void:
	var n: int = int(_n("meadow", 5200.0) * few)
	var spread: float = _n("meadow_wide", 60.0)
	for i: int in n:
		var d: float = 1.9 + pow(_rng.randf(), 1.7) * spread
		var rho: float = lerpf(OchrePit.FIELD_IN + 3.0, OchrePit.FIELD_OUT - 2.0, _rng.randf())
		if _rng.randf() < 0.72:  # most of it where the camera stands
			rho = _rng.randf_range(_n("meadow_from", 150.0), _n("meadow_to", 222.0))
		var off: float = d * (1.0 if _rng.randf() < _n("meadow_right", 0.6) else -1.0) / (rho * set_._sq0)
		var g: Array = _at(off + set_.path_th(rho) - set_._th0, rho)
		if not _clear(g[0]):
			continue
		var clump: float = set_._nz.get_noise_2d((g[0] as Vector3).x * 1.6, (g[0] as Vector3).z * 1.6)
		if clump < -0.28 and d > 5.0:
			continue
		var m: float = set_.metres_at(rho) + d * 1.15 + 9.0
		var r: float = _rng.randf()
		var at: Vector3 = g[0] - Vector3(0, 0.05, 0)
		if r < 0.8:
			_put("grass_a" if _rng.randf() < 0.45 else "grass_b", at, _rng.randf_range(0.42, 0.95) * (1.15 if d < 7.0 else 0.85), m)
		elif r < 0.93 and clump > -0.05:
			_put(FLOWERS[int(absf(clump * 9.0) + _rng.randf() * 1.6) % FLOWERS.size()], at, _rng.randf_range(0.3, 0.55), m + 8.0)
		elif r < 0.965:
			_put("bush_a" if _rng.randf() < 0.5 else "bush_b", at, _rng.randf_range(0.5, 1.0), m + 6.0)
		else:
			_put(["aloe", "agave"][_rng.randi() % 2], at, _rng.randf_range(0.8, 1.3), m + 4.0)
	# Reeds stand at the water's edge itself.
	var s: float = float(set_.marks["bench_top"]) + 2.0
	while s < float(set_.marks["pond"]) - 1.0:
		s += _rng.randf_range(0.7, 2.6)
		var p: Vector3 = set_.point_at(s)
		if set_._nz.get_noise_1d(s * 4.0) < -0.1:
			continue
		var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
		var xz := Vector2(p.x, p.z) + set_._right * side * _rng.randf_range(1.5, 2.5)
		_put("reed", Vector3(xz.x, set_.ground_at(xz) - 0.05, xz.y), _rng.randf_range(0.55, 0.95), s + 6.0)


## The upper benches: a green edge to every pool, palms along the crests.
func _plan_benches(few: float) -> void:
	for i: int in int(_n("bench_green", 2600.0) * few):
		var k: int = _rng.randi_range(0, OchrePit.N_UP - 1)
		var rho0: float = OchrePit.FIELD_OUT + OchrePit.STEP_P * k + OchrePit.WALL_W
		var d: float = 2.2 + pow(_rng.randf(), 1.5) * _n("bench_wide", 95.0)
		var a: float = _rng.randf_range(0.74, 0.9) if _rng.randf() < 0.55 else _rng.randf_range(0.03, 0.2)
		if d < 6.0:
			a = _rng.randf_range(0.05, 0.9)
		var rho: float = rho0 + a * 11.5
		var off: float = d * (1.0 if _rng.randf() < 0.5 else -1.0) / (rho * set_._sq0)
		var g: Array = _at(off + set_.path_th(rho) - set_._th0, rho)
		var at: Vector3 = g[0] - Vector3(0, 0.05, 0)
		var m: float = set_.metres_at(rho) + minf(d * 0.8, 16.0 + k * 3.0) + 6.0
		var r: float = _rng.randf()
		if r < 0.42:
			_put("grass_a", at, _rng.randf_range(0.6, 1.2), m)
		elif r < 0.62:
			_put("reed", at, _rng.randf_range(0.7, 1.15), m)
		elif r < 0.84:
			_put(FLOWERS[_rng.randi() % 5], at, _rng.randf_range(0.4, 0.7), m + 6.0)
		else:
			_put(["bush_a", "bush_b", "bush_c", "aloe", "agave"][_rng.randi() % 5], at, _rng.randf_range(0.7, 1.3), m + 6.0)
	for i: int in int(_n("bench_palms", 520.0)):
		var k: int = _rng.randi_range(0, OchrePit.N_UP - 1)
		var a: float = _rng.randf_range(0.76, 0.88) if _rng.randf() < 0.6 else _rng.randf_range(0.03, 0.13)
		var rho: float = OchrePit.FIELD_OUT + OchrePit.STEP_P * k + OchrePit.WALL_W + a * 11.5
		var off: float = _rng.randf_range(-2.2, 2.2)
		if set_._nz.get_noise_2d(off * 260.0, k * 60.0) < -0.12:  # they stand in groups
			continue
		var g: Array = _at(off, rho)
		if absf((g[0] as Vector3).y - OchrePit.STEP_H * (k + 1)) > 1.6 or float(g[1]) < 3.5:
			continue
		_put("palm_%d" % (2 + _rng.randi() % 3), g[0] - Vector3(0, 0.1, 0), _rng.randf_range(0.7, 1.25), set_.metres_at(rho) + minf(float(g[1]) * 0.8, 60.0 + k * 3.0) + 10.0)


## The pit's floor: reeds in the shallows, grass and palms behind the beach.
func _plan_pond(few: float) -> void:
	var m0: float = float(set_.marks["pond"])
	for i: int in int(_n("pond_reeds", 620.0) * few):
		var off: float = _rng.randf_range(-PI, PI)
		if set_._nz.get_noise_1d(off * 120.0 + 70.0) < 0.02:
			continue
		var g: Array = _at(off, _rng.randf_range(28.6, 31.2))
		_put("reed", g[0] - Vector3(0, 0.1, 0), _rng.randf_range(0.7, 1.35), m0 + absf(off) * 9.0)
	for i: int in int(_n("pond_green", 1500.0) * few):
		var off: float = _rng.randf_range(-PI, PI)
		var rho: float = _rng.randf_range(31.4, 39.6) if _rng.randf() < 0.7 else _rng.randf_range(44.5, 53.0)
		var g: Array = _at(off, rho)
		if float(g[1]) < 2.0:
			continue
		var at: Vector3 = g[0] - Vector3(0, 0.05, 0)
		var m: float = m0 + absf(off) * 9.0 + 6.0
		if _rng.randf() < 0.72:
			_put("grass_a" if _rng.randf() < 0.5 else "grass_b", at, _rng.randf_range(0.5, 1.05), m)
		elif _rng.randf() < 0.7:
			_put(FLOWERS[_rng.randi() % 5], at, _rng.randf_range(0.35, 0.6), m + 5.0)
		else:
			_put(["bush_a", "bush_b", "aloe", "agave"][_rng.randi() % 4], at, _rng.randf_range(0.6, 1.2), m + 5.0)
	for i: int in int(_n("pond_palms", 34.0)):
		var off: float = _rng.randf_range(-PI, PI)
		var g: Array = _at(off, _rng.randf_range(33.5, 39.0))
		if float(g[1]) < 4.0:
			continue
		_put("palm_%d" % (2 + _rng.randi() % 3), g[0] - Vector3(0, 0.1, 0), _rng.randf_range(0.7, 1.15), m0 + absf(off) * 7.0)


## Groves on the wide bench: palms in clusters with bushes under them.
func _plan_groves() -> void:
	for c: int in int(_n("groves", 34.0)):
		var off0: float = _rng.randf_range(-2.6, 2.6)
		var rho0: float = _rng.randf_range(76.0, 214.0)
		for i: int in _rng.randi_range(5, 13):
			var rho: float = rho0 + _rng.randfn(0.0, 6.5)
			var off: float = off0 + _rng.randfn(0.0, 7.5) / rho0
			if rho < OchrePit.FIELD_IN + 4.0 or rho > OchrePit.FIELD_OUT - 3.0:
				continue
			var g: Array = _at(off, rho)
			if float(g[1]) < _n("grove_off", 16.0) or not _clear(g[0]):
				continue
			var m: float = set_.metres_at(rho) + float(g[1]) * 1.15 + 14.0
			_put("palm_%d" % (2 + _rng.randi() % 3), g[0] - Vector3(0, 0.1, 0), _rng.randf_range(0.7, 1.35), m)
			for j: int in 2:
				var q: Vector3 = (g[0] as Vector3) + Vector3(_rng.randfn(0.0, 2.6), 0.0, _rng.randfn(0.0, 2.6))
				_put(["bush_a", "bush_b", "bush_c"][_rng.randi() % 3], q - Vector3(0, 0.1, 0), _rng.randf_range(0.6, 1.3), m)
	for p: Array in _cfg("life").get("palms_at", []):  # [x, z, size] from the pump: the ones a picture is built on
		var q: Vector3 = set_.world_point("bench", Vector3(float(p[0]), 0.0, float(p[1])))
		_put("palm_%d" % (2 + _rng.randi() % 3), Vector3(q.x, set_.ground_at(Vector2(q.x, q.z)) - 0.1, q.z), float(p[2]), float(set_.marks["bench"]) + absf(float(p[0])))


## Grass and flowers round Sam's first lamp, where the last shot begins. They wait for the last of
## the green: the shot of the pit as it was found starts at the same place.
func _plan_lookout(few: float) -> void:
	for i: int in int(_n("lookout_green", 900.0) * few):
		var q: Vector3 = set_.world_point("lookout", Vector3(_rng.randf_range(-19.0, 19.0), 0.0, _rng.randf_range(-7.0, 9.0)))
		var at := Vector3(q.x, set_.ground_at(Vector2(q.x, q.z)) - 0.05, q.z)
		if set_._nz.get_noise_2d(q.x * 5.0, q.z * 5.0) < -0.2:
			continue
		if _rng.randf() < 0.8:
			_put("grass_a" if _rng.randf() < 0.5 else "grass_b", at, _rng.randf_range(0.35, 0.8), 1000.0)
		else:
			_put(FLOWERS[_rng.randi() % 5], at, _rng.randf_range(0.28, 0.5), 1000.0)


## Broken rock at every wall's foot, thickest near the stream where the cameras are.
func _plan_rocks() -> void:
	for i: int in int(_n("rocks", 1500.0)):
		var k: int = _rng.randi_range(-1, OchrePit.N_UP - 1)
		var foot: float = OchrePit.FIELD_OUT + OchrePit.STEP_P * k if k >= 0 else OchrePit.FLOOR_R
		var far_m: float = 3.2 + pow(_rng.randf(), 2.0) * (240.0 if k >= 0 else 110.0)
		var rho: float = foot - absf(_rng.randfn(0.0, 1.5)) + _rng.randf_range(-0.2, 0.9)
		if _rng.randf() < 0.12:
			rho = foot - _rng.randf_range(2.0, 8.0 if k != 0 else 30.0)
		var off: float = far_m * (1.0 if _rng.randf() < 0.5 else -1.0) / (rho * set_._sq0)
		var g: Array = _at(off, rho)
		var s: float = 0.16 + pow(_rng.randf(), 3.2) * 1.25
		var kind: int = _rng.randi_range(3, 7)
		if not _rocks.has(kind):
			_rocks[kind] = []
		var b := Basis.from_euler(Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf() * TAU, _rng.randf_range(-0.35, 0.35))) * Basis.from_scale(Vector3(s * _rng.randf_range(0.8, 1.3), s * _rng.randf_range(0.6, 1.0), s))
		(_rocks[kind] as Array).append(Transform3D(b, (g[0] as Vector3) + Vector3(0, s * 0.18, 0)))


## The haul roads the lamps stand along, each a list of places with the metres from the lookout's
## lamp: both ways round the rim, down the spiral, over the wide bench, and out to every base.
func _plan_lamps() -> void:
	var c: Dictionary = _cfg("lamps")
	var ring: float = OchrePit.RIM_RHO + float(c.get("rim_out", 9.0))
	var roads: Array = []  # [points, metres at the first point]
	var ring_m: Dictionary = {}  # quarter degrees round the rim from the lookout -> metres
	for side: float in [1.0, -1.0]:
		var pts: Array[Vector3] = []
		var m: float = 0.0
		for q: int in range(0, 721, 4):
			var p: Vector3 = _on(PI + side * deg_to_rad(q * 0.25), ring)
			if not pts.is_empty():
				m += p.distance_to(pts[pts.size() - 1])
			pts.append(p)
			ring_m[int(side) * q] = m
		if side < 0.0:
			pts.remove_at(0)  # the first lamp stands once
		roads.append([pts, 0.0])
	var near := func(off: float) -> float:  # metres round the rim to a place at `off` from the spring
		var q: float = rad_to_deg(wrapf(off - PI, -PI, PI)) * 4.0
		return float(ring_m.get((-1 if q < 0.0 else 1) * int(absf(q) / 4.0) * 4, 0.0))
	# Down the spiral, from the top.
	var spiral: Array[Vector3] = []
	var top_off: float = 0.0
	for k: int in range(OchrePit.N_UP - 1, -1, -1):
		var r: Dictionary = set_.pit.ramps[k]
		for j: int in range(8, -1, -1):
			var th: float = lerpf(float(r["th0"]), float(r["th1"]), j / 8.0)
			if spiral.is_empty():
				top_off = th - set_._th0
			spiral.append(_on(th - set_._th0, lerpf(float(r["r0"]), float(r["r1"]), j / 8.0) + 3.0))
	roads.append([spiral, near.call(top_off)])
	var foot: Vector3 = spiral[spiral.size() - 1]
	var over: Array[Vector3] = []
	var goal: Vector3 = set_.point_at(float(c.get("bench_to", 275.0))) + set_._frame_b * Vector3(7.0, 0, 0)
	for j: int in 13:
		var q: Vector3 = foot.lerp(goal, j / 12.0)
		over.append(Vector3(q.x, set_.ground_at(Vector2(q.x, q.z)), q.z))
	roads.append([over, float(roads[2][1]) + _length(spiral)])
	for b: Dictionary in c.get("bases", []):
		var at: Vector3 = set_.world_point("pit", Vector3(float(b["at"][0]), 0.0, float(b["at"][1])))
		var pc: Vector2 = set_.pit.polar_of(at.x, at.z)
		var off: float = angle_difference(set_._th0, pc.x)
		var from: Vector3 = _on(off, ring)
		var pts: Array[Vector3] = []
		var side: Vector3 = (at - from).cross(Vector3.UP).normalized()
		for j: int in 41:
			var u: float = j / 40.0
			var q: Vector3 = from.lerp(at, u) + side * sin(u * PI * 2.0 + off * 3.0) * float(c.get("bend", 60.0)) * sin(u * PI)
			pts.append(Vector3(q.x, set_.ground_at(Vector2(q.x, q.z)), q.z))
		var m: float = near.call(off)
		roads.append([pts, m])
		_bases.append([pts[pts.size() - 1], m + _length(pts), str(b.get("mark", ""))])
	var all: float = 0.0
	for r: Array in roads:
		all += _length(r[0])
	var count: int = int(c.get("count", 332))
	var step: float = all / count
	var left: float = 0.0
	for r: Array in roads:
		var pts: Array = r[0]
		var m: float = float(r[1])
		for j: int in range(1, pts.size()):
			var a: Vector3 = pts[j - 1]
			var b: Vector3 = pts[j]
			var l: float = a.distance_to(b)
			while left < l and _lamps.size() < count:
				var p: Vector3 = a.lerp(b, left / l)
				var along := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
				p += along.cross(Vector3.UP) * float(c.get("side", 3.0)) if j > 1 or not _lamps.is_empty() else Vector3.ZERO
				p.y = set_.ground_at(Vector2(p.x, p.z))
				var out: float = maxf(0.0, Vector2(p.x - OchrePit.CENTER.x, p.z - OchrePit.CENTER.y).length() - 420.0)
				_lamps.append([Transform3D(Basis.looking_at(along, Vector3.UP), p), m + left, out])
				left += step
			left -= l
			m += l
	print("[ochre-finish] lamp line: %d lamps, one every %.0f m, the last base %.0f m from the first lamp" % [_lamps.size(), step, _bases.reduce(func(x: float, b: Array) -> float: return maxf(x, float(b[1])), 0.0)])


func _on(off: float, rho: float) -> Vector3:
	var g: Array = _at(off, rho)
	return g[0]


static func _length(pts: Array) -> float:
	var m: float = 0.0
	for i: int in range(1, pts.size()):
		m += (pts[i] as Vector3).distance_to(pts[i - 1])
	return m


# --- Building (main thread, a step a frame) ----------------------------------------------------

func steps() -> Array[Callable]:
	return [_make_kit_plants, _make_own_plants, _make_rocks, _make_lamps, _make_digger.bind(true), _make_digger.bind(false), _make_trucks, _make_crew, _make_birds, _make_dust, _make_watchers]


func _many(mesh: Mesh, mat: Material, xfs: Array, cols: PackedColorArray, name_: String, shadows: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not cols.is_empty()
	mm.use_colors = mm.use_custom_data  # without them the Compatibility renderer reads every plant's COLOR as black
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if i < cols.size():
			mm.set_instance_custom_data(i, cols[i])
			mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.name = name_
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _plant_mat(kit: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PLANT
	m.set_shader_parameter("atlas_on", kit)
	m.set_shader_parameter("grow_m", _n("grow_m", 26.0))
	if kit:
		m.set_shader_parameter("atlas", load(FloraKit.ATLAS))
	_plant_mats.append(m)
	return m


func _make_kit_plants() -> void:
	var m: ShaderMaterial = _plant_mat(true)
	for nm: String in _grown:
		var mesh: Mesh = FloraKit.mesh(nm)
		if mesh:
			_many(mesh, m, _grown[nm][0], _grown[nm][1], "Grown_" + nm, nm.begins_with("bush"))


func _make_own_plants() -> void:
	var m: ShaderMaterial = _plant_mat(false)
	var own: Dictionary = {"aloe": OchreProps.aloe(3), "agave": OchreProps.agave(5), "reed": _reed(),
		"palm_2": OchreProps.palm(2), "palm_3": OchreProps.palm(5), "palm_4": OchreProps.palm(9)}
	for nm: String in own:
		if _grown.has(nm):
			_many(own[nm], m, _grown[nm][0], _grown[nm][1], "Grown_" + nm, nm.begins_with("palm"))
	_grown.clear()


## A clump of reeds: long bent blades and a few brown heads (COLOR in sRGB, a = sway).
static func _reed() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 17:
		var a: float = TAU * i * 0.618
		var root := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.03, 0.34)
		var lean := Vector3(cos(a + rng.randf_range(-0.6, 0.6)), 0, sin(a)) * rng.randf_range(0.1, 0.62)
		var h: float = rng.randf_range(1.1, 2.25)
		var side := Vector3(-sin(a + 0.7), 0, cos(a + 0.7)) * rng.randf_range(0.02, 0.036)
		var green := Color(0.34, 0.5, 0.2).lerp(Color(0.6, 0.62, 0.3), rng.randf() * 0.8)
		var stalk: bool = i % 4 == 0
		var prev: Array = [root - side, root + side]
		for j: int in range(1, 5):
			var u: float = j / 4.0
			var p: Vector3 = root + Vector3(0, h * u, 0) + lean * u * u
			var w: float = 1.0 - pow(u, 2.0) * (0.55 if stalk else 0.97)
			var cur: Array = [p - side * w, p + side * w]
			var c0 := Color(green.r, green.g, green.b, (u - 0.25) * 0.9).darkened(0.45 * (1.25 - u))
			var c1 := Color(green.r, green.g, green.b, u * 0.9).darkened(0.45 * (1.0 - u))
			for v: Array in [[prev[0], c0], [prev[1], c0], [cur[1], c1], [prev[0], c0], [cur[1], c1], [cur[0], c1]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
			prev = cur
		if stalk:
			OchreProps.put(st, OchreProps.kcyl(0.035, 0.04, 0.24, 6), Transform3D(Basis(), root + Vector3(0, h - 0.02, 0) + lean), Color(0.4, 0.24, 0.13, 0.9))
	st.generate_normals()
	return st.commit()


func _make_rocks() -> void:
	var mat: StandardMaterial3D = OchreHubs.rock_mat().duplicate()
	mat.albedo_color = Color(0.92, 0.72, 0.56)
	for kind: int in _rocks:
		_many(OchreProps.boulder(kind), mat, _rocks[kind], PackedColorArray(), "Rocks%d" % kind, true)
	_rocks.clear()


func _make_lamps() -> void:
	var near: Array = []
	var far: Array = []
	var glows: Array = []
	var cols := PackedColorArray()
	for i: int in _lamps.size():
		var xf: Transform3D = _lamps[i][0]
		(near if i == 0 else far).append(xf)
		glows.append(Transform3D(Basis(), xf * OchreHinterProps.LAMP_AT + Vector3(0, (minf(0.9 + float(_lamps[i][2]) * 0.012, 10.0) if i > 0 else 0.0), 0)))
		cols.append(Color(float(_lamps[i][1]), 0, 0, 0))
	# A base is a handful of lit windows round its landmark.
	for b: Array in _bases:
		for j: int in int(_cfg("lamps").get("windows", 15)):
			var a: float = _rng.randf() * TAU
			glows.append(Transform3D(Basis(), (b[0] as Vector3) + Vector3(cos(a), 0, sin(a) * 0.5) * _rng.randf_range(6.0, 62.0) + Vector3(0, _rng.randf_range(9.0, 26.0), 0)))
			cols.append(Color(float(b[1]) + _rng.randf_range(0.0, 260.0), 0, 0, 0))
	_many(OchreHinterProps.mesh("lamp", true), null, near, PackedColorArray(), "LampNear", true)
	_many(OchreHinterProps.mesh_far("lamp", true), null, far, PackedColorArray(), "Lamps", false)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * float(_cfg("lamps").get("glow_m", 2.2))
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW
	_glow_mat.set_shader_parameter("warm", OchreLampLine.WARM)
	_glow_mat.render_priority = 4
	var g: MultiMeshInstance3D = _many(quad, _glow_mat, glows, cols, "LampLight", false)
	g.extra_cull_margin = 4000.0
	_after.append(g)
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = OchreLampLine.WARM
	_lamp_light.omni_range = 11.0
	_lamp_light.light_energy = 0.0
	add_child(_lamp_light)
	_lamp_light.position = (_lamps[0][0] as Transform3D) * (OchreHinterProps.LAMP_AT + Vector3(0, -0.5, 0.2))
	var tube := CylinderMesh.new()
	tube.top_radius = 11.0
	tube.bottom_radius = 6.0
	tube.height = BEAM_M
	tube.radial_segments = 20
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	var spots: Array = _bases.duplicate()
	var spring: Transform3D = set_.anchors["dome"]
	spots.append([spring.origin, _lamps_at_spring(), ""])  # Spring Terraces is the eighth
	for b: Array in spots:
		if str(b[2]) != "":
			var mark: HubLandmarkNode = HubLandmarks.create(str(b[2]), 3, 900 + _beams.size(), "ochre")
			mark.position = b[0]
			mark.scale = Vector3.ONE * float(_cfg("lamps").get("mark_big", 1.6))
			add_child(mark)
		var m := ShaderMaterial.new()
		m.shader = BEAM
		m.set_shader_parameter("on", 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = tube
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = (b[0] as Vector3) + Vector3(0, BEAM_M * 0.5 - 4.0, 0)
		var stout: float = 1.0 + (b[0] as Vector3).distance_to(spring.origin) / 900.0  # the far ones still show
		mi.scale = Vector3(stout, 1.0, stout)
		add_child(mi)
		_beams.append([m, float(b[1])])


func _lamps_at_spring() -> float:
	var at: Vector3 = (set_.anchors["crest"] as Transform3D).origin
	var best: float = INF
	var m: float = 0.0
	for l: Array in _lamps:
		var d: float = (l[0] as Transform3D).origin.distance_to(at)
		if d < best:
			best = d
			m = float(l[1])
	return m


## The giant digger on the wide bench: dead with its boom down as it was found, or at work.
func _make_digger(dead: bool) -> void:
	var c: Dictionary = _cfg("machines")
	var at: Array = c.get("digger", [35, 86, 25])
	var root := Node3D.new()
	root.name = "DiggerFound" if dead else "Digger"
	add_child(root)
	var hidden := Node3D.new()
	hidden.visible = false
	root.add_child(hidden)
	var p: Vector3 = set_.world_point("pit", Vector3(float(at[0]), 0.0, float(at[1])))
	var xf := Transform3D(set_._frame_b * Basis(Vector3.UP, deg_to_rad(float(at[2]))), Vector3(p.x, set_.ground_at(Vector2(p.x, p.z)) - 0.3, p.z))
	var groups: Dictionary = {"always": root, "ruin": root if dead else hidden, "up": hidden if dead else root, "future": hidden}
	var out: Dictionary = OchreExcavator.build(groups, xf, OchreSites.machine_mats(1 if dead else 3), "standing", 31)
	if dead:
		_before.append(root)
	else:
		_after.append(root)
		if not (out["wheels"] as Array).is_empty():
			_wheel = out["wheels"][0]


func _make_trucks() -> void:
	for dead: bool in [true, false]:
		var root := Node3D.new()
		root.name = "TrucksFound" if dead else "Trucks"
		add_child(root)
		var b := OchreProps.Batch.new()
		for e: Array in _cfg("machines").get("trucks_found" if dead else "trucks", []):  # [x, z from the pit's middle, yaw]
			var p: Vector3 = set_.world_point("pit", Vector3(float(e[0]), 0.0, float(e[1])))
			var xf := Transform3D(set_._frame_b * Basis(Vector3.UP, deg_to_rad(float(e[2]))), Vector3(p.x, set_.ground_at(Vector2(p.x, p.z)) - (0.35 if dead else 0.05), p.z))
			OchreSites.truck(b, xf, OchreSites.mat("paint_ruin" if dead else "paint_mid"), dead)
		b.flush(root, true, 1600.0)
		(_before if dead else _after).append(root)


## The player's own robots, planting and watering along the stream.
func _make_crew() -> void:
	for e: Dictionary in set_.cfg.get("robots", []):
		var v := RobotVisual.new()
		v.name = "Crew_" + str(e.get("type", "drip"))
		add_child(v)
		v.build(str(e.get("type", "drip")), str(e.get("look", "modern")))
		_crew.append([v, e])
		_after.append(v)


func _make_birds() -> void:
	var m := ShaderMaterial.new()
	m.shader = FAUNA
	var plain := PackedVector3Array()
	for i: int in 8:
		plain.append(Vector3.ONE)
	m.set_shader_parameter("coats", plain)
	var c: Dictionary = _cfg("birds")
	var n: int = int(c.get("flock", 13))
	var xfs: Array = []
	var cols := PackedColorArray()
	for i: int in n:
		var row: float = floorf((i + 1) / 2.0)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		_seats.append(Vector4(side * row * 2.7 + _rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.8, 0.8), row * 2.5 + _rng.randf_range(-0.8, 0.8), _rng.randf() * TAU))
		xfs.append(Transform3D())
		cols.append(Color(0, 0, 0, 0))
	var wild: Mesh = FaunaModels.mesh("crane_fly")
	var hm: ShaderMaterial = m.duplicate()
	FaunaModels.dress(m, wild)
	_flock = _many(wild, m, xfs, cols, "Cranes", false)
	_flock.extra_cull_margin = 4000.0
	var stand: Array = []
	var still := PackedColorArray()
	for h: Array in c.get("herons", []):  # [degrees round the pond from the stream, pit radius, yaw, size]
		var p: Vector3 = _on(deg_to_rad(float(h[0])), float(h[1]))
		p.y = maxf(p.y, set_._pond_y - 0.12)
		stand.append(Transform3D(Basis(Vector3.UP, deg_to_rad(float(h[2]))) * Basis.from_scale(Vector3.ONE * float(h[3])), p))
		still.append(Color(0, 0, 100.0 + 0.4 * 0.99, 0.05))
	if not stand.is_empty():
		FaunaModels.dress(hm, FaunaModels.mesh("heron"))
		_after.append(_many(FaunaModels.mesh("heron"), hm, stand, still, "Herons", true))


func _make_dust() -> void:
	for e: Array in _cfg("machines").get("dust", []):  # [x, y, z from the pit's middle, width, height, speed]
		var m := ShaderMaterial.new()
		m.shader = DUST
		m.set_shader_parameter("seed", _dust.size() * 1.37)
		m.set_shader_parameter("speed", float(e[5]))
		var q := QuadMesh.new()
		q.size = Vector2(float(e[3]), float(e[4]))
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(set_._frame_b, set_.world_point("pit", Vector3(float(e[0]), float(e[1]), float(e[2]))))
		add_child(mi)
		_before.append(mi)
		_dust.append(m)


## Lumi and Juno: the game's own models, standing as they stand.
func _make_watchers() -> void:
	_lumi = PatchModel.new()
	_lumi.name = "Lumi"
	add_child(_lumi)
	_juno = GlimBot.new()
	_juno.name = "Juno"
	_juno.target = _lumi
	_juno.set_meta("display_model", true)
	add_child(_juno)
	_juno.set_light(2.5, 0.4)
	_stand("lumi", Vector3.ZERO, "spring")


func _stand(place: String, off: Vector3, watching: String) -> void:
	if _lumi == null or not set_.anchors.has(place):
		return
	var p: Vector3 = set_.world_point(place, off)
	if place != "lumi":
		p.y = set_.ground_at(Vector2(p.x, p.z))
	var to: Vector3 = (set_.anchors[watching] as Transform3D).origin - p
	_lumi.global_transform = Transform3D(Basis.looking_at(Vector3(to.x, 0, to.z).normalized(), Vector3.UP), p)  # he faces -Z
	_juno.snap_to_target()


# --- Running -----------------------------------------------------------------------------------

func show_found(found: bool) -> void:
	for n: Node3D in _before:
		n.visible = found
	for n: Node3D in _after:
		n.visible = not found


## A shot begins: who stands where, which birds fly.
func begin_shot(sh: Dictionary) -> void:
	_shot = sh
	var w: Dictionary = sh.get("lumi", {})
	_lumi.visible = not w.is_empty()
	_juno.visible = _lumi.visible
	if _lumi.visible:
		var at: Array = w.get("off", [0, 0, 0])
		_stand(str(w.get("at", "lumi")), Vector3(float(at[0]), float(at[1]), float(at[2])), str(w.get("watching", "spring")))
	_flock.visible = sh.has("flock")


func set_dark(dark: float) -> void:
	_dark = dark
	if _glow_mat:
		_glow_mat.set_shader_parameter("dark", dark)
	for b: Array in _beams:
		(b[0] as ShaderMaterial).set_shader_parameter("dark", dark)


## One film frame: `t` the film's second, `into` seconds into the shot.
func frame(t: float, dt: float, into: float) -> void:
	var a: Dictionary = set_.amounts
	for m: ShaderMaterial in _plant_mats:
		m.set_shader_parameter("green_front", float(a["green_front"]))
		m.set_shader_parameter("time_s", t)
	for m: ShaderMaterial in _dust:
		m.set_shader_parameter("amount", float(a["dust"]))
		m.set_shader_parameter("time_s", t)
	var wave: float = float(a["wave"])
	_glow_mat.set_shader_parameter("wave_m", maxf(wave, 0.0))
	_lamp_light.light_energy = 2.4 * smoothstep(0.0, 60.0, wave)
	for b: Array in _beams:
		(b[0] as ShaderMaterial).set_shader_parameter("on", smoothstep(0.0, 260.0, wave - float(b[1])) if wave > 0.0 else 0.0)
	if _wheel:
		_wheel.rotation.z -= 0.12 * dt
	for e: Array in _crew:
		var v: RobotVisual = e[0]
		var c: Dictionary = e[1]
		if not v.visible:
			continue
		var from: Vector3 = _bench_at(c["from"])
		var to: Vector3 = _bench_at(c["to"])
		var pace: float = float(c.get("speed", 0.5))
		var way: float = from.distance_to(to)
		var gone: float = minf(into * pace, way)
		var p: Vector3 = from.lerp(to, gone / maxf(way, 0.01))
		var flat := Vector3(to.x - from.x, 0, to.z - from.z)
		v.global_transform = Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP), Vector3(p.x, set_.ground_at(Vector2(p.x, p.z)), p.z))
		if dt > 0.0:
			v.animate(pace if gone < way else 0.0, bool(c.get("working", true)), dt)
	if _flock.visible:
		_fly(t, into)


## A robot's place: metres right of the pump and back up the slope from it.
func _bench_at(v: Array) -> Vector3:
	return set_.world_point("pump", Vector3(float(v[0]), 0.0, float(v[1])))


func _fly(t: float, into: float) -> void:
	var f: Dictionary = _shot["flock"]
	var k: float = into / maxf(float(_shot.get("dur", 1.0)), 0.1)
	var a: Vector3 = set_.world_point(str(f.get("anchor", "pump")), OchreFinish._v(f["from"]))
	var z: Vector3 = set_.world_point(str(f.get("anchor", "pump")), OchreFinish._v(f["to"]))
	var dir: Vector3 = (z - a).normalized()
	var b := Basis.looking_at(dir, Vector3.UP)
	var lead: Vector3 = a.lerp(z, k)
	var big: float = float(f.get("size", 1.0))
	for i: int in _seats.size():
		var s: Vector4 = _seats[i]
		var p: Vector3 = lead + b * (Vector3(s.x + 0.4 * sin(t * 0.5 + s.w), s.y + 0.5 * sin(t * 0.7 + s.w * 2.0), s.z) * big)
		var beat: float = smoothstep(-0.35, 0.25, sin(t * 0.55 + s.w * 0.6))
		_flock.multimesh.set_instance_transform(i, Transform3D((b * Basis(Vector3.BACK, 0.1 * sin(t * 0.6 + s.w))) * Basis.from_scale(Vector3.ONE * big), p))
		_flock.multimesh.set_instance_custom_data(i, Color(t * 5.6 + s.w, 0.12 + 0.5 * beat, 100.0 + 0.4 * 0.99, 0.6))
