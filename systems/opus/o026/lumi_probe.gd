extends RefCounted
## Vendored unchanged from fable/verdance-F016-96cf7d7 (86ace53, systems/fable/f016/) for O026;
## only the preload path differs. Re-run on 6762a034 gives F016's published path bit for bit.
## F016. Measures what one loadout of Lumi's upgrades earns per minute of
## hand work, on a fixed seeded workload of real junk.
##
## Real game rules used: SphereField pieces, sizes and positions; the scoop
## zone (SphereField.find_scoop_target_sized, as Patch calls it through
## Pace.find_scoop_target); SphereField.bite, remove_piece and check_clean
## (the 95% rule); Compartment and its Perfect band; Pace.press_rule;
## Economy.evaluate_cube; Economy.hex_bonus; Pace.MagnetArm; every stat
## through Economy.stat with a level map; Patch.CUBE_TIME and the scoop_walk
## share of data/patch.json.
##
## Modelled, not played: Lumi's path. "lanes" walks each block in straight
## strips one scoop zone apart with the scoop held, stopping while the zone
## still offers a piece, then picks up what the strips missed. "nearest"
## turns to the nearest piece he can lift, walks until it is in reach and
## scoops, again and again (an expert's shortest path). A full stack of bales
## goes to the scale and back in a straight line. One policy runs for every
## loadout, so differences between loadouts come from the stats alone. No currency is credited: income is summed in
## the report and GameState's wallet is never touched.

const HOME := 100
const RATE_UPGRADES: Array[String] = [
	"compartment_size", "scoop_width", "tread_speed", "carry_stack", "compactor_pressure",
	"scoop_speed", "laser_reach", "multi_lock", "lift_strength", "magnet_arm", "auto_compactor",
]

var grid: SphereGrid
var terrain: SphereTerrain
var world_seed := 4471
var work_cells := PackedInt32Array()
var depot := Vector3.ZERO

var _restore: Dictionary = {}
var _open := false


## The magnet arm moves pieces through the junk view. This stands in for
## the view's bookkeeping half (SphereJunkView.move_piece) without drawing.
class PieceMover:
	var field: SphereField
	var moved := 0

	func move_piece(pid: int, pos: Vector3) -> void:
		field.piece_pos[pid] = pos
		var xf: Transform3D = field.piece_xf[pid]
		xf.origin = pos
		field.piece_xf[pid] = xf
		moved += 1


static func options(overrides: Dictionary = {}) -> Dictionary:
	var o := {
		## Distance from the scale to the first work block, metres.
		"haul_m": 60.0,
		"cells": 3,
		## True: the starter yard's rule (nothing medium or large is laid).
		"small_only": false,
		## Seconds from the Perfect cue to the press.
		"reaction_s": 0.32,
		## Share of move_speed on the way to the scale and back (1 = walk,
		## data/patch.json boost_mult for a player who always boosts).
		"haul_speed": 1.0,
		## "lanes" or "nearest" (see the header).
		"policy": "lanes",
		"lane_step_m": 0.25,
		"limit_s": 7200.0,
	}
	o.merge(overrides, true)
	return o


## A fresh game's state, so Economy.stat carries no research, design or hub
## bonus from whatever was loaded. close() puts everything back.
func open(p_seed: int = 4471) -> void:
	_restore = {
		"save": GameState.to_dict(), "profile": CradleMode.profile, "planet": PlanetCfg.current,
		"clock": GameState._clock, "accum": GameState._sim_accum,
		"income": GameState._income_log.duplicate(), "crew_sales": GameState._crew_sales.duplicate(),
	}
	PlanetCfg.current = "verdance"
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Research.reload()
	world_seed = p_seed
	grid = SphereGrid.for_hex_size(5, 10.0)
	terrain = SphereTerrain.new(grid, world_seed)
	_open = true


func close() -> void:
	if not _open:
		return
	_open = false
	CradleMode.profile = _restore["profile"]
	PlanetCfg.current = _restore["planet"]
	GameState.from_dict(_restore["save"])
	GameState._clock = _restore["clock"]
	GameState._sim_accum = _restore["accum"]
	GameState._income_log = _restore["income"]
	GameState._crew_sales = _restore["crew_sales"]
	Research.reload()


static func key(levels: Dictionary) -> String:
	var ids := levels.keys()
	ids.sort()
	var out := PackedStringArray()
	for id: String in ids:
		if int(levels[id]) > 0:
			out.append("%s%d" % [id, int(levels[id])])
	return ",".join(out)


func _new_field() -> SphereField:
	var cells := SphereCells.new(grid.cell_count())
	cells.set_junk(HOME, 0.0)
	return SphereField.new(grid, terrain, cells, world_seed)


## The land blocks worked: the dirty land cells nearest a point haul_m from
## the scale, nearest first. Deterministic for a seed.
func _pick_cells(field: SphereField, opt: Dictionary) -> PackedInt32Array:
	depot = field.hex_center(HOME)
	var want := float(opt["haul_m"])
	var anchor := -1
	var best := INF
	for c: int in grid.cell_count():
		if c == HOME or field.hex_water[c] == 1 or field.hex_hub[c] == 1 or field.locked.has(c):
			continue
		var d := absf(field.hex_center(c).distance_to(depot) - want)
		if d < best - 0.001:
			best = d
			anchor = c
	var ranked: Array = []
	var at := field.hex_center(anchor)
	for c: int in grid.cell_count():
		if c == HOME or field.hex_water[c] == 1 or field.hex_hub[c] == 1 or field.locked.has(c):
			continue
		var d := field.hex_center(c).distance_to(at)
		if d < 60.0:
			ranked.append([d, c])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out := PackedInt32Array()
	for i: int in mini(int(opt["cells"]), ranked.size()):
		out.append(ranked[i][1])
	return out


## Plays the workload with `levels` (upgrade id -> level) and returns the
## report. Every run starts from the same untouched field.
func run(levels: Dictionary, overrides: Dictionary = {}) -> Dictionary:
	var sim := Sim.new()
	sim.opt = options(overrides)
	sim.field = _new_field()
	work_cells = _pick_cells(sim.field, sim.opt)
	sim.depot = depot
	if bool(sim.opt["small_only"]):
		for c: int in work_cells:
			sim.field.small_only[c] = true
	sim.setup(levels)
	var r := sim.play(work_cells)
	r["key"] = key(levels)
	return r


class Sim:
	var opt: Dictionary
	var field: SphereField
	var depot: Vector3
	var cap: float
	var width: float
	var reach: float
	var locks: int
	var period: float
	var speed: float
	var stack: int
	var value_mult: float
	var magnet: float
	var lift: int
	var auto: bool
	var walk_k: float
	var turn_max: float
	var band: Array
	var chest := Compartment.new()
	var arm := Pace.MagnetArm.new()
	var mover := PieceMover.new()
	var pos: Vector3
	var fwd: Vector3
	var carried := 0
	var held := 0.0
	var r: Dictionary

	func setup(levels: Dictionary) -> void:
		cap = Economy.stat("capacity", levels)
		width = Economy.stat("scoop_width", levels)
		reach = Economy.stat("scoop_reach", levels)
		locks = maxi(1, roundi(Economy.stat("pickup_count", levels)))
		period = 1.0 / maxf(Economy.stat("scoop_rate", levels), 0.5)
		speed = Economy.stat("move_speed", levels)
		stack = maxi(1, roundi(Economy.stat("carry_stack", levels)))
		value_mult = Economy.stat("cube_value_mult", levels)
		magnet = Economy.stat("magnet_radius", levels)
		lift = clampi(roundi(Economy.stat("lift_class", levels)), Pace.SIZE_SMALL, Pace.SIZE_LARGE)
		auto = Economy.stat("auto_compactor", levels) >= 1.0
		var mv: Dictionary = Economy.read_json("res://data/patch.json").get("move", {})
		walk_k = float(mv.get("scoop_walk", 0.55))
		turn_max = float(mv.get("turn_max", 9.0))
		band = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
		mover.field = field
		r = {
			"scoop_s": 0.0, "seek_s": 0.0, "press_s": 0.0, "haul_s": 0.0,
			"sales": 0.0, "bonus": 0.0, "bales": 0, "perfect": 0, "lumpy": 0, "penalized": 0, "trips": 0,
			"hexes": 0, "stuck": 0, "pulses": 0, "seeks": 0, "volume": 0.0,
			"by_size": [0.0, 0.0, 0.0], "left_by_size": [0.0, 0.0, 0.0], "materials": {}, "magnet_moves": 0,
		}

	func elapsed() -> float:
		return float(r["scoop_s"]) + float(r["seek_s"]) + float(r["press_s"]) + float(r["haul_s"])

	func over() -> bool:
		return elapsed() >= float(opt["limit_s"])

	func _stop_bite(before: float) -> bool:
		return not chest.can_accept(cap) or (not auto and chest.entered_band(before, cap, band))

	func _take(p: int) -> void:
		var kind: String = Economy.junk_ids[field.piece_type[p]]
		var size := int(field.piece_size[p])
		var hex := field.piece_hex[p]
		var volume := field.bite(p)
		var clean := field.remove_piece(p) if field.is_whole_take(p, volume) else field.check_clean(hex)
		chest.reserve(volume)
		chest.add(kind, volume)
		r["volume"] += volume
		r["by_size"][size] += volume
		r["materials"][kind] = float(r["materials"].get(kind, 0.0)) + volume
		if clean:
			r["hexes"] += 1
			r["bonus"] += Economy.hex_bonus(field.hex_total[hex]).to_float()

	## One scoop pulse: up to `locks` bites from the zone, as Patch's scoop
	## tick takes them. Returns how many locks found a piece.
	func pulse() -> int:
		var took := 0
		var before := chest.reserved_fill()
		for k: int in locks:
			if k > 0 and _stop_bite(before):
				break
			var pid := field.find_scoop_target_sized(pos, fwd, reach, width, lift)
			if pid < 0:
				break
			_take(pid)
			took += 1
			for e: int in field.cluster_extra(pid):
				if _stop_bite(before):
					break
				if field.piece_alive[e] == 1 and field.piece_size[e] <= lift:
					_take(e)
		if took > 0:
			r["pulses"] += 1
			r["scoop_s"] += period
			pull(period)
		return took

	## Presses and hauls when the game's rule says so. True if it pressed.
	func press_if_due(force: bool = false) -> bool:
		var due := not chest.can_accept(cap) or (not auto and chest.ratio(cap) >= float(band[0]))
		if not (due or (force and chest.reserved_fill() > 0.0001)):
			return false
		var info := Economy.evaluate_cube(chest.take_all(), cap, value_mult)
		r["press_s"] += Patch.CUBE_TIME + (0.0 if auto else float(opt["reaction_s"]))
		r["bales"] += 1
		r["perfect"] += 1 if info["perfect"] else 0
		r["lumpy"] += 1 if info["lumpy"] else 0
		r["penalized"] += 1 if info["penalized"] else 0
		held += (info["value"] as BigNum).to_float()
		carried += 1
		if carried >= stack:
			haul(true)
		return true

	func haul(back: bool) -> void:
		if carried == 0:
			return
		var d := pos.distance_to(depot)
		var v := speed * float(opt["haul_speed"])
		r["haul_s"] += d / (v * (1.0 - 0.03 * carried))
		if back:
			r["haul_s"] += d / v
		r["sales"] += held
		r["trips"] += 1
		held = 0.0
		carried = 0

	## The real magnet arm, stepped at 20 Hz over the time that just passed.
	func pull(seconds: float) -> void:
		if magnet <= 0.0:
			return
		var limit := 2 + roundi(magnet / 0.6)
		var left := minf(seconds, 3.0)
		while left > 0.0:
			var dt := minf(left, 0.05)
			left -= dt
			arm.step(field, mover, pos, reach + magnet, dt, limit, lift)

	## Scoops here until the zone is empty, pressing as the chest fills.
	func work_here() -> void:
		while not over():
			var took := pulse()
			press_if_due()
			if took == 0:
				return

	func _walk(to: Vector3, k: float) -> void:
		var d := pos.distance_to(to)
		r["seek_s"] += d / (speed * k)
		pull(d / (speed * k))
		pos = to

	## Straight strips over the block, one scoop zone apart.
	func lanes(cell: int) -> void:
		var c := field.hex_center(cell)
		var up := c.normalized()
		var e1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		var e2 := up.cross(e1)
		var radius := 0.0
		for p: int in field.pieces_in(cell):
			var d := field.piece_pos[p] - c
			radius = maxf(radius, (d - up * d.dot(up)).length())
		radius += 0.5
		var spacing := width + reach * 0.25
		var step := float(opt["lane_step_m"])
		var y := -radius + spacing * 0.5
		var flip := false
		while y < radius and not over():
			var half := sqrt(maxf(radius * radius - y * y, 0.0))
			var from := c + e2 * y + e1 * (half if flip else -half)
			var dir := -e1 if flip else e1
			_walk(from, 1.0)
			r["seek_s"] += fwd.angle_to(dir) / turn_max
			fwd = dir
			var s := 0.0
			while s <= half * 2.0 and not over():
				work_here()
				pos += dir * step
				r["seek_s"] += step / (speed * walk_k)
				pull(step / (speed * walk_k))
				s += step
			y += spacing
			flip = not flip

	## Goes to the nearest piece he can lift, again and again.
	func nearest(cell: int) -> void:
		var skip: Dictionary = {}
		while not over():
			work_here()
			var target := -1
			var near := INF
			for p: int in field.pieces_in(cell):
				if field.piece_alive[p] == 0 or field.piece_size[p] > lift or skip.has(p):
					continue
				var d := field.piece_pos[p].distance_squared_to(pos)
				if d < near:
					near = d
					target = p
			if target < 0:
				return
			var to := field.piece_pos[target] - pos
			var up := pos.normalized()
			to -= up * to.dot(up)
			var dist := to.length()
			var dir := to / dist if dist > 0.001 else fwd
			var step := maxf(0.0, dist - reach * 0.85)
			var t := fwd.angle_to(dir) / turn_max + step / (speed * walk_k)
			fwd = dir
			pos = (pos + dir * step).normalized() * pos.length()
			r["seek_s"] += t
			r["seeks"] += 1
			pull(t)
			if field.find_scoop_target_sized(pos, fwd, reach, width, lift) < 0:
				skip[target] = true  # out of the zone's height band, or under a lock

	func play(cells: PackedInt32Array) -> Dictionary:
		pos = field.hex_center(cells[0])
		fwd = (depot - pos).normalized()
		for cell: int in cells:
			field.materialize(cell)
			var was_clean := field.hex_clean[cell] == 1
			if str(opt["policy"]) == "lanes":
				lanes(cell)
			nearest(cell)
			if field.hex_clean[cell] == 0 and not was_clean:
				r["stuck"] += 1
			if over():
				break
		press_if_due(true)
		haul(false)
		for cell: int in cells:
			for p: int in field.pieces_in(cell):
				if field.piece_alive[p] == 1:
					r["left_by_size"][int(field.piece_size[p])] += field.piece_vol[p]
		r["magnet_moves"] = mover.moved
		r["total"] = 0.0
		for cell: int in cells:
			r["total"] += field.hex_total[cell]
		r["time_s"] = elapsed()
		r["income"] = float(r["sales"]) + float(r["bonus"])
		r["per_min"] = float(r["income"]) * 60.0 / maxf(float(r["time_s"]), 0.001)
		r["kinds"] = (r["materials"] as Dictionary).size()
		return r
