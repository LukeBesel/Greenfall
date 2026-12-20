extends RefCounted
## O038 race driver (loaded at runtime by tools/opus/o038/probe.gd, after the autoloads exist).
## In ONE frame (no await between them) it finishes the same cell or neighbouring cells through the
## three production write paths, in a seeded random order:
##   lumi  - Patch._take_piece (bite -> SliceOrbit.collect_piece / piece_bitten -> on_hex_clean)
##   crew  - SphereCrew.work_cell (SphereWork.write_cell; cell_cleaned -> OrbitCrews -> on_hex_clean)
##   away  - SphereWork.take_units (the unloaded catch-up's write path; never pays a hex bonus)
## on land and water, materialized (pieces) and unmaterialized (numbers only) cells. After the
## frame it checks independent ledgers (own recounts from the packed arrays; never the counter it
## checks), then at the end saves through SaveManager and rebuilds cells and field from the file.

var so: Node
var g: Node
var field: SphereField
var cells: SphereCells
var grid: SphereGrid
var crew: Node
var patch: Node
var sm: Node
var rng := RandomNumberGenerator.new()
var hits: Dictionary = {}       # hid -> hex_cleaned emits (whole run)
var fails: int = 0
var notes: Dictionary = {}      # defect kind -> count
var first_trace: Dictionary = {} # defect kind -> first trace line
var tracked: Dictionary = {}    # cells any trial touched
var away_clean: Dictionary = {} # cells the away path turned clean (pay by design: fleet cubes, no hex bonus)
var trial_log: Array = []
var bonus_expected: float = 0.0
var cubes0: float = 0.0
var hexes0: int = 0
var paid0: int = 0
var water_n: int = 0
var land_n: int = 0
var robots_on: bool = false


func _init(p_so: Node) -> void:
	so = p_so
	g = so.get("globe")
	field = g.get("field")
	cells = g.get("cells")
	grid = g.get("grid")
	crew = (so.get("crews") as Node).get("crew")
	patch = (so.get("w") as Node).get("patch")
	sm = g.get("site_manager")


func _fail(kind: String, line: String) -> void:
	fails += 1
	notes[kind] = int(notes.get(kind, 0)) + 1
	if not first_trace.has(kind):
		first_trace[kind] = line
		print("[o038] FAIL %s: %s" % [kind, line])


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


# --- the three write paths ---------------------------------------------------------------------

func _alive(c: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for p: int in field.pieces_in(c):
		if field.piece_alive[p] == 1:
			out.append(p)
	return out


## Lumi takes pieces of c (production Patch._take_piece) until it is clean or `to` removed.
func lumi(c: int, to: float = 2.0) -> String:
	var n: int = 0
	for guard: int in 4000:
		if field.hex_clean[c] == 1 or field.removed_fraction(c) >= to:
			break
		var a := _alive(c)
		if a.is_empty():
			break
		patch.call("_take_piece", a[0])
		n += 1
	return "lumi(%d)x%d" % [c, n]


func crew_work(c: int, left: float) -> String:
	crew.call("work_cell", c, left)
	return "crew(%d,%.2f)" % [c, left]


## The unloaded simulation proper: OrbitCrews.catch_up (SphereWork.catch_up over every hub's
## region with the crew's real robots), as RemoteProgress.arrive runs it on landing.
func catch_up(play_s: float) -> String:
	var hub: int = int(crew.get("hub_cell"))
	var region: PackedInt32Array = grid.cells_around(hub, int(crew.get("rings")) + 2)
	var before := _snap(Array(region))
	var r: Dictionary = (so.get("crews") as Node).call("catch_up", play_s)
	var n := 0
	for c: int in before:
		if before[c] and not SphereWork._dirty(cells, c):
			away_clean[c] = true
			n += 1
	return "catch_up(%.0fs)->cells=%d cubes=%.1f turned_clean=%d" % [play_s, int(r.get("cells", 0)), float(r.get("cubes", 0.0)), n]


func away(list: PackedInt32Array, units: float) -> String:
	var r: Dictionary = SphereWork.take_units(cells, field, list, units)
	for c: int in r["touched"]:
		if not SphereWork._dirty(cells, c):
			away_clean[c] = true
	return "away(%s,%.1f)->%d" % [str(list), units, int(r["cells"])]


# --- cell pickers ------------------------------------------------------------------------------

var _land_pool: Array = []
var _water_pool: Array = []
var _far_pool: Array = []


func _pools() -> void:
	var start: int = grid.cell_at(patch.global_position)
	for c: int in grid.cells_around(start, 30):
		if tracked.has(c) or field.hex_hub[c] == 1:
			continue
		if cells.state[c] == 5:
			if cells.junk[c] > SphereCells.CLEAN_LEFT:
				_water_pool.append(c)
		elif cells.is_dirty(c):
			if field.materialized[c] == 1 or grid.distance_m(c, start) < 90.0:
				_land_pool.append(c)  # made now, or laid on demand (SphereField.materialize)
			elif field.materialized[c] == 0:
				_far_pool.append(c)
	print("[o038] pools from cell %d: land(made)=%d far(numbers)=%d water=%d" % [start, _land_pool.size(), _far_pool.size(), _water_pool.size()])


func _take(pool: Array, made: bool) -> int:
	while not pool.is_empty():
		var c: int = pool.pop_at(rng.randi() % pool.size())
		if tracked.has(c) or not SphereWork._dirty(cells, c) or field.hex_hub[c] == 1:
			continue
		if made and field.materialized[c] == 0:
			field.materialize(c)
		if made and (field.materialized[c] == 0 or _alive(c).is_empty()):
			continue
		if not made and field.materialized[c] == 1:
			continue
		tracked[c] = true
		return c
	return -1


## A dirty neighbour of c in pool order (the same kind of ground), made if `made`.
func _neighbour(c: int, water: bool, made: bool) -> int:
	for n: int in grid.neighbors(c):
		if tracked.has(n) or field.hex_hub[n] == 1 or (cells.state[n] == 5) != water or not SphereWork._dirty(cells, n):
			continue
		if made and field.materialized[n] == 0:
			field.materialize(n)
		if made and (field.materialized[n] == 0 or _alive(n).is_empty()):
			continue
		if not made and field.materialized[n] == 1:
			continue
		tracked[n] = true
		return n
	return -1


# --- ledgers -----------------------------------------------------------------------------------

func _snap(list: Array) -> Dictionary:
	var d: Dictionary = {}
	for c: int in list:
		d[c] = SphereWork._dirty(cells, c)
	return d


## Per cell: the field's ledger and SphereCells agree, and a clean cell has no live piece.
func _cell_ok(c: int, ctx: String) -> void:
	var dirty: bool = SphereWork._dirty(cells, c)
	if field.hex_clean[c] == (1 if dirty else 0):
		_fail("clean_flag", "%s cell %d water=%d hex_clean=%d cells.junk=%.4f state=%d" % [ctx, c, field.hex_water[c], field.hex_clean[c], cells.junk[c], cells.state[c]])
	if field.materialized[c] == 1:
		if field.hex_clean[c] == 1 and not _alive(c).is_empty():
			_fail("live_piece_in_clean", "%s cell %d alive=%d" % [ctx, c, _alive(c).size()])
		if dirty:
			var real: float = 1.0 - field.removed_fraction(c)
			if absf(real - cells.junk[c]) > 0.0005:
				_fail("junk_mismatch", "%s cell %d field=%.5f cells=%.5f" % [ctx, c, real, cells.junk[c]])
	else:
		var want: float = cells.junk[c] if dirty else 0.0
		if absf(field.hex_left[c] - want) > 0.0005 and dirty:
			_fail("junk_mismatch_far", "%s cell %d hex_left=%.5f cells=%.5f" % [ctx, c, field.hex_left[c], cells.junk[c]])
	if cells.state[c] != 5 and not dirty and cells.state[c] == 0:
		_fail("state_junk", "%s cell %d junk %.4f clean but state JUNK" % [ctx, c, cells.junk[c]])


## Whole-world ledgers: own recounts against the live counters.
func _global(ctx: String, c_cells: SphereCells = null, c_field: SphereField = null) -> Dictionary:
	var cc: SphereCells = c_cells if c_cells else cells
	var ff: SphereField = c_field if c_field else field
	var n: int = cc.n
	var land_clean := 0
	var land_total := 0
	var water_dirty := 0
	var water_clean := 0
	var flag_clean_land := 0
	var flag_clean_water := 0
	var st := cc.state
	var jk := cc.junk
	var fl := cc.flags
	for i: int in n:
		if st[i] == 5:
			if jk[i] > SphereCells.CLEAN_LEFT:
				water_dirty += 1
			else:
				water_clean += 1
			if ff.hex_clean[i] == 1:
				flag_clean_water += 1
			continue
		if fl[i] & SphereCells.F_HUB:
			continue
		land_total += 1
		if not (st[i] == 0 and jk[i] > SphereCells.CLEAN_LEFT):
			land_clean += 1
		if ff.hex_clean[i] == 1 and ff.hex_hub[i] == 0:
			flag_clean_land += 1
	return {"land_clean": land_clean, "land_total": land_total, "water_dirty": water_dirty, "water_clean": water_clean,
		"flag_clean_land": flag_clean_land, "flag_clean_water": flag_clean_water,
		"cleaned_count": ff.cleaned_count, "junk_hex_count": ff.junk_hex_count, "world_counts": cc.world_counts}


func _region_share() -> Vector2i:
	var seen: Dictionary = {}
	var ok := 0
	var tot := 0
	var all: bool = bool(sm.call("all_regions_count"))
	var regs: Array = sm.get("regions")
	var built: PackedByteArray = sm.get("built")
	for i: int in regs.size():
		if not all and built[i] == 0:
			continue
		for c: int in regs[i]:
			if seen.has(c):
				continue
			seen[c] = true
			if cells.state[c] == 5 or cells.flags[c] & SphereCells.F_HUB:
				continue
			tot += 1
			if not cells.is_dirty(c):
				ok += 1
	return Vector2i(ok, tot)


func _check_global(ctx: String, live_only: bool = false) -> Dictionary:
	var a := _global(ctx)
	if a["world_counts"] != Vector2i(a["land_clean"], a["land_total"]):
		_fail("world_counts", "%s world_counts=%s recount=(%d,%d)" % [ctx, str(a["world_counts"]), a["land_clean"], a["land_total"]])
	if int(a["cleaned_count"]) != int(a["flag_clean_land"]):
		_fail("cleaned_count_vs_flags", "%s cleaned_count=%d land cells flagged clean=%d (water flagged clean=%d)" % [ctx, a["cleaned_count"], a["flag_clean_land"], a["flag_clean_water"]])
	var rs := _region_share()
	var lc: Vector2i = sm.call("live_counts")
	var pc: Vector2i = sm.call("planet_counts")
	if lc != rs or pc != rs:
		_fail("planet_counts", "%s live=%s planet=%s recount=%s" % [ctx, str(lc), str(pc), str(rs)])
	var hf: float = float(load("res://systems/homeward.gd").call("hud_fraction", false))
	if hf >= 0.0 and absf(hf - float(rs.x) / maxf(1.0, rs.y)) > 1e-6:
		_fail("hud_fraction", "%s hud=%.6f recount=%.6f" % [ctx, hf, float(rs.x) / maxf(1.0, rs.y)])
	# Every made cell: a clean cell holds no live piece, a dirty one's numbers match its pieces.
	var bad_alive := 0
	var bad_junk := 0
	var first := ""
	for c: int in cells.n:
		if field.materialized[c] == 0 or field.hex_hub[c] == 1:
			continue
		var dirty: bool = SphereWork._dirty(cells, c)
		if field.hex_clean[c] == 1 and not _alive(c).is_empty():
			bad_alive += 1
			if first == "":
				first = "cell %d clean with %d live pieces" % [c, _alive(c).size()]
		elif dirty and absf(1.0 - field.removed_fraction(c) - cells.junk[c]) > 0.0005:
			bad_junk += 1
			if first == "":
				first = "cell %d field %.5f cells %.5f" % [c, 1.0 - field.removed_fraction(c), cells.junk[c]]
		elif field.hex_clean[c] == (1 if dirty else 0):
			bad_junk += 1
			if first == "":
				first = "cell %d hex_clean=%d dirty=%s" % [c, field.hex_clean[c], str(dirty)]
	if bad_alive + bad_junk > 0:
		_fail("made_cells", "%s live-in-clean=%d ledger=%d first: %s" % [ctx, bad_alive, bad_junk, first])
	if not live_only:
		# What a reload would count from these same cells (SphereField's own load rule).
		var re := SphereField.new(grid, g.get("terrain"), cells, field.seed_value)
		if re.cleaned_count != field.cleaned_count or re.junk_hex_count != field.junk_hex_count:
			_fail("reload_counts", "%s live cleaned/junk=%d/%d reload=%d/%d" % [ctx, field.cleaned_count, field.junk_hex_count, re.cleaned_count, re.junk_hex_count])
		a["reload_cleaned"] = re.cleaned_count
		a["reload_junk"] = re.junk_hex_count
	a["share"] = rs
	return a


# --- payments ----------------------------------------------------------------------------------

var bonus_paid: float = 0.0  # sum of the bonus each hex_cleaned carried (what on_hex_clean added)


func _on_clean(hid: int, _p: Vector3, b: Variant) -> void:
	hits[hid] = int(hits.get(hid, 0)) + 1
	bonus_paid += (b as BigNum).to_float() if b is BigNum else 0.0


## After a frame: every tracked cell that went dirty -> clean paid exactly once through a paying
## path (Lumi or crew), or was cleaned by the away path (no hex bonus by design); none paid twice.
func _pay_check(before: Dictionary, hits_before: Dictionary, totals: Dictionary, ctx: String) -> void:
	for c: int in before:
		var now_dirty: bool = SphereWork._dirty(cells, c)
		var emits: int = int(hits.get(c, 0)) - int(hits_before.get(c, 0))
		if emits > 1:
			_fail("double_pay", "%s cell %d water=%d emits=%d" % [ctx, c, field.hex_water[c], emits])
		if before[c] and not now_dirty:
			if emits == 0 and not away_clean.has(c):
				_fail("lost_pay", "%s cell %d water=%d made=%d turned clean with no hex_cleaned" % [ctx, c, field.hex_water[c], field.materialized[c]])
			elif emits == 1:
				totals["first"] = int(totals.get("first", 0)) + (1 if not totals.has("seen_%d" % c) else 0)
		elif emits > 0 and not before[c]:
			_fail("pay_on_clean", "%s cell %d already clean emits=%d" % [ctx, c, emits])


# --- scenarios ---------------------------------------------------------------------------------

## One trial: picks cells, brings them close to their finish, then finishes them in one frame.
func trial(k: int, seed_v: int) -> void:
	rng.seed = hash([seed_v, k])
	var kinds: Array = ["same_land", "neigh_land", "same_water", "neigh_water", "shore", "far", "far_neigh", "bite"]
	if robots_on:
		kinds.append("catch")
	var kind: String = kinds[k % kinds.size()]
	var ops: Array = []  # Callables run in one frame
	var list: Array = []
	match kind:
		"same_land", "bite":
			var c := _take(_land_pool, true)
			if c < 0:
				return
			list = [c]
			lumi(c, rng.randf_range(0.6, 0.93))
			ops = [lumi.bind(c), crew_work.bind(c, 0.0), away.bind(PackedInt32Array([c]), SphereWork.UNITS_PER_CELL)]
			if kind == "bite":
				ops = [lumi.bind(c), crew_work.bind(c, maxf(0.0, cells.junk[c] - 0.03))]
		"neigh_land":
			var c := _take(_land_pool, true)
			var n := _neighbour(c, false, true) if c >= 0 else -1
			if n < 0:
				return
			list = [c, n]
			lumi(c, rng.randf_range(0.5, 0.93))
			crew_work(n, rng.randf_range(0.06, 0.4))
			ops = [lumi.bind(c), crew_work.bind(n, 0.0), crew_work.bind(c, maxf(0.0, cells.junk[c] * 0.5)), away.bind(PackedInt32Array([n, c]), SphereWork.UNITS_PER_CELL * 1.2)]
		"same_water":
			var c := _take(_water_pool, true)
			if c < 0:
				return
			list = [c]
			water_n += 1
			lumi(c, rng.randf_range(0.3, 0.9))
			ops = [lumi.bind(c), crew_work.bind(c, 0.0), away.bind(PackedInt32Array([c]), SphereWork.UNITS_PER_WATER_CELL)]
		"neigh_water":
			var c := _take(_water_pool, true)
			var n := _neighbour(c, true, true) if c >= 0 else -1
			if n < 0:
				return
			list = [c, n]
			water_n += 2
			ops = [lumi.bind(c), crew_work.bind(n, 0.0), lumi.bind(n), away.bind(PackedInt32Array([c, n]), SphereWork.UNITS_PER_WATER_CELL * 1.5)]
		"shore":
			var w := _take(_water_pool, true)
			var l := _neighbour(w, false, true) if w >= 0 else -1
			if l < 0:
				return
			list = [w, l]
			water_n += 1
			lumi(l, rng.randf_range(0.5, 0.9))
			ops = [lumi.bind(w), crew_work.bind(l, 0.0), lumi.bind(l), crew_work.bind(w, 0.0)]
		"catch":
			var hub: int = int(crew.get("hub_cell"))
			var c := -1
			for cand: int in grid.cells_around(hub, 8):
				if not tracked.has(cand) and cells.is_dirty(cand) and field.hex_hub[cand] == 0:
					if field.materialized[cand] == 0:
						field.materialize(cand)
					if field.materialized[cand] == 1 and not _alive(cand).is_empty():
						c = cand
						break
			if c < 0:
				return
			tracked[c] = true
			list = [c]
			for n: int in grid.neighbors(c):
				if not tracked.has(n) and field.hex_hub[n] == 0:
					list.append(n)
					tracked[n] = true
			lumi(c, rng.randf_range(0.6, 0.93))
			ops = [lumi.bind(c), catch_up.bind(rng.randf_range(30.0, 240.0)), crew_work.bind(list[list.size() - 1], 0.0)]
		"far", "far_neigh":
			var c := _take(_far_pool, false)
			var n := _neighbour(c, false, false) if c >= 0 else -1
			if n < 0:
				return
			list = [c, n]
			crew_work(c, rng.randf_range(0.1, 0.6))
			ops = [crew_work.bind(c, 0.0), away.bind(PackedInt32Array([c, n]), SphereWork.UNITS_PER_CELL * 1.5), crew_work.bind(n, 0.2)]
			if kind == "far_neigh":
				ops.append(crew_work.bind(n, 0.0))
	for c: int in list:
		if cells.state[c] != 5:
			land_n += 1
	# Shuffle with the trial's own rng (Array.shuffle would use the global one).
	for i: int in range(ops.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var t: Variant = ops[i]
		ops[i] = ops[j]
		ops[j] = t
	var ctx := "t%d %s" % [k, kind]
	var before := _snap(list)
	var hb: Dictionary = hits.duplicate()
	var cubes_b := bonus_paid
	var paid_b: Dictionary = (GameState.orbit.get("hexes_paid", {}) as Dictionary).duplicate()
	var tot_b: Dictionary = {}
	for c: int in list:
		tot_b[c] = field.hex_total[c]
	var trace: Array = []
	for op: Callable in ops:  # ONE frame: no await in here
		trace.append(op.call())
	for c: int in list:
		_cell_ok(c, ctx)
	var totals: Dictionary = {}
	_pay_check(before, hb, totals, ctx)
	var want := 0.0
	for c: int in list:
		var e: int = int(hits.get(c, 0)) - int(hb.get(c, 0))
		if e > 0:
			var first: bool = not paid_b.has(str(c))
			want += float(Economy.hex_bonus(float(tot_b[c]) if first else 0.0).to_float())
			if e > 1:
				want += float(Economy.hex_bonus(0.0).to_float()) * (e - 1)
	bonus_expected += want
	var got := bonus_paid - cubes_b
	if absf(got - want) > 0.01:
		_fail("cubes_delta", "%s hex bonus paid +%.3f expected +%.3f (first-clean bonus of the cells that emitted)" % [ctx, got, want])
	var line := "[o038] %s cells=%s order=%s" % [ctx, str(list), " ; ".join(trace)]
	trial_log.append(line)
	print(line)


func run(tree: SceneTree, seed_v: int, trials: int) -> int:
	EventBus.hex_cleaned.connect(_on_clean)
	cubes0 = _cubes()
	hexes0 = int(GameState.stats.get("hexes_cleaned", 0))
	paid0 = (GameState.orbit.get("hexes_paid", {}) as Dictionary).size()
	if robots_on:
		var hub: int = int(crew.get("hub_cell"))
		for t: String in ["scoopie", "scoopie", "scoopie", "haulbug", "skimmer"]:
			crew.call("spawn", t, 0, hub, hub)
	print("[o038] seed=%d trials=%d crew robots=%d hub=%d rings=%d" % [seed_v, trials, (crew.call("robots") as Array).size(), int(crew.get("hub_cell")), int(crew.get("rings"))])
	var g0 := _check_global("start")
	print("[o038] start ledgers %s" % str(g0))
	rng.seed = seed_v
	_pools()
	for k: int in trials:
		trial(k, seed_v)
		await tree.process_frame  # listeners deferred to the next frame run here
		_check_global("t%d after frame" % k, true)
	var g1 := _check_global("end")
	print("[o038] end ledgers %s" % str(g1))
	# Stats: every first emit counted once.
	var firsts := 0
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	for c: int in hits:
		if int(hits[c]) > 1:
			_fail("double_pay_total", "cell %d emits %d over the run" % [c, hits[c]])
	firsts = paid.size() - paid0
	var dh: int = int(GameState.stats.get("hexes_cleaned", 0)) - hexes0
	if dh != firsts:
		_fail("stats_hexes", "hexes_cleaned +%d, hexes_paid +%d" % [dh, firsts])
	print("[o038] pay: emits=%d cells=%d hexes_paid +%d stats.hexes_cleaned +%d hex bonus +%.2f expected +%.2f (wallet +%.2f incl. other rewards) away-cleaned=%d" % [
		_sum(hits), hits.size(), firsts, dh, bonus_paid, bonus_expected, _cubes() - cubes0, away_clean.size()])
	await _reload_check(tree, g1)
	print("[o038] tracked=%d (land %d, water %d) fails=%d kinds=%s" % [tracked.size(), land_n, water_n, fails, str(notes)])
	for k: String in first_trace:
		print("[o038] first %s: %s" % [k, first_trace[k]])
	return fails


func _sum(d: Dictionary) -> int:
	var s := 0
	for k: Variant in d:
		s += int(d[k])
	return s


## Save through SaveManager, read the file back and rebuild cells and the field from it.
func _reload_check(tree: SceneTree, live: Dictionary) -> void:
	var ok: bool = SaveManager.save_game(true)
	var path: String = SaveManager.slot_path()
	if not ok:
		# The same serialization by hand (persist_save gathers GameState.orbit; write_dict writes it).
		print("[o038] save_game refused (enabled=%s dev_dir=%s loading=%s in_flight=%s launching=%s); writing GameState.to_dict via SaveManager.write_dict" % [
			str(SaveManager.get("enabled")), str(SaveManager.get("dev_dir")), str(SaveManager.loading()), str(SaveManager.in_flight()), str(tree.current_scene.get("launching") if tree.current_scene else null)])
		tree.call_group("persist", "persist_save")
		path = "user://o038_reload.save"
		ok = SaveManager.write_dict(path, GameState.to_dict())
	await tree.process_frame
	SaveManager.finish_write()
	var d: Dictionary = SaveManager.read_save(path)
	if not ok or d.is_empty():
		_fail("save", "save_game=%s read=%d keys" % [str(ok), d.size()])
		return
	var od: Dictionary = d.get("orbit", {})
	var c2 := SphereCells.new(grid.cell_count())
	if not c2.apply_dict(od.get("cells", {})):
		_fail("save", "cells did not apply")
		return
	var f2 := SphereField.new(grid, g.get("terrain"), c2, field.seed_value)
	f2.apply_dict(od.get("field", {}))
	var r := _global("reload", c2, f2)
	var diffs: Array = []
	for k: String in ["land_clean", "land_total", "water_dirty", "water_clean", "cleaned_count", "junk_hex_count", "world_counts"]:
		if r[k] != live[k]:
			diffs.append("%s live=%s reload=%s" % [k, str(live[k]), str(r[k])])
	var jdiff := 0
	for c: int in tracked:
		if absf(c2.junk[c] - cells.junk[c]) > 1e-6 or c2.state[c] != cells.state[c]:
			jdiff += 1
	if jdiff > 0:
		diffs.append("%d tracked cells differ in junk/state" % jdiff)
	if (od.get("hexes_paid", {}) as Dictionary).size() != (GameState.orbit.get("hexes_paid", {}) as Dictionary).size():
		diffs.append("hexes_paid saved=%d live=%d" % [(od.get("hexes_paid", {}) as Dictionary).size(), (GameState.orbit.get("hexes_paid", {}) as Dictionary).size()])
	print("[o038] reload ledgers %s" % str(r))
	for line: String in diffs:
		_fail("reload_" + line.split(" ")[0], line)
