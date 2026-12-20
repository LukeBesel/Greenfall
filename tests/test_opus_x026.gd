extends GutTest
## [X026] Parked worlds: CradleMode.park_caches (the proposed diff in docs/opus/X026.md) lets go of
## every globe grid and the path search's scratch, and what is made again is the same. On the base
## (no park_caches) the retention itself is asserted and the fix checks are pending.

func _park() -> bool:
	var scr: GDScript = load("res://systems/cradle_mode.gd")
	for m: Dictionary in scr.get_script_method_list():
		if m["name"] == "park_caches":
			scr.call("park_caches")
			return true
	return false


func _hash(g: SphereGrid) -> String:
	return "%d/%d/%d/%d" % [hash(g.centers.to_byte_array()), hash(g.nbr.to_byte_array()), hash(g.cell_tri.to_byte_array()), g.cell_count()]


func test_grids_are_kept_per_world_on_base() -> void:
	SphereGrid.cached(5)
	SphereGrid.cached_freq(20)
	assert_true(SphereGrid._mem.has(5) and SphereGrid._mem.has("f20"), "a grid stays in SphereGrid._mem once made")


func test_park_drops_grids_and_rebuild_is_identical() -> void:
	var a := _hash(SphereGrid.cached(5))
	var b := _hash(SphereGrid.cached_freq(20))
	if not _park():
		pending("base: no CradleMode.park_caches (X026 diff not applied)")
		return
	assert_eq(SphereGrid._mem.size(), 0, "parked: no grid kept")
	assert_eq(_hash(SphereGrid.cached(5)), a, "level grid read again is the same")
	assert_eq(_hash(SphereGrid.cached_freq(20)), b, "freq grid read again is the same")


func test_path_scratch_dropped_and_paths_same() -> void:
	var g := SphereGrid.cached(5)
	var p1 := SpherePath.astar_grid(g, 0, 400)
	assert_gt(p1.size(), 1)
	assert_gte(SpherePath._seen.size(), g.cell_count(), "scratch sized to the grid")
	if not _park():
		pending("base: no CradleMode.park_caches (X026 diff not applied)")
		return
	assert_eq(SpherePath._seen.size(), 0, "parked: scratch released")
	assert_eq(SpherePath.astar_grid(SphereGrid.cached(5), 0, 400), p1, "same path after the scratch is made again")
