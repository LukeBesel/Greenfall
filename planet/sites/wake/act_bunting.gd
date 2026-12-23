extends WakeAct
## Lines of patched things run out from the landmark's top to roofs and posts round it, and hang
## there from then on. Each end finds its own place (wake_spots.gd): never through a building, over
## the pad or lower than a head. What hangs moves in the wind in the shader; nothing runs here after.
## Opts: "wear"    "patched" flags, rags, sacks, a shirt and the one pair of long johns
##                 "laundry", "signal" flags, or ribbons of "tin"
##       "colours" [html, ...]   "lines" 3   "count" things on a line (0: as many as fit)
##       "slack" 0.035 of the rope's length   "wind" 1.0   "run_s" seconds a line takes to run out

const STAYS: bool = true
const Spots = preload("res://planet/sites/wake/wake_spots.gd")
const SHADER: Shader = preload("res://planet/sites/wake/hung_line.gdshader")
const COLOURS: Dictionary = {
	"patched": ["#b8553a", "#d3a04c", "#4d8486", "#e2d8c0", "#5f7ba0", "#90a06a", "#87586c"],
	"laundry": ["#d9d2c2", "#7c93a8", "#b9785e", "#cfc3a4", "#8c9a86", "#5f7288"],
	"signal": ["#b23a2c", "#e0d9c6", "#2f5687", "#d3a233", "#2b2e33"],
	"tin": ["#aeb2b2", "#a3a7a4", "#b8b7ae"],
}
const LABELS: Array[String] = ["#a8472f", "#3f6f71", "#c69040", "#4f6886", "#7f8c5e"]
const ROPE_R: float = 0.024
const GAP_S: float = 0.35        # between one line's start and the next
const SETTLE_S: float = 2.6
const HOOK_M: float = 0.75       # the hook post on a roof
const POLE_M: float = 4.5
const LEAST_APART: float = 48.0  # degrees between two lines

const CLOTH: float = 0.0
const ROPE: float = 1.0
const WOOD: float = 2.0
const TIN: float = 3.0

var _spots: Spots
var _lines: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _still: bool = false
var _hung: bool = false
var _redo: bool = false          # the base was built anew while they were being hung
var _run0: float = -1.0
var _johns: bool = false         # the one pair is up

# The mesh being sewn.
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _i := PackedInt32Array()
var _c0 := PackedFloat32Array()
var _c1 := PackedFloat32Array()
var _c2 := PackedFloat32Array()
var _c3 := PackedFloat32Array()


func begin() -> void:
	_watch()
	_hang_all()


func rest() -> void:
	_still = true
	_watch()
	_hang_all()


## A base that grows is built anew: its lines look for their places again.
func _watch() -> void:
	var p: SitePrefab = purpose.sm.prefab(site)
	if p and not p.rebuilt.is_connected(_again):
		p.rebuilt.connect(_again)


func _again() -> void:
	if not _hung:
		_redo = true
		return
	var where: Dictionary = purpose.landmark(site)
	if where.is_empty():
		return
	for k: Node in get_children():
		k.queue_free()
	_lines.clear()
	foot = where["pos"]
	top = where["top"]
	up = where["up"]
	_still = true
	_johns = false
	_hang_all()


func _wear() -> String:
	var w: String = str(opt("wear", "patched"))
	return w if COLOURS.has(w) else "patched"


func _hang_all() -> void:
	_hung = false
	_rng.seed = 4177 + site * 131
	_spots = Spots.new()
	_spots.name = "Spots"
	add_child(_spots)
	await get_tree().physics_frame  # bodies made this frame are not in the space yet
	await get_tree().physics_frame
	await _spots.scan(self)
	global_transform = _spots.frame
	var ends: Array[Dictionary] = await _choose()
	if DevHooks.has("wake-show"):
		print("[bunting] %s: %d ledges, %d anchors, %d lines: %s" % [_wear(), _spots.ledges.size(), _spots.anchors.size(), ends.size(), str(ends)])
	for e: Dictionary in ends:
		await _spots._breath()
		_lash(e["from"], (e["end"] as Vector3) - (e["from"] as Vector3), e["stub"])
		var line: Dictionary = await _sew(e["from"], e)
		_lines.append(line)
		_pose(line, 1.0 if _still else 0.0, 0.0)
	if DevHooks.has("wake-show"):
		print("[bunting] ready after %.2f s, longest slice %.1f ms" % [t, _spots.longest_ms])
	_spots.queue_free()
	_spots = null
	_run0 = t
	_hung = true
	if _redo:
		_redo = false
		_again()


# --- Where the lines go ---------------------------------------------------------------------------

func _choose() -> Array[Dictionary]:
	var want: int = clampi(int(opt("lines", 3)), 1, 5)
	var out: Array[Dictionary] = []
	await _take(out, _spots.anchors, want)
	if out.size() < mini(2, want) and bool(opt("poles", true)):  # too little stands round it: poles of its own
		var bare: Array[Dictionary] = []
		for q: Vector3 in await _spots.open_ground(14.5):
			bare.append({"at": q, "kind": "pole"})
		await _take(out, bare, mini(2, want))
	if out.is_empty() and bool(opt("poles", true)):  # a raft or a narrow deck: closer in
		var near: Array[Dictionary] = []
		for q: Vector3 in await _spots.open_ground(9.0, 3.0, 2.8):
			near.append({"at": q, "kind": "pole"})
		await _take(out, near, mini(2, want))
	if out.is_empty():  # nothing at all round it: from one part of the landmark to another
		var own: Array[Dictionary] = []
		for q: Vector3 in _spots.ledges:
			if own.size() < 40 and own.all(func(o: Dictionary) -> bool: return q.distance_to(o["at"]) > 2.0):
				own.append({"at": q, "kind": "own"})
		await _take(out, own, 1)
	return out


## Adds the best of `from` that a rope can reach, up to `want` lines in all.
func _take(out: Array[Dictionary], from: Array[Dictionary], want: int) -> void:
	var all: Array[Dictionary] = []
	for a: Dictionary in from:
		var at: Vector3 = a["at"]
		var d: float = Vector2(at.x, at.z).length()
		var side: float = absf(rad_to_deg(Vector3.FORWARD.angle_to(Vector3(at.x, 0, at.z))))
		# Seen from the pad's side a line running sideways reads best; one 12 to 19 m out hangs best.
		var s: float = absf(d - clampf(d, 12.0, 19.0)) * 0.12 + absf(side - clampf(side, 40.0, 115.0)) * 0.02 - (0.4 if a["kind"] == "post" else 0.0)
		all.append({"at": at, "kind": a["kind"], "score": s})
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) < float(b["score"]))
	for apart: float in [105.0, LEAST_APART, 25.0]:  # to both sides, if it can
		var tried: int = 0
		for e: Dictionary in all:
			if out.size() >= want or tried > 40:
				break
			if not out.all(func(h: Dictionary) -> bool: return _between(h["at"], e["at"]) >= apart):
				continue
			tried += 1
			if await _fits(e):
				out.append(e)


static func _between(a: Vector3, b: Vector3) -> float:
	return absf(rad_to_deg(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))))


## Sets the rope's two ends and its length when it hangs free there.
func _fits(e: Dictionary) -> bool:
	var end: Vector3 = (e["at"] as Vector3) + Vector3(0, {"roof": HOOK_M, "pole": POLE_M}.get(e["kind"], 0.06), 0)
	# Over a rail in the way from a longer stub, past a wide roof with the first metres bare.
	for how: Vector2 in [Vector2(0.1, 1.2), Vector2(0.1, 3.4), Vector2(0.9, 1.2), Vector2(0.9, 3.4)]:
		for q: Vector3 in _spots.starts(end):
			var from: Vector3 = q + Vector3(0, how.x, 0)
			var own: bool = e["kind"] == "own"
			if from.y < end.y + (0.0 if own else 1.0) or from.distance_to(end) < (5.0 if own else 7.0) + how.y:
				continue
			for k: float in [1.0, 0.4]:
				var l: float = from.distance_to(end) * (1.0 + float(opt("slack", 0.035)) * k)
				if _spots.rope_free(from, end, l, 0.95, how.y):
					e["from"] = from
					e["stub"] = how.x
					e["bare"] = how.y
					e["end"] = end
					e["l"] = l
					return true
				await _spots._breath()
	return false


# --- Running out ----------------------------------------------------------------------------------

func _run_s() -> float:
	return maxf(0.5, float(opt("run_s", 2.4)))


func step(_dt: float) -> void:
	if not _hung or _still:
		return
	for k: int in _lines.size():
		var ln: Dictionary = _lines[k]
		var s: float = t - _run0 - k * GAP_S
		if s < 0.0 or bool(ln.get("done", false)):
			continue
		if not ln.has("off"):
			ln["off"] = true
			if not sound("wake_bunting_run", to_global(ln["from"]), 1.0 + 0.06 * k):
				sound("whoosh", to_global(ln["from"]), 0.8 + 0.07 * k, -12.0)
		var x: float = clampf(s / _run_s(), 0.0, 1.0)
		var stir: float = 1.0 - smoothstep(0.0, SETTLE_S, s - _run_s())
		_pose(ln, x * x * (3.0 - 2.0 * x), stir * smoothstep(0.0, 0.4, s))
		if x >= 1.0 and not ln.has("tied"):
			ln["tied"] = true
			if not sound("wake_bunting_tie", to_global(ln["end"]), 1.0 + 0.05 * k):
				sound("click", to_global(ln["end"]), 0.7, -8.0)
		if stir <= 0.0:
			ln["done"] = true


func done() -> bool:
	return _hung and (_lines.is_empty() or t - _run0 >= (_lines.size() - 1) * GAP_S + _run_s() + SETTLE_S)


## k: the share of the rope that is out. Its end swings over in an arc above where the rope will hang.
func _pose(ln: Dictionary, k: float, stir: float) -> void:
	var mat: ShaderMaterial = ln["mat"]
	var full: float = ln["l"]
	var last: Vector2 = ln["span"]
	var paid: float = maxf(full * k, 0.06)
	var p: Vector2 = last
	if k < 1.0:
		p = Spots.along(ln["curve"], paid) + Vector2(0, sin(PI * k) * minf(1.6, full * 0.09))
		if p.length() > paid * 0.997:
			p *= paid * 0.997 / p.length()
	var c: Vector2 = Spots.hang(p.x, p.y, paid)
	mat.set_shader_parameter("paid", paid)
	mat.set_shader_parameter("scale_a", c.x)
	mat.set_shader_parameter("low_x", c.y)
	mat.set_shader_parameter("dx", maxf(p.x, 0.05))
	mat.set_shader_parameter("end_y", p.y)
	mat.set_shader_parameter("stir", stir)
	var hook: Node3D = ln["hook"]
	if hook:  # it stands up before the rope gets there
		var h: float = smoothstep(0.1, 0.7, k) if bool(ln["tall"]) else smoothstep(0.55, 0.85, k)
		hook.visible = h > 0.0
		hook.rotation.x = (1.0 - h) * -1.45


# --- Rope, hooks, lashing -------------------------------------------------------------------------

## Rope turns round a stub on the ledge a line starts from.
func _lash(from: Vector3, to: Vector3, stub: float) -> void:
	var out: Vector3 = Vector3(to.x, 0, to.z).normalized() * 0.1
	var b := KitMesh.Builder.new(7 + site)
	b.box("dark_steel", Vector3(0.2, 0.03, 0.2), KitMesh.xf(from + Vector3(0, 0.015 - stub, 0)), 0.007)
	b.rod("rusty", from - Vector3(0, stub, 0), from + Vector3(0, 0.09, 0), 0.042, 8)
	for k: int in 3:
		var pts := PackedVector3Array()
		for i: int in 11:
			var a: float = TAU * i / 10.0
			pts.append(from + Vector3(cos(a) * 0.06, -0.045 + 0.04 * k, sin(a) * 0.06))
		b.tube("paint:#b59f78", pts, 0.021, 5)
	b.tube("paint:#b59f78", PackedVector3Array([from + out * 0.6, from + out * 1.4 + Vector3(0, -0.1, 0), from + out * 1.2 + Vector3(0, -0.36, 0)]), 0.018, 5)
	_show(b, "Lashing", self)


## A pipe with a foot plate and an eye, bolted to a roof's edge; a post only gets the knot.
func _hook(e: Dictionary, back: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Hook"
	add_child(n)
	var at: Vector3 = e["at"]
	n.transform = Transform3D(Basis.looking_at(back, Vector3.UP), at)
	var h: float = (e["end"] as Vector3).y - at.y
	var b := KitMesh.Builder.new(11 + site)
	if h > 2.0:  # an old spar in a tub of stones, with two struts
		var tub := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.36, 0.0, 1), Vector3(0.43, 0.42, 1), Vector3(0.39, 0.42, 1), Vector3(0.36, 0.33, 0), Vector3(0, 0.33, 0)])
		b.add("wood:#7f664c", KitMesh.lathe(tub, 14))
		for y: float in [0.1, 0.33]:
			b.cyl("rusty", 0.372 + y * 0.165, 0.045, KitMesh.xf(Vector3(0, y, 0)), 0.008, 14)
		for i: int in 11:
			var a: float = TAU * i / 11.0 * 1.6
			var r: float = 0.12 + 0.018 * i
			b.add("concrete", KitMesh.pebble(i % 3), Transform3D(Basis(Vector3.UP, a * 2.0).scaled(Vector3.ONE * (0.08 + 0.015 * (i % 3))), Vector3(cos(a) * r, 0.33, sin(a) * r)))
		b.rod("wood:#8a6f52", Vector3(0, 0.05, 0), Vector3(0, h * 0.55, 0), 0.075, 9)
		b.rod("wood:#94795b", Vector3(0, h * 0.5, 0), Vector3(0, h + 0.12, 0), 0.058, 9)
		for y: float in [h * 0.5 + 0.05, h * 0.55 - 0.05]:
			b.cyl("rusty", 0.084, 0.05, KitMesh.xf(Vector3(0, y, 0)), 0.008, 10)
		for x: float in [-1.0, 1.0]:
			b.rod("wood:#7f664c", Vector3(0.62 * x, 0.04, 0.42), Vector3(0.03 * x, 1.35, 0.03), 0.038, 7)
			b.box("wood:#7f664c", Vector3(0.26, 0.05, 0.16), KitMesh.xf(Vector3(0.62 * x, 0.03, 0.42)), 0.012)
	elif h > 0.3:
		b.box("dark_steel", Vector3(0.26, 0.035, 0.26), KitMesh.xf(Vector3(0, 0.0175, 0)), 0.008)
		for x: float in [-0.09, 0.09]:
			for z: float in [-0.09, 0.09]:
				b.add("steel", KitMesh.bolt(0.018, 0.022), KitMesh.xf(Vector3(x, 0.035, z)))
		b.rod("rusty", Vector3(0, 0.03, 0), Vector3(0, h + 0.07, 0), 0.034, 8)
		b.rod("rusty", Vector3(0, 0.05, 0.24), Vector3(0, h * 0.62, 0.02), 0.02, 6)
		b.box("dark_steel", Vector3(0.09, 0.03, 0.12), KitMesh.xf(Vector3(0, 0.03, 0.24)), 0.008)
	for k: int in 3:
		var pts := PackedVector3Array()
		for i: int in 11:
			var a: float = TAU * i / 10.0
			pts.append(Vector3(cos(a) * 0.055, h - 0.05 + 0.04 * k, sin(a) * 0.055))
		b.tube("paint:#b59f78", pts, 0.02, 5)
	b.tube("paint:#b59f78", PackedVector3Array([Vector3(0.05, h, 0.02), Vector3(0.1, h - 0.1, 0.05), Vector3(0.085, h - 0.3, 0.06)]), 0.017, 5)
	_show(b, "Iron", n)
	return n


func _show(b: KitMesh.Builder, name_: String, under: Node3D) -> void:
	var mi: MeshInstance3D = KitMesh.instance(b, "repaired")
	mi.name = name_
	mi.visibility_range_end = 90.0
	under.add_child(mi)


# --- Sewing ---------------------------------------------------------------------------------------

## One line: its mesh (rope, pegs and everything on it), material and curve.
func _sew(from: Vector3, e: Dictionary) -> Dictionary:
	var end: Vector3 = e["end"]
	var l: float = e["l"]
	var flat := Vector3(end.x - from.x, 0, end.z - from.z)
	var span := Vector2(flat.length(), end.y - from.y)
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_uv = PackedVector2Array()
	_i = PackedInt32Array()
	_c0 = PackedFloat32Array()
	_c1 = PackedFloat32Array()
	_c2 = PackedFloat32Array()
	_c3 = PackedFloat32Array()
	_twist(l)
	await _spots._breath()
	var bare: float = e["bare"]
	var kinds: Array[String] = _things(l - bare - 1.4)
	var room: float = l - bare - 1.4   # none within reach of either knot
	var wide: float = 0.0
	for k: String in kinds:
		wide += _width(k)
	var gap: float = maxf(0.08, (room - wide) / maxf(1.0, kinds.size()))
	var d: float = 1.4 + gap * 0.5   # measured from the far end
	for k: String in kinds:
		var w: float = _width(k)
		_thing(k, d + w * 0.5, w)
		d += w + gap
		await _spots._breath()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_INDEX] = _i
	arr[Mesh.ARRAY_CUSTOM0] = _c0
	arr[Mesh.ARRAY_CUSTOM1] = _c1
	arr[Mesh.ARRAY_CUSTOM2] = _c2
	arr[Mesh.ARRAY_CUSTOM3] = _c3
	var mesh := ArrayMesh.new()
	var f: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
		(f << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (f << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (f << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (f << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT))
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("wind", float(opt("wind", 1.0)))
	mat.set_shader_parameter("phase", _rng.randf() * TAU)
	var mi := MeshInstance3D.new()
	mi.name = "Line"
	mi.mesh = mesh
	mi.material_override = mat
	var x: Vector3 = flat.normalized()
	mi.transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), from)
	mi.custom_aabb = AABB(Vector3(-0.5, minf(span.y, 0.0) - 4.0, -2.5), Vector3(span.x + 1.0, absf(span.y) + 6.5, 5.0))
	mi.visibility_range_end = 160.0
	add_child(mi)
	return {"mat": mat, "l": l, "span": span, "curve": Spots.hang(span.x, span.y, l), "from": from, "end": end, "hook": _hook(e, -x), "tall": e["kind"] == "pole"}


## A corner of the mesh.
func _put(at: Vector3, nrm: Vector3, uv: Vector2, col: Color, c0: Color, c1: Color, c2: Color, c3: Color) -> void:
	_v.append(at)
	_n.append(nrm)
	_uv.append(uv)
	_c.append(col)
	for k: int in 4:
		_c0.append(c0[k])
		_c1.append(c1[k])
		_c2.append(c2[k])
		_c3.append(c3[k])


const NONE := Color(0, 0, 0, 0)


func _twist(l: float) -> void:
	var col := Color("#b59f78")
	var n: int = ceili(l / 0.3)
	for i: int in n + 1:
		for j: int in 6:
			var a: float = TAU * j / 5.0
			var o := Vector3(0, cos(a), sin(a))
			_put(o * ROPE_R, o, Vector2(l * i / n, j / 5.0), col, Color(l - l * i / n, 0, 0, ROPE), NONE, NONE, NONE)
	for i: int in n:
		for j: int in 5:
			var a: int = i * 6 + j
			_i.append_array(PackedInt32Array([a, a + 6, a + 1, a + 1, a + 6, a + 7]))


func _things(room: float) -> Array[String]:
	var out: Array[String] = []
	var most: int = int(opt("count", 0))
	var pool: Array = {
		"patched": ["pennant", "rag", "pennant", "sack", "swallow", "pennant", "shirt", "pennant", "rag", "swallow"],
		"laundry": ["shirt", "sheet", "socks", "shirt", "towel", "trousers", "socks", "towel"],
		"signal": ["signal"],
		"tin": ["ribbon"],
	}[_wear()]
	var k: int = _rng.randi() % pool.size()
	var used: float = 0.0
	var spare: float = {"tin": 0.24, "signal": 0.16}.get(_wear(), 0.2)
	while (most <= 0 or out.size() < most) and out.size() < 90:
		var kind: String = pool[k % pool.size()]
		var w: float = _width(kind) + spare
		if used + w > room:
			break
		used += w
		out.append(kind)
		k += 1
	if not _johns and _wear() in ["patched", "laundry"] and out.size() >= 4:
		_johns = true  # nearer the low end, where it can be read
		var i: int = int(out.size() * 0.38)
		out[i if out[i] != "shirt" else i + 1] = "johns"
	return out


func _width(kind: String) -> float:
	return {"pennant": 0.56, "swallow": 0.56, "rag": 0.6, "sack": 0.62, "shirt": 0.74, "johns": 0.6, "sheet": 1.25, "towel": 0.55,
		"trousers": 0.52, "socks": 0.42, "signal": 0.78, "ribbon": 0.1}.get(kind, 0.55)


func _dye() -> Color:
	var from: Array = opt("colours", COLOURS[_wear()])
	var c := Color(str(from[_rng.randi() % from.size()]))
	return c.darkened(_rng.randf_range(0.0, 0.12))


func _thing(kind: String, d: float, w: float) -> void:
	var c: Color = _dye()
	var two: Color = _dye()
	for k: int in 6:
		if absf(two.get_luminance() - c.get_luminance()) > 0.12 or two.h != c.h and k > 3:
			break
		two = _dye()
	var h: float = w * 0.5
	var seed_: float = _rng.randf() * TAU
	var c0 := Color(d, seed_, 0, CLOTH)
	var patch: Color = NONE
	var on: Color = _dye()
	on.a = float(_rng.randi() % 2)
	if _rng.randf() < 0.6:
		patch = Color(_rng.randf_range(0.36, 0.62), _rng.randf_range(0.3, 0.55), _rng.randf_range(0.13, 0.19), _rng.randf_range(0.11, 0.17))
	var pegs: Array[float] = [-h + 0.05, h - 0.05]
	match kind:
		"pennant":
			_cloth(c0, c, patch, Color(two, 0), on, [[-h, h, 0.0], [-0.035, 0.035, 0.82]], 5, 7, 0.0)
		"swallow":
			var cut: float = _rng.randf_range(0.18, 0.26)
			_cloth(c0, c, patch, Color(two, 7.0 if _rng.randf() < 0.5 else 0.0), on, [[-h, h, 0.0], [-h * 0.9, h * 0.9, 0.86]], 6, 7, 0.0, func(u: float) -> float: return -cut * (1.0 - absf(u * 2.0 - 1.0)))
		"rag":
			var a: float = _rng.randf() * 9.0
			_cloth(c0, c, patch, Color(two, [0.0, 6.0, 9.0][_rng.randi() % 3]), on, [[-h, h, 0.0], [-h * 0.94, h * 1.02, _rng.randf_range(0.58, 0.78)]], 8, 6, 0.0,
				func(u: float) -> float: return 0.05 * sin(u * 23.0 + a) + 0.045 * sin(u * 41.0 + a * 2.0))
		"sack":
			c0.g = seed_
			_cloth(c0, Color("#b1976a").darkened(_rng.randf_range(0.0, 0.14)), patch, Color(Color("#5a4636"), 8.0), on, [[-h, h, 0.0], [-h * 1.04, h * 1.04, 0.45], [-h * 0.98, h * 0.98, 0.84]], 6, 7, 0.05,
				func(u: float) -> float: return 0.018 * sin(u * 60.0))
		"sheet":
			_cloth(c0, c.lightened(0.15), patch, Color(two, [0.0, 6.0, 9.0][_rng.randi() % 3]), on, [[-h, h, 0.0], [-h, h, 1.0]], 12, 8, 0.0)
			pegs.append(0.0)
		"towel":
			_cloth(c0, c, NONE, Color(two, 6.0), on, [[-h, h, 0.0], [-h, h, 0.8]], 6, 7, 0.0)
		"signal":
			_cloth(c0, c, patch if _rng.randf() < 0.35 else NONE, Color(two, float(1 + _rng.randi() % 5) if _rng.randf() < 0.85 else 7.0), on, [[-h, h, 0.0], [-h, h, 0.66]], 7, 6, 0.0)
		"ribbon":
			c0.a = TIN
			var long: float = _rng.randf_range(0.45, 0.95)
			_cloth(c0, c, Color(float(_rng.randi() % 2), 0, 0, 0), Color(Color(LABELS[_rng.randi() % LABELS.size()]), 0), on, [[-0.045, 0.045, 0.0], [-0.05, 0.05, long * 0.8], [-0.012, 0.03, long]], 1, 12, 0.0)
			pegs = []
		"shirt":  # by its hem, so the sleeves hang
			var st := Color(two, 10.0 if _rng.randf() < 0.5 else 6.0)
			_cloth(c0, c, patch, st, on, [[-0.31, 0.31, 0.0], [-0.28, 0.28, 0.3], [-0.3, 0.3, 0.55], [-0.22, 0.22, 0.68], [-0.09, 0.09, 0.73]], 6, 9, 0.07)
			for s: float in [-1.0, 1.0]:
				_cloth(c0, c.darkened(0.05), NONE, Color(two, 6.0 if st.a == 6.0 else 0.0), on, [[0.2 * s - 0.02, 0.2 * s + 0.1 * s + 0.02, 0.52], [0.26 * s - 0.075, 0.26 * s + 0.075, 0.7], [0.29 * s - 0.06, 0.29 * s + 0.06, 0.98], [0.3 * s - 0.05, 0.3 * s + 0.05, 1.08]], 3, 7, 0.055)
			pegs = [-0.27, 0.27]
		"trousers":
			_cloth(c0, c, NONE, Color(two, 0), on, [[-0.24, 0.24, 0.0], [-0.26, 0.26, 0.3]], 6, 3, 0.06)
			for s: float in [-1.0, 1.0]:
				_cloth(c0, c, Color(0.5, 0.45, 0.24, 0.1) if s > 0.0 else NONE, Color(two, 0), on, [[0.13 * s - 0.13, 0.13 * s + 0.13, 0.29], [0.15 * s - 0.1, 0.15 * s + 0.1, 0.7], [0.16 * s - 0.095, 0.16 * s + 0.095, 1.05]], 3, 7, 0.06)
			pegs = [-0.2, 0.2]
		"johns":  # the one pair: waistband, buttons, baggy knees, ribbed cuffs
			var red := Color("#b4503f") if _wear() == "patched" else Color("#cfc0a0")
			var rib := Color("#e2d8c2")
			_cloth(c0, rib, NONE, Color(rib, 0), on, [[-0.25, 0.25, 0.0], [-0.25, 0.25, 0.07]], 6, 1, 0.062)
			_cloth(c0, red, Color(0.72, 0.62, 0.1, 0.22), Color(rib, 10.0), Color(Color("#4f6886"), 1.0), [[-0.25, 0.25, 0.07], [-0.29, 0.29, 0.3], [-0.29, 0.29, 0.4]], 6, 5, 0.085)
			for s: float in [-1.0, 1.0]:
				_cloth(c0, red, Color(0.5, 0.5, 0.3, 0.13) if s < 0.0 else NONE, Color(rib, 0), Color(Color("#c69040"), 1.0), [[0.145 * s - 0.145, 0.145 * s + 0.145, 0.39], [0.165 * s - 0.115, 0.165 * s + 0.115, 0.68], [0.18 * s - 0.12, 0.18 * s + 0.12, 0.86], [0.18 * s - 0.075, 0.18 * s + 0.075, 1.12]], 4, 9, 0.075)
				_cloth(c0, rib, NONE, Color(rib, 0), on, [[0.18 * s - 0.07, 0.18 * s + 0.07, 1.11], [0.18 * s - 0.075, 0.18 * s + 0.075, 1.22]], 3, 1, 0.055)
			pegs = [-0.2, 0.2]
		"socks":
			for s: float in [-1.0, 1.0]:
				var q := Color(d - 0.11 * s, seed_ + s, 0, CLOTH)
				_cloth(q, c, NONE, Color(two, 6.0), on, [[-0.06, 0.06, 0.0], [-0.055, 0.055, 0.28], [-0.06, 0.15, 0.36], [-0.04, 0.15, 0.44]], 3, 7, 0.04)
			pegs = [-0.11, 0.11]
	for x: float in pegs:
		_peg(c0, x)


## A piece of cloth hung from the rope: rows = [[left, right, metres down], ...], nx by ny faces.
## puff: how far its front and back stand apart (0: one layer). ragged(u): its lower edge.
func _cloth(c0: Color, col: Color, patch: Color, two: Color, on: Color, rows: Array, nx: int, ny: int, puff: float, ragged: Callable = Callable()) -> void:
	var y0: float = rows[0][2]
	var y1: float = rows[rows.size() - 1][2]
	for face: float in ([1.0, -1.0] if puff > 0.0 else [1.0]):
		var base: int = _v.size()
		for j: int in ny + 1:
			var f: float = float(j) / ny
			var y: float = lerpf(y0, y1, f)
			var r: int = 0
			while r < rows.size() - 2 and y > float(rows[r + 1][2]):
				r += 1
			var g: float = clampf(inverse_lerp(float(rows[r][2]), float(rows[r + 1][2]), y), 0.0, 1.0)
			var a: float = lerpf(rows[r][0], rows[r + 1][0], g)
			var b: float = lerpf(rows[r][1], rows[r + 1][1], g)
			if a > b:
				var swap: float = a
				a = b
				b = swap
			for i: int in nx + 1:
				var u: float = float(i) / nx
				var yy: float = y + (float(ragged.call(u)) * f * f if ragged.is_valid() else 0.0)
				var bulge: float = sin(PI * u)
				var slope: float = cos(PI * u) * 1.2 if puff > 0.0 else 0.0
				# Two layers lie together at the seams and under the pegs.
				var z: float = face * (puff * sqrt(bulge) * (0.35 + 0.65 * smoothstep(0.0, 0.25, y)) + (0.004 if puff > 0.0 else 0.0))
				_put(Vector3(lerpf(a, b, u), -yy, z), Vector3(-slope * (1.0 if b > a else -1.0) * 1.0, 0, face).normalized(), Vector2(u, f), col, c0, patch if face > 0.0 or c0.a == TIN else NONE, two, on)
		for j: int in ny:
			for i: int in nx:
				var q: int = base + j * (nx + 1) + i
				if face > 0.0:
					_i.append_array(PackedInt32Array([q, q + 1, q + nx + 1, q + 1, q + nx + 2, q + nx + 1]))
				else:
					_i.append_array(PackedInt32Array([q, q + nx + 1, q + 1, q + 1, q + nx + 1, q + nx + 2]))


## A split wooden peg over the rope.
func _peg(c0: Color, x: float) -> void:
	var prim: Array = KitMesh.bevel_box(Vector3(0.028, 0.15, 0.05), 0.006)
	var v: PackedVector3Array = prim[0]
	var n: PackedVector3Array = prim[1]
	var idx: PackedInt32Array = prim[4]
	var base: int = _v.size()
	var col := Color("#b98f5c")
	for i: int in v.size():
		# No two things share a point of the rope: a peg rides at its own place on it.
		_put(v[i] + Vector3(0, -0.025, 0), n[i], Vector2(0.5, 0.5), col, Color(c0.r - x, c0.g, 0, WOOD), NONE, NONE, NONE)
	for i: int in idx:
		_i.append(base + i)
