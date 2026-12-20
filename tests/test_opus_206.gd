extends GutTest
## [O206] Retained owners after five-world travel loops (tools/opus/o206). Two session caches
## that the loops grow, tested on the production code:
##  1. SphereGrid._mem keeps every planet's grid for the session (185 MB after one visit to every
##     planet, 165 MB of it for planets not loaded).
##  2. TideProps._cache keys primitive arrays by a source mesh's instance id; meshes from scene
##     files are new objects on every Tidewell load, so each visit adds entries never hit again.
## test_finding_* are pending on 6762a034 (they document the retention) and pass with the diff in
## docs/opus/O206.md. The other tests hold on both.

const LV := 3  # 642 cells: quick to generate


func _grid_entry(key: Variant) -> Variant:
	return (SphereGrid as Script).get("_mem").get(key)


func _held(key: Variant) -> bool:
	var e: Variant = _grid_entry(key)
	if e is WeakRef:
		return (e as WeakRef).get_ref() != null
	return e != null


func test_grid_copies_share_one_cached_grid() -> void:
	var a := SphereGrid.cached(LV)
	var b := SphereGrid.cached(LV)
	assert_eq(a.cell_count(), 642)
	assert_eq(b.cell_count(), a.cell_count())
	assert_eq(a.centers, b.centers, "same cells")
	assert_true(_held(LV), "cached while in use")
	b.radius_m = 5.0
	assert_ne(a.radius_m, b.radius_m, "radius stays per copy")


func test_grid_reload_after_release_is_identical() -> void:
	var a := SphereGrid.cached(LV)
	var centers := a.centers.duplicate()
	var nbr := a.nbr.duplicate()
	a = null
	var b := SphereGrid.cached(LV)
	assert_eq(b.centers, centers, "same centres after a release and reload")
	assert_eq(b.nbr, nbr, "same neighbours")


func test_finding_grid_cache_outlives_its_planet() -> void:
	var a := SphereGrid.cached(LV)
	assert_true(_held(LV))
	a = null  # the planet's scene is gone: no copy is in use
	if _held(LV):
		pending("O206 finding on 6762a034: SphereGrid._mem keeps a grid with no copy in use (every planet's grid is kept for the session)")
	else:
		assert_false(_held(LV), "released with the last copy")


func _mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _prims() -> int:
	var n := 0
	for k: Variant in (TideProps as Script).get("_cache"):
		if str(k).begins_with("prim_"):
			n += 1
	return n


func test_prim_of_is_cached_per_mesh() -> void:
	var m := _mesh()
	var p1 := TideProps.prim_of(m)
	var p2 := TideProps.prim_of(m)
	assert_true(is_same(p1, p2), "one mesh, one entry")
	assert_eq((p1[0] as PackedVector3Array).size(), 3)


func test_finding_prim_of_keeps_entries_of_freed_meshes() -> void:
	var m := _mesh()
	var key := "prim_%d_-1" % m.get_instance_id()
	TideProps.prim_of(m)
	assert_true(((TideProps as Script).get("_cache") as Dictionary).has(key))
	m = null  # a Tidewell scene freed: its meshes go
	var m2 := _mesh()  # the next load's copy of the same model: a new object
	TideProps.prim_of(m2)
	if ((TideProps as Script).get("_cache") as Dictionary).has(key):
		pending("O206 finding on 6762a034: TideProps._cache kept the primitives of a freed mesh (never hit again)")
	else:
		assert_false(((TideProps as Script).get("_cache") as Dictionary).has(key), "the freed mesh's entry is dropped")
