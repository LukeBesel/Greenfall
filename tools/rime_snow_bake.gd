extends Node3D
## Dev: bakes the snow robots of planet/planets/rime/fun/snow_bots.gd and the ice shells of iced_bot.gd from
## the game's own robot models, into planet/planets/rime/fun/shapes/. Run again when a robot's model changes:
##   godot --headless --path . res://tools/rime_snow_bake.tscn -- [--only=pan,shell_scoopie]
## A model is filled into a grid of small cubes, the grid is blurred and roughened, and a skin is laid over it:
## what hands of snow would make of that shape. Eyes, arms and hats are scrap, stuck in where the skin is.

const Bits := preload("res://planet/planets/rime/fun/scrap_bits.gd")
const OUT: String = "res://planet/planets/rime/fun/shapes/"
const VOX: float = 0.04

## src: whose model; xf: how it was built wrong; eyes: [x, y] of one eye on the model (the other mirrors it);
## face: which way the face looks; arms: [kind, side, height, up angle, length]; snow: more snow, in the
## built frame: ["ball"|"block"|"post", centre, half size].
var specs: Array[Dictionary] = [
	{"id": "pan", "src": "scoopie", "eyes": Vector2(0.1, 0.84), "eye": ["cap_red", "cap_red"], "arms": [["spoon", 1, 0.5, 0.5, 0.36], ["fork", -1, 0.5, 0.35, 0.36]], "hat": "pan", "neck": 0.62},
	{"id": "upside", "src": "frost_plow", "xf": Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO), "eyes": Vector2(0.09, 0.0), "eye": ["nut", "nut"], "arms": [["stick", 1, 0.45, 0.2, 0.4], ["stick", -1, 0.45, 0.2, 0.4]]},
	{"id": "juno", "src": "juno", "xf": Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.5), Vector3(0, 0.75, 0)), "eyes": Vector2(0.075, 0.02), "eye": ["cap_blue", "cap_blue"], "arms": [], "pole": true},
	{"id": "backwards", "src": "haulbug", "eyes": Vector2(0.09, 0.67), "back": true, "eye": ["button", "button"], "arms": [["spanner", 1, 0.45, 0.3, 0.38], ["spanner", -1, 0.45, 0.6, 0.38]]},
	{"id": "tall", "src": "lumi", "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 1.95, 1.0)), Vector3.ZERO), "eyes": Vector2(0.125, 0.88), "eye": ["cap_blue", "cap_tin"], "arms": [["pipe", 1, 0.95, -0.5, 0.55], ["stick", -1, 0.95, 0.75, 0.6]], "neck": 1.16, "bits": ["cork"]},
	{"id": "melted", "src": "drip", "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(1.3, 0.6, 1.3)), Vector3.ZERO), "eyes": Vector2(0.1, 0.84), "eye": ["button", "cap_blue"], "drop": 0.07, "arms": [["spoon", 1, 0.22, -0.35, 0.34], ["spoon", -1, 0.25, -0.3, 0.34]], "snow": [["ball", Vector3(0.1, 0.0, -0.15), Vector3(0.85, 0.1, 0.75)]]},
	{"id": "three", "src": "scoopie", "eyes": Vector2(0.12, 0.83), "eye": ["cap_tin", "gear", "cap_tin"], "arms": [["brush", 1, 0.5, 0.7, 0.4], ["pipe", -1, 0.5, 0.2, 0.36]], "neck": 0.62},
	{"id": "arms", "src": "multibot", "eyes": Vector2(0.1, 0.84), "eye": ["cap_red", "nut"], "arms": [["stick", 1, 0.5, 0.95, 0.95], ["stick", -1, 0.5, -0.15, 1.0]], "neck": 0.62},
	{"id": "tiny", "src": "frost_plow", "xf": Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.5), Vector3.ZERO), "eyes": Vector2(0.17, 0.0), "eye": ["cap_tin", "cap_tin"], "arms": [["fork", 1, 0.25, 0.9, 0.42], ["spoon", -1, 0.25, 0.9, 0.42]]},
	{"id": "heads", "src": "seedling", "eyes": Vector2(0.1, 0.84), "eye": ["button", "button"], "arms": [["spring", 1, 0.5, 0.45, 0.34], ["fork", -1, 0.5, 0.3, 0.36]], "snow": [["ball", Vector3(0.03, 1.13, -0.16), Vector3(0.22, 0.185, 0.2)]], "more_eyes": [Vector3(0.1, 1.16, 0), Vector3(-0.04, 1.16, 0)], "neck": 0.95},
	{"id": "bale", "src": "haulbug", "eyes": Vector2(0.09, 0.67), "eye": ["cap_red", "cap_tin"], "arms": [["stick", 1, 0.45, 0.5, 0.36], ["stick", -1, 0.45, 0.5, 0.36]], "snow": [["block", Vector3(0, 0.3, -1.0), Vector3(0.27, 0.27, 0.25)]], "strap": true},
	{"id": "lean", "src": "scoopie", "xf": Transform3D(Basis(Vector3.BACK, 0.36), Vector3(0.12, 0.1, 0)), "eyes": Vector2(0.1, 0.84), "eye": ["cap_blue", "button"], "arms": [["fork", 1, 0.62, 0.7, 0.34]], "snow": [["ball", Vector3(0.12, 0.05, 0), Vector3(0.5, 0.2, 0.42)]], "crutch": true},
	{"id": "big", "src": "juno", "xf": Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 3.6), Vector3(0, 0.62, 0)), "eyes": Vector2(0.075, 0.02), "eye": ["gear", "gear"], "arms": [["brush", 1, 0.7, 0.6, 0.45]]},
	{"id": "half", "src": "scoopie", "cut": 0.52, "eyes": Vector2(0.1, 0.42), "eye": ["cap_red", "cap_blue"], "arms": [["spoon", 1, 0.4, 0.4, 0.34]], "shovel": true, "snow": [["ball", Vector3(0.75, 0.05, 0.1), Vector3(0.2, 0.2, 0.2)], ["ball", Vector3(-0.72, 0.03, -0.2), Vector3(0.13, 0.13, 0.13)]]},
]
const SHELLS: Array[String] = ["scoopie", "multibot", "finder"]
const LOOKS: Array[String] = ["salvage", "restored", "hover"]  # modern wears the restored one's
const ARM_UP: float = 0.95  # iced_bot.gd holds the arm there

var _n := Vector3i.ZERO
var _o := Vector3.ZERO
var _solid := PackedByteArray()
var _d := PackedFloat32Array()
var _iso: float = 0.36


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	for s: Dictionary in specs:
		if only.is_empty() or s["id"] in only:
			await _snow(s)
	for t: String in SHELLS:
		if only.is_empty() or "shell_" + t in only:
			for look: String in LOOKS:
				await _shell(t, look)
	get_tree().quit()


# --- The model ----------------------------------------------------------------------------------------

func _model(src: String, look: String = "restored") -> Node3D:
	var n: Node3D
	match src:
		"lumi":
			n = PatchModel.new()
		"juno":
			n = GlimBot.new()
		_:
			n = RobotVisual.new()
	add_child(n)
	n.process_mode = Node.PROCESS_MODE_DISABLED
	if n is RobotVisual:
		(n as RobotVisual).build(src, look, "")
	return n


## The solid parts of a model: [[mesh, transform to its root]].
func _parts(n: Node3D) -> Array:
	var out: Array = []
	var inv: Transform3D = n.global_transform.affine_inverse()
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.visibility_range_begin > 0.0:
			continue
		if mi.name in ["HoverRing"] or mi.mesh is QuadMesh or mi.mesh is PlaneMesh:
			continue
		if n is RobotVisual and mi in [(n as RobotVisual)._ground, (n as RobotVisual)._beam]:
			continue
		if n is PatchModel and mi in [(n as PatchModel)._plume, (n as PatchModel)._beam, (n as PatchModel)._holo]:
			continue
		var m: Material = mi.material_override if mi.material_override != null else mi.get_active_material(0)
		if m is BaseMaterial3D and (m as BaseMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
			continue
		out.append([mi.mesh, inv * mi.global_transform])
	return out


# --- The grid -----------------------------------------------------------------------------------------

func _i(x: int, y: int, z: int) -> int:
	return x + _n.x * (y + _n.y * z)


func _fill(tris: PackedVector3Array, extra: Array, cut: float) -> void:
	var box := AABB(tris[0], Vector3.ZERO)
	for p: Vector3 in tris:
		box = box.expand(p)
	for e: Array in extra:
		box = box.merge(AABB((e[1] as Vector3) - (e[2] as Vector3), (e[2] as Vector3) * 2.0))
	box = box.grow(VOX * 6.0)
	_o = box.position
	_n = Vector3i((box.size / VOX).ceil()) + Vector3i.ONE
	var total: int = _n.x * _n.y * _n.z
	var hit := PackedByteArray()
	hit.resize(total)
	for i: int in range(0, tris.size(), 3):
		var a: Vector3 = tris[i]
		var u: Vector3 = tris[i + 1] - a
		var v: Vector3 = tris[i + 2] - a
		var k: int = maxi(1, ceili(maxf(maxf(u.length(), v.length()), (u - v).length()) / (VOX * 0.6)))
		for s: int in k + 1:
			for t: int in k + 1 - s:
				var g := Vector3i(((a + u * s / k + v * t / k - _o) / VOX).round())
				hit[_i(g.x, g.y, g.z)] = 1
	# What the outside cannot reach once small gaps are closed is snow all through.
	var shut: PackedByteArray = _grow(hit)
	var seen := PackedByteArray()
	seen.resize(total)
	var todo: Array[Vector3i] = [Vector3i.ZERO]
	seen[0] = 1
	while not todo.is_empty():
		var g: Vector3i = todo.pop_back()
		for q: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var w: Vector3i = g + q
			if w.x < 0 or w.y < 0 or w.z < 0 or w.x >= _n.x or w.y >= _n.y or w.z >= _n.z:
				continue
			var j: int = _i(w.x, w.y, w.z)
			if seen[j] == 0 and shut[j] == 0:
				seen[j] = 1
				todo.append(w)
	var back: PackedByteArray = _grow(seen)
	_solid = PackedByteArray()
	_solid.resize(total)
	for z: int in _n.z:
		for y: int in _n.y:
			for x: int in _n.x:
				var j: int = _i(x, y, z)
				var p: Vector3 = _o + Vector3(x, y, z) * VOX
				var on: bool = (hit[j] == 1 or back[j] == 0) and p.y < cut
				for e: Array in extra:
					if on:
						break
					var q: Vector3 = (p - (e[1] as Vector3)) / (e[2] as Vector3)
					on = q.length() < 1.0 if e[0] == "ball" else (maxf(maxf(absf(q.x), absf(q.y)), absf(q.z)) < 1.0 if e[0] == "block" else Vector2(q.x, q.z).length() < 1.0 and absf(q.y) < 1.0)
				_solid[j] = 1 if on else 0


func _grow(a: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = a.duplicate()
	for z: int in range(1, _n.z - 1):
		for y: int in range(1, _n.y - 1):
			for x: int in range(1, _n.x - 1):
				var j: int = _i(x, y, z)
				if a[j] == 0 and (a[j - 1] or a[j + 1] or a[j - _n.x] or a[j + _n.x] or a[j - _n.x * _n.y] or a[j + _n.x * _n.y]):
					out[j] = 1
	return out


func _blur(a: PackedFloat32Array, turns: int) -> PackedFloat32Array:
	for turn: int in turns:
		for step: int in [1, _n.x, _n.x * _n.y]:
			var b := PackedFloat32Array()
			b.resize(a.size())
			for j: int in range(step, a.size() - step):
				b[j] = (a[j - step] + a[j] * 2.0 + a[j + step]) * 0.25
			a = b
	return a


func _at(p: Vector3, f: PackedFloat32Array) -> float:
	var q: Vector3 = ((p - _o) / VOX).clamp(Vector3.ZERO, Vector3(_n) - Vector3.ONE * 1.01)
	var g := Vector3i(q.floor())
	var t: Vector3 = q - Vector3(g)
	var j: int = _i(g.x, g.y, g.z)
	var sy: int = _n.x
	var sz: int = _n.x * _n.y
	return lerpf(lerpf(lerpf(f[j], f[j + 1], t.x), lerpf(f[j + sy], f[j + sy + 1], t.x), t.y),
		lerpf(lerpf(f[j + sz], f[j + sz + 1], t.x), lerpf(f[j + sz + sy], f[j + sz + sy + 1], t.x), t.y), t.z)


func _slope(p: Vector3) -> Vector3:
	const E: float = VOX
	return -Vector3(_at(p + Vector3(E, 0, 0), _d) - _at(p - Vector3(E, 0, 0), _d), _at(p + Vector3(0, E, 0), _d) - _at(p - Vector3(0, E, 0), _d),
		_at(p + Vector3(0, 0, E), _d) - _at(p - Vector3(0, 0, E), _d)).normalized()


## The skin met on the way from `from` along `way` (null: none).
func _meet(from: Vector3, way: Vector3) -> Variant:
	var d: Vector3 = way.normalized()
	for k: int in 600:
		var p: Vector3 = from + d * k * 0.006
		if AABB(_o, Vector3(_n) * VOX).has_point(p) and _at(p, _d) > _iso:
			return p
	return null


## One vertex in each cube the skin runs through, one quad across each edge it cuts.
func _skin(floor_y: float) -> Array:
	var verts := PackedVector3Array()
	var ids: Dictionary = {}
	var idx := PackedInt32Array()
	var sy: int = _n.x
	var sz: int = _n.x * _n.y
	var corner: Array[Vector3i] = []
	for k: int in 8:
		corner.append(Vector3i(k & 1, (k >> 1) & 1, k >> 2))
	for z: int in _n.z - 1:
		for y: int in _n.y - 1:
			for x: int in _n.x - 1:
				var j: int = _i(x, y, z)
				var v: Array[float] = [_d[j], _d[j + 1], _d[j + sy], _d[j + sy + 1], _d[j + sz], _d[j + sz + 1], _d[j + sz + sy], _d[j + sz + sy + 1]]
				var ins: int = 0
				for k: int in 8:
					ins += int(v[k] > _iso)
				if ins == 0 or ins == 8:
					continue
				var sum := Vector3.ZERO
				var cuts: int = 0
				for a: int in 8:
					for bit: int in [1, 2, 4]:
						var b: int = a | bit
						if b != a and (v[a] > _iso) != (v[b] > _iso):
							sum += Vector3(corner[a]).lerp(Vector3(corner[b]), (_iso - v[a]) / (v[b] - v[a]))
							cuts += 1
				ids[j] = verts.size()
				verts.append(_o + (Vector3(x, y, z) + sum / cuts) * VOX)
	for j: int in ids:
		var x: int = j % _n.x
		var y: int = (j / _n.x) % _n.y
		var z: int = j / sz
		if x == 0 or y == 0 or z == 0 or _o.y + (y + 1) * VOX < floor_y:
			continue
		for e: Array in [[1, sy, sz], [sy, sz, 1], [sz, 1, sy]]:
			var one: bool = _d[j] > _iso
			if one == (_d[j + int(e[0])] > _iso):
				continue
			var q: Array = [j, j - int(e[1]), j - int(e[1]) - int(e[2]), j - int(e[2])]
			if not (ids.has(q[1]) and ids.has(q[2]) and ids.has(q[3])):
				continue
			for k: int in ([0, 2, 1, 0, 3, 2] if one else [0, 1, 2, 0, 2, 3]):
				idx.append(ids[q[k]])
	return [verts, idx]


## Bits that hang in the air (a thin stalk was lost under them) go.
func _drop_crumbs() -> void:
	var seen := PackedByteArray()
	seen.resize(_d.size())
	for j0: int in _d.size():
		if seen[j0] == 1 or _d[j0] <= _iso:
			continue
		var lump: PackedInt32Array = [j0]
		seen[j0] = 1
		var at: int = 0
		while at < lump.size():
			var j: int = lump[at]
			at += 1
			for step: int in [1, _n.x, _n.x * _n.y]:
				for w: int in [j - step, j + step]:
					if w >= 0 and w < _d.size() and seen[w] == 0 and _d[w] > _iso:
						seen[w] = 1
						lump.append(w)
		if lump.size() < 300:
			for j: int in lump:
				_d[j] = 0.0


func _tris(parts: Array, xf: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Array in parts:
		var mesh: Mesh = p[0]
		var t: Transform3D = xf * (p[1] as Transform3D)
		for s: int in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if arr[Mesh.ARRAY_INDEX] == null:
				out.append_array(t * v)
			else:
				for i: int in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
					out.append(t * v[i])
	return out


# --- A snow robot ------------------------------------------------------------------------------------

func _snow(s: Dictionary) -> void:
	var src: Node3D = _model(s["src"])
	await get_tree().process_frame
	var xf: Transform3D = s.get("xf", Transform3D.IDENTITY)
	var tris: PackedVector3Array = _tris(_parts(src), xf)
	src.free()
	var lo: float = INF
	for p: Vector3 in tris:
		lo = minf(lo, p.y)
	if s["src"] != "juno" and s["id"] != "lean":  # it stands on the ground, whichever way up
		var up := Vector3(0, -lo - 0.02, 0)
		xf = Transform3D(Basis.IDENTITY, up) * xf
		for i: int in tris.size():
			tris[i] += up
	var extra: Array = (s.get("snow", []) as Array).duplicate()
	var b := AABB(tris[0], Vector3.ZERO)
	for p: Vector3 in tris:
		b = b.expand(p)
	var c: Vector3 = b.get_center()
	# A robot of snow stands in a heap, not on wheels.
	if s["src"] != "juno":
		extra.append(["ball", Vector3(c.x, 0.0, c.z), Vector3(b.size.x * 0.52, 0.17, b.size.z * 0.5)])
	elif s["id"] == "juno":
		extra.append(["ball", Vector3(0, 0, 0), Vector3(0.36, 0.2, 0.36)])
	else:
		extra.append(["ball", Vector3(0, 0, 0), Vector3(0.72, 0.2, 0.72)])
	_fill(tris, extra, float(s.get("cut", INF)))
	var f := PackedFloat32Array()
	f.resize(_solid.size())
	for j: int in _solid.size():
		f[j] = float(_solid[j])
	_iso = 0.36
	_d = _blur(f, 2)
	var wide: PackedFloat32Array = _blur(_d, 9)
	var lump := FastNoiseLite.new()
	lump.seed = hash(s["id"])
	lump.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	lump.frequency = 4.2
	lump.fractal_octaves = 2
	for z: int in _n.z:
		for y: int in _n.y:
			for x: int in _n.x:
				var j: int = _i(x, y, z)
				if _d[j] > 0.02:
					_d[j] += lump.get_noise_3dv(_o + Vector3(x, y, z) * VOX) * 0.3
	_drop_crumbs()
	var skin: Array = _skin(-0.09)
	var verts: PackedVector3Array = skin[0]
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for p: Vector3 in verts:
		var n: Vector3 = _slope(p)
		norms.append(n)
		var shade: float = clampf(1.2 - 1.12 * _at(p + n * 0.05, wide), 0.4, 1.0)
		cols.append(Color(shade * shade, lerpf(shade * shade, shade, 0.5), shade))  # the hollows are blue
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = skin[1]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var points: Dictionary = _points(s, xf, b)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ProcMesh.merged_arrays(points["scrap"]))
	points.erase("scrap")
	mesh.set_meta("points", points)
	var err: int = ResourceSaver.save(mesh, OUT + "snow_%s.res" % s["id"], ResourceSaver.FLAG_COMPRESS)
	print("[bake] %s: %d corners, %d triangles, box %s, %s" % [s["id"], verts.size(), (skin[1] as PackedInt32Array).size() / 3, mesh.get_aabb(), error_string(err)])


## Sticks the scrap in, and notes where Lumi's own additions go: hat (Transform3D), neck ([middle, radii]),
## button (Transform3D), front (how far the snow reaches to the front) and wide (its radius).
func _points(s: Dictionary, xf: Transform3D, b: AABB) -> Dictionary:
	var scrap: Array = []
	var back: bool = s.get("back", false)
	var look: Vector3 = xf.basis.orthonormalized() * (Vector3.BACK if back else Vector3.FORWARD)
	var kinds: Array = s["eye"]
	var e: Vector2 = s["eyes"]
	var spots: Array[Vector3] = []
	for k: int in 2:
		spots.append(xf * Vector3(e.x if k == 0 else -e.x, e.y, 0.0))
	if s["src"] == "frost_plow":  # its head sits high and far back: the eyes go on the head
		spots = [xf * Vector3(0.1, 0.0, 0.0), xf * Vector3(-0.1, 0.0, 0.0)]
		for k: int in 2:
			spots[k].y = (xf * Vector3(0, _head_y("frost_plow"), 0)).y
	if kinds.size() == 3:
		spots.insert(1, xf * Vector3(0.0, e.y + 0.05, 0.0))
	for m: Vector3 in s.get("more_eyes", []):
		spots.append(m)
	var face := Vector3.ZERO
	for k: int in spots.size():
		var from: Vector3 = spots[k] - look * 1.6 * -1.0
		if k == 1 and s.has("drop"):
			from.y -= float(s["drop"])  # one eye has slid down
		var hit: Variant = _meet(from, -look)
		if hit == null:
			push_warning("[bake] %s: no skin for eye %d" % [s["id"], k])
			continue
		var out: Vector3 = (_slope(hit) + look * 1.2).normalized()
		var size: float = (0.075 if s["id"] == "big" else 0.034 if s["id"] == "tiny" else 0.046) * (1.0 if k % 2 == 0 else 1.12)
		Bits.disc(scrap, kinds[k % kinds.size()], Bits.frame((hit as Vector3) + out * size * 0.15, out, k * 0.7), size)
		face += (hit as Vector3) / spots.size()
	var c: Vector3 = b.get_center()
	for a: Array in s["arms"]:
		var side := Vector3(float(a[1]), 0, 0)
		var hit: Variant = _meet(Vector3(c.x, float(a[2]), c.z - 0.05) + side * 1.6, -side)
		if hit == null:
			push_warning("[bake] %s: no skin for an arm" % s["id"])
			continue
		var way: Vector3 = side.rotated(Vector3.BACK, float(a[3]) * float(a[1])) + Vector3(0, 0, -0.25)
		Bits.arm(scrap, a[0], Bits.frame(hit, way, 0.6), float(a[4]))
	if s.get("pole", false):  # Juno flies; snow does not
		Bits.rod(scrap, Vector3(0, 0.02, 0), Vector3(0.015, 0.62, 0), 0.022, Bits.WOOD)
	if s.get("crutch", false):
		var hold: Variant = _meet(Vector3(-1.6, 0.62, 0), Vector3.RIGHT)
		if hold != null:
			var h: Vector3 = hold
			Bits.rod(scrap, Vector3(h.x - 0.34, -0.05, 0.02), h + Vector3(0.03, 0.02, 0), 0.024, Bits.COPPER)
			Bits.rod(scrap, h + Vector3(-0.02, 0.0, -0.09), h + Vector3(-0.02, 0.0, 0.09), 0.026, Bits.COPPER)
	if s.get("strap", false):  # a bale of snow, properly strapped
		for z: float in [-1.1, -0.9]:
			for w: Array in [[Vector3(-0.29, 0.57, z), Vector3(0.29, 0.57, z)], [Vector3(-0.29, 0.0, z), Vector3(-0.29, 0.58, z)], [Vector3(0.29, 0.0, z), Vector3(0.29, 0.58, z)]]:
				Bits.rod(scrap, w[0], w[1], 0.016, Bits.RUST)
	if s.get("shovel", false):  # whoever made it was called to work
		var top: Variant = _meet(Vector3(-0.1, 2.0, 0.12), Vector3.DOWN)
		var at: Vector3 = top if top != null else Vector3(0, 0.5, 0)
		var sh: Transform3D = Bits.frame(at, Vector3(0.22, 1.0, 0.1))
		Bits.rod(scrap, Vector3(0, -0.05, 0), Vector3(0, 0.62, 0), 0.016, Bits.WOOD, sh)
		Bits.rod(scrap, Vector3(-0.07, 0.62, 0), Vector3(0.07, 0.62, 0), 0.018, Bits.WOOD, sh)
		scrap.append(ProcMesh.part(RobotVisual._rbox(Vector3(0.2, 0.2, 0.02), 0.008, 1), sh.translated_local(Vector3(0, -0.03, 0)), Bits.IRON))
	var points: Dictionary = {}
	# The highest snow near the face is where a hat goes.
	var best := Vector3(0, -INF, 0)
	for k: int in 25:
		var p := Vector3(face.x + (k % 5 - 2) * 0.05, 3.2, face.z + (0.22 + (k / 5 - 2) * 0.05) * -look.z)
		var hit: Variant = _meet(p, Vector3.DOWN)
		if hit != null and (hit as Vector3).y > best.y:
			best = hit
	if best.y == -INF:
		best = Vector3(face.x, b.end.y, face.z)
	var lift: float = -0.025
	if s.has("hat"):
		Bits.hat(scrap, s["hat"], Transform3D(Basis.from_euler(Vector3(0.06, 0.7, -0.12)), best + Vector3(0, -0.03, 0)))
		lift = 0.04
	points["hat"] = Transform3D(Basis.from_euler(Vector3(0.05, 0.4, 0.1)), best + Vector3(0, lift, 0))
	if s.has("neck"):
		# The thinnest place near where a neck should be, and its own middle.
		var least: float = INF
		var mid := Vector3.ZERO
		var radii: Array = []
		for step: int in 13:
			var c0 := Vector3(0, float(s["neck"]) + (step - 6) * 0.04, face.z + 0.2 * -look.z)
			var ring: Array = []
			for turn: int in 3:
				ring = _ring(c0)
				var off := Vector3.ZERO
				for k: int in 24:
					off += Vector3(cos(TAU * k / 24.0), 0, sin(TAU * k / 24.0)) * float(ring[k]) / 24.0
				c0 += off
			ring = _ring(c0)
			var sum: float = 0.0
			for r: float in ring:
				sum += r + maxf(r - 0.3, 0.0) * 4.0
			if sum < least:
				least = sum
				mid = c0
				radii = ring
		points["neck"] = [mid, radii]
	var low: Variant = _meet(Vector3(face.x, lerpf(0.12, face.y, 0.55), 0) + look * 1.8, -look)
	if low != null:
		var out: Vector3 = (_slope(low) + look).normalized()
		points["button"] = Bits.frame(low, out)
	points["wide"] = clampf(maxf(b.size.x, b.size.z) * 0.5, 0.4, 0.75)
	points["tall"] = best.y
	points["face"] = face
	points["scrap"] = scrap
	return points


func _ring(mid: Vector3) -> Array:
	var out: Array = []
	for k: int in 24:
		var way := Vector3(cos(TAU * k / 24.0), 0, sin(TAU * k / 24.0))
		var r: float = 0.05
		while r < 0.5 and _at(mid + way * r, _d) > _iso:
			r += 0.008
		out.append(r)
	return out


func _head_y(kind: String) -> float:
	var v := RobotVisual.new()
	add_child(v)
	v.build(kind, "restored", "")
	var y: float = v.to_local(v._eye.global_position).y
	v.free()
	return y


# --- An ice shell -------------------------------------------------------------------------------------

## The robot's own shape, a finger thicker, broken into pieces the shader can move: each corner carries its
## piece's middle (UV, UV2.x) and a number of its own (UV2.y).
func _shell(type_id: String, look: String) -> void:
	var src: RobotVisual = _model(type_id, look) as RobotVisual
	await get_tree().process_frame
	if src._arm != null:
		src._arm.rotation.x = ARM_UP
	await get_tree().process_frame
	var tris: PackedVector3Array = _tris(_parts(src), Transform3D.IDENTITY)
	src.free()
	_fill(tris, [], INF)
	var f := PackedFloat32Array()
	f.resize(_solid.size())
	for j: int in _solid.size():
		f[j] = float(_solid[j])
	_d = _blur(f, 3)
	_iso = 0.12
	var skin: Array = _skin(0.0)
	var verts: PackedVector3Array = skin[0]
	var idx: PackedInt32Array = skin[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(type_id)
	var seeds: Array[Vector3] = []
	for turn: int in 400:
		var p: Vector3 = verts[rng.randi() % verts.size()]
		var far: bool = true
		for q: Vector3 in seeds:
			far = far and q.distance_to(p) > 0.36
		if far:
			seeds.append(p)
	var mids: Array[Vector3] = []
	var counts: Array[int] = []
	mids.resize(seeds.size())
	counts.resize(seeds.size())
	mids.fill(Vector3.ZERO)
	counts.fill(0)
	var of: PackedInt32Array = []
	for i: int in range(0, idx.size(), 3):
		var m: Vector3 = (verts[idx[i]] + verts[idx[i + 1]] + verts[idx[i + 2]]) / 3.0
		var best: int = 0
		for k: int in seeds.size():
			if seeds[k].distance_squared_to(m) < seeds[best].distance_squared_to(m):
				best = k
		of.append(best)
		mids[best] += m
		counts[best] += 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in of.size():
		var k: int = of[i]
		var m: Vector3 = mids[k] / maxi(1, counts[k])
		for c: int in 3:
			var p: Vector3 = verts[idx[i * 3 + c]]
			st.set_normal(_slope(p))
			st.set_uv(Vector2(m.x, m.y))
			st.set_uv2(Vector2(m.z, float(k) / seeds.size()))
			st.add_vertex(p)
	# Icicles under whatever sticks out, longest under the arm.
	var hung: Array[Vector3] = []
	for turn: int in 6000:
		var i: int = rng.randi() % verts.size()
		var p: Vector3 = verts[i]
		if hung.size() >= 22 or p.y < 0.34 or _slope(p).y > -0.55:
			continue
		if _at(p - Vector3(0, 0.12, 0), _d) > _iso or hung.any(func(q: Vector3) -> bool: return q.distance_to(p) < 0.085):
			continue
		hung.append(p)
		var best: int = 0
		for k: int in seeds.size():
			if seeds[k].distance_squared_to(p) < seeds[best].distance_squared_to(p):
				best = k
		var m: Vector3 = mids[best] / maxi(1, counts[best])
		var r: float = rng.randf_range(0.014, 0.024)
		var tip: Vector3 = p - Vector3(0, minf(rng.randf_range(0.07, 0.13) + maxf(-p.z - 0.4, 0.0) * 0.2, p.y - 0.12), 0)
		for k: int in 6:
			var a := Vector3(cos(TAU * k / 6.0), 0, sin(TAU * k / 6.0))
			var c := Vector3(cos(TAU * (k + 1) / 6.0), 0, sin(TAU * (k + 1) / 6.0))
			for v: Array in [[p + a * r + Vector3(0, 0.02, 0), a], [tip, (a + c).normalized()], [p + c * r + Vector3(0, 0.02, 0), c]]:
				st.set_normal(v[1])
				st.set_uv(Vector2(m.x, m.y))
				st.set_uv2(Vector2(m.z, float(best) / seeds.size()))
				st.add_vertex(v[0])
	st.index()
	var mesh: ArrayMesh = st.commit()
	var err: int = ResourceSaver.save(mesh, OUT + "shell_%s_%s.res" % [type_id, look], ResourceSaver.FLAG_COMPRESS)
	print("[bake] shell %s %s: %d pieces, %d triangles, %s, %s" % [type_id, look, seeds.size(), of.size(), mesh.get_aabb(), error_string(err)])
