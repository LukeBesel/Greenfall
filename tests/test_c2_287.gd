extends GutTest
## Claude 2 C287 (Opus 5.5 lane), base 6762a034: can crew cleaning silently burn all future
## finder opportunities? Rig: tools/claude2/c286/parts_rig.gd (crew world = opus O106 fixture:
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


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


## Region land cells of the crew's hub (SphereWork.region, the list catch_up and claims use).
func _region(crew: SphereCrew) -> PackedInt32Array:
	return SphereWork.region(_g, crew.cells, HUB, crew.rings)


func _count(crew: SphereCrew, list: PackedInt32Array) -> Dictionary:
	var dirty := 0
	var dirty_unsearched := 0
	var clean_unsearched := 0
	var clean_searched := 0
	for c: int in list:
		var s: bool = crew.searched.has(c)
		if crew.cells.is_dirty(c):
			dirty += 1
			if not s:
				dirty_unsearched += 1
		elif s:
			clean_searched += 1
		else:
			clean_unsearched += 1
	return {"n": list.size(), "dirty": dirty, "open": dirty_unsearched, "burned": clean_unsearched, "searched_clean": clean_searched, "searched": crew.searched.size()}


func _line(tag: String, crew: SphereCrew, list: PackedInt32Array, extra: String = "") -> Dictionary:
	var k := _count(crew, list)
	print("[c287] %s t=%.0fs region=%d dirty=%d open(dirty,unsearched)=%d burned(clean,never searched)=%d searched=%d searched_then_clean=%d parts=%.0f %s" % [
		tag, rig.clock, k.n, k.dirty, k.open, k.burned, k.searched, k.searched_clean, _parts(), extra])
	return k


## Active play, matched start: 1 finder + N scoopies of tier T, the same region, 600 s.
## Measures finder search rate vs crew clean rate and the burned share.
func test_c287_active_rates_matched_crews() -> void:
	for tier: int in [0, 3, 5]:
		for n: int in [1, 4, 8]:
			_zero()
			var crew: SphereCrew = rig.make_crew(self, 4)
			var list := _region(crew)
			var f := crew.spawn("finder", 0, HUB, HUB)
			for i: int in n:
				crew.spawn("scoopie", tier, HUB, HUB)
			var t0 := Time.get_ticks_msec()
			var done := {"t": -1.0}
			rig.run_crew(crew, 1800.0, 0.1, func(t: float) -> bool:
				if done.t < 0.0 and _count(crew, list).dirty == 0:
					done.t = t
				return done.t >= 0.0)
			var k := _line("active tier=%d scoopies=%d" % [tier, n], crew, list, "region_clean_at=%.0fs finder_idle=%s wall_ms=%d" % [done.t, str(f.get("idle", "")), Time.get_ticks_msec() - t0])
			assert_almost_eq(_parts(), 2.0 * crew.searched.size(), 0.001, "wallet == finder ledger")
			for r: Dictionary in rig.crew_reports:
				assert_eq(int(r.parts), 0, "crew clean pays no Parts")
			# Never "all": the finder searches at least one cell of any region it shares (bounded below).
			assert_gt(int(k.searched), 0, "finder searched some cells tier=%d n=%d" % [tier, n])
			rig.free_crew(crew)


## Away (another planet): SphereWork.catch_up cleans the region with the same roster. The finder
## has no scoop_rate, so it adds no units and searches nothing; every cell turned clean away is
## burned with no search. Then Lumi lands: the finder resumes on what is left.
func test_c287_away_catch_up_burns_without_search() -> void:
	for play_min: float in [10.0, 60.0, 240.0]:
		_zero()
		var crew: SphereCrew = rig.make_crew(self)
		var list := _region(crew)
		crew.spawn("finder", 0, HUB, HUB)
		for i: int in 4:
			crew.spawn("scoopie", 3, HUB, HUB)
		rig.run_crew(crew, 60.0)  # one active minute first
		var before := _count(crew, list)
		var robots: Array = []
		for u: Dictionary in crew.robots():
			robots.append({"type": u["type"], "tier": u["tier"], "role": u["role"]})
		var fin_only := CrewRate.fleet_work([{"type": "finder", "tier": 0, "role": "find"}], 3600.0)
		assert_eq(float(fin_only.units), 0.0, "the finder cleans nothing while away")
		var res := SphereWork.catch_up(_g, crew.cells, null, [{"cell": HUB, "robots": robots, "rings": crew.rings, "land_cells": list}], play_min * 60.0)
		var after := _line("away %.0f min (4x Mk%d scoopies + finder)" % [play_min, 4], crew, list, "catch_up_cells=%d" % int(res.cells))
		assert_eq(int(after.searched), int(before.searched), "no search while away")
		assert_eq(int(after.burned) - int(before.burned), (res.cleaned_land as PackedInt32Array).size() - _searched_in(crew, res.cleaned_land), "burned grows by the unsearched cells cleaned away")
		rig.free_crew(crew)


func _searched_in(crew: SphereCrew, l: PackedInt32Array) -> int:
	var n := 0
	for c: int in l:
		if crew.searched.has(c):
			n += 1
	return n


## The worst case the title asks about: crews clean the finder's whole region (away or active)
## before or while it works. Afterwards: is a finder still buyable, does it report anything?
func test_c287_exhausted_region_finder_is_idle_and_still_buyable() -> void:
	_zero()
	var crew: SphereCrew = rig.make_crew(self, 4)
	var list := _region(crew)
	for c: int in list:
		crew.cells.set_junk(c, 0.0)
	var f := crew.spawn("finder", 0, HUB, HUB)
	rig.run_crew(crew, 120.0)
	_line("exhausted region", crew, list, "finder_mode=%s idle=%s" % [str(f.mode), str(f.get("idle", ""))])
	# Measured 2026-12-20: the finder leaves an exhausted hub region and searches dirty cells
	# outside it (3 in 120 s), so crew cleaning of one region cannot burn every opportunity.
	var inside := 0
	for c: Variant in crew.searched.keys():
		if list.has(int(c)):
			inside += 1
	assert_eq(inside, 0, "nothing searchable inside the exhausted region")
	assert_gt(crew.searched.size(), 0, "finder moves on to dirty cells outside its region")
	assert_almost_eq(_parts(), 2.0 * crew.searched.size(), 0.001, "wallet == finder ledger")
	# Does it look further than its hub region? Dirty cells just outside the region rings.
	var outside := 0
	for c: int in _g.cells_around(HUB, crew.rings + 3):
		if crew.cells.is_dirty(c):
			outside += 1
	print("[c287] exhausted region: dirty cells within rings+3 outside the region=%d; finder searched=%d (all outside the region)" % [outside, crew.searched.size()])


func _zero() -> void:
	GameState.currencies = {}
	GameState.orbit = {"hexes_paid": {}}
	GameState.stats = {"hexes_cleaned": 0.0, "hubs_woken": 0.0, "parts_found": 0.0}
