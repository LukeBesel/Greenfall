class_name StreetFurniture
extends Node3D
## [v3city] The street life of a globe hub town (owner item 42: "streets, signs, lights, parked
## junk"), on top of CityView's sidewalks, kerbs, lamps and hydrants:
##   - road paint: zebra crossings and stop lines at the intersections, dashed centre lines
##   - bus stops (shelter, bench, ad panel, stop pole), benches, litter bins, bollards, post boxes
##   - corner poles: street-name blades, stop signs, dead traffic lights over the junctions
##   - parked wrecks: cars, hatchbacks and vans along the kerbs (a few skewed, stripped or on their
##     roof), rows of them on the parking lots, a couple on the forecourt lots
## Furniture and boats use separate 144 m batches in site-local metres.
## Colliders are boxes on the PROP layer. The wrecks and shelters
## hand their footprints to the junk keep-out (prop_rects), so no junk lies inside them.
## Nothing goes on lake cells (water_fn), inside `keep_r` of the yard, or out past `town_r`.

const CELL: float = 144.0  # [v3city] batch: one mesh per 144 m square and kind (few draws)
## Low: smaller squares. The yard stands where four of the large ones meet, so all the town's
## furniture (300k triangles) was drawn whichever way Lumi looked; a square behind him is not.
const CELL_LOW: float = 48.0
const KERB: float = CityLayout.PITCH * 0.5 - CityLayout.ROAD_W * 0.5  # 13.5: kerb line from a block centre
const ROAD_C: float = CityLayout.PITCH * 0.5                          # 18: road centre line
const ZEBRA_OFFSET := 6.6
const ZEBRA_HALF := 1.3
const CAR_COLS: Array[String] = ["#8f3b2e", "#3d5f86", "#d8cfb8", "#6f9a83", "#c49a3a", "#6d6f72", "#b8b6ae",
	"#4a3f5c", "#2f6f73", "#a8572f", "#e1dccd", "#556b2f"]
const SHELTER_COL: Array[String] = ["#2f6f73", "#3d5f86", "#7a3b30", "#55606b"]

var layout: CityLayout
var water_fn: Callable
var road_clear: Callable
var town_r: float = 136.0
var keep_r: float = 24.0   # no furniture this close to the yard centre (its machines and the pad)
var goal_r: float = 40.0   # no wrecks this close (the first hexes)
var state: String = "broken"
var obstacles: Array[Vector2] = []  # lamps, hydrants, boxes CityView put on the sidewalks
var lights: Array[Dictionary] = []  # traffic lights {xf: the pole, -z over the junction, heads} (planet/bellford/street_wakes.gd)
var benches: Array[Transform3D] = []  # the whole ones, +z to the road
var bollards: Array[Vector2] = []  # regrowth only, to preserve seeded parking and furniture
var prop_rects: Array[Rect2] = []   # junk keep-out (site-local)
var counts: Dictionary = {}
var buildings: Array[Rect2] = []    # the town's building footprints (the quay keeps off them)
var big_ship: bool = false          # one old ship run aground in the lake (the start town)

var _rng := RandomNumberGenerator.new()
var _b: Dictionary = {}       # cell -> KitMesh.Builder (street furniture)
const Parked := preload("res://planet/street_vehicles.gd")
const GroundShade := preload("res://planet/ground_shade.gd")
var _parking := Parked.new()
var _parking_gaps: Array[Rect2] = []
var _stop_gaps: Array[Rect2] = []
var _boats: Dictionary = {}   # Moored and sunken boats keep their weathering as the yard grows.
var _paint := SurfaceTool.new()
var _paint_n: int = 0
var _body: StaticBody3D
var _shade: MultiMeshInstance3D
var _meshes: Array[MeshInstance3D] = []


func build(p_layout: CityLayout, seed_v: int) -> void:
	layout = p_layout
	_rng.seed = seed_v + 9091
	_body = PropColliders.body(self, "FurnitureBody")
	_paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	await BuildBudget.check("town:paint")
	await _road_paint()  # [v6qa] yields inside (a hub town building in play: no step over a few ms)
	await BuildBudget.check("town:sidewalks")
	await _sidewalks()  # [v6qa] yields inside (a hub town building in play: no step over a few ms)
	await BuildBudget.check("town:corners")
	await _corners()  # [v6qa] yields inside (a hub town building in play: no step over a few ms)
	await BuildBudget.check("town:wrecks")
	await _park_wrecks()
	if water_fn.is_valid():
		await BuildBudget.check("town:waterfront")
		await _waterfront()  # [v6qa] yields inside
	await BuildBudget.check("town:flush")
	await _flush()


func set_state(st: String) -> void:
	state = st
	for mi: MeshInstance3D in _meshes:
		if is_instance_valid(mi) and not mi.has_meta("wreck"):
			KitMat.apply(mi, state, false)
			KitMat.open_up(mi)
	for slats: MultiMesh in _slats.values():
		slats.mesh.surface_set_material(0, KitMat.for_key("paint", state, false))


# --- Helpers ----------------------------------------------------------------------------------

func _wet(p: Vector2) -> bool:
	return water_fn.is_valid() and bool(water_fn.call(p.x, p.y))


func _ok(p: Vector2, r_min: float = -1.0) -> bool:
	var d: float = p.length()
	return d > (keep_r if r_min < 0.0 else r_min) and d < town_r - 2.0 and not _wet(p) and not (road_clear.is_valid() and road_clear.call(p, 2.6))


func _clear_of(p: Vector2, r: float) -> bool:
	for o: Vector2 in obstacles:
		if o.distance_squared_to(p) < r * r:
			return false
	return true


func _builder(p: Vector2, boat: bool = false) -> KitMesh.Builder:
	var size: float = cell_m(boat)
	var c := Vector2i(floori(p.x / size), floori(p.y / size))
	var d: Dictionary = _boats if boat else _b
	if not d.has(c):
		d[c] = KitMesh.Builder.new(1 + c.x * 31 + c.y * 7, {}, "broken" if boat else state)
	return d[c]


## The side of a batch's square. The few boats stay in the large ones.
static func cell_m(boat: bool = false) -> float:
	return CELL_LOW if not boat and Settings.quality == Settings.Quality.LOW else CELL


func _count(k: String) -> void:
	counts[k] = int(counts.get(k, 0)) + 1


## Site-local transform: on the ground at p, facing `yaw` (local -Z forward after the yaw).
static func _at(p: Vector2, yaw: float, y: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.y))


func _collide(xf: Transform3D, size: Vector3) -> CollisionShape3D:
	if size.x <= 0.3 and is_equal_approx(size.x, size.z) and size.y > 1.0:  # [v6feel] poles are round: Lumi slides off them
		return PropColliders.add_cyl(_body, xf.origin, size.x * 0.5, size.y)
	return PropColliders.add_box(_body, xf * Transform3D(Basis(), Vector3(0, size.y * 0.5, 0)), size)


## Whether a block exists (kept on the pad and not given to the lake).
func _has(k: Vector2i) -> bool:
	return layout.blocks.has(k)


# --- Road paint -------------------------------------------------------------------------------

func _quad(c: Vector2, along: Vector2, half_l: float, half_w: float, col: Color, half_dash: bool = false, parking_clearance: float = 0.0) -> void:
	if _wet(c) or c.length() > town_r - 3.0:
		return
	var across := Vector2(-along.y, along.x)
	if parking_clearance > 0.0:
		var extent := along.abs() * half_l + across.abs() * half_w
		_stop_gaps.append(Rect2(c - extent, 2.0 * extent).grow(parking_clearance))
	var y: float = 0.045
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	# Clockwise from above. Two-sided lighting flips the back face normal.
	for i: int in [0, 2, 3, 0, 1, 2]:
		var s := corners[i]
		var q := c + along * half_l * s.x + across * half_w * s.y
		_paint.set_color(col)
		_paint.set_normal(Vector3.UP)
		_paint.set_uv(q * 0.5)
		# +/-1 marks a worn edge. The two half dashes meet at the centre,
		# so their common end must stay inside the paint.
		_paint.set_uv2(Vector2(minf(s.x, 0.0), s.y) if half_dash else s)
		_paint.add_vertex(Vector3(q.x, y, q.y))
	_paint_n += 1


## The street grid's junctions inside the town: zebra crossings on every arm whose road runs
## between two kept blocks, a stop line before each, and dashed centre lines on the streets.
func _road_paint() -> void:
	var n: int = int(ceil(layout.extent / CityLayout.PITCH)) + 1
	var white := Color(0.92, 0.91, 0.86)
	var yellow := Color(0.95, 0.75, 0.2)
	for i: int in range(-n, n):
		await BuildBudget.check("town:paint row")  # [v6qa]
		for j: int in range(-n, n):
			var ic := Vector2((i + 0.5) * CityLayout.PITCH, (j + 0.5) * CityLayout.PITCH)
			if ic.length() > town_r or _wet(ic):
				continue
			# Arms: +x, -x, +z, -z. An arm is a street if a block stands on either side of it.
			var arms: Array = [[Vector2(1, 0), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)], [Vector2(-1, 0), Vector2i(i, j), Vector2i(i, j + 1)],
				[Vector2(0, 1), Vector2i(i, j + 1), Vector2i(i + 1, j + 1)], [Vector2(0, -1), Vector2i(i, j), Vector2i(i + 1, j)]]
			var live: int = 0
			for a: Array in arms:
				if _has(a[1]) or _has(a[2]):
					live += 1
			for a: Array in arms:
				if not (_has(a[1]) or _has(a[2])):
					continue
				var d: Vector2 = a[0]
				var across := Vector2(-d.y, d.x)
				var wear: float = _rng.randf_range(0.35, 0.8)
				if live >= 3:
					# Zebra: stripes along the traffic, side by side across the road.
					var zc: Vector2 = ic + d * ZEBRA_OFFSET
					for k: int in 8:
						var off: float = -3.85 + k * 1.1
						var col := Color(white.r, white.g, white.b, wear * _rng.randf_range(0.6, 1.0))
						if _rng.randf() < 0.12:
							col.a = 0.0  # missing until this block is repainted
						_quad(zc + across * off, d, ZEBRA_HALF, 0.28, col)
					# Keep bumpers 40 cm off the painted approach half only.
					_quad(ic + d * 8.6 + across * 2.2, across, 2.1, 0.16,
						Color(white.r, white.g, white.b, wear), false, 0.4)
					_count("crossings")
				# Centre dashes down this arm to the middle of the block side.
				for k2: int in 3:
					# The two facing arms share one dash at the block midpoint.
					var half_l := 0.55 if k2 == 2 else 1.1
					var t := ROAD_C - half_l if k2 == 2 else 10.5 + k2 * 4.0
					var opacity := 0.0 if _rng.randf() < 0.15 else wear * 0.9
					_quad(ic + d * t, d, half_l, 0.07, Color(yellow.r, yellow.g, yellow.b, opacity), k2 == 2)


# --- Sidewalk furniture -----------------------------------------------------------------------

func _sidewalks() -> void:
	var sides: Array[Vector2] = [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]
	for key: Vector2i in layout.blocks:
		await BuildBudget.check("town:sidewalk block")  # [v6qa]
		if key == Vector2i.ZERO:
			continue
		var b: Dictionary = layout.blocks[key]
		var c := Vector2(key) * CityLayout.PITCH
		var shelter_done: bool = false
		for o: Vector2 in sides:
			# A side faces a street; skip the ones facing the yard's own road (its machines stand there).
			var along := Vector2(-o.y, o.x)
			var slots: Array[float] = [-7.5, -2.5, 2.5, 7.5]
			var used: Array[float] = []
			# One bus stop on a long building side now and then.
			if not shelter_done and int(b["type"]) == CityLayout.Block.BUILDINGS and _rng.randf() < 0.3:
				var t: float = [-5.0, 5.0][_rng.randi() % 2]
				var p: Vector2 = c + o * 12.1 + along * t
				if _ok(p) and _clear_of(p, 2.4) and _ok(p + along * 1.8) and _ok(p - along * 1.8):
					_bus_stop(p, o)
					used.append(t)
					shelter_done = true
			for t2: float in slots:
				var skip: bool = false
				for u: float in used:
					if absf(u - t2) < 4.2:
						skip = true
				if skip:
					continue
				var q: Vector2 = c + o * 12.8 + along * t2
				if not _ok(q) or not _clear_of(q, 1.6):
					continue
				var r: float = _rng.randf()
				if r < 0.2:
					_bench(c + o * 12.6 + along * t2, o)
				elif r < 0.42:
					_bin(q, o)
				elif r < 0.5:
					_post_box(q, o)
				elif r < 0.6 and int(b["type"]) != CityLayout.Block.BUILDINGS:
					for k: int in 3:
						_bollard(c + o * 13.0 + along * (t2 + (k - 1) * BOLLARD_STEP), c + o * 13.0 + along * (t2 + (k - 1) * 1.2))


func _bus_stop(p: Vector2, o: Vector2) -> void:
	var yaw: float = atan2(-o.x, -o.y) + PI  # open side toward the road (+o)
	var xf: Transform3D = _at(p, yaw)
	var b: KitMesh.Builder = _builder(p)
	var col: String = "paint:" + SHELTER_COL[_rng.randi() % SHELTER_COL.size()]
	var w: float = 3.4
	var d: float = 1.4
	var h: float = 2.45
	# Posts (four), roof with a lip, glass back and one glass end, the bench and the ad panel.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(col, Vector3(0.08, h, 0.08), xf * KitMesh.xf(Vector3(sx * (w * 0.5 - 0.05), h * 0.5, sz * (d * 0.5 - 0.05))), 0.01)
	var tilt: float = _rng.randf_range(-3.0, 3.0) if _rng.randf() < 0.4 else 0.0
	var roof := xf * KitMesh.xf(Vector3(0, h + 0.05, 0.08), Vector3(tilt, 0, 0))
	var roof_size := Vector3(w + 0.2, 0.1, d + 0.25)
	b.box(col, roof_size, roof, 0.03)
	# The camera can look through the open front and hit only the roof.
	# Keep the same tilt and height so Lumi can still hop underneath.
	PropColliders.add_box(_body, roof, roof_size).add_to_group(&"shelter_panel")
	b.box("paint:#9a9c9e", Vector3(w + 0.22, 0.14, 0.06), xf * KitMesh.xf(Vector3(0, h, d * 0.5 + 0.2)), 0.01)
	if _rng.randf() < 0.75:
		b.box("glass", Vector3(w - 0.15, 1.75, 0.03), xf * KitMesh.xf(Vector3(0, 1.15, -d * 0.5 + 0.04)), 0.005)
	else:  # smashed: just the frame rail
		b.box(col, Vector3(w - 0.15, 0.06, 0.05), xf * KitMesh.xf(Vector3(0, 0.3, -d * 0.5 + 0.04)), 0.01)
	b.box("glass", Vector3(0.03, 1.75, d - 0.15), xf * KitMesh.xf(Vector3(-w * 0.5 + 0.04, 1.15, 0)), 0.005)
	# Ad panel at the other end: a box with a dead lightbox face.
	b.box("paint:#2a2c30", Vector3(0.18, 1.85, d - 0.2), xf * KitMesh.xf(Vector3(w * 0.5 - 0.1, 1.05, 0)), 0.02)
	b.box("trim:white", Vector3(0.02, 1.55, d - 0.45), xf * KitMesh.xf(Vector3(w * 0.5 - 0.2, 1.1, 0)), 0.005)
	# Bench inside.
	b.box("paint:#7a5a3a", Vector3(2.0, 0.06, 0.38), xf * KitMesh.xf(Vector3(-0.2, 0.46, -0.3)), 0.01)
	for sx2: float in [-0.9, 0.5]:
		b.box("paint:#2c2e31", Vector3(0.06, 0.44, 0.3), xf * KitMesh.xf(Vector3(sx2, 0.22, -0.3)), 0.01)
	# Stop pole by the kerb with its round sign and a timetable box.
	# [v6feel] 1.25 m past the shelter's end (was 0.7): the 0.6 m gap wedged Lumi; now he fits through.
	var pole := xf * KitMesh.xf(Vector3(w * 0.5 + 1.25, 0, 0.5))
	b.cyl("paint:#2c2e31", 0.04, 2.7, pole, 0.005, 8)
	# [a2] A small plate in old-town enamel (was a blue-rimmed white disc as large as Lumi's head, its
	# white face a field of rust blots in the camera's line: art direction, review 4 #4).
	b.cyl("paint:#4f6b62", 0.19, 0.03, pole * KitMesh.xf(Vector3(0, 2.58, 0), Vector3(90, 0, 0)), 0.01, 16)
	b.box("paint:#8f8672", Vector3(0.26, 0.36, 0.05), pole * KitMesh.xf(Vector3(0, 1.5, 0.05)), 0.01)
	_collide(xf * Transform3D(Basis(), Vector3(0, 0, -d * 0.5 + 0.1)), Vector3(w, h, 0.25)).add_to_group(&"shelter_panel")
	_collide(xf * Transform3D(Basis(), Vector3(w * 0.5 - 0.1, 0, 0)), Vector3(0.25, h, d)).add_to_group(&"shelter_panel")
	_collide(pole, Vector3(0.15, 2.7, 0.15))
	var gx: Vector2 = Vector2(cos(-yaw), sin(-yaw))
	prop_rects.append(_rect_of(p, Vector2(w + 0.4, d + 0.4), yaw))
	obstacles.append(p)
	obstacles.append(p + gx * (w * 0.5 + 0.7))
	_count("bus_stops")


## Keep the missing boards separate from the permanent seats. Kit paint
## is baked into the mesh, so each of the three wood colours shares a batch.
const SLAT_SIZE := Vector3(1.8, 0.04, 0.12)
var _missing: Dictionary[String, Array] = {}
var _slats: Dictionary[String, MultiMesh] = {}


func _bench(p: Vector2, o: Vector2, reserve_only: bool = false) -> void:
	var wood: String = ["paint:#7a5a3a", "paint:#5b6b3a", "paint:#3f5a6b"][_rng.randi() % 3]
	# A quay can extend beyond the last surveyed block. Keep the draw
	# even there, but never leave a seat without a crew able to mend it.
	var key := layout.block_key_at(p.x, p.y)
	var broken: bool = _rng.randf() < 0.25 and layout.blocks.has(key)
	# At a pier entrance keep the spacing and both rolls for later seats and boats.
	obstacles.append(p)
	if reserve_only:
		return
	var yaw: float = atan2(-o.x, -o.y) + PI  # seat faces the road
	var xf: Transform3D = _at(p, yaw)
	var b: KitMesh.Builder = _builder(p)
	for k: int in 3:
		var slat := xf * KitMesh.xf(Vector3(0, 0.45, -0.17 + k * 0.15))
		if broken and k == 1:
			if not _missing.has(wood):
				_missing[wood] = []
			_missing[wood].append({"key": key, "xf": slat})
			continue
		b.box(wood, SLAT_SIZE, slat, 0.01)
	for k2: int in 2:
		b.box(wood, Vector3(1.8, 0.11, 0.035), xf * KitMesh.xf(Vector3(0, 0.62 + k2 * 0.16, -0.3), Vector3(-12, 0, 0)), 0.01)
	for sx: float in [-0.75, 0.75]:
		b.box("paint:#2c2e31", Vector3(0.05, 0.45, 0.45), xf * KitMesh.xf(Vector3(sx, 0.225, -0.08)), 0.01)
		b.box("paint:#2c2e31", Vector3(0.05, 0.42, 0.05), xf * KitMesh.xf(Vector3(sx, 0.62, -0.3), Vector3(-12, 0, 0)), 0.01)
	_collide(xf, Vector3(1.8, 0.85, 0.5))
	if not broken:
		benches.append(xf)
	_count("benches")


## Three small shared batches preserve the bins' footprints and seeded
## placements. A closed recycling box fits the fallen can's original body.
var _litter: Array[Dictionary] = []
var _bags: MultiMesh
var _bin_views: Dictionary[MultiMesh, MultiMeshInstance3D] = {}
var _fallen: MultiMesh
var _boxes: MultiMesh


func _bin_batch(label: String, b: KitMesh.Builder, n: int) -> MultiMesh:
	var mesh := b.commit()
	for i: int in mesh.get_surface_count():
		mesh.surface_set_material(i, KitMat.for_key(mesh.surface_get_name(i), b.state, false))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var view := MultiMeshInstance3D.new()
	view.name = label
	view.multimesh = mm
	_bin_views[mm] = view
	# A town-wide batch must not cull a nearby bin on an outer street
	# just because the last spill on the other bank moved its centre.
	var radius := town_r + 2.0
	view.custom_aabb = AABB(Vector3(-radius, -1.0, -radius), Vector3(2.0 * radius, 3.0, 2.0 * radius))
	view.visibility_range_end = 230.0
	view.visibility_range_end_margin = 20.0
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.set_meta("no_collide", true)
	add_child(view)
	return mm


func _build_litter() -> void:
	for wood: String in _missing:
		var board := KitMesh.Builder.new(1, {}, state)
		board.box(wood, SLAT_SIZE, Transform3D.IDENTITY, 0.01)
		_slats[wood] = _bin_batch("SeatSlats%d" % _slats.size(), board, _missing[wood].size())
	if _litter.is_empty():
		return
	var tipped := 0
	for item: Dictionary in _litter:
		if item.has("bin"):
			tipped += 1
	var b := KitMesh.Builder.new(1, {}, "broken")
	b.cyl("paint:#141416", 0.21, 0.26, Transform3D.IDENTITY, 0.08, 8)
	_bags = _bin_batch("Spills", b, _litter.size())
	if tipped > 0:
		b = KitMesh.Builder.new(2, {}, "broken")
		b.cyl("paint:#2f6f73", 0.27, 0.85, KitMesh.xf(Vector3(0, 0.28, -0.425), Vector3(90, 0, 0)), 0.02, 12)
		_fallen = _bin_batch("Tipped", b, tipped)
		b = KitMesh.Builder.new(3, {}, "restored")
		b.box_on("paint:#226665", Vector3(0.55, 0.49, 0.84), Vector3.ZERO, Vector3.ZERO, 0.04)
		b.box_on("paint:#244043", Vector3(0.6, 0.06, 0.9), Vector3.UP * 0.49, Vector3.ZERO, 0.02)
		b.box_on("paint:#98d1a3", Vector3(0.075, 0.015, 0.76), Vector3(0.16, 0.55, 0.0))
		_boxes = _bin_batch("Recycling", b, tipped)
	show_bin_repairs(null)


func show_bin_repairs(life: TownLife) -> void:
	for wood: String in _slats:
		var fitted := 0
		for seat: Dictionary in _missing[wood]:
			if life and life.repair_mix(seat.key) >= 0.5:
				_slats[wood].set_instance_transform(fitted, seat.xf)
				fitted += 1
		_show_count(_slats[wood], fitted)
	if not _bags:
		return
	var bags := 0
	var fallen := 0
	var boxes := 0
	for item: Dictionary in _litter:
		if life and life.repair_mix(item.key) >= 0.5:
			if item.has("bin"):
				_boxes.set_instance_transform(boxes, item.bin)
				boxes += 1
			continue
		_bags.set_instance_transform(bags, item.bag)
		bags += 1
		if item.has("bin"):
			_fallen.set_instance_transform(fallen, item.bin)
			fallen += 1
	_show_count(_bags, bags)
	if _fallen:
		_show_count(_fallen, fallen)
		_show_count(_boxes, boxes)


## A batch with nothing in it still costs its draws, so it is hidden.
func _show_count(mm: MultiMesh, n: int) -> void:
	mm.visible_instance_count = n
	_bin_views[mm].visible = n > 0


func _bin(p: Vector2, _o: Vector2) -> void:
	var col: String = ["paint:#2f4f3a", "paint:#2f6f73", "paint:#3a3d42"][_rng.randi() % 3]
	var yaw: float = _rng.randf() * TAU
	var key := layout.block_key_at(p.x, p.y)
	if _rng.randf() < 0.18:
		var spilled := p + Vector2(cos(yaw), sin(yaw)) * 0.75
		_litter.append({"key": key, "bin": _at(p, yaw), "bag": _at(spilled, yaw)})
		_collide(_at(p, yaw), Vector3(0.6, 0.55, 0.9))
	else:
		var b: KitMesh.Builder = _builder(p)
		var xf2: Transform3D = _at(p, yaw)
		b.cyl(col, 0.27, 0.82, xf2, 0.02, 12)
		b.cyl("paint:#2c2e31", 0.3, 0.07, xf2 * KitMesh.xf(Vector3(0, 0.82, 0)), 0.02, 12)
		b.box("paint:#2c2e31", Vector3(0.22, 0.04, 0.06), xf2 * KitMesh.xf(Vector3(0, 0.9, 0)), 0.01)
		if _rng.randf() < 0.5:  # overflowing
			_litter.append({"key": key, "bag": xf2 * KitMesh.xf(Vector3(0.05, 0.86, 0.02), Vector3(8, 0, 6))})
		_collide(xf2, Vector3(0.55, 0.9, 0.55))
	obstacles.append(p)
	_count("bins")


func _post_box(p: Vector2, o: Vector2) -> void:
	var yaw: float = atan2(-o.x, -o.y) + PI
	var xf: Transform3D = _at(p, yaw)
	var b: KitMesh.Builder = _builder(p)
	var col: String = ["paint:#1f4f8a", "paint:#a8322a", "paint:#c49a3a"][_rng.randi() % 3]
	b.box(col, Vector3(0.48, 0.95, 0.42), xf * KitMesh.xf(Vector3(0, 0.55, 0)), 0.03)
	b.box(col, Vector3(0.5, 0.08, 0.44), xf * KitMesh.xf(Vector3(0, 1.06, 0)), 0.02)
	b.box("paint:#2c2e31", Vector3(0.3, 0.04, 0.02), xf * KitMesh.xf(Vector3(0, 0.85, 0.22)), 0.005)
	for sx: float in [-0.18, 0.18]:
		b.box("paint:#2c2e31", Vector3(0.05, 0.1, 0.32), xf * KitMesh.xf(Vector3(sx, 0.05, 0)), 0.01)
	_collide(xf, Vector3(0.5, 1.1, 0.45))
	obstacles.append(p)
	_count("post_boxes")


## 1.2 m left exactly Lumi's own width between two: he wedged there, by Gantry Works' yard.
const BOLLARD_STEP: float = 1.6


## `reserved`: the spot before that was widened. It decides whether the dice are thrown, so every
## street drawn after this one stays as it was.
func _bollard(p: Vector2, reserved: Vector2 = p) -> void:
	if not _ok(reserved):
		return
	var b: KitMesh.Builder = _builder(p)
	var lean: Vector3 = Vector3(_rng.randf_range(-12, 12), 0, _rng.randf_range(-12, 12)) if _rng.randf() < 0.3 else Vector3.ZERO
	var xf: Transform3D = _at(p, 0.0) * KitMesh.xf(Vector3.ZERO, lean)
	if not _ok(p):
		return
	b.cyl("paint:#2a2c30", 0.09, 0.85, xf, 0.02, 10)
	b.cyl("paint:yellow", 0.095, 0.1, xf * KitMesh.xf(Vector3(0, 0.62, 0)), 0.01, 10)
	_collide(_at(p, 0.0), Vector3(0.2, 0.85, 0.2))
	bollards.append(p)
	_count("bollards")


# --- Corners ------------------------------------------------------------------------------------

## Each junction gets one pole on one of its corners: a street-name post, a stop sign, or (on
## busy four-way junctions) a dead traffic light reaching over the road.
func _corners() -> void:
	var n: int = int(ceil(layout.extent / CityLayout.PITCH)) + 1
	for i: int in range(-n, n):
		await BuildBudget.check("town:corner row")  # [v6qa]
		for j: int in range(-n, n):
			var ic := Vector2((i + 0.5) * CityLayout.PITCH, (j + 0.5) * CityLayout.PITCH)
			var around: Array[Vector2i] = [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1)]
			var have: Array[Vector2i] = []
			var n_blocks: int = 0  # [v5look] the yard block counts for "four-way", it just carries no pole
			for k: Vector2i in around:
				if _has(k):
					n_blocks += 1
					if k != Vector2i.ZERO:
						have.append(k)
			if have.is_empty():
				continue
			# [v5look] Try every corner of the junction, not just one: most junctions lost their pole
			# to a bench or a bin on the corner first picked (14 poles in a 22-block town, 3 lights).
			var first: int = _rng.randi() % have.size()
			var p := Vector2.ZERO
			var to_ic := Vector2.ZERO
			var found: bool = false
			for t: int in have.size():
				var blk: Vector2i = have[(first + t) % have.size()]
				var bc := Vector2(blk) * CityLayout.PITCH
				to_ic = (ic - bc).sign()
				p = bc + to_ic * 12.85
				if _ok(p) and _clear_of(p, 1.4):
					found = true
					break
			if not found:
				continue
			var r: float = _rng.randf()
			# Lights on the four-way junctions: always at the yard's own corners (the first streets
			# the player sees), on most of the others.
			var by_yard: bool = Vector2i.ZERO in around
			if n_blocks == 4 and (by_yard or r < 0.6):
				_traffic_light(p, ic)
			elif r < 0.75:
				_name_post(p)
			else:
				_stop_sign(p, ic, to_ic)
			obstacles.append(p)


func _name_post(p: Vector2) -> void:
	var b: KitMesh.Builder = _builder(p)
	var lean: Vector3 = Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6)) if _rng.randf() < 0.25 else Vector3.ZERO
	var xf: Transform3D = _at(p, 0.0) * KitMesh.xf(Vector3.ZERO, lean)
	b.cyl("paint:#2c2e31", 0.045, 3.0, xf, 0.005, 8)
	var green: String = "paint:#2f6b45"
	b.box(green, Vector3(1.0, 0.2, 0.03), xf * KitMesh.xf(Vector3(0.3, 2.85, 0)), 0.01)
	b.box(green, Vector3(0.03, 0.2, 1.0), xf * KitMesh.xf(Vector3(0, 2.62, 0.3), Vector3(0, 0, _rng.randf_range(-8, 8))), 0.01)
	b.box("paint:#f2efe6", Vector3(0.7, 0.05, 0.035), xf * KitMesh.xf(Vector3(0.3, 2.85, 0)), 0.003)
	b.box("paint:#f2efe6", Vector3(0.035, 0.05, 0.7), xf * KitMesh.xf(Vector3(0, 2.62, 0.3)), 0.003)
	_collide(_at(p, 0.0), Vector3(0.15, 3.0, 0.15))
	_count("name_posts")


func _stop_sign(p: Vector2, _ic: Vector2, to_ic: Vector2) -> void:
	var b: KitMesh.Builder = _builder(p)
	# Faces the traffic coming toward the junction along one of the two roads at this corner.
	var face: Vector2 = Vector2(to_ic.x, 0) if _rng.randf() < 0.5 else Vector2(0, to_ic.y)
	var yaw: float = atan2(face.x, face.y) + PI
	var xf: Transform3D = _at(p, yaw)
	b.cyl("paint:#2c2e31", 0.04, 2.5, xf, 0.005, 8)
	b.cyl("paint:#b8322a", 0.36, 0.03, xf * KitMesh.xf(Vector3(0, 2.3, 0.05), Vector3(90, 22.5, 0)), 0.006, 8)
	b.cyl("paint:#f2efe6", 0.3, 0.035, xf * KitMesh.xf(Vector3(0, 2.3, 0.052), Vector3(90, 22.5, 0)), 0.004, 8)
	b.cyl("paint:#b8322a", 0.26, 0.04, xf * KitMesh.xf(Vector3(0, 2.3, 0.056), Vector3(90, 22.5, 0)), 0.004, 8)
	_collide(_at(p, 0.0), Vector3(0.15, 2.5, 0.15))
	_count("stop_signs")


func _traffic_light(p: Vector2, ic: Vector2) -> void:
	var b: KitMesh.Builder = _builder(p)
	var to: Vector2 = (ic - p).normalized()
	var yaw: float = atan2(-to.x, -to.y)  # local -Z toward the junction
	var bent: bool = _rng.randf() < 0.2
	var xf: Transform3D = _at(p, yaw) * KitMesh.xf(Vector3.ZERO, Vector3(-9.0 if bent else 0.0, 0, 0))
	b.cyl("paint:#2c2e31", 0.09, 4.6, xf, 0.01, 10)
	b.cyl("paint:#2c2e31", 0.13, 0.5, xf, 0.01, 10)
	# Arm out over the road with the signal head hanging from it; a second head on the pole.
	var arm_l: float = 4.2
	b.rod("paint:#2c2e31", xf * Vector3(0, 4.4, 0), xf * Vector3(0, 4.55, -arm_l), 0.055, 8)
	# The suspension pipe meets the sloping arm at the head's actual setback.
	# Build in pole space so the clamp and light lean together on bent poles.
	var head := Vector3(0, 3.65, -arm_l + 0.3)
	var joint := Vector3(0, lerpf(4.4, 4.55, -head.z / arm_l), head.z)
	# The arm runs diagonally. Aim the hanging head down the lane with
	# the stop line below it, the lower one along the adjoining kerb.
	var diagonal := to.x != 0.0 and to.y != 0.0
	var hanging := xf * KitMesh.xf(head, Vector3.UP * (-45.0 if diagonal else 0.0))
	var lower := xf * KitMesh.xf(Vector3.UP * 2.6, Vector3.UP * (-135.0 if diagonal else 0.0))
	# The housing is 15 cm deep on each side. Seat its back 1 cm
	# inside the 9 cm post and keep all three lenses clear of the steel.
	lower = lower.translated_local(Vector3.FORWARD * 0.23)
	b.rod("paint:#2c2e31", xf * (head + Vector3.UP * 0.44), xf * joint, 0.048, 8)
	b.box("paint:#474b50", Vector3(0.16, 0.16, 0.21), xf * KitMesh.xf(joint), 0.02)
	b.box("paint:#474b50", Vector3(0.19, 0.09, 0.21), hanging.translated_local(Vector3.UP * 0.49), 0.015)
	b.rod("paint:#2c2e31", xf * Vector3(0, 3.79, 0), xf * Vector3(0, 4.44, -1.15), 0.04, 8)
	lights.append({"xf": xf, "heads": [hanging, lower]})
	for hx: Transform3D in [hanging, lower]:
		b.box("paint:#2a2c30", Vector3(0.36, 0.95, 0.3), hx, 0.03)
		var lens: Array[String] = ["trim:red", "trim:#ffb020", "trim:green"]
		for k: int in 3:
			b.cyl(lens[k], 0.1, 0.05, hx * KitMesh.xf(Vector3(0, 0.3 - k * 0.3, -0.14), Vector3(-90, 0, 0)), 0.01, 12)
			b.box("paint:#2a2c30", Vector3(0.26, 0.04, 0.16), hx * KitMesh.xf(Vector3(0, 0.42 - k * 0.3, -0.22)), 0.01)
	_collide(_at(p, 0.0), Vector3(0.26, 4.6, 0.26))
	_count("traffic_lights")


# --- Wrecks -----------------------------------------------------------------------------------

## Like the gap around a parked car, a reserved landmark rejects a
## vehicle after its random draws and before any body or mesh is added.
func reserve_landmark(clearance: Array[Rect2]) -> void:
	_parking_gaps.append_array(clearance)


func _park_wrecks() -> void:
	var before_parking := obstacles.size()
	await _kerb_wrecks()
	await BuildBudget.check("town:lot wrecks")
	await _lot_wrecks()
	# Slot reservations only guide the seeded parking pass. Give later
	# scenery and regrowth the positions of vehicles that actually fit.
	_parking_gaps.clear()
	_stop_gaps.clear()
	obstacles.resize(before_parking)
	for car in _parking.cars:
		var at: Vector3 = car.upright.origin
		obstacles.append(Vector2(at.x, at.z))


## Parked wrecks along both kerbs of each street segment between junctions.
func _kerb_wrecks() -> void:
	var n: int = int(ceil(layout.extent / CityLayout.PITCH)) + 1
	for axis: int in 2:
		for k: int in range(-n, n):
			await BuildBudget.check("town:kerb wrecks row")  # [v6qa]
			var line: float = (k + 0.5) * CityLayout.PITCH  # the road's centre line
			for m: int in range(-n, n + 1):
				var seg_c: float = m * CityLayout.PITCH  # between junctions m-0.5 and m+0.5
				# The two blocks this segment runs between.
				var ka: Vector2i = Vector2i(m, k) if axis == 0 else Vector2i(k, m)
				var kb: Vector2i = Vector2i(m, k + 1) if axis == 0 else Vector2i(k + 1, m)
				for side: int in 2:
					var blk: Vector2i = ka if side == 0 else kb
					if not _has(blk):
						continue
					var sgn: float = -1.0 if side == 0 else 1.0
					for slot: int in 3:
						if _rng.randf() > 0.4:
							continue
						var t: float = seg_c - 6.0 + slot * 6.0 + _rng.randf_range(-0.6, 0.6)
						var off: float = line + sgn * PARKING_OFFSET
						var p: Vector2 = Vector2(t, off) if axis == 0 else Vector2(off, t)
						if not _ok(p, goal_r):
							continue
						var yaw: float = (0.0 if axis == 0 else PI * 0.5) + (PI if _rng.randf() < 0.5 else 0.0)
						if _rng.randf() < 0.12:
							yaw += _rng.randf_range(-0.5, 0.5)
						if _kerb_squeeze(p, axis):  # slide along the kerb to a clear stretch, else leave it out
							var slid: bool = false
							for dt: float in [2.0, -2.0, 4.0, -4.0]:
								var p2: Vector2 = p + (Vector2(dt, 0) if axis == 0 else Vector2(0, dt))
								if _ok(p2, goal_r) and not _kerb_squeeze(p2, axis):
									p = p2
									slid = true
									break
							_count("wrecks_slid" if slid else "wrecks_left_out")
							if not slid:
								continue
						_car(p, yaw + PI * 0.5, axis)


## [v11jump] A wreck parked at the kerb with a sidewalk prop (a bin, a bench, a lamp) less than
## KERB_PASS_M from its side leaves a slot between the two that Lumi cannot walk through, and with
## a second choke further along (a pillar, another prop) a strip of sidewalk is shut in: hub 4 had
## one that his hop could get into over a bin and not out of. Such a wreck is not parked.
## Use a conservative envelope here, before choosing a vehicle model.
const KERB_PASS_M: float = 1.3
const PARKING_OFFSET := 3.25


func _kerb_squeeze(p: Vector2, axis: int) -> bool:
	var along: Vector2 = Vector2(1, 0) if axis == 0 else Vector2(0, 1)
	var across: Vector2 = Vector2(-along.y, along.x)
	for o: Vector2 in obstacles:
		var d: Vector2 = o - p
		var a: float = absf(d.dot(along)) - 2.6
		var c: float = absf(d.dot(across)) - 1.1
		if maxf(a, 0.0) ** 2 + maxf(c, 0.0) ** 2 < KERB_PASS_M * KERB_PASS_M:
			return true
	return false


## Rows of wrecks on the parking lots, a few dumped on the other open lots.
func _lot_wrecks() -> void:
	for key: Vector2i in layout.blocks:
		await BuildBudget.check("town:lot wrecks block")  # [v6qa]
		var b: Dictionary = layout.blocks[key]
		var r: Rect2 = b["rect"]
		if bool(b.get("character", false)):
			continue  # [bases] a lot a base opened for its own yard (BaseCharacter): no dumped wrecks
		match int(b["type"]):
			CityLayout.Block.PARKING:
				# Two rows nose to nose along x, an aisle down the middle the other way.
				for row: float in [-5.5, 5.5]:
					for k: int in 8:
						var x: float = r.position.x + 1.6 + k * 2.6
						if absf(x - r.get_center().x) < 2.0:
							continue  # the aisle
						if _rng.randf() > 0.6:
							continue
						var p := Vector2(x, r.get_center().y + row)
						if _ok(p, goal_r):
							_car(p, (0.0 if row < 0.0 else PI) + _rng.randf_range(-0.12, 0.12))
			CityLayout.Block.LANDFILL, CityLayout.Block.VACANT:
				for _k2: int in _rng.randi_range(1, 2):
					var p2 := Vector2(_rng.randf_range(r.position.x + 3, r.end.x - 3), _rng.randf_range(r.position.y + 3, r.end.y - 3))
					if _ok(p2, goal_r):
						_car(p2, _rng.randf() * TAU)
			CityLayout.Block.BUILDINGS:
				# Forecourts: the open lot in front of a building row.
				if maxi(absi(key.x), absi(key.y)) == 1 and _rng.randf() < 0.7:
					var p3: Vector2 = r.get_center() - Vector2(key).normalized() * 3.0
					if _ok(p3, goal_r) and not _in_building(b, p3, 3.0):
						_car(p3, _rng.randf() * TAU)


func _in_building(b: Dictionary, p: Vector2, grow: float) -> bool:
	for bd: Dictionary in b["buildings"]:
		if (bd["rect"] as Rect2).grow(grow).has_point(p):
			return true
	return false


func show_vehicle_repairs(life: TownLife) -> void:
	_parking.show_repairs(life)


## A wrecked car at p, its length along local Z after `yaw`. Kinds: sedan, hatchback, van.
## Some lost their wheels and stand on blocks, a few lie on their roof.
func _car(p: Vector2, yaw: float, kerb_axis: int = -1) -> void:
	for o: Vector2 in obstacles:
		if o.distance_squared_to(p) < 9.0:
			return
	# Keep the original random draws and footprint for seeded street layouts.
	var kind: int = _rng.randi() % 3
	var paint := KitMat.color(CAR_COLS[_rng.randi() % CAR_COLS.size()])
	var L: float = Parked.LENGTH[kind]
	var W: float = Parked.WIDTH[kind]
	var wheels := _rng.randf() > 0.3
	var flipped := _rng.randf() < 0.06
	# Keep even the repaired bumpers on asphalt. A skewed van can reach
	# over the kerb despite a clear centre. Lot wrecks may face any way.
	if kerb_axis >= 0:
		var extent := _rect_of(p, Vector2(W + 0.2, L + 0.2), yaw).size[1 - kerb_axis] * 0.5
		if extent > ROAD_C - KERB - PARKING_OFFSET:
			yaw = snappedf(yaw, PI * 0.5)
	var upright := _at(p, yaw)
	var wreck := upright
	if not wheels:
		# Keep the old pitch and roll draws for the next block's seed.
		_rng.randf_range(-3, 3)
		_rng.randf_range(-4, 4)
		wreck = upright.translated_local(Vector3.DOWN * Parked.STRIPPED_DROP)
	else:
		# Consume the former flat-tyre rolls so later streets keep their layout.
		for i in 4:
			_rng.randf()
	if flipped:
		wreck = upright * KitMesh.xf(Vector3(0, Parked.HEIGHT[kind] - 0.02, 0), Vector3(0, 0, 180))
	# Reserve the original candidate after its random draws so rejecting a
	# tight fit never rerolls the next block. Only accepted cars become solid.
	obstacles.append(p)
	# Allow for bumpers and tyres, including after a stripped wreck is repaired.
	var bounds := _rect_of(p, Vector2(W + 0.2, L + 0.2), yaw)
	if kerb_axis >= 0:
		var along := absf(wrapf(p[kerb_axis], -ROAD_C, ROAD_C))
		if along + bounds.size[kerb_axis] * 0.5 > ROAD_C - ZEBRA_OFFSET - ZEBRA_HALF:
			return
	for gap in _parking_gaps:
		if gap.intersects(bounds):
			return
	_parking_gaps.append(bounds.grow(KERB_PASS_M))
	# Reserve the original slot first so a later wreck cannot move into
	# the passage beside a stop line newly cleared of its parked car.
	if kerb_axis >= 0:
		for stop in _stop_gaps:
			if stop.intersects(bounds):
				return
	_parking.cars.append({"kind": kind, "key": layout.block_key_at(p.x, p.y), "paint": paint,
		"upright": upright, "wreck": wreck, "stripped": not wheels})
	_collide(upright, Vector3(W + 0.1, 2.2 if kind == 2 else 1.47, L + 0.1))
	prop_rects.append(_rect_of(p, Vector2(W, L), yaw))
	_count("wrecks")


## Axis-aligned bounds of a w x l box turned by yaw (local X = w, Z = l).
static func _rect_of(p: Vector2, size: Vector2, yaw: float) -> Rect2:
	var c: float = absf(cos(yaw))
	var s: float = absf(sin(yaw))
	var e := Vector2(size.x * c + size.y * s, size.x * s + size.y * c) * 0.5
	return Rect2(p - e, e * 2.0)


# --- Waterfront -------------------------------------------------------------------------------

const QUAY_STEP: float = 3.0
const WATER_Y: float = -0.25  # the lake surface (SphereWater.BELOW_LAND under the land)


## The lake shore inside the town: a paved quay with a stone edge, railing runs with gaps (Lumi can
## still get down to the water and its floating junk), lamps, mooring bollards and benches; wooden
## piers out over the water where it is deep enough, boats moored at them and a few adrift or sunk;
## on the start lake an old ship run aground.
func _waterfront() -> void:
	var half: float = town_r + 12.0
	var n: int = int(half * 2.0 / QUAY_STEP) + 1
	var wet := PackedByteArray()
	wet.resize(n * n)
	for j: int in n:
		if (j & 7) == 0:
			await BuildBudget.check("town:quay wet")  # [v6qa]
		for i: int in n:
			var p := Vector2(-half + i * QUAY_STEP, -half + j * QUAY_STEP)
			wet[j * n + i] = 1 if _wet(p) else 0
	var at := func(i: int, j: int) -> int:
		return 1 if i < 0 or j < 0 or i >= n or j >= n else wet[j * n + i]
	var shore: Array = []  # [p, normal toward the water, i, j]
	for j: int in n:
		if (j & 7) == 0:
			await BuildBudget.check("town:quay shore")  # [v6qa]
		for i: int in n:
			if wet[j * n + i] == 1:
				continue
			var p := Vector2(-half + i * QUAY_STEP, -half + j * QUAY_STEP)
			var r: float = p.length()
			if r < keep_r - 2.0 or r > town_r + 6.0:
				continue
			var nrm := Vector2.ZERO
			var edge: bool = false
			for dj: int in range(-1, 2):
				for di: int in range(-1, 2):
					if (di != 0 or dj != 0) and at.call(i + di, j + dj) == 1:
						nrm += Vector2(di, dj).normalized()
						if di == 0 or dj == 0:
							edge = true
			if not edge or nrm.length() < 0.3:
				continue
			if _in_rects(p, 2.5):
				continue
			shore.append([p, nrm.normalized(), i, j])
	var k: int = 0
	var piers: Array[Vector2] = []
	for e: Array in shore:
		await BuildBudget.check("town:quay piece")  # [v6qa]
		var p: Vector2 = e[0]
		var nrm: Vector2 = e[1]
		var b: KitMesh.Builder = _builder(p)
		var yaw: float = atan2(nrm.x, nrm.y)  # local +Z toward the water
		var xf: Transform3D = _at(p, yaw)
		# Paving and the stone edge dropping to the water.
		b.box("paint:#8f8a80", Vector3(QUAY_STEP + 0.05, 0.1, QUAY_STEP + 0.05), xf * KitMesh.xf(Vector3(0, 0.0, 0)), 0.02)
		b.box("paint:#6f6a62", Vector3(QUAY_STEP + 0.05, 0.9, 0.35), xf * KitMesh.xf(Vector3(0, -0.4, QUAY_STEP * 0.5)), 0.03)
		var hsh: int = (int(e[2]) * 73856093) ^ (int(e[3]) * 19349663)
		# Reserve the deck entrance before placing anything across the quay.
		var pier := _pier_fits(p, nrm, piers)
		if not pier and posmod(hsh, 3) != 0:
			var rx: Transform3D = xf * KitMesh.xf(Vector3(0, 0.05, QUAY_STEP * 0.5 - 0.15))
			for sx: float in [-1.4, 0.0, 1.4]:
				b.box("paint:#2f5f66", Vector3(0.06, 1.0, 0.06), rx * KitMesh.xf(Vector3(sx, 0.5, 0)), 0.01)
			b.box("paint:#2f5f66", Vector3(QUAY_STEP, 0.06, 0.06), rx * KitMesh.xf(Vector3(0, 1.0, 0)), 0.015)
			b.box("paint:#2f5f66", Vector3(QUAY_STEP, 0.04, 0.04), rx * KitMesh.xf(Vector3(0, 0.55, 0)), 0.01)
			_collide(rx, Vector3(QUAY_STEP, 1.05, 0.14))
		elif not pier and posmod(hsh >> 3, 2) == 0:
			# A mooring bollard on the open edge.
			var bx: Transform3D = xf * KitMesh.xf(Vector3(0.6, 0.05, QUAY_STEP * 0.5 - 0.4))
			b.cyl("paint:#2c2e31", 0.16, 0.45, bx, 0.03, 10)
			b.cyl("paint:#2c2e31", 0.22, 0.07, bx * KitMesh.xf(Vector3(0, 0.45, 0)), 0.02, 10)
			_collide(bx, Vector3(0.35, 0.5, 0.35))
		if k % 6 == 2 and _clear_of(p, 3.0):
			_quay_lamp(xf * KitMesh.xf(Vector3(-1.0, 0.05, 0.6)))
			obstacles.append(p)
		elif k % 9 == 5 and _clear_of(p, 3.0):
			_bench(p - nrm * 0.6, nrm, pier)
		k += 1
		_count("quay")
		if pier:
			piers.append(p)
			_pier(p, nrm.round().normalized())
	if big_ship:
		_ship(shore)


func _pier_fits(p: Vector2, nrm: Vector2, piers: Array[Vector2]) -> bool:
	if piers.size() >= 4 or maxf(absf(nrm.x), absf(nrm.y)) <= 0.92:
		return false
	for q in piers:
		if q.distance_to(p) < 28.0:
			return false
	for d: float in [6.0, 12.0, 18.0, 22.0]:
		if not _wet(p + nrm * d):
			return false
	return true


func _in_rects(p: Vector2, grow: float) -> bool:
	for r: Rect2 in buildings:
		if r.grow(grow).has_point(p):
			return true
	return false


func _quay_lamp(xf: Transform3D) -> void:
	var b: KitMesh.Builder = _builder(Vector2(xf.origin.x, xf.origin.z))
	b.cyl("paint:#2f3a3c", 0.07, 3.6, xf, 0.01, 10)
	b.cyl("paint:#2f3a3c", 0.14, 0.4, xf, 0.02, 10)
	b.box("paint:#2f3a3c", Vector3(0.36, 0.08, 0.36), xf * KitMesh.xf(Vector3(0, 3.62, 0)), 0.02)
	b.box("trim:warm", Vector3(0.26, 0.34, 0.26), xf * KitMesh.xf(Vector3(0, 3.42, 0)), 0.02)
	b.box("paint:#2f3a3c", Vector3(0.3, 0.06, 0.3), xf * KitMesh.xf(Vector3(0, 3.24, 0)), 0.02)
	_collide(xf, Vector3(0.25, 3.6, 0.25))
	_count("quay_lamps")


## A wooden pier from the shore out over the water along `d`, with boats moored along it.
func _pier(p: Vector2, d: Vector2) -> void:
	var length: float = _rng.randf_range(14.0, 20.0)
	var w: float = 3.0
	var yaw: float = atan2(d.x, d.y)
	var base: Transform3D = _at(p + d * 1.5, yaw)
	var b: KitMesh.Builder = _builder(p + d * length * 0.5)
	var y: float = 0.12
	var t: float = 0.0
	var plank: Array[String] = ["paint:#6b5038", "paint:#7a5c40", "paint:#5d4632"]
	while t < length:
		if _rng.randf() > 0.06:  # a few planks missing
			b.box(plank[_rng.randi() % 3], Vector3(w, 0.07, 0.42), base * KitMesh.xf(Vector3(0, y - 0.035, t + 0.25)), 0.01)
		t += 0.5
	for z: float in range(0, int(length) + 1, 3):
		for sx: float in [-1.0, 1.0]:
			b.cyl("paint:#3d3024", 0.12, 1.6, base * KitMesh.xf(Vector3(sx * (w * 0.5 - 0.1), -1.3, float(z) + 0.2)), 0.02, 8)
	for sx2: float in [-1.0, 1.0]:
		b.box("paint:#4a3a2a", Vector3(0.14, 0.18, length), base * KitMesh.xf(Vector3(sx2 * (w * 0.5 - 0.05), y - 0.16, length * 0.5)), 0.02)
	# The deck: walkable (Lumi steps on from the quay).
	PropColliders.add_box(_body, base * Transform3D(Basis(), Vector3(0, y - 0.1, length * 0.5)), Vector3(w, 0.2, length))
	var c: Vector2 = p + d * (1.5 + length * 0.5)
	prop_rects.append(_rect_of(c, Vector2(w + 0.4, length), yaw))
	_count("piers")
	# Moored boats: one or two alongside, now and then one sunk at its berth.
	var across := Vector2(d.y, -d.x)
	for k: int in _rng.randi_range(1, 2):
		var side: float = 1.0 if k == 0 else -1.0
		var bp: Vector2 = p + d * (1.5 + length * _rng.randf_range(0.4, 0.8)) + across * side * (w * 0.5 + 1.6)
		if _wet(bp):
			_boat(bp, yaw + _rng.randf_range(-0.08, 0.08), _rng.randf() < 0.2)
	# One adrift further out.
	var dp: Vector2 = p + d * (length + 8.0) + across * _rng.randf_range(-6.0, 6.0)
	if _wet(dp) and _rng.randf() < 0.6:
		_boat(dp, _rng.randf() * TAU, _rng.randf() < 0.3)


## A small boat on the lake (length along local Z): hull, gunwales, a wheelhouse on some.
func _boat(p: Vector2, yaw: float, sunk: bool) -> void:
	var b: KitMesh.Builder = _builder(p, true)
	var L: float = _rng.randf_range(4.5, 7.0)
	var W: float = L * 0.34
	var col: String = ["paint:#e6e1d4", "paint:#2f5f86", "paint:#a8392c", "paint:#2f6f5a", "paint:#c49a3a"][_rng.randi() % 5]
	var tilt := Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-8, 8))
	var y: float = WATER_Y - 0.35
	if sunk:
		tilt = Vector3(_rng.randf_range(-18, 18), 0, _rng.randf_range(-25, 25))
		y = WATER_Y - 0.75
	var xf: Transform3D = _at(p, yaw) * KitMesh.xf(Vector3(0, y, 0), tilt)
	b.box(col, Vector3(W * 0.7, 0.35, L * 0.8), xf * KitMesh.xf(Vector3(0, 0.18, -L * 0.05)), 0.08)
	for sx: float in [-1.0, 1.0]:
		b.box(col, Vector3(0.12, 0.75, L * 0.82), xf * KitMesh.xf(Vector3(sx * W * 0.42, 0.5, -L * 0.05), Vector3(0, 0, sx * 14.0)), 0.04)
		b.box(col, Vector3(0.12, 0.7, L * 0.32), xf * KitMesh.xf(Vector3(sx * W * 0.22, 0.48, L * 0.4), Vector3(0, sx * 28.0, sx * 10.0)), 0.04)
	b.box("paint:#2c2e31", Vector3(W, 0.08, L * 0.85), xf * KitMesh.xf(Vector3(0, 0.88, -L * 0.03)), 0.02)
	b.box(col, Vector3(W * 0.84, 0.6, 0.12), xf * KitMesh.xf(Vector3(0, 0.5, -L * 0.45)), 0.04)
	if L > 5.5:
		b.box("paint:#e6e1d4", Vector3(W * 0.6, 1.0, L * 0.25), xf * KitMesh.xf(Vector3(0, 1.3, -L * 0.15)), 0.05)
		b.box("glass", Vector3(W * 0.62, 0.35, L * 0.1), xf * KitMesh.xf(Vector3(0, 1.55, -L * 0.03)), 0.01)
	_collide(_at(p, yaw) * Transform3D(Basis(), Vector3(0, WATER_Y - 0.4, 0)), Vector3(W + 0.2, 1.6, L))
	prop_rects.append(_rect_of(p, Vector2(W, L), yaw))
	obstacles.append(p)
	_count("boats")


## An old ship run aground in the lake, listing, a few dozen metres off the quay.
func _ship(shore: Array) -> void:
	if not AssetLib.has_model("dutch_ship_medium"):
		return
	var mesh: Mesh = AssetLib.model_mesh("dutch_ship_medium")
	var bb: AABB = mesh.get_aabb()
	var size: float = maxf(bb.size.x, bb.size.z)
	var sc: float = clampf(26.0 / maxf(size, 1.0), 0.3, 1.2)
	for e: Array in shore:
		var p: Vector2 = e[0]
		var nrm: Vector2 = e[1]
		var c: Vector2 = p + nrm * 24.0
		var ok: bool = c.length() > goal_r + 20.0
		for o: Vector2 in [Vector2.ZERO, Vector2(12, 0), Vector2(-12, 0), Vector2(0, 12), Vector2(0, -12)]:
			if not _wet(c + o):
				ok = false
		if not ok:
			continue
		var yaw: float = atan2(nrm.x, nrm.y) + PI * 0.5 + _rng.randf_range(-0.4, 0.4)
		var xf := Transform3D(Basis.from_euler(Vector3(deg_to_rad(4.0), yaw, deg_to_rad(9.0))).scaled(Vector3.ONE * sc), Vector3(c.x, WATER_Y - 1.6, c.y))
		var mi := MeshInstance3D.new()
		mi.name = "ShipWreck"
		mi.mesh = mesh
		mi.transform = xf
		mi.visibility_range_end = 700.0
		mi.visibility_range_end_margin = StreetDressing.VIS_MARGIN  # [v8bld]
		add_child(mi)
		var hx: Vector2 = Vector2(bb.size.x, bb.size.z) * sc
		_collide(_at(c, yaw) * Transform3D(Basis(), Vector3(0, WATER_Y - 1.0, 0)), Vector3(hx.x * 0.8, bb.size.y * sc * 0.5, hx.y * 0.8))
		prop_rects.append(_rect_of(c, hx * 0.85, yaw))
		_count("ship")
		return


# --- Flush ------------------------------------------------------------------------------------

## Low only: the contact shade under benches, bins, posts and parked cars.
func _lay_shade() -> void:
	if is_instance_valid(_shade):
		_shade.queue_free()
	_shade = null
	if GroundShade.wanted():
		_shade = GroundShade.under([_body], 0.042)  # over the flush paving and its kerb
		if _shade:
			add_child(_shade)


func _on_settings() -> void:
	GroundShade.follow(_shade, _lay_shade)


func _flush() -> void:
	_parking.build(self, town_r)
	_build_litter()
	for pass_i: int in 2:
		var d: Dictionary = _b if pass_i == 0 else _boats
		for c: Vector2i in d:
			var b: KitMesh.Builder = d[c]
			var mi := MeshInstance3D.new()
			mi.name = ("Furniture_%d_%d" if pass_i == 0 else "Boats_%d_%d") % [c.x, c.y]
			mi.mesh = b.commit()
			KitMat.apply(mi, "broken" if pass_i == 1 else state, false)
			if pass_i == 0:
				KitMat.open_up(mi)  # a signal post at a corner stood right in front of Lumi
			mi.visibility_range_end = 230.0 if pass_i == 0 else 330.0
			mi.visibility_range_end_margin = 20.0
			if pass_i == 0:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # street furniture: thin, low, near the kerb
			mi.set_meta("no_collide", true)
			if pass_i == 1:
				mi.set_meta("wreck", true)
			add_child(mi)
			_meshes.append(mi)
			await BuildBudget.check("town:flush cell")  # [v5load]
	if _paint_n > 0:
		var pm := MeshInstance3D.new()
		pm.name = "RoadPaint"
		pm.mesh = _paint.commit()
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/road_paint.gdshader")
		pm.material_override = m
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pm.visibility_range_end = 260.0
		pm.visibility_range_end_margin = StreetDressing.VIS_MARGIN  # [v8bld]
		pm.set_meta("no_collide", true)
		add_child(pm)
	_lay_shade()
	if not Settings.changed.is_connected(_on_settings):
		Settings.changed.connect(_on_settings)
	_b.clear()
	_boats.clear()
