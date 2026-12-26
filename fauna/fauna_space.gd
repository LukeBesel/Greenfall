class_name FaunaSpace
extends RefCounted
## [fauna2] Keeps animals apart and out of the street furniture. Animals have no colliders, so
## every place one stands (spawn spots, wander and flee targets) is checked here:
##  - against the other animals: a body radius per species, so no two overlap (no duck on a deer);
##  - against props: an occupancy grid stamped from the world's prop-sized geometry (lamp posts,
##    hydrants, utility boxes, payphones, crates, pots, barrels, benches...), built by scan();
##  - against fences (chain-link around parking / vacant lots), the hub yard, and (in Fauna)
##    anything with a collider via a physics shape query, plus outposts and buildings.
## Pure data where it can be, unit-tested in tests/test_fauna_space.gd.

const CELL: float = 0.5
## Footprint and height bounds for "a prop an animal could stand inside" (metres).
const PROP_MAX_SIDE: float = 4.5
const PROP_MIN_H: float = 0.18
const PROP_MAX_BOTTOM: float = 0.8
## A parked car, a road barrier, a boat on its trailer: longer than a prop, but no wider than this.
const LONG_MAX: float = 14.0
const LONG_WIDE: float = 3.0
const TRUNK_R: float = 0.2
const BOUGH_SWAY: float = 0.12
const WIND := Vector3(0.62, 0.21, 0.76)  # W1 in plants/flora.gdshader
const LEAN: float = 0.45  # how far the wind leans a plant on the whole, per sway weight (metres at size 1)
const BARK_UV := Rect2(0.5, 0.25, 0.245, 0.245)  # the bark's tile in the trees' atlas (art/models/flora)
## Node names (prefixes) that are never obstacles: ground cover, decals, effects, animals.
const SKIP_PREFIX: Array[String] = ["Weeds", "Puddles", "Flags", "Fauna", "Grass", "Decal", "Cracks", "Garden", "Junk", "Piece",
	"Litter", "Skyline", "Future_line", "Future_orb", "Future_sign", "Future_beam", "Future_pane", "FutureMover"]

var cells: Dictionary = {}  # Vector2i -> 1
var stamped: int = 0
var by_node: Dictionary = {}  # node name -> props stamped (debug)
## Perches for songbirds: the top of tall slim things (lamp posts, poles, trees, roof crowns).
var perches := PackedVector3Array()
static var _tops: Dictionary = {}  # mesh RID id -> local top point (Vector3)
static var _told_empty: bool = false
## [orbB] The globe: scan() maps world geometry into this frame (Fauna's hub frame) and keeps
## only props within reach metres (xz) of center. Identity / unlimited on the flat game.
var frame := Transform3D.IDENTITY
var reach: float = INF
var center := Vector2.ZERO
## The ground's height at a point of this frame (the globe curves away from its hub's flat frame:
## a tree 160 m out stands far below 0). Not set: the ground is at 0, as in the flat game.
var ground_at := Callable()


static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


## Body radius (metres, before the per-animal size) used for spacing.
static func radius_of(sp: String, kind: String) -> float:
	var own: Variant = FaunaRules.def(sp).get("girth")  # an animal of a planet's own says how broad it is
	if own != null:
		return float(own)
	match sp:
		"deer": return 0.55
		"seal": return 0.5
		"heron", "crane": return 0.35
		"fox", "arctic_fox": return 0.35
		"fennec": return 0.28
		"cat": return 0.28
		"duck", "turtle": return 0.28
		"rabbit": return 0.18
		"gull": return 0.22
		"pigeon": return 0.14
		"sparrow", "songbird", "frog", "lizard", "rat": return 0.1
		"mossback": return 0.3  # [wildlife]
		"skipper": return 0.08  # [wildlife]
	match kind:
		"bird": return 0.14
		"quad": return 0.35
	return 0.25


## Stamps an axis-aligned rect (world xz) as blocked.
func add_rect(r: Rect2) -> void:
	var a: Vector2i = cell_of(r.position.x, r.position.y)
	var b: Vector2i = cell_of(r.end.x, r.end.y)
	for x: int in range(a.x, b.x + 1):
		for z: int in range(a.y, b.y + 1):
			var k := Vector2i(x, z)
			if not cells.has(k):
				cells[k] = 1
				stamped += 1


func add_disc(c: Vector2, r: float) -> void:
	add_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0))


## The footprint of a long thing as it stands: its box along the axes of the grid would be twice too wide
## for a car parked at an angle.
func add_long(xf: Transform3D, box: AABB) -> void:
	var inv: Transform3D = xf.affine_inverse()
	var bb: AABB = xf * box
	var mid: float = xf.origin.y if bb.size.y <= 0.0 else bb.get_center().y
	var scl: Vector3 = xf.basis.get_scale()
	var edge := Vector2(CELL * 0.35 / maxf(scl.x, 0.001), CELL * 0.35 / maxf(scl.z, 0.001))
	var flat := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow_individual(edge.x, edge.y, edge.x, edge.y)
	var a: Vector2i = cell_of(bb.position.x, bb.position.z)
	var b: Vector2i = cell_of(bb.end.x, bb.end.z)
	for x: int in range(a.x, b.x + 1):
		for z: int in range(a.y, b.y + 1):
			var k := Vector2i(x, z)
			var l: Vector3 = inv * Vector3((x + 0.5) * CELL, mid, (z + 0.5) * CELL)
			if not cells.has(k) and flat.has_point(Vector2(l.x, l.z)):
				cells[k] = 1
				stamped += 1


## Is any prop within r of p (xz)? Cells are tested by their nearest point to p.
func blocked(p: Vector3, r: float) -> bool:
	if cells.is_empty():
		return false
	var a: Vector2i = cell_of(p.x - r, p.z - r)
	var b: Vector2i = cell_of(p.x + r, p.z + r)
	var r2: float = r * r
	for x: int in range(a.x, b.x + 1):
		for z: int in range(a.y, b.y + 1):
			if not cells.has(Vector2i(x, z)):
				continue
			var nx: float = clampf(p.x, x * CELL, (x + 1) * CELL)
			var nz: float = clampf(p.z, z * CELL, (z + 1) * CELL)
			if (nx - p.x) * (nx - p.x) + (nz - p.z) * (nz - p.z) <= r2:
				return true
	return false


## Would an animal of radius r at p overlap any of others (Array of Vector4(x, z, radius, _))?
static func spaced_ok(p: Vector3, r: float, others: Array) -> bool:
	for o: Vector4 in others:
		var dx: float = o.x - p.x
		var dz: float = o.y - p.z
		var m: float = r + o.z
		if dx * dx + dz * dz < m * m:
			return false
	return true


## Is there room between two lying bodies? Each is a strip from nose to tail: half metres either way from its
## middle p along its heading yaw, and r metres of flank all round.
static func lie_apart(p: Vector3, yaw: float, half: float, r: float, p2: Vector3, yaw2: float, half2: float, r2: float) -> bool:
	var a := Vector2(p.x, p.z)
	var b := Vector2(p2.x, p2.z)
	var la := Vector2(sin(yaw), cos(yaw)) * half
	var lb := Vector2(sin(yaw2), cos(yaw2)) * half2
	var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a - la, a + la, b - lb, b + lb)
	return near[0].distance_to(near[1]) >= r + r2


## Is the world AABB a prop an animal could stand inside (not ground, not a building, not a wire)?
static func prop_sized(bb: AABB, ground: float = 0.0) -> bool:
	if bb.size.x > PROP_MAX_SIDE or bb.size.z > PROP_MAX_SIDE:
		return false
	if bb.size.y < PROP_MIN_H:
		return false
	return bb.position.y - ground < PROP_MAX_BOTTOM and bb.end.y - ground > 0.25


## A town's street furniture is one mesh to a block: its cars, vans and barriers are known by what makes
## them solid.
func _add_solid(cs: CollisionShape3D) -> void:
	var shape := cs.shape as BoxShape3D
	var body := cs.get_parent() as StaticBody3D
	if shape == null or body == null or cs.disabled or not body.collision_layer & (1 | PhysLayers.PROP):
		return
	var xf: Transform3D = frame * cs.global_transform
	if reach < INF and Vector2(xf.origin.x, xf.origin.z).distance_to(center) > reach:
		return
	var box := AABB(shape.size * -0.5, shape.size)
	var bb: AABB = xf * box
	if long_thing(shape.size * xf.basis.get_scale(), bb, _ground_under(bb)):
		add_long(xf, box)
		_n += 1


## A mesh of this size (upright, metres) on the ground that is long and narrow: animals walk round it.
static func long_thing(size: Vector3, bb: AABB, ground: float = 0.0) -> bool:
	return maxf(size.x, size.z) <= LONG_MAX and minf(size.x, size.z) <= LONG_WIDE and size.y >= 0.4 and size.y <= 4.5 \
		and bb.position.y - ground < 0.5 and bb.end.y - ground > 0.4


## Stamps every prop-sized mesh / multimesh instance under root (skipping `skip` subtrees and
## ground-cover names). Returns the number of props stamped.
func scan(root: Node, skip: Array = []) -> int:
	scan_begin(root, skip)
	scan_step(0)
	return _n


# [v5load] The same scan in steps: on the globe Fauna rescans every 30 m Lumi walks, and one pass
# over the whole world (every MultiMesh instance of the town, the hinterland and the junk) was a
# 30-150 ms frame. scan_begin + scan_step(budget) spread it; scan() is both in one call.
var _stack: Array[Node] = []
var _skip: Array = []
var _n: int = 0
const LOOK_AT_CLOCK: int = 16  # instances or boxes between two looks at the clock
var _many: Variant = null  # the MultiMeshInstance3D the last step stopped in (it may be freed meanwhile)
var _many_at: int = 0  # and its next instance


func scan_begin(root: Node, skip: Array = []) -> void:
	_stack = [root]
	_skip = skip
	_n = 0
	_many = null
	_cover = {}
	_cover_at = 0


## Continues the scan for about budget_us (0: to the end). True when it is done.
func scan_step(budget_us: int) -> bool:
	var t0: int = Time.get_ticks_usec()
	var n: int = 0
	if is_instance_valid(_many) and not _scan_many(_many as MultiMeshInstance3D, t0, budget_us):
		return false
	_many = null
	while not _stack.is_empty():
		if BuildBudget.slice_over(t0, budget_us, n):
			return false
		n += 1
		# [v5play] The stack lives across frames now: a node freed meanwhile (a streamed chunk, a
		# swept heap) must not be assigned to a typed variable (SCRIPT ERROR "previously freed
		# instance", 14 times in a 90-minute autoplay; each one cut the scan short).
		var top: Variant = _stack.pop_back()
		if not is_instance_valid(top):
			continue
		var node: Node = top
		if node in _skip:
			continue
		if node is Node3D and not (node as Node3D).visible:
			continue
		if node is CanvasItem or node is CanvasLayer:
			continue
		var nm: String = str(node.name)
		var skipped: bool = false
		for pre: String in SKIP_PREFIX:
			if nm.begins_with(pre):
				skipped = true
				break
		if skipped:
			continue
		if node is MultiMeshInstance3D:
			_many_at = 0
			for c: Node in node.get_children():
				_stack.append(c)
			if not _scan_many(node as MultiMeshInstance3D, t0, budget_us):
				_many = node
				return false
			continue
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var mxf: Transform3D = frame * mi.global_transform  # [orbB] frame
			if mi.mesh and (reach == INF or Vector2(mxf.origin.x, mxf.origin.z).distance_to(center) <= reach):
				var bb2: AABB = mxf * mi.mesh.get_aabb()
				var gy2: float = _ground_under(bb2)
				if perch_sized(bb2, gy2):
					perches.append(mxf * top_point(mi.mesh, mi))
					_tall.append(bb2)
				elif crown_sized(bb2, gy2):
					_tall.append(bb2.grow(-minf(bb2.size.x, bb2.size.z) * 0.12))
				if prop_sized(bb2, gy2):
					_stamp_bb(bb2)
					_n += 1
					by_node[str(node.get_parent().name) + "/" + nm.left(18)] = int(by_node.get(str(node.get_parent().name) + "/" + nm.left(18), 0)) + 1
				elif long_thing(mi.mesh.get_aabb().size * mxf.basis.get_scale(), bb2, gy2):
					add_long(mxf, mi.mesh.get_aabb())
					_n += 1
		elif node is CollisionShape3D:
			_add_solid(node as CollisionShape3D)
		for c: Node in node.get_children():
			_stack.append(c)
	_skip = []
	return _drop_covered(t0, budget_us)


## A town's plants, cars or lamps are hundreds in one node, and all of them in one step were a frame of 15 ms.
## From instance _many_at on; false when the time is up before the last one.
func _scan_many(mmi: MultiMeshInstance3D, t0: int, budget_us: int) -> bool:
	var mm: MultiMesh = mmi.multimesh
	if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D or not mmi.is_inside_tree():
		return true
	var nm: String = str(mmi.name)
	var plants: bool = mmi.get_parent() is CellVerdure
	var key: String = str(mmi.get_parent().name) + "/" + nm.left(18)
	var aabb: AABB = mm.mesh.get_aabb()
	var cnt: int = mm.instance_count if mm.visible_instance_count < 0 else mini(mm.visible_instance_count, mm.instance_count)
	var gx: Transform3D = frame * mmi.global_transform  # [orbB] frame
	var first: int = _many_at
	for i: int in range(first, cnt):
		if i > first and (i - first) % LOOK_AT_CLOCK == 0 and BuildBudget.slice_over(t0, budget_us, i - first):
			_many_at = i
			return false
		var ixf: Transform3D = gx * mm.get_instance_transform(i)
		if reach < INF and Vector2(ixf.origin.x, ixf.origin.z).distance_to(center) > reach:  # [orbB]
			continue
		var bb: AABB = ixf * aabb
		if plants:
			_add_plant(nm, bb, ixf, mm.mesh)
			continue
		var gy: float = _ground_under(bb)
		if perch_sized(bb, gy):
			perches.append(ixf * top_point(mm.mesh, mmi))
			_tall.append(bb)
		elif crown_sized(bb, gy):
			_tall.append(bb.grow(-minf(bb.size.x, bb.size.z) * 0.12))
		if prop_sized(bb, gy):
			_stamp_bb(bb)
			_n += 1
			by_node[key] = int(by_node.get(key, 0)) + 1
		elif long_thing(aabb.size * ixf.basis.get_scale(), bb, gy):
			add_long(ixf, aabb)
			_n += 1
	return true


## A lamp is several meshes: the top of its pole is inside the lantern. A perch with another
## slim thing over it is not one (a sparrow slept out of sight in the lamp's cap).
var _tall: Array[AABB] = []


var _cover: Dictionary = {}  # square metre -> the tall boxes over it
var _cover_at: int = 0  # boxes sorted in, then perches looked at
var _open: PackedVector3Array = []


## In steps like the scan; false when the time is up.
func _drop_covered(t0: int = 0, budget_us: int = 0) -> bool:
	var tall: int = _tall.size()
	var first: int = _cover_at
	for i: int in range(first, tall + perches.size()):
		if i > first and (i - first) % LOOK_AT_CLOCK == 0 and BuildBudget.slice_over(t0, budget_us, i - first):
			_cover_at = i
			return false
		if i >= tall:
			if _is_open(perches[i - tall]):
				_open.append(perches[i - tall])
			continue
		var b: AABB = _tall[i]
		for x: int in range(floori(b.position.x), floori(b.end.x) + 1):
			for z: int in range(floori(b.position.z), floori(b.end.z) + 1):
				var k := Vector2i(x, z)
				if not _cover.has(k):
					_cover[k] = []
				(_cover[k] as Array).append(b)
	perches = _open
	_open = []
	_tall = []
	_cover = {}
	_cover_at = 0
	return true


func _is_open(p: Vector3) -> bool:
	for b: AABB in _cover.get(Vector2i(floori(p.x), floori(p.z)), []):
		if b.end.y > p.y + 0.06 and b.position.y < p.y + 0.4 and p.x >= b.position.x and p.x <= b.end.x and p.z >= b.position.z and p.z <= b.end.z:
			return false
	return true


## The ground under a box, asked only for one that could be a prop or a perch at all.
func _ground_under(bb: AABB) -> float:
	if not ground_at.is_valid() or bb.size.y < PROP_MIN_H or minf(bb.size.x, bb.size.z) > 14.0:
		return 0.0
	return float(ground_at.call(bb.get_center()))


## The plants of clean ground: a grown tree is a perch, its trunk (not its crown) is in the way,
## and so is the heart of a bush. Grass, ferns and flowers are walked through.
func _add_plant(nm: String, bb: AABB, xf: Transform3D, m: Mesh) -> void:
	var tree: bool = nm.begins_with("tree_")
	if not tree and not nm.begins_with("bush"):
		return
	if xf.basis.get_scale().y < 0.05:
		return  # a slot not in use
	if tree and bb.size.y >= 2.5:
		var up: Vector3 = (xf.origin - frame.origin).normalized()  # frame.origin: the planet's centre
		var wind: Vector3 = frame.basis * WIND
		wind = (wind - up * wind.dot(up)).normalized()
		for b: Vector4 in boughs(FloraKit.mesh(nm.trim_suffix("_lod")) if nm.ends_with("_lod") else m):
			var p: Vector3 = xf * Vector3(b.x, b.y, b.z)
			if p.y - xf.origin.y > 1.9:
				perches.append(p + wind * b.w * xf.basis.get_scale().y * LEAN)
	add_rect(Rect2(xf.origin.x, xf.origin.z, 0.0, 0.0).grow(TRUNK_R))
	_n += 1


## Something a small bird could sit on top of: tall and slim, or a roof crown up high.
static func perch_sized(bb: AABB, ground_y: float = 0.0) -> bool:
	return bb.end.y - ground_y >= 2.5 and bb.end.y - ground_y <= 30.0 and bb.size.y >= 0.3 and maxf(bb.size.x, bb.size.z) <= PROP_MAX_SIDE


## A street tree (or a kiosk): an owl on the lamp under it had its head in a branch.
static func crown_sized(bb: AABB, ground_y: float = 0.0) -> bool:
	return bb.size.y > 3.5 and bb.position.y - ground_y < 3.0 and maxf(bb.size.x, bb.size.z) > PROP_MAX_SIDE and maxf(bb.size.x, bb.size.z) < 14.0


## The middle of a mesh's highest vertices (local space): where a bird stands on it.
static func top_point(m: Mesh, who: Node = null) -> Vector3:
	var k: int = m.get_rid().get_id()
	if _tops.has(k):
		return _tops[k]
	var known: Variant = _known_seat("tops", m)
	if known != null:
		_tops[k] = Vector3(known[0], known[1], known[2])
		return _tops[k]
	var top: float = -INF
	var verts: Array[PackedVector3Array] = []
	for si: int in m.get_surface_count():
		# A box or a cylinder of the engine works its corners out by itself, without the graphics card.
		var arr: Array = (m as PrimitiveMesh).get_mesh_arrays() if m is PrimitiveMesh else m.surface_get_arrays(si)
		# [v9a] A mesh the renderer does not hold (yet) gives no arrays (headless home walk: "Parameter
		# m is null" in mesh_get_surface, then a SCRIPT ERROR here); its box gives the top below.
		if arr.size() <= Mesh.ARRAY_VERTEX or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		verts.append(pv)
		for v: Vector3 in pv:
			top = maxf(top, v.y)
	var acc := Vector3.ZERO
	var n: int = 0
	for pv2: PackedVector3Array in verts:
		for v2: Vector3 in pv2:
			if v2.y > top - 0.03:
				acc += v2
				n += 1
	var out: Vector3 = acc / float(n) if n > 0 else m.get_aabb().get_center() + Vector3(0, m.get_aabb().size.y * 0.5, 0)
	if n == 0:
		if not _told_empty:  # once: which mesh it was
			_told_empty = true
			print("[fauna] perch scan: a %s (%s, %d surfaces) has no vertex arrays in the renderer%s" % [m.get_class(), m.resource_name if m.resource_name != "" else m.resource_path, m.get_surface_count(),
				(" (node %s, aabb %s)" % [str(who.get_path()) if who.is_inside_tree() else str(who.name), str(m.get_aabb())]) if who != null else ""])  # [v14qa] which mesh
		return out  # not cached: read again once the renderer holds it
	out.y = top
	_tops[k] = out
	_tell_seat("tops", m, [out.x, out.y, out.z])
	return out


## Where a bird sits in a tree (local space; w: how much the wind moves it there, as the plants'
## shader reads it): on top of up to three boughs in the crown, thick enough to keep still. Not the
## tips: the highest corner of all is clear leaf card, and the top twigs swing by half a metre.
static var _boughs: Dictionary = {}  # mesh RID id -> Array[Vector4]


static func boughs(m: Mesh) -> Array[Vector4]:
	var k: int = m.get_rid().get_id()
	if _boughs.has(k):
		return _boughs[k]
	var known: Variant = _known_seat("boughs", m)
	if known != null:
		var kept: Array[Vector4] = []
		for b: Array in known:
			kept.append(Vector4(b[0], b[1], b[2], b[3]))
		_boughs[k] = kept
		return kept
	var cand: Array[Vector4] = []
	for si: int in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(si)
		if arr.size() <= Mesh.ARRAY_TEX_UV or not (arr[Mesh.ARRAY_TEX_UV] is PackedVector2Array) or not (arr[Mesh.ARRAY_COLOR] is PackedColorArray):
			continue
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nv: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		for i: int in pv.size():
			if BARK_UV.has_point(uv[i]) and col[i].r <= BOUGH_SWAY and nv[i].y > 0.4 and Vector2(pv[i].x, pv[i].z).length() > 0.45:
				cand.append(Vector4(pv[i].x, pv[i].y, pv[i].z, col[i].r))
	cand.sort_custom(func(x: Vector4, y: Vector4) -> bool: return x.y > y.y)
	var out: Array[Vector4] = []
	for c: Vector4 in cand:
		if out.size() < 3 and out.all(func(o: Vector4) -> bool: return Vector3(o.x - c.x, o.y - c.y, o.z - c.z).length() > 0.7):
			out.append(c)
	_boughs[k] = out
	_tell_seat("boughs", m, out.map(func(b: Vector4) -> Array: return [b.x, b.y, b.z, b.w]))
	return out


## Reading a mesh's corners back from the graphics card stops the frame for 7 to 31 ms on the old Macs, and no
## time budget can cut that. The answers for the meshes the planets are built of come with the game instead
## (tools/bird_seats.py writes the file from played logs); a mesh that is not in it is read as before.
const SEATS: String = "res://data/bird_seats.json"
static var _seats: Dictionary = {}
static var _seats_read: bool = false


static func _known_seat(what: String, m: Mesh) -> Variant:
	if not _seats_read:
		_seats_read = true
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SEATS)) if FileAccess.file_exists(SEATS) else null
		_seats = d if d is Dictionary else {}
	return (_seats.get(what, {}) as Dictionary).get(shape_key(m)) if m is ArrayMesh else null


## A mesh by its corners per surface and its box, to the millimetre: built meshes have no name or path, and
## what is asked here does not touch the graphics card.
static func shape_key(m: ArrayMesh) -> String:
	var lens := PackedStringArray()
	for si: int in m.get_surface_count():
		lens.append(str(m.surface_get_array_len(si)))
	var bb: AABB = m.get_aabb()
	for v: float in [bb.position.x, bb.position.y, bb.position.z, bb.size.x, bb.size.y, bb.size.z]:
		lens.append(str(roundi(v * 1000.0)))
	return ",".join(lens)


## With --bird-seats: a line in the log for tools/bird_seats.py.
static func _tell_seat(what: String, m: Mesh, seat: Array) -> void:
	if m is ArrayMesh and "--bird-seats" in OS.get_cmdline_user_args():
		print("[seat] ", JSON.stringify([what, shape_key(m), seat]))


## Whether this scan found a perch at p.
func has_perch(p: Vector3) -> bool:
	for q: Vector3 in perches:
		if q.distance_to(p) < 0.35:
			return true
	return false


## Perches within r of p (xz) that no one is using (taken: Array of Vector3), nearest first.
func free_perches(p: Vector3, r: float, taken: Array, max_n: int = 6) -> Array[Vector3]:
	var cand: Array = []
	for q: Vector3 in perches:
		var d: float = Vector2(q.x - p.x, q.z - p.z).length()
		if d > r:
			continue
		var used: bool = false
		for t: Vector3 in taken:
			if t.distance_to(q) < 0.35:
				used = true
				break
		if not used:
			cand.append([d, q])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out: Array[Vector3] = []
	for c: Array in cand.slice(0, max_n):
		out.append(c[1])
	return out


func _stamp_bb(bb: AABB) -> void:
	# A thin pole's AABB can include an overhanging arm: stamp the footprint, shrunk a little.
	var r := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)
	add_rect(r.grow(-minf(0.1, minf(r.size.x, r.size.y) * 0.25)))


## Fences: the chain-link runs round parking and vacant lots in city districts (CityView). True
## when p keeps at least margin from every fence line and is not in the hub yard (unless yard_ok).
static func layout_ok(lay: CityLayout, p: Vector3, margin: float, yard_ok: bool = false) -> bool:
	if lay == null:
		return true
	var s: int = lay.surface_at(p.x, p.z)
	if s == CityLayout.Surface.BUILDING:
		return false
	if s == CityLayout.Surface.YARD and not yard_ok:
		return false
	# Keep off the yard fence too (it stands just outside the yard square).
	if not yard_ok:
		var hub_c := Vector2.ZERO
		if not lay.wild:
			var hk: Vector2i = lay.block_key_at(p.x, p.z)
			if int(lay.blocks.get(hk, {}).get("type", -1)) == CityLayout.Block.HUB:
				hub_c = Vector2(hk) * CityLayout.PITCH
			else:
				hub_c = Vector2(INF, INF)
		if hub_c.x != INF:
			var hh: float = CityLayout.YARD_HALF + 0.15 + margin
			if absf(p.x - hub_c.x) < hh and absf(p.z - hub_c.y) < hh:
				return false
	if lay.wild:
		return true
	var b: Dictionary = lay.blocks.get(lay.block_key_at(p.x, p.z), {})
	if b.is_empty():
		return true
	var t: int = int(b["type"])
	if t != CityLayout.Block.PARKING and t != CityLayout.Block.VACANT:
		return true
	var r: Rect2 = b["rect"]
	var dx: float = minf(absf(p.x - r.position.x), absf(p.x - r.end.x))
	var dz: float = minf(absf(p.z - r.position.y), absf(p.z - r.end.y))
	var inside_x: bool = p.x > r.position.x - margin and p.x < r.end.x + margin
	var inside_z: bool = p.z > r.position.y - margin and p.z < r.end.y + margin
	if inside_z and dx < margin:
		return false
	if inside_x and dz < margin:
		return false
	return true
