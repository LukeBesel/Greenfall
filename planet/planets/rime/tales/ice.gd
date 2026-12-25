extends Node3D
## A sheet of clear, level ice with a bank of snow round it, for a chapter to play on (tale.gd ice()).
## It lies a little above the highest ground under it, so its own frame is a flat floor: x and z in
## metres from the middle, y = 0 the ice. The bank is low enough to walk over anywhere. Trash that lay
## there is swept off, and none is laid again.

const POOL := preload("res://planet/planets/rime/rime_pool.gdshader")
const LIP_M: float = 0.32       # the bank's crest above the ice
const BANK_M: float = 1.5       # from the ice's edge to the crest
const FALL: float = 2.4         # the bank's outer side: metres out for each metre down
const RING: int = 72
const NEAR_M: float = 72.0      # nearest and furthest from a base's middle
const FAR_M: float = 250.0
const APART_M: float = 12.0
const CLEAR_M: float = 3.0       # past the crest: no trash and no wild plants

var radius: float = 20.0
var sheet: MeshInstance3D       # its material: rime_pool.gdshader with lake_ice

var _tale: Node3D


## The flattest free ground near a base: off the pipe and its trail, off water, clear of buildings and
## of the ices already placed ({name: [x, y, z, radius]}). The same for the same ground.
static func find_place(tale: Node3D, site: int, r_m: float, taken: Dictionary) -> Vector3:
	var hub: Vector3 = tale.hubs[site]
	var f: Basis = SphereGrid.frame(hub)
	var R: float = tale.terrain.R
	var best: Vector3 = Vector3.ZERO
	var best_cost: float = INF
	for ring: int in 8:
		var m: float = lerpf(NEAR_M + r_m, FAR_M, ring / 7.0)
		for k: int in 24:
			var a: float = TAU * (k + 0.5 * (ring % 2)) / 24.0
			var dir: Vector3 = (hub + (f.x * cos(a) + f.z * sin(a)) * m / R).normalized()
			var cost: float = _cost(tale, dir, r_m, taken)
			if cost < INF:
				cost += m * 0.012  # near the base is better than a little flatter
				if cost < best_cost:
					best_cost = cost
					best = dir
	if best == Vector3.ZERO:  # no free ground at all: the pad's far side, whatever lies there
		push_warning("[rime-tale] no free ground for an ice of %.0f m at base %d" % [r_m, site])
		best = (hub + f.x * (NEAR_M + r_m) / R).normalized()
	return best


static func _cost(tale: Node3D, dir: Vector3, r_m: float, taken: Dictionary) -> float:
	var R: float = tale.terrain.R
	for p: Array in taken.values():
		if Vector3(p[0], p[1], p[2]).angle_to(dir) * R < r_m + float(p[3]) + APART_M:
			return INF
	var f: Basis = SphereGrid.frame(dir)
	var lo: float = INF
	var hi: float = -INF
	for ring: int in 4:
		for k: int in (1 if ring == 0 else 10):
			var a: float = TAU * k / 10.0
			var d: Vector3 = (dir + (f.x * cos(a) + f.z * sin(a)) * (r_m + 5.0) * ring / 3.0 / R).normalized()
			if bool(tale.land.call("_wet", d)) or (tale.keep_out != null and tale.keep_out.in_building(d) and not _by_scatter(tale, d)):
				return INF
			var h: float = tale.terrain.height(d)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if bool(tale.land.call("line_near", dir, r_m + 9.0)):
		return INF
	return hi - lo


## What the open ice itself scattered there (spires, sledges) makes way: clear_disc().
static func _by_scatter(tale: Node3D, d: Vector3) -> bool:
	return tale.land.call("_hub_m", d) > 135.0


func lay(tale: Node3D, dir: Vector3, r_m: float) -> void:
	_tale = tale
	radius = r_m
	var f: Basis = SphereGrid.frame(dir)
	var R: float = tale.terrain.R
	# The flat floor must clear the ground everywhere under it, also where the round planet rises to it.
	var plane: float = -INF
	for ring: int in 9:
		for k: int in (1 if ring == 0 else 24):
			var a: float = TAU * k / 24.0
			var d: Vector3 = (dir + (f.x * cos(a) + f.z * sin(a)) * (r_m + BANK_M) * ring / 8.0 / R).normalized()
			plane = maxf(plane, tale.terrain.ground(d).dot(dir))
	global_transform = Transform3D(f, dir * (plane + 0.1))
	_make_sheet()
	_make_bank()
	_sweep(dir)
	_clear_plants()
	add_to_group("rime_sheet")  # no marks in the snow on it (rime_trails.gd)


## A place on the ice in the world.
func at(q: Vector2, y: float = 0.0) -> Vector3:
	return global_transform * Vector3(q.x, y, q.y)


## Where something in the world is on the ice.
func on(p: Vector3) -> Vector2:
	var l: Vector3 = global_transform.affine_inverse() * p
	return Vector2(l.x, l.z)


func holds(p: Vector3, margin: float = 0.0) -> bool:
	return on(p).length() < radius - margin and absf((global_transform.affine_inverse() * p).y) < 4.0


## Wild plants keep off the ice and its bank (CellVerdure.keep_ground asks): the ground under it counts
## as clean once it is swept, and grass, bushes and pines grew up through the sheet.
func grows_at(p: Vector3) -> bool:
	return absf(p.y) > 40.0 or Vector2(p.x, p.z).length() > radius + BANK_M + CLEAR_M


## A saved ice can be laid while the world still goes up, before it has its plants: asked again then.
func _clear_plants(tries: int = 20) -> void:
	var world: Variant = _tale.get("world") if is_instance_valid(_tale) else null
	if not is_instance_valid(world):
		return
	var cv := (world as Node).get_node_or_null("CellVerdure") as CellVerdure
	if cv != null:
		cv.keep_ground(self, global_position, radius + BANK_M + CLEAR_M)
	elif tries > 0 and is_inside_tree():
		get_tree().create_timer(1.5).timeout.connect(_clear_plants.bind(tries - 1))


func _make_sheet() -> void:
	var disc := CylinderMesh.new()  # the shader reads the unit cylinder: radius 0.5
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.02
	disc.radial_segments = RING
	disc.rings = 0
	var mat := ShaderMaterial.new()
	mat.shader = POOL
	mat.set_shader_parameter("lake_ice", true)
	mat.set_shader_parameter("frost_from", 0.86)
	mat.set_shader_parameter("frozen_rough", 0.2)
	mat.set_shader_parameter("frozen_spec", 0.5)
	sheet = MeshInstance3D.new()
	sheet.name = "Sheet"
	sheet.mesh = disc
	sheet.material_override = mat
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	sheet.position.y = -0.01
	add_child(sheet)
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius + BANK_M
	cyl.height = 1.0
	shape.shape = cyl
	shape.position.y = -0.5
	body.add_child(shape)
	add_child(body)


## The snow bank: up from the ice, over a soft crest, down to the ground outside.
func _make_bank() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = int(global_position.x * 7.0)
	noise.frequency = 0.11
	var rows: Array[PackedVector3Array] = []
	for row: int in 5:
		rows.append(PackedVector3Array())
	for k: int in RING + 1:
		var a: float = TAU * (k % RING) / RING
		var out := Vector2(cos(a), sin(a))
		var n: float = noise.get_noise_2dv(out * radius)
		var lip: float = LIP_M * (1.0 + 0.45 * n)
		var crest: float = radius + BANK_M * (1.0 + 0.3 * n)
		rows[0].append(Vector3(out.x * (radius - 0.5 + 0.3 * n), 0.004, out.y * (radius - 0.5 + 0.3 * n)))
		rows[1].append(_v(out, lerpf(radius, crest, 0.5), lip * 0.62))
		rows[2].append(_v(out, crest, lip))
		rows[3].append(_v(out, crest + 0.9, lip * 0.7))
		# down to the ground: the foot is looked for twice, further out where it lies deeper
		var foot: float = crest + 2.0
		for turn: int in 3:
			foot = crest + 0.9 + maxf(1.2, (lip * 0.7 - _ground_y(out * foot)) * FALL)
		rows[4].append(_v(out, foot, _ground_y(out * foot) - 0.25))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for row: int in 4:
		for k: int in RING:
			for v: Vector3 in [rows[row][k], rows[row + 1][k], rows[row + 1][k + 1], rows[row][k], rows[row + 1][k + 1], rows[row][k + 1]]:
				st.set_uv(Vector2(v.x, v.z) * 0.25)
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "Bank"
	mi.mesh = st.commit()
	mi.material_override = snow()
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = mi.mesh.create_trimesh_shape()
	(shape.shape as ConcavePolygonShape3D).backface_collision = true
	body.add_child(shape)
	add_child(body)


static func _v(out: Vector2, r: float, y: float) -> Vector3:
	return Vector3(out.x * r, y, out.y * r)


func _ground_y(q: Vector2) -> float:
	var dir: Vector3 = at(q).normalized()
	return (global_transform.affine_inverse() * (_tale.terrain as SphereTerrain).ground(dir)).y


static var _snow: StandardMaterial3D

## Packed snow, for banks and heaps on the ice.
static func snow() -> StandardMaterial3D:
	if _snow == null:
		_snow = StandardMaterial3D.new()
		_snow.albedo_color = Color(0.9, 0.95, 1.0)
		_snow.roughness = 0.92
		_snow.albedo_texture = AssetLib.tex("snow_02", "diff")
		_snow.normal_enabled = true
		_snow.normal_texture = AssetLib.tex("snow_02", "nor_gl")
	return _snow


## No trash under the ice or on its bank, now and later; the scattered spires there go.
func _sweep(_dir: Vector3) -> void:
	sweep_disc(_tale, name, global_transform, radius + BANK_M + CLEAR_M)


## The same for any round piece of ground, `r` metres wide from its middle; `key` names it, so that it is
## swept once in a game (an ice is laid again whenever Lumi comes back).
static func sweep_disc(tale: Node3D, key: String, place: Transform3D, r: float) -> void:
	if tale.swept.has(key):
		return
	tale.swept[key] = true
	var world: Node = tale.world
	tale.land.call("clear_disc", place.origin.normalized(), r + 2.0)
	var globe: OrbitPlanet = world.get("orbit").get("globe") as OrbitPlanet if world.get("orbit") != null else null
	if globe == null or tale.keep_out == null or globe.field == null:
		return
	# Three turned squares make a disc near enough; the bank's outside keeps its trash.
	for k: int in 3:
		tale.keep_out.add_clear_box(place.rotated_local(Vector3.UP, TAU * k / 12.0), Vector2.ONE * r * 0.86, true)
	globe.field.bare = tale.keep_out.bare_ground
	for c: int in globe.field.clear_piles_near(place.origin, r):
		globe.junk_view.piles_changed(c)
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null:
		sites.sweep_ground(place.origin, r + 2.0)
