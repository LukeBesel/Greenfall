class_name Garden
extends Node3D
## Planting, watering and growth on clean hexes. Each clean hex has plant slots on a jittered
## grid. Plants grow one stage per grow_s while watered; thirsty plants droop and pause (never
## die). Blooms drop seeds. Hex life = mean stage / 4 drives the ground turning green and the
## planet cell state (Planted -> Growing -> Restored).

## [v4grow] A seed went in / a plant got water (was_dry: it had none). plants/garden_marks.gd.
signal planted(slot: int)
signal watered(slot: int, was_dry: bool)

var world: Node
var cfg: Dictionary
var species: Array = []
var _sp_weight_sum: float = 0.0

# Slots (flat arrays, all hexes)
var slot_pos := PackedVector3Array()
var slot_hex := PackedInt32Array()
var slot_species := PackedInt32Array()  # -1 = empty
var slot_stage := PackedByteArray()
var slot_progress := PackedFloat32Array()
var slot_water := PackedFloat32Array()   # seconds of water left
var slot_yaw := PackedFloat32Array()
var hex_slots: Dictionary = {}  # hex id -> PackedInt32Array of slot ids
var hex_life: Dictionary = {}   # hex id -> float 0..1

var _mms: Dictionary = {}  # "chunk|species" -> MultiMeshInstance3D
## [deck] Plants batch per CHUNK-metre ground square and species (was per hex: ~2 plants per
## draw). chunk key -> slot count (instance capacity of each species' MultiMesh there).
const CHUNK: float = 72.0
var _chunk_cap: Dictionary = {}
## [biomes] Frontier hooks (planet/frontier_district.gd): hexes whose slots are made after the
## others, in this order (Sunken City streets revealed by draining: keeps slot ids stable across
## saves), and a per-hex growth bonus (Frozen Port greenhouses).
var late_hexes: Array = []
var hex_grow_bonus: Dictionary = {}
var _slot_inst: Dictionary = {}  # slot -> [key, index]
var _tick: float = 0.0
const VARIANT_TRIS: int = 3000  # [green]
const MAX_VARIANTS: int = 3  # [green] caps the batch count (chunk x species x variant)
var meadow: Meadow  # [green] living ground cover driven by hex life (plants/meadow.gd)
## [orbB] Sparse (the globe): a cell's slots are made when Lumi plants or waters near it (a 164k-cell
## globe can't hold every slot), laid out in the cell's own frame on the globe ground and seeded by
## the cell, so a cell always gets the same slots; saved per cell, not by slot index.
var sparse: bool = false
var _saved_cells: Dictionary = {}  # cell -> [species bytes, stage bytes, water floats] not made yet
## One prior snapshot per planted cell, local to this garden. Keep the raw columns for
## exact comparisons, including partial growth, even if a writer is still using the last save.
var _encoded_cells: Dictionary = {}  # cell -> [species, stage, water, progress, strings]
## [v13goals] Automatic greening (plants/auto_grow.gd): hex id -> its greening speed (neighbourhood).
var auto_rate: Dictionary = {}
var ringed: Dictionary = {}  # all neighbours clean, until a local change
## [v13goals] A rain shower (systems/events.gd) speeds the greening up while it lasts.
var rain_mult: float = 1.0
var _auto_t: float = 0.0
## A mature globe can have thousands of clean cells. Give each one its
## normal roll, in order, over the interval before the next planting tick.
const SPREAD_FROM := 256
var _sow_cells: Array = []
var _sow_at := 0
var _sow_dt := 0.0
## Positions in the original planting order. A resting cell keeps its turn
## in the clock, random sequence and any in-flight save, without a visit.
var _order: Array = []
var _indexed_levels: Dictionary = {}
var _indexed_count := 0
var _turn_of: Dictionary = {}
var _awake := PackedInt32Array()
var _full: Dictionary = {}  # true rests, false needs one new neighbourhood rate
var _clean := PackedByteArray()
var _hubs := PackedByteArray()
var _water := PackedByteArray()
var _plants := PackedInt32Array()
## Water a self-sown plant holds: it never gets thirsty.
const AUTO_WATER: float = 1.0e6


func setup(sliced: bool = false) -> void:
	cfg = Economy.read_json("res://data/plants.json")
	species = cfg.get("species", [])
	for s: Dictionary in species:
		_sp_weight_sum += float(s.get("weight", 1.0))
	var field: HexField = world.field
	if sparse:  # [orbB] slots come per cell, on demand (ensure_hex)
		await _load_sparse(sliced)
		return
	for id: int in field.hex_count():
		if field.hex_hub[id] == 0 and not field.is_water(id) and not (id in late_hexes):
			_make_slots(id)
	for id: Variant in late_hexes:  # [biomes]
		if not hex_slots.has(int(id)):
			_make_slots(int(id))
	for i: int in slot_pos.size():
		var ck: Vector2i = _chunk_of(i)
		_chunk_cap[ck] = int(_chunk_cap.get(ck, 0)) + 1
	_load()
	if world.get("view") is FieldView and not DevHooks.has("no-meadow"):  # [green]
		meadow = Meadow.new()
		meadow.setup(world)
		add_child(meadow)


## [biomes] Slots for a hex that became land mid-game (a drained Sunken City street).
func add_hex(hid: int) -> void:
	if hex_slots.has(hid):
		return
	late_hexes.append(hid)
	var first: int = slot_pos.size()
	_make_slots(hid)
	_watch_slots()
	for i: int in range(first, slot_pos.size()):  # [deck] grow the chunk capacity for the new slots
		var ck: Vector2i = _chunk_of(i)
		_chunk_cap[ck] = int(_chunk_cap.get(ck, 0)) + 1


## [biomes] Can this empty slot take a seed here? (not under water; frontier rules: cold, greenhouses)
func plantable(s: int) -> bool:
	if bed_slots.has(s):  # [v8seed] a raised bed's own soil
		return true
	if world == null or world.field.is_water(slot_hex[s]):
		return false
	if sparse and on_paving(s):  # [v4grow] streets, sidewalks and kerbs, the pad, buildings
		return false
	return true


## [orbB] Sparse mode: make a land cell's slots (once) and restore what a save had planted there.
func ensure_hex(hid: int) -> void:
	if not sparse or hid < 0 or hex_slots.has(hid):
		return
	var field: HexField = world.field
	if field.hex_hub[hid] != 0 or field.is_water(hid):
		return
	var first: int = slot_pos.size()
	_make_slots(hid)
	for i: int in range(first, slot_pos.size()):
		var ck: Vector2i = _chunk_of(i)
		_chunk_cap[ck] = int(_chunk_cap.get(ck, 0)) + 1
	var d: Variant = _saved_cells.get(hid)
	if d is Array and (d as Array).size() >= 3:
		var sp: PackedByteArray = d[0]
		var st: PackedByteArray = d[1]
		var wa: PackedFloat32Array = d[2]
		var pr: PackedFloat32Array = d[3] if (d as Array).size() > 3 else PackedFloat32Array()  # item 110
		var ids: PackedInt32Array = hex_slots[hid]
		for k: int in mini(ids.size(), sp.size()):
			var sl: int = ids[k]
			slot_species[sl] = int(sp[k]) - 1
			slot_stage[sl] = st[k]
			slot_water[sl] = wa[k] if k < wa.size() else 0.0
			slot_progress[sl] = pr[k] if k < pr.size() else 0.0
			if slot_species[sl] >= 0:
				_update_inst(sl)
		_saved_cells.erase(hid)
		_recount(hid)
	_watch_slots()


func _make_slots(hid: int) -> void:
	var field: HexField = world.field
	if field is SphereField:  # [orbB] the cell's own frame on the globe ground
		_make_slots_sphere(field as SphereField, hid)
		return
	var spacing: float = float(cfg.get("slot_spacing", 2.3))
	var c: Vector3 = field.hex_center(hid)
	var rng := RandomNumberGenerator.new()
	rng.seed = field.seed_value * 31 + hid
	var ids := PackedInt32Array()
	var r: int = int(ceil(field.hex_size / spacing)) + 1
	for gx: int in range(-r, r + 1):
		for gz: int in range(-r, r + 1):
			var p := c + Vector3(gx * spacing + rng.randf_range(-0.5, 0.5), 0, gz * spacing + rng.randf_range(-0.5, 0.5))
			if field.hex_at(p) != hid:
				continue
			if field.layout and field.layout.surface_at(p.x, p.z) in [CityLayout.Surface.BUILDING, CityLayout.Surface.ROAD]:
				continue  # roads stay roads; planting goes in lots, verges and sidewalks' edges
			p.y = field.layout.height_at(p.x, p.z) if field.layout else 0.0
			ids.append(slot_pos.size())
			slot_pos.append(p)
			slot_hex.append(hid)
			slot_species.append(-1)
			slot_stage.append(0)
			slot_progress.append(0.0)
			slot_water.append(0.0)
			slot_yaw.append(rng.randf() * TAU)
	hex_slots[hid] = ids


func _make_slots_sphere(f: SphereField, hid: int) -> void:
	var spacing: float = float(cfg.get("slot_spacing", 2.3))
	var ctr: Vector3 = f.grid.centers[hid]
	var adjacent := PackedVector3Array()
	for n: int in f.grid.neighbors(hid):
		adjacent.append(f.grid.centers[n])
	var fr: Basis = SphereGrid.frame(ctr)
	var rng := RandomNumberGenerator.new()
	rng.seed = f.seed_value * 31 + hid
	var ids := PackedInt32Array()
	var r: int = int(ceil(f.hex_size / spacing)) + 1
	for gx: int in range(-r, r + 1):
		for gz: int in range(-r, r + 1):
			var lx: float = gx * spacing + rng.randf_range(-0.5, 0.5)
			var lz: float = gz * spacing + rng.randf_range(-0.5, 0.5)
			var d: Vector3 = (ctr + (fr.x * lx + fr.z * lz) / f.grid.radius_m).normalized()
			if _outside_cell(ctr, d.normalized(), adjacent) or f.grid.cell_at(d) != hid:
				continue
			ids.append(slot_pos.size())
			slot_pos.append(f.terrain.ground(d))
			slot_hex.append(hid)
			slot_species.append(-1)
			slot_stage.append(0)
			slot_progress.append(0.0)
			slot_water.append(0.0)
			slot_yaw.append(rng.randf() * TAU)
	hex_slots[hid] = ids


# Most candidates fall outside this hex. SphereGrid.walk cannot stop here
# if a neighbour is strictly closer. Use the same normalization as cell_at
# and leave all ties to it, since slot order and yaw are part of the save.
static func _outside_cell(ctr: Vector3, d: Vector3, adjacent: PackedVector3Array) -> bool:
	var dot: float = ctr.dot(d)
	for n: Vector3 in adjacent:
		if n.dot(d) > dot:
			return true
	return false


func unlocked() -> bool:
	if AutoGrow.on():  # [v13goals] nobody plants by hand: no seed tool, no watering can
		return false
	return GameState.flags.get("seeds_unlocked", false)


## [v13goals] One plant comes up by itself on a free soil slot of a clean hex (no seed spent), while
## fewer than max_fill of its soil slots are grown. False when the hex is full or has no soil.
func sow_auto(hid: int, max_fill: float) -> bool:
	ensure_hex(hid)
	var ids: PackedInt32Array = hex_slots.get(hid, PackedInt32Array())
	if ids.is_empty():
		return false
	var free: Array[int] = []
	var soil: int = 0
	var grown: int = 0
	for sl: int in ids:
		if slot_species[sl] >= 0:
			grown += 1
			soil += 1
		elif plantable(sl):
			soil += 1
			free.append(sl)
	if free.is_empty() or grown >= ceili(max_fill * soil):
		if sparse and soil == 0 and world.field is SphereField:
			if soil_count(hid) == 0 and _soil_counts.has(hid):
				_rest(hid, true)  # confirmed paving
			else:
				_open_soil.erase(hid)  # retry a temporary refusal
		return false
	var slot: int = free[randi() % free.size()]
	_seed_slot(slot)
	slot_stage[slot] = 0
	slot_progress[slot] = 0.0
	slot_water[slot] = AUTO_WATER
	_update_inst(slot)
	GameState.inc_stat("plants_sprouted")
	_recount(hid)
	return true


## A planter robot's step: sprouts on the hex's soil until `fill` of it (0..1) is grown. They start
## a stage ahead of seeds the wind brought. Returns the number planted.
func tend_sow(hid: int, fill: float) -> int:
	ensure_hex(hid)
	var free: Array[int] = []
	var grown: int = 0
	for sl: int in hex_slots.get(hid, PackedInt32Array()):
		if slot_species[sl] >= 0:
			grown += 1
			if slot_stage[sl] == 0:
				slot_stage[sl] = 1
				_update_inst(sl)
		elif plantable(sl):
			free.append(sl)
	var n: int = clampi(ceili(fill * float(free.size() + grown)) - grown, 0, free.size())
	for i: int in n:
		var at: int = randi() % free.size()
		var slot: int = free[at]
		free.remove_at(at)
		_seed_slot(slot)
		slot_stage[slot] = 1
		slot_progress[slot] = 0.0
		slot_water[slot] = AUTO_WATER
		_update_inst(slot)
	if n > 0:
		GameState.inc_stat("plants_sprouted", n)
	_recount(hid)
	return n


## A waterer robot's step: every `parts`-th plant of the hex, from `part` on, grows `stages`.
func tend_water(hid: int, part: int, parts: int, stages: int = 1) -> void:
	ensure_hex(hid)
	var i: int = 0
	for sl: int in hex_slots.get(hid, PackedInt32Array()):
		if slot_species[sl] < 0:
			continue
		if i % parts == part and slot_stage[sl] < 4:
			slot_stage[sl] = mini(4, slot_stage[sl] + stages)
			slot_progress[sl] = 0.0
			if slot_stage[sl] == 4:
				GameState.inc_stat("plants_bloomed")
			_update_inst(sl)
		i += 1
	_recount(hid)


## [v13goals] Slots of a hex that can carry a plant (grown or free soil, not paving).
func soil_count(hid: int) -> int:
	# Sowing on confirmed soil replaces one free space with one plant.
	# A temporary estimate before the town loads must stay provisional.
	var stable: bool = sparse and hex_slots.has(hid) and world and not world.field.is_water(hid)
	if stable and _soil_counts.has(hid):
		return int(_soil_counts[hid])
	var prior: Variant = _soil_towns
	var open: bool = false  # no town stands anywhere: all of it is soil until one does
	if stable:
		if _soil_towns == null:
			_soil_towns = _towns()
		open = (_soil_towns as Array).is_empty()
		if not open:
			_open_soil.clear()
		elif _open_soil.has(hid):
			_soil_towns = prior
			return int(_open_soil[hid])
	var n: int = 0
	for sl: int in hex_slots.get(hid, PackedInt32Array()):
		if slot_species[sl] >= 0:
			n += 1
			continue
		if sparse and _soil_towns == null and not _paving.has(sl):
			_soil_towns = _towns()
		if plantable(sl):
			n += 1
		if stable and not _paving.has(sl):
			stable = false
	_soil_towns = prior
	if stable:
		_soil_counts[hid] = n
	elif open:
		_open_soil[hid] = n
	return n


## A sparse level tracker appends each newly cleaned cell once. A saved
## remainder or a replacement tracker can have a different order.
func _index_turns(ids: Array, levels: Dictionary) -> void:
	# A saved remainder can outlive its tracker. In that case even a cell
	# that was asleep needs a membership check before we spend its roll.
	var rebuilt := not is_same(levels, _indexed_levels) or levels.size() < _indexed_count
	_indexed_levels = levels
	_indexed_count = levels.size()
	if not rebuilt and (is_same(ids, _order) or ids == _order):
		_order = ids
		return
	var first := _order.size()
	if rebuilt or first > ids.size() or ids.slice(0, first) != _order:
		first = 0
		_turn_of.clear()
		_awake.clear()
	_order = ids
	for i: int in range(first, ids.size()):
		var h := int(ids[i])
		# A saved ID that is no longer tracked must not even spend a roll.
		if _full.get(h, false) and not levels.has(h):
			_full[h] = false
		_turn_of[h] = i
		if not _full.get(h, false):
			_awake.append(i)


## Each new cell or bed appends a contiguous run. Once a cell can rest,
## keep those additions and our own writes out of the pick search.
func _watch_slots() -> void:
	if not _plants.is_empty():
		for s: int in range(_plants.size(), slot_species.size()):
			_plants.append(slot_species[s])


func _seed_slot(slot: int) -> void:
	slot_species[slot] = _pick_species(slot)
	if not _plants.is_empty():
		_plants[slot] = slot_species[slot]


func _rest(h: int, on: bool) -> void:
	if bool(_full.get(h, false)) == on:
		return
	if on:
		if not auto_rate.has(h):  # already full on load, before the first planting pass
			auto_rate[h] = AutoGrow.rate(world.field, h)
		if _clean.is_empty():
			var field := world.field as SphereField
			_clean = field.hex_clean.duplicate()
			_hubs = field.hex_hub.duplicate()
			_water = field.hex_water.duplicate()
		# Record even cells settled by the crew or loaded between two passes.
		if _plants.is_empty():
			_plants = slot_species.duplicate()
		elif _plants.size() < slot_species.size():
			_watch_slots()
		for s: int in hex_slots[h]:
			if _plants[s] != slot_species[s]:
				_plants[s] = slot_species[s]
	_full[h] = on
	if not _turn_of.has(h):
		return
	var turn := int(_turn_of[h])
	var at := _awake.bsearch(turn)
	if on:
		_awake.remove_at(at)
	else:
		_awake.insert(at, turn)


func _wake_rate(h: int) -> void:
	ringed.erase(h)
	_rest(h, false)


## Crew work away from the player, changes to a site footprint and
## restoring land can write the field without a hex_cleaned signal.
## The ordinary check is a native comparison of packed columns. Only
## unpack changed blocks, then wake just the affected neighbourhood.
func _changed_ground(field: SphereField, old: PackedByteArray, now: PackedByteArray) -> void:
	if old.size() != now.size():
		return
	for first: int in range(0, now.size(), 16384):
		var stop := mini(first + 16384, now.size())
		if old.slice(first, stop) == now.slice(first, stop):
			continue
		for a: int in range(first, stop, 512):
			var b := mini(a + 512, stop)
			if old.slice(a, b) == now.slice(a, b):
				continue
			for h: int in range(a, b):
				if old[h] != now[h]:
					_wake_rate(h)
					for n: int in field.grid.neighbors(h):
						_wake_rate(n)


func _changes(field: SphereField) -> void:
	if _clean != field.hex_clean:
		_changed_ground(field, _clean, field.hex_clean)
		_clean = field.hex_clean.duplicate()
	if _hubs != field.hex_hub:
		_changed_ground(field, _hubs, field.hex_hub)
		_hubs = field.hex_hub.duplicate()
	if _water != field.hex_water:
		_changed_ground(field, _water, field.hex_water)
		_water = field.hex_water.duplicate()
	# No cell to wake before the first one rests. An ordinary planting or
	# a new run of slots already matches the mirror in the native check.
	if not _full.is_empty() and _plants != slot_species:
		_find_picks()


## A direct column edit can leave an empty slot without calling _recount.
## Narrow the search to changed pages, then changed blocks within each.
func _find_picks() -> void:
	var count := mini(_plants.size(), slot_species.size())
	for first: int in range(0, count, 16384):
		var stop := mini(first + 16384, count)
		if _plants.slice(first, stop) == slot_species.slice(first, stop):
			continue
		for a: int in range(first, stop, 512):
			var b := mini(a + 512, stop)
			if _plants.slice(a, b) == slot_species.slice(a, b):
				continue
			for s: int in range(a, b):
				if _plants[s] == slot_species[s]:
					continue
				_plants[s] = slot_species[s]
				var h := slot_hex[s]
				if slot_species[s] < 0 and _full.has(h) and not bed_slots.has(s):
					_soil_counts.erase(h)
					_open_soil.erase(h)
					_recount(h)
	if _plants.size() != slot_species.size():
		_plants = slot_species.duplicate()


## Keep the original positions across slow frames and a mid-pass save.
## Read the live indices before sowing, which can change the set.
func _sow_range(ids: Array, lo: int, hi: int, dt: float, hl: HexLevels) -> void:
	if hi <= lo:
		return
	var field := world.field as SphereField
	if not sparse or field == null:
		_sow_batch(ids.slice(lo, hi), dt)
		return
	_index_turns(ids, hl.levels)
	_changes(field)
	var cursor := lo
	var begin := _awake.bsearch(lo)
	var end := _awake.bsearch(hi)
	if begin < end:
		var batch: Array = []
		var gaps := PackedInt32Array()
		for i: int in range(begin, end):
			var turn := _awake[i]
			var h := int(ids[turn])
			if hl.levels.has(h):
				gaps.append(turn - cursor)
				batch.append(h)
				cursor = turn + 1
			else:
				cursor += 1  # an untracked ID from a save never had a roll
		if not batch.is_empty():
			_sow_batch(batch, dt, gaps)
	for _unused: int in hi - cursor:
		randf()


func _auto_step(delta: float) -> void:
	if delta <= 0.0:
		return
	var hl: HexLevels = world.get("hex_levels") as HexLevels if world else null
	if hl == null:
		return
	var tick: float = float(AutoGrow.cfg().get("tick_s", 2.0))
	if not _sow_cells.is_empty():
		# Share what's left over the remaining game time. A slow frame or
		# skipped movie can finish the pass, never drop its last cells.
		var left := _sow_cells.size() - _sow_at
		var n := left if _auto_t + delta >= tick else floori(left * delta / (tick - _auto_t))
		if n > 0:
			_sow_range(_sow_cells, _sow_at, _sow_at + n, _sow_dt, hl)
			_sow_at += n
	_auto_t += delta
	if _auto_t < tick:
		return
	var dt: float = _auto_t
	_auto_t = 0.0
	_sow_cells = []
	_sow_at = 0
	var ids := hl.levels.keys()
	if sparse and hl.levels.size() >= SPREAD_FROM and delta < tick:
		_sow_cells = ids
		_sow_dt = dt
	else:
		_sow_range(ids, 0, ids.size(), dt, hl)


func _sow_batch(ids: Array, dt: float, gaps: PackedInt32Array = PackedInt32Array()) -> void:
	# No frame elapses during this pass. All candidates see the same
	# loaded towns, including any recounts triggered by new sprouts.
	if sparse:
		_soil_towns = _towns()
	AutoGrow.sow_step(self, ids, dt, Callable(), gaps)
	_soil_towns = null


## [v13goals] Within this many metres of Lumi a plant's sprout and bloom show their little moment.
const NEAR_M: float = 40.0
func _near_lumi(p: Vector3) -> bool:
	var pt: Variant = world.get("patch") if world else null
	return pt is Node3D and (pt as Node3D).is_inside_tree() and (pt as Node3D).global_position.distance_to(p) < NEAR_M


## Nearest empty slot in front of a position on a clean hex.
func free_slot_near(pos: Vector3, fwd: Vector3, reach: float = 2.2) -> int:
	return _slot_near(pos, fwd, reach, true)


func planted_near(pos: Vector3, fwd: Vector3, reach: float = 2.8) -> Array[int]:
	var out: Array[int] = []
	for s: int in bed_slots:  # [v8seed]
		if slot_species[s] >= 0 and slot_pos[s].distance_to(pos + fwd * 1.2) <= reach:
			out.append(s)
	for h: int in _hexes_near(pos, fwd, reach):
		ensure_hex(h)  # [orbB]
		if not hex_slots.has(h):
			continue
		for s: int in hex_slots[h]:
			if slot_species[s] >= 0 and slot_pos[s].distance_to(pos + fwd * 1.2) <= reach:
				out.append(s)
	return out


## [v5play] Every hex the reach circle (round the point 1.2 m ahead) touches, each once. It was
## only Lumi's hex and the one 1 m ahead: a plant just over a hex border (or over the pad's edge)
## got no water and a free spot there took no seed, though the ring showed it in reach.
func _hexes_near(pos: Vector3, fwd: Vector3, reach: float) -> Array[int]:
	var f: HexField = world.field
	var out: Array[int] = []
	var c: Vector3 = pos + fwd * 1.2
	var side: Vector3 = fwd.cross(pos.normalized() if JunkCube.planet_radius > 0.0 else Vector3.UP)
	var pts: Array[Vector3] = [pos + fwd * 1.0, pos, c]
	for k: int in 8:
		var a: float = TAU * k / 8.0
		pts.append(c + (fwd * cos(a) + side * sin(a)) * reach * 0.9)
	for q: Vector3 in pts:
		var h: int = f.hex_at(q)
		if h >= 0 and not out.has(h):
			out.append(h)
	return out


func _slot_near(pos: Vector3, fwd: Vector3, reach: float, empty: bool) -> int:
	var best: int = -1
	var best_d: float = INF
	for s: int in bed_slots:  # [v8seed] the greenhouse beds: soil whatever the cell under them is
		if empty != (slot_species[s] < 0):
			continue
		var bd: float = slot_pos[s].distance_to(pos + fwd * 1.0)
		if bd < reach and bd < best_d:
			best_d = bd
			best = s
	for h: int in _hexes_near(pos, fwd, reach):
		if world.field.is_clean(h):
			ensure_hex(h)  # [orbB]
		if not hex_slots.has(h) or not world.field.is_clean(h):
			continue
		for s: int in hex_slots[h]:
			if empty != (slot_species[s] < 0):
				continue
			if empty and not plantable(s):  # [biomes]
				continue
			var d: float = slot_pos[s].distance_to(pos + fwd * 1.0)
			if d < reach and d < best_d:
				best_d = d
				best = s
	return best


func plant(slot: int) -> bool:
	if slot < 0 or slot_species[slot] >= 0 or not GameState.can_afford("seeds", BigNum.from_float(1.0)):
		return false
	GameState.spend("seeds", BigNum.from_float(1.0))
	_seed_slot(slot)
	_soil_counts.erase(slot_hex[slot])
	_open_soil.erase(slot_hex[slot])
	slot_stage[slot] = 0
	slot_progress[slot] = 0.0
	slot_water[slot] = 0.0
	_update_inst(slot)
	var p: Vector3 = slot_pos[slot]
	Vfx.burst("soil", p + OrbitUp.up(p) * 0.05, Color(0.36, 0.27, 0.2), 0.8)  # [orbB] local up
	Audio.play("dig", 1.1, -8.0)
	GameState.inc_stat("plants_planted")
	_recount(slot_hex[slot])
	planted.emit(slot)  # [v4grow]
	return true


func water(slot: int, amount_s: float) -> void:
	if slot_species[slot] < 0:
		return
	var sp: Dictionary = species[slot_species[slot]]
	var was_dry: bool = slot_water[slot] <= 0.0
	slot_water[slot] = minf(slot_water[slot] + amount_s, float(sp.get("water_s", 120)))
	if was_dry:
		_perk[slot] = PERK_S  # [v4grow] it straightens up with a little bounce
		_update_inst(slot)
	touched[slot_hex[slot]] = true
	watered.emit(slot, was_dry)


func _pick_species(slot: int) -> int:
	# [biomes] Frontier natives / cold rules scale the weights (Frontiers.species_mult).
	var biome: String = str(world.field.biome) if world else ""
	var gh: bool = hex_grow_bonus.has(slot_hex[slot])
	var ws: Array[float] = []
	var sum: float = 0.0
	var own: Dictionary = cfg.get("planets", {})
	for sp: Dictionary in species:
		ws.append(float(sp.get("weight", 1.0)) * Frontiers.planet_mult(sp, own, PlanetCfg.current, biome, gh))
		sum += ws[-1]
	if sum <= 0.0:
		return 0
	var r: float = fmod(float(slot) * 0.6180339 + randf() * 0.5, 1.0) * sum
	for i: int in species.size():
		r -= ws[i]
		if r <= 0.0 and ws[i] > 0.0:
			return i
	for i: int in range(species.size() - 1, -1, -1):
		if ws[i] > 0.0:
			return i
	return 0


func _process(delta: float) -> void:
	_perk_step(delta)  # [v4grow]
	var auto: bool = AutoGrow.on()  # [v13goals]
	if auto:
		_auto_step(delta)
	_tick += delta
	if _tick < 0.5:
		return
	var dt: float = _tick
	_tick = 0.0
	var changed_hexes: Dictionary = {}
	# Irrigation research: buried drip lines halve how fast plants dry out.
	var drain: float = dt * (0.5 if Research.has("irrigation") else 1.0) * Frontiers.plant_drain_mult(str(world.field.biome))  # [biomes] desert heat
	var hl: HexLevels = world.get("hex_levels") as HexLevels
	var grow_mult: float = 1.0 + (hl.bonus("grow_pct") if hl else 0.0)
	var seed_mult: float = 1.0 + (hl.bonus("seed_pct") if hl else 0.0)
	# [beat] The garden ramp (~1 h in): research such as Pollinator Survey raises these.
	grow_mult *= maxf(Economy.stat("plant_growth"), 0.1)
	seed_mult *= maxf(Economy.stat("seed_yield"), 0.1)
	if _grow_s.size() != species.size():
		_grow_s.resize(species.size())
		for i: int in species.size():
			_grow_s[i] = float((species[i] as Dictionary).get("grow_s", 40))
	var spans := _growing_spans(auto)
	var hex := -1
	var gain := 0.0
	for k: int in range(0, spans.size(), 2):
		var left := false  # something here still grows
		for s: int in range(spans[k], spans[k + 1]):
			if slot_species[s] < 0:
				continue
			if auto and slot_water[s] < AUTO_WATER * 0.5:
				slot_water[s] = AUTO_WATER  # [v13goals] a plant from an older save: it never gets thirsty now
				_update_inst(s)
				touched[slot_hex[s]] = true
				if sparse and slot_stage[s] >= 4 and not bed_slots.has(s):
					changed_hexes[slot_hex[s]] = true  # a mature plant from an older save is now settled
			if slot_water[s] > 0.0:
				if not auto:
					slot_water[s] = maxf(0.0, slot_water[s] - drain)
					if slot_water[s] <= 0.0:
						_update_inst(s)  # droop
				if slot_stage[s] < 4:
					left = true
					if slot_hex[s] != hex:
						hex = slot_hex[s]
						var hr: float = float(auto_rate.get(hex, 1.0)) * rain_mult if auto else 1.0  # [v13goals] the neighbourhood, the rain
						gain = dt * hr * (grow_mult + float(hex_grow_bonus.get(hex, 0.0)))  # [biomes] greenhouses
					slot_progress[s] += gain / _grow_s[slot_species[s]]
					if slot_progress[s] >= 1.0:
						slot_progress[s] = 0.0
						slot_stage[s] += 1
						_update_inst(s)
						changed_hexes[slot_hex[s]] = true
						var near: bool = not auto or _near_lumi(slot_pos[s])  # [v13goals] no pops from all over the planet
						if slot_stage[s] == 1 and near:
							Audio.play("pop", 1.4, -16.0)
						if slot_stage[s] == 4:
							if not auto:
								GameState.add_currency("seeds", BigNum.from_float(float((species[slot_species[s]] as Dictionary).get("seed_yield", 0.5)) * seed_mult))
							GameState.inc_stat("plants_bloomed")
							if near:
								Vfx.burst("sparkle", slot_pos[s] + OrbitUp.up(slot_pos[s]) * 0.5, Color(1.0, 0.95, 0.6), 0.25)  # [orbB]
		if not left and not bed_slots.has(spans[k]) and _growing.erase(slot_hex[spans[k]]):
			_spans_stale = true  # grown up: it rests until something is sown or changed in it (_recount)
	for h: int in changed_hexes:
		_recount(h)


## Hexes with a plant that may still grow. A finished planet has 400,000 and more grown plants, and
## looking at each of them twice a second was one long frame every half second. Anything that sows,
## waters or loads a hex ends in _recount(), which puts it back here.
var _growing: Dictionary = {}
var _spans := PackedInt32Array()
var _spans_stale := true
var _grow_s := PackedFloat64Array()  # species -> seconds a stage
## Hexes whose plants changed since HexLevels last looked at them (it empties this).
var touched: Dictionary = {}


## [first slot, end) of every hex that may still grow, in slot order, and of each raised bed.
func _growing_spans(auto: bool) -> PackedInt32Array:
	if not sparse or not auto:
		return PackedInt32Array([0, slot_species.size()]) if not slot_species.is_empty() else PackedInt32Array()
	if not _spans_stale:
		return _spans
	_spans_stale = false
	var firsts := PackedInt32Array()
	for h: int in _growing:
		var ids: PackedInt32Array = hex_slots.get(h, PackedInt32Array())
		if not ids.is_empty():
			firsts.append(ids[0])
	firsts.append_array(bed_slots)
	firsts.sort()
	_spans = PackedInt32Array()
	for first: int in firsts:
		_spans.append(first)
		_spans.append(first + 1 if bed_slots.has(first) else first + (hex_slots[slot_hex[first]] as PackedInt32Array).size())
	return _spans


func _recount(hid: int) -> void:
	touched[hid] = true
	if not _growing.has(hid):
		_growing[hid] = true
		_spans_stale = true
	var ids: PackedInt32Array = hex_slots.get(hid, PackedInt32Array())
	if ids.is_empty():
		return
	var sum: float = 0.0
	var planted: int = 0
	var growing := false
	for s: int in ids:
		if slot_species[s] >= 0:
			planted += 1
			if slot_stage[s] < 4 or slot_water[s] < AUTO_WATER * 0.5:
				growing = true
			sum += float(slot_stage[s]) + 1.0
	var life: float = sum / (ids.size() * 5.0)
	if AutoGrow.on():  # [v13goals] measured over the soil that can grow, so a street hex with a verge greens too
		var soil: int = soil_count(hid)
		if sparse and world.field is SphereField:
			var fill := AutoGrow.soil_fill()
			var done := not growing and planted >= ceili(fill * soil) and (soil > 0 or _soil_counts.has(hid))
			if done and world.field.is_clean(hid) and not world.field.is_water(hid) and world.field.hex_hub[hid] == 0:
				_rest(hid, true)
			else:
				_rest(hid, false)
				_full.erase(hid)
			if not growing and _growing.erase(hid):
				_spans_stale = true
		life = sum / (maxi(soil, 1) * 5.0) if soil > 0 else 0.0
	hex_life[hid] = life
	world.view.set_life(hid, life)
	var planet: PlanetData = world.planet
	var cell: int = hid if sparse else world.slice_cells[hid]  # [orbB] cell ids are planet ids on the globe
	var before: int = planet.state[cell]
	if life >= float(cfg.get("restored_life", 0.8)):
		planet.set_green(cell, PlanetData.State.RESTORED)
	elif life >= 0.35:
		planet.set_green(cell, PlanetData.State.GROWING)
	elif planted > 0:
		planet.set_green(cell, PlanetData.State.PLANTED)
	# [orbB] The globe's cells (far shell, planet %) follow. Not while clean ground greens by itself
	# (owner item 117): there every clean cell gets plants, and its cell stays "clean" so the ground
	# greens in stages by its hex level (plants/cell_verdure.gd) instead of jumping to the planted look.
	if sparse and before != planet.state[cell] and not AutoGrow.on():
		var so: Node = world.get("orbit")
		if so:
			(so.get("globe") as OrbitPlanet).cells.set_state(cell, planet.state[cell])
	if before != planet.state[cell] and planet.state[cell] == PlanetData.State.RESTORED:
		if not AutoGrow.on():  # [v13goals] it happens by itself all over the planet now: no toast per hex
			EventBus.toast.emit(tr("A hex is fully restored. Something small is already living in it."), "story")
			Audio.play("chime", 0.8, -4.0)
		EventBus.hex_restored.emit(hid)


# --- Visuals -------------------------------------------------------------------------

func _slot_xf(s: int) -> Transform3D:
	if sparse:  # [v4grow]
		return _slot_xf_globe(s)
	var sp: Dictionary = species[slot_species[s]]
	var stages: Array = cfg.get("stage_scale", [0.1, 0.3, 0.5, 0.8, 1.0])
	var sc: float = float(stages[slot_stage[s]]) * float(sp.get("scale", 1.0)) * float(cfg.get("plant_scale", 1.0))  # [green]
	var b := Basis(Vector3.UP, slot_yaw[s]).scaled(Vector3.ONE * sc)
	if slot_water[s] <= 0.0 and slot_stage[s] > 0:
		b = Basis(Vector3.RIGHT, 0.35) * b  # droop when thirsty
	if sparse:  # [orbB] stand on the local ground
		b = SphereGrid.frame(slot_pos[s].normalized()) * b
	return Transform3D(b, slot_pos[s])


func _chunk_of(s: int) -> Vector2i:
	if sparse:  # [orbB] batch by the globe's chunks
		return Vector2i((world.field as SphereField).grid.cell_chunk[slot_hex[s]], -1)
	return Vector2i(floori(slot_pos[s].x / CHUNK), floori(slot_pos[s].z / CHUNK))


## [green] Which single variant of the species' plant file this slot shows (PlantParts).
func _variant_of(s: int) -> int:
	var n: int = mini(PlantParts.variants(str(species[slot_species[s]]["model"]), VARIANT_TRIS).size(), MAX_VARIANTS)
	return (s * 7919 + slot_species[s] * 31) % maxi(n, 1)


func _update_inst(s: int) -> void:
	# [regions] With auto-grow on, the globe's plants are CellVerdure's kit (one style, each region's
	# own community, grown from these slots' counts): the sown clumps stood among it as lime discs,
	# a second style. The slots still sow, grow and count; only their clumps are not drawn. Raised
	# beds (a greenhouse prop, where the kit does not grow) keep theirs.
	if sparse and AutoGrow.on() and not bed_slots.has(s):
		return
	var ck: Vector2i = _chunk_of(s)
	var vi: int = _variant_of(s)  # [green] one clump per slot, not the file's whole row of variants
	var key: String = "%d,%d|%d|%d" % [ck.x, ck.y, slot_species[s], vi]
	if not _slot_inst.has(s):
		if not _mms.has(key):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = PlantParts.variants(str(species[slot_species[s]]["model"]), VARIANT_TRIS)[vi]
			if sparse:  # [v4grow] a touch brighter and greener on the globe (they read pale)
				mm.mesh = _vivid(mm.mesh)
			mm.instance_count = int(_chunk_cap.get(ck, 1))
			mm.visible_instance_count = 0
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.visibility_range_end = 150.0
			add_child(mmi)
			_mms[key] = mmi
		var mmi2: MultiMeshInstance3D = _mms[key]
		var idx: int = mmi2.multimesh.visible_instance_count
		if idx >= mmi2.multimesh.instance_count:  # a late hex added slots to an existing chunk batch
			var keep: Array[Transform3D] = []
			for k: int in idx:
				keep.append(mmi2.multimesh.get_instance_transform(k))
			mmi2.multimesh.instance_count = maxi(int(_chunk_cap.get(ck, 1)), idx + 1)
			for k: int in idx:
				mmi2.multimesh.set_instance_transform(k, keep[k])
			mmi2.multimesh.visible_instance_count = idx
		mmi2.multimesh.visible_instance_count = idx + 1
		_slot_inst[s] = [key, idx]
	var info: Array = _slot_inst[s]
	(_mms[info[0]] as MultiMeshInstance3D).multimesh.set_instance_transform(int(info[1]), _slot_xf(s))


# --- Persistence -----------------------------------------------------------------------

## [orbB] Sparse save: per planted cell, its slots' species / stage / water, and (owner item 110:
## a save loads as exactly the world that was saved) how far each plant is into its stage. Saves
## from before that have three arrays per cell and load with the stage's progress at 0, as they did.
## One hex as it is saved: species + 1, stage, water, growth, each as base64. Of a grown hex (every
## plant has the water that never runs out, none is on its way to a next stage) the last two say
## nothing: they are 500 of its 650 characters, 9 MB of a finished Anvil's save. It is written as
## [species, stage, ""]. A game from before this reads that too: its garden fills the water up again.
static func row(sp: PackedByteArray, st: PackedByteArray, wa: PackedFloat32Array, pr: PackedFloat32Array) -> Array:
	var empty := sp.count(0)
	if wa.count(AUTO_WATER) == sp.size() - empty and wa.count(0.0) == empty and pr.count(0.0) == pr.size():
		return [Marshalls.raw_to_base64(sp), Marshalls.raw_to_base64(st), ""]
	var out := [Marshalls.raw_to_base64(sp), Marshalls.raw_to_base64(st), Marshalls.raw_to_base64(wa.to_byte_array())]
	if not pr.is_empty():
		out.append(Marshalls.raw_to_base64(pr.to_byte_array()))
	return out


## The water of a row() written without it.
static func _full_water(sp: PackedByteArray) -> PackedFloat32Array:
	var wa := PackedFloat32Array()
	wa.resize(sp.size())
	for i: int in sp.size():
		wa[i] = AUTO_WATER if sp[i] > 0 else 0.0
	return wa


func persist_sparse() -> Dictionary:
	var out: Dictionary = {}
	for h: int in hex_slots:
		var ids: PackedInt32Array = hex_slots[h]
		if ids.is_empty():
			continue
		# Both slot builders append one contiguous range per cell. Raised beds can
		# sit between those ranges and have their own save below.
		var start := ids[0]
		var stop := start + ids.size()
		var sp := slot_species.slice(start, stop)
		if sp.count(-1) == sp.size():
			_encoded_cells.erase(h)
			continue
		var st := slot_stage.slice(start, stop)
		var wa := slot_water.slice(start, stop)
		var pr := slot_progress.slice(start, stop)
		var prev: Array = _encoded_cells.get(h, [])
		if not prev.is_empty() and prev[0] == sp and prev[1] == st and prev[2] == wa and prev[3] == pr:
			out[str(h)] = prev[4].duplicate()
			continue
		var raw := PackedByteArray()
		raw.resize(sp.size())
		for i: int in sp.size():
			raw[i] = sp[i] + 1
		var encoded := row(raw, st, wa, pr)
		_encoded_cells[h] = [sp, st, wa, pr, encoded]
		out[str(h)] = encoded.duplicate()  # only immutable strings are shared
	for h: int in _saved_cells:  # planted cells this run never came near: keep them
		var e: Array = _saved_cells[h]
		out[str(h)] = row(e[0], e[1], e[2], e[3] if e.size() > 3 else PackedFloat32Array())
	var r: Dictionary = {"cells": out}
	if _sow_at < _sow_cells.size():
		# Level dictionaries can load in a different order. Save the
		# unprocessed IDs, with an independent array for the save thread.
		r["sowing"] = {"cells": _sow_cells.slice(_sow_at), "dt": _sow_dt, "elapsed": _auto_t}
	var beds: Array = persist_beds()  # [v8seed]
	if not beds.is_empty():
		r["beds"] = beds.duplicate(true)  # [O055] never the live _saved_beds
	# [O055] Made fresh for this save and never changed after: read-only, so GameState.to_dict
	# can hand it to the save thread without a deep copy (100-180 ms on a planted planet).
	out.make_read_only()
	r.make_read_only()
	return r


func _resume_sowing(state: Variant) -> void:
	if not state is Dictionary or not AutoGrow.on():
		return
	var ids: Variant = state.get("cells")
	var elapsed: Variant = state.get("elapsed")
	var dt: Variant = state.get("dt")
	var tick := float(AutoGrow.cfg().get("tick_s", 2.0))
	var field: HexField = world.field
	if not ids is Array or ids.size() > field.hex_count():
		return
	if not (elapsed is float or elapsed is int) or not (dt is float or dt is int):
		return
	if not (elapsed >= 0.0 and elapsed < tick and dt >= tick and dt < 2.0 * tick):
		return
	var seen := {}
	for v: Variant in ids:
		if not (v is float or v is int) or not (v >= 0 and v < field.hex_count() and v == int(v)):
			continue
		var h := int(v)
		if not seen.has(h) and field.hex_hub[h] == 0 and not field.is_water(h) and field.is_clean(h):
			seen[h] = true
	if not seen.is_empty():
		_sow_cells = seen.keys()
		_sow_dt = dt
		_auto_t = elapsed


func _load_sparse(sliced: bool) -> void:
	var d: Dictionary = GameState.world.get("garden", {})
	if d.has(GardenSaveJob.MARK):  # [x004] an autosave still writing: take its garden back first
		SaveManager.finish_write()
		d = GameState.world.get("garden", {})
	_resume_sowing(d.get("sowing"))
	_saved_beds = d.get("beds", [])  # [v8seed] restored as the beds come (add_bed)
	var cells: Dictionary = d.get("cells", {})
	for k: Variant in cells:
		var e: Array = cells[k]
		if e.size() < 3:
			continue
		var sp := Marshalls.base64_to_raw(str(e[0]))
		_saved_cells[int(str(k))] = [sp, Marshalls.base64_to_raw(str(e[1])), _full_water(sp) if str(e[2]) == "" else Marshalls.base64_to_raw(str(e[2])).to_float32_array()]
		if e.size() > 3:
			(_saved_cells[int(str(k))] as Array).append(Marshalls.base64_to_raw(str(e[3])).to_float32_array())
	# A returning player can have thousands of planted cells. Restore
	# in save order, giving the loader frames between whole cells.
	var planted := _saved_cells.keys()
	for i: int in planted.size():
		ensure_hex(planted[i])
		if sliced and BuildBudget.due():
			BuildBudget.sub(float(i + 1) / planted.size())
			await BuildBudget.pause("garden")


func persist() -> Dictionary:
	if sparse:  # [orbB]
		return persist_sparse()
	var sp := PackedByteArray()
	sp.resize(slot_species.size())
	for i: int in slot_species.size():
		sp[i] = slot_species[i] + 1
	return {"species": Marshalls.raw_to_base64(sp) if not sp.is_empty() else "",
		"stage": Marshalls.raw_to_base64(slot_stage) if not slot_stage.is_empty() else "",
		"water": Marshalls.raw_to_base64(slot_water.to_byte_array()) if not slot_water.is_empty() else ""}


func _load() -> void:
	var d: Dictionary = GameState.world.get("garden", {})
	if d.is_empty():
		return
	var sp: PackedByteArray = Marshalls.base64_to_raw(str(d.get("species", "")))
	var st: PackedByteArray = Marshalls.base64_to_raw(str(d.get("stage", "")))
	var wa: PackedFloat32Array = Marshalls.base64_to_raw(str(d.get("water", ""))).to_float32_array()
	if sp.size() != slot_species.size():
		return
	for i: int in sp.size():
		slot_species[i] = int(sp[i]) - 1
		slot_stage[i] = st[i]
		slot_water[i] = wa[i] if i < wa.size() else 0.0
		if slot_species[i] >= 0:
			_update_inst(i)
	for h: int in hex_slots:
		_recount(h)


# --- [v4grow] Owner playtest 3 #51: plants you can see on the globe ------------------------------
# The Poly Haven clumps are 7-40 cm tall: at the flat game's scale a fresh seed was 2 cm and a
# bloom 18 cm, invisible from Lumi's camera. On the globe each species is sized to a real height
# per stage (data/plants.json globe_heights, capped in width), the seed and sprout stages are the
# GardenMarks sprout on its soil mound, a thirsty plant droops hard, and a watered one perks up.

const PERK_S: float = 0.7
var _perk: Dictionary = {}  # slot -> seconds of the perk-up bounce left
var _variant_size: Dictionary = {}  # "species|variant" -> AABB size of that clump


## 0..1 bounce while a just-watered plant straightens (0 when none).
func perk_of(s: int) -> float:
	return sin(PI * (1.0 - float(_perk[s]) / PERK_S)) if _perk.has(s) else 0.0


func _perk_step(delta: float) -> void:
	if _perk.is_empty():
		return
	for s: int in _perk.keys():
		_perk[s] = float(_perk[s]) - delta
		if float(_perk[s]) <= 0.0:
			_perk.erase(s)
		if slot_species[s] >= 0:
			_update_inst(s)


## Height (m) a plant of this stage stands on the globe (0: only the sprout shows).
func globe_height(stage: int) -> float:
	var hs: Array = cfg.get("globe_heights", [0.0, 0.0, 0.5, 0.75, 1.0])
	return float(hs[clampi(stage, 0, hs.size() - 1)])


## The uniform scale that makes slot s's clump globe_height(stage) tall (times the species'
## scale), no wider than globe_max_width.
func globe_scale(s: int) -> float:
	var h: float = globe_height(slot_stage[s])
	if h <= 0.0:
		return 0.0
	var key: String = "%d|%d" % [slot_species[s], _variant_of(s)]
	if not _variant_size.has(key):
		var vs: Array = PlantParts.variants(str(species[slot_species[s]]["model"]), VARIANT_TRIS)
		_variant_size[key] = (vs[_variant_of(s)] as Mesh).get_aabb().size if not vs.is_empty() else Vector3(0.3, 0.3, 0.3)
	var sz: Vector3 = _variant_size[key]
	var sc: float = h * float(species[slot_species[s]].get("scale", 1.0)) / maxf(sz.y, 0.05)
	return minf(sc, float(cfg.get("globe_max_width", 1.6)) / maxf(maxf(sz.x, sz.z), 0.05))


func _slot_xf_globe(s: int) -> Transform3D:
	var sc: float = globe_scale(s) * (1.0 + 0.18 * perk_of(s))
	if sc <= 0.0:
		return Transform3D(Basis().scaled(Vector3.ONE * 0.0001), slot_pos[s])
	var b := Basis(Vector3.UP, slot_yaw[s]).scaled(Vector3.ONE * sc)
	if slot_water[s] <= 0.0:  # thirsty: a hard droop, squat and leaning
		b = Basis(Vector3.RIGHT, 0.55) * b.scaled(Vector3(1.1, 0.72, 1.1))
	return Transform3D(SphereGrid.frame(slot_pos[s].normalized()) * b, slot_pos[s] + slot_pos[s].normalized() * lift_of(s))


## Planted slots on the cells made so far (sparse: the cells Lumi has been near).
func planted_slots() -> PackedInt32Array:
	var out := PackedInt32Array()
	for h: int in hex_slots:
		for sl: int in hex_slots[h]:
			if slot_species[sl] >= 0:
				out.append(sl)
	for sl: int in bed_slots:  # [v8seed]
		if slot_species[sl] >= 0:
			out.append(sl)
	return out


# --- [v4grow] Planting stays off the paving on the globe -----------------------------------------
# The flat game made no slots on roads or buildings (CityLayout surfaces). On the globe a cell's
# slots are kept as they were (their order is what the save holds), and a slot on a town's street,
# sidewalk and kerb, the yard pad or a building can't take a seed (its soil mound would sit half
# under the tiles). Checked at the slot and MOUND_R round it. The lots' kit ground patches (8 cm
# concrete plates on sand) stay plantable as on the flat game, but the mound and the plant stand on
# top of the plates (lift_of), and the patch's kerb band is kept clear. Cached once the town is in.

const PAVED: Array[int] = [CityLayout.Surface.ROAD, CityLayout.Surface.SIDEWALK, CityLayout.Surface.BUILDING, CityLayout.Surface.YARD]
const MOUND_R: float = 0.7
const LOT_HALF: float = 9.0  # VerdanceSite's lot ground patch (18 x 18 m)
const LOT_KERB_M: float = 0.8
const PLATE_TOP: float = 0.12
var keep_off: Callable  # a planet's own roads: takes a slot's place, true where nothing is planted (Ochre's haul roads)
## All that _ground_info answers: on paving + 2 * on a lot's plates. The slots share these four: an array of
## its own for every slot was the garden's largest part in memory (docs/QA_LOG.md).
const GROUND: Array[Array] = [[false, 0.0], [true, 0.0], [false, PLATE_TOP], [true, PLATE_TOP]]
var _paving: Dictionary = {}  # slot -> [on paving, lift (m)] (known), one of GROUND
var _soil_towns: Variant = null
## The same while no town is loaded (Lumi far from every base), forgotten as soon as one is. Each hex
## that greens was counted slot by slot every second: 140 ms with 3,000 of them.
var _open_soil: Dictionary = {}
var _soil_counts: Dictionary = {}  # surveyed globe hex -> occupied and available slots


## True when slot s lies on (or its mound would reach) a loaded town's paving.
func on_paving(s: int) -> bool:
	return bool(_ground_info(s)[0])


## How far above the terrain slot s's ground is (the top of a lot's plates, else 0).
func lift_of(s: int) -> float:
	return float(_ground_info(s)[1]) if sparse else 0.0


func _ground_info(s: int) -> Array:
	if _paving.has(s):
		return _paving[s]
	if keep_off.is_valid() and keep_off.call(slot_pos[s]):
		_paving[s] = GROUND[1]
		return _paving[s]
	var towns: Array = _soil_towns if _soil_towns != null else _towns()
	if towns.is_empty():
		return GROUND[0]  # no town loaded here yet: open ground (asked again later)
	var p: Vector3 = slot_pos[s]
	var on: bool = false
	var plates: bool = false
	for t: Array in towns:
		var vs: VerdanceSite = t[0]
		var loc: Vector3 = (t[1] as Transform3D) * p
		if Vector2(loc.x, loc.z).length() > vs.town_r + MOUND_R:
			continue
		for o: Vector2 in [Vector2.ZERO, Vector2(MOUND_R, 0), Vector2(-MOUND_R, 0), Vector2(0, MOUND_R), Vector2(0, -MOUND_R)]:
			if paved(vs.layout, loc.x + o.x, loc.z + o.y):
				on = true
		var lots: Variant = vs.get("_lots")
		for lot: Dictionary in lots if lots is Array else []:
			var d: Vector2 = (Vector2(loc.x, loc.z) - (lot["c"] as Vector2)).abs()
			var m: float = maxf(d.x, d.y)
			if m < LOT_HALF + MOUND_R:
				if m > LOT_HALF - LOT_KERB_M - MOUND_R:
					on = true  # the patch's kerb band
				else:
					plates = true
	_paving[s] = GROUND[int(on) + 2 * int(plates)]
	return _paving[s]


## Paving in a town layout at site-local (x, z): its streets (only round blocks the town kept),
## sidewalks and kerbs, the yard pad and building footprints.
static func paved(lay: CityLayout, x: float, z: float) -> bool:
	if lay == null:
		return false
	var srf: int = lay.surface_at(x, z)
	if not srf in PAVED:
		return false
	return srf == CityLayout.Surface.YARD or lay.wild or lay.blocks.has(lay.block_key_at(x, z))


## [VerdanceSite, inverse of its transform] for every loaded town on the globe.
func _towns() -> Array:
	var out: Array = []
	var so: Variant = world.get("orbit") if world else null
	var sm: SiteManager = (so as Object).get("globe").get("site_manager") as SiteManager if so is Object else null
	if sm == null:
		return out
	for pf: Variant in sm.prefabs:
		if not (pf is SitePrefab) or not is_instance_valid(pf) or (pf as SitePrefab).content == null:
			continue
		for c: Node in (pf as SitePrefab).content.get_children():
			if c is VerdanceSite and (c as VerdanceSite).layout != null and (c as Node3D).is_inside_tree():
				out.append([c, (c as Node3D).global_transform.affine_inverse()])
	return out


# --- [v4grow] Grown plants read pale on the globe: a richer copy of each clump's materials -------

const VIVID_TINT := Color(1.08, 1.22, 0.98)
static var _vivid_cache: Dictionary = {}  # mesh rid -> Mesh


static func _vivid(m: Mesh) -> Mesh:
	if m == null:
		return m
	if _vivid_cache.has(m.get_rid()):
		return _vivid_cache[m.get_rid()]
	var out: Mesh = m.duplicate()
	for i: int in out.get_surface_count():
		var mat: Material = out.surface_get_material(i)
		if mat is BaseMaterial3D:
			var v: BaseMaterial3D = (mat as BaseMaterial3D).duplicate()
			v.albedo_color = v.albedo_color * VIVID_TINT
			v.roughness = maxf(v.roughness, 0.85)  # less sky sheen (the whitish cast)
			v.metallic_specular = minf(v.metallic_specular, 0.3)
			out.surface_set_material(i, v)
	_vivid_cache[m.get_rid()] = out
	return out


# --- [v8seed] Raised beds: the first-seed greenhouse's soil ------------------------------------------
# Owner, 2026-11-13: "It wont let me plant in the dirt... i cant plant the first seed". The player
# takes the seed tin from a greenhouse bed and tries to plant in that bed, the one patch of dirt in
# sight. The beds were props: the garden's slots lay on the (paved, maybe dirty) ground under them,
# so holding the button there did nothing. Now each bed carries slots of its own on its top: soil
# whatever the cell under it is, planted and watered like any slot, saved apart from the cells
# (GameState.world.garden.beds, in add order), and outside the cells' life count (_recount).

var bed_slots := PackedInt32Array()
var _saved_beds: Array = []  # [species+1, stage, water] per bed slot, from the save


## Adds a slot on each point (world space, on a bed's top) and returns their ids. Deterministic in
## order: a save restores bed plants by that order.
func add_bed(points: PackedVector3Array) -> PackedInt32Array:
	var ids := PackedInt32Array()
	var f: HexField = world.field if world else null
	for p: Vector3 in points:
		var s: int = slot_pos.size()
		var h: int = f.hex_at(p) if f else -1
		slot_pos.append(p)
		slot_hex.append(maxi(h, 0))
		slot_species.append(-1)
		slot_stage.append(0)
		slot_progress.append(0.0)
		slot_water.append(0.0)
		slot_yaw.append(float(bed_slots.size()) * 2.4)
		_paving[s] = GROUND[0]  # on the bed's top already: no plate lift, never paving
		var ck: Vector2i = _chunk_of(s)
		_chunk_cap[ck] = int(_chunk_cap.get(ck, 0)) + 1
		var k: int = bed_slots.size()
		bed_slots.append(s)
		_spans_stale = true
		ids.append(s)
		if k < _saved_beds.size() and _saved_beds[k] is Array and (_saved_beds[k] as Array).size() == 3:
			var e: Array = _saved_beds[k]
			slot_species[s] = int(e[0]) - 1
			slot_stage[s] = int(e[1])
			slot_water[s] = float(e[2])
			if slot_species[s] >= species.size():
				slot_species[s] = -1
			if slot_species[s] >= 0:
				_update_inst(s)
	_watch_slots()
	return ids


func persist_beds() -> Array:
	var out: Array = []
	var any: bool = false
	for s: int in bed_slots:
		out.append([slot_species[s] + 1, int(slot_stage[s]), snappedf(slot_water[s], 0.1)])
		any = any or slot_species[s] >= 0
	if not any and not _saved_beds.is_empty() and bed_slots.is_empty():
		return _saved_beds  # the beds weren't built this run: keep what the save had
	return out if any else []


## Why a seed can't go in near pos (empty when one can): for the player's refusal line.
func plant_refusal(pos: Vector3, fwd: Vector3) -> String:
	if not GameState.can_afford("seeds", BigNum.from_float(1.0)):
		return "seeds"
	if free_slot_near(pos, fwd) >= 0:
		return ""
	var f: HexField = world.field
	var paved: bool = false
	var dirty: bool = false
	var full: bool = false
	for h: int in _hexes_near(pos, fwd, 1.6):
		if f.is_water(h):
			continue
		if not f.is_clean(h):
			dirty = true
			continue
		ensure_hex(h)
		for s: int in hex_slots.get(h, PackedInt32Array()):
			if slot_pos[s].distance_to(pos + fwd * 1.0) > 2.2:
				continue
			if slot_species[s] >= 0:
				full = true
			elif not plantable(s):
				paved = true
	if dirty and not paved and not full:
		return "dirty"
	if full and not paved:
		return "full"
	return "paved"
