extends GutTest
## O052: on-disk ground caches (grid, frequency grid, geosphere, far-shell map) against fresh
## generation, their cache keys, and seed independence. Production calls only. Small levels /
## frequencies so the suite runs in seconds; the key logic is the same at every size.
## Writes only user://o052_* files (removed after each test).

const LV: int = 4      # level grid (2,562 cells)
const FQ: int = 13     # lattice grid (non power of two, 1,692 cells)
var _paths: Array[String] = []


func after_each() -> void:
	for p: String in _paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	_paths.clear()


func _p(name: String) -> String:
	var p: String = "user://o052_%s.bin" % name
	_paths.append(p)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)
	return p


static func _grid_equal(a: SphereGrid, b: SphereGrid) -> bool:
	return a.level == b.level and a.freq == b.freq and a.centers == b.centers and a.nbr_count == b.nbr_count \
		and a.nbr == b.nbr and a.cell_tri == b.cell_tri and a.tris == b.tris and a.tri_center == b.tri_center \
		and a.cell_chunk == b.cell_chunk and a.chunk_start == b.chunk_start and a.chunk_cells == b.chunk_cells \
		and a.chunk_radius == b.chunk_radius and a.chunk_center == b.chunk_center and a._bucket == b._bucket \
		and a._bucket_m == b._bucket_m and a.chunk_level == b.chunk_level


# --- Fresh == cached -----------------------------------------------------------------------

func test_level_grid_cache_round_trip_equals_fresh() -> void:
	var path := _p("grid_lv")
	var fresh := SphereGrid.new()
	fresh.generate(LV)
	fresh.save_cache(path)
	var loaded := SphereGrid.new()
	assert_true(loaded.load_cache(path, LV), "a just-written level cache loads")
	assert_true(_grid_equal(fresh, loaded), "every array and the chunk layout match fresh generation")


func test_freq_grid_cache_round_trip_equals_fresh() -> void:
	var path := _p("grid_fq")
	var fresh := SphereGrid.new()
	fresh.generate_freq(FQ)
	fresh.save_cache_freq(path)
	var loaded := SphereGrid.new()
	assert_true(loaded.load_cache_freq(path, FQ), "a just-written frequency cache loads")
	assert_true(_grid_equal(fresh, loaded), "every array and the lattice chunk centres match fresh generation")


func test_production_cached_freq_fresh_then_disk_equal() -> void:
	# The real entry point: user://sphere_grid_f<FQ>.bin, written on the first call, read after.
	var path: String = "user://sphere_grid_f%d.bin" % FQ
	_paths.append(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	SphereGrid._mem.erase("f%d" % FQ)
	var a: SphereGrid = SphereGrid.cached_freq(FQ)
	assert_true(FileAccess.file_exists(path), "first call wrote the cache")
	SphereGrid._mem.erase("f%d" % FQ)
	var b: SphereGrid = SphereGrid.cached_freq(FQ)
	assert_true(_grid_equal(a, b), "a process that reads the cache gets the grid a fresh process built")
	SphereGrid._mem.erase("f%d" % FQ)


# --- Cache keys reject other grids --------------------------------------------------------

func test_level_cache_rejects_other_level_and_version() -> void:
	var path := _p("grid_key")
	var g := SphereGrid.new()
	g.generate(LV)
	g.save_cache(path)
	assert_false(SphereGrid.new().load_cache(path, LV + 1), "a level-4 file is not a level-5 grid")
	assert_false(SphereGrid.new().load_cache(path, LV - 1), "nor a level-3 grid")
	# Same file with the version word bumped (what an old build's file looks like to a new one).
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	bytes.encode_u32(0, SphereGrid.CACHE_VERSION + 1)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	assert_false(SphereGrid.new().load_cache(path, LV), "another CACHE_VERSION is rebuilt, not read")


func test_freq_cache_rejects_other_frequency() -> void:
	var path := _p("grid_fkey")
	var g := SphereGrid.new()
	g.generate_freq(FQ)
	g.save_cache_freq(path)
	assert_false(SphereGrid.new().load_cache_freq(path, FQ + 1), "f=13 file is not an f=14 grid")


func test_truncated_level_cache_recovers_through_production_cached() -> void:
	# A half-written / damaged user://sphere_grid_<lv>.bin (atomic rename makes this rare: disk
	# damage or a copied profile). load_cache hits get_var() on short data, assigns Nil to a typed
	# packed array (script error), returns null -> cached() regenerates and rewrites the file.
	var path: String = "user://sphere_grid_%d.bin" % LV
	_paths.append(path)
	var g := SphereGrid.new()
	g.generate(LV)
	g.save_cache(path)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes.slice(0, bytes.size() / 2))
	f.close()
	SphereGrid._mem.erase(LV)
	var got: SphereGrid = SphereGrid.cached(LV)
	for e: Variant in get_errors():
		e.handled = true  # expected: "Trying to assign value of type 'Nil'" + get_var short read
	assert_true(_grid_equal(got, g), "the grid handed out is the freshly generated one, not the half file")
	assert_eq(FileAccess.get_file_as_bytes(path).size(), bytes.size(), "and the cache was rewritten whole")
	SphereGrid._mem.erase(LV)


# --- Seed independence: nothing seed-dependent is cached -------------------------------------

func test_grid_cache_is_seed_independent_and_terrain_follows_seed() -> void:
	var g1 := SphereGrid.new()
	g1.generate(LV)
	g1.radius_m = SphereGrid.radius_for(LV, 10.0)
	var before: PackedVector3Array = g1.centers.duplicate()
	var t_a := SphereTerrain.new(g1, 4471)
	var t_b := SphereTerrain.new(g1, 9001)
	var differs: bool = false
	for i: int in range(0, g1.cell_count(), 97):
		if not is_equal_approx(t_a.height(g1.centers[i]), t_b.height(g1.centers[i])):
			differs = true
			break
	assert_true(differs, "a changed seed changes the ground (terrain is rebuilt, never cached)")
	assert_eq(g1.centers, before, "building terrains for two seeds leaves the shared grid untouched")


# --- GeoSphere vs SphereGrid (PlanetData's ids must equal the streamer's) --------------------

func test_geosphere_matches_sphere_grid_and_from_grid() -> void:
	var geo := GeoSphere.new(LV)
	geo.generate()
	var sg := SphereGrid.new()
	sg.generate(LV)
	var derived: GeoSphere = GeoSphere.from_grid(sg)
	assert_eq(geo.centers, derived.centers, "same ids and centres")
	assert_eq(geo.neighbor_start, derived.neighbor_start, "same CSR offsets")
	assert_eq(geo.tris, derived.tris, "same triangles")
	# Neighbour lists hold the same cells in the same (CCW) direction, but start at another
	# neighbour: a cyclic rotation, every cell. Code that reads neighbour k by index would see
	# different cells, so swapping GeoSphere.cached for from_grid is not a free change.
	var rotated: int = 0
	for i: int in geo.cell_count():
		var a: PackedInt32Array = geo.neighbors(i)
		var b: PackedInt32Array = derived.neighbors(i)
		var k: int = Array(b).find(a[0])
		var r := PackedInt32Array()
		for j: int in b.size():
			r.append(b[(k + j) % b.size()])
		if k >= 0 and r == a and a != b:
			rotated += 1
	assert_eq(rotated, geo.cell_count(), "every cell's neighbour list is a rotation (same set, same direction, other start)")


# --- Findings: caches whose key cannot see a content change --------------------------------
# These pin the CURRENT behaviour. If the proposed keys land they flip; update them then.

func test_finding_geosphere_cache_key_is_level_only() -> void:
	var path := _p("geo_stale")
	var geo := GeoSphere.new(LV)
	geo.generate()
	# A file that an older generator could have written: same level, same size, other ids.
	var c: PackedVector3Array = geo.centers.duplicate()
	var tmp: Vector3 = c[20]
	c[20] = c[21]
	c[21] = tmp
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_32(LV)
	f.store_var(c)
	f.store_var(geo.neighbor_start)
	f.store_var(geo.neighbor_list)
	f.store_var(geo.tris)
	f.close()
	var loaded := GeoSphere.new(LV)
	assert_true(loaded.load_cache(path), "FINDING: geosphere_<lv>.bin has no version: different ids are accepted")
	assert_ne(loaded.centers, geo.centers, "and PlanetData would survey cells the SphereGrid numbers differently")


func test_finding_shell_map_cache_key_is_counts_only() -> void:
	var sg := SphereGrid.new()
	sg.generate(LV)
	var co := SphereGrid.new()
	co.generate(2)
	var path := _p("shell_stale")
	var nf: int = sg.cell_count()
	var nc: int = co.cell_count()
	var owner := PackedInt32Array()
	owner.resize(nf)  # every fine cell owned by coarse cell 0: wrong, but the right sizes
	var start := PackedInt32Array()
	start.resize(nc + 1)
	start.fill(nf)
	start[0] = 0
	var members := PackedInt32Array(range(nf))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_var([nf, nc, owner, start, members])
	f.close()
	var sh := SphereShell.new(sg, SphereCells.new(nf), SphereTerrain.new(sg), 2, PackedInt32Array(), true)
	assert_true(sh._load_map(path, nf, nc), "FINDING: sphere_shell_map_<nf>_<nc>.bin has no version: any same-size map is accepted")
