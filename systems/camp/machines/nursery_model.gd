class_name NurseryModel
extends RefCounted
## The Robot Nursery's plot (systems/extras/nursery.gd, the yard's stand-in in
## planet/sites/yard_site.gd): assets/yard/nursery.glb, built by tools/yard_build/machines/nursery.py
## and mounted with YardModels.machine. One part, "Nursery": the soil bed, the timber edging, the
## pipe-and-mesh fence with its gate hooked open on the +Z side, the charging hutch, the trough, the
## cable drum and the name board. Looks only: the grass (YardArt.nursery_grass), the flower beds, the
## NURSERY label, the caretakers and when the garden shows stay the game's.

const GLB: String = "res://assets/yard/nursery.glb"
## The plot the file is modelled for. Another size gets the old code-built plot.
const SIZE := Vector2(5.0, 3.4)
const NEAR_M: float = 40.0
## The hutch's warm light, under its roof over the charging plate.
const LIGHT_AT := Vector3(1.82, 0.6, 0.42)
## Where things stand on the soil (x, z): the hutch's slab, the trough and its standpipe, the
## watering can, the cable drum, the gateway's threshold. No grass grows through them.
const CLEAR: Array[Rect2] = [Rect2(1.4, -0.26, 1.05, 1.56), Rect2(-2.45, 0.1, 0.6, 1.5), Rect2(-0.22, -1.7, 0.44, 0.62),
	Rect2(-0.68, 1.5, 1.36, 0.3)]


## The plot's hard parts under `parent`, as a node named "Garden". Dark until
## YardArt.set_powered(node, true).
static func garden(parent: Node3D, size: Vector2 = SIZE) -> MeshInstance3D:
	if not size.is_equal_approx(SIZE):
		var old: MeshInstance3D = YardArt.nursery(size).mi(0.15, "Garden")
		parent.add_child(old)
		return old
	var node := YardModels.machine(parent, GLB, "Nursery", NEAR_M)
	node.name = "Garden"
	YardArt.kit_light(node, LIGHT_AT, YardArt.WARM, 0.35, 1.6)
	return node


## The bed's grass: YardArt.nursery_grass's tufts, material and density, laid out again so that none
## stands in the hutch, the trough, the cable drum or the gateway. (Laid out here rather than read
## back from the MultiMesh: headless, a MultiMesh gives no transforms back.)
static func grass(size: Vector2 = SIZE) -> MultiMeshInstance3D:
	var mi: MultiMeshInstance3D = YardArt.nursery_grass(size)
	if not size.is_equal_approx(SIZE):
		return mi
	var mm: MultiMesh = mi.multimesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 512
	var rows: Array = []  # [Transform3D, Color]
	for i: int in mm.instance_count:
		var p := Vector3(rng.randf_range(-size.x * 0.47, size.x * 0.47), 0.05, rng.randf_range(-size.y * 0.47, size.y * 0.47))
		var s: float = rng.randf_range(0.7, 1.3)
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.6, 1.0), s)), p)
		var g: float = rng.randf_range(0.8, 1.1)
		if not covered(p):
			rows.append([t, Color(g * 0.8, g, g * 0.7)])
	mm.instance_count = rows.size()
	for i: int in rows.size():
		mm.set_instance_transform(i, rows[i][0])
		mm.set_instance_color(i, rows[i][1])
	mi.set_meta("tuft_at", rows.map(func(r: Array) -> Vector3: return (r[0] as Transform3D).origin))
	return mi


## Whether something of the model stands on the soil at `at` (the plot's own space).
static func covered(at: Vector3) -> bool:
	for r: Rect2 in CLEAR:
		if r.has_point(Vector2(at.x, at.z)):
			return true
	return false
