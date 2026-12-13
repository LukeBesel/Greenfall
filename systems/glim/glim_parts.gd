extends RefCounted
## Each group of small cast, sewn or painted pieces bakes to one draw.
## Coordinates are relative to Juno's radius. The face looks down -Z.

var parts: Array = []


func add(mesh: Mesh, colour: Color, at: Vector3, rotation := Vector3.ZERO, radii := Vector3.ONE) -> void:
	var axes := Basis.from_euler(rotation * (PI / 180.0)) * Basis.from_scale(radii)
	parts.append(ProcMesh.part(mesh, Transform3D(axes, at), colour))


func oval(c: Color, at: Vector3, radii: Vector3, rot := Vector3.ZERO, n := 12) -> void:
	add(ProcMesh.sphere(1.0, n, maxi(3, n >> 1)), c, at, rot, radii)


func disc(c: Color, at: Vector3, top: float, bottom: float, height: float, rot := Vector3.ZERO, n := 24) -> void:
	add(ProcMesh.cyl(top, bottom, height, n), c, at, rot)


func ring(c: Color, at: Vector3, radius: float, width: float, rot := Vector3.ZERO, n := 24) -> void:
	add(ProcMesh.torus(radius - width, radius + width, n, 6), c, at, rot)


func thread(c: Color, a: Vector3, b: Vector3, width: float, n := 6) -> void:
	var d := b - a
	var axes := Basis(Quaternion(Vector3.UP, d.normalized()))
	parts.append(ProcMesh.part(ProcMesh.cyl(width, width, d.length() + width * 0.45, n), Transform3D(axes, (a + b) * 0.5), c))


func bake() -> ArrayMesh:
	var mesh := ProcMesh.merge(parts)
	parts.clear()
	return mesh


static func show_mesh(parent: Node3D, label: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = label
	m.mesh = mesh
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m
