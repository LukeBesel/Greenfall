extends CleanMark
## 70%, Slag Dunes, slip No. 7: the Sifters raked the slag by themselves. From the ground it is furrows, forty
## metres of them; from the rocket, and from the balloon at 90%, it is a sandwich with four bites out of it.
## Only possible because the ground there is clean.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const PIC: Shader = preload("res://planet/planets/ochre/marks/marks_late_rake.gdshader")
const AT := Vector2(-20.0, -47.0)     # clear of the spot where Sam's photograph is taken again
const YAW: float = 0.0
const SIZE := Vector2(42.0, 25.0)
const LIFT: float = 0.06
const RAKE := Vector3(18.5, 0.0, -11.5)

var _xf: Transform3D
var _mat: ShaderMaterial


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "field", on_ground(AT.x, AT.y, YAW), SIZE * 0.5)


func stand() -> void:
	_xf = on_ground(AT.x, AT.y, YAW)
	var mi := MeshInstance3D.new()
	mi.mesh = _drape()
	_mat = picture_mat()
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(mi, _xf)
	put(P.kit(40, _rake), ground_xf((_xf * RAKE).normalized(), _xf.basis.z))


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


## The furrows are drawn across the field as if the last rake had just gone over it.
func play() -> void:
	_mat.set_shader_parameter("done", 0.0)
	P.sound("oc_rake", "whoosh", _xf * Vector3(-SIZE.x * 0.4, 0, 0), 0.6, -12.0)
	var tw := create_tween()
	tw.tween_property(_mat, "shader_parameter/done", 1.0, 7.0)
	await tw.finished


## Only the contour needs ground samples. The furrows themselves are in the shader.
func _drape() -> ArrayMesh:
	var nx: int = ceili(SIZE.x * 0.5)
	var nz: int = ceili(SIZE.y * 0.5)
	var inv: Transform3D = _xf.affine_inverse()
	var pts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for j: int in nz + 1:
		for i: int in nx + 1:
			var uv := Vector2(float(i) / nx, float(j) / nz)
			var q: Vector3 = _xf * Vector3((uv.x - 0.5) * SIZE.x, 0, (uv.y - 0.5) * SIZE.y)
			pts.append(inv * ground_xf(q.normalized(), _xf.basis.z).origin + Vector3(0, LIFT, 0))
			uvs.append(uv)
	return sheet(pts, uvs, nx, nz)


static func sheet(pts: PackedVector3Array, uvs: PackedVector2Array, nx: int, nz: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in pts.size():
		st.set_uv(uvs[k])
		st.add_vertex(pts[k])
	for j: int in nz:
		for i: int in nx:
			var a: int = j * (nx + 1) + i
			for v: int in [a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()


static func picture_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PIC
	m.set_shader_parameter("size", SIZE)
	m.set_shader_parameter("done", 1.0)
	return m


## The rake, as wide as a truck: a girder with teeth, its pole for two robots.
static func _rake(b: KitMesh.Builder) -> void:
	b.box(P.RIG, Vector3(3.6, 0.2, 0.2), P.X(Vector3(0, 0.34, 0)), 0.03)
	for k: int in 12:
		b.box("steel", Vector3(0.09, 0.4, 0.05), P.X(Vector3(-1.65 + 0.3 * k, 0.12, 0.02), Vector3(12, 0, 0)), 0.01)
	b.rod(P.PLANK, Vector3(0, 0.36, 0.05), Vector3(0, 1.35, 3.4), 0.07, 8)
	b.rod("dark_steel", Vector3(-0.8, 0.36, 0), Vector3(0, 0.7, 1.2), 0.035, 6)
	b.rod("dark_steel", Vector3(0.8, 0.36, 0), Vector3(0, 0.7, 1.2), 0.035, 6)
	b.rod(P.PLANK, Vector3(-0.7, 1.3, 3.2), Vector3(0.7, 1.3, 3.2), 0.05, 8)
	b.rod(P.PLANK_DARK, Vector3(0, 0, 3.1), Vector3(0, 1.24, 3.05), 0.05, 6)


static func bench(_what: String) -> Array[Node3D]:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = SIZE
	mi.mesh = p
	mi.position.y = 0.05
	mi.material_override = picture_mat()
	n.add_child(mi)
	var r: MeshInstance3D = P.kit(40, _rake)
	r.position = RAKE
	n.add_child(r)
	return [n]
