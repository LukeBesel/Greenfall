extends RefCounted
## Claude 2 C226-C230: restoration state replay harness (test support only, never loaded by the game).
##
## One small globe patch (grid level 4, 19 cells round a hub) driven through the PRODUCTION cell
## writers by a list of ops, with a canonical per-cell transition log, component hashes, the
## game's own reload oracle (SphereField rebuilt from SphereCells, as a load does) and a
## save/rebuild split. Everything here is FORCED STATE: no input, no scene, no playthrough.
##
## Production calls per op (T = short transcription of a caller that needs the whole slice):
##   lumi_take   SphereField.remove_piece + OrbitPlanet.write_cell          (T SliceOrbit.collect_piece)
##   lumi_bite   SphereField.bite / check_clean + OrbitPlanet.write_cell    (T Patch._take_piece + SliceOrbit.piece_bitten)
##   crew_far    SphereCrew.junk_left + SphereCrew.work_cell               (T SphereCrew._work, numbers branch)
##   crew_piece  SphereField.remove_piece + SphereWork.write_cell           (T SphereCrew._work_pieces, pickup lines)
##   catch_up    SphereWork.take_units + HexLevels.track_away               (T RemoteProgress landing)
##   mat         SphereField.materialize                                    (OrbitPlanet near fill)
##   mat_begin   SphereField.materialize_step, 1 us                         (OrbitPlanet._drain_fill, a cell begun this frame)
##   grow        AutoGrow.sow_step per cell + Garden._process + HexLevels.step
##   rain        Garden.rain_mult = Events.RAIN_GROW / 1.0                  (T Events._update_rain / end)
##   split       SphereCells/SphereField/Garden/HexLevels persist -> JSON -> rebuild (a save and load)
## Wiring as OrbitCrews.build_crew: crew.cell_worked -> OrbitPlanet.write_cell,
## crew.cell_cleaned -> on_hex_clean (T SliceOrbit.on_hex_clean: state, hexes_paid, hex level
## tracking), EventBus.hex_level_changed -> SphereCells.set_level (T SliceOrbit._on_hex_level).

const LEVEL: int = 4
const SEED: int = 4471
const RINGS: int = 2

class Yard extends Node:
	var field: SphereField
	var planet: PlanetData
	var view: Node
	var garden: Garden
	var hex_levels: HexLevels
	func set_life(_id: int, _life: float) -> void:
		pass

class QuietGarden extends Garden:
	func on_paving(_s: int) -> bool:
		return false
	func _update_inst(_s: int) -> void:
		pass

var host: Node
var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var field: SphereField
var yard: Yard
var globe: OrbitPlanet
var crew: SphereCrew
var patch := PackedInt32Array()
var land := PackedInt32Array()   # patch land, hub ground excluded (ring order, nearest the hub first)
var hub: int = -1
var water: int = -1
var eager: bool = false
var seed0: int = 1
var op_i: int = 0
var lines := PackedStringArray()        # the canonical transition log
var violations := PackedStringArray()   # "op index|invariant|detail"
var notes := PackedStringArray()        # soft observations (N ids), same format
var clean_events: Dictionary = {}       # cell -> on_hex_clean calls
var first_events: Dictionary = {}       # cell -> calls that paid the first-clean bonus
var units_baled: float = 0.0            # junk units the crews were credited (crew_far, crew_piece, catch_up)
var raining: bool = false
var check_each: bool = true
var remake: bool = true
var splits: int = 0
var kind_n: Dictionary = {}             # op kind -> how many ran: the random seed of an op follows its kind and count,
                                        # never its place in the log, so a swap or an inserted save draws the same numbers
var _kn: int = 0
var _prev_level: Dictionary = {}
var _alive: bool = false
var _gs: Dictionary = {}
var _active_crew: SphereCrew


# --- Build, save, rebuild ---------------------------------------------------------------------

func build(p_host: Node, p_eager: bool = false, p_seed: int = 1, snap: Dictionary = {}) -> void:
	host = p_host
	eager = p_eager
	seed0 = p_seed
	if _gs.is_empty():
		_gs = {"world": GameState.world, "orbit": GameState.orbit, "stats": GameState.stats, "currencies": GameState.currencies,
			"flags": GameState.flags, "force": AutoGrow.force}
		_active_crew = SphereCrew.active
		GameState.stats = {}
		GameState.currencies = {}
		GameState.flags = {}
	AutoGrow.force = 1
	grid = SphereGrid.for_hex_size(LEVEL, 10.0)
	if terrain == null:
		terrain = SphereTerrain.new(grid, SEED)
	hub = grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	patch = grid.cells_around(hub, RINGS)
	water = patch[patch.size() - 1]
	cells = SphereCells.new(grid.cell_count())
	cells.flags[hub] = SphereCells.F_HUB | SphereCells.F_SITE
	cells.junk[hub] = 0.0
	cells.state[hub] = 1
	cells.state[water] = 5
	cells.junk[patch[3]] = 0.0
	cells.state[patch[3]] = 1
	cells.junk[patch[5]] = 0.5
	cells.refresh_all()
	if not snap.is_empty():
		cells.apply_dict(snap["cells"])
	field = SphereField.new(grid, terrain, cells, SEED)
	if not snap.is_empty():
		field.apply_dict(snap["field"])
	land = PackedInt32Array()
	for c: int in patch:
		if c != hub and c != water:
			land.append(c)
	GameState.world = {"garden": snap["garden"]} if not snap.is_empty() else {}
	GameState.orbit = {"hex_levels": snap["levels"], "hexes_paid": snap["paid"]} if not snap.is_empty() else {}
	yard = Yard.new()
	host.add_child(yard)
	yard.view = yard
	yard.field = field
	yard.planet = PlanetData.new(SEED, LEVEL)
	yard.planet.junk = cells.junk.duplicate()
	yard.planet.state = cells.state.duplicate()
	yard.garden = QuietGarden.new()
	yard.garden.world = yard
	yard.garden.sparse = true
	yard.add_child(yard.garden)
	yard.garden.setup()
	yard.garden.set_process(false)
	yard.hex_levels = HexLevels.new()
	yard.hex_levels.world = yard
	yard.hex_levels.sparse = true
	yard.hex_levels.celebrate = false
	yard.add_child(yard.hex_levels)
	yard.hex_levels.setup()
	yard.hex_levels.set_process(false)
	globe = OrbitPlanet.new()
	globe.field = field
	globe.cells = cells
	globe.planet = yard.planet
	globe.grid = grid
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, field, surface, SphereSwarm.new(surface))
	crew.set_process(false)
	crew.set_physics_process(false)
	crew.hub_cell = hub
	crew.depot_cell = hub
	crew.cell_worked.connect(func(c: int) -> void: globe.write_cell(c))
	crew.cell_cleaned.connect(func(c: int) -> void: on_hex_clean(c))
	EventBus.hex_level_changed.connect(_on_hex_level)
	yard.garden.rain_mult = WorldEvents.RAIN_GROW if raining else 1.0
	_alive = true
	if eager and snap.is_empty():
		for c: int in patch:
			field.materialize(c)
	_prev_level.clear()


func snapshot() -> Dictionary:
	var d: Dictionary = {"cells": cells.to_dict(), "field": field.to_dict(), "garden": yard.garden.persist(),
		"levels": yard.hex_levels.persist(), "paid": GameState.orbit.get("hexes_paid", {})}
	return JSON.parse_string(JSON.stringify(d))


func _drop_nodes() -> void:
	if not _alive:
		return
	_alive = false
	EventBus.hex_level_changed.disconnect(_on_hex_level)
	crew.free()
	yard.free()
	globe.free()


## A save and a load in the middle of the log: every node and ledger is rebuilt from the dictionaries.
func split() -> void:
	var snap: Dictionary = snapshot()
	var keep_i: int = op_i
	var made := PackedInt32Array()
	for c: int in patch:
		if field.materialized[c] == 1:
			made.append(c)
	_drop_nodes()
	build(host, eager, seed0, snap)
	op_i = keep_i
	if remake:
		for c: int in made:  # the streamer fills the near ring again after a load
			field.materialize(c)
	splits += 1


func dispose() -> void:
	_drop_nodes()
	if not _gs.is_empty():
		GameState.world = _gs["world"]
		GameState.orbit = _gs["orbit"]
		GameState.stats = _gs["stats"]
		GameState.currencies = _gs["currencies"]
		GameState.flags = _gs["flags"]
		AutoGrow.force = _gs["force"]
		SphereCrew.active = _active_crew
		_gs = {}


# --- Production wiring (transcriptions) --------------------------------------------------------

## SliceOrbit.on_hex_clean, the state part: cell state, the paid ledger, hex level tracking.
func on_hex_clean(c: int) -> void:
	if field.hex_water[c] == 0:
		cells.set_state(c, 1)
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	if not paid.has(str(c)):
		first_events[c] = int(first_events.get(c, 0)) + 1
	paid[str(c)] = true
	GameState.orbit["hexes_paid"] = paid
	clean_events[c] = int(clean_events.get(c, 0)) + 1
	yard.hex_levels.track(c)  # EventBus.hex_cleaned -> HexLevels._on_cleaned_sparse


## SliceOrbit._on_hex_level (without the crews' clean-level record).
func _on_hex_level(hid: int, lvl: int) -> void:
	if _alive and hid >= 0 and hid < cells.n:
		cells.set_level(hid, lvl)


# --- Ops ---------------------------------------------------------------------------------------

static func op(kind: String, c: int = -1, x: float = 0.0) -> Dictionary:
	return {"op": kind, "c": c, "x": x}


func _first_alive(c: int) -> int:
	for pid: int in field.pieces_in(c):
		if field.piece_alive[pid] == 1:
			return pid
	return -1


func apply(o: Dictionary) -> void:
	var kind: String = o["op"]
	var c: int = int(o["c"])
	var x: float = float(o["x"])
	var before: Dictionary = canon_cells(true) if check_each else {}
	_kn = int(kind_n.get(kind, 0))
	kind_n[kind] = _kn + 1
	seed(hash([seed0, kind, _kn, 77]))
	match kind:
		"lumi_take", "lumi_bite":
			if c != hub and field.hex_clean[c] == 0:
				if field.materialized[c] == 0:
					field.materialize(c)  # Lumi stands there: the near ring made it
				var pid: int = _first_alive(c)
				if pid >= 0:
					var flipped: bool = false
					if kind == "lumi_bite":
						field.bite(pid, x if x > 0.0 else SphereField.FLAT_BITE_VOL)
						if field.is_whole_take(pid, 0.0):
							flipped = field.remove_piece(pid)
						else:
							flipped = field.check_clean(c)
					else:
						flipped = field.remove_piece(pid)
					globe.write_cell(c)
					if flipped:
						on_hex_clean(c)
		"crew_far":
			if cells.is_dirty(c) or crew.water_dirty(c):
				var upc: float = crew.units_per(c)
				var have: float = crew.junk_left(c) * upc
				var take: float = minf(have, x)
				var swept: float = crew.work_cell(c, (have - take) / upc)
				if swept >= 0.0:
					take = maxf(0.0, have - swept * upc)
				units_baled += take
		"crew_piece":
			if field.materialized[c] == 1 and field.hex_clean[c] == 0:
				var pid2: int = _first_alive(c)
				if pid2 < 0:
					crew.work_cell(c, 0.0)
				else:
					var per_unit: float = crew.units_per(c) / maxf(field.hex_total[c], 0.001)
					units_baled += field.piece_vol[pid2] * per_unit
					var was_dirty: bool = cells.is_dirty(c) or crew.water_dirty(c)
					if field.remove_piece(pid2) and (field.hex_hub[c] == 1 or field.hex_water[c] == 1):
						field.cleaned_count -= 1
					var left: float = 1.0 - field.removed_fraction(c) if field.hex_clean[c] == 0 else 0.0
					SphereWork.write_cell(cells, field, c, left)
					crew.cell_worked.emit(c)
					if was_dirty and not (cells.is_dirty(c) or crew.water_dirty(c)):
						crew.cell_cleaned.emit(c)
		"catch_up":
			var took: Dictionary = SphereWork.take_units(cells, field, land, x)
			units_baled += float(took["units"])
			var cleaned := PackedInt32Array()
			for t: int in took["touched"]:
				if not cells.is_dirty(t):
					cleaned.append(t)
			yard.hex_levels.track_away(cleaned)
		"mat":
			field.materialize(c)
		"mat_begin":  # the near ring lays a cell across frames ([v5load]): begun, not finished
			if field.materialized[c] == 0:
				field.materialize_step(c, 1)
		"grow":
			grow(x)
		"rain":
			raining = x > 0.0
			yard.garden.rain_mult = WorldEvents.RAIN_GROW if raining else 1.0
		"split":
			split()
		_:
			assert(false, "unknown op " + kind)
	if check_each:
		_log(o, before)
		_check()
	op_i += 1


## Clean ground greens: one sow roll per tracked cell in cell order (the production roll, seeded
## per grow count and cell so a rebuilt world draws the same numbers), then the garden's growth tick and
## the level sampler. Garden._auto_step's own pass is held off (it rolls in dictionary order).
func grow(dt: float) -> void:
	var g: Garden = yard.garden
	var ids: Array = yard.hex_levels.levels.keys()
	ids.sort()
	for hid: int in ids:
		seed(hash([seed0, "sow", _kn, hid]))
		AutoGrow.sow_step(g, [hid], dt, func() -> float: return 0.0)
	seed(hash([seed0, "grow", _kn, 78]))
	g._auto_t = -1.0e12
	g._sow_cells = []
	g._tick = 0.0
	g._process(dt)
	g._auto_t = 0.0
	yard.hex_levels._tick = 0.0
	yard.hex_levels.step(dt)


func run(ops: Array) -> void:
	for o: Dictionary in ops:
		apply(o)


# --- Canonical state, log, hashes --------------------------------------------------------------

func _garden_of(c: int) -> Vector2i:
	var g: Garden = yard.garden
	var planted: int = 0
	var stages: int = 0
	for s: int in g.hex_slots.get(c, PackedInt32Array()):
		if g.slot_species[s] >= 0:
			planted += 1
			stages += g.slot_stage[s]
	return Vector2i(planted, stages)


## cell -> "j s l c t p g" (+ " m a" with pieces): junk left, cell state, cell level, ledger clean,
## tracked hex level (-1 untracked), plants, summed plant stages, materialized, live pieces.
func canon_cells(with_pieces: bool = false) -> Dictionary:
	var out: Dictionary = {}
	for c: int in patch:
		var gd: Vector2i = _garden_of(c)
		var s: String = "j%.3f s%d l%d c%d t%d p%d g%d" % [cells.junk[c], cells.state[c], cells.level[c], field.hex_clean[c],
			int(yard.hex_levels.levels.get(c, -1)), gd.x, gd.y]
		if with_pieces:
			var alive: int = 0
			for pid: int in field.pieces_in(c):
				alive += field.piece_alive[pid]
			s += " m%d a%d" % [field.materialized[c], alive]
		out[c] = s
	return out


## Every planted slot of the patch: "k<cell>/<slot in cell>:species,stage,progress" and the cell's growth inputs.
func garden_detail() -> String:
	var g: Garden = yard.garden
	var out := PackedStringArray()
	for c: int in patch:
		var ids: PackedInt32Array = g.hex_slots.get(c, PackedInt32Array())
		var parts := PackedStringArray()
		for i: int in ids.size():
			var s: int = ids[i]
			if g.slot_species[s] >= 0:
				parts.append("%d:%d,%d,%.4f" % [i, g.slot_species[s], g.slot_stage[s], g.slot_progress[s]])
		if not parts.is_empty():
			out.append("k%d[rate %.3f life %.3f bonus %.3f slots %d first-slot-id %d | %s]" % [patch.find(c), float(g.auto_rate.get(c, -1.0)), float(g.hex_life.get(c, -1.0)),
				float(g.hex_grow_bonus.get(c, 0.0)), ids.size(), ids[0], " ".join(parts)])
	return "grow_pct %.4f %s" % [yard.hex_levels.bonus("grow_pct"), " ".join(out)]


func _log(o: Dictionary, before: Dictionary) -> void:
	var after: Dictionary = canon_cells(true)
	var parts := PackedStringArray()
	for c: int in patch:
		if before[c] != after[c]:
			parts.append("%d[%s>%s]" % [patch.find(c), before[c], after[c]])
	lines.append("%03d %s k%d x%.2f | %s | n%d/%d" % [op_i, o["op"], patch.find(int(o["c"])), float(o["x"]),
		" ".join(parts) if not parts.is_empty() else "-", field.cleaned_count, field.junk_hex_count])


static func sha(s: String) -> String:
	return s.sha256_text().substr(0, 16)


func log_hash() -> String:
	return sha("\n".join(lines))


## Component hashes of the final state. `pieces` is expected to differ between a split and an
## unsplit run (pieces are remade from the junk fraction); the others are the comparison.
func components() -> Dictionary:
	var clean := PackedStringArray()
	var state := PackedStringArray()
	var level := PackedStringArray()
	var junk := PackedStringArray()
	var garden := PackedStringArray()
	var pieces := PackedStringArray()
	for c: int in patch:
		clean.append(str(field.hex_clean[c]))
		state.append(str(cells.state[c]))
		level.append("%d/%d" % [cells.level[c], int(yard.hex_levels.levels.get(c, -1))])
		junk.append("%.3f" % cells.junk[c])
		var gd: Vector2i = _garden_of(c)
		garden.append("%d/%d" % [gd.x, gd.y])
		var alive: int = 0
		for pid: int in field.pieces_in(c):
			alive += field.piece_alive[pid]
		pieces.append("%d/%d" % [field.materialized[c], alive])
	var paid: Array = (GameState.orbit.get("hexes_paid", {}) as Dictionary).keys()
	paid.sort()
	return {
		"clean": sha(",".join(clean) + "|%d/%d|%s" % [field.cleaned_count, field.junk_hex_count, str(cells.world_counts)]),
		"state": sha(",".join(state)),
		"level": sha(",".join(level)),
		"junk": sha(",".join(junk)),
		"garden": sha(",".join(garden)),
		"paid": sha(str(paid)),
		"pieces": sha(",".join(pieces)),
	}


func final_text() -> String:
	var out := PackedStringArray()
	var cc: Dictionary = canon_cells()
	for c: int in patch:
		out.append("%d:%s" % [patch.find(c), cc[c]])
	out.append("n%d/%d w%s" % [field.cleaned_count, field.junk_hex_count, str(cells.world_counts)])
	return "\n".join(out)


func junk_units_left() -> float:
	var u: float = 0.0
	for c: int in land:
		if cells.is_dirty(c):
			u += cells.junk[c] * SphereWork.UNITS_PER_CELL
	return u


# --- Invariants (oracles) ----------------------------------------------------------------------

func _bad(id: String, detail: String) -> void:
	violations.append("%03d|%s|%s" % [op_i, id, detail])


func _check() -> void:
	for v: String in check():
		if v.begins_with("N"):
			notes.append("%03d|%s" % [op_i, v])
		else:
			violations.append("%03d|%s" % [op_i, v])


## Returns "ID|detail" per broken rule in the present state.
func check() -> PackedStringArray:
	var out := PackedStringArray()
	# I1 the game's reload rule (SphereField._init over SphereCells, as "--robots" prints PASS/FAIL).
	var re := SphereField.new(grid, terrain, cells, SEED)
	if re.cleaned_count != field.cleaned_count:
		out.append("I1|cleaned_count live %d reload %d" % [field.cleaned_count, re.cleaned_count])
	if re.junk_hex_count != field.junk_hex_count:
		out.append("I1|junk_hex_count live %d reload %d" % [field.junk_hex_count, re.junk_hex_count])
	var counted: int = 0
	for c: int in grid.cell_count():
		if field.hex_clean[c] == 1 and field.hex_hub[c] == 0 and field.hex_water[c] == 0:
			counted += 1
	# I3 the live counter is the number of clean, counted land cells.
	if counted != field.cleaned_count:
		out.append("I3|cleaned_count %d, clean land cells %d" % [field.cleaned_count, counted])
	# I2 the survey counts are what a bulk pass counts.
	var total: int = 0
	var clean: int = 0
	for c: int in cells.n:
		if cells.state[c] != 5 and not (cells.flags[c] & SphereCells.F_HUB):
			total += 1
			if not cells.is_dirty(c):
				clean += 1
	if cells.world_counts != Vector2i(clean, total):
		out.append("I2|world_counts %s, recount %s" % [str(cells.world_counts), str(Vector2i(clean, total))])
	for c: int in patch:
		var k: int = patch.find(c)
		if re.hex_clean[c] != field.hex_clean[c]:
			out.append("I1|cell k%d ledger clean live %d reload %d (junk %.4f state %d)" % [k, field.hex_clean[c], re.hex_clean[c], cells.junk[c], cells.state[c]])
		# I4 ledger and cells agree on dirty.
		if (field.hex_clean[c] == 0) != field.cell_dirty(c):
			out.append("I4|cell k%d ledger clean %d but cells dirty %s (junk %.4f state %d)" % [k, field.hex_clean[c], str(field.cell_dirty(c)), cells.junk[c], cells.state[c]])
		# I5 a made dirty cell shows its ledger's fraction.
		if field.materialized[c] == 1 and field.hex_clean[c] == 0 and absf(cells.junk[c] - (1.0 - field.removed_fraction(c))) > 0.0005:
			out.append("I5|cell k%d cells junk %.4f, ledger %.4f" % [k, cells.junk[c], 1.0 - field.removed_fraction(c)])
		# I10 a clean cell holds no live piece (O040 defect 1: a cell cleaned while it is being laid).
		if field.materialized[c] == 1 and field.hex_clean[c] == 1:
			var live: int = 0
			for pid: int in field.pieces_in(c):
				live += field.piece_alive[pid]
			if live > 0:
				out.append("I10|cell k%d clean with %d live pieces" % [k, live])
		# I6 levels never drop, and only clean land has one.
		var lv: int = int(yard.hex_levels.levels.get(c, 0))
		if lv < int(_prev_level.get(c, 0)):
			out.append("I6|cell k%d level fell %d -> %d" % [k, int(_prev_level[c]), lv])
		_prev_level[c] = lv
		if (lv > 0 or cells.level[c] > 0) and field.cell_dirty(c):
			out.append("I6|cell k%d level %d/%d on dirty ground" % [k, lv, cells.level[c]])
		# I7 clean land is never in the JUNK state, dirty land always is.
		if cells.state[c] != 5 and field.hex_hub[c] == 0:
			if cells.state[c] == 0 and cells.junk[c] <= SphereCells.CLEAN_LEFT:
				out.append("I7|cell k%d state JUNK with junk %.4f" % [k, cells.junk[c]])
		# N8 (note, not a rule) the survey PlanetData follows only OrbitPlanet.write_cell and the garden.
		if cells.state[c] != 5 and field.hex_hub[c] == 0 and (yard.planet.state[c] == 0) != cells.is_dirty(c):
			out.append("N8|cell k%d survey state %d junk %.3f, cells dirty %s" % [k, yard.planet.state[c], yard.planet.junk[c], str(cells.is_dirty(c))])
		# I9 one first-clean payment per cell.
		if int(first_events.get(c, 0)) > 1:
			out.append("I9|cell k%d paid first-clean %d times" % [k, int(first_events[c])])
	return out


# --- Scenario generation -----------------------------------------------------------------------

## A seeded log with Lumi and the crew on the same few cells, lakes, a made and an unmade cell,
## rain and growth mixed in. Cells are named by patch index so a log is readable.
func gen(n: int, p_seed: int, with_grow: bool = true) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var hot: Array[int] = [1, 2, 5, 7, 18]  # patch indexes under contention (18 = the lake)
	var out: Array = []
	for i: int in n:
		var r: float = rng.randf()
		var k: int = hot[rng.randi() % hot.size()] if rng.randf() < 0.75 else 1 + rng.randi() % (patch.size() - 1)
		var c: int = patch[k]
		if r < 0.22:
			out.append(op("lumi_take", c if c != water else patch[1]))
		elif r < 0.32:
			out.append(op("lumi_bite", c if c != water else patch[2]))
		elif r < 0.54:
			out.append(op("crew_far", c, [2.0, 9.0, 31.0, 63.0][rng.randi() % 4]))
		elif r < 0.68:
			out.append(op("crew_piece", c))
		elif r < 0.76:
			out.append(op("catch_up", -1, [5.0, 40.0, 130.0][rng.randi() % 3]))
		elif r < 0.81:
			out.append(op("mat", c))
		elif r < 0.84:
			out.append(op("mat_begin", c))
		elif r < 0.94 and with_grow:
			out.append(op("grow", -1, [2.0, 20.0, 60.0][rng.randi() % 3]))
		elif with_grow:
			out.append(op("rain", -1, float(rng.randi() % 2)))
		else:
			out.append(op("crew_far", c, 9.0))
	return out


static func op_text(o: Dictionary, p: PackedInt32Array) -> String:
	return "%s(k%d,%.1f)" % [o["op"], p.find(int(o["c"])), float(o["x"])]
