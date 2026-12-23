extends Node3D
## Restored public green space. The street block owns the paths, cut grass and
## border flowers. Individual plants, tree pits and garden saves stay independent.

const TURF := preload("res://art/shaders/town_turf.gdshader")
const TownGardens := preload("res://planet/sites/town_gardens.gd")
const PATH_HALF := 1.2
const DOOR_CLEAR := 1.65
const VERGE_WIDTH := 0.48

class Plot:
	extends MeshInstance3D
	var beds: Array[Rect2]
	var top: float
	var court: Rect2
	var canopy: MultiMeshInstance3D
	var spread := 1.0


var site: VerdanceSite
var life: TownLife
var _ctx: Dictionary
var _queue: Array[Vector2i] = []
var _growing: Dictionary[Vector2i, Plot] = {}
var _plots: Dictionary[Vector2i, Plot] = {}
var _gardens: Dictionary[Vector2i, Node3D] = {}
var _rising: Dictionary[Vector2i, Node3D] = {}  # gardens that come up with their block's repair
var _petals: int = 0
var _garden_root: Node3D


static func attach(vs: VerdanceSite, tl: TownLife) -> Node3D:
	for nm: String in ["TownLawns", "TownGardens"]:
		var old := vs.get_node_or_null(nm)
		if old:
			old.free()
	if not tl or not vs.layout or vs.layout.wild or DevHooks.has("town-green-off"):
		return null
	var lawns: Node3D = new()
	lawns.name = "TownLawns"
	lawns.site = vs
	lawns.life = tl
	vs.add_child(lawns)
	return lawns


func _ready() -> void:
	life.settled.connect(_restore)
	life.repair_changed.connect(_changed)
	_restore()  # a site may already have settled when its decor is rebuilt


func _restore() -> void:
	for key: Vector2i in site.layout.blocks.keys() + life.edge_courts.keys():
		if life.is_repaired(key):
			_changed(key, true)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	set_process(not _queue.is_empty() or not _growing.is_empty())


func _changed(key: Vector2i, repaired: bool) -> void:
	if not repaired:
		_queue.erase(key)
		_growing.erase(key)
		if _plots.has(key):
			_plots[key].free()
			_plots.erase(key)
		if _gardens.has(key):
			_petals -= 1 if _gardens[key].has_node(^"Petals") else 0
			_gardens[key].free()
			_gardens.erase(key)
			_rising.erase(key)
	elif key != Vector2i.ZERO and not _plots.has(key) and not _gardens.has(key) and not _queue.has(key):
		_queue.append(key)
		set_process(true)


func _process(_delta: float) -> void:
	# At most one new block per frame after Continue. No polling once settled.
	if not _queue.is_empty():
		var key: Vector2i = _queue.pop_front()
		if life.is_repaired(key):
			_build(key)
	for key: Vector2i in _growing.keys():
		var turf := _growing[key]
		var amount := life.repair_mix(key)
		# The lot's tilted slabs are replaced halfway through its repair.
		turf.spread = smoothstep(0.5 if turf.top > Garden.PLATE_TOP else 0.0, 0.82, amount)
		turf.visible = turf.spread > 0.0
		(turf.material_override as ShaderMaterial).set_shader_parameter("spread", turf.spread)
		var flowers := turf.get_child(0) as MultiMeshInstance3D
		flowers.visible = amount > 0.8
		flowers.scale.y = maxf(0.01, smoothstep(0.8, 1.0, amount))
		if turf.canopy:
			turf.canopy.visible = amount > 0.72
			turf.canopy.scale.y = maxf(0.01, smoothstep(0.72, 1.0, amount))
		if amount >= 1.0:
			_growing.erase(key)
	for key: Vector2i in _rising.keys():
		var amount := life.repair_mix(key)
		_rising[key].visible = amount > 0.6
		_rising[key].scale.y = maxf(0.01, smoothstep(0.6, 1.0, amount))
		if amount >= 1.0:
			_rising.erase(key)
	if _queue.is_empty() and _growing.is_empty() and _rising.is_empty():
		set_process(false)


## Top of visible turf in site metres for a resident's feet, zero elsewhere.
## Follow the same rounded corners and unfolding edge as town_turf.gdshader.
func ground_lift(key: Vector2i, at: Vector2) -> float:
	var plot: Plot = _plots.get(key)
	if not plot or plot.spread <= 0.0:
		return 0.0
	for bed: Rect2 in plot.beds:
		if bed.has_point(at):
			var half := bed.size * 0.5
			var offset := (at - bed.get_center()) / plot.spread
			var radius := _radius(half, offset)
			var corner := (offset.abs() - half + Vector2.ONE * radius).max(Vector2.ZERO)
			if corner.length_squared() <= radius * radius:
				return plot.top
	return 0.02 if plot.court.has_point(at) else 0.0


## The first ring's vacant courts sit on 18 m kit plates with raised kerbs.
## Keep to the soil area used by Garden, inside that kerb, above tilted plates.
static func plated(vs: VerdanceSite, key: Vector2i) -> bool:
	for lot: Dictionary in vs._lots:
		if (lot["c"] as Vector2).is_equal_approx(Vector2(key) * CityLayout.PITCH):
			return true
	return false


## Clip against a footprint without leaving tiny islands on both sides.
static func _trim(bed: Rect2, mask: Rect2) -> Rect2:
	if not bed.intersects(mask):
		return bed
	var lo := bed.position
	var hi := bed.end
	var best := Rect2()
	for option: Rect2 in [
		Rect2(lo, Vector2(mask.position.x - lo.x, bed.size.y)),
		Rect2(Vector2(mask.end.x, lo.y), Vector2(hi.x - mask.end.x, bed.size.y)),
		Rect2(lo, Vector2(bed.size.x, mask.position.y - lo.y)),
		Rect2(Vector2(lo.x, mask.end.y), Vector2(bed.size.x, hi.y - mask.end.y))
	]:
		if option.has_area() and option.get_area() > best.get_area():
			best = option
	return best


static func _dry(vs: VerdanceSite, bed: Rect2) -> bool:
	if vs._lane_blocks(bed.get_center(), bed.size.length() * 0.5):
		return false
	if vs.water.is_valid():
		var r := bed.grow(0.5)
		var nx := ceili(r.size.x / 2.5)
		var nz := ceili(r.size.y / 2.5)
		for x: int in nx + 1:
			for z: int in nz + 1:
				if vs._wet(r.position.x + r.size.x * x / nx, r.position.y + r.size.y * z / nz):
					return false
	return true


static func plan(vs: VerdanceSite, key: Vector2i, ctx: Dictionary, court: Rect2 = Rect2()) -> Array[Rect2]:
	var block: Dictionary = vs.layout.blocks.get(key, {})
	if court.has_area():
		block = {"rect": court, "type": CityLayout.Block.VACANT, "buildings": []}
	var beds: Array[Rect2] = []
	# Authored allotments, rides, industrial sites and the working yard are complete sets.
	if block.is_empty() or key == Vector2i.ZERO or block.get("character", false) or block["type"] == CityLayout.Block.HUB:
		return beds
	var masks: Array[Rect2] = []
	var keep: Array[Vector3] = []
	TownGreen.near_of(key, ctx, masks, keep)
	for i: int in masks.size():
		masks[i] = masks[i].grow(0.48)
	for point: Vector3 in keep:
		masks.append(Rect2(point.x, point.y, 0, 0).grow(point.z))
	for building: Dictionary in block["buildings"]:
		masks.append((building["rect"] as Rect2).grow(DOOR_CLEAR))
	var center := Vector2(key) * CityLayout.PITCH
	var lot: Rect2 = block["rect"]
	var nearby := lot.grow(CityLayout.WALK_W + 1.0)
	for obstacle: Vector2 in ctx.get("obstacles", []):
		if nearby.has_point(obstacle):
			masks.append(Rect2(obstacle, Vector2.ZERO).grow(0.85))

	# Four pockets leave a through route on both axes, right to the pavement.
	var edge := Garden.LOT_HALF - Garden.LOT_KERB_M if plated(vs, key) else lot.size.x * 0.5 - 0.38
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		var bed := Rect2(center + corner * PATH_HALF, corner * (edge - PATH_HALF)).abs()
		for mask: Rect2 in masks:
			bed = _trim(bed, mask)
		if bed.size.x >= 1.7 and bed.size.y >= 1.7:
			# The lane to the next base cuts some lots: what is left of a corner still gets its green.
			for k: int in 3:
				if _dry(vs, bed):
					beds.append(bed)
					break
				if not block["buildings"].is_empty() or minf(bed.size.x, bed.size.y) * 0.72 < 2.6:
					break
				var far := bed.get_center() + corner * bed.size * 0.5
				var less := bed.size * 0.72
				bed = Rect2(far - corner * less, corner * less).abs()
	if not beds.is_empty() or block["type"] != CityLayout.Block.BUILDINGS:
		return beds

	# Back-to-back shop fronts leave only the existing kerb verge. Stay off
	# the corner crossings and keep two metres of pavement clear at the doors.
	for side: int in 4:
		var axes := TownGreen.side_axes(side)
		var n := axes[0]
		var t := axes[1]
		for sign_v: float in [-1.0, 1.0]:
			var pos := center + n * (TownGreen.KERB - 0.11 - VERGE_WIDTH * 0.5) + t * (5.25 * sign_v)
			var size := n.abs() * VERGE_WIDTH + t.abs() * 7.5
			var strip := Rect2(pos - size * 0.5, size)
			for mask: Rect2 in masks:
				strip = _trim(strip, mask)
			if strip.size.dot(n.abs()) > 0.46 and strip.size.dot(t.abs()) >= 2.2 and _dry(vs, strip):
				beds.append(strip)
	return beds


static func _radius(half: Vector2, corner: Vector2) -> float:
	return minf(1.62 if corner.x * corner.y > 0.0 else 0.78, minf(half.x, half.y) * 0.73)


## Round corners and a dark return down to the underlying pavement.
## One indexed mesh for every patch on this block, with the edge cut in the shader.
static func _bed(st: SurfaceTool, rect: Rect2, top: float, base: int) -> int:
	var half := rect.size * 0.5
	var center := rect.get_center()
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2.ZERO)
	st.set_uv2(half)
	st.set_color(Color.WHITE)
	st.add_vertex(Vector3(center.x, top, center.y))
	for i: int in 16:
		var a := floorf(i * 0.25) * PI * 0.5
		var n := Vector2.from_angle(a + (i % 4) * PI / 6.0)
		var corner := Vector2.from_angle(a + PI * 0.25).sign()
		var radius := _radius(half, corner)
		var offset := corner * (half - Vector2.ONE * radius) + n * radius
		var at := center + offset
		st.set_normal(Vector3.UP)
		st.set_uv(offset)
		st.set_color(Color.WHITE)
		st.add_vertex(Vector3(at.x, top, at.y))
		st.set_normal(Vector3(n.x, 0.15, n.y).normalized())
		st.set_color(Color(0.42, 0.42, 0.42))
		st.add_vertex(Vector3(at.x, -0.015, at.y))
	for i: int in 16:
		var a := base + 1 + i * 2
		var b := base + 1 + ((i + 1) % 16) * 2
		for idx: int in [base, a, b, a, a + 1, b, b, a + 1, b + 1]:
			st.add_index(idx)
	return base + 33


static func _flowers(beds: Array[Rect2], top: float, seed_value: int) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true  # Compatibility renderer needs colours to read custom data
	mm.use_custom_data = true
	mm.mesh = FloraKit.mesh("flower_aster" if rng.randf() < 0.38 else "flower_daisy")
	var verge := minf(beds[0].size.x, beds[0].size.y) < 1.0
	var count := 2 if verge else (4 if Settings.quality == 0 else 7)
	mm.instance_count = beds.size() * count
	var idx := 0
	for bed: Rect2 in beds:
		var along := Vector2.RIGHT if bed.size.x >= bed.size.y else Vector2.DOWN
		var across := along.orthogonal()
		var run := bed.size.dot(along) * 0.5
		var depth := bed.size.dot(across.abs()) * 0.5
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var shade := rng.randi_range(0, 5)
		for i: int in count:
			# Two uneven drifts at opposite ends, leaving the mown middle open.
			var direction := 1.0 if i % 2 == 0 else -1.0
			var p := bed.get_center() + along * direction * maxf(0.0, run - 0.73) * rng.randf_range(0.33, 1.0)
			if not verge:
				p += across * direction * side * (depth - rng.randf_range(0.52, minf(1.15, depth)))
			var s := rng.randf_range(0.31, 0.49)
			var w := 0.18 if verge else s * 0.96
			var pose := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(w, s, w))
			mm.set_instance_transform(idx, Transform3D(pose, Vector3(p.x, 0, p.y)))
			var tint := TownGreen.petal(shade if i % 3 != 0 else 0)
			mm.set_instance_custom_data(idx, Color(tint.r, tint.g, tint.b, rng.randf()))
			idx += 1
	var flowers := MultiMeshInstance3D.new()
	flowers.name = "Grass_town_border"
	flowers.position.y = top - 0.006
	flowers.multimesh = mm
	flowers.material_override = FloraKit.material()
	flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flowers.visibility_range_end = 40.0
	return flowers


## The end of the street has no row of houses to shade it. Grow a pair
## of trees on opposite lawns, well inside the grass and off both paths.
static func _roots(plot: Plot, key: Vector2i) -> Array[Vector2]:
	var outside := Vector2(key).sign()
	var trees: Array[Vector2] = []
	for bed: Rect2 in plot.beds:
		var corner := (bed.get_center() - plot.court.get_center()).sign()
		if minf(bed.size.x, bed.size.y) >= 5.0 and corner.dot(outside) == 0.0:
			trees.append(bed.get_center())
	return trees


static func _shade(plot: Plot, key: Vector2i, seed_value: int) -> void:
	var trees := _roots(plot, key)
	if trees.is_empty():
		return
	var species := 3 if posmod(seed_value, 3) == 0 else 0
	var kind := FloraKit.tree(species, 2, false)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = FloraKit.mesh(kind)
	mm.instance_count = trees.size()
	var size := minf(0.86, 2.45 / TownGreen.crown_half(kind))
	for i: int in trees.size():
		var pos := Vector3(trees[i].x, 0.0, trees[i].y)
		var pose := Basis(Vector3.UP, i * 2.4).scaled_local(Vector3.ONE * size * (1.0 - 0.13 * i))
		mm.set_instance_transform(i, Transform3D(pose, pos))
		mm.set_instance_custom_data(i, Color(1, 0.95, 0.88, 0.18 + 0.42 * i))
	var canopy := MultiMeshInstance3D.new()
	canopy.name = "TownTree_court"
	canopy.position.y = plot.top - 0.02
	canopy.multimesh = mm
	canopy.material_override = FloraKit.material_near_fade()
	canopy.visibility_range_end = plot.visibility_range_end
	plot.add_child(canopy)
	plot.canopy = canopy


## Carry the sidewalk joints through the front garden to the shop doors.
## Existing kit floors, shorelines and narrow kerb strips keep their own surface.
func _pave_court(plot: Plot, key: Vector2i) -> void:
	if not site.city or not site.city.cell_fn.is_valid() or not site.city.ground_material:
		return
	var block: Dictionary = site.layout.blocks.get(key, {})
	var court: Rect2 = block.get("rect", life.edge_courts.get(key, Rect2()))
	var buildings: Array = block.get("buildings", [])
	if (buildings.is_empty() and not life.edge_courts.has(key)) or not court.encloses(plot.beds[0]) or plated(site, key):
		return
	for building: Dictionary in buildings:
		court = _trim(court, building["rect"])
	if not court.has_area() or not _dry(site, court):
		return
	# Only front gardens, never an unrelated space behind the row.
	for bed: Rect2 in plot.beds:
		if not court.encloses(bed):
			return
	plot.court = court
	var path := MeshInstance3D.new()
	path.name = "GardenWalk"
	path.mesh = site.city._walk_mesh(court, 0.02)
	path.material_override = site.city.ground_material
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	path.visibility_range_end = plot.visibility_range_end
	path.set_meta("no_collide", true)
	plot.add_child(path)


func _build(key: Vector2i) -> void:
	if _ctx.is_empty():
		_ctx = TownGreen.context_of(site)
	var beds := plan(site, key, _ctx, life.edge_courts.get(key, Rect2()))
	var top := Garden.PLATE_TOP + 0.02 if plated(site, key) else 0.047
	var garden: Node3D = TownGardens.build(site, key, beds, top, _ctx, _petals < TownGardens.PETALS)
	if garden:
		_petals += 1 if garden.has_node(^"Petals") else 0
		if not is_instance_valid(_garden_root):
			_garden_root = Node3D.new()
			_garden_root.name = "TownGardens"
			site.add_child(_garden_root)
		_garden_root.add_child(garden)
		_gardens[key] = garden
		_rising[key] = garden
	if beds.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset := 0
	for bed: Rect2 in beds:
		offset = _bed(st, bed, top, offset)
	var seed_value := site.seed_value + key.x * 251 + key.y * 1069
	var mat := ShaderMaterial.new()
	mat.shader = TURF
	mat.set_shader_parameter("grass", AssetLib.tex("sparse_grass", "diff"))
	mat.set_shader_parameter("cut_direction", Vector2.from_angle((seed_value % 4) * PI * 0.25))
	var turf := Plot.new()
	turf.beds = beds
	turf.top = top
	turf.name = "Grass_lawn_%d_%d" % [key.x, key.y]
	turf.mesh = st.commit()
	turf.material_override = mat
	turf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	turf.visibility_range_end = 150.0
	turf.add_child(_flowers(beds, top, seed_value))
	_pave_court(turf, key)
	if life.edge_courts.has(key) and turf.court.has_area():
		_shade(turf, key, seed_value)
	add_child(turf)
	_plots[key] = turf
	_growing[key] = turf
