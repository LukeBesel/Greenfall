extends RefCounted
## O052: splits a planet's cold-load ground work into grid cache, geosphere cache, shell map,
## seed-dependent survey/terrain, chunk mesh vs collision (worker and main-thread halves) and a
## town-scale path search, each in fresh (cache file removed, in-memory cache cleared) and cached
## (file present, in-memory cache cleared) form. Production calls only; nothing is patched.
##
##   godot --headless --path . -s res://tools/opus/o052/run_split_bench.gd -- \
##       --planets=verdance,ochre,tidewell,rime,anvil --reps=3 [--seed=4471]
##
## Prints one "[o052] {json}" line per planet and rep. Deletes only the cache files it names, in
## the user:// of the XDG_DATA_HOME it runs under (use a disposable one).

const COLLIDE_M: float = 70.0  # SphereStreamer.collide_m
const NEAR_M: float = 300.0    # LOD 0 ring sampled for mesh cost
var _root: Node


func main(root: Node) -> void:
	_root = root
	var args := {}
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var planets: PackedStringArray = str(args.get("planets", "verdance,ochre,tidewell,rime,anvil")).split(",")
	var reps: int = int(args.get("reps", "1"))
	var seed_override: int = int(args.get("seed", "-1"))
	for r: int in reps:
		for pid: String in planets:
			print("[o052] " + JSON.stringify(bench(pid, seed_override, r)))


static func _rm(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func _ms(t0: int) -> float:
	return (Time.get_ticks_usec() - t0) / 1000.0


func bench(pid: String, seed_override: int, rep: int) -> Dictionary:
	var spec: Dictionary = GlobeSpec.of(pid)
	PlanetCfg.use_planet(pid)
	var f: int = int(spec["frequency"])
	var sd: int = seed_override if seed_override >= 0 else int(spec.get("seed", 4471))
	var lv: int = SphereGrid.level_of_freq(f)
	var out := {"planet": pid, "rep": rep, "freq": f, "level": lv, "seed": sd}
	# --- Grid cache (seed independent) ---------------------------------------------------
	var gpath: String = ("user://sphere_grid_%d.bin" % lv) if lv >= 0 else ("user://sphere_grid_f%d.bin" % f)
	_rm(gpath)
	SphereGrid._mem.clear()
	var t0: int = Time.get_ticks_usec()
	var grid: SphereGrid = SphereGrid.for_freq(f, GlobeSpec.HEX_M)
	out["grid_fresh_ms"] = _ms(t0)
	SphereGrid._mem.clear()
	t0 = Time.get_ticks_usec()
	grid = SphereGrid.for_freq(f, GlobeSpec.HEX_M)
	out["grid_cached_ms"] = _ms(t0)
	out["grid_bytes"] = FileAccess.get_file_as_bytes(gpath).size()
	# --- GeoSphere (level planets only: PlanetData's own grid) ---------------------------
	var geo: GeoSphere
	if lv >= 0:
		var gs: String = "user://geosphere_%d.bin" % lv
		_rm(gs)
		t0 = Time.get_ticks_usec()
		geo = GeoSphere.cached(lv)
		out["geo_fresh_ms"] = _ms(t0)
		t0 = Time.get_ticks_usec()
		geo = GeoSphere.cached(lv)
		out["geo_cached_ms"] = _ms(t0)
		t0 = Time.get_ticks_usec()
		var derived: GeoSphere = GeoSphere.from_grid(grid)
		out["geo_from_grid_ms"] = _ms(t0)
		out["geo_from_grid_identical"] = derived.centers == geo.centers and derived.neighbor_start == geo.neighbor_start \
			and derived.neighbor_list == geo.neighbor_list and derived.tris == geo.tris
	else:
		t0 = Time.get_ticks_usec()
		geo = GeoSphere.from_grid(grid)
		out["geo_from_grid_ms"] = _ms(t0)
	# --- Survey + terrain (seed dependent, never cached) ---------------------------------
	t0 = Time.get_ticks_usec()
	var planet := PlanetData.new(sd, lv, GlobeSpec.HEX_M) if lv >= 0 else PlanetData.new(sd, 0, GlobeSpec.HEX_M, geo)
	var terrain := SphereTerrain.new(grid, sd)
	planet.generate()
	var sorted_e: PackedFloat32Array = planet.elevation.duplicate()
	sorted_e.sort()
	terrain.set_cell_elevation(planet.elevation, 14.0, sorted_e[int(sorted_e.size() * 0.25)])
	out["survey_terrain_ms"] = _ms(t0)
	if lv >= 0:  # would surveying on GeoSphere.from_grid(grid) (no geosphere cache) give the same world?
		var alt := PlanetData.new(sd, 0, GlobeSpec.HEX_M, GeoSphere.from_grid(grid))
		alt.generate()
		out["survey_same_on_from_grid"] = _same_world(alt, planet)
		# The start-town ground passes that walk neighbours (OrbitPlanet.build order), on copies.
		if JourneyGround.applies(pid) and not planet.hubs.is_empty():
			var ref := PlanetData.new(sd, lv, GlobeSpec.HEX_M)
			ref.generate()
			var sea: float = sorted_e[int(sorted_e.size() * 0.25)]
			JourneyGround.dry_home(ref, ref.hubs[0], sea)
			JourneyGround.dry_home(alt, alt.hubs[0], sea)
			var others: Array = Array(ref.hubs.slice(1))
			var r1: Dictionary = BellfordRiver.carve(ref, ref.hubs[0], sea, others) if BellfordRiver.applies(pid) else {}
			var r2: Dictionary = BellfordRiver.carve(alt, alt.hubs[0], sea, others) if BellfordRiver.applies(pid) else {}
			out["town_ground_same_on_from_grid"] = _same_world(alt, ref) and JSON.stringify(r1) == JSON.stringify(r2)
	var cells := SphereCells.new(grid.cell_count())
	# --- Far shell map (seed independent cache) ------------------------------------------
	var sh := SphereShell.new(grid, cells, terrain, 5, PackedInt32Array(), true)
	sh.coarse = SphereGrid.cached(mini(5, grid.level))
	var mpath: String = "user://sphere_shell_map_%d_%d.bin" % [grid.cell_count(), sh.coarse.cell_count()]
	_rm(mpath)
	t0 = Time.get_ticks_usec()
	sh._map_cells()
	out["shell_map_fresh_ms"] = _ms(t0)
	t0 = Time.get_ticks_usec()
	sh._map_cells()
	out["shell_map_cached_ms"] = _ms(t0)
	# --- Chunks round the start hub: mesh vs collision ----------------------------------
	var hub: int = planet.hubs[0] if not planet.hubs.is_empty() else 0
	var dir: Vector3 = grid.centers[hub]
	var near: PackedInt32Array = grid.chunks_within(dir, NEAR_M)
	var col: PackedInt32Array = grid.chunks_within(dir, COLLIDE_M)
	var warp: Array = []
	for k: int in 3:
		var nz := FastNoiseLite.new()
		nz.seed = terrain.seed_value + 300 + k
		nz.frequency = 1.0 / 26.0
		warp.append(nz)
	var mesh_us := PackedInt64Array()
	var faces_us := PackedInt64Array()
	var upload_us := PackedInt64Array()
	var shape_us := PackedInt64Array()
	var body_us := PackedInt64Array()
	var host := Node3D.new()
	_root.add_child(host)
	for c: int in near:
		var a := _job(c, grid, terrain, cells, warp, false)
		a.run()
		mesh_us.append(a.build_us)
		var tu: int = Time.get_ticks_usec()
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a.verts
		arr[Mesh.ARRAY_NORMAL] = a.normals
		arr[Mesh.ARRAY_TEX_UV2] = a.uv2
		arr[Mesh.ARRAY_INDEX] = a.indices
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		upload_us.append(Time.get_ticks_usec() - tu)
		if not col.has(c):
			continue
		var b := _job(c, grid, terrain, cells, warp, true)
		b.run()
		faces_us.append(maxi(0, b.build_us - a.build_us))
		var ts: int = Time.get_ticks_usec()
		var shp := ConcavePolygonShape3D.new()
		shp.backface_collision = true
		shp.set_faces(b.faces)
		shape_us.append(Time.get_ticks_usec() - ts)
		var tb: int = Time.get_ticks_usec()
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = shp
		body.add_child(cs)
		host.add_child(body)
		body_us.append(Time.get_ticks_usec() - tb)
	host.queue_free()
	out["chunks_near"] = near.size()
	out["chunks_collide"] = col.size()
	out["mesh_worker_ms"] = _sum(mesh_us) / 1000.0
	out["mesh_worker_max_ms"] = _max(mesh_us) / 1000.0
	out["mesh_upload_ms"] = _sum(upload_us) / 1000.0
	out["collision_faces_worker_ms"] = _sum(faces_us) / 1000.0
	out["collision_shape_ms"] = _sum(shape_us) / 1000.0
	out["collision_shape_max_ms"] = _max(shape_us) / 1000.0
	out["collision_body_insert_ms"] = _sum(body_us) / 1000.0
	# --- Path: cell A* from the start hub to the next hub (Bellford's bank route call) ----
	if planet.hubs.size() > 1:
		t0 = Time.get_ticks_usec()
		var p: PackedInt32Array = SpherePath.astar_grid(grid, hub, planet.hubs[1], Callable(), 200000)
		out["hub_path_ms"] = _ms(t0)
		out["hub_path_cells"] = p.size()
	return out


static func _same_world(a: PlanetData, b: PlanetData) -> bool:
	return a.elevation == b.elevation and a.state == b.state and a.junk == b.junk and a.biome == b.biome and a.hubs == b.hubs


static func _job(c: int, grid: SphereGrid, terrain: SphereTerrain, cells: SphereCells, warp: Array, collide: bool) -> SphereChunkJob:
	var j := SphereChunkJob.new()
	j.chunk = c
	j.lod = 0
	j.grid = grid
	j.terrain = terrain
	j.state = cells.state
	j.warp = warp
	j.want_collision = collide
	j.want_outlines = false
	return j


static func _sum(a: PackedInt64Array) -> int:
	var s: int = 0
	for v: int in a:
		s += v
	return s


static func _max(a: PackedInt64Array) -> int:
	var m: int = 0
	for v: int in a:
		m = maxi(m, v)
	return m
