extends Node3D
## [tw-sea] Draws Tidewell's outskirts round the focus (Lumi): the plan (outskirts_plan.gd)
## decides each hex once, a few hundred a frame; the pieces in view go into one MultiMesh per
## kind, look, state and distance (full within near_m, a plain-box build past it) (outskirts_meshes.gd, built a few a frame when first needed); box colliders
## only for the solid pieces within collide_m. A piece shows its restored look when most hexes
## round it are clean (SphereCells: land hexes that left the JUNK state, water hexes whose junk is
## gone), checked again a moment after a hex changes. Numbers: planet/planets/tidewell/outskirts.json.
## The optional members the shared code reads are the Hinterland's: keep_out_late, is_track_cell,
## ensure_decided.

const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")
const Meshes := preload("res://planet/planets/tidewell/outskirts_meshes.gd")
const SeaLooks := preload("res://planet/planets/tidewell/sea_looks.gd")

## Footprints or track lanes went into the keep-out for these hexes near the focus: junk made
## there before they were decided moves off them (as Hinterland.keep_out_late).
signal keep_out_late(cells: PackedInt32Array)
signal rebuilt

const LATE_KEEP_M: float = 110.0
const SMALL: Array[int] = [Plan.K_RACK, Plan.K_FLOATS, Plan.K_POST, Plan.K_SALTPAN, Plan.K_FENCE, Plan.K_POTS]
## Hand-high things: drawn to tiny_m only.
const TINY: Array[int] = [Plan.K_DRIFT, Plan.K_MARRAM]
## Tall things keep their full build this much farther out.
const NEAR_X: Dictionary = {Plan.K_STACK: 2.8, Plan.K_MARK: 1.5, Plan.K_SEAMARK: 1.5, Plan.K_SKERRY: 1.3}
const ROUND: Array[int] = [Plan.K_STACK, Plan.K_SKERRY, Plan.K_SEAMARK, Plan.K_ROCKS]
const SHADOWS: Array[int] = [Plan.K_SHACK, Plan.K_SHED, Plan.K_RIG, Plan.K_WRECK, Plan.K_WORKBOAT, Plan.K_BOAT, Plan.K_PIER, Plan.K_CAUSEWAY, Plan.K_MANGROVE, Plan.K_DOLPHIN,
	Plan.K_STACK, Plan.K_SKERRY, Plan.K_SEAMARK, Plan.K_PONTOON, Plan.K_MARK, Plan.K_ROCKS, Plan.K_RIBS, Plan.K_FENCE, Plan.K_POTS, Plan.K_DRIFT]
const ONE_STATE: Array[int] = [Plan.K_BUOY, Plan.K_WRECK]
## How freely what floats rides the waves. All of its parts must wear outskirts_meshes.gd kit_shader(): a
## work boat's lit panes do not, so it lies too heavy to move.
const RIDES: Dictionary = {Plan.K_BUOY: 1.5, Plan.K_BOAT: 1.0, Plan.K_FLOATS: 1.0, Plan.K_PONTOON: 0.35}

var plan: Plan
var focus: Node3D
var stats: Dictionary = {"cells": 0, "items": 0, "restored": 0, "rebuilds": 0, "meshes": 0, "decide_ms": 0.0, "mesh_ms": 0.0, "fill_ms": 0.0}

var _grid: SphereGrid
var _cells: SphereCells
var _keep_out: YardKeepOut
var _cfg: Dictionary = {}
var _view_m: float = 440.0
var _small_m: float = 230.0
var _tiny_m: float = 110.0
var _near_m: float = 60.0
var _collide_m: float = 60.0
var _rebuild_m: float = 40.0
var _budget_us: int = 2500
var _rings: int = 2
var _restore_at: float = 0.6
var _refresh_s: float = 1.5

var _pending := PackedInt32Array()
var _pending_at: int = 0
var _view := PackedInt32Array()
var _last_pos := Vector3.INF
var _sea: SeaLooks               # white water and mirrored lamps round the pieces in the sea
var _body: StaticBody3D
var _body_pos := Vector3.INF
var _mm: Dictionary = {}        # key -> MultiMeshInstance3D
var _queue: Array[int] = []     # mesh keys waiting to be built
var _registered: Dictionary = {}
var _late := PackedInt32Array()
var _ensuring: bool = false
var _clean_frac: Dictionary = {}  # cell -> bool (restored look)
var _was_clean: Dictionary = {}
var _dirty_in: float = -1.0
var _foot: Dictionary = {}       # cell -> [[world -> piece frame, Rect2, radius]] (blocks())


func setup(ctx: Dictionary) -> void:
	_grid = ctx.get("grid")
	_cells = ctx.get("cells")
	_keep_out = ctx.get("keep_out") as YardKeepOut
	focus = ctx.get("focus") as Node3D
	_cfg = Plan.load_cfg()
	_view_m = float(_cfg.get("view_m", _view_m))
	_small_m = float(_cfg.get("small_m", _small_m))
	_tiny_m = float(_cfg.get("tiny_m", _tiny_m))
	_near_m = float(_cfg.get("near_m", _near_m))
	_collide_m = float(_cfg.get("collide_m", _collide_m))
	_rebuild_m = float(_cfg.get("rebuild_m", _rebuild_m))
	_budget_us = int(_cfg.get("decide_usec", _budget_us))
	var rs: Dictionary = _cfg.get("restore", {})
	_rings = int(rs.get("rings", _rings))
	_restore_at = float(rs.get("at", _restore_at))
	_refresh_s = float(rs.get("refresh_s", _refresh_s))
	plan = Plan.new()
	plan.setup(_grid, ctx.get("terrain"), _cells, ctx.get("hubs", []), int(ctx.get("seed", 4471)), _keep_out, _cfg)
	_body = StaticBody3D.new()
	_body.name = "Colliders"
	add_child(_body)
	_sea = SeaLooks.new()
	_sea.name = "SeaLooks"
	add_child(_sea)
	_sea.setup(plan)
	_cells.cell_changed.connect(_on_cell_changed)
	set_process(true)
	print("[tw-sea] outskirts up: %d routes between %d bases, junk keep-out %s" % [plan.routes.size(), plan.hubs.size(), "on" if _keep_out else "off"])


# --- What the shared code may ask ----------------------------------------------------------

## For the junk field (SphereField.pile_block): no mounds on a hex the track crosses.
func is_track_cell(c: int) -> bool:
	return plan != null and plan.is_track_cell(c)


## Decides hex c and its neighbours now and puts them in the junk keep-out (SphereField asks
## before it lays a hex's junk, so nothing is laid on the track or inside a shack).
func ensure_decided(c: int) -> void:
	if plan == null:
		return
	_ensuring = true
	for o: int in _grid.cells_around(c, 1):
		_decide(o)
	_ensuring = false


func decided(c: int) -> Array:
	return plan.decide(c) if plan != null and plan.is_decided(c) else []


## The solid pieces within m metres of a direction as [[unit dir, radius m]], the shape
## SphereCrew.set_obstacles takes (the shared code may feed the robots with it; hexes not yet
## decided are decided now).
func solid_circles_near(dir: Vector3, m: float) -> Array:
	var out: Array = []
	if plan == null:
		return out
	for c: int in _grid.cells_within(dir.normalized(), m):
		_decide(c)
		for e: Array in plan.decide(c):
			if float(e[4]) > 0.0:
				for part: Array in _solid_parts(e):
					var at: Vector3 = (e[1] as Transform3D).origin + (e[1] as Transform3D).basis.x.normalized() * float(part[0])
					out.append([at.normalized(), (part[1] as Vector2).length() * 0.5])
	return out


## Whether a direction lies under a land piece's footprint (grown 1 m) or on the track's lane:
## the junk field's keep-out (SphereField.keep_out takes this Callable) on a planet that has no
## YardKeepOut, so no junk is laid inside a shack or on the track.
func blocks(dir: Vector3) -> bool:
	if plan == null:
		return false
	var d: Vector3 = dir.normalized()
	for o: int in _grid.cells_around(_grid.cell_at(d), 1):
		var fp: Variant = _foot.get(o)
		if fp == null:
			fp = _footprints(o)
			_foot[o] = fp
		for f: Array in fp:
			var lp: Vector3 = (f[0] as Transform3D) * (d * float(f[2]))
			if (f[1] as Rect2).has_point(Vector2(lp.x, lp.z)):
				return true
	return false


func _footprints(c: int) -> Array:
	var out: Array = []
	if plan.is_water(c):
		return out
	_decide(c)
	for e: Array in plan.decide(c):
		var k: int = e[0]
		if Plan.WHERE[k] == 1:
			continue
		var xf: Transform3D = e[1]
		var sz: Vector2 = e[2]
		var fr := Transform3D(xf.basis.orthonormalized(), xf.origin)
		var r: Rect2 = Rect2(-0.8, 0.0, 1.6, sz.y) if k == Plan.K_TRACK else Rect2(-sz * 0.5, sz).grow(1.0)
		out.append([fr.affine_inverse(), r, xf.origin.length()])
	return out


func is_settled() -> bool:
	return _last_pos != Vector3.INF and _pending_at >= _pending.size() and _queue.is_empty() \
		and focus != null and is_instance_valid(focus) and focus.global_position.distance_to(_last_pos) <= _rebuild_m


# --- Streaming -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if plan == null or focus == null or not is_instance_valid(focus) or not focus.is_inside_tree():
		return
	var pos: Vector3 = focus.global_position
	# A slow frame gets a bigger share, so the land stands as soon on a slow computer as on a fast one.
	var budget: int = clampi(int(delta * 120000.0), _budget_us, _budget_us * 16)
	if _pending_at < _pending.size():
		var t0: int = Time.get_ticks_usec()
		while _pending_at < _pending.size():
			_decide(_pending[_pending_at])
			_pending_at += 1
			if Time.get_ticks_usec() - t0 > budget:
				break
		if not _late.is_empty():
			var late: PackedInt32Array = _late
			_late = PackedInt32Array()
			keep_out_late.emit(late)
		Hitch.mark("tw outskirts decide", t0 if Hitch.on else 0)
		stats["decide_ms"] = float(stats["decide_ms"]) + float(Time.get_ticks_usec() - t0) / 1000.0
		if _pending_at >= _pending.size():
			_view = _pending
			_fill(pos)
		return
	if not _queue.is_empty():
		var t1: int = Time.get_ticks_usec()
		while not _queue.is_empty():
			_build_mesh(_queue.pop_back())
			if Time.get_ticks_usec() - t1 > budget:
				break
		Hitch.mark("tw outskirts mesh", t1 if Hitch.on else 0)
		stats["mesh_ms"] = float(stats["mesh_ms"]) + float(Time.get_ticks_usec() - t1) / 1000.0
		if _queue.is_empty():
			_fill(pos)
		return
	if _last_pos == Vector3.INF or pos.distance_to(_last_pos) > _rebuild_m:
		_last_pos = pos
		_pending = _grid.cells_within(pos.normalized(), _view_m)
		_pending_at = 0
		return
	if _dirty_in >= 0.0:
		_dirty_in -= delta
		if _dirty_in < 0.0:
			_fill(pos)
			return
	if _body_pos == Vector3.INF or pos.distance_to(_body_pos) > 10.0:
		_colliders(pos)


func _decide(c: int) -> void:
	if _registered.has(c):
		return
	_registered[c] = true
	var lst: Array = plan.decide(c)
	stats["cells"] = int(stats["cells"]) + 1
	if lst.is_empty() or _keep_out == null:
		return
	var hard: Array = []
	var soft: Array = []
	for e: Array in lst:
		var k: int = e[0]
		var xf: Transform3D = e[1]
		var sz: Vector2 = e[2]
		if k == Plan.K_TRACK:
			soft.append([Transform3D(xf.basis.orthonormalized(), xf.origin), Rect2(-0.8, 0.0, 1.6, sz.y)])
		elif Plan.WHERE[k] == 1 or plan.is_water(c):
			continue  # nothing is laid on the water by the land junk field
		elif k == Plan.K_MARRAM or k == Plan.K_DRIFT:
			continue  # trash lies among them
		elif k == Plan.K_SALTPAN or k == Plan.K_FENCE:
			soft.append([Transform3D(xf.basis.orthonormalized(), xf.origin), Rect2(-sz * 0.5, sz)])
		else:
			hard.append([Transform3D(xf.basis.orthonormalized(), xf.origin), Rect2(-sz * 0.5, sz)])
	if not hard.is_empty():
		_keep_out.add_world("twsea%d" % c, hard)
	if not soft.is_empty():
		_keep_out.add_world("twsea_lane%d" % c, soft, true)
	if (not hard.is_empty() or not soft.is_empty()) and not _ensuring and focus != null and is_instance_valid(focus) \
			and (_grid.centers[c] * focus.global_position.length()).distance_to(focus.global_position) < LATE_KEEP_M:
		_late.append(c)


# --- Clean or not --------------------------------------------------------------------------

func _is_clean(c: int) -> bool:
	if _cells.state[c] == Plan.WATER:
		return _cells.junk[c] <= SphereCells.CLEAN_LEFT
	return _cells.state[c] != 0 or _cells.junk[c] <= SphereCells.CLEAN_LEFT


## Whether the pieces of hex c show their restored look.
func restored_at(c: int) -> bool:
	var v: Variant = _clean_frac.get(c)
	if v != null:
		return v
	var around: PackedInt32Array = _grid.cells_around(c, _rings)
	var n: int = 0
	for o: int in around:
		var cl: bool = _is_clean(o)
		_was_clean[o] = cl
		if cl:
			n += 1
	var res: bool = float(n) >= _restore_at * float(around.size())
	_clean_frac[c] = res
	return res


func _on_cell_changed(c: int) -> void:
	if not _was_clean.has(c):
		return
	var now: bool = _is_clean(c)
	if bool(_was_clean[c]) == now:
		return
	_was_clean[c] = now
	for o: int in _grid.cells_around(c, _rings):
		_clean_frac.erase(o)
	if _dirty_in < 0.0:
		_dirty_in = _refresh_s


# --- Drawing -------------------------------------------------------------------------------

static func _key(kind: int, variant: int, restored: bool, far: bool) -> int:
	return ((kind * 8 + variant) * 2 + (1 if restored else 0)) * 2 + (1 if far else 0)


func _build_mesh(key: int) -> void:
	var far: bool = key % 2 == 1
	@warning_ignore("integer_division")
	var restored: bool = (key / 2) % 2 == 1
	@warning_ignore("integer_division")
	var kv: int = key / 4
	@warning_ignore("integer_division")
	var kind: int = kv / 8
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Meshes.build(kind, kv % 8, restored, far)
	var mi := MultiMeshInstance3D.new()
	mi.name = "%s%d_%s%s" % [Plan.NAMES[kind], kv % 8, "restored" if restored else "ruin", "_far" if far else ""]
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in SHADOWS and not far else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)
	add_child(mi)
	_mm[key] = mi
	stats["meshes"] = int(stats["meshes"]) + 1


## What is drawn while the mesh for `key` waits to be built: the same piece in its other build or its
## other state. Without it a shack or a pier was gone for a moment as Lumi came near it, and again as
## the ground round it came clean.
func _stand_in(key: int) -> int:
	for other: int in [key ^ 1, key ^ 2, key ^ 3]:
		if _mm.has(other):
			return other
	return key


## What the sea does to a piece, for outskirts_meshes.gd RIDE. On land, aground or sunk: nothing (a
## wreck lies aslant and deep, so its own y says nothing about where the water stands on it).
func _custom_of(e: Array, c: int) -> Color:
	var k: int = e[0]
	if Plan.WHERE[k] == 0 or int(e[5]) & Plan.F_WRECKED or (Plan.WHERE[k] == 2 and not plan.is_water(c)):
		return Color(0, 0, 0, 0)
	var free: float = float(RIDES.get(k, 0.0))
	var beat: float = fposmod((e[1] as Transform3D).origin.dot(Vector3(0.37, 0.59, 0.73)), 1.0)
	return Color(free, beat, 0.5 if free > 0.0 else 1.0, 1.0 if k == Plan.K_FLOATS else 0.0)


func _fill(pos: Vector3) -> void:
	var t0: int = Time.get_ticks_usec()
	_dirty_in = -1.0
	var lists: Dictionary = {}
	var view2: float = (_view_m + 20.0) * (_view_m + 20.0)
	var small2: float = _small_m * _small_m
	var tiny2: float = _tiny_m * _tiny_m
	var near2: float = _near_m * _near_m
	var sea2: float = _sea.reach_m() * _sea.reach_m()
	var by_the_sea: Array = []
	var n: int = 0
	var n_res: int = 0
	for c: int in _view:
		if not plan.is_decided(c):
			continue
		var lst: Array = plan.decide(c)
		if lst.is_empty():
			continue
		var res: bool = restored_at(c)
		for e: Array in lst:
			var k: int = e[0]
			var xf: Transform3D = e[1]
			var d2: float = xf.origin.distance_squared_to(pos)
			if d2 > view2 or (d2 > small2 and k in SMALL) or (d2 > tiny2 and k in TINY):
				continue
			var r: bool = res and not (int(e[5]) & Plan.F_WRECKED) and not k in ONE_STATE
			if k == Plan.K_PIER or k == Plan.K_CAUSEWAY:
				xf = Transform3D(xf.basis.scaled_local(Vector3(1, 1, (e[2] as Vector2).y / Plan.SIZE[k].z)), xf.origin)
			var key: int = _key(k, int(e[3]), r, d2 > near2 * float(NEAR_X.get(k, 1.0)) * float(NEAR_X.get(k, 1.0)) and k != Plan.K_TRACK)
			if not _mm.has(key):
				if not key in _queue:
					_queue.append(key)
				key = _stand_in(key)
			if not lists.has(key):
				lists[key] = []
			(lists[key] as Array).append([xf, _custom_of(e, c)])
			n += 1
			if r:
				n_res += 1
			if d2 < sea2 and SeaLooks.matters(k):
				# Its lamps are lit if the mesh that is drawn has them: the full build, restored (_key).
				by_the_sea.append([e, xf, res, key & 3 == 2, Plan.WHERE[k] == 1 or (Plan.WHERE[k] == 2 and plan.is_water(c))])
	for key: int in _mm:
		var mm: MultiMesh = (_mm[key] as MultiMeshInstance3D).multimesh
		var drawn: Array = lists.get(key, [])
		mm.instance_count = drawn.size()
		for i: int in drawn.size():
			mm.set_instance_transform(i, drawn[i][0])
			mm.set_instance_custom_data(i, drawn[i][1])
	_sea.show_round(pos, by_the_sea)
	stats["items"] = n
	stats["restored"] = n_res
	stats["rebuilds"] = int(stats["rebuilds"]) + 1
	stats["fill_ms"] = float(Time.get_ticks_usec() - t0) / 1000.0
	Hitch.mark("tw outskirts fill", t0 if Hitch.on else 0)
	_colliders(pos)
	if _queue.is_empty():
		rebuilt.emit()


## Box colliders for the solid pieces near the focus (one body, rebuilt as he moves).
func _colliders(pos: Vector3) -> void:
	_body_pos = pos
	for ch: Node in _body.get_children():
		ch.free()
	var lim2: float = _collide_m * _collide_m
	for c: int in _grid.cells_within(pos.normalized(), _collide_m + 20.0):
		if not plan.is_decided(c):
			continue
		for e: Array in plan.decide(c):
			var h: float = e[4]
			if h <= 0.0:
				continue
			var xf: Transform3D = e[1]
			if xf.origin.distance_squared_to(pos) > lim2:
				continue
			var up := Transform3D(xf.basis.orthonormalized(), xf.origin)
			for part: Array in _solid_parts(e):
				var cs := CollisionShape3D.new()
				var sz: Vector2 = part[1]
				if int(e[0]) in ROUND:
					var cyl := CylinderShape3D.new()
					cyl.radius = minf(sz.x, sz.y) * 0.5
					cyl.height = h + 2.0
					cs.shape = cyl
				else:
					var box := BoxShape3D.new()
					box.size = Vector3(sz.x, h + 2.0, sz.y)
					cs.shape = box
				cs.transform = up * Transform3D(Basis.IDENTITY, Vector3(float(part[0]), h * 0.5 - 1.0, 0))
				_body.add_child(cs)


## A piece's solid parts as [metres along its X, footprint]: an arch has two legs.
static func _solid_parts(e: Array) -> Array:
	if int(e[0]) == Plan.K_STACK and int(e[3]) == Plan.ARCH:
		return [[-Plan.ARCH_LEG_M, Vector2(7.6, 7.6)], [Plan.ARCH_LEG_M, Vector2(7.0, 7.0)]]
	return [[0.0, e[2]]]
