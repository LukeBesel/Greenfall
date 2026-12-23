class_name AnvilReclaimer
extends RefCounted
## Anvil's bucket-wheel reclaimer: the model assets/yard/reclaimer.glb (tools/yard_build/machines/
## reclaimer.py) and the plain solid Lumi and the robots meet. AnvilHubs.bucket_wheel() adds one to
## a builder with add(); AnvilHubs.node() mounts it beside the builder's own mesh.

const GLB: String = "res://assets/yard/reclaimer.glb"
const META: StringName = &"reclaimers"
## Full detail up to this many metres for a machine at its own size.
const NEAR_M: float = 60.0
## The boom's hinge, and the wheel's axle along the boom.
const HINGE := Vector3(1.0, 5.8, 0.0)
const AXLE := Vector3(16.6, 0.0, -1.3)


static func add(b: KitMesh.Builder, xf: Transform3D, pitch: float) -> void:
	var list: Array = b.get_meta(META, [])
	list.append([xf, pitch])
	b.set_meta(META, list)


static func mount_all(b: KitMesh.Builder, root: Node3D, powered: bool) -> void:
	for r: Array in b.get_meta(META, []):
		_mount(root, r[0], r[1], "Ruin" if b.state == "broken" else "", powered)


static func _mount(root: Node3D, xf: Transform3D, pitch: float, look: String, powered: bool) -> void:
	var at := Node3D.new()
	at.name = "Reclaimer"
	at.transform = xf
	root.add_child(at)
	var near_m: float = NEAR_M * xf.basis.x.length()
	var boom := Node3D.new()
	boom.name = "Boom"
	boom.transform = Transform3D(Basis(Vector3.BACK, pitch), HINGE)
	at.add_child(boom)
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = AXLE
	boom.add_child(wheel)
	for p: Array in [[at, "Base"], [boom, "Boom"], [wheel, "Wheel"]]:
		var node := YardModels.machine(p[0], GLB, str(p[1]) + look, near_m)
		YardArt.set_powered(node, powered)
		node.set_meta("no_collide", true)
		for far: Node in node.get_children():
			far.set_meta("no_collide", true)
	_solid(at, boom.transform)


static func _solid(at: Node3D, boom: Transform3D) -> void:
	var b := KitMesh.Builder.new(1, {}, "repaired")
	var box := func(size: Vector3, pos: Vector3) -> void: b.box("dark_steel", size, KitMesh.xf(pos), 0.02)
	for z: float in [-2.4, 2.4]:
		box.call(Vector3(7.3, 1.25, 1.35), Vector3(0, 0.62, z))
	box.call(Vector3(4.8, 1.8, 4.6), Vector3(0, 2.1, 0))
	box.call(Vector3(7.1, 0.3, 5.5), Vector3(-0.7, 3.0, 0))
	box.call(Vector3(4.8, 3.1, 3.8), Vector3(-1.15, 4.6, 0))
	box.call(Vector3(1.6, 2.0, 1.35), Vector3(2.15, 4.1, 1.72))
	box.call(Vector3(2.9, 2.6, 2.5), Vector3(-9.6, 6.1, 0))
	b.box("dark_steel", Vector3(15.6, 1.3, 1.5), boom * KitMesh.xf(Vector3(7.8, 0, 0)), 0.02)
	b.add("dark_steel", KitMesh.bevel_cylinder(4.3, 1.4, 0.05, 20), boom * KitMesh.xf(AXLE + Vector3(0, 0, -0.7), Vector3(90, 0, 0)))
	var mi: MeshInstance3D = KitMesh.instance(b, "repaired", false)
	mi.name = "ReclaimerSolid"
	mi.layers = 0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	at.add_child(mi)
