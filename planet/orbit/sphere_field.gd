class_name SphereField
extends HexField
## [orbit] Phase A: the HexField API on the walkable globe, so Patch, the HUD and the depot run
## unchanged on a round planet. Hex ids are SphereGrid cell ids (163,842 at level 7). Junk lives
## as numbers in SphereCells (junk left per cell); real scoopable pieces are made only for cells
## that enter a near ring (materialize), deterministic per cell, and written back as the cell's
## junk fraction when scooped. Positions are world points on the sphere; "up" is radial.
## Phase B replaces the slice's HexField with this (parts, piles, landmarks, biomes).
## [orbB] Field parity, all per cell id and deterministic per (seed, cell), made on materialize:
## - parts: none lie in the ground (Parts are found inside the junk); an old save's "parts_found"
##   keys are kept as they came.
## - piles: 0-2 junk mounds per land cell, Vector4(x, z, radius, height) in the cell's own frame
##   (SphereGrid.frame at its centre); pieces sit on them and settle as the cell is cleaned.
## - landmarks: big wreck props at the flat districts' rate per hex (Economy.landmarks_for).
## - locked: cells of a locked biome (locked_biomes) can't be scooped until unlocked.
## - floating junk on water cells with junk left (lakes count as junk hexes, as on the flat).

const FULL_PIECES: int = 70  # pacing units of an untouched 10 m hex (robots: SphereWork.UNITS_PER_CELL)
## [v1world] Pieces drawn on an untouched land cell (owner, Nov 8: "way more trash, like the flat
## world"; the flat field lays 260-420 a hex, landfill x2.2). The ledger is in volume (FLAT_HEX_VOL),
## so more pieces are each lighter: a cell still takes the flat hex's scoop pulses to clean.
const DRAW_PIECES: int = 200
## [v1world] Share of loose ground pieces swapped for a black trash bag (the flat sidewalks' bags).
const BAG_SHARE: float = 0.08
const FLOAT_PIECES: int = 22  # floaters on an untouched water cell
const FLAT_DISTRICT_HEXES: float = 61.0  # a radius-4 flat district: landmark counts are per one of these
## [orbB] Pacing (owner decision (b), Nov 8): ~70 light pieces per cell, but a cell holds a flat hex's
## total junk volume, so hexes flip, pay and level at the flat game's pace. Measured on the flat
## Old Town gen-2 field: 407 volume per junk hex (478 pieces of 0.85). A scoop pulse there takes a
## piece and its little cluster, ~1.22 volume: here Lumi takes a heavy piece in bites of that size
## (bite()), so the scoop speed per volume and the chest/bale granularity stay the flat game's.
## Pieces keep their model's size; only their volume (the ledger) is scaled.
const FLAT_HEX_VOL: float = 407.0
const FLAT_LAKE_VOL: float = 75.0  # a flat lake hex: 70-110 floaters of ~0.8
const FLAT_BITE_VOL: float = 1.22
const PILE_EMBED := Vector2(0.86, 1.03)  # > 0 marks a piece stacked in a heap (its height is piece_rest)
const FLOATERS: Array = [["plastic", "plastic_bottle_gallon"], ["plastic", "bleach_bottle"], ["plastic", "trashbag"], ["plastic", "multi_cleaner_bottle"], ["rubber", "rubber_duck_toy"], ["rubber", "old_tyre"], ["rubber", "dirty_football"], ["glass", "wine_bottles_01"], ["paper", "cardboard_box_01"], ["plastic", "plastic_crate_01"]]
const LYING_FLOATERS: Array = ["plastic_bottle_gallon", "bleach_bottle", "multi_cleaner_bottle", "old_tyre", "wine_bottles_01"]

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var piece_xf: Array[Transform3D] = []
var materialized := PackedByteArray()
var _type_w: Array[float] = []
var _type_wsum: float = 0.0
var _lift_cache: Dictionary = {}  # model id -> [upright lift, lying lift]
var piece_lift := PackedFloat32Array()  # [orbB] rest offset above the ground (before the pile)
var piece_rest := PackedFloat32Array()  # a heap's piece: how high its underside lies on what is under it (TrashPiles.stack)
var piece_model_vol := PackedFloat32Array()  # [orbB] the model's own volume (piece_vol is scaled for pacing)
var landmark_defs: Array = []   # [{id, count}] (Economy.landmarks_for(biome))
var locked_biomes: Dictionary = {}  # biome index -> true: those cells stay locked
## [planet-looks] x DRAW_PIECES (PlanetLook.junk(pid).density; the ledger stays FLAT_HEX_VOL). The
## planet's junk biome set is HexField.biome_set (biome_model swaps pieces into it); {} = Verdance's.
var density: float = 1.0
var _found_keys: Dictionary = {}  # parts an old save dug up (cell * 4 + k -> true): only kept and written back
var _cell_landmark: Dictionary = {}  # cell -> index into landmarks
var _saved_unlocked: Dictionary = {}
var _saved_taken: Dictionary = {}  # [o167] cell -> base64 bitmask of slots already gone (to_dict "taken")  # cells of a locked biome a save says are open
## [v1yard] func(dir: Vector3) -> bool: ground where no piece may lie (the start yard's pad, the
## pod, building footprints; YardKeepOut). Pieces that land there are re-rolled, then dropped.
var keep_out: Callable
## (dir) -> bool: ground under a building the player placed. Trash there goes with the building instead of
## being pushed out round it (a wide hall would heap it all up before its own door).
var bare: Callable
var pile_block: Callable  # [v5look] (cell) -> bool: no junk mounds on this cell (the hinterland's road hexes)
## [v8fix] Ground kept clear of junk mounds: [dir (unit), radius m] pairs (an outpost's ruin). A
## heap there wedged its colliders in between the ruin's and boxed Lumi in (clear_piles_near).
var pile_clear: Array = []
var after_lay: Callable  # [v8hex] (cell) -> void: a land cell's pieces are all laid (the start area's collider tidy queues it)
## [opus O031] (cell) -> void: a dirty land cell laid no piece at all (every draw fell in the
## keep-out: wholly under hinterland or outskirts buildings). Nothing there can ever be scooped,
## so SiteManager makes it building ground (F_HUB), as it does for town footprints.
var empty_cell: Callable
var before_lay: Callable  # [v6qa] (cell) -> void: called before a land cell's pieces are laid (the hinterland decides its roads there)
## [v1yard] Cells with no big items (cell -> true): the start's cells, as the flat game's first hexes.
var small_only: Dictionary = {}
## Trash piles: every pile laid so far, a cell's piles by shape, and the pile of each piece in one.
var all_piles: Array[TrashPiles.Pile] = []
var _cell_piles: Dictionary = {}  # cell -> {Vector4 (hex_piles entry): Pile}
var _piece_pile: Dictionary = {}  # pid -> Pile
## [o036] Cells round the start pad, past small_only, that hold nothing over Lift I (no tyres, TVs,
## fridges): "Lift I clears all junk within 80 m of the start pad" (StartArea.lift1_radius_m).
var lift1_only: Dictionary = {}
const KEEP_OUT_TRIES: int = 8


func _init(p_grid: SphereGrid, p_terrain: SphereTerrain, p_cells: SphereCells, p_seed: int = 4471) -> void:
	super(0, 10.0, p_seed)
	grid = p_grid
	terrain = p_terrain
	cells = p_cells
	clean_threshold = 1.0 - SphereCells.CLEAN_LEFT  # [v2feel] the shared clean rule
	var n: int = grid.cell_count()
	hex_total.resize(n)
	hex_left.resize(n)
	hex_clean.resize(n)
	hex_hub.resize(n)
	hex_water.resize(n)
	materialized.resize(n)
	hex_piles.resize(n)
	hex_piles.fill([])  # shared empty list; materialize assigns a cell its own
	hex_pieces.resize(n)  # [orbB] the HexField layout, so flat code that walks hex_pieces works here
	hex_pieces.fill(PackedInt32Array())
	junk_hex_count = 0
	cleaned_count = 0
	var hub_flags: bool = false  # [orbB] globes that mark hub ground with F_HUB (the orbit slice); else phase A's rule
	for i: int in n:
		if cells.flags[i] & SphereCells.F_HUB:
			hub_flags = true
			break
	# [orbE] Load time: the per-cell pass inlines is_dirty / has_flag / water_dirty over local packed
	# arrays (8 method calls per cell were ~3 s on Anvil's 655k cells). Same rules as before:
	# dirty = JUNK state with junk > SphereCells.CLEAN_LEFT; a lake with floating junk is a junk hex.
	var st: PackedByteArray = cells.state
	var jk: PackedFloat32Array = cells.junk
	var fl: PackedByteArray = cells.flags
	hex_total.fill(1.0)
	for i: int in n:
		var j: float = jk[i]
		if st[i] == 5:
			hex_water[i] = 1
			if j > SphereCells.CLEAN_LEFT:  # [opus O038] a lake is cleaned but never counted (counts_hex)
				hex_left[i] = j
			else:
				hex_left[i] = 0.0
				hex_clean[i] = 1
			continue
		var dirty: bool = st[i] == 0 and j > SphereCells.CLEAN_LEFT
		var f_i: int = fl[i]
		var hub: bool = (f_i & SphereCells.F_HUB) != 0 or ((f_i & SphereCells.F_SITE) != 0 and not dirty and not hub_flags)  # [orbB] F_HUB persists
		hex_hub[i] = 1 if hub else 0
		if dirty:
			hex_left[i] = j
		else:
			hex_clean[i] = 1
		if not hub:
			junk_hex_count += 1
			if not dirty:
				cleaned_count += 1
	for id: String in Economy.junk_ids:
		var w: float = float(Economy.junk_types[id].get("weight", 1.0))
		_type_w.append(w)
		_type_wsum += w
	landmark_defs = Economy.landmarks_for("")
	_bag_type = Economy.junk_ids.find("plastic") if AssetLib.has_model("trashbag") else -1  # [v1world]


var _bag_type: int = -1  # [v1world] junk type index of the trash bags (plastic)


func water_dirty(i: int) -> bool:
	return cells.state[i] == 5 and cells.junk[i] > SphereCells.CLEAN_LEFT


## Dirty for the field: land junk or floating junk.
func cell_dirty(i: int) -> bool:
	return cells.is_dirty(i) or water_dirty(i)


func hex_count() -> int:
	return grid.cell_count()


func hex_center(id: int) -> Vector3:
	return terrain.ground(grid.centers[id])


func hex_at(world: Vector3) -> int:
	return grid.cell_at(world)


## [v14qa] A piece's spot inside its own cell (and INTO_MARGIN_M in from the edge). The spots are
## drawn in a disc of 0.92 hex sizes round the centre, wider than a hex's inner circle: 500 of 5174
## start-area pieces lay outside the hex they count toward (up to 1.2 m past the edge), 24 of 25
## land hexes had over 5% of their junk outside their outline, so clearing all inside a hex's
## outline left it under the 95% (owner, 13 Nov: "I cleared it but it says 94%"). A spot outside
## is pulled toward the centre; one inside is left alone (same layout, same random draws).
const INTO_MARGIN_M: float = 0.3


func into_cell(cell: int, d: Vector3) -> Vector3:
	var ctr: Vector3 = grid.centers[cell]
	var off: Vector3 = d - ctr
	var len_m: float = off.length() * grid.radius_m
	if len_m < 0.01 or len_m + INTO_MARGIN_M < _inner_m(cell):  # most spots: no need to ask the grid
		return d
	var pad: float = (len_m + INTO_MARGIN_M) / len_m
	if grid.cell_at_exact((ctr + off * pad).normalized()) == cell:
		return d
	for i: int in range(1, 13):
		var sc: float = 1.0 - 0.07 * float(i)
		var q: Vector3 = (ctr + off * sc).normalized()
		if grid.cell_at_exact((ctr + off * (sc * pad)).normalized()) == cell:
			return q
	return ctr.normalized()


## How far from its middle a cell surely reaches in every direction (m): half way to the nearest
## of its neighbours' middles (a cell is what lies nearest its own middle), less a finger's width.
func _inner_m(cell: int) -> float:
	if cell != _inner_of:
		_inner_of = cell
		var least: float = INF
		for nb: int in grid.neighbors(cell):
			least = minf(least, grid.centers[cell].distance_to(grid.centers[nb]))
		_inner_is = least * 0.5 * grid.radius_m - 0.02
	return _inner_is


var _inner_of: int = -1
var _inner_is: float = 0.0


## [v9a] The hex under a point with a sharp edge (SphereGrid.cell_at_exact): for rules that must
## give the same answer a step later (Lumi's shore).
func hex_at_exact(world: Vector3) -> int:
	return grid.cell_at_exact(world)


func is_water(id: int) -> bool:
	return id >= 0 and hex_water[id] == 1


func up_at(p: Vector3) -> Vector3:
	return p.normalized()


func hexes_near(pos: Vector3, ring: int = 1) -> Array[int]:
	var out: Array[int] = []
	for c: int in grid.cells_around(grid.cell_at(pos), ring):
		out.append(c)
	return out


func pieces_in(cell: int) -> PackedInt32Array:
	return hex_pieces[cell]


## Makes the scoopable pieces of a cell (once), with its landmark and piles.
## Count follows the cell's junk left, so a hex the crews half cleaned shows half its junk.
## Returns the new piece ids.
func materialize(cell: int) -> PackedInt32Array:
	if _mz_cell == cell:  # [v5load] half made by materialize_step: finish it now
		return _mz_run(0)
	if _mz_cell >= 0:
		_mz_run(0)
	if not _mz_begin(cell):
		return _mz_done
	return _mz_run(0)


# [v5load] A cell's pieces in steps. Laying ~70 pieces (keep-out tests, heights, bases) is 12-40 ms,
# and the near ring's deferred fill (OrbitPlanet._drain_fill) did a whole cell at a time: a long
# frame every few metres walked. materialize_step lays one cell across frames under a time budget;
# materialize() is the same work in one call (and finishes a half-made cell). One cell at a time is
# in progress; until it is done its pieces are not in hex_pieces, so nothing sees half a cell.
var _mz_cell: int = -1
var _mz: Dictionary = {}
var _mz_done := PackedInt32Array()


## Lays cell's pieces for at most budget_us this call. True once the cell is made.
func materialize_step(cell: int, budget_us: int) -> bool:
	if _mz_cell != cell:
		if materialized[cell] == 1:
			return true
		if _mz_cell >= 0:
			_mz_run(0)
		if not _mz_begin(cell):
			return true
	_mz_run(budget_us)
	return _mz_cell != cell


## The part before the pieces. False when the cell needs none (made already, water, clean).
func _mz_begin(cell: int) -> bool:
	var out := PackedInt32Array()
	_mz_done = out
	if materialized[cell] == 1:
		return false
	materialized[cell] = 1
	if locked_biomes.has(int(cells.biome[cell])) and not _saved_unlocked.has(cell):
		locked[cell] = true
	if hex_water[cell] == 1:
		return _float_begin(cell)
	if before_lay.is_valid():  # [v6qa]
		before_lay.call(cell)
	if hex_hub[cell] == 0:
		if not cells.has_flag(cell, SphereCells.F_SITE):  # [orbD] no wreck landmarks in a hub site's streets
			_roll_landmark(cell)
	if not cells.is_dirty(cell):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, cell, 911])
	var left: float = cells.junk[cell]
	# [o167] Always the whole draw: a part-cleared cell lays every slot and its first slots go (the
	# order reduce_to takes them in), so the pieces left are the same ones after a revisit.
	var count: int = int(round(DRAW_PIECES * density))  # [v1world]; [planet-looks] density 1 on Verdance
	var ctr: Vector3 = grid.centers[cell]
	var f: Basis = SphereGrid.frame(ctr)
	var heaps: Array[TrashPiles.Pile] = []
	if not (pile_block.is_valid() and bool(pile_block.call(cell))):
		heaps = _roll_piles(cell)
	hex_piles[cell] = heaps.map(func(p: TrashPiles.Pile) -> Vector4: return p.shape)
	var lm: Dictionary = landmarks[_cell_landmark[cell]] if _cell_landmark.has(cell) else {}
	var lm_at: Vector2 = cell_local(cell, lm["pos"]) if not lm.is_empty() else Vector2.ZERO
	var lm_clear: float = float(lm.get("clear", 2.2)) + 0.3
	materialized[cell] = 0  # until its pieces are all laid (_mz_run), the cell counts as not made
	_mz_cell = cell
	_mz = {"rng": rng, "left": left, "count": count, "ctr": ctr, "f": f, "piles": heaps, "lm": lm, "lm_at": lm_at, "lm_clear": lm_clear,
		"vol_sum": 0.0, "k": 0, "out": out}
	return true


func _mz_run(budget_us: int) -> PackedInt32Array:
	if _mz.has("float"):
		return _float_run(budget_us)
	var t0: int = Time.get_ticks_usec()
	var cell: int = _mz_cell
	var rng: RandomNumberGenerator = _mz["rng"]
	var left: float = _mz["left"]
	var count: int = _mz["count"]
	var ctr: Vector3 = _mz["ctr"]
	var f: Basis = _mz["f"]
	var heaps: Array[TrashPiles.Pile] = _mz["piles"]
	var skirt: float = float(TrashPiles.data()["skirt_share"])
	var lm: Dictionary = _mz["lm"]
	var lm_at: Vector2 = _mz["lm_at"]
	var lm_clear: float = _mz["lm_clear"]
	var vol_sum: float = _mz["vol_sum"]
	var out: PackedInt32Array = _mz["out"]
	var k: int = int(_mz["k"]) - 1
	var k0: int = k
	while k + 1 < count:
		k += 1
		if (k & 3) == 0 and BuildBudget.slice_over(t0, budget_us, k - k0):
			_mz["k"] = k
			_mz["vol_sum"] = vol_sum
			_mz["out"] = out
			return out
		var r: float = sqrt(rng.randf()) * hex_size * 0.92
		var a: float = rng.randf() * TAU
		var lx: float = cos(a) * r
		var lz: float = sin(a) * r
		var ti: int = _pick_type(rng)
		var heap: TrashPiles.Pile = null
		if not heaps.is_empty():
			var at_heap: int = TrashPiles.join(rng, heaps, Economy.junk_ids[ti])
			var to: TrashPiles.Pile = heaps[at_heap if at_heap >= 0 else rng.randi() % heaps.size()]
			if at_heap >= 0:  # in the heap's skin
				heap = to
				r = sqrt(rng.randf()) * to.shape.z * 0.94
			elif rng.randf() < skirt:  # spilled round its foot, thinning out
				r = to.shape.z * (0.85 + 0.9 * rng.randf() * rng.randf())
			if heap != null or r < to.shape.z * 1.8:
				lx = to.shape.x + cos(a) * r
				lz = to.shape.y + sin(a) * r
		var in_pile: bool = heap != null
		if not lm.is_empty():  # pushed off the wreck, radially from it
			var dv := Vector2(lx, lz) - lm_at
			if dv.length() < lm_clear:
				dv = (dv if dv.length() > 0.01 else Vector2(cos(a), sin(a))).normalized() * lm_clear
				lx = lm_at.x + dv.x
				lz = lm_at.y + dv.y
		var d: Vector3 = into_cell(cell, (ctr + (f.x * lx + f.z * lz) / grid.radius_m).normalized())  # [v14qa]
		if not lm.is_empty() and d != (ctr + (f.x * lx + f.z * lz) / grid.radius_m).normalized():  # pulled in: still off the wreck?
			var lv: Vector3 = (d - ctr) * grid.radius_m
			if (Vector2(lv.dot(f.x), lv.dot(f.z)) - lm_at).length() < lm_clear:
				continue
		if bare.is_valid() and bool(bare.call(d)):
			continue
		if keep_out.is_valid() and bool(keep_out.call(d)):  # [v1yard] off the pad: another spot in the cell, else none
			var tries: int = 0
			while tries < KEEP_OUT_TRIES and bool(keep_out.call(d)):
				var r2: float = sqrt(rng.randf()) * hex_size * 0.92
				var a2: float = rng.randf() * TAU
				d = into_cell(cell, (ctr + (f.x * cos(a2) * r2 + f.z * sin(a2) * r2) / grid.radius_m).normalized())  # [v14qa]
				tries += 1
			if bool(keep_out.call(d)):
				continue
			in_pile = false
			heap = null
		var models: Array = Economy.junk_types[Economy.junk_ids[ti]].get("models", [])
		var mdl: Dictionary = (_pick_heap_model(rng, models, heap, cell * 4096 + k) if heap != null else _pick_model(rng, models)) if not models.is_empty() else {}
		if not biome_set.is_empty() and not mdl.is_empty():  # [planet-looks] the planet's own junk (own RNG: the main draws never shift)
			mdl = biome_model(mdl, Economy.junk_ids[ti], cell, cell * 4096 + k)  # keyed by cell and slot: the same swap after a reload
		if small_only.has(cell) and float(mdl.get("vol", 0.5)) >= Pace.MEDIUM_VOL:  # [v1yard] no big items at the start; [v2feel] nor medium: all liftable at Lift 0
			mdl = _tiny_model(Economy.junk_types[Economy.junk_ids[ti]], Economy.junk_ids[ti], piece_pos.size())
		elif lift1_only.has(cell) and float(mdl.get("vol", 0.5)) >= Pace.LARGE_VOL:  # [o036] Lift I lifts it
			mdl = _tiny_model(Economy.junk_types[Economy.junk_ids[ti]], Economy.junk_ids[ti], piece_pos.size(), Pace.LARGE_VOL)
		var mid: String = str(mdl.get("id", ""))
		var vol: float = float(mdl.get("vol", 0.5))
		var lie: bool = rng.randf() < float(mdl.get("lie", 0.3))
		if not in_pile and rng.randf() < BAG_SHARE and _bag_type >= 0:  # [v1world] black bags everywhere, as on the flat streets
			ti = _bag_type
			mid = "trashbag"
			vol = 1.4
			lie = false
		var sc: float = rng.randf_range(0.9, 1.1)
		var lf: Basis = SphereGrid.frame(d)
		var b := Basis(lf.y, rng.randf() * TAU) * lf
		if lie:
			b = Basis(b.x, PI * 0.5) * b
		if in_pile:  # heaped junk leans every which way (and with the heap's side: _restack)
			b = Basis(b.z, rng.randf_range(-0.5, 0.5) * 0.5) * b
		b = b.scaled(Vector3.ONE * sc)
		var lift: float = float(_lifts(mid)[1 if lie else 0]) * sc - 0.02
		var pid: int = _add_piece(cell, d, b, lift, ti, mid, 1 if lie else 0, vol, sc, rng.randf_range(PILE_EMBED.x, PILE_EMBED.y) if in_pile else 0.0)
		if heap != null:
			_piece_pile[pid] = heap
			heap.total += 1
		out.append(pid)
		vol_sum += vol
	hex_pieces[cell] = out
	_build_piles(cell, heaps, out, lm_at if not lm.is_empty() else Vector2.INF, lm_clear)
	# The cell's ledger in volume: total so that left / total stays the cell's junk fraction.
	_scale_cell(out, vol_sum, FLAT_HEX_VOL)
	var gone: float = FLAT_HEX_VOL * (1.0 - left)  # [o167] the part already cleared
	if _saved_taken.has(cell):  # the very slots that went (saved); then, if more went since, first slots
		var bits: PackedByteArray = Marshalls.base64_to_raw(str(_saved_taken[cell]))
		for k2: int in out.size():
			if (k2 >> 3) < bits.size() and (bits[k2 >> 3] >> (k2 & 7)) & 1 == 1 and gone > piece_vol[out[k2]] * 0.5:
				piece_alive[out[k2]] = 0
				gone -= piece_vol[out[k2]]
	for pid: int in out:
		if gone <= piece_vol[pid] * 0.5:
			break
		if piece_alive[pid] == 0:
			continue
		piece_alive[pid] = 0
		gone -= piece_vol[pid]
	if left < 1.0:  # callers get the pieces that lie there (hex_pieces keeps every slot)
		var lying := PackedInt32Array()
		var lying_sum: float = 0.0
		for pid: int in out:
			if piece_alive[pid] == 1:
				lying.append(pid)
				lying_sum += piece_vol[pid]
		_scale_cell(lying, lying_sum, FLAT_HEX_VOL * left)  # the ledger stays exact, as before
		out = lying
	hex_left[cell] = FLAT_HEX_VOL * left
	hex_total[cell] = FLAT_HEX_VOL
	if left < 1.0:
		for p: TrashPiles.Pile in heaps:
			p.dirty = true
		resettle(cell)
	materialized[cell] = 1
	_mz_cell = -1
	_mz = {}
	_mz_done = out
	_lay_catch_up(cell, left)  # [opus O040]
	if _mz_recheck:  # [v6qa] (before the view draws them)
		_mz_recheck = false
		relocate_blocked(cell)
	if out.is_empty() and count > 0 and empty_cell.is_valid():  # [opus O031]
		empty_cell.call(cell)
		return out
	if after_lay.is_valid():  # [v8hex]
		after_lay.call(cell)
	return out


## [v2feel] A small-class model (liftable at Lift Strength 0) of a junk type, else a trash bag.
func _tiny_model(t: Dictionary, type_id: String, pid: int, under_vol: float = Pace.MEDIUM_VOL) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, pid, 4142])
	var pool: Array = []
	for m: Variant in (biome_set.get("models", {}) as Dictionary).get(type_id, []) + t.get("models", []):
		if float((m as Dictionary).get("vol", 1.0)) < under_vol:
			pool.append(m)
	if pool.is_empty():
		return {"id": "trashbag", "vol": 1.4, "lie": 0.0}
	return _pick_model(r, pool)


## [v2feel] Owner item 36: a cell that reaches 95% cleared is clean (SphereCells.CLEAN_LEFT) and its
## leftover pieces sweep away. Every removal path (Lumi, robots, outposts, fauna) goes through here;
## the junk view hides the swept pieces with a poof (hex_swept). Their cubes are simply dropped.
signal hex_swept(cell: int, pids: PackedInt32Array)
## A junk landmark (stove, barrel, can...) went with its hex's cleaning (clear_junk_landmark).
signal landmark_cleared(cell: int)


## Set while reduce_to takes many pieces: the leftover rule's physics test is asked once after
## the loop, not once per piece (F093, O054: 30 calls and 35-47 ms per tile near Lumi).
var _defer_leftover: bool = false


func remove_piece(pid: int) -> bool:
	var flipped: bool = super(pid)
	if _piece_pile.has(pid):
		(_piece_pile[pid] as TrashPiles.Pile).dirty = true
	if flipped and not counts_hex(piece_hex[pid]):
		cleaned_count -= 1  # [opus O038] HexField counts every flip; lakes and hub ground never count
	if not flipped and not _defer_leftover and pid >= 0 and pid < piece_hex.size():
		flipped = _leftover_flip(piece_hex[pid])  # [v8hex]
	if flipped:
		sweep_cell(piece_hex[pid])
		clear_junk_landmark(piece_hex[pid])  # Codex audit #11 (HexField.remove_piece flips without _flip_clean)
	return flipped


## [v8hex] Owner item (Nov 13): "This starter hex i cleared but it says 94% and i dont get
## anything". The leftover rule: a land hex at least leftover_from cleared whose live pieces are
## all ones Lumi can't find or take where they lie (leftover_check: hidden under or inside a
## collider, walled in, out in the water; HexLeftovers.findable) counts as clean, as at 95%.
## leftover_check is set by the globe slice (it needs the colliders); without it only a hex with
## no live piece left at all flips. data/start_area.json "leftover_from".
var leftover_check: Callable
var leftover_from: float = 0.8


## Flips a dirty, made land cell clean when the leftover rule says so (true when it did).
func _leftover_flip(cell: int) -> bool:
	if cell < 0 or hex_clean[cell] == 1 or hex_hub[cell] == 1 or hex_water[cell] == 1 or materialized[cell] == 0:
		return false
	if removed_fraction(cell) < leftover_from:
		return false
	for p: int in pieces_in(cell):
		if piece_alive[p] == 1 and (not leftover_check.is_valid() or bool(leftover_check.call(p))):
			return false
	return _flip_clean(cell)


## [opus O038] Whether a cell is in cleaned_count / junk_hex_count: land off hub ground, the load
## rule of _init. Every live flip uses it, so the live counts equal a reload's.
func counts_hex(cell: int) -> bool:
	return hex_hub[cell] == 0 and hex_water[cell] == 0


func _flip_clean(cell: int) -> bool:
	hex_clean[cell] = 1
	if counts_hex(cell):  # [opus O038] a lake Lumi empties is clean, not a cleaned land hex
		cleaned_count += 1
	clear_junk_landmark(cell)
	hex_became_clean.emit(cell)
	return true


## Codex audit #11: a junk landmark (stove, aircon, barrel, can, tank, chair...; anything not in
## Economy.landmark_scenery) goes once its hex is clean; cars, barriers and trunks stay as
## scenery. Its entry stays in `landmarks` marked "gone", as with clear_piles_near. Every path
## that turns a hex clean calls this (_flip_clean, settle, SphereWork.sync_clean). True if one went.
func clear_junk_landmark(cell: int) -> bool:
	if not _cell_landmark.has(cell):
		return false
	var lm: Dictionary = landmarks[_cell_landmark[cell]]
	if not bool(lm.get("junk", false)):
		return false
	_cell_landmark.erase(cell)
	lm["gone"] = true
	landmark_cleared.emit(cell)
	return true


## [v8hex] Whether a cell flips clean now: the 95% rule (a bite can carry it over without a piece
## going) or the leftover rule. Sweeps what is left when it does. For bites and loaded saves.
func check_clean(cell: int) -> bool:
	if cell < 0 or hex_clean[cell] == 1 or hex_hub[cell] == 1 or materialized[cell] == 0:
		return false
	var flipped: bool = removed_fraction(cell) >= clean_threshold and _flip_clean(cell)
	if not flipped:
		flipped = _leftover_flip(cell)
	if flipped:
		sweep_cell(cell)
	return flipped


## [v8hex] Clears a dirty cell outright (a save's start-area hex left stuck by the old rules).
func force_clean(cell: int) -> bool:
	if cell < 0 or hex_clean[cell] == 1 or hex_hub[cell] == 1:
		return false
	if materialized[cell] == 0:
		materialize(cell)
	if hex_clean[cell] == 1:
		return false
	_flip_clean(cell)
	sweep_cell(cell)
	return true


## Removes what is left of a clean cell's pieces. Returns their ids.
func sweep_cell(cell: int) -> PackedInt32Array:
	var gone := PackedInt32Array()
	for p: int in pieces_in(cell):
		if piece_alive[p] == 1:
			piece_alive[p] = 0
			gone.append(p)
	hex_left[cell] = 0.0
	if not gone.is_empty():
		hex_swept.emit(cell, gone)
	return gone


func visual_vol(pid: int) -> float:
	return piece_model_vol[pid]


## Scales a cell's new pieces so their volumes sum to `target` (sizes on screen are untouched).
func _scale_cell(pids: PackedInt32Array, raw_sum: float, target: float) -> void:
	if pids.is_empty() or raw_sum <= 0.0:
		return
	var k: float = target / raw_sum
	for pid: int in pids:
		piece_vol[pid] *= k


## [orbB] Lumi's scoop takes a heavy piece a bite at a time: up to `max_vol` of its volume. Returns
## the volume taken; when it is the piece's last, the caller removes the piece (collect_piece).
func bite(pid: int, max_vol: float = FLAT_BITE_VOL) -> float:
	_last_bite_whole = false
	if pid < 0 or pid >= piece_alive.size() or piece_alive[pid] == 0:
		return 0.0
	var v: float = piece_vol[pid]
	if v <= max_vol * 1.25:  # the rest goes in one go (no crumbs)
		_last_bite_whole = true
		return v
	piece_vol[pid] = v - max_vol
	var id: int = piece_hex[pid]
	hex_left[id] = maxf(0.0, hex_left[id] - max_vol)
	return max_vol


var _last_bite_whole: bool = false


## Whether the last bite() took what was left of the piece (the caller then removes it).
func is_whole_take(_pid: int, _taken: float) -> bool:
	return _last_bite_whole


func _add_piece(cell: int, d: Vector3, b: Basis, lift: float, ti: int, mid: String, pose: int, vol: float, sc: float, embed: float) -> int:
	var pid: int = piece_pos.size()
	piece_pos.append(Vector3.ZERO)
	piece_type.append(ti)
	piece_model.append(mid)
	piece_pose.append(pose)
	piece_vol.append(vol)
	piece_size.append(size_class(vol))
	piece_hex.append(cell)
	piece_yaw.append(0.0)
	piece_scale.append(sc)
	piece_tilt.append(0.0)
	piece_embed.append(embed)
	piece_alive.append(1)
	piece_lift.append(lift)
	piece_rest.append(0.0)
	piece_model_vol.append(vol)
	piece_xf.append(Transform3D(b, Vector3.ZERO))
	_seat(pid, d)
	return pid


## Puts a piece on the ground (or the lake surface, or its pile) along direction d.
func _seat(pid: int, d: Vector3) -> void:
	var cell: int = piece_hex[pid]
	var base: Vector3 = terrain.ground(d)
	if hex_water[cell] == 1:
		base -= d * SphereWater.BELOW_LAND  # [v1world] floaters ride the lake surface (was the bed, water_drop down)
	var pos: Vector3 = base + d * piece_lift[pid]
	if piece_embed[pid] > 0.0:
		pos += d * piece_rest[pid]
	piece_pos[pid] = pos
	var xf: Transform3D = piece_xf[pid]
	xf.origin = pos
	piece_xf[pid] = xf


## [v6qa] Keep-out added after a cell was made (the hinterland decides its roads and buildings a
## few hundred hexes a frame; a dev spawn or a save loaded right there makes the near cells first):
## every live piece of the cell that now lies in the keep-out moves to a free spot in the cell, or,
## with none, goes as if it was never laid (out of the ledger's total and left alike, so the cell's
## junk fraction holds). Returns [moved pids, dropped pids]; the caller updates the view.
## A cell still being laid (materialize_step) is checked when its last piece is down.
## [v8hex] hidden: optional Callable(world point) -> bool, more spots no piece may lie on (the start
## area's colliders: HexLeftovers.covered); a piece there moves too, and its new spot must pass it.
func relocate_blocked(cell: int, hidden: Callable = Callable()) -> Array:
	var moved := PackedInt32Array()
	var dropped := PackedInt32Array()
	if cell == _mz_cell:
		_mz_recheck = true
		return [moved, dropped]
	if not (keep_out.is_valid() or hidden.is_valid()) or materialized[cell] == 0 or hex_water[cell] == 1:
		return [moved, dropped]
	var bad := func(d: Vector3, lift: float) -> bool:
		return (keep_out.is_valid() and bool(keep_out.call(d))) or (hidden.is_valid() and bool(hidden.call(terrain.ground(d) + d * lift)))
	var ctr: Vector3 = grid.centers[cell]
	var f: Basis = SphereGrid.frame(ctr)
	for pid: int in pieces_in(cell):
		if piece_alive[pid] == 0:
			continue
		var d0: Vector3 = piece_pos[pid].normalized()
		if not ((keep_out.is_valid() and bool(keep_out.call(d0))) or (hidden.is_valid() and bool(hidden.call(piece_pos[pid])))):
			continue
		var lift: float = maxf(piece_lift[pid], 0.05)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value, pid, 6071])
		var d: Vector3 = d0
		var stays: bool = not (bare.is_valid() and bool(bare.call(d0)))
		for t: int in KEEP_OUT_TRIES * 2 if stays else 0:
			var r: float = sqrt(rng.randf()) * hex_size * 0.92
			var a: float = rng.randf() * TAU
			d = into_cell(cell, (ctr + (f.x * cos(a) * r + f.z * sin(a) * r) / grid.radius_m).normalized())  # [v14qa]
			if not bool(bad.call(d, lift)):
				break
		if bool(bad.call(d, lift)):
			piece_alive[pid] = 0
			hex_left[cell] = maxf(0.0, hex_left[cell] - piece_vol[pid])
			hex_total[cell] = maxf(0.001, hex_total[cell] - piece_vol[pid])
			dropped.append(pid)
			continue
		var xf: Transform3D = piece_xf[pid]
		xf.basis = Basis(Quaternion(d0, d)) * xf.basis
		piece_xf[pid] = xf
		piece_embed[pid] = 0.0  # off its heap: on the plain ground
		if _piece_pile.has(pid):
			(_piece_pile[pid] as TrashPiles.Pile).dirty = true
		_seat(pid, d)
		moved.append(pid)
	if not dropped.is_empty():  # out of the cell's list too
		var keep := PackedInt32Array()
		for pid: int in pieces_in(cell):
			if not dropped.has(pid):
				keep.append(pid)
		hex_pieces[cell] = keep
		if not Array(keep).any(func(pid: int) -> bool: return piece_alive[pid] == 1):
			hex_left[cell] = 0.0  # [late works] not a rounding rest: with nothing left to pick up it could never turn clean
	return [moved, dropped]


var _mz_recheck: bool = false  # [v6qa] keep-out grew while the cell in progress was being laid


## A cell's heaps that lost pieces are stacked again: what lay on a piece that went comes down.
## Returns the pieces that moved.
func resettle(cell: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if (hex_piles[cell] as Array).is_empty():
		return out
	_count_piles(cell)
	for p: TrashPiles.Pile in piles_of(cell):
		if p.dirty:
			out.append_array(_restack(p))
	return out


## Whether a heap of the cell waits to be stacked again (pieces went while nobody looked).
func piles_dirty(cell: int) -> bool:
	for shape: Vector4 in hex_piles[cell]:
		var p: TrashPiles.Pile = (_cell_piles.get(cell, {}) as Dictionary).get(shape)
		if p != null and p.dirty:
			return true
	return false


## Makes real heaps of a new cell's heap pieces. Each heap is as wide as its pieces fill
## (data/trash_piles.json "aspect", "pack"), never wider than the ground kept for it; its pieces
## are drawn in toward its middle ("bunch") and stacked, big ones first. Loose pieces that would
## lie under a heap are moved to its foot, so none is hidden inside.
func _build_piles(cell: int, heaps: Array[TrashPiles.Pile], out: PackedInt32Array, lm_at: Vector2, lm_clear: float) -> void:
	if heaps.is_empty():
		return
	var cfg: Dictionary = TrashPiles.data()
	var ctr: Vector3 = grid.centers[cell]
	var f: Basis = SphereGrid.frame(ctr)
	for p: TrashPiles.Pile in heaps:
		var mid := Vector2(p.shape.x, p.shape.y)
		var mine: Array = []
		var vol: float = 0.0
		for pid: int in out:
			if _piece_pile.get(pid) != p or piece_embed[pid] <= 0.0:
				continue
			var dim: Vector2 = _lying_size(pid)
			vol += PI * dim.x * dim.x * dim.y * TrashPiles.PRESS
			mine.append([dim.x * dim.x * dim.y * (0.75 + 0.5 * fposmod(pid * 0.618, 1.0)), pid, dim])
		mine.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
		# Dropped in a narrow heap first; TrashPiles.lay lets them slide out to the width they need.
		var start: float = clampf(pow(3.0 * vol / (float(cfg["aspect"]) * PI), 1.0 / 3.0), 0.4, p.shape.z)
		for e: Array in mine:
			var pid: int = e[1]
			var dim: Vector2 = e[2]
			var rel: Vector3 = piece_pos[pid].normalized() - ctr  # cell_local, with the frame at hand
			var l: Vector2 = Vector2(rel.dot(f.x), rel.dot(f.z)) * grid.radius_m - mid
			var q: float = clampf(l.length() / (p.shape.z * 0.94), 0.0, 1.0)
			p.pids.append(pid)
			p.at.append((l.normalized() if l.length() > 0.001 else Vector2.RIGHT) * pow(q, float(cfg["bunch"])) * start)
			p.foot.append(dim.x)
			p.thick.append(dim.y)
		TrashPiles.lay(p, p.shape.z, float(cfg["repose"]))
		# Heaped junk is the big stuff: the whole stack is drawn larger, pieces and places alike (so
		# it stays a stack), until it fills the ground kept for it. Looks only: volumes stay.
		var grow: float = clampf(p.shape.z * float(cfg.get("fill_room", 1.0)) / maxf(p.reach, 0.1), 1.0, float(cfg.get("piece_scale", 1.0)))
		# A bottle, a can, a pair of boots: everyone knows how big those are, they stay so.
		if grow > 1.001:
			var known: Array = cfg.get("true_size", [])
			var least: float = minf(grow, float(cfg.get("true_scale", grow)))
			for i: int in p.pids.size():
				var pid: int = p.pids[i]
				var by: float = least if known.has(piece_model[pid]) else grow
				p.at[i] *= grow
				p.foot[i] *= by
				p.thick[i] *= by
				piece_scale[pid] *= by
				piece_lift[pid] = (piece_lift[pid] + 0.02) * by - 0.02
				var sxf: Transform3D = piece_xf[pid]
				sxf.basis = sxf.basis.scaled(Vector3.ONE * by)
				piece_xf[pid] = sxf
			p.reach *= grow
			p.half = 0.0  # the height map is laid out again for the larger stack (_restack below)
		for i: int in p.pids.size():
			var to: Vector2 = mid + p.at[i]
			var pid: int = p.pids[i]  # turned to its new spot; _restack below seats it (one ground lookup, not two)
			var d: Vector3 = into_cell(cell, (ctr + (f.x * to.x + f.z * to.y) / grid.radius_m).normalized())
			var xf: Transform3D = piece_xf[pid]
			xf.basis = Basis(Quaternion(piece_pos[pid].normalized(), d)) * xf.basis
			piece_xf[pid] = xf
			piece_pos[pid] = d * piece_pos[pid].length()
	if hex_water[cell] == 0:
		for pid: int in out:
			if piece_embed[pid] > 0.0:
				continue
			var rel: Vector3 = piece_pos[pid].normalized() - ctr
			var at: Vector2 = Vector2(rel.dot(f.x), rel.dot(f.z)) * grid.radius_m
			for p: TrashPiles.Pile in heaps:
				var mid := Vector2(p.shape.x, p.shape.y)
				var l: Vector2 = at - mid
				var lim: float = p.shape.z * 1.8
				if l.length() >= lim or l.length() < 0.001:
					continue
				var to: Vector2 = mid + l.normalized() * (p.reach + (lim - p.reach) * pow(l.length() / lim, float(cfg["skirt_pull"])))
				var d: Vector3 = into_cell(cell, (ctr + (f.x * to.x + f.z * to.y) / grid.radius_m).normalized())
				if (keep_out.is_valid() and bool(keep_out.call(d))) or to.distance_to(lm_at) < lm_clear:
					continue
				var clear: bool = true
				for o: TrashPiles.Pile in heaps:
					clear = clear and (o == p or to.distance_to(Vector2(o.shape.x, o.shape.y)) > o.reach)
				if clear:
					_move_to(pid, d)
					break
	for p: TrashPiles.Pile in heaps:
		_restack(p, true)


## Half the width and the height (m) of a piece as it lies.
func _lying_size(pid: int) -> Vector2:
	var mid: String = piece_model[pid]
	if mid == "" or not AssetLib.has_mesh(mid):
		return Vector2(0.12, 0.12)
	var s: Vector3 = AssetLib.model_aabb(mid).size * piece_scale[pid]
	if piece_pose[pid] != 0:
		return Vector2(0.5 * sqrt(s.x * s.y), s.z)
	return Vector2(0.5 * sqrt(s.x * s.z), s.y)


## A new piece to another spot of its cell, turned with the ground there.
func _move_to(pid: int, d: Vector3) -> void:
	var xf: Transform3D = piece_xf[pid]
	xf.basis = Basis(Quaternion(piece_pos[pid].normalized(), d)) * xf.basis
	piece_xf[pid] = xf
	_seat(pid, d)


## Set by the view: Callable(pile, on) -> each piece's rest height by the meshes it draws, or an
## empty array where it does not draw the heap (SphereJunkView.settle_pile).
var heap_settle: Callable


## A heap set down by its drawn shapes for the first time (HeapSettle): each piece goes `moved` m
## along the ground (cell frame) and lies `rests` high.
func set_down(p: TrashPiles.Pile, moved: PackedVector2Array, rests: PackedFloat32Array) -> void:
	var ctr: Vector3 = grid.centers[p.cell]
	var f: Basis = SphereGrid.frame(ctr)
	var mid := Vector2(p.shape.x, p.shape.y)
	p.reach = 0.0
	for i: int in p.pids.size():
		var pid: int = p.pids[i]
		if piece_alive[pid] == 1 and _piece_pile.get(pid) == p:
			piece_rest[pid] = rests[i]
			if moved[i] != Vector2.ZERO:
				p.at[i] += moved[i]
				var to: Vector2 = mid + p.at[i]
				_move_to(pid, (ctr + (f.x * to.x + f.z * to.y) / grid.radius_m).normalized())
			else:
				_seat(pid, piece_pos[pid].normalized())
		p.reach = maxf(p.reach, p.at[i].length() + p.foot[i])
	p.exact = true
	p.spread = true


## Every heap of the cell stacked again (the view has just shown it: by the drawn shapes now).
func restack_cell(cell: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if (hex_piles[cell] as Array).is_empty():
		return out
	for p: TrashPiles.Pile in piles_of(cell):
		if not p.pids.is_empty():
			out.append_array(_restack(p))
	return out


## Stacks a heap's pieces again (TrashPiles.stack) and seats the ones whose height changed.
## lean: a new heap, its pieces also tip with the side they lie on. Returns the pieces that moved.
func _restack(p: TrashPiles.Pile, lean: bool = false) -> PackedInt32Array:
	var moved := PackedInt32Array()
	p.dirty = false
	p.outline = PackedVector3Array()
	var on := PackedByteArray()
	on.resize(p.pids.size())
	for i: int in p.pids.size():
		var pid: int = p.pids[i]
		on[i] = 1 if piece_alive[pid] == 1 and piece_embed[pid] > 0.0 and _piece_pile.get(pid) == p else 0
	# By the shapes that are drawn where the view shows the heap (HeapSettle), else by discs.
	var rest: PackedFloat32Array = heap_settle.call(p, on) if heap_settle.is_valid() and not lean else PackedFloat32Array()
	p.exact = rest.size() == on.size()
	if not p.exact:
		rest = TrashPiles.stack(p, on)
	var f: Basis = SphereGrid.frame(grid.centers[p.cell])
	for i: int in p.pids.size():
		if on[i] == 0:
			continue
		var pid: int = p.pids[i]
		if lean:
			var g: Vector2 = TrashPiles.rise(p, p.at[i], maxf(p.foot[i], TrashPiles.GRID_M))
			if g.length() > 0.05:
				var up: Vector3 = piece_pos[pid].normalized()
				var axis: Vector3 = up.cross(-(f.x * g.x + f.z * g.y))
				if axis.length() > 0.001:
					var xf: Transform3D = piece_xf[pid]
					xf.basis = Basis(axis.normalized(), minf(atan(g.length()) * 0.6, 0.45)) * xf.basis
					piece_xf[pid] = xf
		elif absf(rest[i] - piece_rest[pid]) < 0.005:
			continue
		piece_rest[pid] = rest[i]
		_seat(pid, piece_pos[pid].normalized())
		moved.append(pid)
	return moved


## Pile height (m) at a world point of a cell: heaps shrink to 30% as the cell is cleaned.
func ground_height(id: int, pos: Vector3) -> float:
	if id < 0 or hex_clean[id] == 1 or (hex_piles[id] as Array).is_empty():
		return 0.0
	var l: Vector2 = cell_local(id, pos)
	var known: Dictionary = _cell_piles.get(id, {})
	var h: float = 0.0
	for shape: Vector4 in hex_piles[id]:
		if known.has(shape):
			h = maxf(h, TrashPiles.height_at(known[shape], l))
		else:  # a plain mound set by hand
			var dd: float = Vector2(l.x - shape.x, l.y - shape.y).length() / shape.z
			if dd < 1.0:
				h = maxf(h, shape.w * sqrt(1.0 - dd * dd) * (0.3 + 0.7 * (1.0 - removed_fraction(id))))
	return h


## The heaps of a cell that still stand in hex_piles.
func piles_of(cell: int) -> Array[TrashPiles.Pile]:
	var out: Array[TrashPiles.Pile] = []
	for shape: Vector4 in hex_piles[cell]:
		var p: TrashPiles.Pile = (_cell_piles.get(cell, {}) as Dictionary).get(shape)
		if p != null:
			out.append(p)
	return out


func pile_of(pid: int) -> TrashPiles.Pile:
	return _piece_pile.get(pid)


func _count_piles(cell: int) -> void:
	var n: Dictionary = {}
	for pid: int in pieces_in(cell):
		if piece_alive[pid] == 1 and _piece_pile.has(pid):
			n[_piece_pile[pid]] = int(n.get(_piece_pile[pid], 0)) + 1
	for p: TrashPiles.Pile in piles_of(cell):
		p.left = 0.0 if hex_clean[cell] == 1 or p.total == 0 else float(n.get(p, 0)) / p.total


## A piece was taken out of a heap: what lay on it comes down. Returns the pieces that moved;
## piece_pos is where they end up.
func loosen(taken: int, _to: Vector3 = Vector3.ZERO) -> PackedInt32Array:
	var p: TrashPiles.Pile = _piece_pile.get(taken)
	if p == null or not (hex_piles[p.cell] as Array).has(p.shape):
		return PackedInt32Array()
	return _restack(p)


## How a heap piece's model is drawn: the same draw as any piece (_pick_model, so a heap holds
## as much small, medium and large junk as before and Lift upgrades open the same share of it),
## then, among the type's models of that size, the bulky ones and the ones the heap's kind names
## (data/trash_piles.json "fill") far more likely: bags, tyres, boxes and sets lying on each other.
## The second pick is keyed by `key` (cell and slot) and keeps the first one's volume, so the main
## draws, what the hex holds and what each piece pays never shift.
func _pick_heap_model(rng: RandomNumberGenerator, models: Array, heap: TrashPiles.Pile, key: int) -> Dictionary:
	var base: Dictionary = _pick_model(rng, models)
	var size: int = size_class(float(base.get("vol", 0.5)))
	var favour: Dictionary = heap.favour()
	var total: float = 0.0
	var w := PackedFloat32Array()
	for m: Dictionary in models:
		var id: String = str(m.get("id", ""))
		if not _bulk.has(id):
			var s: Vector3 = AssetLib.model_aabb(id).size if AssetLib.has_mesh(id) else Vector3.ONE * 0.27
			_bulk[id] = clampf(s.x * s.y * s.z / 0.02, 0.1, 8.0)
		w.append(float(m.get("w", 1.0)) * float(_bulk[id]) * (1.0 + 2.0 * float(favour.get(id, 0.0))) if size_class(float(m.get("vol", 0.5))) == size else 0.0)
		total += w[w.size() - 1]
	if total <= 0.0:
		return base
	var r: float = float(hash(key * 7919 + 13) % 100003) / 100003.0 * total
	for k: int in models.size():
		r -= w[k]
		if r <= 0.0 and w[k] > 0.0:
			var as_base: Dictionary = (models[k] as Dictionary).duplicate()
			as_base["vol"] = base.get("vol", 0.5)  # it counts and pays as the piece drawn first: the ledger never shifts
			return as_base
	return base


var _bulk: Dictionary = {}  # model -> how much room it takes, against a 20 litre piece


## A world point in a cell's own frame (x east, z south, metres along the ground from its centre).
func cell_local(cell: int, pos: Vector3) -> Vector2:
	var ctr: Vector3 = grid.centers[cell]
	var f: Basis = SphereGrid.frame(ctr)
	var d: Vector3 = pos.normalized() - ctr
	return Vector2(d.dot(f.x), d.dot(f.z)) * grid.radius_m


## The surface frame of a pile (origin on the ground at its centre, y = local up).
func pile_transform(cell: int, pile: Vector4) -> Transform3D:
	var ctr: Vector3 = grid.centers[cell]
	var f: Basis = SphereGrid.frame(ctr)
	var d: Vector3 = (ctr + (f.x * pile.x + f.z * pile.y) / grid.radius_m).normalized()
	return Transform3D(SphereGrid.frame(d), terrain.ground(d))


## [v8fix] Keeps junk mounds and wreck landmarks off the ground around p (radius r metres, the
## heap's or wreck's own size added): made cells lose them now (their pieces settle onto the
## ground; a wreck's entry stays in `landmarks` marked "gone"), cells made later never roll them.
## Returns the cells that changed (the view drops their mounds and wreck: piles_changed).
func clear_piles_near(p: Vector3, r: float) -> PackedInt32Array:
	var d: Vector3 = p.normalized()
	for pc: Array in pile_clear:
		if grid.great_circle_m(pc[0], d) < 0.05 and float(pc[1]) >= r:
			return PackedInt32Array()  # this outpost's ground was cleared already (a hub switch builds it again)
	pile_clear.append([d, r])
	var out := PackedInt32Array()
	for c: int in grid.cells_within(d, r + hex_size + 3.0):
		if _cell_landmark.has(c):  # a wreck (covered car, barriers...) standing on that ground goes too
			var lm: Dictionary = landmarks[_cell_landmark[c]]
			if _clear_hit(lm["pos"], float(lm.get("clear", 2.2))):
				_cell_landmark.erase(c)
				lm["gone"] = true
				out.append(c)
		var piles: Array = hex_piles[c]
		if piles.is_empty():
			continue
		var kept: Array = _clear_of(c, piles)
		if kept.size() == piles.size():
			continue
		hex_piles[c] = kept
		for pid: int in pieces_in(c):
			var heap: TrashPiles.Pile = _piece_pile.get(pid)
			if piece_alive[pid] == 1 and piece_embed[pid] > 0.0 and heap != null and not kept.has(heap.shape):
				piece_embed[pid] = 0.0  # its heap went: on the plain ground
				_seat(pid, piece_pos[pid].normalized())
		out.append(c)
	return out


## Whether a disc (centre p, radius r m) reaches into a pile_clear disc.
func _clear_hit(p: Vector3, r: float) -> bool:
	if terrain.on_service_road(p, r):
		return true
	for pc: Array in pile_clear:
		if grid.great_circle_m(p, pc[0]) < float(pc[1]) + r:
			return true
	return false


## The piles of a cell that keep clear of every pile_clear disc.
func _clear_of(cell: int, piles: Array) -> Array:
	if piles.is_empty() or (pile_clear.is_empty() and terrain.service_clear_m <= 0.0):
		return piles
	var kept: Array = []
	for pile: Vector4 in piles:
		var pd: Vector3 = pile_transform(cell, pile).origin.normalized()
		if not _clear_hit(pd, pile.z * 1.1):
			kept.append(pile)
	return kept


func _roll_piles(cell: int) -> Array[TrashPiles.Pile]:
	var ctr: Vector3 = grid.centers[cell]
	var f: Basis = SphereGrid.frame(ctr)
	var lm: Dictionary = landmarks[_cell_landmark[cell]] if _cell_landmark.has(cell) else {}
	var lm_at: Vector2 = cell_local(cell, lm["pos"]) if not lm.is_empty() else Vector2.INF
	var lm_clear: float = float(lm.get("clear", 2.2))
	var free := func(at: Vector2, r: float) -> bool:
		if at.distance_to(lm_at) < r + lm_clear:
			return false
		if _clear_hit((ctr + (f.x * at.x + f.z * at.y) / grid.radius_m).normalized(), r):
			return false
		if keep_out.is_valid():
			for k: int in 17:
				var q: Vector2 = at + (Vector2.ZERO if k == 0 else Vector2.from_angle(k * TAU / 8.0) * r * (1.0 if k > 8 else 0.55))
				if bool(keep_out.call((ctr + (f.x * q.x + f.z * q.y) / grid.radius_m).normalized())):
					return false
		return true
	var out: Array[TrashPiles.Pile] = TrashPiles.roll(cell, seed_value, hex_size * 0.86, small_only.has(cell), free)
	var by_shape: Dictionary = {}
	for p: TrashPiles.Pile in out:
		p.id = all_piles.size()
		all_piles.append(p)
		by_shape[p.shape] = p
	_cell_piles[cell] = by_shape
	return out


# --- [orbB] Landmarks --------------------------------------------------------------------------

func _roll_landmark(cell: int) -> void:
	if landmark_defs.is_empty() or small_only.has(cell):  # [v8hex] no wrecks in the start area
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, cell, 7])
	var roll: float = rng.randf()
	for d: Dictionary in landmark_defs:
		roll -= float(d.get("count", 1)) / FLAT_DISTRICT_HEXES
		if roll > 0.0:
			continue
		var ctr: Vector3 = grid.centers[cell]
		var f: Basis = SphereGrid.frame(ctr)
		var off := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)) * hex_size * 0.4
		var dir: Vector3 = (ctr + (f.x * off.x + f.z * off.y) / grid.radius_m).normalized()
		var yaw: float = rng.randf() * TAU
		var model: String = str(d["id"])
		# F211: a first visit after a remote clear must reproduce the same
		# scenery roll. Never reroll a removed stove into another object.
		if not cells.is_dirty(cell) and Economy.landmark_is_junk(model):
			return
		if model in ["covered_car", "concrete_road_barrier", "concrete_road_barrier_02"]:
			yaw = (PI * 0.5 if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.25, 0.25)
		var lf: Basis = SphereGrid.frame(dir)
		var clear: float = 2.2
		if AssetLib.has_model(model):
			var bb: AABB = AssetLib.model_aabb(model)
			clear = maxf(bb.size.x, bb.size.z) * 0.5 + 0.5
		if _clear_hit(dir, clear):
			return  # [v8fix] no wreck on an outpost's ground (clear_piles_near)
		_cell_landmark[cell] = landmarks.size()
		landmarks.append({"model": model, "pos": terrain.ground(dir), "yaw": yaw, "hex": cell, "clear": clear,
			"basis": Basis(lf.y, yaw) * lf, "junk": Economy.landmark_is_junk(model)})
		return


# --- [orbB] Floating junk ----------------------------------------------------------------------

func _materialize_floating(cell: int) -> PackedInt32Array:
	if not _float_begin(cell):
		return _mz_done
	return _float_run(0)


## [v5load] A lake cell's floating junk through the same stepper as land cells (_mz_run).
func _float_begin(cell: int) -> bool:
	var out := PackedInt32Array()
	_mz_done = out
	if not water_dirty(cell):
		return false
	var by_id: Dictionary = {}
	for i: int in Economy.junk_ids.size():
		by_id[Economy.junk_ids[i]] = i
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, cell, 913])
	var left: float = cells.junk[cell]
	materialized[cell] = 0  # until its pieces are all laid
	_mz_cell = cell
	_mz = {"float": true, "rng": rng, "left": left, "count": int(round(FLOAT_PIECES * float_mult * left)), "by_id": by_id,
		"vol_sum": 0.0, "k": 0, "out": out}
	return true


func _float_run(budget_us: int) -> PackedInt32Array:
	var t0: int = Time.get_ticks_usec()
	var cell: int = _mz_cell
	var rng: RandomNumberGenerator = _mz["rng"]
	var left: float = _mz["left"]
	var count: int = _mz["count"]
	var by_id: Dictionary = _mz["by_id"]
	var vol_sum: float = _mz["vol_sum"]
	var out: PackedInt32Array = _mz["out"]
	var ctr: Vector3 = grid.centers[cell]
	var f: Basis = SphereGrid.frame(ctr)
	var k: int = int(_mz["k"]) - 1
	var k0: int = k
	while k + 1 < count:
		k += 1
		if (k & 3) == 0 and BuildBudget.slice_over(t0, budget_us, k - k0):
			_mz["k"] = k
			_mz["vol_sum"] = vol_sum
			_mz["out"] = out
			return out
		var r: float = sqrt(rng.randf()) * hex_size * 0.92
		var a: float = rng.randf() * TAU
		var d: Vector3 = into_cell(cell, (ctr + (f.x * cos(a) + f.z * sin(a)) * (r / grid.radius_m)).normalized())  # [v14qa]
		if keep_out.is_valid() and bool(keep_out.call(d)):
			d = _float_off(cell, d, k)
		var fl: Array = FLOATERS[rng.randi() % FLOATERS.size()]
		if fl[1] == "old_tyre" and (small_only.has(cell) or lift1_only.has(cell)):  # [v2feel] no heavy floaters at the start
			fl = FLOATERS[0]
		var tyre: bool = fl[1] == "old_tyre"
		var vol: float = 2.5 if tyre else 0.6 * rng.randf_range(0.8, 1.3)
		var sc: float = rng.randf_range(0.9, 1.1)
		var lie: bool = fl[1] in LYING_FLOATERS
		var lf: Basis = SphereGrid.frame(d)
		var b := Basis(lf.y, rng.randf() * TAU) * lf
		if lie:
			b = Basis(b.x, PI * 0.5) * b
		b = Basis(b.z, rng.randf_range(-0.3, 0.3)) * b
		b = b.scaled(Vector3.ONE * sc)
		var pid: int = _add_piece(cell, d, b, -0.06, int(by_id.get(fl[0], 0)), str(fl[1]), 1 if lie else 0, vol, sc, 0.0)
		out.append(pid)
		vol_sum += vol
	hex_pieces[cell] = out
	_scale_cell(out, vol_sum, FLAT_LAKE_VOL * float_mult * left)
	hex_left[cell] = FLAT_LAKE_VOL * float_mult * left
	hex_total[cell] = FLAT_LAKE_VOL * float_mult
	materialized[cell] = 1
	_mz_cell = -1
	_mz = {}
	_mz_done = out
	_lay_catch_up(cell, left)  # [opus O040]
	return out


## Another spot in its cell for a floater that came down where something stands in the water (YardKeepOut).
## Its own dice: every other piece lies as it always did. With no free spot it stays: a lake has no other
## ground to put it on, and a cell that lost its last piece here could never be cleaned.
func _float_off(cell: int, d: Vector3, k: int) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, cell, k, 6073])
	var ctr: Vector3 = grid.centers[cell]
	var f: Basis = SphereGrid.frame(ctr)
	for t: int in KEEP_OUT_TRIES * 2:
		var r: float = sqrt(rng.randf()) * hex_size * 0.92
		var a: float = rng.randf() * TAU
		var to: Vector3 = into_cell(cell, (ctr + (f.x * cos(a) + f.z * sin(a)) * (r / grid.radius_m)).normalized())
		if not bool(keep_out.call(to)):
			return to
	return d


## [opus O040] A cell laid across frames (materialize_step) reads as not made until its last piece,
## so a crew (SphereWork.write_cell, OrbitCrews.work_cell) or the green reach (SiteManager.grow)
## that worked it meanwhile wrote SphereCells and the ledger only. The pieces were drawn from the
## junk read at _mz_begin (`left`): take them down to what the cells hold now, so a finished cell
## shows no junk and partial work does not grow back.
func _lay_catch_up(cell: int, left: float) -> void:
	var now: float = cells.junk[cell] if cell_dirty(cell) else 0.0
	if now >= left - 0.0001:
		return
	reduce_to(cell, now)
	if not cell_dirty(cell):
		sweep_cell(cell)
		if hex_clean[cell] == 0:
			hex_clean[cell] = 1
			if hex_hub[cell] == 0 and hex_water[cell] == 0:
				cleaned_count += 1
		clear_junk_landmark(cell)


# --- [orbB] Locked cells -----------------------------------------------------------------------

func unlock(cell: int) -> void:
	locked.erase(cell)


# --- [orbB] Persistence (inside GameState.orbit; the cells' junk lives in SphereCells) --------

func to_dict() -> Dictionary:
	var found := PackedInt32Array(_found_keys.keys())
	found.sort()
	var out: Dictionary = {"seed": seed_value, "parts_found": _b64(found), "unlocked": _b64(PackedInt32Array(_unlocked_keys()))}
	var taken: Dictionary = _taken_slots()
	if not taken.is_empty():
		out["taken"] = taken
	return out


## [o167] Part-cleared made cells: which slots are gone ("cell" -> base64 bitmask, one bit per slot).
## Without it a revisit lays the cell's first slots as gone and the pieces Lumi took from one side
## come back there. Cells laid whole-cell gone or never touched are not written.
func _taken_slots() -> Dictionary:
	var out: Dictionary = {}
	var c := -1
	while true:  # only the made cells: walking all 655,000 of Anvil took 20 ms of every save
		c = materialized.find(1, c + 1)
		if c < 0:
			break
		if hex_clean[c] == 1 or hex_water[c] == 1:
			continue
		var ps: PackedInt32Array = hex_pieces[c]
		if ps.is_empty():
			continue
		var bits := PackedByteArray()
		bits.resize((ps.size() + 7) / 8)
		var any: bool = false
		for k: int in ps.size():
			if piece_alive[ps[k]] == 0:
				bits[k >> 3] |= 1 << (k & 7)
				any = true
		if any:
			out[str(c)] = Marshalls.raw_to_base64(bits)
	for k: Variant in _saved_taken:  # saved but not made this session: keep as loaded
		if not out.has(str(k)) and materialized[int(k)] == 0 and cell_dirty(int(k)):
			out[str(k)] = _saved_taken[k]
	return out


static func _b64(a: PackedInt32Array) -> String:
	return Marshalls.raw_to_base64(a.to_byte_array()) if not a.is_empty() else ""


## Applies saved found parts and unlocked cells (before or after cells materialize).
func apply_dict(d: Dictionary) -> bool:
	if int(d.get("seed", seed_value)) != seed_value:
		return false
	_found_keys.clear()
	for k: int in Marshalls.base64_to_raw(str(d.get("parts_found", ""))).to_int32_array():
		_found_keys[k] = true
	_saved_taken.clear()
	var tk: Variant = d.get("taken", {})
	if tk is Dictionary:
		for c: Variant in tk:
			_saved_taken[int(c)] = str(tk[c])
	_saved_unlocked.clear()
	for c: int in Marshalls.base64_to_raw(str(d.get("unlocked", ""))).to_int32_array():
		_saved_unlocked[c] = true
		locked.erase(c)
	return true



## Cells of a locked biome that were unlocked (saved, so they stay open).
func _unlocked_keys() -> Array:
	var out: Array = _saved_unlocked.keys()
	if locked_biomes.is_empty():
		return out
	for c: int in grid.cell_count():
		if materialized[c] == 1 and locked_biomes.has(int(cells.biome[c])) and not locked.has(c) and not _saved_unlocked.has(c):
			out.append(c)
	return out


func _lifts(mid: String) -> Array:
	if not _lift_cache.has(mid):
		var l: Array = [0.0, 0.0]
		if mid != "" and AssetLib.has_mesh(mid):  # [planet-looks] procedural models too
			var bb: AABB = AssetLib.model_aabb(mid)
			l = [-bb.position.y, bb.size.z * 0.5]
		_lift_cache[mid] = l
	return _lift_cache[mid]


func _pick_type(rng: RandomNumberGenerator) -> int:
	var r: float = rng.randf() * _type_wsum
	for i: int in _type_w.size():
		r -= _type_w[i]
		if r <= 0.0:
			return i
	return _type_w.size() - 1


## Robots or crews took junk off a materialized cell: remove pieces down to `left` (0..1).
## Returns the removed piece ids (the view hides them).
func reduce_to(cell: int, left: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	if materialized[cell] == 0:
		return out
	_defer_leftover = true
	for pid: int in pieces_in(cell):
		if removed_fraction(cell) >= 1.0 - left - 0.001:
			break
		if piece_alive[pid] == 1:
			remove_piece(pid)
			out.append(pid)
	_defer_leftover = false
	if not out.is_empty() and hex_clean[cell] == 0 and _leftover_flip(cell):
		sweep_cell(cell)
		clear_junk_landmark(cell)
	return out


## Pieces in cells already removed while the cell was not materialized never existed; a cell
## whose numbers say clean but whose ledger says otherwise is settled here.
func settle(cell: int) -> void:
	if materialized[cell] == 0:
		hex_left[cell] = cells.junk[cell] if cell_dirty(cell) else 0.0
		hex_total[cell] = 1.0
	if not cell_dirty(cell) and hex_clean[cell] == 0:  # [orbB] lakes too
		hex_clean[cell] = 1
		if counts_hex(cell):  # [opus O038] but only land counts
			cleaned_count += 1
	if hex_clean[cell] == 1:
		clear_junk_landmark(cell)


func find_scoop_target(origin: Vector3, forward: Vector3, reach: float, width: float) -> int:
	return find_scoop_target_sized(origin, forward, reach, width, 99)


## [orbB] The scoop zone, skipping pieces above a size class (Pace's lift strength).
func find_scoop_target_sized(origin: Vector3, forward: Vector3, reach: float, width: float, max_size: int, material: int = -1) -> int:
	var u: Vector3 = origin.normalized()
	var fwd: Vector3 = (forward - u * forward.dot(u)).normalized()
	var right: Vector3 = fwd.cross(u)
	var best: int = -1
	var best_d: float = INF
	var near: Dictionary = {}
	for o: Vector3 in [Vector3.ZERO, fwd * reach, fwd * reach * 0.5 + right * width, fwd * reach * 0.5 - right * width]:
		near[hex_at(origin + o)] = true
	# [v9b] A piece can lie a little over its hex's border (piles, the tidy pass, the magnet arm):
	# then none of the probe points fell in its hex and the scoop never saw it, so a hex stuck at
	# 58% with the piece right in front of Lumi. The ring round the scoop's hex covers it.
	for hid: int in hexes_near(origin, 1):
		near[hid] = true
	for hid: int in near:
		if locked.has(hid):
			continue
		for pid: int in pieces_in(hid):
			if piece_alive[pid] == 0 or (material >= 0 and piece_type[pid] != material):
				continue
			var d: Vector3 = piece_pos[pid] - origin
			var z: float = d.dot(fwd)
			if z < -0.3 or z > reach:
				continue
			if absf(d.dot(u)) > 2.5:
				continue
			var x: float = absf(d.dot(right))
			if x > width * 0.5 + maxf(z, 0.0) * 0.25:
				continue
			var dist: float = z * z + x * x * 1.5
			if dist < best_d and (max_size >= 99 or piece_size[pid] <= max_size):
				best_d = dist
				best = pid
	return best


func pieces_within(pos: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var r2: float = r * r
	for hid: int in hexes_near(pos, 1 + int(r / hex_size)):
		if locked.has(hid):
			continue
		for pid: int in pieces_in(hid):
			if piece_alive[pid] == 1 and piece_pos[pid].distance_squared_to(pos) <= r2:
				out.append(pid)
	return out


func nearest_alive(pos: Vector3) -> int:
	var best: int = -1
	var best_d: float = INF
	for ring: int in range(1, 8):
		for hid: int in hexes_near(pos, ring):
			if locked.has(hid):  # [orbB]
				continue
			for pid: int in pieces_in(hid):
				if piece_alive[pid] == 0:
					continue
				var d: float = piece_pos[pid].distance_squared_to(pos)
				if d < best_d:
					best_d = d
					best = pid
		if best >= 0:
			return best
	return best

