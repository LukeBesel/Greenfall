extends RefCounted
## O031: independent ledgers for the planet % and a cleanup method per counted cell.
## Every count here is made from the raw packed arrays with its own rule, never by calling the
## production counter it is compared to (SiteManager.planet_counts / live_counts / region_counts,
## SphereCells.world_counts / clean_fraction, Goals.planet_pct, OrbitCrews.region_summary).

const WATER := 5
const RINGS := SiteManager.REGION_RINGS

var g: OrbitPlanet
var so: Node
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var field: SphereField
var counted := PackedInt32Array()   # independent: cells_around(site, RINGS) union, land, not F_HUB
var region_union: Dictionary = {}  # cell -> first hub (independent of SiteManager._region_of)
var empty_cells := PackedInt32Array()
var settle_frames: int = 3  # O148: frames a built town stands before it is freed (O031 used 3)  # counted, dirty, laid with no piece at all


func _init(p_g: OrbitPlanet, p_so: Node) -> void:
	g = p_g
	so = p_so
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	field = g.field
	_union()


func _union() -> void:
	region_union.clear()
	for i: int in g.sites.size():
		for c: int in grid.cells_around(int(g.sites[i]["cell"]), RINGS):
			if not region_union.has(c):
				region_union[c] = i


## Independent count: (clean, counted).
func own_counts() -> Vector2i:
	var n := 0
	var ok := 0
	counted = PackedInt32Array()
	for c: int in region_union:
		if cells.state[c] == WATER or (cells.flags[c] & SphereCells.F_HUB) != 0:
			continue
		n += 1
		counted.append(c)
		if not (cells.state[c] == 0 and cells.junk[c] > SphereCells.CLEAN_LEFT):
			ok += 1
	return Vector2i(ok, n)


static func _pct(v: Vector2i) -> String:
	return "%d/%d (%.4f%%)" % [v.x, v.y, 100.0 * v.x / maxf(1.0, v.y)]


## Prints every ledger and returns the number of disagreements.
func report_ledgers(tag: String) -> int:
	var fails := 0
	_union()
	var own := own_counts()
	var pc := sm.planet_counts()
	var live := sm.live_counts()
	print("[o148] %s ledger own=%s planet_counts=%s live_counts=%s" % [tag, _pct(own), _pct(pc), _pct(live)])
	if own != pc:
		fails += 1
		print("[o148] %s FAIL planet_counts disagrees with the independent region union" % tag)
	if live != pc:
		fails += 1
		print("[o148] %s FAIL live_counts cache is stale against planet_counts" % tag)
	# Whole-world class counters (Command view's "remaining" line).
	var wc := Vector2i.ZERO
	var state_clean := 0
	var land := 0
	var thresh_only := 0  # state JUNK with junk <= CLEAN_LEFT: clean by the HUD rule, dirty by clean_fraction
	var thresh_only_counted := 0
	for c: int in cells.n:
		var st := cells.state[c]
		if st == WATER:
			continue
		land += 1
		if st != 0:
			state_clean += 1
		if (cells.flags[c] & SphereCells.F_HUB) != 0:
			continue
		wc.y += 1
		var dirty := st == 0 and cells.junk[c] > SphereCells.CLEAN_LEFT
		if not dirty:
			wc.x += 1
		if st == 0 and not dirty:
			thresh_only += 1
			if region_union.has(c):
				thresh_only_counted += 1
	print("[o148] %s world_counts=%s own_world=%s clean_fraction=%.5f own_state_rule=%.5f state0_below_threshold=%d (counted %d)" % [tag,
		_pct(cells.world_counts), _pct(wc), cells.clean_fraction(), float(state_clean) / maxf(1.0, land), thresh_only, thresh_only_counted])
	if cells.world_counts != wc:
		fails += 1
		print("[o148] %s FAIL SphereCells.world_counts drifted from a recount" % tag)
	# Field ledger vs cells ledger on every counted cell.
	var mm := {"water": 0, "hub": 0, "clean_field_dirty_cells": 0, "dirty_field_clean_cells": 0, "ghost": 0}
	var samples: PackedStringArray = []
	for c: int in counted:
		var dirty := cells.is_dirty(c)
		if field.hex_water[c] == 1:
			mm["water"] += 1
		if field.hex_hub[c] == 1:
			mm["hub"] += 1
		if field.hex_clean[c] == 1 and dirty:
			mm["clean_field_dirty_cells"] += 1
			if samples.size() < 6:
				samples.append("cell %d field clean, cells junk %.3f state %d mat %d" % [c, cells.junk[c], cells.state[c], field.materialized[c]])
		if field.hex_clean[c] == 0 and not dirty and field.hex_hub[c] == 0:
			mm["dirty_field_clean_cells"] += 1
			if samples.size() < 6:
				samples.append("cell %d field dirty (left %.3f of %.1f, mat %d), cells junk %.3f state %d" % [c, field.hex_left[c], field.hex_total[c], field.materialized[c], cells.junk[c], cells.state[c]])
	print("[o148] %s field_vs_cells %s" % [tag, JSON.stringify(mm)])
	for s: String in samples:
		print("[o148]     " + s)
	for k: String in ["water", "hub", "clean_field_dirty_cells"]:
		if int(mm[k]) > 0:
			fails += 1
			print("[o148] %s FAIL field ledger %s on counted cells: %d" % [tag, k, mm[k]])
	# Per-hub region counts vs the planet count (overlap cells count in two regions).
	var sum := Vector2i.ZERO
	for i: int in g.sites.size():
		sum += sm.region_counts(i)
	print("[o148] %s regions_sum=%s planet=%s overlap_cells=%d" % [tag, _pct(sum), _pct(pc), sum.y - pc.y])
	# What the HUD / goals / gate / save summary read.
	var w: Node = so.get("w")
	var gp: float = Goals.planet_pct(w) if w else -1.0
	var hf: float = Homeward.hud_fraction(false)
	print("[o148] %s goals_planet_pct=%.6f hud_fraction=%.6f own=%.6f stored=%.6f cap=%.3f" % [tag, gp, hf,
		float(own.x) / maxf(1.0, own.y), Homeward.stored_pct(maxi(0, Homeward.current_planet())), Homeward.cap_for(maxi(0, Homeward.current_planet()))])
	if absf(hf - float(own.x) / maxf(1.0, own.y)) > 1e-6 and hf >= 0.0:
		fails += 1
		print("[o148] %s FAIL hud_fraction differs from the independent share" % tag)
	var crews: Variant = so.get("crews")
	if crews is OrbitCrews:
		var rs: Dictionary = (crews as OrbitCrews).region_summary(sm)
		print("[o148] %s save_summary pct=%s (empty when no crew exists yet)" % [tag, str(rs.get("pct", "none"))])
		if rs.has("pct") and Vector2i(int(rs["pct"][0]), int(rs["pct"][1])) != own:
			fails += 1
			print("[o148] %s FAIL saved pct differs from the independent count" % tag)
	return fails


## Land components reachable from any hub cell over land cells (the crew's route graph without
## building obstacles: SphereCrew.route passes non-water cells).
func land_reach() -> Dictionary:
	var seen: Dictionary = {}
	var stack: Array[int] = []
	for s: Dictionary in g.sites:
		var c := int(s["cell"])
		if cells.state[c] != WATER:
			seen[c] = true
			stack.append(c)
	while not stack.is_empty():
		var c: int = stack.pop_back()
		for nb: int in grid.neighbors(c):
			if not seen.has(nb) and cells.state[nb] != WATER:
				seen[nb] = true
				stack.append(nb)
	return seen


## Classes and cleanup methods for every counted cell. lumi: lay every dirty counted cell's
## pieces and judge them with Lumi's best Lift and no colliders (HexLeftovers.why).
func report_classes(lumi: bool) -> int:
	var fails := 0
	own_counts()
	var reach := land_reach()
	var by_biome: Dictionary = {}
	var cls := {"pre_clean_state": 0, "pre_clean_junk": 0, "dirty": 0, "dirty_land_route": 0, "dirty_island": 0,
		"dirty_pentagon": 0, "small_only": 0, "locked": 0, "dirty_unbuilt_town_core": 0}
	var island_cells := PackedInt32Array()
	var island_by_hub: Dictionary = {}
	var hl: HexLeftovers = HexLeftovers.for_world(so.get("w")) if lumi else null
	if hl:
		hl.lumi = null
		hl.space = null
	var lumi_ok := 0
	var lumi_big_only := 0
	var lumi_no := 0
	var lumi_why: Dictionary = {}
	var lumi_samples: PackedStringArray = []
	var t0 := Time.get_ticks_msec()
	for c: int in counted:
		var b := int(cells.biome[c])
		var bb: Dictionary = by_biome.get(b, {"n": 0, "pre": 0})
		bb["n"] += 1
		var dirty := cells.is_dirty(c)
		if not dirty:
			bb["pre"] += 1
			if cells.state[c] != 0:
				cls["pre_clean_state"] += 1
			else:
				cls["pre_clean_junk"] += 1
		by_biome[b] = bb
		if field.small_only.has(c):
			cls["small_only"] += 1
		if field.locked.has(c):
			cls["locked"] += 1
		if not dirty:
			continue
		cls["dirty"] += 1
		if grid.is_pentagon(c):
			cls["dirty_pentagon"] += 1
		if reach.has(c):
			cls["dirty_land_route"] += 1
		else:
			cls["dirty_island"] += 1
			island_cells.append(c)
			var h := int(region_union[c])
			island_by_hub[h] = int(island_by_hub.get(h, 0)) + 1
		var hi := int(region_union[c])
		if hi > 0 and sm.prefabs[hi] == null and grid.distance_m(c, int(g.sites[hi]["cell"])) < 60.0:
			cls["dirty_unbuilt_town_core"] += 1
		if hl:
			field.materialize(c)
			field.relocate_blocked(c)
			var left := 0.0
			var big := 0.0
			var alive := 0.0
			for pid: int in field.pieces_in(c):
				if field.piece_alive[pid] == 0:
					continue
				alive += field.piece_vol[pid]
				# Per piece: the cheap parts of HexLeftovers.why (lock, size over the best Lift,
				# inside a building footprint). The walk-out flood runs once per cell below.
				var k := ""
				if field.locked.has(c):
					k = "locked"
				elif int(field.piece_size[pid]) > Pace.SIZE_LARGE:
					k = "big"
				elif hl.reach.keep_out and hl.reach.keep_out.in_building(field.piece_pos[pid].normalized()):
					k = "building"
				if k == "":
					continue
				lumi_why[k] = int(lumi_why.get(k, 0)) + 1
				if k == "big":
					big += field.piece_vol[pid]
				else:
					left += field.piece_vol[pid]
			var centre_shut: String = hl.reach.reach(g.terrain.ground(grid.centers[c]))
			if centre_shut != "":
				lumi_why["centre_" + centre_shut] = int(lumi_why.get("centre_" + centre_shut, 0)) + 1
			var ghost := maxf(0.0, field.hex_left[c] - alive)
			var tot := maxf(field.hex_total[c], 0.001)
			if (left + big + ghost) / tot <= SphereCells.CLEAN_LEFT + 0.0005:
				lumi_ok += 1
			elif big > 0.0 and (left + ghost) / tot <= SphereCells.CLEAN_LEFT + 0.0005:
				lumi_big_only += 1
			else:
				lumi_no += 1
				if alive <= 0.0 and field.hex_left[c] > 0.0:
					empty_cells.append(c)
				if lumi_samples.size() < 8:
					lumi_samples.append("cell %d hub%d d=%.0fm island=%s left %.1f%% big %.1f%% ghost %.1f%%" % [c, hi,
						grid.distance_m(c, int(g.sites[hi]["cell"])), str(not reach.has(c)), 100.0 * left / tot, 100.0 * big / tot, 100.0 * ghost / tot])
	print("[o148] classes %s" % JSON.stringify(cls))
	var bl: PackedStringArray = []
	for b: int in by_biome:
		bl.append("%d:%d(pre %d)" % [b, by_biome[b]["n"], by_biome[b]["pre"]])
	print("[o148] counted by biome %s" % " ".join(bl))
	print("[o148] islands by hub %s" % JSON.stringify(island_by_hub))
	if not island_cells.is_empty():
		var ls: PackedStringArray = []
		for k: int in mini(12, island_cells.size()):
			var c := island_cells[k]
			var hi := int(region_union[c])
			ls.append("%d(hub%d %.0fm)" % [c, hi, grid.distance_m(c, int(g.sites[hi]["cell"]))])
		print("[o148] island sample %s" % " ".join(ls))
	if hl:
		print("[o148] lumi max-lift walk: finishable=%d big_only=%d not=%d why=%s (%d ms)" % [lumi_ok, lumi_big_only, lumi_no, JSON.stringify(lumi_why), Time.get_ticks_msec() - t0])
		for s: String in lumi_samples:
			print("[o148]     " + s)
	if not empty_cells.is_empty():
		fails += report_empty()
	if int(cls["locked"]) > 0:
		fails += 1
		print("[o148] FAIL counted cells in a locked biome")
	return fails


## Build every hub town (as visiting each base does) and report what leaves the count.
func build_towns(tree: SceneTree) -> int:
	var before := own_counts()
	var before_set: Dictionary = {}
	for c: int in counted:
		before_set[c] = cells.is_dirty(c)
	var fails := 0
	sm.set_process(false)  # the distance streamer would free far towns while they build
	for i: int in range(1, g.sites.size()):
		if sm.prefabs[i] != null:
			continue
		var p: SitePrefab = sm.build_hub(i, true)
		for k: int in 900:
			if not is_instance_valid(p) or p.is_built:
				break
			await tree.process_frame
		for k: int in settle_frames:
			await tree.physics_frame
			await tree.process_frame
		var now := own_counts()
		var ok_built: bool = is_instance_valid(p) and p.is_built
		print("[o148] town hub%d built=%s counted %d -> %d (clean %d)" % [i, str(ok_built), before.y, now.y, now.x])
		if not is_instance_valid(p):
			continue
		sm.free_hub(i)
		await tree.process_frame
	sm.set_process(true)
	var after := own_counts()
	var after_set: Dictionary = {}
	for c: int in counted:
		after_set[c] = true
	var left_dirty := 0
	var left_clean := 0
	for c: int in before_set:
		if not after_set.has(c):
			if bool(before_set[c]):
				left_dirty += 1
			else:
				left_clean += 1
	var joined := 0
	for c: int in after_set:
		if not before_set.has(c):
			joined += 1
	print("[o148] towns: counted %s -> %s; cells leaving the count: dirty %d, clean %d; joining %d" % [_pct(before), _pct(after), left_dirty, left_clean, joined])
	if joined > 0:
		fails += 1
		print("[o148] FAIL cells joined the count when towns were built")
	return fails


## Counted dirty cells laid with no piece: how much of each lies in the keep-out, whether
## Lumi's own clean rules can ever flip it, and whether a crew's final write does.
func report_empty() -> int:
	var ko: YardKeepOut = g.yard_keep_out()
	var lumi_stuck := 0
	for c: int in empty_cells:
		var ctr: Vector3 = grid.centers[c]
		var f: Basis = SphereGrid.frame(ctr)
		var n := 0
		var blocked := 0
		var bld := 0
		for zi: int in range(-6, 7):
			for xi: int in range(-6, 7):
				var d: Vector3 = (ctr + (f.x * xi + f.z * zi) * (field.hex_size * 0.92 / 6.0) / grid.radius_m).normalized()
				if grid.cell_at(d) != c:
					continue
				n += 1
				if ko and ko.blocks(d):
					blocked += 1
				if ko and ko.in_building(d):
					bld += 1
		var hi := int(region_union[c])
		# Lumi's rules: nothing to take; the 95% rule and the leftover rule both read the ledger.
		var flipped := field.check_clean(c)
		if not flipped:
			lumi_stuck += 1
		print("[o148] empty cell %d hub%d d=%.0fm: laid 0 pieces, ledger %.1f/%.1f, keep-out %d/%d samples (building %d), cell_inside=%s F_HUB=%s, Lumi check_clean=%s" % [c, hi,
			grid.distance_m(c, int(g.sites[hi]["cell"])), field.hex_left[c], field.hex_total[c], blocked, n, bld,
			str(ko.cell_inside(grid, c) if ko else false), str(cells.has_flag(c, SphereCells.F_HUB)), str(flipped)])
	# The crew path on the first one: partial then final write (SphereWork.write_cell, as work_cell).
	var c0 := empty_cells[0]
	var before := own_counts()
	SphereWork.write_cell(cells, field, c0, 0.5)
	var mid_junk := cells.junk[c0]
	SphereWork.write_cell(cells, field, c0, 0.0)
	var after := own_counts()
	print("[o148] empty cell %d crew write 0.5 -> cells junk %.3f (bounces back to the empty ledger), write 0.0 -> dirty=%s; counted clean %d -> %d" % [c0,
		mid_junk, str(cells.is_dirty(c0)), before.x, after.x])
	print("[o148] FAIL %d counted cells hold junk on the ledger with no piece to scoop: Lumi alone can never finish them" % lumi_stuck)
	return 1 if lumi_stuck > 0 else 0
