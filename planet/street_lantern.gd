extends RefCounted
## A cast-iron harbour lantern. One shared casing mesh per street batch. The six panes
## are the switched bulb itself, so they can turn on without an opaque glass shell over it.

const HEAD_Y := 3.264332
const HEIGHT := 3.870555
const SIDES := 6
const FOOT := Vector2(0.146, 3.062)  # radius, height of the bottom rim
const RIM := Vector2(0.207, 3.482)
const IRON := "paint:#355a57"
const BRASS := "paint:#bd8544"
const VERDIGRIS := "paint:#578477"
static var _enamel: ShaderMaterial


static func casing() -> ArrayMesh:
	return KitMesh.cached("harbour_lantern", _casing) as ArrayMesh


static func _casing() -> ArrayMesh:
	var b := KitMesh.Builder.new(383)
	# Keep the plinth and neck continuous even from across the square. A decimated
	# high-poly post lost pieces of both, leaving the bonnet suspended in mid-air.
	b.add(IRON, KitMesh.lathe(PackedVector3Array([
		Vector3(0.152, 0.0, 0), Vector3(0.152, 0.075, 1), Vector3(0.121, 0.102, 1),
		Vector3(0.108, 0.161, 0), Vector3(0.093, 0.57, 0), Vector3(0.096, 0.66, 1),
		Vector3(0.058, 0.737, 0), Vector3(0.045, 0.82, 0), Vector3(0.037, 2.66, 0),
		Vector3(0.064, 2.74, 1), Vector3(0.041, 2.82, 0), Vector3(0.031, 2.97, 0),
		Vector3(0.10, 3.04, 0)
	]), 10))
	b.box(VERDIGRIS, Vector3(0.11, 0.25, 0.027), KitMesh.xf(Vector3(0, 0.36, 0.096)), 0.008)
	b.rod(BRASS, Vector3(0, 0.44, 0.101), Vector3(0, 0.44, 0.12), 0.012, 5)
	for band: Vector3 in [Vector3(0.111, 0.16, 0.03), Vector3(0.101, 0.61, 0.038), Vector3(0.068, 2.72, 0.053)]:
		# A pressed ring only needs the two lips and the outside face.
		b.add(BRASS, KitMesh.lathe(PackedVector3Array([
			Vector3(band.x * 0.8, 0, 0), Vector3(band.x, 0, 1),
			Vector3(band.x, band.z, 1), Vector3(band.x * 0.8, band.z, 0)
		]), 10), KitMesh.xf(Vector3.UP * band.y))
	# Six rails meet the turned base and the rolled lip of the weather hood.
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([
		Vector3(0, 3.025, 0), Vector3(0.158, 3.025, 1), Vector3(0.16, FOOT.y, 1), Vector3(0, FOOT.y, 0)
	]), SIDES))
	for i: int in SIDES:
		var angle := TAU * i / SIDES
		var ray := Vector3(cos(angle), 0.0, sin(angle))
		var lower := ray * FOOT.x + Vector3.UP * FOOT.y
		b.rod(IRON, lower - Vector3.UP * 0.01, ray * RIM.x + Vector3.UP * RIM.y, 0.014, 5)
		if i % 2 == 0:
			b.rod(IRON, Vector3.UP * 2.78, lower - Vector3.UP * 0.031, 0.012, 5)
	b.add(VERDIGRIS, KitMesh.lathe(PackedVector3Array([
		Vector3(0, RIM.y - 0.01, 0), Vector3(0.25, RIM.y - 0.01, 1), Vector3(0.25, 3.512, 1),
		Vector3(0.188, 3.539, 0), Vector3(0.09, 3.654, 0), Vector3(0.076, 3.704, 1), Vector3(0, 3.704, 0)
	]), SIDES))
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([
		Vector3(0.046, 3.70, 0), Vector3(0.023, 3.744, 0), Vector3(0.046, 3.792, 1), Vector3(0, HEIGHT, 0)
	]), 8))
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([
		Vector3(0.19, RIM.y - 0.018, 0), Vector3(0.217, RIM.y - 0.018, 1), Vector3(0.217, RIM.y, 1)
	]), SIDES))
	var mesh := b.commit()
	mesh.surface_set_material(0, enamel())
	return mesh


static func enamel() -> ShaderMaterial:
	if _enamel:
		return _enamel
	# The thin rails carry edge wear along their full length. Leave some
	# enamel on the brasswork so it reads in the shade of the hood.
	_enamel = KitMat.opens(KitMat.paint_vc()).duplicate() as ShaderMaterial
	_enamel.set_shader_parameter("edge_wear", 0.31)
	_enamel.set_shader_parameter("paint_metallic", 0.22)
	_enamel.set_shader_parameter("paint_roughness", 0.36)
	_enamel.set_shader_parameter("paint_normal_strength", 0.09)
	return _enamel


static func panes() -> ArrayMesh:
	return KitMesh.cached("harbour_glass", _panes) as ArrayMesh


static func _panes() -> ArrayMesh:
	# Flat panes meet at the upright ribs. A local UV per face keeps the
	# grime at the perimeter and gives each pane a separate sky reflection.
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for j: int in SIDES:
		var first := vertices.size()
		for corner: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.RIGHT]:
			var edge := FOOT.lerp(RIM, corner.y)
			var angle := (j + corner.x) * TAU / SIDES
			vertices.append(Vector3(cos(angle), 0, sin(angle)) * (edge.x - 0.004) + Vector3.UP * (edge.y - HEAD_Y))
			uv.append(corner)
		var normal := (vertices[first + 1] - vertices[first]).cross(vertices[first + 2] - vertices[first]).normalized()
		for i: int in 4:
			normals.append(normal)
		for i: int in [0, 2, 1, 0, 3, 2]:
			indices.append(first + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
