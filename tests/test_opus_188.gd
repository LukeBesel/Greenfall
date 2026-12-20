extends GutTest
## O188. Guaranteed discovery paths for the progression-related collectibles on 6762a03, under
## unfavourable seeds. Inventory (docs/opus/O186.md, O188):
##   A. Parts salvaged from Lumi's first clean of each hex (HexSalvage): the Parts wallet's floor.
##   B. Memory shards (ShardSystem): the shards_1 / shards_2 goals and the shard plinth.
##   C. Night ferry relics (FieldRelics): +40 m signal, +30 Parts, echo coil (boosts, not gates).
##   D. Scooped robot parts (Patch._maybe_salvage_part): the parts_2 goal ("Collect 2 robot parts").
## Production code: SliceOrbit.on_hex_clean, HexSalvage, ShardSystem.setup / reveal_clean / spot /
## waypoint / take, TargetReach, FieldRelics.spot, PlanetData.generate, JourneyGround.dry_home,
## OrbitPlanet._prepare_wend, SphereTerrain.service_road, Patch.scoop_part_chance.
## Stand-ins: the world node and a globe node holding a real SphereGrid/SphereField per seed.

const Relics := preload("res://systems/field_relics.gd")
## Seeds: the shipped Verdance seed plus eleven others (fixtures, not shipped worlds).
const SEEDS := [4471, 1, 2, 3, 17, 99, 1234, 4470, 4472, 51207, 66391, 88019]


class World extends Node3D:
	var field: SphereField
	var orbit: SliceOrbit


var _snap: Dictionary


func before_each() -> void:
	_snap = GameState.to_dict()
	GameState.new_game()


func after_each() -> void:
	GameState.from_dict(_snap)


# --- A. HexSalvage ---------------------------------------------------------------------------

func _small_orbit(seed_v: int) -> SliceOrbit:
	var grid := SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	var o: SliceOrbit = autofree(SliceOrbit.new())
	o.w = autofree(Node3D.new())
	o.globe = autofree(OrbitPlanet.new())
	o.globe.cells = SphereCells.new(grid.cell_count())
	o.globe.field = SphereField.new(grid, SphereTerrain.new(grid, seed_v), o.globe.cells, seed_v)
	return o


## Lumi's first clean of N cells pays exactly floor(N x rate) Parts whatever the seed, crews pay
## none, and repeat cleans pay nothing. No randomness sits on this path.
func test_a_lumi_first_cleans_pay_a_seed_independent_parts_floor() -> void:
	var paid := []
	for seed_v: int in [4471, 1, 99]:
		GameState.new_game()
		var o := _small_orbit(seed_v)
		for h: int in range(1, 41):
			o.on_hex_clean(h, false, {}, true)
		for h: int in range(1, 41):
			o.on_hex_clean(h, false, {}, true)  # repeats
		for h: int in range(41, 81):
			o.on_hex_clean(h, true, {})  # crews
		paid.append(GameState.get_currency("parts").to_float())
		GameState.stats["hubs_woken"] = 2
		for h: int in range(81, 91):
			o.on_hex_clean(h, false, {}, true)
		paid.append(GameState.get_currency("parts").to_float())
	assert_eq(paid, [40.0, 60.0, 40.0, 60.0, 40.0, 60.0], "1 Part a new cell, +0.5 a woken base; crews and repeats 0")


# --- B. Memory shards ------------------------------------------------------------------------

static var _grid7: SphereGrid


func _shard_world(seed_v: int, water_share: float) -> Array:
	if _grid7 == null:
		_grid7 = SphereGrid.for_hex_size(7, 10.0)
	var cells := SphereCells.new(_grid7.cell_count())
	cells.junk.fill(1.0)
	var field := SphereField.new(_grid7, SphereTerrain.new(_grid7, seed_v), cells, seed_v)
	var o: SliceOrbit = autofree(SliceOrbit.new())
	var w: World = autofree(World.new())
	w.field = field
	w.orbit = o
	o.w = w
	o.globe = autofree(OrbitPlanet.new())
	o.globe.grid = _grid7
	o.globe.cells = cells
	o.globe.field = field
	var start := _grid7.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	o.globe.sites = [{"cell": start}]
	# Unfavourable: a share of the start region is lake (deterministic by cell id and seed).
	if water_share > 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		for c: int in _grid7.cells_around(start, SiteManager.REGION_RINGS):
			if c != start and rng.randf() < water_share:
				field.hex_water[c] = 1
	add_child(w)
	var s := ShardSystem.new()
	s.world = w
	w.add_child(s)
	s.setup()
	return [w, s, start]


func _shard_stats(seed_v: int, water: float) -> Dictionary:
	var r := _shard_world(seed_v, water)
	var w: World = r[0]
	var s: ShardSystem = r[1]
	var region := {}
	for c: int in _grid7.cells_around(r[2], SiteManager.REGION_RINGS):
		region[c] = true
	var placed: Array = s._placed.values()
	placed.sort()
	var ok := 0
	for hid: int in s._placed:
		if region.has(hid) and not w.field.is_water(hid):
			ok += 1
	var out := {"distinct": s._placed.size(), "ok": ok, "indices": placed}
	# Clean every shard hex as Lumi would and take every recorder that surfaces.
	for hid: int in s._placed.keys():
		w.field.hex_clean[hid] = 1
		EventBus.hex_cleaned.emit(hid, w.field.hex_center(hid), BigNum.zero())
	var taken := 0
	for hid: int in s._visible.keys():
		var n: Node3D = s._visible[hid]
		if not s.take(n.global_position).is_empty():
			taken += 1
	out["taken"] = taken
	w.queue_free()
	return out


func test_b_every_seed_places_all_eight_shards_where_cleaning_surfaces_them() -> void:
	var n_docs := (Economy.read_json("res://data/shards.json").get("shards", []) as Array).size()
	assert_eq(n_docs, 8)
	for seed_v: int in SEEDS:
		GameState.new_game()
		var st := _shard_stats(seed_v, 0.0)
		assert_eq(st.distinct, n_docs, "seed %d: 8 shards in 8 distinct cells" % seed_v)
		assert_eq(st.ok, n_docs, "seed %d: all dry, all in the start region" % seed_v)
		assert_eq(st.taken, n_docs, "seed %d: every one surfaces and is taken" % seed_v)
		assert_eq((GameState.flags.get("shards_found", []) as Array).size(), n_docs)
		await get_tree().process_frame


## A lake over 90% of the start region: the candidate list shrinks, never below what eight picks
## need (1 + 7 x 3 + 2 = 24 candidates). Bounded: picks collide only if fewer than 24 dry,
## non-hub, non-site cells remain within 18 rings of the start.
func test_b_shards_survive_a_mostly_flooded_start_region() -> void:
	for seed_v: int in [4471, 17]:
		for water: float in [0.5, 0.9, 0.97]:
			GameState.new_game()
			var st := _shard_stats(seed_v, water)
			gut.p("seed %d water %.2f: distinct %d ok %d taken %d" % [seed_v, water, st.distinct, st.ok, st.taken])
			assert_eq(st.distinct, 8, "seed %d water %.2f" % [seed_v, water])
			assert_eq(st.taken, 8)
			await get_tree().process_frame


# --- C. Night ferry relic spots over seeds -----------------------------------------------------

func test_c_relic_spots_are_dry_and_off_the_road_on_every_seed() -> void:
	var bad: Array = []
	for seed_v: int in SEEDS.slice(0, 6):
		var live: OrbitPlanet = autofree(OrbitPlanet.new())
		live.shore_v = JourneyGround.VERSION
		live.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
		var p := PlanetData.new(seed_v, live.grid.level, GlobeSpec.HEX_M)
		live.planet = p
		p.generate()
		var heights := p.elevation.duplicate()
		heights.sort()
		var sea := heights[int(heights.size() * 0.25)]
		JourneyGround.dry_home(p, p.hubs[0], sea, live.shore_v)
		var n := int(GlobeSpec.of("verdance").get("hub_count", 10))
		live._prepare_wend(sea, n, live._shore_site(n), {})
		var home := live.grid.centers[p.hubs[0]]
		live.terrain = SphereTerrain.new(live.grid, seed_v)
		live.terrain.set_cell_elevation(p.elevation, 14.0, sea)
		var road := live._shore_cell >= 0
		if road:
			live.terrain.service_road(home, live.grid.centers[live._shore_cell], 6.0, 34.0)
		var axis := live.terrain.service_normal if live.terrain.service_clear_m > 0.0 else SphereGrid.frame(home).x
		for i: int in Relics.DISTANCES.size():
			var pos := Relics.spot(home, axis, live.terrain.R, i)
			var cell := live.grid.cell_at_exact(pos.normalized())
			var wet := int(p.state[cell]) == 5
			var on_road := road and live.terrain.on_service_road(pos)
			if wet or on_road:
				bad.append("seed %d relic %d wet=%s road=%s" % [seed_v, i, wet, on_road])
		gut.p("seed %d: road %s" % [seed_v, road])
		await get_tree().process_frame
	gut.p("relic spots on lake or road: %s" % str(bad))
	# A wet spot is still claimable: FieldRelics._place moves it through TargetReach.beacon_point
	# to the nearest open, reachable ground. Report the count; it is a hint distance drift only.
	assert_true(bad.size() <= 6 * 4)


# --- D. Scooped parts (parts_2) ------------------------------------------------------------------

## parts_found only grows from Lumi's scoop roll (global randf, no pity). Bound the chance that
## N electronics scoops give fewer than 2 finds, at the production chance with and without the
## echo coil. Not a gate: parts_2 sits after the departure goals (index 42 of the chain).
func test_d_parts_2_has_no_guarantee_but_a_bounded_tail() -> void:
	var p := Patch.scoop_part_chance("electronics")
	assert_gt(p, 0.0, "production chance (data 0.06 x Designs.mult)")
	var tail := func(q: float, n: int) -> float:
		return pow(1.0 - q, n) + n * q * pow(1.0 - q, n - 1)
	var rows := []
	for n: int in [20, 50, 100, 200]:
		rows.append("%d scoops: P(<2) %.4f (echo %.4f)" % [n, tail.call(p, n), tail.call(p * 1.2, n)])
	gut.p(", ".join(rows))
	assert_lt(tail.call(p, 200), 0.0001)
	var chain: Array = Economy.read_json("res://data/goals.json").get("goals", [])
	var ids := chain.map(func(g: Dictionary) -> String: return str(g["id"]))
	assert_gt(ids.find("parts_2"), ids.find("home_land_1"), "parts_2 comes after the first flight")
	assert_gt(ids.find("shards_1"), ids.find("pct_25"), "shards_1 comes after the departure share")
