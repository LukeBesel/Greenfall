class_name TownOutskirts
extends Node3D
## [v3city] The city round a hub town, past its flat pad (owner item 42: "a skyline of taller
## buildings behind it"). The town's street grid carries on over the real, curved ground: blocks
## of BuildingDetail proxy buildings (the flat district's far buildings: setbacks, cornices,
## shopfronts, roof clutter) stand on concrete plinths that follow the slope, towers close to the
## pad, mid-rise and works further out, some lots left open. The streets out here lie under the
## trash (no road mesh), so the gaps between the blocks are junk ground to clean.
##
## Geometry is grouped in TILE_M tiles; each tile is one mesh in its own ground frame (the site's
## east/south carried over the sphere to the tile), so the city shader runs in object space there
## (building_city.gdshader local_space). Every building has a box collider. The hex cells a
## building stands on keep their junk, but every piece keeps off the footprint (YardKeepOut
## add_world, per piece), so no junk lies inside a building and outposts keep off them. Nothing stands on lake cells or steep ground.
##
## Positions are "site metres": the exponential map round the hub (x east, z south, distances
## along the ground), the same layout the town's pad uses near the hub.

const TILE_M: float = 72.0
const R_IN: float = 128.0      # blocks whose near corner is inside the pad town's reach are the pad's
const R_OUT: float = 330.0     # outer edge (SiteManager builds a site at 420 m: cells clear before junk lays)
const TOWER_R: float = 230.0   # towers inside this, mid-rise beyond
const MAX_SLOPE_M: float = 4.0
const DETAIL_RANGE: float = 260.0

var R: float = 1840.0
var site_xf: Transform3D
var terrain: SphereTerrain
var grid: SphereGrid
var cells: SphereCells
var town_r: float = 136.0
var seed_value: int = 4471
var stats: Dictionary = {}
## [ground frame (world), Rect2 in that frame] per building: the junk keep-out (YardKeepOut.add_world).
var foot: Array = []
var r_in: float = R_IN
var kind: String = "start"  # VerdanceSite.KINDS: the outskirts follow the town's character
## Per kind: open-lot share [near, far], tower-block share near (tower_f floors), floors of the
## other blocks near/far, works share near/far, warehouse-block share, detached houses.
const PROFILES: Dictionary = {
	"start": {"lots": [0.12, 0.3], "tower": 0.55, "tower_f": [14, 30], "mid": [6, 12], "far": [2, 7], "factory": [0.0, 0.3], "warehouse": 0.0},
	"downtown": {"lots": [0.06, 0.18], "tower": 0.7, "tower_f": [16, 34], "mid": [8, 14], "far": [3, 9], "factory": [0.0, 0.25], "warehouse": 0.0},
	"oldtown": {"lots": [0.12, 0.3], "tower": 0.0, "tower_f": [0, 0], "mid": [3, 7], "far": [2, 5], "factory": [0.15, 0.3], "warehouse": 0.05},
	"industrial": {"lots": [0.28, 0.4], "tower": 0.0, "tower_f": [0, 0], "mid": [2, 5], "far": [2, 4], "factory": [0.85, 0.9], "warehouse": 0.5},
	"suburb": {"lots": [0.12, 0.3], "tower": 0.0, "tower_f": [0, 0], "mid": [1, 2], "far": [1, 2], "factory": [0.05, 0.1], "warehouse": 0.0, "houses": true},
	"harbour": {"lots": [0.15, 0.3], "tower": 0.1, "tower_f": [10, 16], "mid": [3, 7], "far": [2, 5], "factory": [0.5, 0.5], "warehouse": 0.3},
}

var _detail := BuildingDetail.new()
var _lay := CityLayout.new(1, 1.0)  # only for its perimeter-building generator
static var _materials: Dictionary[int, ShaderMaterial] = {}
var _roof_cells: Dictionary[MeshInstance3D, PackedInt32Array] = {}
var _roof_revision := -1

# Each 72 m mesh spans up to four independently repaired 36 m streets.
class StreetTile:
	var walls: MeshInstance3D
	var trim: MeshInstance3D
	var cap: MeshInstance3D = null  # the damaged roofline
	var plain: Mesh = null    # Low: the walls alone, and with the damaged roofline in the same mesh
	var joined: Mesh = null
	var streets: Dictionary[int, PackedInt32Array] = {}
	var repairs := 0


var _repair_tiles: Array[StreetTile] = []


## A tall plinth is a basement, not a blank block of concrete: a stone course under the ground floor,
## buttresses, and barred openings between them where there is height for one.
static func _plinth_trim(g: BuildingDetail.Geo, r: Rect2, lo: float, top: float) -> void:
	var c: Vector2 = r.get_center()
	g.mat(BuildingDetail.K_COPING, BuildingDetail.COPING.darkened(0.2))
	g.abox(Vector3(r.position.x - 0.1, top - 0.34, r.position.y - 0.1), Vector3(r.size.x + 0.2, 0.26, r.size.y + 0.2))
	for side: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		var out := Vector3(side.x, 0, side.y)
		var b := Basis(Vector3.UP.cross(out), Vector3.UP, out)
		var wide: float = r.size.x if side.x == 0.0 else r.size.y
		var mid := Vector3(c.x, 0, c.y) + out * (r.size.y if side.x == 0.0 else r.size.x) * 0.5
		var n: int = maxi(1, int(round(wide / 3.6)))
		var foot: float = lo - 0.8
		for k: int in n + 1:
			var x: float = (float(k) / n - 0.5) * (wide - 0.5)
			g.mat(BuildingDetail.K_PLAIN, Color(0.47, 0.45, 0.42), BuildingDetail.T_CONCRETE)
			g.box(Transform3D(b, mid + b.x * x + Vector3(0, (foot + top - 0.34) * 0.5, 0) + out * 0.06), Vector3(0.5, top - 0.34 - foot, 0.18))
			if k == n or top - lo < 1.9:
				continue
			var at: Vector3 = mid + b.x * (x + (wide - 0.5) * 0.5 / n) + Vector3(0, top - 1.0, 0)
			g.mat(BuildingDetail.K_DARK, Color(0.035, 0.034, 0.033))
			g.box(Transform3D(b, at), Vector3(1.1, 0.62, 0.03), -1, true)
			g.mat(BuildingDetail.K_COPING, BuildingDetail.COPING.darkened(0.3))
			g.box(Transform3D(b, at + Vector3(0, 0.39, 0)), Vector3(1.4, 0.16, 0.12), -1, true)
			g.box(Transform3D(b, at - Vector3(0, 0.36, 0)), Vector3(1.4, 0.1, 0.16), -1, true)
			g.mat(BuildingDetail.K_METAL, Color(0.2, 0.19, 0.18), 0, BuildingDetail.F_RUST)
			for i: int in 5:
				g.box(Transform3D(b, at + b.x * (i - 2) * 0.2 + out * 0.03), Vector3(0.03, 0.62, 0.03))


## Share at most 16 masks across all towns. An instance uniform on the
## city shader reserves global shader storage even for ordinary buildings.
static func material(mask: int = 0) -> ShaderMaterial:
	mask &= 15
	if _materials.is_empty():
		var base: ShaderMaterial = BuildingDetail.material().duplicate()
		base.set_shader_parameter("local_space", true)
		base.set_shader_parameter("life_on", 0.0)
		base.set_shader_parameter("life_tex", null)
		base.set_shader_parameter("street_repairs", 0)
		_materials[0] = base
	if not _materials.has(mask):
		# Inherit the current sky and night lighting on the first use.
		var variant_mat: ShaderMaterial = _materials[0].duplicate()
		variant_mat.set_shader_parameter("street_repairs", mask)
		_materials[mask] = variant_mat
	return _materials[mask]


static func loaded_materials() -> Array:
	return _materials.values()


static func set_lighting(light: Vector3, night: float) -> void:
	if _materials.is_empty():
		material()
	for m: ShaderMaterial in _materials.values():
		m.set_shader_parameter("life_flat", light)
		m.set_shader_parameter("life_night", night)


# --- Site metres on the sphere ----------------------------------------------------------------

func _dir(x: float, z: float) -> Vector3:
	var up: Vector3 = site_xf.basis.y.normalized()
	var d: float = sqrt(x * x + z * z)
	if d < 0.0001:
		return up
	var a: float = d / R
	var t: Vector3 = (site_xf.basis.x.normalized() * x + site_xf.basis.z.normalized() * z) / d
	return (up * cos(a) + t * sin(a)).normalized()


## The ground frame at a point in site metres: y up there, x and z the site's east and south
## carried along the great circle from the hub (so the grid keeps its heading).
func _frame(x: float, z: float) -> Transform3D:
	var up0: Vector3 = site_xf.basis.y.normalized()
	var fx: Vector3 = site_xf.basis.x.normalized()
	var fz: Vector3 = site_xf.basis.z.normalized()
	var dir: Vector3 = _dir(x, z)
	var d: float = sqrt(x * x + z * z)
	if d > 0.001:
		var t: Vector3 = (fx * x + fz * z) / d
		var a: float = d / R
		var t2: Vector3 = -up0 * sin(a) + t * cos(a)
		var n: Vector3 = up0.cross(t)
		fx = t2 * fx.dot(t) + n * fx.dot(n)
		fz = t2 * fz.dot(t) + n * fz.dot(n)
	var b := Basis(fx, dir, fz).orthonormalized()
	return Transform3D(b, terrain.ground(dir))


func _wet(x: float, z: float) -> bool:
	return cells.state[grid.cell_at(_dir(x, z))] == 5


## A bend in the Wend can touch the middle of a wall while both
## corners are dry. Keep the same two metres clear around the whole lot.
func _wet_setback(r: Rect2) -> bool:
	var edge := r.grow(2.0)
	var corners := [edge.position, Vector2(edge.end.x, edge.position.y),
		edge.end, Vector2(edge.position.x, edge.end.y)]
	for corner: Vector2 in corners:
		if _wet(corner.x, corner.y):
			return true
	if kind == "start" and not BellfordRiver.live.is_empty():
		for i: int in 4:
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[(i + 1) % 4]
			var steps := ceili(a.distance_to(b) / 1.5)
			for j: int in range(1, steps):
				var p := a.lerp(b, float(j) / steps)
				if _wet(p.x, p.y):
					return true
	return false


## Invert _dir so each hex centre belongs to one block even
## across the Wend, where a projection onto the landing pad would drift.
func _street_cells(key: Vector2i) -> PackedInt32Array:
	var land := PackedInt32Array()
	var inv := site_xf.basis.inverse()
	var p := Vector2(key) * CityLayout.PITCH
	var radius := CityLayout.PITCH * sqrt(0.5)
	for c: int in grid.cells_within(_dir(p.x, p.y), radius):
		var d := inv * grid.centers[c]
		var local := Vector2(d.x, d.z).normalized() * (R * d.angle_to(Vector3.UP))
		if Vector2i((local / CityLayout.PITCH).round()) == key:
			land.append(c)
	return land


func _show_damage(street: PackedInt32Array) -> bool:
	var has_land := false
	for c: int in street:
		if cells.state[c] == 5 or cells.flags[c] & SphereCells.F_HUB:
			continue
		has_land = true
		if cells.is_dirty(c):
			return true
	return not has_land


func _repair_streets(tile: StreetTile) -> void:
	var mask := 0
	for lane: int in tile.streets:
		if not _show_damage(tile.streets[lane]):
			mask |= 1 << lane
	if mask == tile.repairs:
		return
	tile.repairs = mask
	tile.walls.material_override = material(mask)
	if tile.trim:
		tile.trim.material_override = tile.walls.material_override


## A whole save can replace the survey without individual cell signals.
## Partial scoops and ordinary frames do not require another pass.
func _process(_delta: float) -> void:
	if not cells or _roof_revision == cells.survey_revision:
		return
	_roof_revision = cells.survey_revision
	for tile: StreetTile in _repair_tiles:
		_repair_streets(tile)
		_fit_roof(tile)


## Low draws a damaged roofline with its walls, as long as they share a material: one draw a tile.
func _fit_roof(tile: StreetTile) -> void:
	if tile.cap == null:
		return
	var damaged: bool = _show_damage(_roof_cells[tile.cap])
	var join: bool = damaged and tile.joined != null and tile.repairs == 0 and LowMerge.wanted()
	tile.cap.visible = damaged and not join
	if tile.joined:
		tile.walls.mesh = tile.joined if join else tile.plain


func _ready() -> void:
	Settings.changed.connect(_on_settings)


func _on_settings() -> void:
	for tile: StreetTile in _repair_tiles:
		_fit_roof(tile)


# --- Build ------------------------------------------------------------------------------------

## Plans the blocks, clears their cells and builds the tiles under this node (which must sit at
## the site's transform, like VerdanceSite).
func build() -> void:
	R = terrain.R
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 5153
	var tiles: Dictionary = {}  # Vector2i -> Array[Dictionary] (buildings in site metres)
	var n: int = int(ceil(R_OUT / CityLayout.PITCH))
	var half: float = CityLayout.PITCH * 0.5 - CityLayout.ROAD_W * 0.5 - CityLayout.WALK_W
	var lots: int = 0
	for bx: int in range(-n, n + 1):
		for bz: int in range(-n, n + 1):
			var c := Vector2(bx, bz) * CityLayout.PITCH
			var rect := Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)
			var near := Vector2(clampf(0.0, rect.position.x, rect.end.x), clampf(0.0, rect.position.y, rect.end.y))
			var far: float = Vector2(maxf(absf(rect.position.x), absf(rect.end.x)), maxf(absf(rect.position.y), absf(rect.end.y))).length()
			if far <= town_r or near.length() < r_in or c.length() > R_OUT:
				continue  # the pad town's own block, or beyond the outskirts
			var dist: float = c.length()
			var pf: Dictionary = PROFILES.get(kind, PROFILES["start"])
			var ni: int = 0 if dist < TOWER_R else 1
			if rng.randf() < float(pf["lots"][ni]):
				lots += 1
				continue  # an open lot
			var blds: Array = []
			if ni == 0 and rng.randf() < float(pf["tower"]):
				blds = _tower_block(rect, c, rng, pf["tower_f"])
			elif rng.randf() < float(pf["warehouse"]):
				blds = _warehouse(rect, c, rng)
			else:
				blds = VerdanceSite._houses(rect, rng) if pf.get("houses", false) else _lay._make_buildings(rect, rng, Vector2i(bx, bz))
				var fr: Array = pf["mid"] if ni == 0 else pf["far"]
				for bd: Dictionary in blds:
					bd["floors"] = rng.randi_range(int(fr[0]), int(fr[1]))
					bd["ruined"] = rng.randf() < 0.2
					bd["style"] = "factory" if rng.randf() < float(pf["factory"][ni]) else "apartments"
			blds = CityLayout.drop_overlaps(blds)  # [v8bld] after the numbers are drawn
			# Preserve the sampled footprints and street plan. The southern
			# waterfront is the old port, with roofs low enough to see the sky.
			if kind == "start" and c.y > 0.0 and absf(c.x) < c.y * 1.3:
				for bd: Dictionary in blds:
					bd["floors"] = mini(int(bd["floors"]), 3 + posmod(7 * bx + 5 * bz, 4))
			var tk := Vector2i(floori((c.x + TILE_M * 0.5) / TILE_M), floori((c.y + TILE_M * 0.5) / TILE_M))
			if not tiles.has(tk):
				tiles[tk] = []
			(tiles[tk] as Array).append_array(blds)
	if kind == "start" and not BellfordRiver.live.is_empty():
		_east_town(tiles, rng)  # [bellford]
		plan_ward(tiles, BellfordRiver.live)
	stats = {"tiles": 0, "buildings": 0, "skipped_wet": 0, "skipped_slope": 0, "lots": lots, "tallest": 0}
	var cleared: Dictionary = {}
	for tk: Vector2i in tiles:
		await BuildBudget.check("town:outskirts")
		await _build_tile(tk, tiles[tk], cleared)  # [v6qa] yields per building too
	stats["footprints"] = foot.size()
	await BuildBudget.check("town:waterfront")
	_build_waterfront()


## [bellford] The east bank of Bellford (across the Wend) is a town of its own, not the end of the
## outskirts: past R_OUT, round BellfordRiver.east_core, an old main-street core of brick blocks
## (3-7 floors, a works or two) and round it streets of detached houses with yards (the outskirts
## Lucas asked for: "houses on the outskirts", found by walking through town). Blocks on the river's
## near side, or whose middle is within a block of the water, are left out (a riverside walk).
func _east_town(tiles: Dictionary, rng: RandomNumberGenerator) -> void:
	var g: Dictionary = BellfordRiver.live
	var ec: Dictionary = BellfordRiver.cfg().get("east_town", {})
	var core: Vector2 = BellfordRiver.east_core(g)
	var core_r: float = float(ec.get("core_r_m", 105.0))
	var houses_r: float = float(ec.get("houses_r_m", 230.0))
	var lots_share: float = float(ec.get("lots", 0.14))
	var half: float = CityLayout.PITCH * 0.5 - CityLayout.ROAD_W * 0.5 - CityLayout.WALK_W
	var n0: Vector2i = Vector2i(roundi(core.x / CityLayout.PITCH), roundi(core.y / CityLayout.PITCH))
	var nr: int = int(ceil(houses_r / CityLayout.PITCH))
	var made: int = 0
	for bx: int in range(n0.x - nr, n0.x + nr + 1):
		for bz: int in range(n0.y - nr, n0.y + nr + 1):
			var c := Vector2(bx, bz) * CityLayout.PITCH
			if c.length() <= R_OUT:
				continue  # the outskirts' own blocks (above)
			var dc: float = c.distance_to(core)
			if dc > houses_r or BellfordRiver.side_of(g, c) < float(g["hw"]) + CityLayout.PITCH * 0.6:
				continue
			if rng.randf() < lots_share:
				continue
			var rect := Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)
			var blds: Array = []
			if dc < core_r:
				blds = _lay._make_buildings(rect, rng, Vector2i(bx, bz))
				for bd: Dictionary in blds:
					bd["floors"] = rng.randi_range(3, 7) if dc < core_r * 0.6 else rng.randi_range(2, 5)
					bd["ruined"] = rng.randf() < 0.15
					bd["style"] = "factory" if rng.randf() < 0.18 else "apartments"
			else:
				blds = VerdanceSite._houses(rect, rng)
				for bd: Dictionary in blds:
					bd["floors"] = rng.randi_range(1, 2)
					bd["ruined"] = rng.randf() < 0.12
					bd["style"] = "apartments"
			blds = CityLayout.drop_overlaps(blds)
			var tk := Vector2i(floori((c.x + TILE_M * 0.5) / TILE_M), floori((c.y + TILE_M * 0.5) / TILE_M))
			if not tiles.has(tk):
				tiles[tk] = []
			(tiles[tk] as Array).append_array(blds)
			made += blds.size()
	print("[bellford] east bank town: %d buildings round %s" % [made, str(core.snapped(Vector2.ONE))])


## The east bank spans the outskirts ring and its own main street. Step up
## from warehouses to the old centre after both plans have been sampled.
## Use the original lot seeds so footprints, gaps and streets stay put.
static func plan_ward(tiles: Dictionary, g: Dictionary) -> void:
	var core := BellfordRiver.east_core(g)
	var core_r := float(BellfordRiver.cfg().get("east_town", {}).get("core_r_m", 105.0))
	var normal: Vector2 = g["N"]
	var quay := Vector2(-signf(normal.x), 0) if absf(normal.x) >= absf(normal.y) else Vector2(0, -signf(normal.y))
	var frontage := (CityLayout.PITCH - CityLayout.ROAD_W) * 0.5 - CityLayout.WALK_W
	var clock: Dictionary = {}
	var closest := CityLayout.PITCH * 1.25
	for buildings: Array in tiles.values():
		for house: Dictionary in buildings:
			var r: Rect2 = house.rect
			var p := r.get_center()
			var dc := p.distance_to(core)
			var block := (p / CityLayout.PITCH).round() * CityLayout.PITCH
			# Beyond the main street, leave the small detached houses alone.
			if block.length() > R_OUT and block.distance_to(core) >= core_r:
				continue
			var from_river := BellfordRiver.side_of(g, p)
			if from_river <= 0.0:
				continue
			var key := int(house.seed)
			if from_river < 80.0:
				house.floors = 1 + key % 3
			elif from_river < 114.0:
				house.floors = 2 + key % 4
			elif dc < core_r:
				var crest := 1.0 - smoothstep(core_r * 0.16, core_r * 0.62, dc)
				house.floors = 2 + key % 5 + roundi(4.0 * crest)
			else:
				continue
			house.river = true
			house.wharf = from_river < 90.0
			if dc < CityLayout.PITCH * 1.65:
				house.civic = true  # Keep the approach to the clock clear of tall aerials.
			if house.floors > 7:
				house.style = "apartments"
			if dc < closest and not house.ruined and minf(r.size.x, r.size.y) >= 9.0:
				clock = house
				closest = dc
			if from_river < 114.0 and not house.ruined and (key >> 3) % 5 < 2:
				house.gable = true
				house.floors = mini(house.floors, 4)
				if (key >> 5) % 2 == 0:
					house.style = "apartments"
			# At the exposed end of a block the loft opens towards the wharf,
			# leaving the original door, trim and shops on the street side.
			var reach := (p - block).dot(quay) + absf(r.size.dot(quay)) * 0.5
			if house.wharf and not house.ruined and reach >= frontage - 0.04 and house.floors <= 4:
				if house.has("gable") or (key >> 2) % 4 == 0:
					house.gable = true
					house.loft = quay
	# The clock stands on one broad, intact parcel nearest the centre.
	if not clock.is_empty():
		clock.clock = true
		clock.floors = 8
		clock.style = "apartments"
		clock.erase("gable")
		clock.erase("loft")


## A tower block: one tower (podium plus setbacks via the proxy's tiers) on the side facing the
## hub, a low building or two behind it.
func _tower_block(rect: Rect2, c: Vector2, rng: RandomNumberGenerator, tf: Array = [14, 30]) -> Array:
	var out: Array = []
	var to_hub: Vector2 = -c.normalized()
	var face := Vector2(signf(to_hub.x), 0) if absf(to_hub.x) > absf(to_hub.y) else Vector2(0, signf(to_hub.y))
	var tw: float = float(rng.randi_range(5, 6)) * 3.0
	var td: float = rng.randf_range(13.0, 17.0)
	var along_x: bool = absf(face.y) > 0.5
	var size: Vector2 = Vector2(tw, td) if along_x else Vector2(td, tw)
	# Front edge on the block's hub-facing side, slid along it at random.
	var pos: Vector2
	if along_x:
		var x0: float = rng.randf_range(rect.position.x, rect.end.x - size.x)
		pos = Vector2(x0, rect.position.y if face.y < 0 else rect.end.y - size.y)
	else:
		var z0: float = rng.randf_range(rect.position.y, rect.end.y - size.y)
		pos = Vector2(rect.position.x if face.x < 0 else rect.end.x - size.x, z0)
	var f: int = rng.randi_range(int(tf[0]), int(tf[1]))
	out.append({"rect": Rect2(pos, size), "face": face, "bays": int(tw / 3.0), "floors": f,
		"style": "apartments", "seed": rng.randi(), "ruined": rng.randf() < 0.15})
	# A low wing behind it, along the back edge.
	var back := Rect2(rect.position + (Vector2(0, rect.size.y - 8.0) if face.y < 0 else Vector2.ZERO), Vector2(rect.size.x, 8.0)) if along_x \
		else Rect2(rect.position + (Vector2(rect.size.x - 8.0, 0) if face.x < 0 else Vector2.ZERO), Vector2(8.0, rect.size.y))
	if not back.intersects(Rect2(pos, size).grow(1.0)) and rng.randf() < 0.7:
		var bl: float = back.size.x if along_x else back.size.y
		var bays: int = int(bl / 3.0)
		var br := Rect2(back.position, Vector2(bays * 3.0, back.size.y)) if along_x else Rect2(back.position, Vector2(back.size.x, bays * 3.0))
		out.append({"rect": br, "face": -face, "bays": bays, "floors": rng.randi_range(2, 5),
			"style": "factory" if rng.randf() < 0.5 else "apartments", "seed": rng.randi(), "ruined": rng.randf() < 0.3})
	return out


## A works block: one big low shed filling most of the block, its doors to the street.
func _warehouse(rect: Rect2, c: Vector2, rng: RandomNumberGenerator) -> Array:
	var w: float = float(rng.randi_range(5, 7)) * 3.0
	var d: float = rng.randf_range(13.0, 19.0)
	var to_hub: Vector2 = -c.normalized()
	var face := Vector2(signf(to_hub.x), 0) if absf(to_hub.x) > absf(to_hub.y) else Vector2(0, signf(to_hub.y))
	var along_x: bool = absf(face.y) > 0.5
	var size: Vector2 = Vector2(w, d) if along_x else Vector2(d, w)
	var pos: Vector2 = rect.get_center() - size * 0.5 + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
	return [{"rect": Rect2(pos, size), "face": face, "bays": int(w / 3.0), "floors": rng.randi_range(2, 3),
		"style": "factory", "seed": rng.randi(), "ruined": rng.randf() < 0.25}]


## A floor-grid snap on shallow ground could add nearly a whole storey
## below the front door. Bed the uphill edge at most 35 cm into the bank.
static func house_base(lo: float, hi: float) -> float:
	return maxf(hi - 0.35, (lo + hi) * 0.5 + 0.04)


func _build_tile(tk: Vector2i, blds: Array, cleared: Dictionary) -> void:
	var tc := Vector2(tk) * TILE_M
	var fr: Transform3D = _frame(tc.x, tc.y)
	var inv: Transform3D = fr.affine_inverse()
	var body := BuildingDetail.Geo.new()
	var det := BuildingDetail.Geo.new()
	var damage := BuildingDetail.Geo.new()
	var blocks := {}
	var broken_top := false
	var sb := StaticBody3D.new()
	sb.name = "Body"
	var node := Node3D.new()  # [v6qa] in the tree from the start (a build left mid-way leaves no orphans)
	node.name = "Tile_%d_%d" % [tk.x, tk.y]
	node.transform = site_xf.affine_inverse() * fr
	add_child(node)
	node.add_child(sb)
	var placed: int = 0
	for bd: Dictionary in blds:
		await BuildBudget.check("town:outskirts building")  # [v6qa] a tile was one 15-30 ms step
		var r: Rect2 = bd["rect"]  # site metres
		var middle: Vector2 = r.get_center()
		if terrain.on_service_road(_dir(middle.x, middle.y), r.size.length() * 0.5):
			continue
		# On the lake, or too steep: no building.
		var pts: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.get_center()]
		var wet: bool = false
		for q: Vector2 in pts:
			if _wet(q.x, q.y):
				wet = true
				break
		if wet or _wet_setback(r):
			stats["skipped_wet"] += 1
			continue
		var lo: float = INF
		var hi: float = -INF
		for q3: Vector2 in pts:
			var g: Vector3 = inv * terrain.ground(_dir(q3.x, q3.y))
			lo = minf(lo, g.y)
			hi = maxf(hi, g.y)
		if hi - lo > MAX_SLOPE_M:
			stats["skipped_slope"] += 1
			continue
		# Tile-local rect (the exp map is near-isometric across a tile) and a base on a floor line,
		# so the shader's window rows line up with the building's floors.
		var lr := Rect2(r.position - tc, r.size)
		var base: float = ceilf((hi - 0.4) / BuildingDetail.FLOOR_H) * BuildingDetail.FLOOR_H
		var lbd: Dictionary = bd.duplicate()
		lbd["rect"] = lr
		var house: bool = kind == "suburb" and int(bd["floors"]) <= 2 and not bd.get("river", false)
		if house:
			base = house_base(lo, hi)
			lbd["grounded_house"] = true
		var v0: int = body.v.size()
		var d0: int = det.v.size()
		var r0 := damage.v.size()
		_detail.roof_damage = damage
		_detail.proxy_building(lbd, body, det)
		_detail.roof_damage = null
		_detail.ledges.clear()  # out here the camera has no panels
		var block := Vector2i((middle / CityLayout.PITCH).round())
		if not blocks.has(block):
			blocks[block] = false
		if damage.v.size() > r0:
			blocks[block] = true
			broken_top = broken_top or bool(bd.get("ruined", false))
		if base != 0.0:
			for i: int in range(v0, body.v.size()):
				body.v[i].y += base
			for i2: int in range(d0, det.v.size()):
				det.v[i2].y += base
			for i3: int in range(r0, damage.v.size()):
				damage.v[i3].y += base
		# HubHop samples the box from above. Include every new ridge, finial
		# and aerial, even when the roof detail is beyond its draw distance.
		var top: float = base + float(bd["floors"]) * BuildingDetail.FLOOR_H
		if bd.get("river", false):
			for v: int in range(v0, body.v.size()):
				top = maxf(top, body.v[v].y)
			for d: int in range(d0, det.v.size()):
				top = maxf(top, det.v[d].y)
			for j: int in range(r0, damage.v.size()):
				top = maxf(top, damage.v[j].y)
		# The plinth: weathered concrete from below the low side up to the base.
		var stone := Color(0.39, 0.38, 0.36) if house else Color(0.56, 0.54, 0.5)
		body.mat(BuildingDetail.K_PLAIN, stone, BuildingDetail.T_CONCRETE, BuildingDetail.F_HOUSE if house else 0)
		# [v8bld] Neighbours' plinths overlap by 0.6 m: each one's top sits a trim step higher than
		# the last one's, so the overlapping tops never share a plane (they z-fought).
		# Its sides stand out a step further too.
		var ptop: float = base + 0.05 + BuildingDetail.TRIM_STEP * float(placed % 8)
		var pout: float = 0.3 + BuildingDetail.TRIM_STEP * float(placed % 8)
		body.abox(Vector3(lr.position.x - pout, lo - 1.2, lr.position.y - pout), Vector3(lr.size.x + pout * 2.0, ptop - lo + 1.2, lr.size.y + pout * 2.0))
		if not house and ptop - lo > 1.3:
			_plinth_trim(body, lr.grow(pout), lo, ptop)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(lr.size.x + 0.6, top - lo + 1.2, lr.size.y + 0.6)
		cs.shape = box
		cs.position = Vector3(lr.get_center().x, (top + lo - 1.2) * 0.5, lr.get_center().y)
		sb.add_child(cs)
		placed += 1
		stats["tallest"] = maxi(int(stats["tallest"]), int(bd["floors"]))
		# Junk keeps off its footprint, piece by piece (the cell keeps its trash look and the rest of
		# its junk): world footprints in the tile's ground frame (YardKeepOut.add_world).
		foot.append([fr, Rect2(lr.position - Vector2(0.3, 0.3), lr.size + Vector2(0.6, 0.6))])
	if placed == 0:
		node.free()
		return
	stats["tiles"] += 1
	stats["buildings"] += placed
	await BuildBudget.check("town:outskirts mesh")  # [v6qa]
	var mi := MeshInstance3D.new()
	mi.name = "Buildings"
	mi.mesh = body.mesh()
	mi.material_override = material()
	mi.set_meta("no_collide", true)
	node.add_child(mi)
	var tile := StreetTile.new()
	tile.walls = mi
	var street := PackedInt32Array()
	for key: Vector2i in blocks:
		var land := _street_cells(key)
		# Local block centres lie at -36 or 0 on each axis. Split
		# on the roads, in the same order as building_city.gdshader.
		var quadrant := (key - tk * 2 + Vector2i.ONE).clampi(0, 1)
		tile.streets[quadrant.x + 2 * quadrant.y] = land
		if blocks[key]:
			street.append_array(land)
	if not det.empty():
		var dm := MeshInstance3D.new()
		dm.name = "Detail"
		dm.mesh = det.mesh()
		dm.material_override = material()
		dm.visibility_range_end = DETAIL_RANGE
		dm.visibility_range_end_margin = 20.0
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dm.set_meta("no_collide", true)
		node.add_child(dm)
		tile.trim = dm
	_repair_tiles.append(tile)
	_repair_streets(tile)
	if not damage.empty():
		# Keep the skyline at its original range. On intact roofs only
		# the loose debris changes, at the same distance as other details.
		var cap := MeshInstance3D.new()
		cap.name = "RoofDamage"
		cap.mesh = damage.mesh()
		cap.material_override = material()
		if not broken_top:
			cap.visibility_range_end = DETAIL_RANGE
			cap.visibility_range_end_margin = 20.0
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cap.set_meta("no_collide", true)
		_roof_cells[cap] = street
		node.add_child(cap)
		tile.cap = cap
		if broken_top and LowMerge.wanted():
			var both := BuildingDetail.Geo.new()
			both.v = body.v + damage.v
			both.n = body.n + damage.n
			both.c = body.c + damage.c
			both.u = body.u + damage.u
			both.u2 = body.u2 + damage.u2
			tile.plain = mi.mesh
			tile.joined = both.mesh()
		_fit_roof(tile)
	node.move_child(sb, -1)  # [v6qa] (the body last, as before)


# --- Waterfront ---------------------------------------------------------------------------------

const WATERFRONT_R: float = 300.0
const Wharf := preload("res://planet/sites/wharf_timber.gd")

## [art3] An old harbour's edge (art/concept/world_target.jpg): along every lake shore round the
## town, weathered timber pilings stand in the shallows, some still carrying a bent iron railing
## or the last planks of a jetty. Everything stands inside lake cells, at least 1.5 m out from the
## shore edge (no colliders: Lumi's ground ends at the bank). One mesh, the city material, no shadows.
func _build_waterfront() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 9091
	var g := BuildingDetail.Geo.new()
	var inv: Transform3D = site_xf.affine_inverse()
	var hub: Vector3 = site_xf.basis.y.normalized()
	var wood := Color(0.2, 0.16, 0.12)
	var n_p: int = 0
	for c: int in grid.cells_within(hub, WATERFRONT_R):
		if cells.state[c] != 5 or cells.has_flag(c, SphereCells.F_SITE):
			continue  # dry, or a wet cell under the pad
		var cd: Vector3 = grid.centers[c].normalized()
		for o: int in grid.neighbors(c):
			if cells.state[o] == 5:
				continue
			var od: Vector3 = grid.centers[o].normalized()
			var half: float = cd.angle_to(od) * R * 0.5  # centre to the shared edge
			var to_land: Vector3 = (od - cd * od.dot(cd)).normalized()
			var side: Vector3 = cd.cross(to_land).normalized()
			var roll: float = rng.randf()
			var count: int = rng.randi_range(1, 3) if roll < 0.75 else 0
			var jetty: bool = roll > 0.9 and half > 4.0
			var rail: bool = roll < 0.22
			var prev := Transform3D.IDENTITY
			var prev_top: float = 0.0
			for k: int in count:
				var out_m: float = rng.randf_range(1.6, minf(3.6, half - 0.6))
				var along_m: float = (float(k) - float(count - 1) * 0.5) * 2.1 + rng.randf_range(-0.4, 0.4)
				var top_m: float = rng.randf_range(0.5, 1.7)
				var p := _piling(g, inv, cd, to_land * (half - out_m) + side * along_m, top_m, rng, wood)
				n_p += 1
				if rail and k > 0:
					Wharf.rails(g, prev, p, prev_top, top_m, rng.randf_range(0.0, 0.5), rng.randf_range(0.0, 0.35))
				prev = p
				prev_top = top_m
			if jetty:
				# What is left of a jetty: pairs of piles walking out over the water, a few planks.
				var last: Array[Transform3D] = []
				for j: int in rng.randi_range(2, 4):
					var out_j: float = 2.0 + float(j) * 2.4
					if out_j > half * 2.0 - 1.0:
						break
					var row: Array[Transform3D] = []
					var intact := 0
					for sgn: int in 2:
						var q := _piling(g, inv, cd, to_land * (half - out_j) + side * (0.9 if sgn == 0 else -0.9), 0.95, rng, wood)
						row.append(q)
						n_p += 1
						if not last.is_empty() and rng.randf() < 0.7:
							Wharf.joist(g, last[sgn], q)
							intact += 1
					if rng.randf() < 0.6:
						Wharf.planks(g, row, last, intact == 2, rng.randi_range(1, 3))
					last = row
	stats["pilings"] = n_p
	if g.empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "Waterfront"
	mi.mesh = g.mesh()
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 320.0
	mi.visibility_range_end_margin = 20.0
	mi.set_meta("no_collide", true)
	add_child(mi)


## One leaning timber pile at tangent offset `off` (world metres) from the lake cell centre `cd`,
## from under the water to top_m above it. Fittings follow the pile's own
## axis from its foot at the waterline, including on a leaning post.
func _piling(g: BuildingDetail.Geo, inv: Transform3D, cd: Vector3, off: Vector3, top_m: float, rng: RandomNumberGenerator, wood: Color) -> Transform3D:
	var d: Vector3 = (cd * R + off).normalized()
	var water: Vector3 = d * (R + terrain.height(d) - SphereWater.BELOW_LAND)
	var up: Vector3 = (inv.basis * d).normalized()
	var foot: Vector3 = inv * water
	var lean: Vector3 = Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12))
	var b := Basis(Quaternion(Vector3.UP, (up + lean).normalized()))
	var r: float = rng.randf_range(0.136, 0.194)
	var post := Transform3D(b, foot)
	Wharf.post(g, post, top_m, r, wood.lightened(rng.randf_range(0.0, 0.18)))
	return post
