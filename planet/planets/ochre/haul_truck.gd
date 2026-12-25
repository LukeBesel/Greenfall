class_name OchreHaulTruck
extends RefCounted
## Ochre's haul truck: the model assets/yard/haul_truck.glb (tools/yard_build/machines/haul_truck.py)
## and the plain solid Lumi and the robots meet. OchreSites.truck() puts one into a Batch; the batch
## mounts it where it is flushed. The bed's own frame is BED (BED_RUIN in ruins), for plates and plants.

const GLB: String = "res://assets/yard/haul_truck.glb"
## Full detail up to this many metres for a truck at its own size.
const NEAR_M: float = 55.0
const BED_AT := Vector3(-1.2, 3.0, 0.0)
const BED_TILT: float = -6.0
const BED_TILT_RUIN: float = -16.0


static func bed(ruined: bool) -> Transform3D:
	return ProcMesh.xf(BED_AT, Vector3(0, 0, BED_TILT_RUIN if ruined else BED_TILT))


## look: "Truck" (rig yellow), "TruckFuture" (cream) or "TruckRuin".
static func mount(parent: Node3D, xf: Transform3D, look: String) -> void:
	var root := Node3D.new()
	root.name = look
	root.transform = xf
	parent.add_child(root)
	var ruined: bool = look == "TruckRuin"
	var parts: Array[String] = [look]
	if ruined and xf.basis.y.normalized().y > 0.9:
		parts.append("Crib")  # timbers under the bare hub; a truck on its side needs none
	for part: String in parts:
		var node := YardModels.machine(root, GLB, part, NEAR_M * xf.basis.x.length())
		YardArt.set_powered(node, not ruined)
		node.set_meta("no_collide", true)
		for far: Node in node.get_children():
			far.set_meta("no_collide", true)
	root.add_child(_solid(ruined, xf.basis.y.normalized().y > 0.9))


## A few boxes and drums in the truck's shape: collision only, never drawn. On its wheels nobody
## gets in between them: Lumi fitted there, but no view of him did (the camera sat in his head).
static func _solid(ruined: bool, upright: bool = true) -> MeshInstance3D:
	var b := OchreProps.Batch.new()
	var m: Material = OchreSites.mat("dark")
	var in_bed: Transform3D = bed(ruined)
	b.box(Vector3(-0.1, 1.95, 0), Vector3(10.6, 0.7, 2.3), m)
	if upright:
		b.box(Vector3(-0.5, 0.85, 0), Vector3(10.6, 1.7, 4.2), m)
	b.box(Vector3(5.45, 2.35, 0), Vector3(0.62, 1.86, 5.2), m)
	b.box(Vector3(4.25, 3.25, 0), Vector3(2.8, 0.2, 5.44), m)
	b.box(Vector3(4.34, 4.15, 1.48), Vector3(1.75, 1.7, 1.9), m)
	b.box(Vector3(4.2, 3.7, -1.2), Vector3(2.2, 0.8, 2.6), m)
	for z: float in [-1.8, 1.85]:
		b.box(Vector3(0.2, 1.74, z), Vector3(1.8, 1.0, 1.0), m)
	b.add(OchreProps.kbox(Vector3(7.6, 0.4, 5.2)), in_bed * ProcMesh.xf(Vector3(-0.5, -0.1, 0)), m)
	for z: float in [-2.56, 2.56]:
		b.add(OchreProps.kbox(Vector3(7.6, 2.1, 0.3)), in_bed * ProcMesh.xf(Vector3(-0.2, 1.05, z)), m)
	b.add(OchreProps.kbox(Vector3(0.3, 2.8, 5.2)), in_bed * ProcMesh.xf(Vector3(3.65, 1.35, 0), Vector3(0, 0, -12.3)), m)
	if not ruined:
		b.add(OchreProps.kbox(Vector3(2.7, 0.3, 5.3)), in_bed * ProcMesh.xf(Vector3(5.2, 2.85, 0), Vector3(0, 0, 7.0)), m)
	for x: float in [-3.4, 3.6]:
		for z: float in [-1.0, 1.0]:
			if ruined and x > 0.0 and z > 0.0:
				b.box(Vector3(3.6, 0.6, 1.62), Vector3(1.1, 1.2, 1.1), m)
				continue
			var wide: float = 1.6 if x < 0.0 else 1.05
			b.add(OchreProps.kcyl(1.52, 1.52, wide, 14), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 1.55, z * (2.1 if x < 0.0 else 2.38))), m)
	var holder := Node3D.new()
	var mi: MeshInstance3D = b.flush(holder, false)[0]
	holder.remove_child(mi)
	holder.free()
	mi.name = "TruckSolid"
	if upright:  # its solid is a shell: from inside it nothing is touched (SliceOrbit.in_machine). With its wheels and a step beside them, so that he is seen
		mi.set_meta("fills", AABB(Vector3(-5.9, 0.0, -3.4), Vector3(11.8, 3.0, 6.8)))
		mi.add_to_group(&"fills_space")
	mi.layers = 0
	return mi
