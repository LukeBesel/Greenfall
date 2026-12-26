extends CleanMark
## 60%, Mirror Field, slip No. 9: seventy-odd cracked mirrors stood on end as dominoes. Any of them can be pushed,
## with E or by driving into it; the rest of the row goes down, and the backs of the last ones spell the second
## "not me". Each has a sprung foot, so after a while they stand up again by themselves.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const AT := Vector2(-38.0, 33.0)
const YAW: float = 2.2
const TILE := Vector3(0.78, 1.0, 0.06)
const STEP: float = 0.58         # from one to the next
const BEAT: float = 0.1          # s, as fast as the fall runs on
const FALL_S: float = 0.42
const RISE_S: float = 0.7
const LIE_S: float = 14.0        # how long the words can be read
const REST: float = 1.467        # radians: each lies on the foot of the next
const LAST_ROW: int = 19
const NEVER: float = INF

var _xf: Transform3D
var _path: Array[Transform3D] = []
var _mm: MultiMesh
var _letters: Array[Label3D] = []
var _down: PackedFloat32Array    # when each starts to fall, and to stand up again
var _up: PackedFloat32Array
var _t: float = 0.0
var _live: bool = false          # anything on its way or lying
var _over: float = NEVER         # when the last one has come down


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "row", on_ground(AT.x, AT.y, YAW), Vector2(8.0, 6.0))


func stand() -> void:
	_xf = on_ground(AT.x, AT.y, YAW)
	_path = path()
	var row: MultiMeshInstance3D = tiles(_path)
	_mm = row.multimesh
	put(row, _xf)
	_letters = spell(put(Node3D.new(), _xf), tr("NOT ME EITHER. LARS"), _path)
	_all_up()
	use_at(_xf * _path[0] * Transform3D(Basis(), Vector3(0, 0, -0.9)), _words, func() -> void: _tip(0), 2.6)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


func play() -> void:
	P.arrive(self, _xf, Vector2(6.0, 4.5))
	await get_tree().create_timer(1.6).timeout
	_tip(0)
	await get_tree().create_timer(BEAT * _path.size() + 1.0).timeout


func _words() -> String:
	return "" if _live else tr("%s   push the first one") % Settings.glyph("interact")


func _all_up() -> void:
	_down.resize(_path.size())
	_up.resize(_path.size())
	_down.fill(NEVER)
	_up.fill(NEVER)
	_live = false
	_over = NEVER
	for l: Label3D in _letters:
		l.visible = false


## Number k goes over and takes along all that still stand behind it.
func _tip(k: int) -> void:
	if _down[k] != NEVER:
		return
	_live = true
	for j: int in range(k, _path.size()):
		if _down[j] != NEVER:
			break
		_down[j] = _t + BEAT * (j - k)
		_over = maxf(_down[j] + FALL_S, _over if _over != NEVER else 0.0)


func _process(delta: float) -> void:
	if _mm == null:
		return
	var p: Patch = world.get("patch") as Patch
	if p == null:
		return
	var l: Vector3 = _xf.affine_inverse() * p.global_position
	if not _live and l.length() > 14.0:
		return
	var before: float = _t
	_t += delta
	if absf(l.y) < 1.4 and (_over == NEVER or _t < _over):
		_touch(Vector2(l.x, l.z))
	if not _live:
		return
	var n: int = _path.size()
	for k: int in n:
		_mm.set_instance_transform(k, tile_xf(_path[k], lean(_t - _down[k], _t - _up[k])))
		if before < _down[k] + FALL_S and _t >= _down[k] + FALL_S:
			_landed(k)
	for i: int in _letters.size():
		_letters[i].visible = _t >= _down[n - _letters.size() + i] + FALL_S and _up[n - 1] == NEVER
	if _t > _over + LIE_S and _up[n - 1] == NEVER:
		P.sound("oc_domino_rise", "servo", _xf.origin, 0.8, -14.0)
		for k: int in n:
			_up[k] = _t + 0.05 * (n - 1 - k)  # the last one first, or they would lean on each other
	elif _up[0] != NEVER and _t > _up[0] + RISE_S:
		_all_up()
		for k: int in n:
			_mm.set_instance_transform(k, tile_xf(_path[k], 0.0))


## He drives into one that stands.
func _touch(l: Vector2) -> void:
	for k: int in _path.size():
		if _down[k] == NEVER and Vector2(_path[k].origin.x, _path[k].origin.z).distance_squared_to(l) < 0.45:
			_tip(k)
			return


func _landed(k: int) -> void:
	if k % 2 == 0:
		P.sound("oc_domino", "tick", _xf * _path[k].origin, 0.7 + 0.5 * k / _path.size(), -12.0)
	if k == _path.size() - 1:
		P.sound("oc_domino_last", "chime", _xf * _path[k].origin, 0.9, -9.0)


## How far over it leans, `fell` s after its push and `rose` s after it began to stand up (both < 0: not yet).
static func lean(fell: float, rose: float) -> float:
	if not is_finite(fell) or fell <= 0.0:
		return 0.0
	var a: float = REST * pow(minf(fell / FALL_S, 1.0), 1.7)
	return a * (1.0 - smoothstep(0.0, RISE_S, rose)) if is_finite(rose) else a


static func tile_xf(at: Transform3D, angle: float) -> Transform3D:
	return at * Transform3D(Basis(Vector3.RIGHT, angle), Vector3.ZERO)


## Three rows and two bends; +Z of each is the way it falls. The last row runs along +X, to be read from +Z.
static func path() -> Array[Transform3D]:
	var bend: float = 2.1
	var pts := PackedVector2Array([Vector2(-5.0, -4.5), Vector2(4.0, -4.5)])
	for i: int in range(1, 13):
		var a: float = -PI * 0.5 + PI * i / 12.0
		pts.append(Vector2(4.0 + cos(a) * bend, -4.5 + bend + sin(a) * bend))
	pts.append(Vector2(-5.0, -4.5 + bend * 2.0))
	for i: int in range(1, 13):
		var a: float = -PI * 0.5 - PI * i / 12.0
		pts.append(Vector2(-5.0 + cos(a) * bend, -4.5 + bend * 3.0 + sin(a) * bend))
	pts.append(Vector2(-5.0 + STEP * (LAST_ROW + 0.4), -4.5 + bend * 4.0))
	var out: Array[Transform3D] = []
	var left: float = 0.0
	for i: int in pts.size() - 1:
		var d: Vector2 = pts[i + 1] - pts[i]
		var u: Vector2 = d.normalized()
		while left < d.length():
			var q: Vector2 = pts[i] + u * left
			out.append(Transform3D(Basis(Vector3.UP, atan2(u.x, u.y)), Vector3(q.x, 0.02, q.y)))
			left += STEP
		left -= d.length()
	return out


# --- How it looks -----------------------------------------------------------------------------------

static func tiles(at: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _tile()
	mm.instance_count = at.size()
	var coats: Array[Color] = [Color("#a3372a"), Color("#2f7f7c"), Color("#d99a1c"), Color("#3b5f8a"), Color("#5d7a35")]
	for k: int in at.size():
		mm.set_instance_transform(k, at[k])
		mm.set_instance_color(k, (coats[floori(k / 11.0) % 5].lightened(0.15) if k < at.size() - LAST_ROW else Color("#e6d9bd")).srgb_to_linear())
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-9, -1, -7), Vector3(18, 3, 14))
	return mi


## A panel with its foot at the origin: painted back and edges, the mirror in front, a crack across it.
static func _tile() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var box := BoxMesh.new()
	box.size = TILE
	_add(mesh, box, Vector3(0, TILE.y * 0.5, 0))
	var paint: StandardMaterial3D = P.colour_mat(Color.WHITE, 0.8)
	paint.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0, paint)
	var glass := QuadMesh.new()
	glass.size = Vector2(TILE.x - 0.08, TILE.y - 0.08)
	_add(mesh, glass, Vector3(0, TILE.y * 0.5, TILE.z * 0.5 + 0.004))
	mesh.surface_set_material(1, OchreSites.mat("mirror"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var hub := Vector2(0.09, 0.62)
	for a: float in [0.4, 1.9, 2.7, 4.1, 5.3]:
		var d := Vector2(cos(a), sin(a))
		var far: Vector2 = (hub + d * 0.6).clamp(Vector2(-0.34, 0.05), Vector2(0.34, 0.95))
		for q: Vector2 in [hub - d.orthogonal() * 0.012, far, hub + d.orthogonal() * 0.012]:
			st.add_vertex(Vector3(q.x, q.y, TILE.z * 0.5 + 0.007))
	st.commit(mesh)
	var dark: StandardMaterial3D = P.colour_mat(Color(0.16, 0.18, 0.2))
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(2, dark)
	return mesh


static func _add(mesh: ArrayMesh, from: PrimitiveMesh, by: Vector3) -> void:
	var a: Array = from.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i: int in v.size():
		v[i] += by
	a[Mesh.ARRAY_VERTEX] = v
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


## A letter on the back of each of the last ones, where it shows once they lie.
static func spell(on: Node3D, text: String, at: Array[Transform3D]) -> Array[Label3D]:
	var out: Array[Label3D] = []
	var n: int = mini(text.length(), LAST_ROW)
	for i: int in n:
		var back := Transform3D(Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD), Vector3(0, TILE.y - STEP * 0.5, -TILE.z * 0.5 - 0.012))
		out.append(P.words(on, text[i], tile_xf(at[at.size() - n + i], REST) * back, 0.52, P.INK, 60.0))
	return out


static func bench(what: String) -> Array[Node3D]:
	var n := Node3D.new()
	var at: Array[Transform3D] = path()
	var row: MultiMeshInstance3D = tiles(at)
	n.add_child(row)
	var upto: int = at.size() if what == "" else int(what)
	for k: int in upto:
		row.multimesh.set_instance_transform(k, tile_xf(at[k], lean((upto - k) * BEAT if what != "" else 9.0, INF)))
	if what == "":
		spell(n, "NOT ME EITHER. LARS", at)
	return [n]
