extends "res://tests/support/pieces.gd"
## What the tests of Rime's loose pieces share (test_rime_more_bases_build.gd, test_rime_tale_props.gd,
## test_rime_job_props.gd): one piece is built straight from its own file, looked at, moved through its
## states and freed. An engine error on the way fails the test by itself.

const HELD: float = INF      # for a piece that is held, hung up or moved by a shader: no foot to look at
const SMALL: int = 3000      # triangles: what lies in a hand or on a table
const THING: int = 16000     # what stands about
const BIG: int = 24000       # a hut, a machine, all that lies round a field
const FLOATS: float = 0.06   # a lowest point higher than this hangs in the air (marks lie up to 0.026 over the ice)
const LIGHT_PARTS: Array[StringName] = [&"Glow", &"Bloom", &"Pool"]  # the shine of a lamp is no footing

var _seen := PackedStringArray()


func after_each() -> void:
	if not _seen.is_empty():
		gut.p("\n".join(_seen))
		_seen.clear()


## Builds a piece, looks at it, calls each of `moves` with it and frees it.
## deepest: how far under the ground its lowest point may be (negative metres), or HELD.
func _piece(what: String, make: Callable, deepest: float = HELD, most: int = THING, moves: Array[Callable] = []) -> void:
	var loose: int = _loose()
	var nodes: int = get_tree().get_node_count()
	var root: Node3D = make.call()
	assert_not_null(root, what + " is built")
	if root == null:
		return
	add_child(root)
	_sound(root, what, most)
	assert_eq(_lost(root), "", what + ": every part has a place")
	var box: AABB = _reach(root)
	_seen.append("%s: %d triangles, %.2f x %.2f x %.2f m, from %.3f m" % [what, _tris(root), box.size.x, box.size.y, box.size.z, box.position.y])
	if box.size != Vector3.ZERO:
		assert_between(box.get_longest_axis_size(), 0.01, 60.0, what + ": its size in metres")
	if deepest != HELD:
		assert_between(box.position.y, deepest, FLOATS, what + ": its lowest point")
		assert_gt(box.end.y, 0.0, what + " is seen above the ground")
	_firm(root, what, box)
	for move: Callable in moves:
		move.call(root)
		assert_eq(_lost(root), "", what + ": every part has a place in each of its states")
	_goes(root, what, loose, nodes)


## Frees a piece: none of its nodes may stay, in the tree or loose.
func _goes(root: Node, what: String, loose: int, nodes: int) -> void:
	var held: Array[WeakRef] = _hold(root)
	root.free()
	assert_eq(", ".join(_left(held)), "", what + ": every node is gone")
	assert_eq(_loose(), loose, what + ": no loose node is left")
	assert_eq(get_tree().get_node_count(), nodes, what + ": nothing of it is left in the tree")


## The parts whose place, or whose light, is no number; "" when all is well.
static func _lost(root: Node) -> String:
	var out := PackedStringArray()
	var all: Array[Node] = [root]
	all.append_array(root.find_children("*", "Node3D", true, false))
	for n: Node in all:
		if n is Node3D and not (n as Node3D).transform.is_finite():
			out.append(str(n.name))
		elif n is Light3D and not is_finite((n as Light3D).light_energy):
			out.append("the light of %s" % n.name)
	return ", ".join(out)


## The room a piece takes, from its real points: some shapes are given a wider box on purpose, for their
## shaders. Cards of light do not count.
static func _reach(root: Node3D) -> AABB:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for m: MeshInstance3D in _meshes(root):
		if m.name in LIGHT_PARTS:
			continue
		var at: Transform3D = _in(root, m)
		for i: int in m.mesh.get_surface_count():
			for p: Vector3 in at * (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				lo = lo.min(p)
				hi = hi.max(p)
	return AABB(lo, hi - lo) if lo.x <= hi.x else AABB()


## The boxes that stop Lumi. The pieces of the tales carry them as meta "solid", those of the jobs have bodies.
## Walls for the camera alone (YardArt.view_wall) have no body and stop nobody. A real solid can be such a wall
## too (rime_outskirts.gd, tales/hall.gd put its shape into the same group): it has a body and counts here.
static func _solids(root: Node3D) -> Array[AABB]:
	var out: Array[AABB] = []
	for e: Array in root.get_meta("solid", []):
		var size: Vector3 = e[1]
		out.append((e[0] as Transform3D) * AABB(size * -0.5, size))
	out.append_array(_shape_boxes(root, false))
	return out


## The boxes round all plain shapes under a piece: those of the bodies, or the walls for the camera alone.
static func _shape_boxes(root: Node3D, for_camera: bool) -> Array[AABB]:
	var out: Array[AABB] = []
	for n: Node in root.find_children("*", "CollisionShape3D", true, false):
		var camera_only: bool = n.is_in_group(&"view_wall") and not (n.get_parent() is CollisionObject3D)
		if camera_only != for_camera:
			continue
		var shape: Shape3D = (n as CollisionShape3D).shape
		var size := Vector3.ZERO
		if shape is BoxShape3D:
			size = (shape as BoxShape3D).size
		elif shape is CylinderShape3D:
			var c: CylinderShape3D = shape
			size = Vector3(c.radius * 2.0, c.height, c.radius * 2.0)
		else:
			continue
		out.append(_in(root, n) * AABB(size * -0.5, size))
	return out


## What stops Lumi is where the piece is.
func _firm(root: Node3D, what: String, box: AABB) -> void:
	for b: AABB in _solids(root):
		assert_true(b.position.is_finite() and b.size.is_finite() and b.get_shortest_axis_size() > 0.01, "%s: a solid box %s" % [what, b])
		assert_true(b.intersects(box.grow(0.3)), "%s: something solid at %s, away from what is seen (%s)" % [what, b, box])
