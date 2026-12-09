class_name TownRoad
extends RefCounted
## [a2] The surface of a town's streets and pavements (art/shaders/town_road.gdshader): dark damp
## asphalt and paving that shows the clean-up (a dusty film where junk lies, dark and crisp where
## it is cleared). Looks only: nothing here has a collider.

const SHADER: String = "res://art/shaders/town_road.gdshader"


## The asphalt (paving = false) or the pavement slabs. `cells`: the globe's SphereCells (its state
## texture drives the film), or null (previews: clean everywhere).
static func material(cells: SphereCells, state_w: int, paving: bool = false, seed_v: int = 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	var id: String = "concrete_pavement" if paving else "asphalt_02"
	m.set_shader_parameter("surf_alb", AssetLib.tex(id, "diff"))
	m.set_shader_parameter("surf_nrm", AssetLib.tex(id, "nor_gl"))
	m.set_shader_parameter("tex_scale", 0.45 if paving else 0.22)
	m.set_shader_parameter("tint", Color(0.33, 0.3, 0.285) if paving else Color(0.27, 0.25, 0.235))  # warm greys (docs/ART_DIRECTION.md 2: asphalt #55453d, paving #8c7671)
	m.set_shader_parameter("paving", 1.0 if paving else 0.0)
	m.set_shader_parameter("state_w", state_w)
	m.set_shader_parameter("pos_seed", Vector3(float(seed_v % 977), 0.0, float(seed_v % 613)))
	if cells != null:
		m.set_shader_parameter("state_tex", cells.texture)
	else:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 36.0 / 255.0, 0, 0))  # one clean cell
		m.set_shader_parameter("state_tex", ImageTexture.create_from_image(img))
	CleanTrail.register(m)  # [fx] the sweep's trail shows on streets and pavements too
	return m


## A flat strip for previews: size.x across, size.y along, cut into 3 m quads.
static func strip_mesh(size: Vector2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = maxi(1, int(size.y / 3.0))
	for k: int in n:
		var z0: float = -size.y * 0.5 + size.y * float(k) / n
		var z1: float = -size.y * 0.5 + size.y * float(k + 1) / n
		quad(st, Vector3(-size.x * 0.5, 0, z0), Vector3(size.x * 0.5, 0, z0), Vector3(-size.x * 0.5, 0, z1), Vector3(size.x * 0.5, 0, z1),
			[-1.0, 1.0, -1.0, 1.0], [1.0, 1.0, 1.0, 1.0], [-1, -1, -1, -1])
	st.generate_tangents()
	return st.commit()


## One quad (a, b near edge; c, d far edge), facing up. across: UV2.y per corner; solid: COLOR.a;
## cell: owner cell per corner (-1 none).
static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, across: Array, solid: Array, cell: Array) -> void:
	var pts: Array[Vector3] = [a, b, c, d]
	var order: Array[int] = [0, 1, 2, 1, 3, 2]
	if (b - a).cross(c - a).y > 0.0:
		order = [0, 2, 1, 1, 2, 3]
	for i: int in order:
		st.set_color(Color(1, 1, 1, float(solid[i])))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(pts[i].x, pts[i].z))
		st.set_uv2(Vector2(float(cell[i]), float(across[i])))
		st.add_vertex(pts[i])
