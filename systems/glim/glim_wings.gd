extends Node3D
## Glim's two articulated wing assemblies, built once when a design changes.
## Dimensions use the shell radius. Both sides share the same meshes and paint.

var design: String
var _hinges: Array[Node3D] = []
var _parts: Dictionary = {}
var _shell: Material
var _copper: Material
var _lamp: Material
var _rim: StandardMaterial3D


func build(id: String, shell: Material, copper: Material, lamp: Material) -> void:
	design = id
	if id == "lantern":
		return
	_shell = shell
	_copper = copper
	_lamp = lamp
	_rim = StandardMaterial3D.new()
	_rim.albedo_color = Color(0.095, 0.14, 0.17)
	_rim.metallic = 0.42
	_rim.roughness = 0.33
	# The pivot sits just behind the copper ear cap, clear of any hat.
	_part(_rim, ProcMesh.cyl(0.19, 0.19, 0.18), Vector3.ZERO, Vector3(90, 0, 0))
	_part(_copper, ProcMesh.cyl(0.14, 0.14, 0.22), Vector3.ZERO, Vector3(90, 0, 0))
	_part(_lamp, ProcMesh.cyl(0.075, 0.075, 0.24), Vector3.ZERO, Vector3(90, 0, 0))
	match id:
		"bumble":
			# Two rounded wing covers, each with a small lit window.
			_petal(Vector3(0.84, 1.04, 0.30), 0.31, _copper, _shell)
			_petal(Vector3(0.92, 0.16, 0.56), 0.24, _copper, _shell)
		"leafwing":
			_blade(Vector3(1.32, 0.97, 0.48), 0.40, 0.16)
			_blade(Vector3(0.93, -0.44, 0.44), 0.24, 0.10)
		"manta":
			_blade(Vector3(1.79, 0.25, 0.94), 0.54, -0.32)
			_blade(Vector3(0.74, -0.41, 1.18), 0.24, -0.15)
		"sunbird":
			for i: int in 3:
				_blade(Vector3(1.67 - 0.19 * i, 0.90 - 0.56 * i, 0.32 + 0.28 * i), 0.24, -0.11)
		"moon_moth":
			_petal(Vector3(1.28, 1.46, 0.27), 0.51, _rim, _shell)
			_petal(Vector3(1.07, -0.42, 0.45), 0.39, _rim, _copper)
			_blade(Vector3(0.91, -1.00, 0.83), 0.13, 0.08)
	# Mirror at the pivot, keeping a right-handed basis on each animated joint.
	for side: float in [-1.0, 1.0]:
		var joint := Node3D.new()
		joint.position = Vector3(side * 1.02, 0.18, 0.12)
		add_child(joint)
		_hinges.append(joint)
	for mat: Material in _parts:
		var mesh := ProcMesh.merge(_parts[mat])
		for joint: Node3D in _hinges:
			var piece := MeshInstance3D.new()
			piece.mesh = mesh
			piece.material_override = mat
			piece.scale.x = signf(joint.position.x)
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			joint.add_child(piece)
	_parts.clear()


func _part(mat: Material, mesh: Mesh, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	if not _parts.has(mat):
		_parts[mat] = []
	_parts[mat].append(ProcMesh.part(mesh, ProcMesh.xf(pos, rot)))


## A convex cover and a lamp on both faces, so the pattern shows while following Lumi.
func _petal(tip: Vector3, width: float, edge: Material, fill: Material) -> void:
	var length := tip.length()
	var x := tip.normalized()
	var y := Vector3.BACK.cross(x).normalized()
	var z := x.cross(y)
	var axes := Basis(x, y, z)
	var add_oval := func(mat: Material, centre: Vector3, radii: Vector3) -> void:
		if not _parts.has(mat):
			_parts[mat] = []
		var basis := axes * Basis.from_scale(radii)
		_parts[mat].append(ProcMesh.part(ProcMesh.sphere(1.0, 16, 8), Transform3D(basis, centre)))
	add_oval.call(edge, tip * 0.52, Vector3(length * 0.50, width, 0.085))
	add_oval.call(fill, tip * 0.52, Vector3(length * 0.45, width * 0.84, 0.11))
	add_oval.call(_rim, tip * 0.67, Vector3(width * 0.65, width * 0.60, 0.135))
	add_oval.call(_lamp, tip * 0.67, Vector3(width * 0.43, width * 0.38, 0.15))


## A tapered, cambered blade with a copper leading edge and a luminous vein.
## Each cross section spans the front and the back, with a rounded central ridge.
func _blade(tip: Vector3, width: float, bow: float) -> void:
	var across := Vector3(0, 0.85, 0.52).slide(tip.normalized()).normalized()
	var normal := tip.normalized().cross(across)
	var pieces := [_copper, _shell, _lamp, _shell, _rim]
	var cuts := [-1.0, -0.80, -0.09, 0.09, 0.81, 1.0]
	for strip: int in pieces.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for face: float in [-1.0, 1.0]:
			for i: int in 13:
				var t := float(i) / 12.0
				var shape := pow(sin(t * PI), 0.68)
				var centre := tip * t + across * bow * sin(t * PI)
				for j: int in 2:
					var s := float(cuts[strip + j])
					var depth := face * (1.0 - s * s) * 0.092
					st.add_vertex(centre + shape * (across * width * s + normal * depth))
				if i == 0:
					continue
				var a := (0 if face < 0 else 26) + (i - 1) * 2
				if face < 0:
					for k: int in [0, 2, 1, 1, 2, 3]:
						st.add_index(a + k)
				else:
					for k: int in [0, 1, 2, 1, 3, 2]:
						st.add_index(a + k)
		st.generate_normals()
		_part(pieces[strip], st.commit(), Vector3.ZERO)


func pose(t: float, speed: float, scan: float, joy: float, bank: float, still: bool) -> void:
	var rate := 14.0 if design == "bumble" else (2.7 if design == "manta" else 4.4)
	var stroke := sin(t * rate) * (0.10 + speed * 0.09 + scan * 0.17)
	for h: Node3D in _hinges:
		var side := signf(h.position.x)
		var lift := stroke + joy * 0.28 + scan * 0.13
		var sweep := speed * 0.20 + cos(t * rate) * 0.06
		h.rotation = Vector3.ZERO if still else Vector3(stroke * 0.45, -side * sweep, side * lift + bank * 0.55)
