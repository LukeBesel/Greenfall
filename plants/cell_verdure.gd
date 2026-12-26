class_name CellVerdure
extends Node3D
## [v6life] Cleaned ground comes back to life on the globe (owner item 58: the part the player
## cleans has to feel wonderful). Every clean land cell has a "green" amount (SphereCells.green,
## the cells texture's R channel) that grows by itself over the next minutes and rises with the
## cell's hex level:
##   Clean -> patches of young grass creep in;  Planted -> most of the cell is grass;
##   Growing -> a closed sward;  Sustained / Thriving -> lush, with more flowers.
## The ground shader (planet/sphere/sphere_ground.gdshader) draws the grass where a soft noise
## mask is under the cell's green, so it spreads out from seed patches; mask() here is the same
## noise on the CPU, so the grass tufts and small flowers of this node stand exactly in the green
## patches and come up as the edge passes them. The far shell and the map read the same value
## (planet/sphere/sphere_shell.gd), so a cleaned district reads green from far away.
## Nothing is saved: green derives from the cell's state and level. On load a clean cell is fully
## grown; only cells cleaned or levelled in this session grow in.
## [art7] What stands on the green (the look only; green, its timing and the mask are as they were):
## the plants of the flora kit (plants/flora_kit.gd, art/models/flora), one MultiMesh per kit mesh
## and one shared material. A cell's spots are fixed by its id; what stands on a spot follows how
## far inside the green it is (cover): moss and pioneer weeds ahead of the grass edge, then grass
## clumps of mixed height, flowers in drifts (one or two kinds and colours per area), ferns in the
## damp hollows, bushes, saplings, young trees and grown ones. Small plants stand within `_rings`
## cells of Lumi (full blades within GRASS_NEAR, cards beyond); bushes and trees out to `_far`
## rings, low-detail past the near rings. Built a few cells a frame under a time budget and touched
## again only when that cell's green or its distance band changes.
## [regions] What grows where: each part of the planet has its own plant community (the nearest
## base's, or the marsh, dust or frost land's; plants/flora_regions.gd, data/life.json "flora"):
## its trees, bushes, flower drifts and petal colours, grass height and how dry its leaves are.
## Communities blend at their edges, patch by patch. Flowers come in drifts a few metres across
## that open from their middle as a cell goes from Blooming to Thriving.

## Green a cell grows to, per hex level 0..5 (a clean cell that HexLevels doesn't track counts as 1).
## These come from data/life.json "ground" (core/life_cfg.gd); the values here are the fallbacks.
static var TARGET: Array[float] = LifeCfg.floats("ground", "green_per_level", [0.0, 0.34, 0.52, 0.72, 0.86, 1.0], 6)
## Average green gained per second. A planet can bring the first growth forward.
static var GROW_PER_S: float = 1.0 / maxf(1.0, LifeCfg.num("ground", "grow_s", 340.0))
static var SHOOT_S: float = LifeCfg.num("ground", "shoot_s", 0.0)
static var SHOOT_SHARE: float = LifeCfg.num("ground", "shoot_share", 0.0)
const TICK_S: float = 0.5
## Grass tufts per cell and the rings of cells round Lumi that carry them, per quality preset.
static var TUFTS: Array[int] = LifeCfg.ints("ground", "tufts_per_cell", [44, 60, 80, 100], 4)
static var RINGS: Array[int] = LifeCfg.ints("ground", "tuft_rings", [3, 4, 5, 5], 4)
static var FLOWER_SHARE: float = LifeCfg.num("ground", "flower_share", 0.14)
const BUDGET_US: int = 1200
const MASK_F1: float = 0.11
const MASK_F2: float = 0.47

static var PETALS: Array[Color] = LifeCfg.colors("ground", "petals", [Color(0.98, 0.96, 0.9), Color(1.0, 0.86, 0.3), Color(0.96, 0.62, 0.78), Color(0.66, 0.6, 0.95), Color(1.0, 0.6, 0.3)])


## Re-reads the values for the current planet (LifeCfg.use_planet).
static func configure() -> void:
	TARGET = LifeCfg.floats("ground", "green_per_level", TARGET, 6)
	GROW_PER_S = 1.0 / maxf(1.0, LifeCfg.num("ground", "grow_s", 1.0 / GROW_PER_S))
	SHOOT_S = LifeCfg.num("ground", "shoot_s", 0.0)
	SHOOT_SHARE = LifeCfg.num("ground", "shoot_share", 0.0)
	TUFTS = LifeCfg.ints("ground", "tufts_per_cell", TUFTS, 4)
	RINGS = LifeCfg.ints("ground", "tuft_rings", RINGS, 4)
	FLOWER_SHARE = LifeCfg.num("ground", "flower_share", FLOWER_SHARE)
	PETALS = LifeCfg.colors("ground", "petals", PETALS)

var cells: SphereCells
var grid: SphereGrid
var terrain: SphereTerrain
var world: Node  # the slice (garden, patch, orbit)
var _bridge: BellfordBridge
var instant: bool = false  # dev / tests: green jumps to its target
var hex_r: float = 5.8
var stats: Dictionary = {"growing": 0, "blocks": 0, "build_us_max": 0, "tufts": 0}

var _own_ground: Array = []  # built bases with grows_at() (_on_site_built)
var _field: SphereField  # its keep_out knows every building's ground (_buildings)
var _added_seen: int = 0  # how many of YardKeepOut.added the plants have made room for
var _grow: Dictionary = {}  # cell -> current green 0..1 (still growing)
var _tick: float = 0.0
var _per: int = 44  # grass spots per cell
var _fper: int = 6  # flower spots per cell
var _rings: int = 3  # small plants: rings of cells round Lumi
var _far: int = 10  # bushes and trees: rings of cells round Lumi
var _kinds: Array[Dictionary] = []  # per kit mesh: {name, mm, free: Array[int], top: int}
var _kind_of: Dictionary = {}  # kit mesh name -> index in _kinds
var _inst: Dictionary = {}  # cell -> {kind index: PackedInt32Array of instance slots}
var _cache: Dictionary = {}  # cell -> its spots (see _make_cache)
var _todo: Dictionary = {}  # cell -> true: its plants need (re)writing
var _lumi_cell: int = -1
var _zone: Dictionary = {}  # cell in range -> 0 (round Lumi), 1 (near), 2 (far: bushes and trees only)
var _site_of: Dictionary = {}
var _shown: Dictionary = {}  # cell -> small plants standing on it
var _dev_k: float = 1.0  # dev (--life-green=F): every target times F, to look at an early stage
var regions: FloraRegions  # [regions] the plant communities (set up from data/life.json "flora")
var _region: Dictionary = {}  # cell in range -> its region (FloraRegions.region)


# --- The mask: the same value noise as the ground shader --------------------------------------

static func _vh(x: int, y: int, z: int) -> float:
	var h: int = (((x + 4096) * 73856093) & 0xFFFFFFFF) ^ (((y + 4096) * 19349663) & 0xFFFFFFFF) ^ (((z + 4096) * 83492791) & 0xFFFFFFFF)
	h ^= h >> 13
	h = (h * 1274126177) & 0xFFFFFFFF
	h ^= h >> 16
	return float(h & 0xFFFF) / 65535.0


static func vnoise(p: Vector3) -> float:
	var i: Vector3 = p.floor()
	var f: Vector3 = p - i
	f = f * f * (Vector3(3.0, 3.0, 3.0) - 2.0 * f)
	var x: int = int(i.x)
	var y: int = int(i.y)
	var z: int = int(i.z)
	var a: float = lerpf(lerpf(_vh(x, y, z), _vh(x + 1, y, z), f.x), lerpf(_vh(x, y + 1, z), _vh(x + 1, y + 1, z), f.x), f.y)
	var b: float = lerpf(lerpf(_vh(x, y, z + 1), _vh(x + 1, y, z + 1), f.x), lerpf(_vh(x, y + 1, z + 1), _vh(x + 1, y + 1, z + 1), f.x), f.y)
	return lerpf(a, b, f.z)


## 0..1 at a world point: grass stands where cover(green, mask) > 0.
static func mask(p: Vector3) -> float:
	return vnoise(p * MASK_F1) * 0.7 + vnoise(p * MASK_F2) * 0.3


## [light] Drifts: plants stand in clumps a few metres across with soil between them (the art
## direction: "clumps and drifts, never an even lawn"). The same noise in the ground shader thins
## the sward between the drifts. The bar a spot must clear falls as the land gets richer.
static func drift(p: Vector3) -> float:
	return vnoise(p * 0.4) * 0.6 + vnoise(p * 1.3) * 0.4


static func drift_bar(green: float) -> float:
	return lerpf(0.58, 0.34, smoothstep(TARGET[1], 1.0, green))


## How far inside the grass a point is (<= 0: bare; about 0.1: the edge has passed).
static func cover(green: float, m: float) -> float:
	return green * 1.5 - 0.05 - m


## [light] The hex level a green stands for, as a number that slides between the levels while a
## cell grows (1 Clean .. 5 Thriving; under 1 while the first green comes in). What stands on a
## cell follows this, so each level has its own look from the play camera:
##   1 Clean: bare clean soil, moss, the first weeds and thin young grass in patches;
##   2 Grassy: a short closed lawn;  3 Blooming: flowers in drifts, taller grass, the first bushes;
##   4 Lush: tall grass, ferns, bushes, saplings and young trees;  5 Thriving: grown trees.
static func stage_of(green: float) -> float:
	if green <= TARGET[1]:
		return green / maxf(TARGET[1], 0.001)
	for l: int in range(2, 6):
		if green <= TARGET[l]:
			return float(l - 1) + (green - TARGET[l - 1]) / maxf(TARGET[l] - TARGET[l - 1], 0.001)
	return 5.0


## What tree a tree spot carries at this green and cover: -1 none, 0 a sapling (from late
## Blooming), 1 a young tree (Lush), 2 a grown one (Thriving).
static func tree_age(green: float, k: float) -> int:
	var st: float = stage_of(green)
	if k < 0.35 or st < 2.7:
		return -1
	if st > 4.3 and k >= 0.5:
		return 2
	return 1 if st > 3.3 and k >= 0.45 else 0


## The green a cell grows to (0 for junk, water and hub ground).
static func target_of(state: int, level: int, flags: int) -> float:
	if not is_land_clean(state) or (flags & SphereCells.F_HUB) != 0:
		return 0.0
	return TARGET[clampi(maxi(level, 1), 1, 5)]


## Clean land: state 1 Clean, or 2-4, which the garden's self-sown plants give a cell as they come
## up (Garden._recount: planted, growing, restored). Those are greener, never bare: the first
## plant on a cleaned hex took its grass away (state 2 read as "not clean" here).
static func is_land_clean(state: int) -> bool:
	return state >= 1 and state <= 4


## A few pioneer plants root between the last pieces of junk before the ground itself
## greens. Keep those shoots through the final pickup, when green is still zero. This
## is strictly a visual floor for weeds and young grass, never a level or a clean cell.
static func sprout_share(state: int, left: float, flags: int) -> float:
	if (flags & SphereCells.F_HUB) != 0:
		return 0.0
	if state == PlanetData.State.JUNK:
		return smoothstep(0.22, 0.85, 1.0 - left)
	return 1.0 if is_land_clean(state) else 0.0


# --- Growth ------------------------------------------------------------------------------------

func setup(p_world: Node, globe: OrbitPlanet) -> void:
	name = "CellVerdure"
	configure()
	world = p_world
	_bridge = world.get_node_or_null("WendBridge") as BellfordBridge
	cells = globe.cells
	grid = globe.grid
	terrain = globe.terrain
	_field = globe.field
	hex_r = float(grid.hex_metrics().get("corner_m", 5.8)) * 0.92
	instant = DevHooks.has("life-grown")
	_dev_k = clampf(DevHooks.get_f("life-green", 1.0), 0.0, 1.0)
	for s: Dictionary in globe.sites:
		for c: int in s["cells"]:
			_site_of[c] = int(s["index"])
	regions = FloraRegions.from_cfg(LifeCfg.section("flora"))
	regions.radius = terrain.R
	for s: Dictionary in globe.sites:
		var e: Dictionary = HubPlan.entry(LifeCfg.planet_id, int(s["index"]))
		regions.add_hub(grid.centers[int(s["cell"])], str(e.get("id", "")), str(e.get("town", "")))
	seed_all()
	if globe.site_manager:
		globe.site_manager.site_built.connect(_on_site_built)
		for i: int in globe.site_manager.prefabs.size():
			var built: Variant = globe.site_manager.prefabs[i]
			if built is SitePrefab and is_instance_valid(built):
				_on_site_built(i, built)
	cells.cell_changed.connect(_on_cell)
	cells.green_changed.connect(_on_green)
	EventBus.hex_cleaned.connect(_on_cleaned)  # owner, 8 Dec: the green regrowth ring stays
	_build_meshes()


## The hex-complete moment gets a second beat: after the gold sweep, a slow soft green ring breathes
## out over the cell (the ground is about to turn). Only near Lumi; far crews' cells stay quiet.
## (Owner, 8 Dec: this green ring stays; it only looked busy when a dev hook cleaned five at once.)
func _on_cleaned(hid: int, center: Vector3, _bonus: BigNum) -> void:
	var patch: Variant = world.get("patch") if world else null
	if instant or not (patch is Node3D) or (patch as Node3D).global_position.distance_to(center) > 40.0:
		return
	if hid < 0 or hid >= cells.n or cells.state[hid] == 5:
		return
	var r: float = hex_r
	get_tree().create_timer(0.55).timeout.connect(func() -> void:
		Vfx.ring(center, r * 1.05, Color(0.55, 0.95, 0.45, 0.6), 1.7))


## Every clean cell at its full green (a load, a fresh start): one pass over the clean cells.
func seed_all() -> int:
	var st: PackedByteArray = cells.state
	var n: int = 0
	for s: int in range(1, 5):  # clean, and planted / growing / restored by the garden
		var i: int = st.find(s)
		while i >= 0:
			var g: int = int(target_of(s, cells.level[i], cells.flags[i]) * _dev_k * 255.0 + 0.5)
			if g != cells.green[i]:
				cells.set_green(i, g)
				n += 1
			i = st.find(s, i + 1)
	return n


func _on_cell(i: int) -> void:
	# Junk does not change the green texture. Only revisit the nearby plant batches.
	if int(_zone.get(i, 2)) < 2 and (_inst.has(i) or sprout_share(cells.state[i], cells.junk[i], cells.flags[i]) > 0.0):
		_todo[i] = true
	var want: float = target_of(cells.state[i], cells.level[i], cells.flags[i]) * _dev_k
	var have: float = float(cells.green[i]) / 255.0
	if want <= 0.0:
		if cells.green[i] != 0:
			cells.set_green(i, 0)
		_grow.erase(i)
		return
	if have + 0.002 >= want:
		return
	if instant:
		cells.set_green(i, int(want * 255.0 + 0.5))
	elif not _grow.has(i):
		_grow[i] = have


## Show the start of recovery while the player can still see this block.
## Integrate across both boundaries in one tick, including on a slow frame.
## Only the visual green channel uses this clock. A level-up cannot replay it.
static func next_green(now: float, dt: float, first: float) -> float:
	var linear := now + GROW_PER_S * dt
	if now >= first or SHOOT_S <= 0.0 or SHOOT_SHARE <= 0.0 or SHOOT_SHARE >= 1.0:
		return linear
	var target := first * SHOOT_SHARE
	var initial_rate := target / SHOOT_S
	if initial_rate <= GROW_PER_S:
		return linear
	if now < target:
		var left := (target - now) / initial_rate
		if dt <= left:
			return now + dt * initial_rate
		dt -= left
		now = target
	var settle_rate := (first - target) / (first / GROW_PER_S - SHOOT_S)
	var remaining := (first - now) / settle_rate
	if dt < remaining:
		return now + dt * settle_rate
	return first + (dt - remaining) * GROW_PER_S


## A crew robot planted or watered this cell: its green catches up with its level at TEND_SPEED for
## a while, so the ground turns while the robot is still there. Not saved.
const TEND_SPEED: float = 6.0
const TEND_S: float = 40.0
var _clock: float = 0.0
var _tend: Dictionary = {}  # cell -> clock time until which it grows fast


func tend(i: int) -> void:
	_tend[i] = _clock + TEND_S


## Advances growing cells by dt seconds. Returns how many cells are still growing.
func step(dt: float) -> int:
	_clock += dt
	if _grow.is_empty():
		return 0
	var done: Array[int] = []
	for i: int in _grow:
		var want: float = target_of(cells.state[i], cells.level[i], cells.flags[i]) * _dev_k
		var cur: float = minf(next_green(float(_grow[i]), dt * (TEND_SPEED if float(_tend.get(i, -1.0)) > _clock else 1.0), TARGET[1] * _dev_k), want)
		_grow[i] = cur
		var b: int = int(cur * 255.0 + 0.5)
		if cur >= want:
			cells.set_green(i, b)
			done.append(i)
		elif b - cells.green[i] >= 3:
			cells.set_green(i, b)
	for i: int in done:
		_grow.erase(i)
		if float(_tend.get(i, INF)) <= _clock:
			_tend.erase(i)
	stats["growing"] = _grow.size()
	return _grow.size()


func growing(i: int) -> bool:
	return _grow.has(i)


# --- The plants ----------------------------------------------------------------------------------

## Spot classes (what a spot can carry).
enum { C_TREE, C_BUSH, C_FLOWER, C_MOSS, C_WEED, C_FERN, C_TALL, C_GRASS }
## Full blades within this many rings of Lumi; the far grass card beyond.
const GRASS_NEAR: int = 2
## Rings of cells that carry bushes and trees, per quality preset.
const FAR_RINGS: Array[int] = [9, 11, 13, 14]
const PIONEERS: int = 8  # moss, weeds and ferns per cell
## [light] The planet-wide mix the "meadow" community started from (indices into FloraKit.TREES:
## birch, oak, pine); kept for the kit's checks (tests/test_flora_kit.gd).
const TREE_MIX: Array[int] = [0, 1, 2, 1, 0, 2, 1, 0]
const FLOWER: String = "flower_daisy"
const BUSH: String = "bush_a"
const WOODS: Array[int] = [0, 1, 2]  # FloraKit.TREES: birch, oak, pine
## A tree's size by age (sapling, young, grown) as a share of the grown mesh, at the start and the end of that age.
const TREE_SIZE: Array = [[0.16, 0.3], [0.42, 0.62], [0.78, 1.0]]
## The widest oak's crown reaches this far (m), multiplied by the spot and age scales.
const CROWN_M: float = 4.1
## A tree beside a house, as a share of its full size.
const SMALL_TREE: float = 0.5
## [regions] Which species, bushes and flowers an area grows comes from its community
## (FloraRegions); the old one fixed planet-wide tree mix is the "meadow" community's now.
const YELLOW := Color(1.0, 0.82, 0.22)
## [regions] A flower drift: its spots lie within this share of the cell's radius of its middle.
const DRIFT_R: float = 0.34
## Most flower spots a community asks for, per FLOWER_SHARE (sizes the flower batches).
const FLOWER_K_MAX: float = 1.6
const ZERO := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


func _build_meshes() -> void:
	var q: int = clampi(Settings.quality, 0, 3)
	_per = TUFTS[q]
	_fper = maxi(2, int(round(_per * FLOWER_SHARE)))
	_rings = RINGS[q]
	_far = maxi(FAR_RINGS[q], _rings)
	var near: int = 1 + 3 * _rings * (_rings + 1) + 6
	var close: int = 1 + 3 * GRASS_NEAR * (GRASS_NEAR + 1) + 8
	var far: int = 1 + 3 * _far * (_far + 1) + 6
	var mat: ShaderMaterial = FloraKit.material()
	# [light] The kit drawn inside the perf track's budget (docs/PERFORMANCE.md "What the art overhaul
	# costs": it was 34 surfaces and 19 shadow casters before anything grew): 12 surfaces, 3 shadow
	# casters. One grass, one seed-head grass, weed, fern, one flower, one bush; per species one
	# crown mesh for every age (a sapling is the grown tree small) and its far twin. Shadows only
	# from the near trees (within `_rings` cells of Lumi, about 40 m).
	_kind("grass_lod", near * _per, mat, false)
	@warning_ignore("integer_division")
	_kind("grass_b", near * (_per / 2 + 2), mat, false)  # [regions] seed heads: up to half the clumps (marsh, yards)
	for nm: String in ["moss", "weed", "fern"]:
		_kind(nm, near * PIONEERS, mat, false)
	for nm: String in FloraKit.FLOWERS:
		_kind(nm, near * int(ceil(_fper * FLOWER_K_MAX)), mat, false)
	var fade: ShaderMaterial = FloraKit.material_near_fade()  # [regions] crowns thin out in front of the camera
	for nm: String in FloraKit.BUSHES:
		_kind(nm, far * 3, fade, true)
	for sp: int in FloraKit.TREES.size():
		for age: int in 3:
			_kind(FloraKit.tree(sp, age, false), (near + 12) * 2 if age > 0 else far * 2, fade, age > 0)
			if age > 0:
				_kind(FloraKit.tree(sp, age, true), far * 2, mat, true)


## Triangles the plants draw now (instances shown times their mesh's triangles), for the budget.
func triangles() -> int:
	var n: int = 0
	for k: Dictionary in _kinds:
		n += int(k["tris"]) * (int(k["top"]) - (k["free"] as Array).size())
	return n


## Counted once per kind. Reading the meshes back from the graphics card on every frame that wrote
## plants held each of those frames for about 30 ms, and for over a second in a grown town.
static func _tris_of(mesh: Mesh) -> int:
	var n: int = 0
	for si: int in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(si)
		@warning_ignore("integer_division")
		n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


func _kind(nm: String, count: int, mat: Material, shadow: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true  # white, never changed: on the Compatibility renderer custom data alone reads as 1
	mm.use_custom_data = true
	mm.mesh = FloraKit.mesh(nm)
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r: float = terrain.R + 200.0
	mi.custom_aabb = AABB(Vector3(-r, -r, -r), Vector3(r, r, r) * 2.0)
	mi.top_level = true
	add_child(mi)
	var free: Array[int] = []
	_kind_of[nm] = _kinds.size()
	_kinds.append({"name": nm, "mm": mm, "free": free, "top": 0, "cap": count, "tris": _tris_of(mm.mesh)})


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= TICK_S:
		step(_tick)
		_tick = 0.0
		_track()
	# One budget for both. No plants while buildings are still to be looked at: the next one may
	# stand by the same cell, and its plants would be worked out twice.
	var t0: int = Time.get_ticks_usec()
	if _make_room(t0) and not _todo.is_empty():
		_drain(t0)


func _track() -> void:
	var patch: Variant = world.get("patch") if world else null
	if not (patch is Node3D) or not (patch as Node3D).is_inside_tree():
		return
	var c: int = grid.cell_at_from((patch as Node3D).global_position, _lumi_cell)
	if c == _lumi_cell:
		return
	_lumi_cell = c
	var around: PackedInt32Array = grid.cells_around(c, _far)  # ring by ring, the nearest first
	var n_close: int = 1 + 3 * GRASS_NEAR * (GRASS_NEAR + 1)
	var n_near: int = 1 + 3 * _rings * (_rings + 1)
	var now: Dictionary = {}
	for idx: int in around.size():
		var j: int = around[idx]
		var z: int = 0 if idx < n_close else (1 if idx < n_near else 2)
		now[j] = z
		if int(_zone.get(j, -1)) != z and (cells.green[j] > 0 or _inst.has(j) or
				(z < 2 and sprout_share(cells.state[j], cells.junk[j], cells.flags[j]) > 0.0)):
			_todo[j] = true
	for j: int in _zone:
		if not now.has(j):
			_release(j)
	_zone = now
	for j: int in _cache.keys():
		if not now.has(j):
			_cache.erase(j)
	for j: int in _region.keys():
		if not now.has(j):
			_region.erase(j)


func _on_green(i: int) -> void:
	if _zone.has(i):
		_todo[i] = true


## Takes a cell's plants down and frees their instance slots.
func _release(c: int) -> void:
	_todo.erase(c)
	_shown.erase(c)
	if not _inst.has(c):
		return
	var held: Dictionary = _inst[c]
	_inst.erase(c)
	for ki: int in held:
		_give_back(ki, held[ki], 0)
	stats["blocks"] = _inst.size()


## Slots [from..] of `slots` go back to the kind's free list, hidden.
func _give_back(ki: int, slots: PackedInt32Array, from: int) -> void:
	var k: Dictionary = _kinds[ki]
	var mm: MultiMesh = k["mm"]
	var free: Array[int] = k["free"]
	for i: int in range(from, slots.size()):
		mm.set_instance_transform(slots[i], ZERO)
		free.append(slots[i])


func _drain(t0: int) -> void:
	var ht: int = Hitch.t()
	for c: int in _todo.keys():
		if not _write_block(c, t0 + BUDGET_US):
			break  # stays in _todo; its search goes on next frame
		_todo.erase(c)
		if Time.get_ticks_usec() - t0 > BUDGET_US:
			break
	stats["build_us_max"] = maxi(int(stats["build_us_max"]), Time.get_ticks_usec() - t0)
	stats["blocks"] = _inst.size()
	var total: int = 0
	for c: int in _shown:
		total += int(_shown[c])
	stats["tufts"] = total
	stats["tris"] = triangles()
	stats["surfaces"] = _kinds.size()
	Hitch.mark("verdure tufts", ht)


## [tw-sea] A base that brings ground of its own (an island in its own sea, Tidewell's TideSite) says
## where wild plants may stand on it: grows_at(site-local point) -> bool, true beyond its `radius`.
## Cells that chose their spots before it stood choose again.
func _on_site_built(_i: int, prefab: SitePrefab) -> void:
	if prefab.content == null:
		return
	_own_ground = _own_ground.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	for n: Node in prefab.content.get_children():
		if n is VerdanceSite:
			_choose_again((n as Node3D).global_position, (n as VerdanceSite).town_r + 2.0, true)
			continue
		if not n.has_method("grows_at"):
			continue
		keep_ground(n as Node3D, (n as Node3D).global_position, float(n.get("radius")))


## Something that says where wild plants may stand near it: owner.grows_at(owner-local point) -> bool,
## asked until it is freed. Cells within reach_m of `at` (world) choose their spots again.
func keep_ground(owner_: Node3D, at: Vector3, reach_m: float) -> void:
	if not _own_ground.has(owner_):
		_own_ground.append(owner_)
	if grid != null and terrain != null:
		_choose_again(at, reach_m, false)


## The cells within `r` metres of a base that has just come up pick their plants' spots again: chosen
## before its slabs and streets were known, leaf tips stuck up through the paving.
func _choose_again(at: Vector3, r: float, site_cells: bool) -> void:
	var reach: float = (r + hex_r) / terrain.R
	for c: int in _cache.keys():
		if site_cells and not cells.has_flag(c, SphereCells.F_SITE):
			continue
		if grid.centers[c].normalized().distance_to(at.normalized()) < reach:
			_cache.erase(c)
			_release(c)
			_todo[c] = true


## Where plants may stand in a cell: off a town's paving and lot plates, off the garden's mounds.
func _spot_ok(c: int, p: Vector3, towns: Array, slots: PackedInt32Array, garden: Garden) -> bool:
	for s: int in slots:
		if garden.slot_pos[s].distance_squared_to(p) < 0.8 * 0.8:
			return false
	for own: Variant in _own_ground:  # a base Lumi has left is freed: untyped, or the loop itself fails on it
		if is_instance_valid(own) and not own.call("grows_at", (own as Node3D).global_transform.affine_inverse() * p):
			return false
	if not cells.has_flag(c, SphereCells.F_SITE):
		return true
	for t: Array in towns:
		var vs: VerdanceSite = t[0]
		var loc: Vector3 = (t[1] as Transform3D) * p
		if Vector2(loc.x, loc.z).length() > vs.town_r + 2.0:
			continue
		if Garden.paved(vs.layout, loc.x, loc.z):
			return false
		var lots: Variant = vs.get("_lots")
		for lot: Dictionary in lots if lots is Array else []:
			var d: Vector2 = (Vector2(loc.x, loc.z) - (lot["c"] as Vector2)).abs()
			if maxf(d.x, d.y) < Garden.LOT_HALF + 0.3:
				return false
	return true


## Whether a town's own lots and paving decide at p (_spot_ok). The site flag reaches some 40 m
## further, over the first houses of the outskirts.
func _on_town_plan(p: Vector3, towns: Array) -> bool:
	for t: Array in towns:
		var loc: Vector3 = (t[1] as Transform3D) * p
		if Vector2(loc.x, loc.z).length() <= (t[0] as VerdanceSite).town_r + 2.0:
			return true
	return false


## Every building's ground on this globe (the junk keep-out), or null.
func _buildings() -> YardKeepOut:
	return _field.keep_out.get_object() as YardKeepOut if _field and _field.keep_out.is_valid() else null


## Buildings that came after the plants round them (the land between the bases decided after a load,
## a town built as Lumi comes near, a hall Lumi builds): the cells there choose their spots again.
## False while some are left to look at (the budget counts from t0).
func _make_room(t0: int) -> bool:
	var ko: YardKeepOut = _buildings()
	if ko == null or _lumi_cell < 0:
		return true
	var lumi: Vector3 = grid.centers[_lumi_cell] * terrain.R
	var reach: float = (_far + 2) * hex_r * 2.0
	while _added_seen < ko.added.size() and Time.get_ticks_usec() - t0 < BUDGET_US:
		var a: Vector4 = ko.added[_added_seen]
		_added_seen += 1
		var at := Vector3(a.x, a.y, a.z)
		if at.distance_to(lumi) > reach + a.w:
			continue  # no plants stand that far out
		for c: int in grid.cells_within(at, a.w + CROWN_M + hex_r):
			if _cache.erase(c):
				_todo[c] = true
	return _added_seen >= ko.added.size()


## Whether a building takes the spot at `d`. Past a town's own lots nothing else keeps plants out of
## the houses. The keep-out's footprints reach FOOT_GROW_M past the walls: a trunk or a bush stays
## outside, small plants may come up to the wall. (A hall's floor has no such edge.)
func _in_building(ko: YardKeepOut, d: Vector3, cl: int) -> bool:
	if ko.bare_ground(d):
		return true
	var inside: bool = ko.in_building(d)
	if cl == C_TREE and not inside:
		for q: Vector3 in _ring(d, YardKeepOut.FOOT_GROW_M):
			if ko.bare_ground(q):
				return true
	elif cl > C_BUSH and inside:
		for q: Vector3 in _ring(d, YardKeepOut.FOOT_GROW_M * 0.7):
			if not ko.in_building(q):
				return false
	return inside


## Whether a crown this wide (metres from its trunk at `d`) reaches into a house or a hall.
func _crown_in_house(ko: YardKeepOut, d: Vector3, crown: float) -> bool:
	for q: Vector3 in _ring(d, crown - YardKeepOut.FOOT_GROW_M):
		if ko.in_house(q) or ko.bare_ground(q):
			return true
	return false


## Eight directions r metres round d.
func _ring(d: Vector3, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var f: Basis = SphereGrid.frame(d)
	for k: int in 8 if r > 0.0 else 0:
		out.append(d + (f.x * cos(k * PI * 0.25) + f.z * sin(k * PI * 0.25)) * r / terrain.R)
	return out


## Both approaches are outside the town pavement test. Leave room for a
## mature crown even before the repair, so a returning player can see the span.
func _on_span(p: Vector3, cl: int, size: float, rr: float) -> bool:
	var q := _bridge.to_local(p)
	# The walkable deck extends half a metre past both ends of the mesh.
	var margin := 0.6
	if cl == C_TREE:
		margin += CROWN_M * size * (0.85 + 0.3 * rr)
	elif cl == C_BUSH:
		margin += 1.27 * size
	var end := maxf(-q.x, q.x - _bridge.length)
	if end < margin and absf(q.z) < _bridge.width * 0.5 + margin:
		return true
	if _bridge.control_bay.has_area() and _bridge.control_bay.grow(margin).has_point(Vector2(q.x, q.z)):
		return true
	# Let plants soften the crumbling ends, keeping both wheel tracks
	# and the path to the repair panel clear before and after the repair.
	var core := BellfordBridge.APPROACH_M * 0.56
	var taper := smoothstep(core, BellfordBridge.APPROACH_M, end)
	return end < BellfordBridge.APPROACH_M - 2.0 + margin and absf(q.z) < (_bridge.width * 0.5 - 0.4) * (1.0 - taper) + margin


## [regions] A cell's plant community weights and blended numbers (FloraRegions.region): the nearest
## bases' communities, and a marsh, dust or frost community by that land's share of the cells round it.
func region_of(c: int) -> Dictionary:
	var r: Variant = _region.get(c)
	if r != null:
		return r
	if regions == null:
		regions = FloraRegions.from_cfg(LifeCfg.section("flora"))
	var share: Dictionary = {}
	if grid != null and regions.edge_rings > 0 and not regions.biome_comm.is_empty():
		var land: int = 0
		for n: int in grid.cells_around(c, regions.edge_rings):
			if cells.state[n] == 5:
				continue
			land += 1
			var b: int = cells.biome[n]
			if regions.biome_comm.has(b):
				share[b] = int(share.get(b, 0)) + 1
		for b: Variant in share:
			share[b] = float(share[b]) / float(maxi(land, 1))
	var reg: Dictionary = regions.region(regions.weights(grid.centers[c] if grid != null else Vector3.UP, share))
	_region[c] = reg
	return reg


## [regions] Which of the cell's communities a spot at `p` takes: a slow noise (patches some tens of
## metres across, so a border between two is a ragged mix of patches) with a little per-spot jitter.
static func comm_u(p: Vector3, rr: float) -> float:
	return clampf(vnoise(p * 0.021 + Vector3(5.1, -2.3, 8.7)) * 1.7 - 0.35 + (rr - 0.5) * 0.2, 0.0, 0.999)


## The cell's spots: per spot its class, a full-size transform on the ground (local up from the
## spot's own direction: the world is a sphere), the mask there and a random. Classes come in a
## fixed order from one seeded generator (trees, bushes, then the small plants), so a far cell
## that only needed its trees grows the rest later and gets the same plants. The search is
## resumable: it stops at `deadline_us` (Time.get_ticks_usec) and goes on next frame, so a town
## cell (paving and lot checks per spot) never costs one frame more than the budget.
func _make_cache(c: int, small: bool, deadline_us: int = 0x7FFFFFFFFFFFFFFF) -> Dictionary:
	var garden: Garden = world.get("garden") as Garden if world else null
	var slots: PackedInt32Array = garden.hex_slots[c] if garden and garden.hex_slots.has(c) else PackedInt32Array()
	var e: Dictionary = _cache.get(c, {})
	if e.is_empty() or int(e["slots"]) != slots.size():
		var r0 := RandomNumberGenerator.new()
		r0.seed = c * 7919 + 13
		var x0: Array[Transform3D] = []
		# [regions] how many of each the cell has follows its community (1 = the kit as before)
		var rk: Dictionary = region_of(c)["k"]
		var tk: float = clampf(float(rk["tree_k"]), 0.0, 1.5)
		var n_tree: int = (1 if r0.randf() < 0.62 * tk else 0) + (1 if r0.randf() < 0.2 * tk else 0)
		var n_bush: int = int(r0.randf() * 2.7 * clampf(float(rk["bush_k"]), 0.0, 1.6))
		# three drift centres for the flowers of this cell (tangent metres from its middle)
		var d0 := PackedVector2Array()
		var dp := PackedVector3Array()
		var up0: Vector3 = grid.centers[c]
		var f0: Basis = SphereGrid.frame(up0)
		for k: int in 3:
			var da: float = r0.randf() * TAU
			var dv: Vector2 = Vector2(cos(da), sin(da)) * sqrt(r0.randf()) * hex_r * 0.6
			d0.append(dv)
			dp.append(terrain.ground((up0 + (f0.x * dv.x + f0.z * dv.y) / terrain.R).normalized()))
		var moss_n: int = clampi(int(round(3.0 * float(rk["moss_k"]))), 0, 6)
		var fern_n: int = clampi(int(round(2.0 * float(rk["fern_k"]))), 0, 5)
		var weed_n: int = clampi(PIONEERS - moss_n - fern_n, 1, 3)
		@warning_ignore("integer_division")
		var tall_n: int = clampi(int(round(float(_per / 5) * float(rk["tall_k"]))), 0, _per / 2)
		var flower_n: int = clampi(int(round(_fper * float(rk["flower_k"]))), 0, int(ceil(_fper * FLOWER_K_MAX)))
		e = {"xf": x0, "m": PackedFloat32Array(), "dr": PackedFloat32Array(), "rnd": PackedFloat32Array(), "cls": PackedByteArray(), "slots": slots.size(), "rng": r0,
			"plan": [[C_TREE, n_tree], [C_BUSH, n_bush], [C_FLOWER, flower_n], [C_MOSS, moss_n], [C_WEED, weed_n], [C_FERN, fern_n], [C_TALL, tall_n], [C_GRASS, _per - tall_n]],
			"phase": 0, "made": 0, "attempt": 0, "drifts": d0, "dpos": dp, "done": false, "small": false}
	var in_town: bool = cells.has_flag(c, SphereCells.F_SITE)
	var towns: Array = garden._towns() if garden and in_town else []
	var rng: RandomNumberGenerator = e["rng"]
	var up: Vector3 = grid.centers[c]
	var f: Basis = SphereGrid.frame(up)
	var ko: YardKeepOut = _buildings()
	var near_span := _bridge != null and _bridge.global_position.distance_squared_to(up * terrain.R) < pow(_bridge.length + BellfordBridge.APPROACH_M + 20.0, 2.0)
	var xf: Array[Transform3D] = e["xf"]
	var ms: PackedFloat32Array = e["m"]
	var rnd: PackedFloat32Array = e["rnd"]
	var drs: PackedFloat32Array = e["dr"]
	var cls: PackedByteArray = e["cls"]
	var plan: Array = e["plan"]
	var drifts: PackedVector2Array = e["drifts"]
	var last: int = plan.size() if small else 2
	var phase: int = e["phase"]
	var timed_out: bool = false
	while phase < last:
		var cl: int = plan[phase][0]
		var want: int = plan[phase][1]
		if int(e["made"]) >= want or int(e["attempt"]) >= want * 2 + 2:
			phase += 1
			e["made"] = 0
			e["attempt"] = 0
			continue
		if Time.get_ticks_usec() > deadline_us:
			timed_out = true
			break
		e["attempt"] = int(e["attempt"]) + 1
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * hex_r
		var yaw: float = rng.randf() * TAU
		var size: float = rng.randf_range(0.75, 1.25)
		var rr: float = rng.randf()
		var off := Vector2(cos(a), sin(a)) * r
		if cl == C_FLOWER:  # a drift round one of the cell's centres, thicker in its middle
			off = drifts[int(e["attempt"]) % drifts.size()] + Vector2(cos(a), sin(a)) * pow(r / hex_r, 1.5) * hex_r * DRIFT_R
		elif cl == C_TREE or cl == C_BUSH:
			off *= 0.8  # woody plants keep off the cell's rim (a restored cell's light seams run there)
		var d: Vector3 = (up + (f.x * off.x + f.z * off.y) / terrain.R).normalized()
		if grid.walk(d, c) != c:
			continue
		var p: Vector3 = terrain.ground(d)
		if not _spot_ok(c, p, towns, slots, garden):
			continue
		if cl == C_TREE and in_town:  # a trunk needs room: no paving or lot within 1.6 m either
			var fd: Basis = SphereGrid.frame(d)
			var clear: bool = true
			for k: int in 4:
				if not _spot_ok(c, p + (fd.x * cos(k * PI * 0.5) + fd.z * sin(k * PI * 0.5)) * 1.6, towns, slots, garden):
					clear = false
					break
			if not clear:
				continue
		# Consume the original spot even when the crossing or a building hides it. All
		# later plants then keep the same seeded positions and variants.
		e["made"] = int(e["made"]) + 1
		if near_span and _on_span(p, cl, size, rr):
			continue
		if ko and _in_building(ko, d, cl):
			continue
		# A house leaves next to no room for a full crown on its hex: a small tree stands beside it.
		# (In a town the lots and the paving already hold the trees back.)
		if ko and cl == C_TREE and not (in_town and _on_town_plan(p, towns)) and _crown_in_house(ko, d, CROWN_M * size * (0.85 + 0.3 * rr)):
			size *= SMALL_TREE
		var b: Basis = SphereGrid.frame(d).rotated(d, yaw).scaled(Vector3(size, size, size))
		xf.append(Transform3D(b, p - d * 0.03))
		ms.append(mask(p))
		drs.append(drift(p))
		rnd.append(rr)
		cls.append(cl)
	e["phase"] = phase
	e["m"] = ms
	e["dr"] = drs
	e["rnd"] = rnd
	e["cls"] = cls
	e["small"] = small and not timed_out
	e["done"] = not timed_out
	return e


## One or two kinds per area: a slow noise picks them, a spot now and then takes another.
static func _area_pick(p: Vector3, freq: float, salt: float, n: int, rr: float) -> int:
	var v: float = vnoise(p * freq + Vector3(salt, salt * 0.7, -salt))
	var i: int = int(clampf(v * 1.6 - 0.3, 0.0, 0.999) * n)
	return (i + 1 + int(rr * 97.0) % maxi(n - 1, 1)) % n if fmod(rr * 13.0, 1.0) < 0.14 else i


## [regions] The plant's random (0..1) and its land's dryness in one number for the shader
## (plants/flora.gdshader: the whole part is dryness in eighths, dithered by the random so a
## dryness between two steps comes out as a mix of the two, not a step at a cell's edge).
static func pack_rnd(rr: float, dry: float) -> float:
	var lv: int = clampi(int(floor(clampf(dry, 0.0, 1.0) * 8.0 + fmod(rr * 17.31, 1.0))), 0, 8)
	return float(lv) + minf(rr, 0.99)


## Writes a cell's plants. Returns false when its spot search ran out of time (it goes on next frame).
func _write_block(c: int, deadline_us: int = 0x7FFFFFFFFFFFFFFF) -> bool:
	var g: float = float(cells.green[c]) / 255.0
	var shoots: float = sprout_share(cells.state[c], cells.junk[c], cells.flags[c]) * minf(0.26, TARGET[1]) * _dev_k
	if not _zone.has(c) or (g <= 0.0 and (shoots <= 0.0 or int(_zone[c]) >= 2)):
		_release(c)
		return true
	var zone: int = _zone[c]
	var small: bool = zone < 2
	var garden: Garden = world.get("garden") as Garden if world else null
	var n_slots: int = (garden.hex_slots[c] as PackedInt32Array).size() if garden and garden.hex_slots.has(c) else 0
	var e: Dictionary = _cache.get(c, {})
	if e.is_empty() or int(e["slots"]) != n_slots or not bool(e["done"]) or (small and not bool(e["small"])):
		e = _make_cache(c, small, deadline_us)
		_cache[c] = e
		if not bool(e["done"]):
			return false
	var xf: Array[Transform3D] = e["xf"]
	var ms: PackedFloat32Array = e["m"]
	var rnd: PackedFloat32Array = e["rnd"]
	var drs: PackedFloat32Array = e["dr"]
	var cls: PackedByteArray = e["cls"]
	var bar: float = drift_bar(g)
	var old: Dictionary = _inst.get(c, {})
	var used: Dictionary = {}  # kind -> slots taken this time
	var cursor: Dictionary = {}  # kind -> how many of the old slots are taken again
	var shown: int = 0
	var gg: float = 0.75 + 0.5 * g
	var st: float = stage_of(g)
	var lawn: float = smoothstep(1.3, 2.0, st)     # the grass closes
	var bloom: float = smoothstep(2.3, 3.0, st)    # flowers, taller grass
	var lush: float = smoothstep(3.3, 4.0, st)     # ferns, tall clumps, young trees
	var thrive: float = smoothstep(4.3, 5.0, st)   # grown trees
	# [regions] the cell's communities, and how far its flower drifts have opened
	var reg: Dictionary = region_of(c)
	var rk: Dictionary = reg["k"]
	var comms: Array[Dictionary] = regions.comms
	var ids: PackedInt32Array = reg["ids"]
	var cm0: Dictionary = comms[ids[0]]
	var single: bool = ids.size() == 1
	var dpos: PackedVector3Array = e.get("dpos", PackedVector3Array())
	# Blooming opens the first drifts (the stage frame at 0.36 showed next to none), Lush most of them
	var bloom_open: float = (0.46 * bloom + 0.17 * lush + 0.07 * thrive) * clampf(0.55 + 0.45 * float(rk["flower_k"]), 0.6, 1.15)
	# per drift: how far it has opened (many stay shut), its community and its kind and colour
	var d_open := PackedFloat32Array()
	var d_comm: Array[Dictionary] = []
	var d_pick := PackedInt32Array()
	if bloom > 0.0:
		for q: int in dpos.size():
			# when this drift opens: about half by Blooming, most by Lush, nearly all at Thriving
			var act: float = clampf(vnoise(dpos[q] * 0.03 + Vector3(7.7, 1.3, -4.1)) * 1.3 - 0.15, 0.0, 1.0)
			d_open.append(clampf((bloom_open - act) * 2.2, 0.0, 1.0))
			var fc: Dictionary = cm0 if single else comms[FloraRegions.pick(reg, comm_u(dpos[q], 0.5))]
			d_comm.append(fc)
			d_pick.append(_area_pick(dpos[q], 0.045, 3.1, (fc["flowers"] as Array).size(), 0.5))
	for j: int in xf.size():
		var cl: int = cls[j]
		if not small and cl > C_BUSH:
			break  # the small plants come after the woody ones
		var local_green: float = maxf(g, shoots) if cl == C_WEED or cl == C_GRASS else g
		var k: float = cover(local_green, ms[j])
		var rr: float = rnd[j]
		# in a drift: 0 at its edge, 1 well inside (small plants only; moss and weeds go first, anywhere)
		var din: float = smoothstep(bar, bar + 0.16, drs[j])
		if cl > C_BUSH and cl != C_MOSS and cl != C_WEED and din <= 0.0:
			continue
		var t: Transform3D = xf[j]
		var o: Vector3 = t.origin
		var nm: String = ""
		var sc := Vector3.ONE
		var tint := Color.WHITE
		var cm: Dictionary = cm0 if single or cl == C_FLOWER else comms[FloraRegions.pick(reg, comm_u(o, rr))]
		match cl:
			C_GRASS:
				var s: float = smoothstep(0.0, 0.25, k)
				if s <= 0.0 or fmod(rr * 3.7, 1.0) >= float(cm["grass_k"]):  # dry land: sparse
					continue
				nm = "grass_lod"  # soft tussocks; the kit's grass_a stands six lone blades up out of each (spikes)
				# young and thin at Clean, a short even lawn at Grassy, longer from Blooming on
				var w: float = (0.6 + 0.3 * s) * (0.8 + 0.5 * rr) * lerpf(0.7, 1.0, lawn)
				var h: float = (0.16 + 0.2 * s) * lerpf(0.8, 1.0, lawn) * (1.0 + 0.45 * bloom + 0.35 * lush) * (0.7 + 0.6 * rr * rr) * float(cm["grass_h"])
				sc = Vector3(w, h, w)
			C_TALL:
				var s: float = smoothstep(0.02, 0.3, k) * maxf(bloom * 0.6, lush)  # seed heads: a few at Blooming, all at Lush
				if s <= 0.0 or (lush < 1.0 and rr > 0.35 + 0.65 * lush):
					continue
				nm = "grass_b" if zone == 0 or rr < 0.6 else "grass_lod"
				var h: float = (0.4 + 0.45 * s) * gg * (0.8 + 0.4 * rr) * lerpf(1.0, float(cm["grass_h"]), 0.7)
				sc = Vector3(0.7, h, 0.7) if nm == "grass_b" else Vector3(0.7, h * 0.75, 0.7)
			C_FLOWER:
				# [regions] drifts, not confetti: a drift is one kind and colour of its community (a stray
				# now and then), opens from its middle as the cell blooms, and many drifts stay shut, so
				# Blooming land is grass with a few soft patches of flowers and Thriving land has more
				var s: float = smoothstep(0.1, 0.4, k) * bloom
				if s <= 0.0 or d_open.is_empty():
					continue
				var di: int = 0
				var dd: float = INF
				for q: int in dpos.size():
					var dq: float = o.distance_squared_to(dpos[q])
					if dq < dd:
						dd = dq
						di = q
				var dn: float = sqrt(dd) / (hex_r * DRIFT_R)
				if dn > d_open[di] + (fmod(rr * 11.0, 1.0) - 0.5) * 0.2:
					continue
				cm = d_comm[di]
				var fl: Array = cm["flowers"]
				var fi: int = d_pick[di]
				if fl.size() > 1 and fmod(rr * 13.0, 1.0) < 0.12:  # a stray of another kind in the drift
					fi = (fi + 1 + int(rr * 97.0) % (fl.size() - 1)) % fl.size()
				var fe: Array = fl[fi]
				var kind: int = fe[0]
				nm = FloraKit.FLOWERS[kind]
				tint = fe[1]
				var fs: float = (0.5 + 0.5 * s) * (0.74 if kind != 3 else 0.92) * (0.85 + 0.3 * fmod(rr * 5.1, 1.0)) * (1.0 - 0.25 * clampf(dn, 0.0, 1.0))
				sc = Vector3(fs, fs, fs)
			C_MOSS:
				continue  # the ground shader paints the moss; its card is not drawn (budget)
			C_WEED:
				var s: float = smoothstep(-0.3, -0.05, k) * smoothstep(0.03, 0.12, local_green)
				if s <= 0.0:
					continue
				nm = "weed"
				tint = YELLOW
				var ws: float = (0.045 + 0.505 * s) * (1.0 - 0.3 * smoothstep(0.5, 0.9, k))
				sc = Vector3(ws, ws, ws)
			C_FERN:
				var s: float = smoothstep(0.05, 0.4, k) * lush
				if s <= 0.0:
					continue
				nm = "fern"
				var fs: float = 0.35 + 0.45 * s
				sc = Vector3(fs, fs, fs)
			C_BUSH:
				var s: float = smoothstep(0.3, 0.7, k) * maxf(bloom * 0.55, lush)
				if s <= 0.0:
					continue
				var bl: PackedStringArray = cm["bushes"]
				nm = bl[_area_pick(o, 0.03, 5.3, bl.size(), rr)]
				tint = PETALS[0].lerp(cm["bush_petal"], 0.4 + 0.6 * fmod(rr * 5.0, 1.0))
				var bs: float = 0.35 + 0.65 * s
				sc = Vector3(bs, bs, bs)
			C_TREE:
				# saplings from late Blooming, young trees at Lush, grown ones at Thriving (where the
				# green is deep: about two spots in three)
				var age: int = tree_age(g, k)
				if age < 0:
					continue
				var into: float = [smoothstep(2.7, 3.4, st), lush, thrive][age]
				var tl: PackedInt32Array = cm["trees"]
				nm = FloraKit.tree(tl[_area_pick(o, 0.012, 1.7, tl.size(), rr)], age, zone > 0)
				tint = Color(1.0, 0.82, 0.9).lerp(Color(1.0, 0.97, 0.94), fmod(rr * 3.0, 1.0))
				var ts: float = lerpf(float(TREE_SIZE[age][0]), float(TREE_SIZE[age][1]), into) * (0.85 + 0.3 * rr)
				sc = Vector3(ts, ts, ts)
		var ki: int = _kind_of[nm]
		var kd: Dictionary = _kinds[ki]
		var slot: int = -1
		var had: PackedInt32Array = old.get(ki, PackedInt32Array())
		var cur: int = cursor.get(ki, 0)
		if cur < had.size():
			slot = had[cur]
			cursor[ki] = cur + 1
		else:
			var free: Array[int] = kd["free"]
			if not free.is_empty():
				slot = free.pop_back()
			elif int(kd["top"]) < int(kd["cap"]):
				slot = kd["top"]
				kd["top"] = slot + 1
				(kd["mm"] as MultiMesh).set_instance_color(slot, Color.WHITE)
				(kd["mm"] as MultiMesh).visible_instance_count = slot + 1
			else:
				continue
		var mine: PackedInt32Array = used.get(ki, PackedInt32Array())
		mine.append(slot)
		used[ki] = mine
		var mm: MultiMesh = kd["mm"]
		mm.set_instance_transform(slot, Transform3D(t.basis * Basis.from_scale(sc), o))
		mm.set_instance_custom_data(slot, Color(tint.r, tint.g, tint.b, pack_rnd(rr, float(cm["dry"]))))
		if cl > C_BUSH:
			shown += 1
	for ki: int in old:  # what the cell no longer needs
		_give_back(ki, old[ki], int(cursor.get(ki, 0)))
	if used.is_empty():
		_inst.erase(c)
	else:
		_inst[c] = used
	_shown[c] = shown
	return true
