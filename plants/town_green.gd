class_name TownGreen
extends Node3D
## [greening] A town's streets green up as its blocks are cleaned (owner, 8 Dec: "as it gets clean
## the planet gets greener with flowers, grass, trees ... make sure each city or environment looks
## good"). CellVerdure keeps its plants off a town's paving; this node puts the town's own plants
## on it, from the flora kit (plants/flora_kit.gd) with its one material, as MultiMeshes in the
## site's own metres. One TownGreen lives in each Verdance town (VerdanceSite), beside TownLife.
## What grows, and where (per block, on its sidewalk ring and the gutter in front of it):
##   moss and short grass in the joint along the kerb, at the foot of the walls, in cracks of the
##       slabs and the asphalt; a dandelion rosette here and there        (the block is swept)
##   the grass thickens; strips of verge along the kerb side of the sidewalk, in short runs with
##       paving between them; a few low flowers in the verges and at the wall feet; ferns   (clean)
##   street trees in the verge, two to a side and one species to a street (saplings, young trees,
##       then grown ones sized to the room before the facade), small bushes against the walls and
##       along the edges of open lots                                       (the block is lush)
## Nothing stands in the middle of a walkway or a road: the gutter and wall-foot lines are a hand
## wide, verges and trees keep to the kerb's furniture strip (as the lamp posts do) and off the
## corners where the crossings are, and every plant keeps off the street furniture, the parked
## wrecks, the base's machines and the landmark. Plants have no colliders.
## The pace is the ground's own: a small plant follows the regrowth of the globe cell it stands in
## (SphereCells.green, CellVerdure: it greens over minutes after the cell is cleaned and rises
## with the hex level), with a soft noise so it comes in patches; trees, bushes and the grass at a
## tree's foot follow the whole block (the mean green of its land cells). Every plant grows in by
## scale, one by one, as the green passes its own threshold: nothing pops. Nothing is saved: it
## all derives from the cells, so a loaded game shows what was earned at once.
## Small plants stand on the blocks round Lumi; trees and bushes on the whole town (far twins past
## LOD_M). Built and rewritten a little a frame under a time budget (BUDGET_US).
## Fauna (fauna/fauna_space.gd): the ground cover's nodes are named "Grass..." (never obstacles);
## trees and bushes are "TownTree..." (obstacles and perches, as other props).

const TICK_S: float = 0.5
const KerbFoliage := preload("res://plants/kerb_foliage.gd")
const BUDGET_US: int = 900
## Per frame while the loader is up (a loaded game shows its green before the curtain lifts).
const LOAD_BUDGET_US: int = 8000
## Per frame until the blocks round Lumi are planned and shown once (a town that came in in play,
## a load whose curtain lifted first): a second or two.
const FILL_BUDGET_US: int = 2000
## Block distance bands round Lumi (metres from Lumi to the block's square): 0 full grass blades,
## 1 near (grass cards), 2 the moss and the verges only; past the last, trees and bushes only.
const ZONE_M: Array[float] = [12.0, 30.0, 52.0]
const LOD_M: float = 64.0  # trees past this use their low-detail twins

## Spot classes. Classes from S_PIT on follow the whole block (S_BUSH on are woody).
enum { S_MOSS, S_GRASS, S_WEED, S_FERN, S_FLOWER, S_VERGE, S_POT, S_PIT, S_BUSH, S_TREE }

## Street geometry (CityLayout): the kerb line and the inner edge of the sidewalk, from a block's centre.
const KERB: float = CityLayout.PITCH * 0.5 - CityLayout.ROAD_W * 0.5           # 13.5
const INNER: float = KERB - CityLayout.WALK_W                                  # 10.9
const ROAD_Y: float = 0.03   # the asphalt's top (VerdanceSite._roads)
const WALK_Y: float = 0.02   # a flush sidewalk's top (CityView, globe towns)
## Verge strips and tree pits keep this far from a block's sidewalk corners (the crossings).
const CORNER_CLEAR: float = 3.6
## A street tree's trunk: this far inside the kerb (the lamp posts' line is 0.7 m).
const PIT_IN: float = 0.72
## Flowers of the streets (FloraKit names): low ones.
const STREET_FLOWERS: Array[String] = ["flower_daisy", "flower_aster", "flower_umbel", "flower_poppy"]
## Street trees, one species to a street (indices into FloraKit.TREES): birch, blossom, oak, birch.
const STREET_TREES: Array[int] = [0, 3, 1, 0]
const YELLOW := Color(1.0, 0.82, 0.22)
const ZERO := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

var site: VerdanceSite
var grid: SphereGrid
var cells: SphereCells
var manager: SiteManager
var stats: Dictionary = {"blocks": 0, "planned": 0, "spots": 0, "shown": 0, "build_us_max": 0, "full": 0}

var _blocks: Array[Block] = []
var _block_of: Dictionary = {}       # Vector2i key -> index in _blocks
var _cell_refs: Dictionary = {}      # cell -> PackedInt32Array of block index * 65536 + spot index
var _cell_blocks: Dictionary = {}    # cell -> PackedInt32Array of block indices (their mean)
var _kinds: Array[Dictionary] = []   # {name, mm, free: Array[int], top, cap}
var _kind_of: Dictionary = {}
var _todo: Dictionary = {}           # block index -> true: (re)write all its spots
var _dirty_cells: Dictionary = {}    # cell -> true: its spots follow its green
## Dev (tools/town_green_tour.gd): a bigger budget, so a software render at a frame a second shows
## the whole town planned, as a game at speed has it after a few seconds.
var rush_us: int = 0
var _ref_q := PackedInt32Array()      # the spots of those cells still to write (block * 65536 + spot)
var _ref_i: int = 0
var _dirty_mean: Dictionary = {}     # block index -> true: its mean green changed
var _plan_i: int = 0                 # blocks planned so far (in order, nearest Lumi first)
var _plan_order: Array[int] = []
var _ctx: Dictionary = {}
var _xf: Transform3D
var _inv: Transform3D
var _tick: float = 0.0
var _lumi := Vector2(INF, INF)
var _report_t: float = 0.0
var _t_job: int = 0
var _filled: bool = false
var _born_ms: int = 0


class Block:
	extends RefCounted
	var key: Vector2i
	var c: Vector2
	var grid := PackedInt32Array()   # cell under every 2 m square of the block's 36 m square
	var land := PackedInt32Array()   # its distinct cells (any kind)
	var p := PackedVector3Array()
	var yaw := PackedFloat32Array()
	var rnd := PackedFloat32Array()
	var m := PackedFloat32Array()
	var lim := PackedFloat32Array()  # crown half-width for trees and bushes, pot scale for container plants
	var cls := PackedByteArray()
	var vr := PackedByteArray()      # variant: species, flower kind and colour, bush kind
	var cell := PackedInt32Array()
	var woody := PackedInt32Array()  # spots that follow the block (S_PIT and on)
	var sk: Array[int] = []          # kind index shown (-1 none)
	var sl: Array[int] = []          # its instance slot
	var sz: Array[float] = []        # its last written size (rewrites only on a change)
	var rects: Array[Rect2] = []     # prop rects near this block
	var keep: Array[Vector3] = []    # keep-outs near this block (x, z, radius)
	var st: float = 0.0              # the block's regrowth stage (0..5)
	var zone: int = 99
	var ready: bool = false
	var job: int = 0
	var jobs: Array = []


# --- Attach --------------------------------------------------------------------------------------

static func attach(vs: VerdanceSite, p_grid: SphereGrid, p_cells: SphereCells, sm: SiteManager = null) -> TownGreen:
	var old: Node = vs.get_node_or_null("TownGreen")
	if old:
		old.free()
	if vs.layout == null or vs.layout.wild or DevHooks.has("life-off") or DevHooks.has("town-green-off"):
		return null
	var tg := TownGreen.new()
	tg.name = "TownGreen"
	tg.site = vs
	tg.grid = p_grid
	tg.cells = p_cells
	tg.manager = sm
	vs.add_child(tg)
	return tg


func _ready() -> void:
	_born_ms = Time.get_ticks_msec()
	_xf = site.global_transform
	_inv = _xf.affine_inverse()
	_ctx = context_of(site)
	var keys: Array = site.layout.blocks.keys()
	for key: Vector2i in keys:
		var c := Vector2(key) * CityLayout.PITCH
		if c.length() - CityLayout.PITCH * 0.7 > site.town_r:
			continue
		var b := Block.new()
		b.key = key
		b.c = c
		b.jobs = plan_jobs(site.layout, key, _ctx)
		_block_of[key] = _blocks.size()
		_blocks.append(b)
	stats["blocks"] = _blocks.size()
	if DevHooks.has("town-green-debug"):
		for key: Vector2i in site.layout.blocks:
			var bl: Dictionary = site.layout.blocks[key]
			print("[towngreen] hub %d block %s type %d, %d buildings" % [site.hub_index, str(key), int(bl["type"]), (bl.get("buildings", []) as Array).size()])
	_build_meshes()
	cells.green_changed.connect(_on_cell)
	cells.cell_changed.connect(_on_cell)
	_order_plans()
	if DevHooks.has("town-green-tour") and manager and manager.globe:
		DevHooks.tool("town_green_tour").run(manager.globe.get_parent(), manager.globe as OrbitPlanet, site.hub_index)


func _exit_tree() -> void:
	if cells:
		if cells.green_changed.is_connected(_on_cell):
			cells.green_changed.disconnect(_on_cell)
		if cells.cell_changed.is_connected(_on_cell):
			cells.cell_changed.disconnect(_on_cell)


## What a town's plants keep off, in site-local metres (also used by the tests with a bare layout).
static func context_of(vs: VerdanceSite) -> Dictionary:
	var obstacles: Array[Vector2] = []
	var rects: Array[Rect2] = []
	var keep: Array[Vector3] = []  # x, z, radius: trees and bushes keep out
	if vs.furniture:
		obstacles.append_array(vs.furniture.obstacles)
		obstacles.append_array(vs.furniture.bollards)
	elif vs.city:
		var pb: Variant = vs.city.get("_prop_body")
		if pb is Node:
			for cs: Node in (pb as Node).get_children():
				if cs is Node3D:
					obstacles.append(Vector2((cs as Node3D).position.x, (cs as Node3D).position.z))
	rects.append_array(vs.prop_rects())
	var an: Dictionary = vs.anchors()
	for k: String in an:
		var p: Vector3 = (an[k] as Array)[0]
		keep.append(Vector3(p.x, p.z, 4.5))
	if vs.dressing:
		var lm: Dictionary = vs.dressing.landmark_info()
		if str(lm.get("kind", "")) != "":
			var lp: Vector3 = lm["pos"]
			var foot: float = HubLandmarks.foot(str(lm["kind"]), HubPlan.active_planet) if HubLandmarks.has(str(lm["kind"])) else 4.0
			keep.append(Vector3(lp.x, lp.z, foot + 3.0))
	var ctx: Dictionary = {"obstacles": obstacles, "rects": rects, "keep": keep, "town_r": vs.town_r,
		"seed": vs.seed_value, "hub_block": Vector2i.ZERO, "density": density_for(Settings.quality)}
	# Only the permanent shopfront pots. Yard and landmark layers can move or disappear.
	var pots: Dictionary = {}
	if vs.dressing:
		for xf: Transform3D in vs.dressing.shop_pots:
			var pot: Transform3D = vs.dressing.transform * xf
			var key: Vector2i = vs.layout.block_key_at(pot.origin.x, pot.origin.z)
			if not pots.has(key):
				pots[key] = []
			pots[key].append(pot)
	ctx["pots"] = pots
	ctx["hash"] = obstacle_hash(obstacles)
	return ctx


## Spacing factor per quality preset (Low draws fewer small plants).
static func density_for(q: int) -> float:
	return [1.3, 1.15, 1.0, 0.9][clampi(q, 0, 3)]


static func obstacle_hash(list: Array[Vector2]) -> Dictionary:
	var h: Dictionary = {}
	for o: Vector2 in list:
		var k := Vector2i(floori(o.x * 0.5), floori(o.y * 0.5))
		if not h.has(k):
			h[k] = PackedVector2Array()
		var arr: PackedVector2Array = h[k]
		arr.append(o)
		h[k] = arr
	return h


static func near_obstacle(h: Dictionary, p: Vector2, r: float) -> bool:
	var n: int = ceili(r * 0.5)
	var k0 := Vector2i(floori(p.x * 0.5), floori(p.y * 0.5))
	var r2: float = r * r
	for dz: int in range(-n, n + 1):
		for dx: int in range(-n, n + 1):
			var arr: Variant = h.get(k0 + Vector2i(dx, dz))
			if arr == null:
				continue
			for o: Vector2 in arr as PackedVector2Array:
				if o.distance_squared_to(p) < r2:
					return true
	return false


# --- What a spot shows ---------------------------------------------------------------------------

## A spot's own stage: its cell's regrowth stage (CellVerdure.stage_of, 0..5) with the patch
## noise m (0..1) folded in, so a line greens in patches; 0 stays 0 (nothing shows on a fresh cell).
static func local_stage(st_cell: float, m: float) -> float:
	return st_cell + (0.5 - m) * 1.2 * minf(st_cell, 1.0)


## A freshly cleared street gets a few short runs of grass at its kerb.
## Use existing verge spots only. Later growth fills the whole strip, so
## the first blades stay in place through the transition to a meadow.
static func verge_stage(stage: float, mask: float) -> float:
	var first := smoothstep(0.0, 0.8, stage) * (2.67 - 1.16 * mask)
	return maxf(local_stage(stage, mask), first)


## Ground cover on the roads around the open yard, up to the opposite kerb.
## Sidewalk verges and planters on the facing blocks keep their own stages.
static func yard_street(p: Vector3) -> bool:
	return maxf(absf(p.x), absf(p.z)) <= CityLayout.PITCH - KERB and is_equal_approx(p.y, ROAD_Y)


## What a spot shows: [kit mesh name, scale (x along its line, y up, z across), petal tint], or []
## for nothing. k: the spot's own stage (local_stage), st: its block's stage (S_PIT and the woody
## classes follow it), rnd: the spot's random, v: its variant, zone: its block's distance band,
## lim: a woody spot's room (the crown's half-width that fits, metres).
static func look(cls: int, k: float, st: float, rnd: float, v: int, zone: int, lim: float = 9.0) -> Array:
	var th: float = fmod(rnd * 7.31, 1.0)  # its own threshold, so a line fills in one by one
	var r2: float = fmod(rnd * 3.71, 1.0)
	match cls:
		S_MOSS:  # first: creeping olive leaves rooting in the mossy joint
			if zone > 2:
				return []
			var s: float = smoothstep(0.3 + 0.25 * th, 0.9 + 0.25 * th, k)
			if s < 0.04:
				return []
			return ["moss", Vector3((0.22 + 0.17 * r2) * (0.1 + 0.9 * s), 0.3 + 0.7 * s, (0.12 + 0.1 * rnd) * (0.3 + 0.7 * s)), Color.WHITE]
		S_GRASS:  # young blades in the joints, longer as the block grows lush
			if zone > 1:
				return []
			var s: float = smoothstep(0.73 + 0.55 * th, 1.58 + 0.55 * th, k)
			if s < 0.04:
				return []
			var w: float = (0.26 + 0.2 * rnd) * (0.15 + 0.85 * s)
			var h: float = (0.014 + 0.21 * s) * (1.0 + 0.5 * smoothstep(2.5, 4.6, k)) * (0.76 + 0.48 * r2)
			return ["grass_a" if zone == 0 else "grass_lod", Vector3(w, h, w), Color.WHITE]
		S_WEED:  # a dandelion rosette now and then
			if zone > 1:
				return []
			var s: float = smoothstep(0.68 + 0.56 * th, 1.3 + 0.56 * th, k)
			if s < 0.04:
				return []
			var ws: float = (0.02 + 0.29 * s) * (0.85 + 0.3 * r2)
			return ["weed", Vector3(ws, ws, ws), YELLOW]
		S_FERN:  # at the shady foot of a wall, once the block is lush
			if zone > 1:
				return []
			var s: float = smoothstep(2.7 + 0.6 * th, 3.4 + 0.6 * th, k)
			if s < 0.04:
				return []
			var fs: float = (0.03 + 0.39 * s) * (0.85 + 0.3 * r2)
			return ["fern", Vector3(fs, fs, fs), Color.WHITE]
		S_FLOWER:  # small and few: low flowers in the verges and at the wall feet
			if zone > 1:
				return []
			var s: float = smoothstep(2.21 + 0.66 * th, 3.06 + 0.66 * th, k)
			if s < 0.04:
				return []
			var fs: float = (0.03 + 0.36 * s) * (0.78 + 0.42 * r2)
			var nm: String = STREET_FLOWERS[v % STREET_FLOWERS.size()]
			# The open poppy head is very broad seen from the kerb. Keep a
			# long stem and let light through between the individual flowers.
			var spread: float = fs * (0.69 if nm == "flower_poppy" else 0.9)
			@warning_ignore("integer_division")
			return [nm, Vector3(spread, fs, spread), petal(v / STREET_FLOWERS.size())]
		S_POT:  # a rosette first, taller sprays after the patch is planted
			if zone > 1:
				return []
			var start: float = (0.5 if v == 0 else 1.25) + 0.35 * th
			var s: float = smoothstep(start, start + (0.72 if v == 0 else 1.0), k)
			if s < 0.04:
				return []
			var scale: float = lim * s * (0.87 + 0.26 * r2)
			if v == 0:
				return ["fern", Vector3(0.31, 0.56, 0.31) * scale, Color.WHITE]
			@warning_ignore("integer_division")
			return [STREET_FLOWERS[(v - 1) % STREET_FLOWERS.size()], Vector3(0.33, 0.58, 0.33) * scale, petal((v - 1) / STREET_FLOWERS.size())]
		S_VERGE, S_PIT:  # a short, close verge (S_PIT: round a tree's foot, with the tree)
			if zone > 2:
				return []
			var kk: float = k if cls == S_VERGE else st + (th - 0.5) * 0.3
			var s: float = smoothstep(1.8 + 0.5 * th, 2.5 + 0.5 * th, kk) if cls == S_VERGE else smoothstep(2.5, 3.0, kk)
			if s < 0.04:
				return []
			var w: float = (0.42 + 0.22 * rnd) * (0.15 + 0.85 * s)
			var h: float = (0.01 + 0.21 * s) * (1.0 + 0.48 * smoothstep(3.2, 4.8, kk)) * (0.76 + 0.48 * r2)
			return ["grass_a" if zone == 0 else "grass_lod", Vector3(w, h, w), Color.WHITE]
		S_BUSH:  # against a wall or on an open lot's edge, once the block is lush
			var s: float = smoothstep(3.1 + 0.5 * th, 3.9 + 0.5 * th, st)
			if s < 0.04:
				return []
			var nm: String = FloraKit.BUSHES[v % FloraKit.BUSHES.size()]
			var bs: float = minf((0.04 + 0.54 * s) * (0.9 + 0.2 * r2), lim / maxf(crown_half(nm), 0.1))
			return [nm, Vector3(bs, bs, bs), Color(0.98, 0.96, 0.9).lerp(Color(0.96, 0.8, 0.86), r2 * 0.6)]
		S_TREE:  # a sapling, a young tree, a grown one: each sized to the room before the facade
			var a0: float = 2.7 + 0.3 * th
			var a1: float = 3.6 + 0.3 * th
			var a2: float = 4.35 + 0.25 * th
			var s: float = smoothstep(a0, a0 + 0.55, st)
			if s < 0.04:
				return []
			var age: int = 0 if st < a1 else (1 if st < a2 else 2)
			var into: float = [s, smoothstep(a1, a1 + 0.6, st), smoothstep(a2, 5.0, st)][age]
			var ts: float = [0.06 + 0.94 * into, 0.42 + 0.33 * into, 0.46 + 0.26 * into][age]
			var nm: String = FloraKit.tree(v, age, zone > 3)
			ts = minf(ts, lim / maxf(crown_half(nm), 0.1))
			return [nm, Vector3(ts, ts, ts), Color(1.0, 0.84, 0.9).lerp(Color(1.0, 0.97, 0.94), r2)]
	return []


## The petal colours of the streets: white most, then a soft yellow, a lilac and a pale pink.
static func petal(i: int) -> Color:
	var pal: Array[Color] = CellVerdure.PETALS
	var pick: Array[int] = [0, 0, 1, 0, 3, 2]
	return pal[pick[absi(i) % pick.size()] % pal.size()]


static var _crown: Dictionary = {}


## Half the width of a kit mesh's crown (its AABB, either axis), metres at scale 1.
static func crown_half(nm: String) -> float:
	if not _crown.has(nm):
		var m: Mesh = FloraKit.mesh(nm)
		var bb: AABB = m.get_aabb() if m else AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
		_crown[nm] = maxf(maxf(-bb.position.x, bb.end.x), maxf(-bb.position.z, bb.end.z))
	return float(_crown[nm])


# --- Where the spots are -------------------------------------------------------------------------

## The planning jobs of one block (each a short piece of work: run_job). The first maps the cells.
static func plan_jobs(layout: CityLayout, key: Vector2i, ctx: Dictionary) -> Array:
	var jobs: Array = [["cells"], ["rects"]]
	var b: Dictionary = layout.blocks.get(key, {})
	for s: int in 4:
		jobs.append(["kerb", s, 0])
		jobs.append(["kerb", s, 1])
		jobs.append(["edge", s, 0])
		jobs.append(["edge", s, 1])
		jobs.append(["verge", s, 0])
		jobs.append(["verge", s, 1])
		jobs.append(["cracks", s])
	for bi: int in (b.get("buildings", []) as Array).size():
		jobs.append(["walls", bi])
	if not b.is_empty() and int(b["type"]) in [CityLayout.Block.LANDFILL, CityLayout.Block.PARKING, CityLayout.Block.VACANT]:
		jobs.append(["lot"])
	if ctx.get("pots", {}).has(key):
		jobs.append(["pots"])
	return jobs


## Side s of a block: [outward normal, along] (0 north -z, 1 south +z, 2 west -x, 3 east +x).
static func side_axes(s: int) -> Array[Vector2]:
	match s:
		0:
			return [Vector2(0, -1), Vector2(1, 0)]
		1:
			return [Vector2(0, 1), Vector2(1, 0)]
		2:
			return [Vector2(-1, 0), Vector2(0, 1)]
	return [Vector2(1, 0), Vector2(0, 1)]


## A spot list being filled: parallel arrays, plus helpers for the jobs.
class Plan:
	extends RefCounted
	var p := PackedVector3Array()
	var yaw := PackedFloat32Array()
	var rnd := PackedFloat32Array()
	var lim := PackedFloat32Array()
	var cls := PackedByteArray()
	var vr := PackedByteArray()
	var rng := RandomNumberGenerator.new()

	var m := PackedFloat32Array()
	var cont: float = 0.0  # where a job split in two goes on

	func add(x: float, y: float, z: float, yaw_v: float, c: int, v: int = 0, room: float = 0.0) -> void:
		p.append(Vector3(x, y, z))
		m.append(TownGreen.patch_noise(x, z))
		yaw.append(yaw_v)
		rnd.append(rng.randf())
		lim.append(room)
		cls.append(c)
		vr.append(v)


## The patch noise at a site-local point (0..1, about 8 m patches with a finer breakup): a line
## greens where it is low first.
static func patch_noise(x: float, z: float) -> float:
	return CellVerdure.vnoise(Vector3(x, 0.0, z) * 0.13) * 0.7 + CellVerdure.vnoise(Vector3(x, 3.0, z) * 0.55) * 0.3


## A random small class for a joint line: moss most, then grass, a weed now and then.
static func joint_class(r: float, fern: float = 0.0, flower: float = 0.0) -> int:
	if r < flower:
		return S_FLOWER
	if r < flower + fern:
		return S_FERN
	r = (r - flower - fern) / maxf(1.0 - flower - fern, 0.01)
	return S_MOSS if r < 0.52 else (S_GRASS if r < 0.93 else S_WEED)


## Is a site-local point free for a plant of this size (r: how far it keeps off street furniture)?
static func free_at(layout: CityLayout, ctx: Dictionary, rects: Array[Rect2], keep: Array[Vector3], p: Vector2, r: float, woody: bool) -> bool:
	if p.length() > float(ctx.get("town_r", 136.0)) - (3.0 if woody else 1.0):
		return false
	if near_obstacle(ctx.get("hash", {}), p, r):
		return false
	var g: float = 1.0 if woody else 0.12
	for rr: Rect2 in rects:
		if rr.grow(g).has_point(p):
			return false
	for kp: Vector3 in keep:
		if Vector2(kp.x, kp.y).distance_to(p) < (kp.z if woody else kp.z * 0.35):
			return false
	var key: Vector2i = layout.block_key_at(p.x, p.y)
	var bl: Dictionary = layout.blocks.get(key, {})
	for bd: Dictionary in bl.get("buildings", []):
		if (bd["rect"] as Rect2).grow(0.04).has_point(p):
			return false
	return true


## Distance from p to the nearest building wall of its own and the facing blocks (INF if none).
static func wall_room(layout: CityLayout, p: Vector2) -> float:
	var best: float = INF
	var k0: Vector2i = layout.block_key_at(p.x, p.y)
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			for bd: Dictionary in layout.blocks.get(k0 + Vector2i(dx, dz), {}).get("buildings", []):
				var r: Rect2 = bd["rect"]
				var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
				best = minf(best, q.distance_to(p))
	return best


## Runs one planning job of block `key` into `pl`. `wet` is func(x, z) -> bool (lake), or invalid.
static func run_job(job: Array, layout: CityLayout, key: Vector2i, ctx: Dictionary, rects: Array[Rect2], keep: Array[Vector3], pl: Plan, wet: Callable) -> void:
	var c := Vector2(key) * CityLayout.PITCH
	var dens: float = float(ctx.get("density", 1.0))
	var bl: Dictionary = layout.blocks.get(key, {})
	var hub: bool = key == ctx.get("hub_block", Vector2i.ZERO)
	var is_wet := func(q: Vector2) -> bool: return wet.is_valid() and bool(wet.call(q.x, q.y))
	match str(job[0]):
		"pots":
			# Soil in StreetDressing._pot_mesh ends at 0.345 m. The flower roots share
			# the same transform, including the pot's rotation and scale.
			var stems: int = clampi(roundi(11.0 * CellVerdure.FLOWER_SHARE / (dens * dens)), 0, 4)
			for xf: Transform3D in ctx["pots"][key]:
				if is_wet.call(Vector2(xf.origin.x, xf.origin.z)):
					continue
				var scale: float = xf.basis.y.length()
				var soil: Vector3 = xf * Vector3(0, 0.339, 0)
				pl.add(soil.x, soil.y, soil.z, pl.rng.randf() * TAU, S_POT, 0, scale)
				var v: int = _flower_v(c, pl.p.size(), pl.rng) + 1
				for i: int in stems:
					var a: float = TAU * float(i) / float(stems)
					var p: Vector3 = xf * Vector3(cos(a) * 0.092, 0.339, sin(a) * 0.092)
					pl.add(p.x, p.y, p.z, a + pl.rng.randf(), S_POT, v, scale)
		"kerb":  # the gutter: the joint between the kerb and the road
			var ax: Array[Vector2] = side_axes(int(job[1]))
			var n: Vector2 = ax[0]
			var t: Vector2 = ax[1]
			var yaw: float = atan2(-t.y, t.x)
			var u: float = -KERB + pl.rng.randf() * 0.4 if int(job[2]) == 0 else pl.cont  # in two halves
			var stop_u: float = 0.0 if int(job[2]) == 0 else KERB
			while u < stop_u:
				var o: float = KERB + pl.rng.randf_range(0.025, 0.15)
				var q: Vector2 = c + n * o + t * u
				var cl: int = joint_class(pl.rng.randf())
				if free_at(layout, ctx, rects, keep, q, 0.35, false) and not is_wet.call(q):
					pl.add(q.x, ROAD_Y, q.y, yaw + pl.rng.randf_range(-0.2, 0.2) * (0.3 if cl == S_MOSS else 1.0), cl)
				u += pl.rng.randf_range(0.4, 0.75) * dens
			pl.cont = u
		"edge":  # the inner edge of the sidewalk: the foot of a wall, or the edge of a lot
			var ax: Array[Vector2] = side_axes(int(job[1]))
			var n: Vector2 = ax[0]
			var t: Vector2 = ax[1]
			var yaw: float = atan2(-t.y, t.x)
			var walled: bool = int(bl.get("type", -1)) == CityLayout.Block.BUILDINGS
			var u: float = -INNER + pl.rng.randf() * 0.4 if int(job[2]) == 0 else pl.cont  # in two halves
			var stop_u: float = 0.0 if int(job[2]) == 0 else INNER
			while u < stop_u:
				var o: float = INNER + pl.rng.randf_range(0.04, 0.24)
				var q: Vector2 = c + n * o + t * u
				var cl: int = joint_class(pl.rng.randf(), 0.08 if walled else 0.0, 0.07)
				if not hub and free_at(layout, ctx, rects, keep, q, 0.3, false) and not is_wet.call(q):
					pl.add(q.x, WALK_Y, q.y, yaw + pl.rng.randf_range(-0.2, 0.2) * (0.3 if cl == S_MOSS else 1.0), cl, _flower_v(c, int(job[1]), pl.rng))
				u += pl.rng.randf_range(0.42, 0.8) * dens
			pl.cont = u
			# A small bush against the wall (or the lot's edge) now and then, off the corners.
			if int(job[2]) == 1 and not hub and pl.rng.randf() < (0.55 if walled else 0.4):
				var ub: float = pl.rng.randf_range(-INNER + 2.5, INNER - 2.5)
				var qb: Vector2 = c + n * (INNER + 0.5) + t * ub
				if free_at(layout, ctx, rects, keep, qb, 1.4, true) and not is_wet.call(qb):
					pl.add(qb.x, WALK_Y - 0.02, qb.y, pl.rng.randf() * TAU, S_BUSH, pl.rng.randi() % 3, 0.6)
		"verge":  # short runs of verge along the kerb side of the sidewalk, and the street trees in them
			var s: int = int(job[1])
			var ax: Array[Vector2] = side_axes(s)
			var n: Vector2 = ax[0]
			var t: Vector2 = ax[1]
			var yaw: float = atan2(-t.y, t.x)
			var lim_u: float = KERB - CORNER_CLEAR
			# This street's avenue: whether it has trees, and which species (the same along it).
			var sh: int = absi(hash([int(ctx.get("seed", 0)), street_line(c, n), absf(n.x) > 0.5]))
			var trees: bool = sh % 10 < 7
			var species: int = STREET_TREES[(sh / 10) % STREET_TREES.size()]
			# Trees: two per side, in the verge line, clear of the furniture and with room to grow.
			if trees and not hub and int(job[2]) == 0:
				for sg: float in [-1.0, 1.0]:
					var ut: float = sg * pl.rng.randf_range(4.2, lim_u - 0.6)
					var qt: Vector2 = c + n * (KERB - PIT_IN) + t * ut
					if not free_at(layout, ctx, rects, keep, qt, 2.6, true) or is_wet.call(qt) or is_wet.call(qt + n * 1.6) or is_wet.call(qt - n * 1.6):
						continue
					var room: float = minf(2.3, wall_room(layout, qt) - 0.25)
					if room < 0.9:
						continue
					pl.add(qt.x, WALK_Y - 0.03, qt.y, pl.rng.randf() * TAU, S_TREE, species, room)
					for k: int in 5:  # grass round its foot
						var a: float = TAU * (float(k) + pl.rng.randf() * 0.6) / 5.0
						var qp: Vector2 = qt + Vector2(cos(a), sin(a)) * pl.rng.randf_range(0.22, 0.5)
						pl.add(qp.x, WALK_Y, qp.y, pl.rng.randf() * TAU, S_PIT)
			# Runs of 3.5-7 m with paving between (a front door, a crossing, a drive). The job's first
			# part lays the runs that start in the side's first half, the second part the rest.
			var u: float = -lim_u + pl.rng.randf_range(0.0, 1.5) if int(job[2]) == 0 else pl.cont
			var stop_u: float = 0.0 if int(job[2]) == 0 else lim_u
			while u < stop_u:
				var run_end: float = minf(u + pl.rng.randf_range(3.5, 7.0), lim_u)
				var row: int = 0
				for o: float in [KERB - 0.42, KERB - 0.8]:
					var uu: float = u + (0.22 if row == 1 else 0.0)
					while uu < run_end:
						var q: Vector2 = c + n * (o + pl.rng.randf_range(-0.07, 0.07)) + t * uu
						var cl: int = S_FLOWER if pl.rng.randf() < 0.07 else S_VERGE
						if not hub and free_at(layout, ctx, rects, keep, q, 0.85, false) and not is_wet.call(q):
							pl.add(q.x, WALK_Y, q.y, yaw + pl.rng.randf_range(-0.4, 0.4), cl, _flower_v(c, s, pl.rng))
						uu += pl.rng.randf_range(0.36, 0.5) * dens
					row += 1
				u = run_end + pl.rng.randf_range(1.2, 2.6)
			pl.cont = u
		"cracks":  # a few cracks in the slabs and the asphalt by the kerb, greening along their line
			var ax: Array[Vector2] = side_axes(int(job[1]))
			var n: Vector2 = ax[0]
			var t: Vector2 = ax[1]
			var count: int = pl.rng.randi_range(2, 4)
			for k: int in count:
				var on_road: bool = pl.rng.randf() < 0.35
				var o: float = pl.rng.randf_range(KERB + 0.5, KERB + 1.5) if on_road else pl.rng.randf_range(INNER + 0.4, KERB - 0.25)
				var u: float = pl.rng.randf_range(-KERB + 1.0, KERB - 1.0)
				var dir_r: float = pl.rng.randf()
				var d: Vector2 = n if dir_r < 0.5 else (t if dir_r < 0.8 else Vector2.from_angle(pl.rng.randf() * TAU))
				var start: Vector2 = c + n * o + t * u
				if not on_road and dir_r < 0.8:
					# The slabs are in site metres. Anchor these roots in a
					# mortar line before checking walls and furniture.
					var normal := d.orthogonal()
					var across := normal.dot(start)
					start += normal * (snappedf(across, TownRoad.SLAB_M) - across)
				var length: float = pl.rng.randf_range(0.6, 1.8)
				var yaw: float = atan2(-d.y, d.x)
				var a: float = -length * 0.5
				while a < length * 0.5:
					var q: Vector2 = start + d * a + d.orthogonal() * pl.rng.randf_range(-0.025, 0.025)
					var lo: float = (q - c).abs().x if absf(n.x) > 0.5 else (q - c).abs().y
					if not hub and lo > INNER + 0.05 and free_at(layout, ctx, rects, keep, q, 0.3, false) and not is_wet.call(q):
						var ck: int = joint_class(pl.rng.randf())
						pl.add(q.x, ROAD_Y if lo > KERB else WALK_Y, q.y, yaw + pl.rng.randf_range(-0.25, 0.25) * (0.3 if ck == S_MOSS else 1.0), ck)
					a += pl.rng.randf_range(0.18, 0.28) * dens
		"walls":  # the foot of walls that stand back from the sidewalk (front yards, forecourt rows)
			var inner := Rect2(c - Vector2(INNER, INNER), Vector2(INNER, INNER) * 2.0).grow(-0.35)
			var list: Array = bl.get("buildings", [])
			for bd: Dictionary in [list[int(job[1])]] if job.size() > 1 else list:
				var r: Rect2 = bd["rect"]
				var edges: Array = [[r.position, Vector2(r.end.x, r.position.y), Vector2(0, -1)], [Vector2(r.position.x, r.end.y), r.end, Vector2(0, 1)],
					[r.position, Vector2(r.position.x, r.end.y), Vector2(-1, 0)], [Vector2(r.end.x, r.position.y), r.end, Vector2(1, 0)]]
				for e: Array in edges:
					var a: Vector2 = e[0]
					var b2: Vector2 = e[1]
					var nn: Vector2 = e[2]
					var mid: Vector2 = (a + b2) * 0.5 + nn * 0.3
					if not inner.has_point(mid):
						continue  # on the sidewalk's edge: the "edge" line has it
					var length: float = a.distance_to(b2)
					var tt: Vector2 = (b2 - a) / maxf(length, 0.01)
					var yaw: float = atan2(-tt.y, tt.x)
					var u: float = pl.rng.randf() * 0.4
					while u < length:
						var q: Vector2 = a + tt * u + nn * pl.rng.randf_range(0.05, 0.25)
						if free_at(layout, ctx, rects, keep, q, 0.3, false) and not is_wet.call(q):
							var cw: int = joint_class(pl.rng.randf(), 0.1, 0.08)
							pl.add(q.x, 0.01, q.y, yaw + pl.rng.randf_range(-0.2, 0.2) * (0.3 if cw == S_MOSS else 1.0), cw, _flower_v(c, 4, pl.rng))
						u += pl.rng.randf_range(0.45, 0.8) * dens
		"lot":  # an open lot: a hedge line of bushes inside its edge, and a tree or two at its corners
			for s: int in 4:
				var ax: Array[Vector2] = side_axes(s)
				var n: Vector2 = ax[0]
				var t: Vector2 = ax[1]
				var u: float = -INNER + 2.0 + pl.rng.randf_range(0.0, 2.5)
				while u < INNER - 2.0:
					var q: Vector2 = c + n * (INNER - 0.95) + t * u
					if pl.rng.randf() < 0.75 and free_at(layout, ctx, rects, keep, q, 1.4, true) and not is_wet.call(q):
						pl.add(q.x, -0.02, q.y, pl.rng.randf() * TAU, S_BUSH, pl.rng.randi() % 3, 0.9)
					u += pl.rng.randf_range(3.2, 5.0)
			for k: int in 4:
				if pl.rng.randf() < 0.5:
					continue
				var corner := Vector2(1.0 if k % 2 == 0 else -1.0, 1.0 if k < 2 else -1.0)
				var qt: Vector2 = c + corner * (INNER - 2.2)
				if free_at(layout, ctx, rects, keep, qt, 2.8, true) and not is_wet.call(qt):
					pl.add(qt.x, -0.03, qt.y, pl.rng.randf() * TAU, S_TREE, 1 if pl.rng.randf() < 0.6 else 3, minf(2.8, wall_room(layout, qt) - 0.3))


## The street a block side faces, as the line it runs on (its centre's z for an east-west street,
## its x for a north-south one): the blocks on both sides and all along it share it.
static func street_line(c: Vector2, n: Vector2) -> int:
	var q: Vector2 = c + n * CityLayout.PITCH * 0.5
	return roundi(q.y if absf(n.y) > 0.5 else q.x)


## A flower variant for this block side: one or two kinds and colours to a side (drifts, not confetti).
static func _flower_v(c: Vector2, s: int, rng: RandomNumberGenerator) -> int:
	var h: int = absi(hash([c, s]))
	var kind: int = (h + (1 if rng.randf() < 0.25 else 0)) % STREET_FLOWERS.size()
	var col: int = (h / 7 + (1 if rng.randf() < 0.2 else 0)) % 6
	return kind + STREET_FLOWERS.size() * col


## Plans a whole block at once (tests, tools): {p, yaw, rnd, lim, cls, vr}.
static func plan_block(layout: CityLayout, key: Vector2i, ctx: Dictionary, wet: Callable = Callable()) -> Plan:
	var pl := Plan.new()
	pl.rng.seed = hash([int(ctx.get("seed", 0)), key])
	var rects: Array[Rect2] = []
	var keep: Array[Vector3] = []
	near_of(key, ctx, rects, keep)
	for job: Array in plan_jobs(layout, key, ctx):
		if job[0] == "cells" or job[0] == "rects":
			continue
		run_job(job, layout, key, ctx, rects, keep, pl, wet)
	return pl


## The prop rects and keep-outs (anchors, the landmark) that reach block `key`'s square.
static func near_of(key: Vector2i, ctx: Dictionary, rects: Array[Rect2], keep: Array[Vector3]) -> void:
	var c := Vector2(key) * CityLayout.PITCH
	var sq := Rect2(c - Vector2(20, 20), Vector2(40, 40))
	for r: Rect2 in ctx.get("rects", []):
		if sq.intersects(r):
			rects.append(r)
	for kp: Vector3 in ctx.get("keep", []):
		if sq.grow(kp.z).has_point(Vector2(kp.x, kp.y)):
			keep.append(kp)


# --- Meshes and slots ----------------------------------------------------------------------------

static var _cover_mat: ShaderMaterial
static var _crown_mat: ShaderMaterial


## The kit's material, darker for the cover on pale paving (the kit is graded for a lawn: on a
## sidewalk at noon its moss and blades read lime), and for crowns dissolving round the camera
## (a street tree stands over the sidewalk Lumi walks, the camera behind him).
static func materials() -> Array[ShaderMaterial]:
	if _cover_mat == null:
		_cover_mat = FloraKit.material().duplicate() as ShaderMaterial
		_cover_mat.set_shader_parameter("gain", 0.58)
		_cover_mat.set_shader_parameter("leaf_gain", 0.74)
		_crown_mat = FloraKit.material().duplicate() as ShaderMaterial
		_crown_mat.set_shader_parameter("near_fade", 3.4)
	return [_cover_mat, _crown_mat]


func _build_meshes() -> void:
	var mats: Array[ShaderMaterial] = materials()
	var mat: ShaderMaterial = mats[0]
	var n: int = maxi(_blocks.size(), 1)
	var near_blocks: int = mini(n, 12)
	var far_blocks: int = mini(n, 30)
	_kind("moss", near_blocks * 260, mat, false)
	_kind("grass_a", 3 * 260, mat, false)
	_kind("grass_lod", far_blocks * 260, mat, false)
	_kind("weed", near_blocks * 30, mat, false)
	_kind("fern", near_blocks * 24, mat, false)
	for nm: String in STREET_FLOWERS:
		_kind(nm, near_blocks * 24, mat, false)
	for nm: String in FloraKit.BUSHES:
		_kind(nm, n * 4, mats[1], true)
	for sp: int in [0, 1, 3]:
		for age: int in 3:
			_kind(FloraKit.tree(sp, age, false), n * 6, mats[1], age > 0)
			if age > 0:
				_kind(FloraKit.tree(sp, age, true), n * 6, mats[1], true)


func _kind(nm: String, count: int, mat: Material, woody: bool) -> void:
	if _kind_of.has(nm):
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true  # white, never changed: on the Compatibility renderer custom data alone reads as 1
	mm.use_custom_data = true
	match nm:
		"grass_a": mm.mesh = KerbFoliage.tuft()
		"moss": mm.mesh = KerbFoliage.mat()
		_: mm.mesh = FloraKit.mesh(nm)
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.name = ("TownTree_" if woody else "Grass_town_") + nm  # fauna: ground cover is never an obstacle
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if woody else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r: float = site.town_r + 12.0
	mi.custom_aabb = AABB(Vector3(-r, -1.0, -r), Vector3(r * 2.0, 14.0, r * 2.0))
	mi.visible = false  # until its first plant: a batch with no copies still costs its draws
	add_child(mi)
	_kind_of[nm] = _kinds.size()
	var free: Array[int] = []
	_kinds.append({"name": nm, "mm": mm, "node": mi, "free": free, "top": 0, "cap": count})


func _take(ki: int) -> int:
	var k: Dictionary = _kinds[ki]
	var free: Array[int] = k["free"]
	if not free.is_empty():
		return free.pop_back()
	var top: int = k["top"]
	if top >= int(k["cap"]):
		return -1
	k["top"] = top + 1
	var mm: MultiMesh = k["mm"]
	mm.set_instance_color(top, Color.WHITE)
	mm.visible_instance_count = top + 1
	if top == 0:
		(k["node"] as MultiMeshInstance3D).visible = true
	return top


func _give(ki: int, slot: int) -> void:
	var k: Dictionary = _kinds[ki]
	(k["mm"] as MultiMesh).set_instance_transform(slot, ZERO)
	(k["free"] as Array[int]).append(slot)


# --- Driving it ----------------------------------------------------------------------------------

func _on_cell(i: int) -> void:
	if _cell_refs.has(i):
		_dirty_cells[i] = true
	var bs: Variant = _cell_blocks.get(i)
	if bs != null:
		for bi: int in bs as PackedInt32Array:
			_dirty_mean[bi] = true


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= TICK_S:
		_tick = 0.0
		_track()
		_means()
		if DevHooks.has("life-report") or DevHooks.has("town-green-report"):
			_report_t -= TICK_S
			if _report_t <= 0.0:
				_report_t = 5.0
				print("[towngreen] hub %d %s" % [site.hub_index, str(report())])
	var ht: int = Hitch.t()
	var t0: int = Time.get_ticks_usec()
	var loading: bool = BuildBudget.active() and BuildBudget.current.play_slice_us == 0
	var filling: bool = not _filled
	var budget: int = maxi(LOAD_BUDGET_US if loading else (FILL_BUDGET_US if filling else BUDGET_US), rush_us)
	if not _has_work():
		budget = 0
	elif not loading and rush_us == 0:
		budget = FrameShare.take(&"town green", budget)
	if budget > 0:
		_drain(t0 + budget)
	var used: int = Time.get_ticks_usec() - t0
	FrameShare.used(&"town green", used)
	var stat: String = "load_us_max" if loading else ("fill_us_max" if filling else "build_us_max")
	stats[stat] = maxi(int(stats.get(stat, 0)), used)
	if filling and is_finite(_lumi.x) and _todo.is_empty() and _dirty_cells.is_empty() and _ref_i >= _ref_q.size() and _near_planned():
		_filled = true
		stats["filled_ms"] = Time.get_ticks_msec() - _born_ms
	Hitch.mark("town green", ht)


func report() -> Dictionary:
	var shown: int = 0
	var by: Dictionary = {}
	for k: Dictionary in _kinds:
		var n: int = int(k["top"]) - (k["free"] as Array).size()
		shown += n
		if n > 0:
			by[k["name"]] = n
	stats["shown"] = shown
	var out: Dictionary = stats.duplicate()
	var st: float = 0.0
	var zs: Array[int] = [0, 0, 0, 0, 0]
	for bl: Block in _blocks:
		st += bl.st
		zs[clampi(bl.zone, 0, 4)] += 1
	out["stage"] = snappedf(st / maxf(_blocks.size(), 1.0), 0.01)
	if DevHooks.has("town-green-debug"):
		var cnt: Dictionary = {"clean": 0, "dirty": 0, "hub": 0, "water": 0, "other": 0, "green": 0.0, "lv": 0.0}
		var seen: Dictionary = {}
		for bl: Block in _blocks:
			for ci: int in bl.land:
				if seen.has(ci):
					continue
				seen[ci] = true
				if cells.state[ci] == 5:
					cnt["water"] += 1
				elif (cells.flags[ci] & SphereCells.F_HUB) != 0:
					cnt["hub"] += 1
				elif cells.is_dirty(ci):
					cnt["dirty"] += 1
				elif cells.state[ci] == 1:
					cnt["clean"] += 1
					cnt["green"] += cells.green[ci] / 255.0
					cnt["lv"] += cells.level[ci]
				else:
					cnt["other"] += 1
		out["cells"] = cnt
	out["zones"] = zs
	out["lumi"] = _lumi.snapped(Vector2(0.1, 0.1))
	out["kinds"] = by
	return out


## Lumi's place in the town: every block's distance band; a block whose band changed is rewritten.
func _track() -> void:
	var w: Node = manager.globe.get_parent() if manager and manager.globe else get_tree().current_scene
	var patch: Variant = w.get("patch") if w else null
	var lp := Vector2(INF, INF)
	if patch is Node3D and (patch as Node3D).is_inside_tree():
		var q: Vector3 = _inv * (patch as Node3D).global_position
		lp = Vector2(q.x, q.z)
	if lp.distance_to(_lumi) < 2.0:
		return
	_lumi = lp
	for bi: int in _blocks.size():
		var b: Block = _blocks[bi]
		var z: int = zone_of(b.c, _lumi)
		if z != b.zone:
			b.zone = z
			if b.ready:
				_todo[bi] = true
	_order_plans()


## The distance band of a block for Lumi at `at` (site-local): 0..2 small plants, 3 woody, 4 far woody.
static func zone_of(c: Vector2, at: Vector2) -> int:
	if not is_finite(at.x):
		return 4
	var d: Vector2 = ((at - c).abs() - Vector2(CityLayout.PITCH, CityLayout.PITCH) * 0.5).max(Vector2.ZERO)
	var dist: float = d.length()
	for z: int in ZONE_M.size():
		if dist <= ZONE_M[z]:
			return z
	return 3 if dist <= LOD_M else 4


## Are the blocks with small plants round Lumi (bands 0..2) all planned?
func _near_planned() -> bool:
	for b: Block in _blocks:
		if b.zone <= 2 and not b.ready:
			return false
	return true


## Plans the nearest blocks first.
func _order_plans() -> void:
	var left: Array[int] = []
	for bi: int in _blocks.size():
		if not _blocks[bi].ready:
			left.append(bi)
	var at: Vector2 = _lumi if is_finite(_lumi.x) else Vector2.ZERO
	left.sort_custom(func(a: int, b: int) -> bool: return _blocks[a].c.distance_squared_to(at) < _blocks[b].c.distance_squared_to(at))
	_plan_order = left
	_plan_i = 0


## Each block's stage from the mean green of its land cells; a change rewrites its woody spots.
func _means() -> void:
	if _dirty_mean.is_empty():
		return
	var done: Array = _dirty_mean.keys()
	_dirty_mean.clear()
	for bi: int in done:
		var b: Block = _blocks[bi]
		if not b.ready:
			continue
		var st: float = _block_stage(b)
		if absf(st - b.st) > 0.004:
			b.st = st
			for i: int in b.woody:
				_write_spot(bi, b, i)


## How green a land cell is (0..1): its regrowth green; a cell the garden's self-sown plants have
## marked planted / growing / restored (state 2-4) is clean land too, at least as green as its level
## gives (CellVerdure took the green of those away). Dirty ground is 0.
func _cell_green(ci: int) -> float:
	var st: int = cells.state[ci]
	if st < 1 or st > 4:
		return 0.0
	var g: float = float(cells.green[ci]) / 255.0
	if st >= 2 and g <= 0.0:
		g = CellVerdure.TARGET[clampi(maxi(cells.level[ci], 1), 1, 5)]
	return g


func _block_stage(b: Block) -> float:
	var sum: float = 0.0
	var n: int = 0
	for ci: int in b.land:
		if cells.state[ci] == 5 or (cells.flags[ci] & SphereCells.F_HUB) != 0:
			continue
		n += 1
		sum += _cell_green(ci)
	if n == 0:  # no ground of its own (all yard or buildings): as green as the greenest neighbour
		var best: float = 0.0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Variant = _block_of.get(b.key + d)
			if nb != null and _blocks[int(nb)].ready and not (_blocks[int(nb)] as Block).land.is_empty():
				best = maxf(best, (_blocks[int(nb)] as Block).st)
		return best
	return CellVerdure.stage_of(sum / float(n))


func _has_work() -> bool:
	return _ref_i < _ref_q.size() or not _dirty_cells.is_empty() or not _todo.is_empty() or _plan_i < _plan_order.size()


func _drain(deadline: int) -> void:
	# 1. Spots whose cell's green moved.
	if _ref_i >= _ref_q.size() and not _dirty_cells.is_empty():
		_ref_q.clear()
		_ref_i = 0
		for ci: int in _dirty_cells:
			_ref_q.append_array(_cell_refs.get(ci, PackedInt32Array()))
		_dirty_cells.clear()
	while _ref_i < _ref_q.size():
		var ref: int = _ref_q[_ref_i]
		_ref_i += 1
		_write_spot(ref >> 16, _blocks[ref >> 16], ref & 0xFFFF)
		if _ref_i % 16 == 0 and Time.get_ticks_usec() > deadline:
			return
	if Time.get_ticks_usec() > deadline:
		return
	# 2. Whole blocks (a new band, a fresh plan).
	while not _todo.is_empty():
		var bi: int = _todo.keys()[0]
		var b: Block = _blocks[bi]
		var wcur: int = int(b.get_meta("wcur", 0)) if b.has_meta("wcur") else 0
		var n: int = b.p.size()
		while wcur < n:
			_write_spot(bi, b, wcur)
			wcur += 1
			if wcur % 16 == 0 and Time.get_ticks_usec() > deadline:
				b.set_meta("wcur", wcur)
				return
		b.set_meta("wcur", 0)
		_todo.erase(bi)
		if Time.get_ticks_usec() > deadline:
			return
	# 3. Plans still to make, nearest first.
	while _plan_i < _plan_order.size():
		var bi: int = _plan_order[_plan_i]
		var b: Block = _blocks[bi]
		if b.ready:
			_plan_i += 1
			continue
		if not _plan_step(bi, b, deadline):
			return
		_plan_i += 1
		stats["planned"] = int(stats["planned"]) + 1
		if int(stats["planned"]) >= _blocks.size():
			stats["full"] = 1
		if Time.get_ticks_usec() > deadline:
			return


## Runs a block's planning jobs until the deadline. True when its plan is complete (it is then written).
func _plan_step(bi: int, b: Block, deadline: int) -> bool:
	var pl: Plan = b.get_meta("plan") if b.has_meta("plan") else null
	if pl == null:
		pl = Plan.new()
		pl.rng.seed = hash([int(_ctx.get("seed", 0)), b.key])
		b.set_meta("plan", pl)
	var wet := func(x: float, z: float) -> bool: return _wet_at(b, x, z)
	_t_job = Time.get_ticks_usec()
	while b.job < b.jobs.size():
		var job: Array = b.jobs[b.job]
		match str(job[0]):
			"cells":
				_map_cells(b)
			"rects":
				near_of(b.key, _ctx, b.rects, b.keep)
			_:
				run_job(job, site.layout, b.key, _ctx, b.rects, b.keep, pl, wet)
		b.job += 1
		var took: int = Time.get_ticks_usec() - _t_job
		if took > int(stats.get("job_us_max", 0)):
			stats["job_us_max"] = took
			stats["job_max_at"] = str(job[0])
		_t_job = Time.get_ticks_usec()
		if Time.get_ticks_usec() > deadline and b.job < b.jobs.size():
			return false
	# Done: keep the spots, their cells and patch noise; write them.
	b.p = pl.p
	b.yaw = pl.yaw
	b.rnd = pl.rnd
	b.lim = pl.lim
	b.cls = pl.cls
	b.vr = pl.vr
	b.m = pl.m
	b.remove_meta("plan")
	var n: int = b.p.size()
	b.cell.resize(n)
	b.sk.resize(n)
	b.sl.resize(n)
	b.sz.resize(n)
	var woody := PackedInt32Array()
	var near_yard := b.key.length_squared() <= 1
	for i: int in n:
		var q: Vector3 = b.p[i]
		var ci: int = _cell_in(b, q.x, q.z)
		# A yard has only one thin line of growth. Follow the root's actual cell
		# at the gutter, where two adjacent patches can share a 2 m sample.
		if b.cls[i] == S_POT or (near_yard and yard_street(q)):
			ci = grid.cell_at_from(_xf * Vector3(q.x, 0.0, q.z), ci)
		b.cell[i] = ci
		b.sk[i] = -1
		b.sl[i] = -1
		b.sz[i] = 0.0
		if b.cls[i] >= S_PIT or (ci >= 0 and (cells.flags[ci] & SphereCells.F_HUB) != 0):
			woody.append(i)
		elif ci >= 0:
			var refs: PackedInt32Array = _cell_refs.get(ci, PackedInt32Array())
			refs.append(bi * 65536 + i)
			_cell_refs[ci] = refs
	b.woody = woody
	for ci: int in b.land:
		var bs: PackedInt32Array = _cell_blocks.get(ci, PackedInt32Array())
		bs.append(bi)
		_cell_blocks[ci] = bs
	b.ready = true
	b.st = _block_stage(b)
	b.zone = zone_of(b.c, _lumi)
	stats["spots"] = int(stats["spots"]) + n
	_todo[bi] = true
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:  # a neighbour without ground follows this one
		var nb: Variant = _block_of.get(b.key + d)
		if nb != null:
			_dirty_mean[int(nb)] = true
	return true


## The cell under every 2 m square of the block's 36 m square (from the site frame to the globe).
func _map_cells(b: Block) -> void:
	var half: float = CityLayout.PITCH * 0.5
	b.grid.resize(18 * 18)
	var seen: Dictionary = {}
	var hint: int = -1
	for j: int in 18:
		for i: int in 18:
			var x: float = b.c.x - half + 1.0 + i * 2.0
			var z: float = b.c.y - half + 1.0 + j * 2.0
			hint = grid.cell_at_from(_xf * Vector3(x, 0.0, z), hint)
			b.grid[j * 18 + i] = hint
			seen[hint] = true
	var land := PackedInt32Array()
	for ci: int in seen:
		land.append(ci)
	b.land = land


func _cell_in(b: Block, x: float, z: float) -> int:
	if b.grid.is_empty():
		return -1
	var half: float = CityLayout.PITCH * 0.5
	var i: int = clampi(floori((x - b.c.x + half) * 0.5), 0, 17)
	var j: int = clampi(floori((z - b.c.y + half) * 0.5), 0, 17)
	return b.grid[j * 18 + i]


func _wet_at(b: Block, x: float, z: float) -> bool:
	var ci: int = _cell_in(b, x, z)
	return ci >= 0 and cells.state[ci] == 5


## Vertical adjustment from the surface of the joint. The moss card is
## already raised 3 cm in the kit. Keep it 4 mm above the paving even as
## it spreads. The first blades need a shallower seat than mature grass.
static func root_offset(cl: int, height: float) -> float:
	if cl == S_MOSS:
		return 0.004 - 0.03 * height
	if cl < S_BUSH and cl != S_POT:
		return -minf(0.004, 0.025 * height)
	return 0.0


## Shows (or hides) spot i of block b as it should look now.
func _write_spot(_bi: int, b: Block, i: int) -> void:
	var cl: int = b.cls[i]
	var k: float = 0.0
	var spread := 0.0
	if cl < S_PIT:
		if b.zone > 2:
			k = -1.0
		else:
			var ci: int = b.cell[i]
			if ci < 0 or cells.state[ci] == PlanetData.State.WATER or (cells.state[ci] == PlanetData.State.JUNK and cells.junk[ci] >= 1.0):
				k = -1.0
			elif (cells.flags[ci] & SphereCells.F_HUB) != 0:
				k = local_stage(b.st, b.m[i])  # hub ground (under a footprint, the yard): the block's own pace
			else:
				var stage := CellVerdure.stage_of(_cell_green(ci))
				k = verge_stage(stage, b.m[i]) if cl == S_VERGE else local_stage(stage, b.m[i])
				if cl == S_WEED or cl == S_GRASS or cl == S_MOSS:
					# Pioneers emerge along the seams through leftover rubbish. The
					# later verge, blooms and tree stages still require clean land.
					var shoots: float = CellVerdure.sprout_share(cells.state[ci], cells.junk[ci], cells.flags[ci])
					var mask: float = b.m[i]
					# The working yard omits verge strips to keep its approaches
					# clear. Let its existing gutter plants unfurl instead when
					# the cleared cell starts greening, in uneven runs.
					if stage > 0.0 and yard_street(b.p[i]):
						spread = smoothstep(0.04 + 0.28 * mask, 0.65 + 0.48 * mask, stage) * (1.0 - 0.52 * mask)
					k = maxf(k, shoots * (1.85 - 0.55 * mask) + 0.64 * spread)
	var a: Array = [] if k < 0.0 else look(cl, k, b.st, b.rnd[i], b.vr[i], b.zone, b.lim[i])
	var ki: int = -1 if a.is_empty() else int(_kind_of.get(a[0], -1))
	var sc: Vector3 = a[1] if ki >= 0 else Vector3.ZERO
	if spread > 0.0:
		if cl == S_MOSS:
			sc *= Vector3(1.0 + 0.9 * spread, 1.0, 1.0 + 0.8 * spread)
		elif cl == S_GRASS:
			sc *= Vector3(1.0 + 0.44 * spread, 1.0 + 0.49 * spread, 1.0 + 0.44 * spread)
		else:
			sc *= 1.0 + 0.32 * spread
	var size: float = sc.x + sc.y + sc.z
	if ki != b.sk[i]:
		if b.sk[i] >= 0:
			_give(b.sk[i], b.sl[i])
			b.sk[i] = -1
		if ki < 0:
			return
		var slot: int = _take(ki)
		if slot < 0:
			return
		b.sk[i] = ki
		b.sl[i] = slot
	elif ki < 0 or absf(size - b.sz[i]) < 0.006:
		return
	b.sz[i] = size
	var mm: MultiMesh = _kinds[ki]["mm"]
	var yaw: float = b.yaw[i]
	if cl == S_GRASS or cl == S_VERGE or cl == S_PIT or cl == S_WEED or cl == S_FLOWER:
		yaw += b.rnd[i] * TAU
	elif cl == S_MOSS:
		yaw += 0.52 * (b.rnd[i] - 0.5)
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(sc), b.p[i])
	xf.origin.y += root_offset(cl, sc.y)
	mm.set_instance_transform(b.sl[i], xf)
	var tint: Color = a[2]
	mm.set_instance_custom_data(b.sl[i], Color(tint.r, tint.g, tint.b, b.rnd[i]))
