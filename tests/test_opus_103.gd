extends GutTest
## O103: accept a request for a material category, exhaust that category on a real
## SphereField and check what the Requests board does: is the request still completable,
## can it be cancelled, is its progress kept, and does it block the drive card?
##
## Production calls: SphereField (materialize, bite, remove_piece, check_clean, reduce_to,
## hex_swept), Compartment, Economy.evaluate_cube, WorldEvents._on_cube_made, Contracts
## (make_offer, accept_slot, step, live_value, count_of, new_offer, decline, claim),
## LaunchJobs.board_job, GameState.to_dict/from_dict. Fixture: a level-5 globe with junk in a
## handful of cells and a test-side "Lumi" that takes only metal (as a Glim-sorted scoop
## does) and presses every load as soon as it holds one bite (the smallest legal bale).
## Seeds: grid/terrain/field 4471 (as tests/test_sphere_field.gd), board rng 103.

const LaunchJobs := preload("res://story/launch_jobs.gd")
const SEED := 4471
const CAPACITY := 12.0  # data/patch.json capacity, no upgrades
const DIRTY := 8  # cells with junk in the fixture


class Yard extends Node:
	var field: HexField

var _save: Dictionary
var _auto: bool
var _grid: SphereGrid
var _field: SphereField
var _cells_dirty: Array[int] = []
var _metal: int
var _swept_metal_vol: float = 0.0
var _events: WorldEvents
var _board: Contracts


func before_each() -> void:
	_save = GameState.to_dict()
	_auto = Contracts.auto_accept
	GameState.new_game()
	GameState.flags["requests_unlocked"] = true
	GameState.flags["bench_tier"] = 4
	GameState.flags["has_baler"] = true
	Contracts.auto_accept = true
	_metal = Economy.junk_ids.find("metal")
	_grid = SphereGrid.for_hex_size(5, 10.0)
	var terrain := SphereTerrain.new(_grid, SEED)
	var cells := SphereCells.new(_grid.cell_count())
	_cells_dirty.clear()
	var start: int = _grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	_cells_dirty.append(start)
	for n: int in _grid.neighbors(start):
		if _cells_dirty.size() < DIRTY:
			_cells_dirty.append(n)
	cells.junk.fill(0.0)  # SphereCells starts every cell dirty
	for c: int in _cells_dirty:
		cells.junk[c] = 1.0
	_field = SphereField.new(_grid, terrain, cells, SEED)
	_swept_metal_vol = 0.0
	_field.hex_swept.connect(func(_cell: int, pids: PackedInt32Array) -> void:
		for p: int in pids:
			if _field.piece_type[p] == _metal:
				_swept_metal_vol += _field.piece_vol[p])
	_events = autofree(WorldEvents.new())
	EventBus.cube_made.connect(_events._on_cube_made)
	_board = autofree(Contracts.new())
	_board.rng.seed = 103
	var yard: Yard = autofree(Yard.new())
	yard.field = _field
	_board.world = yard


func after_each() -> void:
	if EventBus.cube_made.is_connected(_events._on_cube_made):
		EventBus.cube_made.disconnect(_events._on_cube_made)
	Contracts.auto_accept = _auto
	GameState.from_dict(_save)


# --- Independent ledger --------------------------------------------------------------------------

## Alive metal volume in made cells, counted straight from the piece arrays.
func _metal_alive_vol(only: Array = []) -> float:
	var v := 0.0
	for p: int in _field.piece_alive.size():
		if _field.piece_alive[p] == 1 and _field.piece_type[p] == _metal:
			if only.is_empty() or _field.piece_hex[p] in only:
				v += _field.piece_vol[p]
	return v


func _metal_alive_pieces(only: Array = []) -> int:
	var n := 0
	for p: int in _field.piece_alive.size():
		if _field.piece_alive[p] == 1 and _field.piece_type[p] == _metal and (only.is_empty() or _field.piece_hex[p] in only):
			n += 1
	return n


## Upper bound on further metal bales: every bite of every alive metal piece pressed alone.
func _metal_bites_left() -> int:
	var n := 0
	for p: int in _field.piece_alive.size():
		if _field.piece_alive[p] == 1 and _field.piece_type[p] == _metal:
			var v: float = _field.piece_vol[p]
			n += 1 if v <= SphereField.FLAT_BITE_VOL * 1.25 else int(ceil(v / SphereField.FLAT_BITE_VOL))
	return n


func _dirty_unmade() -> Array[int]:
	var out: Array[int] = []
	for c: int in _cells_dirty:
		if _field.materialized[c] == 0 and _field.hex_clean[c] == 0:
			out.append(c)
	return out


# --- Test-side Lumi (production calls in the order Patch._take_piece / SliceOrbit use them) ----

## One take of a metal piece (bite, then remove if whole, else check_clean). Returns volume.
func _take(pid: int) -> float:
	var vol := _field.bite(pid, SphereField.FLAT_BITE_VOL)
	if _field.is_whole_take(pid, vol):
		_field.remove_piece(pid)
	else:
		_field.check_clean(_field.piece_hex[pid])
	return vol


## Press one bale from one metal bite (the smallest load Lumi can press). Returns false when
## no alive metal piece is left in the given cells.
func _press_one_metal_bale(cells: Array) -> bool:
	for p: int in _field.piece_alive.size():
		if _field.piece_alive[p] == 1 and _field.piece_type[p] == _metal and _field.piece_hex[p] in cells:
			var comp := Compartment.new()
			comp.add("metal", _take(p))
			var info := Economy.evaluate_cube(comp.take_all(), CAPACITY)
			assert_eq(str(info["dominant"]), "metal")
			EventBus.cube_made.emit(info)
			return true
	return false


func _accept(tpl: String, tier: int = 0) -> Dictionary:
	var slot := Contracts.make_offer(Contracts.template(tpl), tier)
	Contracts.accept_slot(slot, _board.live_value(slot))
	return slot


func _progress(slot: Dictionary) -> float:
	return Contracts.count_of(slot, _board.live_value(slot))


# --- Cases ---------------------------------------------------------------------------------------

## Lumi presses two metal bales in the explored region, then crews clear that region
## (reduce_to, the robot path), so metal there is exhausted with the request part done. The
## unmade dirty cells are a remaining legal source: the request completes and pays, with no
## reset of its progress.
func test_region_exhausted_keeps_progress_and_a_legal_source_remains() -> void:
	var region: Array = [_cells_dirty[0], _cells_dirty[1]]
	for c: int in region:
		_field.materialize(c)
	var job := _accept("metal_bales")
	Contracts.slots().append_array([job, Contracts.wait_slot(1e9), Contracts.wait_slot(1e9)])
	var n := int(job.n)
	for k: int in 2:
		assert_true(_press_one_metal_bale(region))
	for c: int in region:
		_field.reduce_to(c, 0.0)
		_field.force_clean(c)
	gut.p("O103 region: n=%d, pressed 2, metal alive in region after crews %.2f vol (%d pieces)" % [n, _metal_alive_vol(region), _metal_alive_pieces(region)])
	assert_eq(_metal_alive_pieces(region), 0, "independent count: no metal left in the region")
	assert_eq(int(GameState.stats.get("ev_metal_bales", 0)), 2, "one stat per metal bale, crews add none")
	var got := _progress(job)
	assert_eq(got, 2.0)
	var base_before: float = job.base
	Contracts.step(Contracts.state(), 3600.0, _board.live_value, _board.new_offer)
	assert_eq(str(job.state), "active", "unfinished request stays open after an hour")
	assert_eq(float(job.base), base_before, "base untouched: progress not reset")
	assert_eq(_progress(job), got, "progress kept")
	# Remaining legal source: the unmade dirty cells.
	var rest := _dirty_unmade()
	assert_gt(rest.size(), 0)
	for c: int in rest:
		_field.materialize(c)
	var bound := _metal_bites_left()
	gut.p("O103 region: %d unmade dirty cells hold %d metal pieces, <= %d metal bites" % [rest.size(), _metal_alive_pieces(rest), bound])
	assert_gte(bound, n - int(got), "the rest of the planet holds enough metal to finish")
	var more := 0
	while _progress(job) < n and _press_one_metal_bale(rest):
		more += 1
	assert_eq(more, n - 2)
	Contracts.step(Contracts.state(), 0.5, _board.live_value, _board.new_offer)
	assert_eq(str(job.state), "done", "completes from the remaining source without a reset")
	var parts_before := GameState.get_currency("parts").to_float()
	var paid := _board.claim(0)
	assert_eq(paid, float(job.parts))
	assert_almost_eq(GameState.get_currency("parts").to_float() - parts_before, paid, 0.001)
	assert_eq(Contracts.done_total(), 1)


## Exhaust every junk category on the whole fixture planet with a metal request, a scoop
## request (cubes) and a clean-hexes request active. No source remains; the board never
## fails, swaps or cancels them, the progress is kept and the drive card keeps pointing
## to the impossible cube request.
func test_full_exhaustion_strands_requests_with_no_cancel() -> void:
	var metal := _accept("metal_bales")
	var scoop := _accept("scoop")
	var hexes := _accept("clean_hexes")
	Contracts.slots().append_array([metal, scoop, hexes])
	# Some progress first: one metal bale, a few scoops, one clean hex.
	_field.materialize(_cells_dirty[0])
	assert_true(_press_one_metal_bale([_cells_dirty[0]]))
	GameState.inc_stat("junk_scooped", 7)
	# Crews clean everything (reduce_to + settle, the robot path), Lumi's hex counts once.
	for c: int in _cells_dirty:
		if _field.materialized[c] == 0:
			_field.materialize(c)
		_field.reduce_to(c, 0.0)
		_field.force_clean(c)
	GameState.inc_stat("hexes_cleaned", 1)
	assert_eq(_metal_alive_pieces(), 0, "independent count: no metal piece alive")
	assert_eq(_metal_bites_left(), 0)
	var alive := 0
	for p: int in _field.piece_alive.size():
		alive += _field.piece_alive[p]
	assert_eq(alive, 0, "no junk of any category alive")
	assert_eq(_dirty_unmade().size(), 0, "no unmade dirty cell: no hidden source")
	var dirty_anywhere := 0
	for c: int in _field.hex_count():
		dirty_anywhere += 1 if _field.hex_clean[c] == 0 and _field.hex_hub[c] == 0 else 0
	assert_eq(dirty_anywhere, 0, "independent scan: no dirty cell on the whole globe")
	assert_eq(_field.cleaned_count, _field.junk_hex_count, "production counter agrees: 100% clean")
	var progress_before := [_progress(metal), _progress(scoop), _progress(hexes)]
	gut.p("O103 full: progress %s of n %s" % [progress_before, [metal.n, scoop.n, hexes.n]])
	assert_lt(progress_before[0], float(metal.n))
	assert_lt(progress_before[1], float(scoop.n))
	assert_lt(progress_before[2], float(hexes.n))
	# A long time passes with the board live (the real step, 1000 x 1 h).
	var events: Array = []
	for k: int in 1000:
		events.append_array(Contracts.step(Contracts.state(), 3600.0, _board.live_value, _board.new_offer))
	assert_eq(events.size(), 0, "no failed / offer / done events in 1000 h: nothing ever replaces the slots")
	for s: Dictionary in [metal, scoop, hexes]:
		assert_eq(str(s.state), "active", "%s stays active forever" % s.tpl)
	assert_eq([_progress(metal), _progress(scoop), _progress(hexes)], progress_before, "progress kept")
	assert_eq(Contracts.done_total(), 0, "reward track frozen")
	# Save round trip keeps the stranded state and its progress exactly.
	var d := GameState.to_dict()
	GameState.from_dict(d)
	var after: Array = Contracts.slots()
	assert_eq(after.size(), 3)
	for i: int in 3:
		assert_eq(str(after[i].state), "active")
		assert_eq(Contracts.count_of(after[i], _board.live_value(after[i])), progress_before[i])
	# The drive card (Objectives._drive_work -> LaunchJobs.board_job(..., "cubes")) still
	# names the impossible scoop request instead of "Sell full bales".
	var card: Dictionary = LaunchJobs.board_job(_board, true, "cubes")
	gut.p("O103 full: drive card job %s" % card)
	assert_eq(str(card.get("cue", "")), "request", "drive card points at a request no junk can finish")
	# The Parts path skips unfinished requests (no false hint there).
	assert_true(LaunchJobs.board_job(_board, true, "parts").is_empty())


## Contracts.decline() is the only cancel. It works on an active slot (progress on that slot is
## dropped by design, nothing global resets), but no production code calls it.
func test_decline_is_the_only_cancel_and_nothing_calls_it() -> void:
	var metal := _accept("metal_bales")
	Contracts.slots().append_array([metal, Contracts.wait_slot(1e9), Contracts.wait_slot(1e9)])
	GameState.inc_stat("ev_metal_bales", 2)
	GameState.inc_stat("contracts_done", 0)
	var stats_before := GameState.stats.duplicate(true)
	_board.decline(0)
	assert_eq(str(Contracts.slots()[0].state), "wait")
	assert_eq(GameState.stats.get("ev_metal_bales"), stats_before.get("ev_metal_bales"), "lifetime stat untouched")
	assert_eq(Contracts.done_total(), 0)
	Contracts.step(Contracts.state(), 91.0, _board.live_value, _board.new_offer)
	assert_eq(str(Contracts.slots()[0].state), "active", "a new request posts and auto-starts after the cooldown")
	var callers := _callers("decline(", ["res://tests", "res://addons", "res://tools", "res://.godot"])
	gut.p("O103 decline callers outside tests/tools: %s" % [callers])
	assert_eq(callers, ["res://systems/contracts.gd: func decline(i: int) -> void:"], "decline() has no caller in the game")


## Before [ui2] auto-accept, an unfinishable request failed on its timer and the slot recycled.
## Auto-accept removed that timer, and with it the only automatic recovery.
func test_legacy_timer_was_the_recovery() -> void:
	Contracts.auto_accept = false
	var metal := _accept("metal_bales")
	Contracts.slots().append_array([metal, Contracts.wait_slot(1e9), Contracts.wait_slot(1e9)])
	var ev := Contracts.step(Contracts.state(), float(metal.time_s) + 1.0, _board.live_value, _board.new_offer)
	assert_eq(ev.size(), 1)
	assert_eq(str(ev[0].kind), "failed")
	assert_eq(str(Contracts.slots()[0].state), "wait")


func _callers(needle: String, skip: Array) -> Array:
	var out: Array = []
	var stack: Array[String] = ["res://"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		var skip_it := false
		for s: String in skip:
			if dir.begins_with(s):
				skip_it = true
		if skip_it:
			continue
		var da := DirAccess.open(dir)
		if da == null:
			continue
		for sub: String in da.get_directories():
			stack.append(dir.path_join(sub))
		for f: String in da.get_files():
			if not f.ends_with(".gd"):
				continue
			var path := dir.path_join(f)
			var text := FileAccess.get_file_as_string(path)
			for line: String in text.split("\n"):
				if line.contains(needle) and not line.strip_edges().begins_with("#"):
					out.append("%s: %s" % [path, line.strip_edges()])
	return out
