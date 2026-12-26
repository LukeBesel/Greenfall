class_name SphereWater
extends Node3D
## [orbD] Lake surfaces on the walkable globe: a hex of water over every water cell in the
## streamer's near ring (the ground there sits SphereTerrain.water_drop low, its bed), built from
## the grid's shared corners so neighbouring water cells meet without seams, a little below the
## land. murky -> clear as the cell is cleaned (sphere_water.gdshader, the flat lakes' look).
## Freed when a cell leaves the ring; the far shell shows lakes from afar.
## As on the flat (water/water_view.gd): fish jump in clear lake cells (a few per cell, each
## jumping now and then with a splash), and cleaning a lake cell Lumi can see plays the lake-clear
## moment (chime, whoosh, a little shake, Wren's line) and stocks it.

const BELOW_LAND: float = 0.25  # [v1world] was 0.12: the chunk bank (sphere_chunk_job._wetness) crosses this inside the cell
const RIPPLE_FAR: Array[float] = [100.0, 250.0, 400.0, 400.0]  # [v5load] metres, Low .. Ultra (sphere_water.gdshader)
const FISH_PER_CELL: int = 3
const FISH_SPREAD: float = 5.0  # jump starts within this far of the cell centre (10 m cells)

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var _mat: ShaderMaterial
var _quality: int = -1
var _cell: Dictionary = {}  # cell -> MeshInstance3D
var world: Node  # the slice (its wren speaks the lake line)
var _fish: Array[Dictionary] = []  # {node, cell, lake, speed, phase, a, b, splashed}; a/b in the lake's frame
var _fish_mesh: Mesh
var _fish_mat: StandardMaterial3D


func setup_globe(g: Node) -> void:
	grid = g.get("grid")
	terrain = g.get("terrain")
	cells = g.get("cells")
	_mat = ShaderMaterial.new()
	_apply_quality(Settings.quality)
	globe_ref = g  # [v4world] its streamer's ground materials get the sky too (far water)
	var st: SphereStreamer = g.get("streamer")
	if st:
		st.near_changed.connect(_on_near)
		# The streamer may have settled before a landing or Continue. New
		# rings arrive by signal, but the current one is already available.
		_on_near(st.near_cells(), PackedInt32Array())
	cells.cell_changed.connect(func(c: int) -> void:
		if _cell.has(c):
			_tint(c))
	EventBus.hex_cleaned.connect(_on_clean)
	EventBus.research_completed.connect(_on_research)

	# [water] life: junk afloat on polluted cells; reeds, lily pads and shore rocks on clean shallows
	# (planet/sites/water_life.gd; it follows the same near ring and frees with these cells).
	var life := WaterLife.new()
	life.name = "WaterLife"
	add_child(life)
	life.setup(self, g)


func _on_near(added: PackedInt32Array, removed: PackedInt32Array) -> void:
	for c: int in removed:
		if _cell.has(c):
			(_cell[c] as Node).queue_free()
			_cell.erase(c)
			_clar.erase(c)
			_clar_fly.erase(c)
			_fish = _fish.filter(func(f: Dictionary) -> bool: return int(f["cell"]) != c)
	var h: int = Hitch.t()
	for c: int in added:
		if cells.state[c] == 5 and not _cell.has(c):
			_build(c)
	Hitch.mark("water cells", h)


func _build(c: int) -> void:
	var dir: Vector3 = grid.centers[c]
	var f: Basis = SphereGrid.frame(dir)
	var origin: Vector3 = dir * (terrain.R + terrain.height(dir) - BELOW_LAND)
	var xf := Transform3D(f, origin)
	var inv: Transform3D = xf.affine_inverse()
	var corners: PackedVector3Array = grid.corners(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [v4world] A fan over the corners and the edge midpoints, each vertex carrying how close the
	# shore is (COLOR.r, 1 at the waterline) and how deep the lake is there (COLOR.g); both come
	# from the point alone, so neighbouring cells agree on their shared vertices.
	var rim: Array[Vector3] = []
	for k: int in corners.size():
		var a0: Vector3 = corners[k].normalized()
		var b0: Vector3 = corners[(k + 1) % corners.size()].normalized()
		rim.append(a0)
		rim.append((a0 + b0).normalized())
	var ctr: Vector3 = inv * origin
	var pts: Array[Vector3] = []
	var cols: Array[Color] = []
	for d: Vector3 in rim:
		pts.append(inv * (d * (terrain.R + terrain.height(d) - BELOW_LAND)))
		cols.append(_shore_col(d))
	var c_col: Color = _shore_col(dir)
	# [soft-edges] a = which rim value the vertex takes (sphere_water.gdshader: 0 the centre, then
	# (k + 1) / 16), kept in the spare channel so the vertex layout stays the preheated one.
	c_col.a = 0.0
	for k: int in cols.size():
		cols[k].a = float(k + 1) / 16.0
	for k: int in pts.size():
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % pts.size()]
		var ca: Color = cols[k]
		var cb: Color = cols[(k + 1) % pts.size()]
		# Clockwise seen from above (Godot's front face): the surface was wound the other way and
		# culled from above, so only the lake bed showed (the "flat slab" of owner playtest 3 #53).
		var tri: Array = [[ctr, c_col], [a, ca], [b, cb]] if (b - ctr).cross(a - ctr).dot(Vector3.UP) > 0.0 else [[ctr, c_col], [b, cb], [a, ca]]
		for e: Array in tri:
			st.set_normal(Vector3.UP)
			st.set_color(e[1])
			st.add_vertex(e[0])
	var mi := MeshInstance3D.new()
	mi.name = "Lake%d" % c
	mi.mesh = st.commit()
	mi.material_override = _mat
	if DevHooks.has("lake-debug"):  # [v4world] dev: lake surfaces in flat red (which surface is which)
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.albedo_color = Color.RED
		mi.material_override = dm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = xf
	# [water] Ocean or lake (sphere_water.gdshader); dev: --water-sea=0..1 forces it (the ocean look on a near lake).
	mi.set_instance_shader_parameter("sea", DevHooks.get_f("water-sea", 1.0) if DevHooks.has("water-sea") else _sea_of(c))
	add_child(mi)
	_cell[c] = mi
	_tint(c, true)
	if _clear(c):
		_stock_fish(c)


## The surface as _build draws it over a cell: its middle, then the corners and edge midpoints round it.
static func fan(g: SphereGrid, land: SphereTerrain, c: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var mid: Vector3 = g.centers[c]
	out.append(mid * (land.R + land.height(mid) - BELOW_LAND))
	var rim: PackedVector3Array = g.corners(c)
	for k: int in rim.size():
		var a: Vector3 = rim[k].normalized()
		for d: Vector3 in [a, (a + rim[(k + 1) % rim.size()].normalized()).normalized()]:
			out.append(d * (land.R + land.height(d) - BELOW_LAND))
	return out


## How far from the planet's centre that surface is in direction `d`. It is flat between its points, up to
## a tenth of a metre off the land's own curve: a swimmer set by the land hung over the water.
static func fan_r(points: PackedVector3Array, d: Vector3) -> float:
	var n: int = points.size() - 1
	for k: int in n:
		var a: Vector3 = points[1 + k]
		var b: Vector3 = points[1 + (k + 1) % n]
		var side: float = signf(points[0].cross(a).dot(b))
		if points[0].cross(a).dot(d) * side >= -1e-3 and points[0].cross(b).dot(d) * side <= 1e-3:
			var up: Vector3 = (a - points[0]).cross(b - points[0])
			return points[0].dot(up) / d.dot(up)
	return points[0].length()


## [v4world] Shore and depth at a ground direction: r = 1 at the waterline fading out ~4 m onto
## the water, g = 0 at the bank to 1 about SHORE_DEEP_M out (the deep middle of a lake).
## [water] b = metres to land / SHORE_B_M (0 at the waterline): the shader's waves lapping in.
const SHORE_DEEP_M: float = 22.0
const SHORE_B_M: float = SHORE_DEEP_M + 10.0  # the search reach; sphere_water.gdshader SHORE_B_M
var _shore_cache: Dictionary = {}


func _shore_col(d: Vector3) -> Color:
	var key := Vector3i(roundi(d.x * 1.0e5), roundi(d.y * 1.0e5), roundi(d.z * 1.0e5))
	var hit: Variant = _shore_cache.get(key)
	if hit != null:
		return hit
	var land_m: float = SHORE_DEEP_M + 10.0
	for o: int in grid.cells_within(d, SHORE_DEEP_M + 10.0):
		if cells.state[o] == 5:
			continue
		# Distance to that land cell's edge, about its centre distance less its inradius.
		land_m = minf(land_m, grid.centers[o].angle_to(d) * terrain.R - _inradius())
	land_m = maxf(land_m, 0.0)
	var col := Color(1.0 - smoothstep(0.0, 4.5, land_m), smoothstep(1.5, SHORE_DEEP_M, land_m), clampf(land_m / SHORE_B_M, 0.0, 1.0), 1.0)
	if _shore_cache.size() > 20000:
		_shore_cache.clear()
	_shore_cache[key] = col
	return col


var _inr: float = -1.0


func _inradius() -> float:
	if _inr < 0.0:
		var c0: int = mini(1000, grid.cell_count() - 1)  # not one of the 12 pentagons
		var cs: PackedVector3Array = grid.corners(c0)
		var m0: Vector3 = ((cs[0].normalized() + cs[1].normalized()) * 0.5)
		_inr = m0.normalized().angle_to(grid.centers[c0]) * terrain.R
	return _inr


## [v4world] The sky the water mirrors, from the sky material (zenith, horizon, day, the sun),
## for this lake surface and the ground shader's far water, a few times a second.
var _sky_t: float = 0.0


func _sky_tick(delta: float) -> void:
	_sky_t -= delta
	if _sky_t > 0.0:
		return
	_sky_t = 0.2
	sync_sky()


## 1: this planet's lakes and seas are sheets of ice (Rime), 0: open water.
static func ice() -> float:
	return float((PlanetCfg.look(PlanetCfg.current_or("verdance")).get("ground", {}) as Dictionary).get("ice", 0.0))


## The two lower presets never request a screen or depth copy. All cells
## share one material, so an automatic step down also updates a settled lake.
func _apply_quality(preset: int) -> void:
	_quality = clampi(preset, 0, RIPPLE_FAR.size() - 1)
	var surface: Shader = load(ShaderPreheat.lake(_quality))
	if _mat.shader != surface:
		_mat.shader = surface
	_mat.set_shader_parameter("ice", ice())  # [planet-world]
	_mat.set_shader_parameter("ripple_far", DevHooks.get_f("water-ripple-far", RIPPLE_FAR[_quality]))


func sync_sky() -> void:
	if not is_inside_tree():
		return
	if _quality >= 0 and _quality != Settings.quality:
		_apply_quality(Settings.quality)
	var env: Environment = get_viewport().world_3d.environment if get_viewport() and get_viewport().world_3d else null
	var sm: ShaderMaterial = env.sky.sky_material as ShaderMaterial if env and env.sky else null
	var mats: Array[ShaderMaterial] = [_mat]
	if streamer_mats.is_empty() and globe_ref:
		var st: Object = globe_ref.get("streamer")
		if st:
			for k: String in ["material", "shell_material"]:
				var m: Variant = st.get(k)
				if m is ShaderMaterial:
					streamer_mats.append(m)
	mats.append_array(streamer_mats)
	var p: Dictionary = sky_params(sm, get_viewport().get_camera_3d())
	_sync_streets(p)
	for m: ShaderMaterial in mats:
		if m == null:
			continue
		for k2: String in p:
			m.set_shader_parameter(k2, p[k2])


## Reuse the river's five-Hz sky update for the registered street surfaces.
## Three vectors per material, independent of road length or slab count.
static func _sync_streets(p: Dictionary) -> void:
	if p.is_empty():
		return
	var hor: Vector3 = p["sky_hor"]
	var zen: Vector3 = p["sky_zen"]
	var sun: Vector3 = p["sun_dir"]
	var horizon := Color(hor.x, hor.y, hor.z, p["sky_low"])
	var zenith := Color(zen.x, zen.y, zen.z, p["sky_day"])
	var direction := Vector4(sun.x, sun.y, sun.z, p["sun_vis"])
	var surfaces := OutpostPad.loaded_decks()
	# Glazing uses the same sky as the pavement across all repair states.
	if BuildingDetail._mat:
		surfaces.append(BuildingDetail._mat)
	const Parked := preload("res://planet/street_vehicles.gd")
	if Parked._mat:
		surfaces.append(Parked._mat)
	surfaces.append_array(TownOutskirts.loaded_materials())
	for road: ShaderMaterial in CleanTrail.extra_mats:
		if road.shader and road.shader.resource_path == TownRoad.SHADER:
			if road.has_meta("has_roofs"):
				road.set_shader_parameter("mirror_roofs", Settings.quality >= Settings.Quality.HIGH)
			surfaces.append(road)
	for surface: ShaderMaterial in surfaces:
		surface.set_shader_parameter("pavement_horizon", horizon)
		surface.set_shader_parameter("pavement_zenith", zenith)
		surface.set_shader_parameter("pavement_sun", direction)


var streamer_mats: Array[ShaderMaterial] = []
var globe_ref: Node


## The water's sky uniforms from the sky shader's own (orbit_sky.gdshader: day mixes its night
## colours to its hazy day colours) and the camera's local up.
static func sky_params(sm: ShaderMaterial, cam: Camera3D) -> Dictionary:
	var out: Dictionary = {}
	if sm == null:
		return out
	var gv := func(k: String, fb: Variant) -> Variant:
		var v: Variant = sm.get_shader_parameter(k)
		return fb if v == null else v
	var day: float = float(gv.call("day", 1.0))
	var haze: float = float(gv.call("haze", 1.0))
	var zd: Color = _c(gv.call("zenith_day", Color(0.2, 0.42, 0.82)))
	var zc: Color = _c(gv.call("zenith_clear", Color(0.12, 0.38, 0.9)))
	var hd: Color = _c(gv.call("horizon_day", Color(0.74, 0.7, 0.6)))
	var hc: Color = _c(gv.call("horizon_clear", Color(0.46, 0.66, 0.95)))
	var zn: Color = _c(gv.call("zenith_night", Color(0.03, 0.05, 0.11)))
	var hn: Color = _c(gv.call("horizon_night", Color(0.09, 0.12, 0.21)))
	# [art1] The night sky as the sky shader shows it (its night lift), and the moon for its path
	# on the water: the lake mirrored a quarter of an unlifted night sky and read as a black slab.
	var lift: float = 1.0 + 0.7 * float(gv.call("night_lift", 1.0)) - 0.5 * float(gv.call("night_dark", 0.0))
	var zen: Color = (zn * lift).lerp(zc.lerp(zd, haze * 0.4), day)
	var hor: Color = (hn * lift).lerp(hc.lerp(hd, haze * 0.4), day)
	# [light] The low sun's sky, as orbit_sky.gdshader paints it: a deeper, greyer dome over a warm
	# band. The far water mirrors that band (it stayed navy under a peach horizon).
	var s1e: float = (gv.call("sun1_dir", Vector3.UP) as Vector3).normalized().dot(cam.global_position.normalized() if cam else Vector3.UP)
	var low1: float = (1.0 - smoothstep(0.0, 0.35, absf(s1e))) * smoothstep(-0.2, 0.0, s1e) * day
	zen = zen.lerp(Color(zen.r * 0.62 + 0.05, zen.g * 0.66 + 0.04, zen.b * 0.78 + 0.04), low1 * 0.75)
	hor = hor.lerp(_c(gv.call("dusk", Color(1.0, 0.52, 0.26))).lerp(Color(1.0, 0.86, 0.7), 0.55), low1 * 0.6)
	# The harbour's sheltered horizon warms below a cool blue cloud bank.
	# The same cover that veils the disc also dims its glint on the ground.
	var clear: float = (1.0 - float(gv.call("storm", 0.0))) * (1.0 - float(gv.call("rain", 0.0)))
	var harbour: float = float(gv.call("harbour_sky", 0.0)) * clear * low1
	hor = hor.lerp(Color(1.0, 0.63, 0.49), 0.35 * harbour)
	zen = zen.lerp(Color(0.22, 0.33, 0.62), 0.38 * harbour)
	out["sky_low"] = low1
	out["sky_zen"] = Vector3(zen.r, zen.g, zen.b)
	out["sky_hor"] = Vector3(hor.r, hor.g, hor.b)
	out["sky_day"] = day
	var s1: Vector3 = gv.call("sun1_dir", Vector3.UP)
	var up: Vector3 = cam.global_position.normalized() if cam else Vector3.UP
	var md: Vector3 = gv.call("moon_dir", Vector3.DOWN)
	out["moon_dir"] = md.normalized()
	out["moon_vis"] = smoothstep(-0.02, 0.1, md.normalized().dot(up)) * (1.0 - day)
	out["sun_dir"] = s1.normalized()
	out["sun_vis"] = smoothstep(-0.03, 0.12, s1.normalized().dot(up)) * clear
	var warm: float = 1.0 - smoothstep(0.05, 0.4, s1.normalized().dot(up))  # low sun: a warmer glint
	out["sun_col"] = Vector3(1.0, 0.95, 0.85).lerp(Vector3(1.0, 0.62, 0.32), warm)
	return out


static func _c(v: Variant) -> Color:
	if v is Color:
		return v
	if v is Vector3:
		return Color((v as Vector3).x, (v as Vector3).y, (v as Vector3).z)
	return Color.WHITE


## How clear water with this much junk in it looks. Lake research (Water Testing, Silt Filters, Clear
## Springs) takes part of the murk away; the rest stays until the junk is out.
const RESEARCH_SHARE: float = 0.6


static func clearness(junk: float) -> float:
	return 1.0 - junk * (1.0 - clampf(Economy.stat("lake_clarity"), 0.0, 1.0) * RESEARCH_SHARE)


## A finished lake study shows at once: every lake near Lumi eases to its new clarity.
func _on_research(_id: String) -> void:
	for c: int in _cell:
		_tint(c)


## Clarity from the cell's junk: a cleaned lake goes clear. [water] It eases there (_ease_clarity)
## so cleaning visibly clears the water; snap for a new surface.
func _tint(c: int, snap: bool = false) -> void:
	var mi: MeshInstance3D = _cell[c]
	var clear: float = clearness(cells.junk[c])
	if snap or not _clar.has(c):
		_clar[c] = clear
		_clar_fly.erase(c)
		mi.set_instance_shader_parameter("clarity", clear)
		_rim_stale(c)
		return
	var fly: Variant = _clar_fly.get(c)
	if fly == null and absf(clear - float(_clar[c])) < 0.002:
		return
	_clar_fly[c] = [clear, 0.0 if fly == null else float((fly as Array)[1])]  # keeps its speed on a retarget


## [water] The clean-up moment: each cell in flight moves its clarity toward the target as a
## critically damped spring (no overshoot, no jolt when the target moves on), stepped exactly so a
## long frame cannot overshoot: about 95% of the way in 2.4 s.
const CLEAR_EASE_W: float = 2.0
var _clar: Dictionary = {}  # cell -> the clarity its surface shows now
var _clar_fly: Dictionary = {}  # cell -> [target, speed], only cells still easing


func _ease_clarity(dt: float) -> void:
	if _clar_fly.is_empty() or dt <= 0.0:
		return
	var w: float = CLEAR_EASE_W
	var e: float = exp(-w * dt)
	for c: int in _clar_fly.keys():
		_rim_stale(c)
		var mi: MeshInstance3D = _cell.get(c)
		if mi == null or not is_instance_valid(mi):
			_clar_fly.erase(c)
			continue
		var f: Array = _clar_fly[c]
		var to: float = f[0]
		var y: float = float(_clar[c]) - to
		var v: float = f[1]
		var k: float = v + w * y
		y = (y + k * dt) * e
		v = (v - w * k * dt) * e
		if absf(y) < 0.002 and absf(v) < 0.01:
			y = 0.0
			_clar_fly.erase(c)
		else:
			_clar_fly[c] = [to, v]
		_clar[c] = to + y
		mi.set_instance_shader_parameter("clarity", to + y)


## [soft-edges] The surface shows a hex's own clarity in its middle and, toward the rim, the mean of
## the water hexes that meet there, so clean and dirty water run into each other without a straight
## edge. Both sides of an edge work out the same mean, so they always meet.
var _rims: Dictionary = {}  # cells whose rim is out of date (a set)


func _rim_stale(c: int) -> void:
	_rims[c] = true
	for k: int in grid.nbr_count[c]:
		_rims[grid.nbr[c * SphereGrid.MAX_N + k]] = true


func _flush_rims() -> void:
	if _rims.is_empty():
		return
	for c: int in _rims:
		var mi: MeshInstance3D = _cell.get(c)
		if mi == null or not is_instance_valid(mi):
			continue
		var r: PackedFloat32Array = _rim_of(c)
		mi.set_instance_shader_parameter("rim_a", Vector4(r[0], r[1], r[2], r[3]))
		mi.set_instance_shader_parameter("rim_b", Vector4(r[4], r[5], r[6], r[7]))
		mi.set_instance_shader_parameter("rim_c", Vector4(r[8], r[9], r[10], r[11]))
	_rims.clear()


## The clarity at the vertices round a cell, in _build's order: corner k (between neighbours k and
## k + 1), then the middle of the edge after it (shared with neighbour k + 1 alone).
func _rim_of(c: int) -> PackedFloat32Array:
	var n: int = grid.nbr_count[c]
	var own: float = _shown(c)
	var near := PackedFloat32Array()
	for k: int in n:
		near.append(_shown(grid.nbr[c * SphereGrid.MAX_N + k]))
	var out := PackedFloat32Array()
	out.resize(12)
	for k: int in n:
		var a: float = near[k]
		var b: float = near[(k + 1) % n]
		out[2 * k] = (own + maxf(a, 0.0) + maxf(b, 0.0)) / (1.0 + float(a >= 0.0) + float(b >= 0.0))
		out[2 * k + 1] = own if b < 0.0 else (own + b) * 0.5
	return out


## The clarity a water cell shows now (past the near ring: what its junk makes of it); -1 on land.
func _shown(c: int) -> float:
	if cells.state[c] != 5:
		return -1.0
	return float(_clar[c]) if _clar.has(c) else clearness(cells.junk[c])


## [water] Ocean or lake: how big the connected body of water a cell lies in is, by a flood fill
## that stops at SEA_CELLS (the ocean has more; a full fill would walk all of it). Every cell the
## fill reaches is cached, so a body is filled about once. Sizes round the start (--lake-view
## prints them): the ocean by Garden Row ~13700 cells, the big lake by the start ~5100, then 2300,
## 1600 and smaller, so lakes up to LAKE_CELLS stay lakes (0) and SEA_CELLS and over are sea (1).
const LAKE_CELLS: int = 6000
const SEA_CELLS: int = 10000
var _sea := PackedFloat32Array()  # cell -> 0..1, -1 not filled yet


func _sea_of(c: int) -> float:
	if _sea.size() != cells.n:
		_sea.resize(cells.n)
		_sea.fill(-1.0)
	if _sea[c] >= 0.0:
		return _sea[c]
	var body: PackedInt32Array = water_body(grid, cells, c, SEA_CELLS)
	var v: float = smoothstep(float(LAKE_CELLS), float(SEA_CELLS), float(body.size()))
	for o: int in body:
		_sea[o] = v
	return v


## Water cells joined to c through water neighbours (c first), at most about `cap` of them.
## Reads the grid's neighbour table directly: neighbors() makes an array per cell.
static func water_body(g: SphereGrid, cs: SphereCells, c: int, cap: int) -> PackedInt32Array:
	var out := PackedInt32Array([c])
	var seen := PackedByteArray()
	seen.resize(cs.n)
	seen.fill(0)
	seen[c] = 1
	var i: int = 0
	while i < out.size() and out.size() < cap:
		var a: int = out[i]
		for k: int in g.nbr_count[a]:
			var o: int = g.nbr[a * SphereGrid.MAX_N + k]
			if seen[o] == 0 and cs.state[o] == 5:
				seen[o] = 1
				out.append(o)
		i += 1
	return out


func _clear(c: int) -> bool:
	return SphereCells.clean_left(cells.junk[c])  # [v2feel]


func count() -> int:
	return _cell.size()


## Fish jumping (for checks).
func fish_count() -> int:
	return _fish.size()


## The lake-clear moment (flat WaterView._on_clean), for a lake cell Lumi is near.
func _on_clean(hid: int, _pos: Vector3, _bonus: BigNum) -> void:
	if hid < 0 or hid >= cells.n or cells.state[hid] != 5 or not _cell.has(hid):
		return
	if BeepGate.take("lake_clear", 20.0):  # [v4calm] item 50: water bots clear many lake hexes in a row
		Audio.play("chime", 0.6, -6.0)
		Audio.play("whoosh", 0.4, -10.0)
	var wren: Variant = world.get("wren") if world else null
	if wren is Wren and Once.take("wren_lake_clear"):  # [v4calm] item 45: once per save, not per lake hex
		(wren as Wren).line_started.emit(tr("Lumi, I can see the bottom of the lake. Something is moving down there."), 1)
	if not _fish.any(func(f: Dictionary) -> bool: return int(f["cell"]) == hid):
		_stock_fish(hid)


func _stock_fish(c: int) -> void:
	if ice() > 0.5:
		return  # nothing jumps through a sheet of ice
	if _fish_mesh == null:
		_fish_mesh = ProcMesh.capsule(0.05, 0.28)
		_fish_mat = StandardMaterial3D.new()
		_fish_mat.albedo_color = Color(0.75, 0.78, 0.8)
		_fish_mat.metallic = 0.6
		_fish_mat.roughness = 0.3
	var lake: MeshInstance3D = _cell[c]
	for i: int in FISH_PER_CELL:
		var n := MeshInstance3D.new()
		n.mesh = _fish_mesh
		n.material_override = _fish_mat
		n.visible = false
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lake.add_child(n)
		var fish: Dictionary = {"node": n, "cell": c, "speed": randf_range(0.6, 1.1), "phase": randf() * 6.0}
		_new_jump(fish)
		_fish.append(fish)


func _new_jump(fish: Dictionary) -> void:
	var a := Vector3(randf_range(-FISH_SPREAD, FISH_SPREAD), 0.0, randf_range(-FISH_SPREAD, FISH_SPREAD))
	var d := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.0, 2.0)
	fish["a"] = a
	fish["b"] = a + d
	fish["splashed"] = false


func _process(_delta: float) -> void:
	_sky_tick(_delta)  # [v4world]
	_ease_clarity(_delta)  # [water]
	_flush_rims()  # [soft-edges]
	if _fish.is_empty():
		return
	var t: float = Time.get_ticks_msec() * 0.001
	for fish: Dictionary in _fish:
		var n: MeshInstance3D = fish["node"]
		if not is_instance_valid(n):
			continue
		var ph: float = fmod(t * float(fish["speed"]) + float(fish["phase"]), 6.0)
		if ph < 1.0:
			var a: Vector3 = fish["a"]
			var b: Vector3 = fish["b"]
			n.visible = true
			n.position = a.lerp(b, ph) + Vector3(0, sin(ph * PI) * 0.9, 0)
			n.rotation = Vector3(0, atan2(b.x - a.x, b.z - a.z), cos(ph * PI) * 1.2)
			if ph >= 0.97 and not bool(fish.get("splashed", false)):
				fish["splashed"] = true
				var lake: Node3D = n.get_parent()
				Vfx.burst("soil", lake.global_transform * (b + Vector3(0, 0.1, 0)), Color(0.7, 0.85, 1.0, 0.8), 0.4)
		else:
			n.visible = false
			if ph > 5.9:
				_new_jump(fish)


## The shore of the lake nearest the start: [where Lumi stands `back` m from the water's edge, the
## direction out over the water, the lake cell, its angle from the start]; [] if there is no lake.
static func shore_spot(g: OrbitPlanet, back: float = 4.0) -> Array:
	var from: Vector3 = g.grid.centers[g.start_cell()].normalized()
	var best: int = -1
	var best_land: int = -1
	var bd: float = INF
	for c: int in g.grid.cells_within(from, 900.0):
		if g.cells.state[c] != 5 or g.cells.has_flag(c, SphereCells.F_SITE) or g.grid.centers[c].angle_to(from) * g.terrain.R < 60.0:
			continue  # not the wet cells under the pad
		var wet_n: int = 0
		for o: int in g.grid.neighbors(c):
			wet_n += 1 if g.cells.state[o] == 5 else 0
		if wet_n < 4:
			continue  # the edge of open water, not a puddle cell
		for o2: int in g.grid.neighbors(c):
			if g.cells.state[o2] == 5 or g.cells.has_flag(o2, SphereCells.F_SITE):
				continue
			var d: float = g.grid.centers[o2].angle_to(from)
			if d < bd:
				bd = d
				best = c
				best_land = o2
	if best < 0:
		return []
	var wc: Vector3 = g.grid.centers[best]
	var lc: Vector3 = g.grid.centers[best_land]
	var up: Vector3 = lc.normalized()
	var to_w: Vector3 = (wc - lc)
	to_w = (to_w - up * to_w.dot(up)).normalized()
	var at: Vector3 = g.terrain.ground((lc * g.terrain.R - to_w * back).normalized())
	return [at, to_w, best, bd]


## [v4world] Dev: --lake-view[=back_m] puts Lumi on the shore of the lake nearest the start, back_m
## (default 4) from the water's edge, facing out over it (water look renders: owner playtest 3 #53;
## add --lake-view-high[=40] for a camera that many metres up, --lake-clean for cleaned lakes).
static func dev_view(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var patch: Patch = null
	for k: int in 600:  # until Lumi is placed (the scene builds over many frames)
		await tree.process_frame
		patch = so.w.get("patch") as Patch
		if patch and patch.is_inside_tree() and patch.global_position.length() > 1.0:
			break
	await tree.create_timer(2.0).timeout
	var g: OrbitPlanet = so.globe
	if patch == null:
		print("[lake-view] no Lumi")
		return
	var from: Vector3 = g.grid.centers[g.start_cell()].normalized()
	if DevHooks.has("lake-clean"):  # every lake round the start cleaned (the clear look)
		for c0: int in g.grid.cells_within(from, 900.0):
			if g.cells.state[c0] == 5:
				g.cells.set_junk(c0, 0.0)
		g.cells.flush()
	var spot: Array = shore_spot(g, DevHooks.get_f("lake-view", 4.0))
	if spot.is_empty():
		print("[lake-view] no lake near the start")
		return
	var at: Vector3 = spot[0]
	var to_w: Vector3 = spot[1]
	var up: Vector3 = at.normalized()
	var best: int = spot[2]
	var bd: float = spot[3]
	patch.place_on_sphere(at, to_w)
	so.cam.reset_frame(to_w)
	so.cam.snap()
	if DevHooks.has("lake-view-high"):  # a free camera H m up over the shore, looking out over the lake
		var hh: float = DevHooks.get_f("lake-view-high", 40.0)
		var hc := Camera3D.new()
		hc.name = "LakeViewCam"
		hc.far = 4000.0
		so.w.add_child(hc)
		var eye: Vector3 = at + up * hh - to_w * hh * 0.5
		hc.look_at_from_position(eye, at + to_w * hh * 1.4, up)
		hc.current = true
	print("[lake-view] Lumi on the shore of lake cell %d, %.0f m from the start, facing the water" % [best, bd * g.terrain.R])
	# [water] The sizes of the water bodies round the start (how SphereWater tells ocean from lake).
	var seen: Dictionary = {}
	var sizes: Array[int] = []
	for c1: int in g.grid.cells_within(from, 2500.0):
		if g.cells.state[c1] == 5 and not seen.has(c1):
			var body: PackedInt32Array = water_body(g.grid, g.cells, c1, 20000)
			for o: int in body:
				seen[o] = true
			sizes.append(body.size())
	sizes.sort()
	sizes.reverse()
	var t0: int = Time.get_ticks_usec()
	var cap_n: int = water_body(g.grid, g.cells, best, SEA_CELLS).size()
	print("[lake-view] water bodies within 2.5 km (cells): %s; this lake %d (a capped fill: %d cells in %d us)" % [str(sizes.slice(0, 12)), water_body(g.grid, g.cells, best, 20000).size(), cap_n, Time.get_ticks_usec() - t0])
