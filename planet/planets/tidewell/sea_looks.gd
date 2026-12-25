extends Node3D
## [tw-sea] What the sea does round the pieces that stand in it near Lumi (a child of
## outskirts_field.gd, which says what stands there each time it fills):
##   white water  a lapping line and loose lace along piers, hulls, marks and rock (sea_foam.gdshader);
##   lamps        at dusk and by night the lit lamps mirrored in the water (sea_lamps.gdshader).
## Both are cut out of the very surface planet/sites/sphere_water.gd draws, so they lie on it, never on
## land, wherever the sea runs over rolling ground. Two meshes and two draws at most; nothing moves here
## a frame: the shaders do. The patches are cut once a piece, a millisecond a frame, and kept.

const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")
const FOAM: Shader = preload("res://planet/planets/tidewell/sea_foam.gdshader")
const LAMPS: Shader = preload("res://planet/planets/tidewell/sea_lamps.gdshader")

enum {PILES, HULL, ROUND}

## By preset, Low .. Ultra: metres from the camera to the last white water, and how many lamps are mirrored.
const FOAM_M: Array[float] = [26.0, 40.0, 48.0, 48.0]
const LAMPS_Q: Array[int] = [0, 4, 8, 8]
const WALK_M: float = 33.0  # Lumi walks 25 m before the field fills again, the camera hangs 8 m behind
const MAX_PIECES: int = 48
const LAMP_FAR_M: float = 75.0  # a lamp farther from Lumi is not mirrored
const LAMP_ROUND_M: float = 30.0  # the water round a lamp that can throw it back
const WATER_M: float = 62.0  # the open water is built 70 m round Lumi (SphereStreamer.near_m)
const LIFT_M: float = 0.02
const BUDGET_US: int = 1000
const LOOK_S: float = 0.2
const NIGHT_FOAM := Vector3(0.3, 0.37, 0.42)

## Half sizes at the waterline, m. Rocks by look (outskirts_rocks.gd stack()): [out along X, half x, half z].
const HULLS: Dictionary = {Plan.K_BOAT: Vector2(0.8, 2.35), Plan.K_WORKBOAT: Vector2(1.45, 4.3), Plan.K_WRECK: Vector2(2.1, 7.3), Plan.K_PONTOON: Vector2(1.25, 7.3)}
const ROUNDS: Dictionary = {Plan.K_BUOY: Vector2(0.6, 0.6), Plan.K_DOLPHIN: Vector2(0.55, 0.55), Plan.K_SEAMARK: Vector2(3.35, 3.35), Plan.K_SKERRY: Vector2(4.4, 3.7)}
const STACKS: Array = [[[0.0, 5.5, 5.1]], [[0.0, 5.6, 4.1]], [[0.0, 5.6, 5.3]], [[-9.0, 4.0, 4.8], [9.4, 3.4, 4.1]], [[-1.4, 4.6, 4.8], [3.0, 3.2, 3.4]], [[0.0, 4.1, 3.8]]]
## The lamps of a restored piece: where on its mesh (outskirts_meshes.gd, outskirts_coast.gd), KitMat.GLOW, how strong.
const LIT: Dictionary = {
	Plan.K_PIER: [[Vector3(-0.95, 2.88, 5.2), "warm", 1.0]],
	Plan.K_CAUSEWAY: [[Vector3(-1.25, 2.88, 0.0), "warm", 1.0]],
	Plan.K_DOLPHIN: [[Vector3(0, 4.19, 0), "warm", 0.9], [Vector3(0, 4.19, 0), "green", 0.9]],
	Plan.K_WORKBOAT: [[Vector3(0, 5.15, 0.4), "warm", 0.9]],
	Plan.K_SEAMARK: [[Vector3(0, 11.85, 0), "warm", 2.0], [Vector3(0, 12.32, 0), "warm", 1.2]],
	Plan.K_RIG: [[Vector3(2.2, 7.89, 2.0), "red", 1.0]],
	Plan.K_POST: [[Vector3(0, 2.73, 0), "warm", 0.8]],
}

var plan: Plan
var night: float = 0.0
var stats: Dictionary = {"pieces": 0, "foam_tris": 0, "lamps": 0, "lamp_tris": 0, "cut_ms": 0.0}

var _foam: MeshInstance3D
var _glow: MeshInstance3D
var _foam_mat: ShaderMaterial
var _glow_mat: ShaderMaterial
var _quality: int = -1
var _mid := Vector3.ZERO
var _want: Array = []        # [key, cleaned] of every patch to show
var _todo: Array = []        # [key, frame, shape, half, bays] still to cut
var _patches: Dictionary = {}  # key -> {v, uv, half, shape, bays, seed}
var _surfaces: Dictionary = {}  # water hex -> its 13 points
var _lamps: Array = []       # [world position, colour, strength]
var _cells := PackedInt32Array()  # the water hexes they show on
var _cells_at: int = 0       # so many of them have their surface
var _cells_found: bool = false
var _foam_due: bool = false
var _glow_due: bool = false
var _look_in: float = 0.0
var _sky: Node


func setup(p_plan: Plan) -> void:
	plan = p_plan
	_foam_mat = _material(FOAM, 1)
	_glow_mat = _material(LAMPS, 2)
	_foam = _layer("WhiteWater", _foam_mat)
	_glow = _layer("LampsInTheSea", _glow_mat)
	_use_quality(Settings.quality)


static func _material(shader: Shader, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = priority  # after the water, which draws at 0
	return m


func _layer(called: String, m: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = called
	mi.mesh = ArrayMesh.new()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visible = false
	mi.set_meta("no_collide", true)
	add_child(mi)
	return mi


func _use_quality(q: int) -> void:
	_quality = clampi(q, 0, FOAM_M.size() - 1)
	_foam_mat.set_shader_parameter("far_m", FOAM_M[_quality])


## How far from Lumi a piece may stand and still matter here.
func reach_m() -> float:
	return maxf(FOAM_M[_quality] + WALK_M, LAMP_FAR_M)


static func matters(kind: int) -> bool:
	return kind == Plan.K_PIER or kind == Plan.K_CAUSEWAY or kind == Plan.K_RIG or kind == Plan.K_STACK or HULLS.has(kind) or ROUNDS.has(kind) or LIT.has(kind)


## What stands near Lumi now: [item of the plan, its transform as drawn, whether the water round it is
## clean, whether its lamps are lit, whether it stands in the sea].
func show_round(pos: Vector3, pieces: Array) -> void:
	_mid = pos
	var foam_m: float = FOAM_M[_quality] + WALK_M
	var near: Array = []
	var lit: Array = []
	for p: Array in pieces:
		var e: Array = p[0]
		var d: float = (p[1] as Transform3D).origin.distance_to(pos)
		if bool(p[4]) and d < foam_m:
			near.append([d, p])
		if bool(p[3]) and d < LAMP_FAR_M:
			for l: Array in lamps_of(int(e[0]), int(e[3])):
				lit.append([d, (p[1] as Transform3D) * (l[0] as Vector3), KitMat.GLOW[l[1]], l[2]])
	if near.size() > MAX_PIECES:
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		near.resize(MAX_PIECES)
	_want.clear()
	_todo.clear()
	for n: Array in near:
		for s: Array in shapes_of(n[1][0]):
			var key: Vector3 = (s[0] as Transform3D).origin
			_want.append([key, n[1][2]])
			if not _patches.has(key):
				_todo.append([key] + s)
	stats["pieces"] = near.size()
	_foam_due = true
	lit.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	lit.resize(mini(lit.size(), LAMPS_Q[_quality]))
	_lamps = lit.map(func(l: Array) -> Array: return l.slice(1))
	stats["lamps"] = _lamps.size()
	_glow_due = true
	_cells_found = false


# --- Pieces ----------------------------------------------------------------------------------------

static func lamps_of(kind: int, variant: int) -> Array:
	var all: Array = LIT.get(kind, [])
	return [] if all.is_empty() else [all[mini(variant, all.size() - 1)]]


## Where the sea laps at a piece: [frame with its y up from the planet, shape, half size, bays between
## its piles]. An arch and a stack with two heads have two.
static func shapes_of(e: Array) -> Array:
	var kind: int = e[0]
	var xf: Transform3D = e[1]
	var up: Vector3 = xf.origin.normalized()
	var z: Vector3 = (xf.basis.z - up * xf.basis.z.dot(up)).normalized()
	var fr := Transform3D(Basis(up.cross(z), up, z), xf.origin)
	var k: float = xf.basis.x.length()
	if kind == Plan.K_PIER or kind == Plan.K_CAUSEWAY:
		return [[fr, PILES, Vector2(0.98 if kind == Plan.K_PIER else 1.28, (e[2] as Vector2).y * 0.5), int(ceil(Plan.SIZE[kind].z / 2.8))]]
	if kind == Plan.K_RIG:
		return [[fr, PILES, Vector2(3.4, 3.4), 1]]
	if HULLS.has(kind):
		return [[fr, HULL, HULLS[kind], 0]]
	if ROUNDS.has(kind):
		return [[fr, ROUND, (ROUNDS[kind] as Vector2) * k, 0]]
	if kind == Plan.K_STACK:
		return (STACKS[int(e[3]) % STACKS.size()] as Array).map(func(s: Array) -> Array:
			return [fr.translated_local(Vector3(float(s[0]) * k, 0, 0)), ROUND, Vector2(s[1], s[2]) * k, 0])
	return []


# --- The surface -----------------------------------------------------------------------------------

## The open water over hex c as sphere_water.gd _build() lays it: its middle, then its corners and the
## middles of its sides in turn.
func surface(c: int) -> PackedVector3Array:
	var hit: Variant = _surfaces.get(c)
	if hit != null:
		return hit
	var out := PackedVector3Array([_on_sea(plan.grid.centers[c])])
	var corners: PackedVector3Array = plan.grid.corners(c)
	for k: int in corners.size():
		var a: Vector3 = corners[k].normalized()
		out.append(_on_sea(a))
		out.append(_on_sea((a + corners[(k + 1) % corners.size()].normalized()).normalized()))
	if _surfaces.size() > 400:
		_surfaces.clear()
	_surfaces[c] = out
	return out


func _on_sea(d: Vector3) -> Vector3:
	return d * (plan.terrain.R + plan.sea_h(d))


## The water within `margin` of a piece, cut out of the surface: {v (world), uv (metres in its frame)}.
func cut(fr: Transform3D, half: Vector2, margin: float) -> Dictionary:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var far: Vector2 = half + Vector2(margin, margin)
	var rect := PackedVector2Array([-far, Vector2(far.x, -far.y), far, Vector2(-far.x, far.y)])
	var box := Rect2(-far, far * 2.0)
	var inv: Transform3D = fr.affine_inverse()
	for c: int in plan.grid.cells_around(plan.grid.cell_at(fr.origin), 1):
		if not plan.is_water(c):
			continue
		var p: PackedVector3Array = inv * surface(c)
		var n: int = p.size() - 1
		for k: int in n:
			var a: Vector3 = p[0]
			var b: Vector3 = p[1 + k]
			var d: Vector3 = p[1 + (k + 1) % n]
			var tri := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(d.x, d.z)])
			if not box.intersects(Rect2(tri[0], Vector2.ZERO).expand(tri[1]).expand(tri[2])):
				continue
			var nrm: Vector3 = (b - a).cross(d - a)
			if absf(nrm.y) < 1e-6:
				continue
			for poly: PackedVector2Array in Geometry2D.intersect_polygons(tri, rect):
				for i: int in range(1, poly.size() - 1):
					for q: Vector2 in [poly[0], poly[i], poly[i + 1]]:
						var y: float = a.y - (nrm.x * (q.x - a.x) + nrm.z * (q.y - a.z)) / nrm.y
						v.append(fr * Vector3(q.x, y + LIFT_M, q.y))
						uv.append(q)
	return {"v": v, "uv": uv}


static func margin_of(shape: int, half: Vector2) -> float:  # sea_foam.gdshader's `reach` and a little more
	return clampf(half.x * 0.45, 0.5, 2.0) + 0.15 if shape == ROUND else 1.0


# --- Each frame a little, five times a second the light ----------------------------------------------

func _process(delta: float) -> void:
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_S
		_look()
	if _foam_due:
		var t0: int = Time.get_ticks_usec()
		while not _todo.is_empty() and Time.get_ticks_usec() - t0 < BUDGET_US:
			_cut_next()
		stats["cut_ms"] = float(stats["cut_ms"]) + float(Time.get_ticks_usec() - t0) / 1000.0
		if _todo.is_empty():
			_foam_due = false
			_lay_foam()
	elif _glow_due and night > 0.01:
		var t1: int = Time.get_ticks_usec()
		if not _cells_found:
			_find_cells()
		while _cells_at < _cells.size() and Time.get_ticks_usec() - t1 < BUDGET_US:
			surface(_cells[_cells_at])  # kept for _lay_lamps()
			_cells_at += 1
		if _cells_at >= _cells.size():
			_glow_due = false
			_lay_lamps()


## Everything that is due, now (tests, and whoever takes a picture).
func finish() -> void:
	while not _todo.is_empty():
		_cut_next()
	_foam_due = false
	_lay_foam()
	if night > 0.01:
		_glow_due = false
		_find_cells()
		_lay_lamps()


func _cut_next() -> void:
	var t: Array = _todo.pop_back()
	var half: Vector2 = t[3]
	var cut_out: Dictionary = cut(t[1], half, margin_of(t[2], half))
	cut_out.merge({"half": half, "shape": t[2], "bays": t[4], "seed": fposmod((t[0] as Vector3).dot(Vector3(0.37, 0.59, 0.73)), 1.0)})
	_patches[t[0]] = cut_out


func _lay_foam() -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var home := Transform3D(Basis.IDENTITY, -_mid)
	var kept: Dictionary = {}
	for w: Array in _want:
		var p: Dictionary = _patches[w[0]]
		kept[w[0]] = p
		var n: int = (p["v"] as PackedVector3Array).size()
		if n == 0:
			continue
		v.append_array(home * (p["v"] as PackedVector3Array))
		uv.append_array(p["uv"])
		var same := PackedVector2Array()
		same.resize(n)
		same.fill(p["half"])
		uv2.append_array(same)
		var tint := PackedColorArray()
		tint.resize(n)
		tint.fill(Color(float(p["shape"]) * 0.5, 1.0 if w[1] else 0.0, p["seed"], float(p["bays"]) / 16.0))
		col.append_array(tint)
	if _patches.size() > 300:
		_patches = kept
	_lay(_foam, v, uv, uv2, col)
	_foam.visible = not v.is_empty()
	@warning_ignore("integer_division")
	stats["foam_tris"] = v.size() / 3


## The water hexes that can throw a lamp back.
func _find_cells() -> void:
	var seen: Dictionary = {}
	for l: Array in _lamps:
		for c: int in plan.grid.cells_within((l[0] as Vector3).normalized(), LAMP_ROUND_M):
			if plan.is_water(c) and plan.grid.centers[c].angle_to(_mid.normalized()) * plan.terrain.R < WATER_M:
				seen[c] = true
	_cells = PackedInt32Array(seen.keys())
	_cells_at = 0
	_cells_found = true


func _lay_lamps() -> void:
	var v := PackedVector3Array()
	var lift: Vector3 = _mid.normalized() * LIFT_M * 2.0 - _mid
	for c: int in _cells:
		var p: PackedVector3Array = surface(c)
		var n: int = p.size() - 1
		for k: int in n:
			v.append(p[0] + lift)
			v.append(p[1 + k] + lift)
			v.append(p[1 + (k + 1) % n] + lift)
	_lay(_glow, v)
	var at := PackedVector4Array()
	var tones := PackedVector4Array()
	at.resize(8)
	tones.resize(8)
	for i: int in _lamps.size():
		var where: Vector3 = (_lamps[i][0] as Vector3) - _mid
		var tone: Color = _lamps[i][1]
		at[i] = Vector4(where.x, where.y, where.z, _lamps[i][2])
		tones[i] = Vector4(tone.r, tone.g, tone.b, 0.0)
	_glow_mat.set_shader_parameter("lamps", at)
	_glow_mat.set_shader_parameter("tones", tones)
	_glow_mat.set_shader_parameter("count", _lamps.size())
	_glow_mat.set_shader_parameter("up", _mid.normalized())
	_glow_mat.set_shader_parameter("home", _mid)
	_glow.visible = night > 0.01 and not v.is_empty()
	@warning_ignore("integer_division")
	stats["lamp_tris"] = v.size() / 3


func _lay(mi: MeshInstance3D, v: PackedVector3Array, uv := PackedVector2Array(), uv2 := PackedVector2Array(), col := PackedColorArray()) -> void:
	var m := mi.mesh as ArrayMesh
	m.clear_surfaces()
	mi.position = _mid
	if v.is_empty():
		return
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	if not uv.is_empty():
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = col
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


func _look() -> void:
	if _quality != Settings.quality:  # changed in the settings: the field fills again within 25 m
		_use_quality(Settings.quality)
		_lamps.resize(mini(_lamps.size(), LAMPS_Q[_quality]))
		_glow_due = true
	if not is_instance_valid(_sky):  # the world this stands in has it
		_sky = null
		var w: Node = get_parent()
		while w != null and _sky == null:
			_sky = w.get("sky_director") as Node
			w = w.get_parent()
	if _sky != null:
		light(float(_sky.get("daylight")), float(_sky.get("time_of_day")))


## daylight 0 night .. 1 day, tod 0..1 (SkyDirector).
func light(daylight: float, tod: float) -> void:
	night = maxf(1.0 - smoothstep(0.15, 0.6, daylight), TownLife.dusk(tod) * 0.64)  # as street_power.gd's lamps
	_foam_mat.set_shader_parameter("light", NIGHT_FOAM.lerp(Vector3.ONE, daylight))
	_glow_mat.set_shader_parameter("night", night)
	_glow.visible = night > 0.01 and (_glow.mesh as ArrayMesh).get_surface_count() > 0 and not _lamps.is_empty()
