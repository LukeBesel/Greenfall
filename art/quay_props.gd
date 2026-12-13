extends RefCounted
## Close details for the salvage on the landing deck. The loose boards and
## cables are part of their container's mesh, so a single sweep takes them
## with it. No extra surfaces, collision nodes or per-frame work.
##
## The kit is built in metres with +Y up and +Z facing the player. Fit each
## detail inside the existing bounds to keep the exact pickup and roll pivots.
const SHADER := preload("res://art/shaders/quay_props.gdshader")
const PROFILES := {
	"crt_monitor": 1, "pc_case": 2, "crate_parts": 3, "box_open": 4,
	"box_crushed": 5, "bottle_pet": 6, "can_crushed": 7, "paper_pile": 8,
}


static func dress(item: String, arrays: Array) -> void:
	# Alpha zero selects the baked kit atlas. On additional geometry RGB is
	# insulation or board paint, with the finish's roughness stored in alpha.
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(Color.TRANSPARENT)
	arrays[Mesh.ARRAY_COLOR] = colors
	match item:
		"box_open":
			# A pair of salvaged circuit cards projecting above the torn flaps.
			_card(arrays, KitMesh.xf(Vector3(-0.058, 0.214, -0.103), Vector3(8, 12, -9)), Color("34786e"))
			_card(arrays, KitMesh.xf(Vector3(-0.030, 0.181, -0.024), Vector3(12, 4, 11)), Color("3a5b6b"))
			_lead(arrays, PackedVector3Array([
				Vector3(0.12, 0.070, 0.102), Vector3(0.14, 0.227, 0.112),
				Vector3(0.111, 0.309, 0.116), Vector3(0.042, 0.340, 0.11),
				Vector3(-0.037, 0.313, 0.083), Vector3(-0.080, 0.247, 0.062),
				Vector3(-0.087, 0.072, 0.059)]), 0.010, Color("433b32"))
		"pc_case":
			# The side panel is missing. Hang two leads from the power supply
			# to the drive so they also show when the case lies on its side.
			for i: int in 2:
				var offset := float(i) * 0.022
				_lead(arrays, PackedVector3Array([
					Vector3(0.05, 0.345, -0.131 + offset),
					Vector3(0.073, 0.275, -0.108 + offset),
					Vector3(0.063, 0.201, -0.058 + offset),
					Vector3(0.041, 0.140, 0.003 + offset),
					Vector3(0.060, 0.090, 0.069 + offset),
					Vector3(0.040, 0.067, 0.108 + offset)]), 0.006,
					Color("c14d32") if i == 0 else Color("d8a14b"))
		"crate_parts":
			# Coiled cable sits just inside the crate's lip, touching the
			# recessed tray. Tangent ends dip into separate corners.
			var loop := PackedVector3Array([Vector3(-0.090, 0.162, -0.138)])
			for k: int in 15:
				var a := k * TAU / 10.0
				loop.append(Vector3(-0.099 * cos(a), 0.205 + 0.0024 * k, -0.02 + 0.115 * sin(a)))
			loop.append(Vector3(0.107, 0.165, 0.141))
			_lead(arrays, loop, 0.009, Color("b95134"))
		"crt_monitor":
			# A cord spills out of the rear socket and curls under the tube.
			_lead(arrays, PackedVector3Array([
				Vector3(0.04, 0.188, -0.190), Vector3(0.099, 0.090, -0.183),
				Vector3(0.162, 0.021, -0.166), Vector3(0.188, 0.011, -0.070),
				Vector3(0.179, 0.011, 0.077), Vector3(0.092, 0.011, 0.159),
				Vector3(-0.044, 0.011, 0.165), Vector3(-0.144, 0.011, 0.113),
				Vector3(-0.168, 0.011, 0.029), Vector3(-0.144, 0.011, -0.104)]), 0.009, Color("393633"))


static func _card(arrays: Array, xf: Transform3D, tint: Color) -> void:
	_block(arrays, xf, Vector3(0.155, 0.224, 0.008), tint)
	_block(arrays, xf.translated_local(Vector3(0, 0.1, 0)), Vector3(0.128, 0.014, 0.010), Color("c8a25e"))
	for x: float in [-0.040, 0.024]:
		_block(arrays, xf.translated_local(Vector3(x, 0.055, 0)), Vector3(0.038, 0.054, 0.018), Color("2c3235"))


static func _block(arrays: Array, xf: Transform3D, size: Vector3, tint: Color) -> void:
	var mesh := ProcMesh.box(size)
	var part := mesh.surface_get_arrays(0)
	_append(arrays, xf * (part[Mesh.ARRAY_VERTEX] as PackedVector3Array),
		Transform3D(xf.basis, Vector3.ZERO) * (part[Mesh.ARRAY_NORMAL] as PackedVector3Array),
		part[Mesh.ARRAY_INDEX], Color(tint, 0.56))


static func _lead(arrays: Array, path: PackedVector3Array, radius: float, tint: Color) -> void:
	var part := KitMesh.sweep(path, radius, 4)
	_append(arrays, part[KitMesh.ARR_V], part[KitMesh.ARR_N], part[KitMesh.ARR_I], Color(tint, 0.39))


static func _append(arrays: Array, vertices: PackedVector3Array, normals: PackedVector3Array,
		indices: PackedInt32Array, coat: Color) -> void:
	var base: int = arrays[Mesh.ARRAY_VERTEX].size()
	arrays[Mesh.ARRAY_VERTEX].append_array(vertices)
	arrays[Mesh.ARRAY_NORMAL].append_array(normals)
	for index: int in indices:
		arrays[Mesh.ARRAY_INDEX].append(base + index)
	for n: Vector3 in normals:
		arrays[Mesh.ARRAY_COLOR].append(coat)
		arrays[Mesh.ARRAY_TEX_UV].append(Vector2.ZERO)
		if arrays[Mesh.ARRAY_TANGENT] != null:
			var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			arrays[Mesh.ARRAY_TANGENT].append_array(PackedFloat32Array([t.x, t.y, t.z, 1.0]))
