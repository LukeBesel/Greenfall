extends GutTest
## O039 (docs/opus/O039.md): administrative sections (hub regions) and what counts.
## The live-game census is tools/opus/o039/section_probe.gd (all five worlds). These tests pin
## the production rules it relies on, on the real SphereGrid / SiteManager / SphereWork code:
##  - a cell shared by two sections counts once for the planet but in both section counts,
##    and region_at() honours the preferred section (no shipped seed overlaps today: a guard);
##  - land outside every section never counts for the planet %;
##  - the crews' work section (SphereWork.rings_for, a distance disc) is a different shape and
##    size from the counted section (SiteManager.REGION_RINGS hex rings) on every world.

const StubGlobe := preload("res://tools/opus/o039/stub_globe.gd")

var _grid: SphereGrid


func before_all() -> void:
	_grid = SphereGrid.for_freq(128, GlobeSpec.HEX_M)  # Verdance's grid (level 7)


func _sm(site_cells: Array[int]) -> SiteManager:
	var cells := SphereCells.new(_grid.cell_count())
	var globe: Node3D = StubGlobe.new()
	globe.grid = _grid
	globe.cells = cells
	add_child_autofree(globe)
	var sm := SiteManager.new()
	globe.add_child(sm)
	var sites: Array[Dictionary] = []
	for c: int in site_cells:
		sites.append({"cell": c, "index": sites.size()})
	sm.setup(globe, "verdance", sites)
	return sm


func _far_cell(from: int, rings: int) -> int:
	return _grid.cells_around(from, rings)[-1]


func test_overlap_counts_once_for_planet_and_twice_by_section() -> void:
	var a := _grid.cell_at(Vector3(0.2, 0.9, 0.3).normalized())
	var b := _far_cell(a, 20)  # 20 rings apart: two 18-ring sections share a lens of cells
	var sm := _sm([a, b])
	var ra: PackedInt32Array = sm.regions[0]
	var rb: PackedInt32Array = sm.regions[1]
	var union: Dictionary = {}
	var shared: Array[int] = []
	for c: int in ra:
		union[c] = true
	for c: int in rb:
		if union.has(c):
			shared.append(c)
		union[c] = true
	assert_gt(shared.size(), 0, "fixture: the two sections overlap")
	var pc := sm.planet_counts()
	assert_eq(pc.y, union.size(), "planet % counts every section cell once")
	var sum := sm.region_counts(0).y + sm.region_counts(1).y
	assert_eq(sum - pc.y, shared.size(), "per-section counts each count the shared cells")
	var s0: int = shared[0]
	assert_eq(sm.region_at(s0), 0, "first section owns a shared cell")
	assert_eq(sm.region_at(s0, 1), 1, "the preferred section still claims its shared cell")
	assert_true(sm.counts_for_pct(s0, true))
	# Cleaning one shared cell moves both sections' clean counts and the planet's by one.
	sm.cells.set_junk(s0, 0.0)
	sm.cells.set_state(s0, 1)
	assert_eq(sm.region_counts(0).x, 1)
	assert_eq(sm.region_counts(1).x, 1)
	assert_eq(sm.planet_counts().x, 1)


func test_land_outside_every_section_never_counts() -> void:
	var a := _grid.cell_at(Vector3(-0.4, 0.5, 0.7).normalized())
	var sm := _sm([a])
	var outside := _far_cell(a, SiteManager.REGION_RINGS + 1)
	assert_false(sm.counts_for_pct(outside, true), "ring 19 is in no section")
	assert_eq(sm.region_at(outside), -1)
	var before := sm.planet_counts()
	sm.cells.set_junk(outside, 0.0)
	sm.cells.set_state(outside, 1)
	sm.cells.refresh_all()
	assert_eq(sm.planet_counts(), before, "cleaning unassigned land moves no goal")


func test_sections_from_cells_around_hold_no_repeats() -> void:
	for c: int in [0, 11, _grid.cell_at(Vector3(0.5, 0.5, 0.7).normalized())]:  # 0 and 11 are pentagons
		var r := _grid.cells_around(c, SiteManager.REGION_RINGS)
		var d: Dictionary = {}
		for k: int in r:
			d[k] = true
		assert_eq(d.size(), r.size(), "cell %d: no repeated cell in its section" % c)


## Characterises the shipped boundary mismatch (passes on 6762a034).
func test_crew_section_is_not_the_counted_section() -> void:
	var want := {"verdance": 16, "ochre": 15, "tidewell": 19, "rime": 20, "anvil": 23}
	for pid: String in want:
		var spec: Dictionary = GlobeSpec.of(pid)
		var r := SphereWork.region_rings(SphereGrid.cells_at_freq(int(spec["frequency"])), int(spec["hub_count"]))
		assert_eq(r, int(want[pid]), "%s crew rings" % pid)
		assert_ne(r, SiteManager.REGION_RINGS, "%s: crews and the planet %% use different sections" % pid)
	# On Verdance's grid the crew's claim disc (SphereCrew.region_m) misses counted corner cells
	# and reaches uncounted ones, for an ordinary hub.
	var hub := _grid.cell_at(Vector3(0.2, 0.9, 0.3).normalized())
	var lim := (16 + 0.5) * 17.35
	var counted: Dictionary = {}
	var missed := 0
	for c: int in _grid.cells_around(hub, SiteManager.REGION_RINGS):
		counted[c] = true
		if _grid.distance_m(c, hub) >= lim:
			missed += 1
	var extra := 0
	for c: int in _grid.cells_around(hub, SiteManager.REGION_RINGS + 3):
		if not counted.has(c) and _grid.distance_m(c, hub) < lim:
			extra += 1
	gut.p("verdance grid hub %d: %d counted cells outside the crew disc, %d uncounted cells inside it" % [hub, missed, extra])
	assert_gt(missed, 0, "counted cells beyond every claim of this hub's crew")
