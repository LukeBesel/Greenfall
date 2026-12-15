extends GutTest
## F137: every paint find can be walked to from the landing over dry land (no bridge), and
## its spot avoids buildings, machines and roofs. Real Verdance new-game map (seed 4471).
## The building, machine and roof part against the real town runs in the game itself:
## tools/fable/f137/reach.tscn.

const Sampler := preload("res://systems/fable/f136/paint_sampler.gd")
const Spot := preload("res://systems/fable/f137/paint_spot.gd")
const Map := preload("res://tools/fable/f136/verdance_map.gd")

var map: RefCounted


func before_all() -> void:
	map = Map.new()
	map.build()


func after_all() -> void:
	map.free_map()


## A second, plain walk (own code, bridge never joined) to check the sampler's distances.
func _walk(from: int, limit: int) -> Dictionary:
	var dist := {from: 0}
	var frontier: Array[int] = [from]
	for step: int in range(1, limit + 1):
		var next: Array[int] = []
		for c: int in frontier:
			for nb: int in map.grid.neighbors(c):
				if not dist.has(nb) and map.state[nb] != Map.WATER:
					dist[nb] = step
					next.append(nb)
		frontier = next
	return dist


func test_every_host_is_a_short_dry_walk_from_the_landing() -> void:
	var far: int = Sampler.BANDS[-1][1]
	var dist := _walk(map.start, far)
	var hosts := {}
	for s: int in 400:
		var plan := Sampler.place(map.grid, map.state, map.start, 9000 + s, map.keep_clear)
		assert_eq(plan.size(), 3, "seed %d" % s)
		for f: Dictionary in plan:
			var c := int(f["cell"])
			hosts[c] = true
			assert_true(dist.has(c), "tile %d is joined to the landing by dry land" % c)
			assert_eq(int(dist.get(c, -1)), int(f["ring"]), "and at the distance the sampler says")
			# Walk it back: each step goes one tile nearer over dry land.
			var at := c
			while at != map.start:
				var nearer := -1
				for nb: int in map.grid.neighbors(at):
					if int(dist.get(nb, 99)) == int(dist[at]) - 1:
						nearer = nb
						break
				assert_ne(nearer, -1)
				if nearer == -1:
					break
				assert_ne(map.state[nearer], Map.WATER)
				at = nearer
	gut.p("F137: 400 seeds, %d different host tiles, all within %d tiles' dry walk of the landing" % [hosts.size(), far])


func test_the_far_bank_is_out_of_the_bands() -> void:
	assert_eq(map.bridge.size(), 2, "the map has the Wend's bridge")
	var far: int = Sampler.BANDS[-1][1]
	var dist := _walk(map.start, 60)
	var west := int(dist.get(map.bridge[0], -1))
	var east := int(dist.get(map.bridge[1], -1))
	var a := int(dist.get(map.bridge[0], 9999))
	var b := int(dist.get(map.bridge[1], 9999))
	gut.p("F137: dry walk from the landing to the bridge ends: %d and %d tiles (-1 = more than 60); bands end at %d" % [west, east, far])
	assert_gt(maxi(a, b), far, "the bridge's far end is farther than any find, so no find lies beyond it")
	assert_lt(mini(a, b), 9999, "one bridge end is on the landing side")
	assert_eq(maxi(a, b), 9999, "the other is more than 60 tiles away on foot without the bridge")


func test_the_live_rule_has_enough_tiles_on_the_landing_side() -> void:
	# LumiStyle.find_paint needs Lumi's 3rd, 14th and 40th first clear.
	var dist := _walk(map.start, 12)
	var by_ring := {}
	var total := 0
	for c: int in dist:
		if map.state[c] == Sampler.JUNK and not map.keep_clear.has(c):
			by_ring[int(dist[c])] = int(by_ring.get(int(dist[c]), 0)) + 1
			total += 1
	var within := {}
	var run := 0
	for r: int in range(0, 13):
		run += int(by_ring.get(r, 0))
		within[r] = run
	gut.p("F137: junk tiles within r tiles' dry walk of the landing: %s" % [within])
	assert_gte(int(within[3]), 3, "the 3rd clear is possible within 3 tiles")
	assert_gte(int(within[6]), 14)
	assert_gte(int(within[10]), 40)


## The resolver on the real field with the real TargetReach (no town here: the roof test
## is played by a disc round the tile's centre).
func test_spot_moves_off_a_roof_stays_in_its_tile_and_gives_up_honestly() -> void:
	var field: SphereField = map.field()
	var reach := TargetReach.for_field(field)
	var plan := Sampler.place(map.grid, map.state, map.start, 4471, map.keep_clear)
	for f: Dictionary in plan:
		var c := int(f["cell"])
		var centre := field.hex_center(c)
		var open: Dictionary = Spot.resolve(reach, field, c)
		assert_true(open["ok"])
		if str(open["centre"]) == "":
			assert_almost_eq(float(open["moved_m"]), 0.0, 0.01, "free centre: the find lies there")
		var roof := func(p: Vector3) -> bool: return p.distance_to(centre) < 2.5
		var moved: Dictionary = Spot.resolve(reach, field, c, roof)
		assert_true(moved["ok"])
		assert_eq(str(moved["centre"]) if str(open["centre"]) == "" else "roof", "roof")
		assert_gte((moved["spot"] as Vector3).distance_to(centre), 2.5, "out from under the roof")
		assert_true(moved["in_tile"], "still in its own tile")
		assert_eq(reach.reach(moved["spot"]), "")
		var all_roof := func(_p: Vector3) -> bool: return true
		assert_false(Spot.resolve(reach, field, c, all_roof)["ok"], "nothing open: says so")
		var wide := func(p: Vector3) -> bool: return p.distance_to(centre) < Spot.MAX_MOVE_M + 2.0
		assert_false(Spot.resolve(reach, field, c, wide)["ok"], "open ground too far away does not count")
