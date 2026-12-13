class_name TownRoad
extends RefCounted
## [a2] The surface of a town's streets and pavements (art/shaders/town_road.gdshader): dark damp
## asphalt and paving that shows the clean-up (a dusty film where junk lies, dark and crisp where
## it is cleared). Looks only: nothing here has a collider.

const SHADER: String = "res://art/shaders/town_road.gdshader"
const SLAB_M := 1.3
const ROOF_M := 320  # A metre per texel around the town, with a clear rim.


## The road and pavement share one 100 KiB silhouette of the finished
## layout. Draw only the generated buildings. A park or missing water block
## must let the sky through. No readback, second camera or per-frame rebuild.
static func roof_image(layout: CityLayout) -> Image:
	var img := Image.create(ROOF_M, ROOF_M, false, Image.FORMAT_R8)
	var inside := Rect2i(1, 1, ROOF_M - 2, ROOF_M - 2)
	var center := Vector2.ONE * (ROOF_M * 0.5)
	for block: Dictionary in layout.blocks.values():
		for building: Dictionary in block["buildings"]:
			var r: Rect2 = building["rect"]
			var lo := Vector2i((r.position + center).round())
			var hi := Vector2i((r.end + center).round())
			var pixels := Rect2i(lo, hi - lo).intersection(inside)
			if pixels.has_area():
				var height := minf(float(building["floors"]) * CityView.FLOOR_H, 127.5)
				img.fill_rect(pixels, Color(height / 127.5, 0, 0))
	return img


static func bind_roofs(m: ShaderMaterial, roofs: Texture2D) -> void:
	m.set_shader_parameter("town_roofs", roofs)
	m.set_shader_parameter("mirror_roofs", Settings.quality >= Settings.Quality.HIGH)
	m.set_meta("has_roofs", true)



## The asphalt (paving = false) or the pavement slabs. `cells`: the globe's SphereCells (its state
## texture drives the film), or null (previews: clean everywhere).
static func material(cells: SphereCells, state_w: int, paving: bool = false, seed_v: int = 0, surface: Node = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	# The paving shader cuts the joints where TownGreen plants its roots.
	# Use a continuous surface underneath, without a second grid of bricks.
	var id: String = "concrete_floor_worn_001" if paving else "asphalt_02"
	m.set_shader_parameter("surf_alb", AssetLib.tex(id, "diff"))
	m.set_shader_parameter("surf_nrm", AssetLib.tex(id, "nor_gl"))
	m.set_shader_parameter("tex_scale", 0.29 if paving else 0.22)
	# Cool the aggregate a little so that the light supplies the amber at dawn.
	m.set_shader_parameter("tint", Color(0.418, 0.393, 0.372) if paving else Color(0.224, 0.232, 0.25))
	m.set_shader_parameter("paving", 1.0 if paving else 0.0)
	if paving:
		var kerb := 0.5 * (CityLayout.PITCH - CityLayout.ROAD_W)
		m.set_shader_parameter("walk_ring", Vector4(CityLayout.PITCH, kerb, kerb - CityLayout.WALK_W, SLAB_M))
	m.set_shader_parameter("state_w", state_w)
	m.set_shader_parameter("pos_seed", Vector3(float(seed_v % 977), 0.0, float(seed_v % 613)))
	if cells != null:
		m.set_shader_parameter("state_tex", cells.texture)
	else:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 36.0 / 255.0, 0, 0))  # one clean cell
		m.set_shader_parameter("state_tex", ImageTexture.create_from_image(img))
	if cells or surface:
		# Unloading a town, repairing the bridge or rebuilding an old lot
		# retires the surface's sky and sweep uniforms.
		if surface == null or surface.is_inside_tree():
			CleanTrail.register(m)
		if surface:
			surface.tree_entered.connect(func() -> void: CleanTrail.register(m))
			surface.tree_exiting.connect(func() -> void: CleanTrail.extra_mats.erase(m))
	return m


## The ruined forecourt shares the street's sweep and damp film. Override just
## the concrete on this instance, leaving the cached kit and the yard alone.
static func wear_lot(gp: Node3D, cells: SphereCells, owners: PackedInt32Array, seed_v: int) -> ShaderMaterial:
	var plates := gp.get_node("Plates") as MeshInstance3D
	var mesh := plates.mesh as ArrayMesh
	for i: int in mesh.get_surface_count():
		if mesh.surface_get_name(i) != "concrete":
			continue
		var m := material(cells, SphereCells.TEX_W, true, seed_v, plates)
		m.set_shader_parameter("forecourt", true)
		m.set_shader_parameter("life_origin", Vector2(gp.position.x, gp.position.z))
		m.set_shader_parameter("court_cells", owners)
		# Same concrete, at the original scale and tone of the kit plates.
		m.set_shader_parameter("tex_scale", 0.45)
		m.set_shader_parameter("tint", Color(0.30, 0.29, 0.295))
		m.set_shader_parameter("wetness", 0.54)
		plates.set_surface_override_material(i, m)
		return m
	return null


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
