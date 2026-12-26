extends CleanMark
## 80%, Sun-Glass Flats, slip No. 5: a curling lane of fused glass. Four stones that Lumi pushes with his own
## front; they glide, bump the edge and each other and stop where they like. No rules, no end, no clock.
## Keep the crew's four chalk scores as they left them. Only displaced stones persist.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const AT := Vector2(-13.3, 43.0)     # west of the spot where Sam's photograph is taken again
const YAW: float = PI * 0.5 - 0.3    # the lane runs along the rim of the base
const HALF := Vector2(2.7, 11.5)
const HOUSE_Z: float = 8.2       # the ring's middle
const RINGS: Array[float] = [1.9, 1.3, 0.75, 0.25]
const STONE_R: float = 0.36
const LUMI_R: float = 0.62
const DRAG: float = 0.62         # m/s2
const FASTEST: float = 5.6
const STARTS: Array[Vector2] = [Vector2(-1.5, -9.4), Vector2(-0.5, -9.4), Vector2(0.5, -9.4), Vector2(1.5, -9.4)]

var _xf: Transform3D
var _stones: Array[Node3D] = []
var _record: Dictionary
var _dirty: bool = false
var _at: Array[Vector2] = []
var _v: Array[Vector2] = []
var _last := Vector2.INF         # where Lumi was a frame ago, on the lane


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "lane", on_ground(AT.x, AT.y, YAW), HALF + Vector2(2.4, 1.6))


func stand() -> void:
	_xf = on_ground(AT.x, AT.y, YAW)
	put(P.kit(60, _lane), _xf)
	put(_glass(), _xf)
	# Hold the record for this world only. Departure may replace GameState
	# before the old lane leaves the tree.
	_record = state()
	add_to_group(&"persist")
	var saved: Array = _record.get("stones", [])
	for k: int in 4:
		_stones.append(put(P.kit(61 + k % 2, _stone.bind(k % 2)), _xf) as Node3D)
		var q: Variant = saved[k] if k < saved.size() else null
		_at.append(Vector2(float(q[0]), float(q[1])) if q is Array and (q as Array).size() == 2 else STARTS[k])
		_v.append(Vector2.ZERO)
		_set_down(k)
	var bd: Node3D = put(Node3D.new(), _xf * _board_at()) as Node3D
	board(bd)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


static func _board_at() -> Transform3D:
	return P.X(Vector3(-HALF.x - 1.1, 0, HOUSE_Z), Vector3(0, 90, 0))


func play() -> void:
	P.arrive(self, _xf, Vector2(2.6, 9.0))
	# One stone is still on its way when he comes.
	_at[1] = Vector2(-0.4, -6.0)
	_v[1] = Vector2(0.03, 4.05)
	_dirty = true
	P.sound("oc_stone_slide", "whoosh", _xf.origin, 0.6, -14.0)


func _set_down(k: int) -> void:
	_stones[k].global_transform = _xf * Transform3D(Basis(Vector3.UP, _at[k].y * 0.35 + k), Vector3(_at[k].x, 0.09, _at[k].y))


func persist_save() -> void:
	if _dirty:
		_record["stones"] = _at.map(func(q: Vector2) -> Array: return [snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
		_dirty = false


func _exit_tree() -> void:
	persist_save()


func _process(delta: float) -> void:
	if _stones.is_empty():
		return
	var p: Patch = world.get("patch") as Patch
	if p == null:
		return
	var l3: Vector3 = _xf.affine_inverse() * p.global_position
	var l := Vector2(l3.x, l3.z)
	var lv: Vector2 = ((l - _last) / maxf(delta, 0.001)).limit_length(FASTEST) if _last != Vector2.INF and l.distance_to(_last) < 2.0 else Vector2.ZERO
	_last = l
	if l.length() > 26.0 and _v.all(func(v: Vector2) -> bool: return v == Vector2.ZERO):
		return
	var was_moving: bool = false
	var moving: bool = false
	for k: int in 4:
		was_moving = was_moving or _v[k] != Vector2.ZERO
	var displaced := false
	if absf(l3.y) < 1.6:
		displaced = shove(_at, _v, l, lv) != 0
	var knock: float = slide(_at, _v, delta)
	if knock > 0.6:
		P.sound("oc_stone_knock", "clunk", _xf.origin + _xf.basis.y, 1.5, lerpf(-22.0, -10.0, minf(knock / 4.0, 1.0)))
	for k: int in 4:
		if _v[k] != Vector2.ZERO:
			moving = true
		_set_down(k)
	_dirty = _dirty or moving or was_moving or displaced
	if not moving:
		persist_save()


static func in_ring(q: Vector2) -> bool:
	return q.distance_to(Vector2(0, HOUSE_Z)) < RINGS[0] + STONE_R


## Lumi at `l`, moving `lv`: a stone he touches is out of his way and goes the way he pushed. Which ones, as bits.
static func shove(at: Array[Vector2], v: Array[Vector2], l: Vector2, lv: Vector2) -> int:
	var hit: int = 0
	for k: int in at.size():
		var d: Vector2 = at[k] - l
		var gap: float = STONE_R + LUMI_R - d.length()
		if gap <= 0.0:
			continue
		var n: Vector2 = d.normalized() if d.length() > 0.01 else Vector2(0, 1)
		at[k] += n * gap
		var push: float = lv.dot(n) * 1.1
		if push > v[k].dot(n):
			v[k] = (v[k] + n * (push - v[k].dot(n))).limit_length(FASTEST)
		hit |= 1 << k
	return hit


## A frame of gliding. Returns the hardest knock in it (m/s).
static func slide(at: Array[Vector2], v: Array[Vector2], delta: float) -> float:
	var knock: float = 0.0
	var edge: Vector2 = HALF - Vector2.ONE * (STONE_R + 0.12)
	for k: int in at.size():
		at[k] += v[k] * delta
		v[k] = v[k].move_toward(Vector2.ZERO, DRAG * delta)
		for axis: int in 2:
			if absf(at[k][axis]) > edge[axis]:
				at[k][axis] = signf(at[k][axis]) * edge[axis]
				if v[k][axis] * at[k][axis] > 0.0:
					knock = maxf(knock, absf(v[k][axis]))
					v[k][axis] *= -0.45
	for a: int in at.size():
		for b: int in range(a + 1, at.size()):
			var d: Vector2 = at[b] - at[a]
			var gap: float = STONE_R * 2.0 - d.length()
			if gap <= 0.0:
				continue
			var n: Vector2 = d.normalized() if d.length() > 0.01 else Vector2.RIGHT
			at[a] -= n * gap * 0.5
			at[b] += n * gap * 0.5
			var into: float = (v[a] - v[b]).dot(n)
			if into > 0.0:
				knock = maxf(knock, into)
				v[a] -= n * into * 0.92
				v[b] += n * into * 0.92
	return knock


# --- How it looks -----------------------------------------------------------------------------------

static func _lane(b: KitMesh.Builder) -> void:
	for sx: float in [-1.0, 1.0]:
		for k: int in 6:
			b.box(P.PLANK, Vector3(0.2, 0.3, 3.86), P.X(Vector3(sx * (HALF.x + 0.02), 0.07, -HALF.y + 1.95 + 3.83 * k)), 0.02)
	b.box(P.PLANK, Vector3(HALF.x * 2.0 + 0.24, 0.3, 0.2), P.X(Vector3(0, 0.07, HALF.y)), 0.02)
	# The near end is a low sill he drives over.
	b.box(P.PLANK_DARK, Vector3(HALF.x * 2.0, 0.12, 0.2), P.X(Vector3(0, 0.03, -HALF.y)), 0.02)
	# Two brooms against the edge: nobody needs them, it is glass.
	for k: int in 2:
		var t: Transform3D = P.X(Vector3(HALF.x + 0.3, 0.12, -6.0 + 0.7 * k), Vector3(0, 0, -16))
		b.rod(P.PLANK, t * Vector3.ZERO, t * Vector3(0, 1.35, 0), 0.022, 6)
		b.box([P.RED, P.BLUE][k], Vector3(0.1, 0.12, 0.36), t * P.X(Vector3(0, 0.03, 0)), 0.02)


static func _glass() -> Node3D:
	var n := Node3D.new()
	var pan := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(HALF.x * 2.0, 0.3, HALF.y * 2.0)
	pan.mesh = bm
	pan.position.y = -0.07
	pan.material_override = OchreSites.mat("glass_lake")
	n.add_child(pan)
	var cols: Array[Color] = [Color(0.6, 0.2, 0.12), Color(0.86, 0.78, 0.62), Color(0.2, 0.42, 0.42), Color(0.86, 0.78, 0.62)]
	for k: int in RINGS.size():
		var disc := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = RINGS[k]
		c.bottom_radius = RINGS[k]
		c.height = 0.004
		c.radial_segments = 40
		disc.mesh = c
		disc.position = Vector3(0, 0.084 + 0.004 * k, HOUSE_Z)
		var m: StandardMaterial3D = P.colour_mat(cols[k], 0.25)
		disc.material_override = m
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(disc)
	return n


static func _stone(b: KitMesh.Builder, k: int) -> void:
	b.add("paint:#7e8a86", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 0), Vector3(0.34, 0.05, 0), Vector3(STONE_R, 0.12, 0), Vector3(0.34, 0.2, 0), Vector3(0.24, 0.25, 0), Vector3(0, 0.255, 0)]), 22), Transform3D.IDENTITY)
	b.cyl([P.RED, P.RIG][k], 0.19, 0.04, P.X(Vector3(0, 0.25, 0)), 0.01, 18)
	b.tube([P.RED, P.RIG][k], PackedVector3Array([Vector3(-0.12, 0.28, 0), Vector3(-0.12, 0.38, 0), Vector3(0.14, 0.39, 0)]), 0.032, 7, 0.05)


## Four tied scores explain the missing sandwich.
static func board(on: Node3D) -> void:
	on.add_child(P.kit(65, func(b: KitMesh.Builder) -> void:
		for sx: float in [-1.0, 1.0]:
			b.box(P.PLANK_DARK, Vector3(0.1, 2.2, 0.1), P.X(Vector3(sx, 1.05, -0.05)), 0.01)
		b.box("paint:#2b3a34", Vector3(2.2, 1.62, 0.06), P.X(Vector3(0, 1.4, 0)), 0.015)
		b.box(P.PLANK, Vector3(2.3, 0.08, 0.1), P.X(Vector3(0, 2.24, 0)), 0.01)
		b.box(P.PLANK, Vector3(2.3, 0.08, 0.1), P.X(Vector3(0, 0.57, 0)), 0.01)))
	var chalk := Color(0.92, 0.9, 0.82)
	P.words(on, TranslationServer.translate("LOSER MAKES SAM'S LUNCH"), P.X(Vector3(0, 2.02, 0.04)), 0.15, chalk, 40.0, 2.04)
	var rows: Array = [["MEI", "4"], ["ANA", "4"], ["LARS", "4"], ["PRIYA", "4"]]
	for k: int in rows.size():
		var y: float = 1.74 - 0.28 * k
		var nm: Label3D = P.words(on, rows[k][0], P.X(Vector3(-0.9, y, 0.04)), 0.17, chalk, 40.0, 1.30)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		P.words(on, rows[k][1], P.X(Vector3(0.75, y, 0.04)), 0.17, chalk, 40.0, 0.52)


static func bench(_what: String) -> Array[Node3D]:
	var n := Node3D.new()
	n.add_child(P.kit(60, _lane))
	n.add_child(_glass())
	for k: int in 4:
		var s: MeshInstance3D = P.kit(61 + k % 2, _stone.bind(k % 2))
		s.position = [Vector3(-1.5, 0.09, -9.4), Vector3(0.6, 0.09, 6.9), Vector3(-0.8, 0.09, 8.3), Vector3(1.4, 0.09, 3.0)][k]
		n.add_child(s)
	var bd := Node3D.new()
	bd.transform = _board_at()
	n.add_child(bd)
	board(bd)
	return [n]
