class_name OrbitPlanet
extends Node3D
## [orbB] Phase B: one planet as a walkable globe, the world the slice builds on under --orbit
## (scenes/slice_orbit.gd). The globe core of phase A's VerdanceGlobe as a reusable node:
## survey data (PlanetData level 7, 163,842 cells), SphereGrid + SphereTerrain, per-cell state
## (SphereCells), the streamer, the walk surface, scoopable junk (SphereField + SphereJunkView),
## hub sites and radial gravity. No player, camera or HUD: the slice owns those.
## Cell ids are the survey ids everywhere (hologram, maps, saves).
##
## Split for the phase B-E helpers:
## - OrbitDay  (planet/orbit/orbit_day.gd): sky, suns, real day/night sides (orbE).
## - OrbitCrews (planet/orbit/orbit_crews.gd): the SphereBot graph and far crews (orbC).
## - Sites: _place_hubs / build_start_site here until PlanetEnvs.build_site lands (orbD).

const WATER: int = 5
const START_SITE_M: float = 140.0  # start pad radius (the yard and its blocks)
const HUB_SITE_M: float = 82.0  # [orbD] a ruin_block site prefab is 108 m square (corners at 76 m)
const VERDANCE_HUB_SITE_M: float = 120.0  # [v3city] Verdance's hub towns (VerdanceSite.HUB_TOWN_R + a margin)
const SITE_BLEND_M: float = 40.0

var seed_value: int = 4471
var spec: Dictionary = GlobeSpec.DEFAULT  # GlobeSpec.of(planet id): frequency, hub_count, radius
var planet: PlanetData
var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var streamer: SphereStreamer
var surface: SphereSurface
var swarm: SphereSwarm
var field: SphereField
var junk_view: SphereJunkView
var hubs: Array[int] = []
var sites: Array[Dictionary] = []
var start_site: Node3D
var site_manager: SiteManager  # [orbD] every hub's site prefab (planet/sites/)
var planet_id: String = "verdance"  # [orbD] which planet's site prefabs
var stats: Dictionary = {}
var _shore_cell: int = -1
## Bodies the streamer keeps 3D around (key -> Node3D); "view" is the camera.
var trackers: Dictionary = {}
var view_camera: Callable  # -> Vector3: where the camera is (for the "view" centre)
var _junk_dirty: bool = true


## Builds the globe of `p_spec` (GlobeSpec.of: frequency, hub_count). planet_state /
## cells_state are saved dicts (empty for a new game). n_hubs < 0: the spec's hub count.
## site_cells: a save's pads, in order (empty: pick them from the survey). before_field: called
## once the cells and sites exist, before the field reads them (old-save migration).
func build(p_seed: int, p_spec: Dictionary = GlobeSpec.DEFAULT, n_hubs: int = -1, planet_state: Dictionary = {}, cells_state: Dictionary = {}, site_cells := PackedInt32Array(), before_field := Callable()) -> void:
	seed_value = p_seed
	spec = p_spec
	var f: int = int(spec.get("frequency", GlobeSpec.VERDANCE_FREQ))
	var site_count: int = n_hubs if n_hubs > 0 else int(spec.get("hub_count", 10))
	var second: int = _shore_site(site_count)
	_shore_cell = -1
	var t0: int = Time.get_ticks_msec()
	# [v5load] The grid cache read (0.6 s), the survey and the terrain's elevation are pure data: behind
	# the loading screen they all run on a worker thread while the bar keeps moving.
	var survey := func() -> void:
		grid = SphereGrid.for_freq(f, GlobeSpec.HEX_M)
		stats["grid_load_ms"] = Time.get_ticks_msec() - t0  # [orbE]
		var lv: int = SphereGrid.level_of_freq(f)
		# The survey runs on the same cells: level grids keep their GeoSphere, others share this grid.
		planet = PlanetData.new(seed_value, lv, GlobeSpec.HEX_M) if lv >= 0 else PlanetData.new(seed_value, 0, GlobeSpec.HEX_M, GeoSphere.from_grid(grid))
		terrain = SphereTerrain.new(grid, seed_value)
		planet.generate()
		# The survey's elevation lifts the macro terrain: lakes sit low, hills read from Command view.
		var sorted_e: PackedFloat32Array = planet.elevation.duplicate()
		sorted_e.sort()
		var sea: float = sorted_e[int(sorted_e.size() * 0.25)]
		if shore_v >= 1 and JourneyGround.applies(str(spec.get("id", "verdance"))) and not planet.hubs.is_empty():  # [journey] no lake in the start town (new games)
			stats["home_dried"] = JourneyGround.dry_home(planet, planet.hubs[0], sea, shore_v)
		BellfordRiver.live = {}
		if bellford_v >= 1 and BellfordRiver.applies(str(spec.get("id", "verdance"))) and not planet.hubs.is_empty():
			_prepare_wend(sea, site_count, second, planet_state)
			stats["river_cells"] = int(bellford.get("cells", 0))
			BellfordRiver.live = bellford
		if not planet_state.is_empty():
			planet.apply_dict(planet_state)
		terrain.set_cell_elevation(planet.elevation, 14.0, sea)
	if BuildBudget.active():
		await BuildBudget.join(BuildBudget.add_task(survey, "globe survey"))
	else:
		survey.call()
	stats["planet_ms"] = Time.get_ticks_msec() - t0
	BuildBudget.lap("globe survey")
	await BuildBudget.check("globe survey")
	var t1: int = Time.get_ticks_msec()
	# [orbE] The cells without from_planet's texture pass: refresh_all below writes it once.
	cells = SphereCells.new(planet.cell_count())
	cells.junk = planet.junk.duplicate()
	cells.state = planet.state.duplicate()
	cells.biome = planet.biome.duplicate()
	stats["grid_ms"] = Time.get_ticks_msec() - t1
	var tq: int = Time.get_ticks_msec()  # [orbE] load-time breakdown (docs/PERFORMANCE.md)
	_place_hubs(site_count, cells_state.is_empty(), site_cells)
	if not cells_state.is_empty() and not cells.apply_dict(cells_state):
		push_warning("[orbit] saved cells didn't match this planet; starting its state fresh.")
		_clear_sites()
	elif not cells_state.is_empty():
		for s: Dictionary in sites:  # [v10base] the far pads' keep-out (a fresh game adds it in _clear_site)
			_far_pad(s, int(s["index"]))
		if refill_old_pads:
			print("[orbit] far pads: %d cells round the far stations got their junk back (an older save)" % refill_far_pads())
	if before_field.is_valid():
		before_field.call(self)
	stats["hubs_ms"] = Time.get_ticks_msec() - tq
	BuildBudget.lap("globe hubs")
	await BuildBudget.check("globe hubs")  # [orbE]
	tq = Time.get_ticks_msec()
	cells.refresh_all()
	stats["refresh_ms"] = Time.get_ticks_msec() - tq
	BuildBudget.lap("globe cells")
	await BuildBudget.check("globe cells")  # [orbE]
	tq = Time.get_ticks_msec()
	if BuildBudget.active():  # [v5load] the per-cell ledger is pure data: on a worker thread behind the loader
		await BuildBudget.join(BuildBudget.add_task(func() -> void: field = SphereField.new(grid, terrain, cells, seed_value), "globe field"))
	else:
		field = SphereField.new(grid, terrain, cells, seed_value)
	_planet_junk(str(spec.get("id", planet_id)))
	var ko: YardKeepOut = yard_keep_out()  # [v1yard] junk right up to the pad's edge, small pieces near the start
	if ko == null and far_keep_out():  # [GF-057] a prefab planet's far pads: pieces keep off the pads only
		field.keep_out = far_keep_out().blocks
		field.part_avoid = far_keep_out().near_e_point
	if ko:
		field.keep_out = ko.blocks
		field.part_avoid = ko.near_e_point  # [v9a] no buried part by the bench, bin, scale or pod
		var c0: int = start_cell()
		for c: int in grid.cells_within(grid.centers[c0], StartArea.radius_m(), c0):  # [v8hex] data/start_area.json
			field.small_only[c] = true
		# [v9c] Round every far station's pad too (station_radius_m): its "clean N hexes here" step
		# must be doable with the starting Lift (no step on the card asks for Lift; at Lift 0 not one
		# hex within 100 m of any station could be finished).
		var sr: float = StartArea.station_radius_m()
		for i: int in range(1, sites.size()):
			if sr <= 0.0:
				break
			var ci: int = int(sites[i]["cell"])
			for c: int in grid.cells_within(grid.centers[ci], sr, ci):
				field.small_only[c] = true
	if DevHooks.has("far-pad-report"):
		_far_pad_report()
	stats["field_ms"] = Time.get_ticks_msec() - tq
	BuildBudget.lap("globe field")
	await BuildBudget.check("globe field")  # [orbE]
	surface = SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	swarm = SphereSwarm.new(surface)
	streamer = SphereStreamer.new()
	streamer.name = "Streamer"
	streamer.shell_city = planet.city
	add_child(streamer)
	OrbitQuality.apply_streamer(streamer, Settings.quality, grid.radius_m)  # [orbE] per-preset budgets
	tq = Time.get_ticks_msec()
	streamer.setup(grid, terrain, cells, null, true)
	terrain.bind_service_road(streamer.material)
	await streamer.build_shell_async()  # [v5load] data on a worker thread behind the loader
	stats["streamer_setup_ms"] = Time.get_ticks_msec() - tq
	BuildBudget.lap("globe shell")
	await BuildBudget.check("globe shell")  # [orbE]
	tq = Time.get_ticks_msec()
	streamer.near_changed.connect(_on_near_changed)
	junk_view = SphereJunkView.new()
	junk_view.name = "Junk"
	junk_view.setup(field)
	junk_view.coat = PlanetLook.junk_coat(str(spec.get("id", planet_id)))  # [planet-looks] alpha 0 (Verdance): no coat
	add_child(junk_view)
	_build_gravity()
	stats["junkview_ms"] = Time.get_ticks_msec() - tq
	stats["build_ms"] = Time.get_ticks_msec() - t0


## [planet-looks] The planet's own junk on the globe (PlanetLook.junk: data/planet_looks.json, then
## data/planets.json <id>.look.junk): its biome set (biome_model swaps pieces into it), its wrecks
## and its density. Verdance (biome "", density 1) leaves the field exactly as it was.
func _planet_junk(pid: String) -> void:
	var j: Dictionary = PlanetLook.junk(pid)
	field.density = maxf(0.0, float(j.get("density", 1.0)))
	var bs: Dictionary = PlanetLook.register_junk(pid)
	if bs.is_empty():
		return
	field.biome = str(j.get("biome", ""))
	field.biome_set = bs
	if bs.has("landmarks"):
		field.landmark_defs = Economy.landmarks_for(field.biome)
	print("[planet-looks] %s junk: set %s (swap %.2f), density %.2f, coat %s" % [pid, field.biome, float(bs.get("swap", 0.0)), field.density, PlanetLook.junk_coat(pid)])


# --- Hubs and sites -----------------------------------------------------------------------

## Do not pick a new pad on Continue. Both cuts of the river shipped in shore v2.
## Match the saved water mask to rebuild the right bank, heights and bridge as well.
func _prepare_wend(sea: float, count: int, second: int, saved: Dictionary) -> void:
	var home: int = planet.hubs[0]
	var others: Array = Array(planet.hubs.slice(1))
	var mask := PackedByteArray()
	if not saved.is_empty() and shore_v >= 2 and int(saved.get("seed", -1)) == planet.seed_value:
		mask = Marshalls.base64_to_raw(str(saved.get("state", "")))
	var restoring: bool = mask.size() == planet.cell_count()
	var survey: bool = not restoring and shore_v >= 4 and second > 0 and second < planet.hubs.size()
	var cands: Array = JourneyGround.shore_candidates(planet, _hub_picks(count), second) if survey else []
	# Snapshot the survey only if the alternate river could be needed.
	var before: Array = [planet.state.duplicate(), planet.elevation.duplicate(), planet.junk.duplicate(), planet.biome.duplicate()] if restoring or not cands.is_empty() else []
	bellford = BellfordRiver.carve(planet, home, sea, others)
	if restoring:
		if _matches_water(mask, bellford):
			return
	elif not cands.is_empty():
		_shore_cell = JourneyGround.choose_shore(planet, home, cands, bellford["carved"])
		if _shore_cell >= 0:
			return
	else:
		return
	var first: Dictionary = bellford
	var original: Array = [planet.state, planet.elevation, planet.junk, planet.biome]
	_restore_banks(before)
	bellford = BellfordRiver.carve(planet, home, sea, others, -float(first["side"]))
	if not restoring:
		_shore_cell = JourneyGround.choose_shore(planet, home, cands, bellford["carved"])
	var use_other: bool = _matches_water(mask, bellford) if restoring else _shore_cell >= 0
	if use_other:
		stats["river_side_flipped"] = true
	else:
		_restore_banks(original)
		bellford = first


func _matches_water(mask: PackedByteArray, river: Dictionary) -> bool:
	for c: int in river["carved"]:
		if mask[c] != WATER:
			return false
	return true


func _restore_banks(banks: Array) -> void:
	planet.state = banks[0]
	planet.elevation = banks[1]
	planet.junk = banks[2]
	planet.biome = banks[3]
	planet.recount()


func _hub_picks(n: int, saved := PackedInt32Array()) -> Array[int]:
	var picks: Array[int] = [planet.hubs[0]]
	if not saved.is_empty() and saved[0] >= 0 and saved[saved.size() - 1] < grid.cell_count():
		picks.assign(Array(saved))  # [orbB] the save's pads, whatever the hub picking does now
	while picks.size() < mini(n, planet.hubs.size()) and saved.is_empty():
		var best: int = -1
		var best_d: float = -1.0
		for h: int in planet.hubs:
			var d: float = INF
			for k: int in picks:
				d = minf(d, grid.centers[h].angle_to(grid.centers[k]))
			if d > best_d:
				best_d = d
				best = h
		picks.append(best)
	return picks


## Farthest-point subset of the survey's hub candidates, starting at the Junkyard Hub, each
## reserved as a level pad. fresh: clear the yard (the only clean ground at the start).
func _place_hubs(n: int, fresh: bool, saved := PackedInt32Array()) -> void:
	var picks: Array[int] = _hub_picks(n, saved)
	if saved.is_empty() and shore_v >= 1 and JourneyGround.applies(str(spec.get("id", "verdance"))):
		_second_on_shore(picks)
	if shore_v >= 4:
		var dest: int = _shore_site(picks.size())
		if dest > 0 and JourneyGround.dry_line(planet, picks[0], picks[dest]):
			var road: Dictionary = JourneyGround.cfg()["second"]
			terrain.service_road(grid.centers[picks[0]], grid.centers[picks[dest]], float(road["road_clear_m"]), float(road["road_inset_m"]))
	_hubs_name_picks(picks)
	var blocked := func(c: int) -> bool: return cells.state[c] == WATER
	for i: int in picks.size():
		var r: float = START_SITE_M if i == 0 else (VERDANCE_HUB_SITE_M if PlanetCfg.uses_towns(str(spec.get("id", "verdance"))) else HUB_SITE_M)  # [v7planet] towns kit
		var s: Dictionary = terrain.reserve_site(picks[i], r, SITE_BLEND_M, blocked)
		if s.is_empty():
			s = terrain.reserve_site(picks[i], r, SITE_BLEND_M)  # coast: allow it
		if s.is_empty():
			continue
		s["index"] = i
		sites.append(s)
		hubs.append(picks[i])
		if fresh:
			_clear_site(s, picks[i], i)


func _shore_site(count: int) -> int:
	var pid: String = str(spec.get("id", "verdance"))
	if shore_v < 1 or not JourneyGround.applies(pid):
		return -1
	var order: int = int(JourneyGround.cfg().get("second", {}).get("order", 2))
	for e: Dictionary in HubPlan.entries(pid):
		var i: int = int(e.get("site", -1))
		if int(e.get("order", 0)) == order and i > 0 and i < count:
			return i
	return -1


func _second_on_shore(picks: Array[int]) -> void:
	var i: int = _shore_site(picks.size())
	if i < 0:
		return
	var c: int = _shore_cell if _shore_cell >= 0 else JourneyGround.second_pick(planet, picks, i)
	if c >= 0:
		stats["second_moved_m"] = int(grid.centers[c].angle_to(grid.centers[picks[i]]) * grid.radius_m)
		picks[i] = c


## [journey] Every pad stands on a cell of the survey's hub list (the rocket's list and the map
## match sites to it: a pad off the list was missing from the rocket's list). A pick that is not on
## it (the second base moved to the shore) takes the place of the nearest hub nobody picked, the same
## on a new game and on every load of it.
func _hubs_name_picks(picks: Array[int]) -> void:
	var n: int = planet.base_hub_count if planet.base_hub_count > 0 else planet.hubs.size()
	for c: int in picks:
		if planet.hubs.has(c):
			continue
		var best: int = -1
		var best_a: float = INF
		for k: int in n:
			if picks.has(planet.hubs[k]):
				continue
			var a: float = grid.centers[planet.hubs[k]].angle_to(grid.centers[c])
			if a < best_a:
				best_a = a
				best = k
		if best >= 0:
			planet.hubs[best] = c


func _clear_site(s: Dictionary, hub_cell: int, i: int) -> void:
	var ko: YardKeepOut = yard_keep_out() if i == 0 else null  # [v1yard] only the pad's own cells go clean
	var far_ko: YardKeepOut = _far_pad(s, i)
	for c: int in s["cells"]:
		cells.set_flag(c, SphereCells.F_SITE)
		if ko:
			if ko.cell_inside(grid, c):
				cells.state[c] = 1
				cells.junk[c] = 0.0
				cells.flags[c] |= SphereCells.F_HUB
			continue
		if far_ko and not DevHooks.has("pads-old"):  # [v10base] a far station: only the cells wholly on its pad go clean (--pads-old: the old 60 m clear, to compare)
			# (and, as before, no lake within 60 m: the town and its landmark stand on that ground)
			if far_ko.cell_inside(grid, c) or (planet.state[c] == WATER and grid.distance_m(c, hub_cell) < 60.0):
				cells.state[c] = 1
				cells.junk[c] = 0.0
				cells.flags[c] |= SphereCells.F_HUB
			continue
		if grid.distance_m(c, hub_cell) < (60.0 if i > 0 else 22.0):
			cells.state[c] = 1
			cells.junk[c] = 0.0
			cells.flags[c] |= SphereCells.F_HUB


## [v10base] The keep-out with far hub i's pad in it (towns-kit planets; [GF-057] and prefab
## planets with far_pad_junk), else null.
func _far_pad(s: Dictionary, i: int) -> YardKeepOut:
	var ko: YardKeepOut = (yard_keep_out() if yard_keep_out() else far_keep_out()) if i > 0 else null
	if ko:
		ko.add_pad(i, s["transform"] if s.has("transform") else terrain.site_transform(s))
	return ko


## [v10base] A save from before the far pads kept their junk (every cell within 60 m of a far hub
## was hub ground): those cells get the planet's own junk back, once, so the trash stands at the
## pad's edge there too. Cells under the town's buildings go clean again when it is built
## (SiteManager._clear_footprints, the probe).
const OLD_FAR_CLEAR_M: float = 60.0
const PADS_V: int = 2  # saved as orbit.pads: 2 = the far pads keep their junk
var refill_old_pads: bool = false
## [journey] Which journey ground this globe has (JourneyGround.VERSION for a new game, the save's
## orbit.shore on a load: 0 = the survey as it was before).
var shore_v: int = 0
## [bellford] Which Bellford ground this globe has (BellfordRiver.VERSION for a new game, the save's
## orbit.bellford on a load: 0 = no river). bellford: the river's geometry (BellfordRiver.carve).
var bellford_v: int = 0
var bellford: Dictionary = {}


func refill_far_pads() -> int:
	var n: int = 0
	for s: Dictionary in sites:
		var i: int = int(s["index"])
		var ko: YardKeepOut = _far_pad(s, i)
		if ko == null:
			continue
		for c: int in s["cells"]:
			if grid.distance_m(c, int(s["cell"])) >= OLD_FAR_CLEAR_M or not cells.has_flag(c, SphereCells.F_HUB):
				continue
			if ko.cell_inside(grid, c) or planet.state[c] == WATER or planet.junk[c] <= 0.0:
				continue
			cells.flags[c] &= ~SphereCells.F_HUB
			cells.state[c] = planet.state[c]
			cells.junk[c] = planet.junk[c]
			n += 1
	return n


func _clear_sites() -> void:
	cells = SphereCells.from_planet(planet)
	for s: Dictionary in sites:
		_clear_site(s, int(s["cell"]), int(s["index"]))


## [v1yard] The start yard's per-piece keep-out (the pad, the pod; SiteManager adds the building
## footprints), or null off Verdance (other planets' start prefabs keep the 22 m clear core).
func yard_keep_out() -> YardKeepOut:
	if _keep_out == null and not sites.is_empty() and PlanetCfg.uses_towns(str(spec.get("id", "verdance"))):  # [v7planet] the towns kit's start yard
		_keep_out = YardKeepOut.for_site(sites[0], terrain)
	return _keep_out


var _keep_out: YardKeepOut


## [GF-057] Owner (Dec 11): "Junk surrounds every base right up to the landing spot." On a prefab
## planet with far_pad_junk (Tidewell, Rime, Anvil) the far bases keep their junk to the 21 m
## landing pad's edge, piece by piece, like Verdance's (YardKeepOut.add_pad). Before, every cell
## within 60 m of a far pad went clean. The start site keeps its own 22 m clear core. Cells under
## a prefab's buildings go clean once it is built (SiteManager._probe_footprints).
func far_keep_out() -> YardKeepOut:
	if _far_ko == null and PlanetCfg.far_pad_junk(str(spec.get("id", "verdance"))) and not PlanetCfg.uses_towns(str(spec.get("id", "verdance"))):
		_far_ko = YardKeepOut.new()
		_far_ko.radius = terrain.R
	return _far_ko


var _far_ko: YardKeepOut


func start_cell() -> int:
	return int(sites[0]["cell"]) if not sites.is_empty() else planet.hubs[0]


## The site index whose pad holds this world point, or -1.
func site_at(p: Vector3) -> int:
	var c: int = grid.cell_at(p)
	for s: Dictionary in sites:
		if (s["cells"] as PackedInt32Array).has(c):
			return int(s["index"])
	return -1


## Stand-in start base in site-local metres on the flat pad (y = 0 is the pad, +y up): the
## contract PlanetEnvs.build_site gets (orbD replaces this with the real yard prefab).
func build_start_site() -> Node3D:
	# [orbD] The real hub sites: SiteManager builds the start yard prefab now (in this frame, so
	# its anchors are ready for the depot) and the other hubs as Lumi comes near.
	site_manager = SiteManager.new()
	site_manager.name = "Sites"
	add_child(site_manager)
	planet_id = str(spec.get("id", planet_id))  # [orbD] --orbit-planet: that planet's site prefabs
	site_manager.setup(self, planet_id, sites, seed_value)
	site_manager.site_built.connect(junk_view.town_built)
	# [orbE] Behind the loading screen the yard builds across frames like the flat district (it
	# was one 5-7 s frame); without a budget it builds at once, as before.
	var p: SitePrefab = site_manager.build_hub(0, not BuildBudget.active())
	if not p.is_built:
		await p.rebuilt
	start_site = p.get_parent()
	start_site.name = "StartSite"
	SiteManager.point_shaders_at(p)
	return start_site


## Site-local point -> world point on the pad of site i.
func site_point(i: int, local: Vector3) -> Vector3:
	return (sites[i]["transform"] as Transform3D) * local


static func _box(root: Node3D, at: Vector3, size: Vector3, mat: Material, collide: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size + Vector3(0, 0.6, 0)  # 0.6 m below the pad, so the blend never shows a gap
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at + Vector3(0, size.y * 0.5 - 0.3, 0)
	root.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		sb.add_child(cs)
		sb.position = mi.position
		root.add_child(sb)


# --- Cells <-> field ----------------------------------------------------------------------

func _on_near_changed(added: PackedInt32Array, _removed: PackedInt32Array) -> void:
	# [v1world] The globe lays the flat world's density (SphereField.DRAW_PIECES), so a ring move
	# while walking materializes only the cells close to a tracked body now; the outer ring's cells
	# follow over the next frames under a time budget (they are 35-70 m out, past the scoop's reach).
	var t0: int = Time.get_ticks_usec()
	var soon: Array[Vector3] = []
	var landing := streamer.landing_cells() if streamer else PackedInt32Array()
	if _live:
		for k: String in trackers:
			var b: Node3D = trackers[k]
			if is_instance_valid(b) and b.is_inside_tree():
				# During a flight the hidden pilot follows the hull. A great-circle
				# distance ignores height and would force a whole ring of detailed
				# junk into one frame beneath it. Stream the scenery in slices and
				# give the actual walk-out area the usual immediate priority.
				if k == "lumi" and b.process_mode == Node.PROCESS_MODE_DISABLED:
					continue
				soon.append(b.global_position)
	for c: int in added:
		if field.materialized[c] == 1:
			continue
		var now: bool = (not _live and not defer_fill) or c in landing
		for p: Vector3 in soon:
			if grid.great_circle_m(p, grid.centers[c]) < FILL_NOW_M:
				now = true
				break
		if now:
			field.materialize(c)
		elif not _fill_set.has(c):
			_fill_set[c] = true
			_fill_q.append(c)
	_junk_dirty = true
	Hitch.mark("near ring fill", t0 if Hitch.on else 0)
	if _live and not added.is_empty():
		stats["near_fill_max_ms"] = maxf(float(stats.get("near_fill_max_ms", 0.0)), (Time.get_ticks_usec() - t0) / 1000.0)


const FILL_NOW_M: float = 36.0  # [v1world]
const FILL_BUDGET_US: int = 3000  # [v1world] deferred materializing per frame
var _live: bool = false  # [v1world] the world is running (the build materializes at once)
var _fill_q: Array[int] = []
var _fill_set: Dictionary = {}


## [v1world] Materializes queued near cells under a per-frame time budget (all of them: flush).
func _drain_fill(flush: bool) -> void:
	var t0: int = Time.get_ticks_usec()
	var did: bool = false
	while not _fill_q.is_empty():
		var c: int = _fill_q[0]
		if field.materialized[c] == 0 and streamer.is_near(c):
			if flush:
				field.materialize(c)
			elif not field.materialize_step(c, maxi(FILL_BUDGET_US - (Time.get_ticks_usec() - t0), 500)):
				break  # [v5load] a cell is laid across frames now (it was 12-40 ms in one)
			did = true
		_fill_q.pop_front()
		_fill_set.erase(c)
		if not flush and Time.get_ticks_usec() - t0 > FILL_BUDGET_US:
			break
	if did:
		_junk_dirty = true
		stats["near_fill_max_ms"] = maxf(float(stats.get("near_fill_max_ms", 0.0)), (Time.get_ticks_usec() - t0) / 1000.0)


## Redraw the near ring's junk on the next frame (after pieces were added or moved).
func mark_junk_dirty() -> void:
	_junk_dirty = true


## SphereField's ledger -> SphereCells (ground texture, far view) and the survey PlanetData.
func write_cell(hid: int) -> void:
	var left: float = 1.0 - field.removed_fraction(hid)
	cells.set_junk(hid, left if field.hex_clean[hid] == 0 else 0.0)
	planet.set_junk(hid, left)
	if field.hex_clean[hid] == 1:
		planet.mark_clean(hid)


func cell_at(p: Vector3) -> int:
	return grid.cell_at(p)


## A world point as direction + height above the planet's ground there (saves never store x/z).
func to_dirh(p: Vector3) -> Array:
	var d: Vector3 = p.normalized()
	var h: float = p.length() - (grid.radius_m + terrain.height(d))
	return [snappedf(d.x, 0.000001), snappedf(d.y, 0.000001), snappedf(d.z, 0.000001), snappedf(h, 0.001)]


func from_dirh(a: Array) -> Vector3:
	var d := Vector3(float(a[0]), float(a[1]), float(a[2])).normalized()
	return d * (grid.radius_m + terrain.height(d) + float(a[3]))


# --- Gravity ------------------------------------------------------------------------------

## Cubes fall toward the planet's centre: one point-gravity area around the whole globe.
func _build_gravity() -> void:
	JunkCube.planet_radius = grid.radius_m
	JunkCube.ground_fn = terrain.ground  # [v10base] bales left behind sleep where they lie (automation/junk_cube.gd)
	JunkCube.near_fn = body_near
	var area := Area3D.new()
	area.name = "PlanetGravity"
	area.gravity_space_override = Area3D.SPACE_OVERRIDE_REPLACE
	area.gravity_point = true
	area.gravity_point_center = Vector3.ZERO
	area.gravity_point_unit_distance = 0.0
	area.gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	area.monitoring = true  # gravity overrides only reach bodies the area detects
	area.monitorable = false
	area.collision_layer = 0
	area.collision_mask = 0xFFFF
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = grid.radius_m + 3000.0
	cs.shape = sh
	area.add_child(cs)
	add_child(area)


func _exit_tree() -> void:
	JunkCube.planet_radius = 0.0
	JunkCube.ground_fn = Callable()
	JunkCube.near_fn = Callable()


## [v10base] Whether a tracked body (Lumi, a robot: the streamer's physics centres, whose ground
## has colliders) is within BODY_NEAR_M of a world point.
const BODY_NEAR_M: float = 48.0


func body_near(p: Vector3) -> bool:
	for k: String in trackers:
		var b: Node3D = trackers[k]
		if is_instance_valid(b) and b.is_inside_tree() and b.global_position.distance_squared_to(p) < BODY_NEAR_M * BODY_NEAR_M:
			return true
	return false


# --- Loop ---------------------------------------------------------------------------------

func track(key: String, body: Node3D) -> void:
	trackers[key] = body


func untrack(key: String) -> void:
	trackers.erase(key)
	if streamer:
		streamer.remove_centre(key)


func update_centres() -> void:
	if view_camera.is_valid():
		streamer.set_centre("view", view_camera.call(), SphereStreamer.VIEW)
	for k: String in trackers.keys():
		var b: Node3D = trackers[k]
		if is_instance_valid(b) and b.is_inside_tree():
			streamer.set_centre(k, b.global_position, SphereStreamer.BODY)


func _process(_delta: float) -> void:
	if streamer == null:
		return
	_live = true  # [v1world]
	update_centres()
	var h: int = Hitch.t()
	if not _fill_q.is_empty():  # [v1world]
		_drain_fill(false)
	Hitch.mark("junk fill", h)
	h = Hitch.t()
	if _junk_dirty:
		_junk_dirty = false
		junk_view.rebuild(streamer.near_cells())
		Hitch.mark("junk rebuild", h)
		stats["junk"] = int(junk_view.stats.get("pieces", 0))
		stats["junk_ms"] = int(float(junk_view.stats.get("rebuild_us", 0)) / 1000.0)


## Draw the near ring's junk right now (after loading: no pop-in over the first frames).
## [v5load] Behind the loading screen the first near ring's cells queue up instead of all
## materializing inside the streamer's first update (0.4 s); refresh_junk_async drains them.
var defer_fill: bool = false


## [v5load] refresh_junk_now across frames (the loader's BuildBudget): the queued cells, the ring's
## heaps and landmarks, the piece buffers and the far meshes, a slice at a time. Same result.
func refresh_junk_async() -> void:
	defer_fill = false
	if not BuildBudget.active():
		refresh_junk_now()
		return
	update_centres()
	while not _fill_q.is_empty():
		var c: int = _fill_q.pop_front()
		_fill_set.erase(c)
		if field.materialized[c] == 0 and streamer.is_near(c):
			field.materialize(c)
		await BuildBudget.check("junk fill")
	_junk_dirty = false
	await junk_view.rebuild_async(streamer.near_cells())
	stats["junk"] = int(junk_view.stats.get("pieces", 0))


func refresh_junk_now() -> void:
	update_centres()
	_drain_fill(true)  # [v1world]
	_junk_dirty = false
	junk_view.rebuild(streamer.near_cells())
	junk_view.flush()
	stats["junk"] = int(junk_view.stats.get("pieces", 0))


## Mean and minimum distance from each hub to its nearest other hub (m).
func hub_spacing(min_only: bool) -> float:
	var s: float = 0.0
	var mn: float = INF
	for a: Dictionary in sites:
		var d: float = INF
		for b: Dictionary in sites:
			if a != b:
				d = minf(d, grid.distance_m(int(a["cell"]), int(b["cell"])))
		s += d
		mn = minf(mn, d)
	return mn if min_only else s / maxf(1.0, sites.size())


## [GF-057] Dev QA (`--far-pad-report`, headless): per far hub, how many cells within 60 m of its
## pad start clean and how close the nearest junk cell is; then the planet's land and clean totals.
## `--pads-old` gives the old 60 m clear to compare.
func _far_pad_report() -> void:
	var pid := str(spec.get("id", "verdance"))
	for s: Dictionary in sites:
		var i: int = int(s["index"])
		if i == 0:
			continue
		var c0: int = int(s["cell"])
		var bare: int = 0
		var near: float = INF
		for c: int in grid.cells_within(grid.centers[c0], 60.0, c0):
			if cells.state[c] == WATER:
				continue
			if cells.state[c] != 0:
				bare += 1
			elif cells.junk[c] > 0.0:
				near = minf(near, grid.distance_m(c, c0))
		print("[farpad] %s hub %d: %d clean land cells within 60 m, nearest junk cell %.0f m" % [pid, i, bare, near])
	var land: int = 0
	var done: int = 0
	var hub: int = 0
	for c: int in cells.n:
		if cells.state[c] == WATER:
			continue
		land += 1
		if cells.state[c] != 0:
			done += 1
		if cells.has_flag(c, SphereCells.F_HUB):
			hub += 1
	print("[farpad] %s: land %d, clean at start %d (%.2f%%), hub ground %d" % [pid, land, done, 100.0 * done / maxf(land, 1), hub])
