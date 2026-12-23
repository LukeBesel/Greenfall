extends RefCounted
## What stands at the keeper's five beds (beds.gd), all in the base's own space (metres round the yard's
## middle, y up): the row of beds before the long glasshouse, the frame behind them with its gutter, and the
## keeper's corner with the bench, the diary and the coat. The beds from west to east:
## 0 under the dripping gutter, 1 in the draught of the broken pane, 2 under the lamp, 3 the deep one,
## 4 in the loop of the warm pipe.

const BED_X: Array[float] = [0.2, 2.4, 4.6, 6.8, 9.0]
const BED_Z: float = -15.32
const SIZE := Vector2(1.56, 1.14)
const SOIL: Array[float] = [0.42, 0.42, 0.42, 0.86, 0.42]
const WALL_Z: float = -16.2
const HIGH: float = 2.2
const COAT := Vector3(11.45, 0, -14.75)
const BENCH := Vector3(10.0, 0, -12.1)
const SIGN := Vector3(-1.75, 0, -14.75)
const PLANK := "wood:#8a6644"
const PLANK2 := "wood:#6b4d35"
const PALE := "wood:#a98a66"
const WHITE := "paint:#dfe3df"
const ZINC := "paint:#7d8b94"
const COPPER := "paint:#b5663a"
const LAMP_Y: float = 2.0

## A soft heap of snow, its foot at `at`.
static func _heap(b: KitMesh.Builder, at: Vector3, size: Vector3) -> void:
	var dome := KitMesh.lathe(PackedVector3Array([Vector3(0.9, -0.12, 0), Vector3(1.0, 0.06, 0), Vector3(0.9, 0.4, 0), Vector3(0.68, 0.72, 0), Vector3(0.36, 0.94, 0), Vector3(0, 1.0, 0)]), 16)
	b.add("snow", dome, Transform3D(Basis.from_scale(size), at), 0.5, 0.0)


static func _b() -> KitMesh.Builder:
	return KitMesh.Builder.new(61, TideProps.PALETTES["rime"], "repaired")


static func _mesh(b: KitMesh.Builder, to: Node3D, called: String) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, "repaired", true)
	mi.name = called
	mi.visibility_range_end = 220.0
	to.add_child(mi)
	return mi


## The row: beds, frame, gutter, lamp, pipe. Returns {"rag", "drops", "steam", "flakes"}: what moves.
static func row(site: RimeHubSite, to: Node3D) -> Dictionary:
	var b := _b()
	_frame(b)
	for k: int in 5:
		_bed(b, k)
	_deep(b)
	_damp(b)
	_pipe(b, site)
	_lamp(b)
	_draught(b)
	_mesh(b, to, "Row")
	_ice(to)
	_teeth(to)
	var o := Vector3.ZERO
	var wide: float = BED_X[4] - BED_X[0] + SIZE.x + 0.1
	var mid: float = (BED_X[0] + BED_X[4]) * 0.5
	TideProps.solid_box(to, o, Basis(), Vector3(mid, 0.2, (BED_Z + SIZE.y * 0.5 + WALL_Z) * 0.5), Vector3(wide, 0.7, BED_Z + SIZE.y * 0.5 - WALL_Z))
	TideProps.solid_box(to, o, Basis(), Vector3(BED_X[3], 0.4, BED_Z), Vector3(SIZE.x + 0.06, 1.1, SIZE.y + 0.06))
	TideProps.solid_box(to, o, Basis(), Vector3(mid, HIGH * 0.5, WALL_Z), Vector3(wide + 0.6, HIGH, 0.14))
	var out: Dictionary = {"rag": _rag(to)}
	out["drops"] = _drops(to)
	out["flakes"] = _flakes(to)
	out["steam"] = _steam(to)
	return out


# --- The frame behind the beds ------------------------------------------------------------------------------

static func _edge(k: int) -> float:
	return BED_X[0] - 1.1 + k * 2.2


static func _frame(b: KitMesh.Builder) -> void:
	var o := Vector3.ZERO
	var bs := Basis()
	var x0: float = _edge(0)
	var x1: float = _edge(5)
	for k: int in 6:
		TideProps.box(b, o, bs, Vector3(_edge(k), HIGH * 0.5 - 0.15, WALL_Z), Vector3(0.11, HIGH + 0.3, 0.12), WHITE, Vector3.ZERO, 0.015)
		TideProps.box(b, o, bs, Vector3(_edge(k), 0.1, WALL_Z + 0.02), Vector3(0.2, 0.34, 0.2), "concrete", Vector3.ZERO, 0.03)
	for y: float in [0.82, HIGH - 0.02]:
		TideProps.box(b, o, bs, Vector3((x0 + x1) * 0.5, y, WALL_Z), Vector3(x1 - x0 + 0.12, 0.09, 0.1), WHITE, Vector3.ZERO, 0.012)
	for k: int in 5:
		# Weathered boards below, panes with one glazing bar above.
		for j: int in 3:
			var tone: String = [PLANK, PALE, PLANK2][(k * 2 + j) % 3]
			TideProps.box(b, o, bs, Vector3(BED_X[k], 0.12 + j * 0.235, WALL_Z), Vector3(2.08, 0.225, 0.05), tone, Vector3.ZERO, 0.012)
		if k == 1:
			continue
		TideProps.box(b, o, bs, Vector3(BED_X[k], 1.5, WALL_Z), Vector3(0.045, 1.28, 0.06), WHITE, Vector3.ZERO, 0.008)
		b.add("glasshouse", KitMesh.quad(Vector2(2.08, 1.28)), Transform3D(bs, Vector3(BED_X[k], 1.5, WALL_Z + 0.01)))
	# The gutter runs down to the west, where its pipe is long gone.
	var g0 := Vector3(x1 + 0.1, HIGH + 0.2, WALL_Z + 0.2)
	var g1 := Vector3(BED_X[0] - 0.18, HIGH + 0.03, WALL_Z + 0.42)
	var along: Vector3 = g1 - g0
	var turn: Basis = Basis(along.normalized(), Vector3.UP, along.normalized().cross(Vector3.UP)).orthonormalized()
	var mid: Vector3 = (g0 + g1) * 0.5
	for part: Array in [[Vector3(0, -0.06, 0), Vector3(along.length(), 0.02, 0.13)], [Vector3(0, 0, 0.07), Vector3(along.length(), 0.13, 0.018)], [Vector3(0, 0, -0.07), Vector3(along.length(), 0.13, 0.018)]]:
		b.add(ZINC, KitMesh.bevel_box(part[1], 0.006), Transform3D(turn, mid + turn * (part[0] as Vector3)))
	for k: int in 6:
		var x: float = _edge(k) + (0.12 if k == 0 else 0.0)
		if k == 0:
			continue
		var t: float = (g0.x - x) / (g0.x - g1.x)
		var at: Vector3 = g0.lerp(g1, t)
		TideProps.pipe(b, o, bs, Vector3(x, HIGH, WALL_Z), at - Vector3(0, 0.075, 0), 0.022, "dark_steel", 6)


# --- The beds -----------------------------------------------------------------------------------------------------

static func top_of(k: int) -> Vector3:
	return Vector3(BED_X[k], SOIL[k], BED_Z)


static func _bed(b: KitMesh.Builder, k: int) -> void:
	var o := Vector3(BED_X[k], 0, BED_Z)
	var bs := Basis()
	var boards: int = 4 if k == 3 else 2
	var h: float = 0.225
	var tone: Array = [[PLANK2, PLANK2], [PALE, PLANK], [PLANK, PALE], [PLANK, PALE], [PLANK, PLANK2]][k]
	for j: int in range(-1, boards):
		var y: float = h * (j + 0.5) + 0.01
		var key: String = tone[posmod(j, 2)]
		for sd: float in [-1.0, 1.0]:
			TideProps.box(b, o, bs, Vector3(0, y, sd * SIZE.y * 0.5), Vector3(SIZE.x, h - 0.008, 0.07), key, Vector3(0, 0, (j * 7 + k) % 3 * 0.25 - 0.25), 0.014)
			TideProps.box(b, o, bs, Vector3(sd * SIZE.x * 0.5, y, 0), Vector3(0.07, h - 0.008, SIZE.y - 0.06), key, Vector3.ZERO, 0.014)
	var top: float = boards * h + 0.03
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			TideProps.box(b, o, bs, Vector3(sx * (SIZE.x * 0.5 - 0.005), top * 0.5 - 0.1, sz * (SIZE.y * 0.5 - 0.005)), Vector3(0.11, top + 0.26, 0.11), PLANK2, Vector3.ZERO, 0.018)
			TideProps.bolts(b, o, bs, Vector3(sx * (SIZE.x * 0.5 - 0.005), 0.06, sz * (SIZE.y * 0.5 + 0.055)), Vector3(sx * (SIZE.x * 0.5 - 0.005), top - 0.06, sz * (SIZE.y * 0.5 + 0.055)), boards, Vector3(0, 0, sz), "dark_steel", 0.018)
	b.add("dirt", _soil(k), Transform3D(bs, Vector3(BED_X[k], SOIL[k] - 0.03, BED_Z)))


## Raked soil, a little higher in the middle.
static func _soil(seed_: int) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var w: float = SIZE.x - 0.05
	var d: float = SIZE.y - 0.05
	var at: Callable = func(i: int, j: int) -> Vector3:
		var x: float = i / 20.0
		var z: float = j / 14.0
		return Vector3((x - 0.5) * w, 0.05 * sin(PI * x) * sin(PI * z) + 0.014 * sin(z * TAU * 3.5 + sin(x * 9.0 + seed_) * 0.4) + 0.006 * sin(i * 2.7 + j * 4.1 + seed_), (z - 0.5) * d)
	for j: int in 15:
		for i: int in 21:
			var p: Vector3 = at.call(i, j)
			v.append(p)
			n.append(((at.call(i, j + 1) as Vector3) - p).cross((at.call(i + 1, j) as Vector3) - p).normalized())
			c.append(Color(0, 0.85, 0.5, 0))
			uv.append(Vector2(p.x, p.z))
	for j: int in 14:
		for i: int in 20:
			var q: int = j * 21 + i
			for t: Array in [[q, q + 1, q + 22], [q, q + 22, q + 21]]:
				KitMesh._emit_tri(idx, t[0], t[1], t[2], v[t[0]], v[t[1]], v[t[2]], Vector3.UP)
	return [v, n, c, uv, idx]


## Twice as high, held by two iron bands, with the keeper's measuring stick at the corner.
static func _deep(b: KitMesh.Builder) -> void:
	var o := Vector3(BED_X[3], 0, BED_Z)
	for y: float in [0.24, 0.7]:
		for sd: float in [-1.0, 1.0]:
			TideProps.box(b, o, Basis(), Vector3(0, y, sd * (SIZE.y * 0.5 + 0.043)), Vector3(SIZE.x - 0.1, 0.06, 0.016), "dark_steel", Vector3.ZERO, 0.004)
			TideProps.box(b, o, Basis(), Vector3(sd * (SIZE.x * 0.5 + 0.043), y, 0), Vector3(0.016, 0.06, SIZE.y - 0.1), "dark_steel", Vector3.ZERO, 0.004)
	var s := Vector3(0.45, 0, SIZE.y * 0.5 + 0.065)
	TideProps.box(b, o, Basis(), s + Vector3(0, 0.6, 0), Vector3(0.09, 1.22, 0.025), "paint:#e9dfc2", Vector3.ZERO, 0.005)
	for j: int in 11:
		TideProps.box(b, o, Basis(), s + Vector3(-0.012 if j % 2 == 0 else -0.024, 0.1 + j * 0.1, 0.014), Vector3(0.062 if j % 2 == 0 else 0.036, 0.014, 0.004), "paint:#a3301f" if j % 5 == 0 else "dark_steel", Vector3.ZERO, 0.0)
	# A spade leans on it: this one takes some digging over.
	var sp := Vector3(-0.42, 0, SIZE.y * 0.5 + 0.1)
	TideProps.pipe(b, o, Basis(), sp + Vector3(0, 0.3, 0.13), sp + Vector3(0, 1.08, 0.0), 0.02, PALE, 6)
	TideProps.box(b, o, Basis(), sp + Vector3(0, 0.17, 0.153), Vector3(0.2, 0.3, 0.018), "steel", Vector3(-9.0, 0, 0), 0.006)
	TideProps.box(b, o, Basis(), sp + Vector3(0, 1.09, 0.0), Vector3(0.15, 0.035, 0.035), PLANK2, Vector3.ZERO, 0.01)


## Wet soil, moss on the boards, a butt that overflowed.
static func _damp(b: KitMesh.Builder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var o := Vector3(BED_X[0], 0, BED_Z)
	for i: int in 44:
		var side: int = i % 3
		var p := Vector3(rng.randf_range(-0.74, 0.74), rng.randf_range(0.02, 0.44), SIZE.y * 0.5 + 0.035)
		if side == 1:
			p.y = 0.455
			p.z += rng.randf_range(-0.05, 0.0)
		elif side == 2:
			p = Vector3(-SIZE.x * 0.5 - 0.035, rng.randf_range(0.05, 0.45), rng.randf_range(-0.5, 0.5))
		var s: float = rng.randf_range(0.035, 0.085)
		var flat := Vector3(s, s * 0.8, s * 0.4) if side == 0 else (Vector3(s, s * 0.35, s * 0.7) if side == 1 else Vector3(s * 0.4, s * 0.8, s))
		b.add("paint:#5d8436" if i % 4 else "paint:#7fa03f", KitMesh.pebble(i % 4), Transform3D(Basis.from_scale(flat), o + p), 0.5, 0.0)


## The heat main's branch: from the trestle to the bed and once round it, held by brackets.
static func _pipe(b: KitMesh.Builder, site: RimeHubSite) -> void:
	var c := Vector3(BED_X[4], 0, BED_Z)
	var x: float = SIZE.x * 0.5 + 0.14
	var z: float = SIZE.y * 0.5 + 0.15
	var main := Vector3(11.86, site.ground_y(11.86, -15.83) + 1.2, -15.83)
	var pts := PackedVector3Array([main, Vector3(c.x + x + 0.35, 1.22, -15.95), Vector3(c.x + x + 0.35, 1.22, c.z - 0.28), Vector3(c.x + x, 1.22, c.z - 0.28), Vector3(c.x + x, 0.33, c.z - 0.28), Vector3(c.x + x, 0.33, c.z + z), Vector3(c.x - x, 0.33, c.z + z), Vector3(c.x - x, 0.33, c.z - z + 0.12), Vector3(c.x - x, 0.62, c.z - z + 0.12), Vector3(c.x + x - 0.25, 0.62, c.z - z + 0.12)])
	b.tube(COPPER, pts, 0.062, 10, 0.12)
	# The first length is lagged like the main it comes from.
	TideProps.pipe(b, Vector3.ZERO, Basis(), main, pts[1].lerp(main, 0.1), 0.12, "paint:main", 12)
	b.cyl("dark_steel", 0.24, 0.16, KitMesh.look_y(main + Vector3(0.08, 0, 0), Vector3.LEFT), 0.02, 14)
	for p: Vector3 in [Vector3(-0.45, 0.33, z), Vector3(0.45, 0.33, z)]:
		TideProps.box(b, c, Basis(), p + Vector3(0, 0, -0.03), Vector3(0.07, 0.17, 0.15), "dark_steel", Vector3.ZERO, 0.01)
	# A red wheel on the riser, a little gauge beside it.
	var w: Vector3 = c + Vector3(x, 0.86, -0.28)
	TideProps.pipe(b, w, Basis(), Vector3.ZERO, Vector3(0, 0, 0.17), 0.025, "dark_steel", 6)
	var ring := PackedVector3Array()
	for i: int in 13:
		ring.append(w + Vector3(cos(TAU * i / 12.0) * 0.13, sin(TAU * i / 12.0) * 0.13, 0.17))
	b.tube("paint:red", ring, 0.018, 6)
	for i: int in 2:
		var d := Vector3(cos(i * PI * 0.5 + 0.4), sin(i * PI * 0.5 + 0.4), 0) * 0.12
		b.rod("paint:red", w + d + Vector3(0, 0, 0.17), w - d + Vector3(0, 0, 0.17), 0.012, 5)


static func _lamp(b: KitMesh.Builder) -> void:
	var o := Vector3(BED_X[2], 0, 0)
	var post := Vector3(0, HIGH, WALL_Z)
	var hood := Vector3(0, LAMP_Y + 0.12, BED_Z + 0.02)
	TideProps.pipe(b, o, Basis(), post, post + Vector3(0, 0.5, 0), 0.045, "dark_steel", 8)
	b.tube("dark_steel", PackedVector3Array([o + post + Vector3(0, 0.45, 0), o + Vector3(0, HIGH + 0.45, BED_Z - 0.1), o + Vector3(0, LAMP_Y + 0.42, BED_Z + 0.02), o + hood + Vector3(0, 0.1, 0)]), 0.032, 8, 0.1)
	b.rod("dark_steel", o + post + Vector3(0, 0.05, 0), o + Vector3(0, HIGH + 0.44, BED_Z - 0.35), 0.016, 5)
	var at := Transform3D(Basis(), o + hood)
	b.add("paint:#2f5a50", KitMesh.lathe(PackedVector3Array([Vector3(0.44, -0.14, 1), Vector3(0.43, -0.12, 0), Vector3(0.2, 0.05, 0), Vector3(0.1, 0.13, 0), Vector3(0.05, 0.14, 1)]), 24), at)
	b.add("trim:warm", KitMesh.bevel_cylinder(0.12, 0.07, 0.03, 14), at * Transform3D(Basis(), Vector3(0, -0.09, 0)))
	b.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(0.0, -0.1, 1), Vector3(0.41, -0.13, 1)]), 24), at)


## What the lamp throws on the bed: a soft cone, and the one small light of the job.
static func lamp_light(to: Node3D) -> void:
	var top: float = LAMP_Y - 0.02
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 24:
		var q: Array = []
		for s: int in 2:
			var a: float = TAU * (i + s) / 24.0
			q.append([Vector3(cos(a) * 0.4, top, sin(a) * 0.4), Color(1.0, 0.82, 0.5, 0.2)])
			q.append([Vector3(cos(a) * 0.86, SOIL[2] + 0.05, sin(a) * 0.62), Color(1.0, 0.82, 0.5, 0.0)])
		for j: int in [0, 1, 3, 0, 3, 2]:
			st.set_color(q[j][1])
			st.add_vertex(q[j][0])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.name = "LampCone"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	mi.position = Vector3(BED_X[2], 0, BED_Z)
	to.add_child(mi)
	var l := SpotLight3D.new()
	l.name = "LampLight"
	l.light_color = Color(1.0, 0.8, 0.5)
	l.light_energy = 5.0
	l.spot_range = 3.2
	l.spot_angle = 38.0
	l.spot_attenuation = 0.7
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 10.0
	l.position = Vector3(BED_X[2], LAMP_Y + 0.05, BED_Z)
	l.rotation = Vector3(-PI * 0.5, 0, 0)
	to.add_child(l)


## The broken pane: teeth of glass left in the frame, snow blown in on the bed.
static func _draught(b: KitMesh.Builder) -> void:
	var x: float = BED_X[1]
	TideProps.box(b, Vector3.ZERO, Basis(), Vector3(x + 0.34, 1.98, WALL_Z), Vector3(0.045, 0.34, 0.06), WHITE, Vector3(0, 0, 7), 0.008)
	for s: Array in [[Vector3(-0.35, 0.44, -0.34), Vector3(0.55, 0.13, 0.24)], [Vector3(0.36, 0.44, -0.38), Vector3(0.46, 0.1, 0.2)], [Vector3(-0.1, 0.47, 0.57), Vector3(0.5, 0.035, 0.07)], [Vector3(0.3, -0.03, 0.72), Vector3(0.5, 0.14, 0.2)], [Vector3(-0.3, -0.03, 0.7), Vector3(0.36, 0.1, 0.17)]]:
		_heap(b, Vector3(x, 0, BED_Z) + (s[0] as Vector3), s[1])


## The teeth of glass still in the frame: thick, pale and a little cloudy, or nobody sees the pane is broken.
static func _teeth(to: Node3D) -> void:
	var hw: float = 1.04
	var teeth: Array = [
		[Vector2(-hw, 0.86), Vector2(-hw, 1.62), Vector2(-hw + 0.3, 1.02)], [Vector2(-hw, 0.86), Vector2(-hw + 0.3, 1.02), Vector2(-hw + 0.62, 0.86)],
		[Vector2(-hw, 2.14), Vector2(-hw + 0.72, 2.14), Vector2(-hw + 0.16, 1.78)], [Vector2(-0.32, 0.86), Vector2(-0.12, 1.12), Vector2(0.1, 0.86)],
		[Vector2(hw, 0.86), Vector2(hw - 0.5, 0.86), Vector2(hw - 0.2, 1.24)], [Vector2(hw, 0.86), Vector2(hw - 0.2, 1.24), Vector2(hw, 1.52)],
		[Vector2(hw, 2.14), Vector2(hw, 1.7), Vector2(hw - 0.34, 1.94)], [Vector2(hw, 2.14), Vector2(hw - 0.34, 1.94), Vector2(hw - 0.62, 2.14)]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t: Array in teeth:
		var mid: Vector2 = ((t[0] as Vector2) + (t[1] as Vector2) + (t[2] as Vector2)) / 3.0
		for i: int in 3:
			var a: Vector2 = t[i]
			var c: Vector2 = t[(i + 1) % 3]
			var a2: Vector2 = a.move_toward(mid, 0.022)
			var c2: Vector2 = c.move_toward(mid, 0.022)
			for q: Array in [[a, 0.95], [c, 0.95], [c2, 0.42], [a, 0.95], [c2, 0.42], [a2, 0.42], [a2, 0.42], [c2, 0.42], [mid, 0.3]]:
				st.set_normal(Vector3.BACK)
				st.set_color(Color(0.8, 0.93, 1.0, q[1]))
				st.add_vertex(Vector3((q[0] as Vector2).x, (q[0] as Vector2).y, 0.012))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.15
	m.emission_enabled = true
	m.emission = Color(0.1, 0.14, 0.17)
	var mi := MeshInstance3D.new()
	mi.name = "Teeth"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = Vector3(BED_X[1], 0, WALL_Z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	to.add_child(mi)


static func _rag(to: Node3D) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX := 7
	const NY := 10
	for j: int in NY + 1:
		for i: int in NX + 1:
			var u: float = float(i) / NX
			var t: float = float(j) / NY
			st.set_color(Color("#e2d6bd") if j in [7, 9] else Color("#b2402f"))
			st.set_uv(Vector2(u, t))
			# An old scarf tied to the bar: long and thin, the wind from behind has it.
			var torn: float = 0.05 * absf(sin(i * 2.3)) * float(j == NY)
			st.add_vertex(Vector3((u - 0.5) * lerpf(0.09, 0.23, minf(t * 3.0, 1.0)) - 0.34 * t * t, -t * (0.72 - torn), 0.34 * t - 0.1 * t * t + sin(t * 9.0 + u * 2.0) * 0.035 * t))
	for j: int in NY:
		for i: int in NX:
			var q: int = j * (NX + 1) + i
			for k: int in [q, q + 1, q + NX + 2, q, q + NX + 2, q + NX + 1]:
				st.add_index(k)
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/fabric.gdshader")
	m.set_shader_parameter("sway", 0.3)
	m.set_shader_parameter("grime", 0.25)
	var mi := MeshInstance3D.new()
	mi.name = "Rag"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = Vector3(BED_X[1] + 0.3, 1.86, WALL_Z + 0.06)
	mi.visibility_range_end = 90.0
	to.add_child(mi)
	return mi


# --- What moves ------------------------------------------------------------------------------------------------------

static func _motes(to: Node3D, called: String, n: int, life: float, mesh: Mesh) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = called
	p.amount = n
	p.lifetime = life
	p.mesh = mesh
	p.local_coords = true
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 60.0
	to.add_child(p)
	return p


static func _drops(to: Node3D) -> CPUParticles3D:
	var drop := SphereMesh.new()
	drop.radius = 0.03
	drop.height = 0.11
	drop.radial_segments = 6
	drop.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.92, 1.0)
	m.roughness = 0.08
	m.emission_enabled = true
	m.emission = Color(0.16, 0.24, 0.3)
	drop.material = m
	var p := _motes(to, "Drops", 5, 0.6, drop)
	p.position = Vector3(BED_X[0] - 0.12, HIGH - 0.02, BED_Z - 0.44)
	p.direction = Vector3.DOWN
	p.spread = 0.0
	p.gravity = Vector3(0, -9.0, 0)
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	return p


static func _flakes(to: Node3D) -> CPUParticles3D:
	var f := SphereMesh.new()
	f.radius = 0.014
	f.height = 0.028
	f.radial_segments = 5
	f.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.97, 1.0)
	f.material = m
	var p := _motes(to, "Flakes", 14, 1.7, f)
	p.position = Vector3(BED_X[1], 1.5, WALL_Z + 0.1)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.7, 0.35, 0.02)
	p.direction = Vector3(0, -0.15, 1)
	p.spread = 12.0
	p.gravity = Vector3(0, -0.55, 0)
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.2
	return p


static func _steam(to: Node3D) -> CPUParticles3D:
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.02)
	tex.width = 32
	tex.height = 32
	m.albedo_texture = tex
	q.material = m
	var p := _motes(to, "Steam", 7, 2.6, q)
	p.position = Vector3(BED_X[4], 0.45, BED_Z + SIZE.y * 0.5 + 0.12)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.8, 0.02, 0.02)
	p.direction = Vector3.UP
	p.spread = 10.0
	p.gravity = Vector3(0, 0.05, 0)
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.3
	var fade := Gradient.new()
	fade.set_color(0, Color(0.9, 0.95, 1.0, 0.0))
	fade.set_color(1, Color(0.9, 0.95, 1.0, 0.0))
	fade.add_point(0.3, Color(0.9, 0.95, 1.0, 0.2))
	p.color_ramp = fade
	return p


## Icicles along the gutter, but none over the warm end, and the wet soil under the drip.
static func _ice(to: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 17:
		var x: float = 1.5 + i * 0.37 + rng.randf_range(-0.1, 0.1)
		var t: float = (_edge(5) + 0.1 - x) / (_edge(5) + 0.1 - BED_X[0] + 0.18)
		var at := Vector3(x, lerpf(HIGH + 0.13, HIGH - 0.04, t), WALL_Z + lerpf(0.2, 0.42, t))
		var ln: float = rng.randf_range(0.1, 0.34)
		var r: float = 0.018 + ln * 0.07
		for s: int in 6:
			var a := Vector3(cos(TAU * s / 6.0), 0, sin(TAU * s / 6.0))
			var c := Vector3(cos(TAU * (s + 1) / 6.0), 0, sin(TAU * (s + 1) / 6.0))
			for p: Array in [[at + a * r, a], [at - Vector3(0, ln, 0), (a + c).normalized()], [at + c * r, c]]:
				st.set_normal(p[1])
				st.add_vertex(p[0])
	var mi := MeshInstance3D.new()
	mi.name = "Icicles"
	mi.mesh = st.commit()
	var im := StandardMaterial3D.new()
	im.albedo_color = Color(0.78, 0.9, 0.97)
	im.roughness = 0.12
	im.cull_mode = BaseMaterial3D.CULL_DISABLED
	im.emission_enabled = true
	im.emission = Color(0.1, 0.15, 0.19)
	mi.material_override = im
	mi.visibility_range_end = 60.0
	to.add_child(mi)
	var wet := MeshInstance3D.new()
	wet.name = "Wet"
	var am := ArrayMesh.new()
	var s0: Array = _soil(0)
	var a0: Array = []
	a0.resize(Mesh.ARRAY_MAX)
	a0[Mesh.ARRAY_VERTEX] = s0[0]
	a0[Mesh.ARRAY_NORMAL] = s0[1]
	a0[Mesh.ARRAY_INDEX] = s0[4]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a0)
	wet.mesh = am
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.045, 0.035, 0.03, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.12
	m.metallic_specular = 0.7
	wet.material_override = m
	wet.position = Vector3(BED_X[0], SOIL[0] - 0.026, BED_Z)
	wet.visibility_range_end = 60.0
	to.add_child(wet)


# --- The keeper's corner ----------------------------------------------------------------------------------------------

## The bench with the diary, a pencil and a mug, at the node's own middle; z is its front.
static func bench(to: Node3D) -> void:
	var b := _b()
	var o := Vector3.ZERO
	var bs := Basis()
	for z: float in [-0.17, 0.0, 0.17]:
		TideProps.box(b, o, bs, Vector3(0, 0.46, z), Vector3(1.5, 0.05, 0.155), PALE if z == 0.0 else PLANK, Vector3.ZERO, 0.012)
	for sx: float in [-0.58, 0.58]:
		TideProps.box(b, o, bs, Vector3(sx, 0.17, 0), Vector3(0.09, 0.56, 0.4), PLANK2, Vector3.ZERO, 0.015)
	TideProps.box(b, o, bs, Vector3(0, 0.2, 0), Vector3(1.16, 0.09, 0.05), PLANK2, Vector3.ZERO, 0.012)
	# The diary lies open: leather, two swelling blocks of pages, a ribbon.
	var t := Transform3D(Basis(Vector3.UP, 0.14).rotated(Vector3.RIGHT, 0.0), Vector3(-0.14, 0.487, 0.0))
	b.box("paint:#6f3427", Vector3(0.66, 0.02, 0.44), t, 0.008)
	for sd: float in [-1.0, 1.0]:
		b.box("paint:#f1ead6", Vector3(0.3, 0.035, 0.4), t * KitMesh.xf(Vector3(sd * 0.155, 0.027, 0), Vector3(0, 0, sd * -3.5)), 0.01)
		for j: int in 6:
			b.box("paint:#5b5a66", Vector3(0.22 - 0.05 * ((j * 3 + int(sd)) % 3), 0.003, 0.009), t * KitMesh.xf(Vector3(sd * 0.155 - 0.01 * j * 0.3, 0.047, -0.14 + j * 0.055), Vector3(0, 0, sd * -3.5)), 0.0)
	b.box("paint:red", Vector3(0.018, 0.004, 0.52), t * KitMesh.xf(Vector3(0.012, 0.047, 0.05)), 0.0)
	b.rod("paint:yellow", t * Vector3(0.4, 0.012, -0.14), t * Vector3(0.45, 0.012, 0.1), 0.013, 6)
	b.add("paint:#3c6478", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 1), Vector3(0.055, 0, 1), Vector3(0.062, 0.12, 1), Vector3(0.052, 0.12, 1), Vector3(0.048, 0.03, 1), Vector3(0, 0.03, 1)]), 14), Transform3D(bs, Vector3(0.52, 0.485, -0.02)))
	b.tube("paint:#3c6478", PackedVector3Array([Vector3(0.575, 0.585, -0.02), Vector3(0.625, 0.57, -0.02), Vector3(0.62, 0.525, -0.02), Vector3(0.57, 0.515, -0.02)]), 0.01, 6, 0.015)
	_mesh(b, to, "Bench")
	TideProps.solid_box(to, o, bs, Vector3(0, 0.25, 0), Vector3(1.5, 0.5, 0.5))


## Where a plant's pot stands in the coat (the coat node's own space).
static func nest(k: int) -> Vector3:
	return [Vector3(-0.38, 0.17, 0.12), Vector3(-0.02, 0.17, 0.2), Vector3(-0.2, 0.17, -0.2), Vector3(0.2, 0.17, -0.17), Vector3(0.36, 0.17, 0.14)][k]


## The coat on its pallet, laid round the pots: wool body with folds, fleece collar, sleeves, brass buttons.
static func coat(to: Node3D) -> void:
	var b := _b()
	for x: float in [-0.7, -0.35, 0.0, 0.35, 0.7]:
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(x, 0.1, 0), Vector3(0.3, 0.035, 1.12), PALE if x == 0.35 else PLANK, Vector3.ZERO, 0.01)
	for z: float in [-0.45, 0.0, 0.45]:
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0, 0.03, z), Vector3(1.66, 0.12, 0.1), PLANK2, Vector3.ZERO, 0.012)
	_mesh(b, to, "Pallet")
	var c: RefCounted = (load("res://planet/planets/rime/jobs/beds_plants.gd") as GDScript).new()
	var wool := Color("#6e4a17")
	var dark := Color("#3f2817")
	var fleece := Color("#eadfc8")
	_wool(c, wool, dark)
	# One sleeve lies across the front, the other has slipped off the pallet into the snow.
	for sleeve: Array in [[Vector3(-0.72, 0.24, -0.1), Vector3(-0.86, 0.22, 0.2), Vector3(-0.66, 0.2, 0.47), Vector3(-0.26, 0.2, 0.55), Vector3(0.12, 0.21, 0.5)], [Vector3(0.7, 0.25, -0.12), Vector3(0.92, 0.22, 0.08), Vector3(1.04, 0.12, 0.3), Vector3(1.03, 0.06, 0.55), Vector3(0.9, 0.06, 0.78)]]:
		var fine: Array = []
		for i: int in 17:
			var f: float = i / 16.0 * 4.0
			var j: int = mini(int(f), 3)
			fine.append((sleeve[j] as Vector3).cubic_interpolate(sleeve[j + 1], sleeve[maxi(j - 1, 0)], sleeve[mini(j + 2, 4)], f - j) + Vector3(0, sin(i * 1.9) * 0.012, sin(i * 2.6) * 0.01))
		for piece: Array in [[fine, 0.15, 0.105, wool.lightened(0.05)], [fine.slice(14), 0.122, 0.12, dark]]:
			var v0: int = (c.get("v") as PackedVector3Array).size()
			c.call("_stem", piece[0], piece[1], piece[2], piece[3], 0.0, 10)
			var v: PackedVector3Array = c.get("v")  # cloth without an arm in it lies flat
			for i: int in range(v0, v.size()):
				var line: Vector3 = (piece[0] as Array)[(i - v0) / 11]
				v[i].y = line.y + (v[i].y - line.y) * 0.5
			c.set("v", v)
		c.call("_ball", fine[16], Vector3(0.09, 0.045, 0.09), Color("#1c1a1f"), 0.0)
	# The collar lies at the back.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in 44:
		var a: float = lerpf(PI * 1.12, PI * 1.88, i / 43.0)
		var p := Vector3(cos(a) * (0.7 + 0.09 * (i % 2)), 0.26 + 0.06 * sin(a - PI) - 0.03 * (i % 2), sin(a) * (0.47 + 0.09 * (i % 2)))
		c.call("_ball", p + Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.015, 0.02), rng.randf_range(-0.03, 0.03)), Vector3.ONE * rng.randf_range(0.065, 0.09), fleece.darkened(rng.randf() * 0.1), 0.0)
	for i: int in 4:
		c.call("_ball", Vector3(0.3 + i * 0.1, 0.255 + i * 0.012, 0.475 - i * 0.06), Vector3(0.032, 0.018, 0.032), Color("#d2a645"), 0.0)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Coat"
	mi.mesh = c.call("mesh")
	mi.material_override = m
	mi.visibility_range_end = 140.0
	to.add_child(mi)
	TideProps.solid_box(to, Vector3.ZERO, Basis(), Vector3(0, 0.15, 0.05), Vector3(1.7, 0.4, 1.2))


static func _wool(c: RefCounted, wool: Color, dark: Color) -> void:
	const NR := 16
	const NA := 56
	var at: Callable = func(r: int, s: int) -> Vector3:
		var a: float = TAU * s / NA
		var f: float = float(r) / NR
		var edge: float = 1.0 + 0.05 * sin(a * 3.0 + 1.0) + 0.03 * sin(a * 7.0)
		var rim: float = exp(-pow((f - 0.76) / 0.13, 2.0))
		var fold: float = (0.028 * sin(a * 11.0 + f * 5.0) + 0.02 * sin(a * 17.0 - f * 9.0)) * smoothstep(0.3, 0.8, f)
		var p := Vector3(cos(a) * f * edge * 0.95, 0.135 + rim * 0.2 + fold * 1.3 - 0.085 * smoothstep(0.86, 1.0, f), sin(a) * f * edge * 0.7)
		if absf(p.x) < 0.88 and absf(p.z) < 0.6:
			p.y = maxf(p.y, 0.13)  # never through the pallet
		return p
	var v: PackedVector3Array = c.get("v")
	var from: int = v.size()
	for r: int in NR + 1:
		for s: int in NA + 1:
			var p: Vector3 = at.call(r, s)
			var n: Vector3 = ((at.call(r, s + 1) as Vector3) - (at.call(r, s - 1) as Vector3)).cross((at.call(mini(r + 1, NR), s) as Vector3) - (at.call(maxi(r - 1, 0), s) as Vector3))
			if r == 0:
				n = Vector3.UP
			var lining: float = smoothstep(0.72, 0.6, float(r) / NR)
			c.call("_put", p, n if n.y > 0.0 else -n, wool.lerp(dark, lining * 0.75).darkened(0.3 * maxf(0.0, -sin(TAU * s / NA * 11.0 + float(r) / NR * 5.0))), 0.0)
	for r: int in NR:
		for s: int in NA:
			var q: int = from + r * (NA + 1) + s
			c.call("_tri", q, q + 1, q + NA + 2)
			c.call("_tri", q, q + NA + 2, q + NA + 1)


## The keeper's sign at the west end. Its snow hides the writing until the beds are full.
static func sign_board(to: Node3D, lines: PackedStringArray) -> MeshInstance3D:
	var b := _b()
	for sx: float in [-0.6, 0.6]:
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(sx, 0.5, -0.05), Vector3(0.08, 1.5, 0.07), PLANK2, Vector3(0, 0, sx * 3.0), 0.012)
	for j: int in 3:
		TideProps.box(b, Vector3.ZERO, Basis(), Vector3(0.01 * (j - 1), 0.78 + j * 0.2, 0), Vector3(1.52 - 0.04 * (j % 2), 0.192, 0.045), PALE, Vector3(0, 0, [0.8, -0.5, 0.4][j]), 0.012)
	_mesh(b, to, "Sign")
	TideProps.solid_box(to, Vector3.ZERO, Basis(), Vector3(0, 0.55, -0.03), Vector3(1.5, 1.2, 0.16))
	var hand := FontVariation.new()  # leaning letters, written line by line and never quite level
	hand.base_font = load("res://ui/fonts/barlow/Barlow-Medium.ttf")
	hand.fallbacks = [load("res://ui/fonts/cjk/NotoSansSC-Subset.otf"), load("res://ui/fonts/cjk/NotoSansJP-Subset.otf")]
	hand.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.28, 1.0), Vector2.ZERO)
	for j: int in lines.size():
		var l := Label3D.new()
		l.text = lines[j]
		l.font = hand
		l.font_size = 64
		l.outline_size = 0
		var wide: float = hand.get_string_size(lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
		l.pixel_size = minf(0.0021 if j == 0 else 0.0018, 1.36 / maxf(wide, 1.0))  # a long language writes smaller
		l.modulate = Color(0.13, 0.09, 0.07)
		l.shaded = true
		l.position = Vector3(-0.01 * j, 1.18 - j * 0.2, 0.034)
		l.rotation_degrees = Vector3(0, 0, [1.3, -0.9, 0.9][j % 3])
		l.visibility_range_end = 40.0
		to.add_child(l)
	var s := _b()
	for p: Array in [[Vector3(-0.36, 0.72, 0.03), Vector3(0.42, 0.62, 0.1)], [Vector3(0.34, 0.7, 0.03), Vector3(0.46, 0.66, 0.11)], [Vector3(0.0, 0.66, 0.05), Vector3(0.5, 0.56, 0.12)], [Vector3(0.02, 1.24, 0.0), Vector3(0.76, 0.12, 0.13)]]:
		_heap(s, p[0], p[1])
	return _mesh(s, to, "SignSnow")
