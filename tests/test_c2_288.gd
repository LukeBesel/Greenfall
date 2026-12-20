extends GutTest
## Claude 2 C288 (Opus 5.5 lane), base 6762a034: finder pickup after Lumi touches the same
## piece first. Rig: tools/claude2/c286/parts_rig.gd (crew world = opus O106 fixture:
## real SphereCrew finder + scoopie loops, field null, far work_cell path, real SliceOrbit
## on_hex_clean wired like orbit_crews.gd). Away time: real SphereWork.catch_up (the code
## OrbitCrews.catch_up calls) on the same cells with the same roster.
## "Burned" = a land cell that turned clean while never searched: the finder's
## 2 x (1 + far bases) Parts for that cell can never be paid (wants("find") needs a dirty cell).
## Report: docs/claude2/C286.md. Printed lines start with [c287].

const Rig := preload("res://tools/claude2/c286/parts_rig.gd")
const HUB := 100

var _g: SphereGrid
var _t: SphereTerrain
var _saved: Array = []
var rig


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_saved = [GameState.currencies, GameState.orbit, GameState.stats, GameState.flags, PlanetCfg.current]
	GameState.currencies = {}
	GameState.orbit = {"hexes_paid": {}}
	GameState.stats = {"hexes_cleaned": 0.0, "hubs_woken": 0.0, "parts_found": 0.0}
	GameState.flags = {}
	PlanetCfg.current = "verdance"
	rig = Rig.new(_g, _t)


func after_each() -> void:
	rig.free_all()
	rig = null
	GameState.currencies = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	GameState.flags = _saved[3]
	PlanetCfg.current = _saved[4]


## Wallet = currency + whole_carry (fractional material Parts wait in the carry; see rig.wallet()).
func _parts() -> float:
	return rig.wallet()


## Region land cells of the crew's hub (SphereWork.region, the list catch_up and claims use).
func _region(crew: SphereCrew) -> PackedInt32Array:
	return SphereWork.region(_g, crew.cells, HUB, crew.rings)
# --- C288 · finder pickup after Lumi touches the same piece first -------------------------------
## On 6762a034 the finder works per block (sphere_crew.gd _work: wants("find", c) = cells.is_dirty(c)
## and not searched; 15 s / work_rate; pays 2 x (1 + far bases)). It never reads or changes pieces.
## Lumi's bites are the rig's production order (SphereField.bite / remove_piece / check_clean,
## write_cell, SliceOrbit.on_hex_clean, Patch._piece_arrived). Ledgers: finder = 2 x searched;
## Lumi = rig.total_parts() (finds + materials + HexSalvage); wallet must equal the sum.


func _target(crew: SphereCrew) -> int:
	for c: int in _g.cells_around(HUB, 3):
		if c != HUB and crew.cells.is_dirty(c) and crew.wants("find", c):
			return c
	return -1


## Lumi bites pieces of c (nearest order) until `frac` of the cell's volume is gone or the next bite
## would flip it. Returns the pid of a big piece Lumi left partly bitten (or -1).
func _lumi_touch(c: int, frac: float) -> int:
	var from: Vector3 = _g.centers[HUB] * _g.radius_m
	var touched := -1
	for pid: int in rig.order(c, "nearest", from):
		while rig.field.piece_alive[pid] == 1:
			if rig.field.removed_fraction(c) >= frac or rig.field.hex_clean[c] == 1:
				return touched
			# Stop one bite short of the clean flip: Lumi "touches", the block stays dirty.
			var r: Dictionary = rig.lumi_bite(pid)
			if r.flipped:
				return touched
			if not r.whole:
				touched = pid
				# leave this piece partly bitten: move on to the next piece
				break
	return touched


func _consistent(c: int) -> bool:
	return rig.cells.is_dirty(c) == (rig.field.hex_clean[c] == 0)


func test_c288_finder_after_lumi_partial_touch(frac: float = use_parameters([0.05, 0.5, 0.9, 0.94])) -> void:
	var crew: SphereCrew = rig.make_crew(self)
	EventBus.part_found.connect(rig.on_part_found)
	var c := _target(crew)
	var touched := _lumi_touch(c, frac)
	var lumi_parts: float = rig.total_parts()
	var w0 := _parts()
	assert_almost_eq(w0, lumi_parts, 0.01, "wallet == Lumi ledger after the touch")
	assert_true(_consistent(c), "cells.is_dirty agrees with field.hex_clean after Lumi's bites")
	var pieces_before: PackedByteArray = rig.field.piece_alive.duplicate()
	var vol_before: PackedFloat32Array = rig.field.piece_vol.duplicate()
	var junk_before: float = rig.cells.junk[c]
	var f := crew.spawn("finder", 0, HUB, HUB)
	crew.order(f, c)
	assert_eq(int(f.job), c, "the finder accepts a block Lumi has touched")
	rig.run_crew(crew, 60.0, 0.1, func(_t: float) -> bool: return crew.searched.has(c))
	print("[c288] touch frac=%.2f removed=%.3f junk_left=%.3f touched_pid=%d (vol left %.2f) searched=%s finder_paid=%.0f lumi_paid=%.2f" % [
		frac, rig.field.removed_fraction(c), junk_before, touched, rig.field.piece_vol[touched] if touched >= 0 else -1.0,
		crew.searched.has(c), _parts() - w0, lumi_parts])
	assert_true(crew.searched.has(c), "searched while dirty")
	assert_almost_eq(_parts() - w0, 2.0, 0.001, "finder pays once, 2 Parts (no far base)")
	assert_eq(rig.field.piece_alive, pieces_before, "the finder never removes a piece")
	assert_eq(rig.field.piece_vol, vol_before, "the finder never bites a piece (Lumi's partly bitten piece is untouched)")
	assert_almost_eq(rig.cells.junk[c], junk_before, 1e-6, "the finder never changes the block's junk")
	# Lumi finishes the block: her distinct rewards (bites + first-clean salvage) still pay once.
	var w1 := _parts()
	var l1: float = rig.total_parts()
	var s1: int = crew.searched.size()
	var from: Vector3 = _g.centers[HUB] * _g.radius_m
	for pid: int in rig.order(c, "nearest", from):
		while rig.field.piece_alive[pid] == 1 and rig.field.hex_clean[c] == 0:
			var r: Dictionary = rig.lumi_bite(pid)
			if r.whole:
				break
		if rig.field.hex_clean[c] == 1:
			break
	assert_eq(int(rig.led.hex_salvage), 1, "Lumi's first-clean salvage once")
	assert_almost_eq(_parts() - w1, rig.total_parts() - l1 + 2.0 * (crew.searched.size() - s1), 0.01, "after the search: wallet == Lumi + finder ledgers")
	rig.run_crew(crew, 30.0)
	assert_almost_eq(_parts() - w1, rig.total_parts() - l1 + 2.0 * (crew.searched.size() - s1), 0.01, "no late finder payment for a clean block")
	assert_false(crew.wants("find", c), "a clean block is never searched again")
	EventBus.part_found.disconnect(rig.on_part_found)
	rig.free_crew(crew)


## Lumi's flipping bite lands while the finder is mid-search (real bites, not set_junk as in O106).
func test_c288_lumi_flips_block_mid_search() -> void:
	var crew: SphereCrew = rig.make_crew(self)
	EventBus.part_found.connect(rig.on_part_found)
	var c := _target(crew)
	_lumi_touch(c, 0.94)
	var f := crew.spawn("finder", 0, HUB, HUB)
	crew.order(f, c)
	var st := {"done": false}
	rig.run_crew(crew, 60.0, 0.1, func(_t: float) -> bool:
		if not st.done and str(f.mode) == "work" and int(f.job) == c and float(f.work_t) >= 10.0:
			st.done = true
			var from: Vector3 = _g.centers[HUB] * _g.radius_m
			for pid: int in rig.order(c, "nearest", from):
				while rig.field.piece_alive[pid] == 1 and rig.field.hex_clean[c] == 0:
					if rig.lumi_bite(pid).whole:
						break
				if rig.field.hex_clean[c] == 1:
					break
		return st.done and str(f.job) != str(c) and float(f.work_t) == 0.0)
	rig.run_crew(crew, 20.0)
	print("[c288] mid-search flip: searched=%s hex_salvage=%d wallet=%.2f lumi_ledger=%.2f" % [crew.searched.has(c), int(rig.led.hex_salvage), _parts(), rig.total_parts()])
	assert_true(st.done)
	assert_false(crew.searched.has(c), "no finder pay for a block Lumi cleaned mid-search")
	assert_almost_eq(_parts(), rig.total_parts() + 2.0 * crew.searched.size(), 0.01, "wallet == Lumi + finder ledgers")
	EventBus.part_found.disconnect(rig.on_part_found)
	rig.free_crew(crew)


## Every Lumi bite over 6 full blocks: the finder's view (cells.is_dirty) never disagrees with the
## field (hex_clean). A disagreement would let the finder pay for a swept block or skip a dirty one.
func test_c288_finder_view_matches_field_on_every_bite() -> void:
	var crew: SphereCrew = rig.make_crew(self)
	var bad := 0
	var bites := 0
	var from: Vector3 = _g.centers[HUB] * _g.radius_m
	var cs: Array[int] = []
	for c: int in _g.cells_around(HUB, 3):
		if c != HUB and crew.cells.is_dirty(c) and cs.size() < 6:
			cs.append(c)
	for c: int in cs:
		for pid: int in rig.order(c, "nearest", from):
			while rig.field.piece_alive[pid] == 1 and rig.field.hex_clean[c] == 0:
				var r: Dictionary = rig.lumi_bite(pid)
				bites += 1
				if not _consistent(c) or crew.wants("find", c) != (rig.field.hex_clean[c] == 0):
					bad += 1
				if r.whole:
					break
			if rig.field.hex_clean[c] == 1:
				break
	print("[c288] consistency: blocks=%d bites=%d mismatches=%d" % [cs.size(), bites, bad])
	assert_eq(bad, 0)
	rig.free_crew(crew)
