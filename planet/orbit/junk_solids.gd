class_name JunkSolids
extends Node3D
## Big loose junk is solid where Lumi is (Lucas, 23 Dec 2026: "make sure you cant walk through
## trash. If you jump on it you can walk on it"). A washing machine, a trolley, a set, a full
## bag lying alone: Lumi walks against it and can hop onto it. Bottles, cans, paper and the like
## stay walk-through. Trash heaps have their own body (TrashPileView).
## Cheap on purpose: BODIES boxes in all, moved to the big pieces nearest Lumi a few times a second.
## Nothing is solid far from him, where nobody walks. Layers MOUND | PROP, as the heaps: junk goes
## as he cleans, so the stuck-piece and reach rules never count it as a wall (HexLeftovers, TargetReach).

const BODIES: int = 12
const REACH_M: float = 7.0
const EVERY_S: float = 0.2
const MIN_WIDE_M: float = 0.42   # its second longest side under this, or
const MIN_BULK_M3: float = 0.09  # its box smaller than this: walked through, as before
const SHRINK: float = 0.9        # the box against the piece's own: he gets close to it
const CLEAR_M: float = 0.6       # a body never appears on top of Lumi

var view: SphereJunkView
var _bodies: Array[StaticBody3D] = []
var _pid := PackedInt32Array()
var _box: Dictionary = {}  # group -> AABB (size zero: not a big one)
var _t: float = 0.0


func setup(p_view: SphereJunkView) -> void:
	view = p_view
	name = "Solids"
	for k: int in BODIES:
		var b := StaticBody3D.new()
		b.name = "Piece%d" % k
		b.collision_layer = PhysLayers.MOUND | PhysLayers.PROP
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.disabled = true
		b.add_child(cs)
		add_child(b)
		b.top_level = true
		_bodies.append(b)
		_pid.append(-1)


func _physics_process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or view == null or view.sfield == null:
		return
	_t = EVERY_S
	var lumi: Node3D = get_tree().get_first_node_in_group("patch") as Node3D
	if lumi == null:
		return
	place(lumi.global_position)


## The bodies go to the big loose pieces nearest `at` (Lumi). A piece keeps its body while it stays
## among them, so nothing he stands on or leans against flickers.
func place(at: Vector3) -> void:
	var f: SphereField = view.sfield
	var cell: int = f.grid.cell_at(at.normalized())
	var near: Array = []
	if cell >= 0:
		for c: int in f.grid.cells_around(cell, 1):
			if f.materialized[c] == 0 or f.hex_water[c] == 1:
				continue
			for pid: int in f.pieces_in(c):
				if f.piece_alive[pid] == 0 or f.piece_embed[pid] > 0.0 or pid >= view._where.size() or view._where[pid] == 0:
					continue
				var d2: float = f.piece_pos[pid].distance_squared_to(at)
				if d2 < REACH_M * REACH_M and big(view._grp[pid]).size.x > 0.0:
					near.append([d2, pid])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var want: Dictionary = {}
	for k: int in mini(near.size(), BODIES):
		want[int(near[k][1])] = true
	var free: Array[int] = []
	for k: int in BODIES:
		if _pid[k] >= 0 and want.has(_pid[k]):
			want.erase(_pid[k])
			_fit(k, _pid[k])  # it may have been bitten smaller or settled
		else:
			if _pid[k] >= 0:
				_pid[k] = -1
				(_bodies[k].get_child(0) as CollisionShape3D).disabled = true
			free.append(k)
	for pid: int in want:
		if free.is_empty():
			break
		var xf: Transform3D = view._xf(pid)
		var box: AABB = big(view._grp[pid])
		var l: Vector3 = xf.affine_inverse() * at
		if box.grow(CLEAR_M / maxf(xf.basis.get_scale().x, 0.01)).has_point(l):
			continue  # he is in or on it now (a load, a landing): solid once he has stepped off
		var k: int = free.pop_back()
		_pid[k] = pid
		_fit(k, pid)


func _fit(k: int, pid: int) -> void:
	var xf: Transform3D = view._xf(pid)
	var box: AABB = big(view._grp[pid])
	var cs: CollisionShape3D = _bodies[k].get_child(0)
	cs.shape = PropColliders.box_shape(box.size * xf.basis.get_scale() * SHRINK)
	cs.disabled = false
	_bodies[k].global_transform = Transform3D(xf.basis.orthonormalized(), xf * box.get_center())


## The box of a group's pieces when they are big enough to be solid, else an empty one.
func big(g: int) -> AABB:
	if not _box.has(g):
		var box: AABB = view._g_mm[g * 2].mesh.get_aabb() if view._g_mm[g * 2].mesh != null else AABB()
		var s: Vector3 = box.size
		var dims: Array = [s.x, s.y, s.z]
		dims.sort()
		# Two sides wide enough to meet and enough of it to be in the way: a bag, a set, a machine, a
		# trolley. Not a lying tyre, a crate or a box, which he glides over or pushes past.
		_box[g] = box if float(dims[1]) >= MIN_WIDE_M and s.x * s.y * s.z >= MIN_BULK_M3 else AABB()
	return _box[g]


func count() -> int:
	var n: int = 0
	for pid: int in _pid:
		n += 1 if pid >= 0 else 0
	return n


## Whether junk he can hop onto (a trash heap, a big loose piece) is what stands right in front of
## `body` when it wants to go `way`. For the test players (SphereAutoInput, tools/autoplay.gd):
## a person sees it and hops.
static func ahead(body: CharacterBody3D, way: Vector3) -> bool:
	var up: Vector3 = body.up_direction
	var flat: Vector3 = way - up * way.dot(up)
	if flat.length() < 0.05:
		return false
	var shape := SphereShape3D.new()
	shape.radius = 0.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, body.global_position + up * 0.7 + flat.normalized() * 0.55)
	q.collision_mask = PhysLayers.MOUND
	q.exclude = [body.get_rid()]
	return not body.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
