extends GutTest
## F136: paint finds keep their tile and id whatever the route, the stream order or the
## reload, on the real Verdance map of a new game (seed 4471).

const Sampler := preload("res://systems/fable/f136/paint_sampler.gd")
const Map := preload("res://tools/fable/f136/verdance_map.gd")

var map: RefCounted
var _saved: Array


func before_all() -> void:
	map = Map.new()
	map.build()


func after_all() -> void:
	map.free_map()


func before_each() -> void:
	_saved = [GameState.currencies, GameState.flags, GameState.stats, GameState.world, GameState.districts]
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.flags = _saved[1]
	GameState.stats = _saved[2]
	GameState.world = _saved[3]
	GameState.districts = _saved[4]


func _plan(seed_value: int = 4471, shuffle: RandomNumberGenerator = null) -> Array[Dictionary]:
	return Sampler.place(map.grid, map.state, map.start, seed_value, map.keep_clear, Sampler.BANDS, shuffle)


func test_three_finds_on_junk_land_in_their_bands() -> void:
	var plan := _plan()
	gut.p("F136 plan on the real map: %s" % [plan])
	assert_eq(plan.size(), 3)
	var seen := {}
	for f: Dictionary in plan:
		var c := int(f["cell"])
		seen[c] = true
		assert_eq(map.state[c], Sampler.JUNK)
		assert_false(map.keep_clear.has(c))
		var band: Array = Sampler.BANDS[int(f["slot"])]
		assert_between(int(f["ring"]), int(band[0]), int(band[1]))
		assert_eq(str(f["id"]), "paint:%d" % c)
	assert_eq(seen.size(), 3, "three different tiles")
	assert_ne(_plan(4472), plan, "another seed moves them")


func test_same_plan_whatever_order_tiles_and_neighbours_arrive_in() -> void:
	var plan := _plan()
	var rng := RandomNumberGenerator.new()
	for i: int in 25:
		rng.seed = 1000 + i
		assert_eq(_plan(4471, rng), plan, "shuffle %d" % i)


func test_same_plan_after_the_map_is_built_again() -> void:
	var again: RefCounted = Map.new()
	again.build()
	var plan := Sampler.place(again.grid, again.state, again.start, 4471, again.keep_clear)
	again.free_map()
	assert_eq(plan, _plan(), "a reload rebuilds the same new-game map and the same finds")


## The trap for whoever wires it: the tile states of a game in progress are not the input.
func test_progress_must_not_be_the_input() -> void:
	var plan := _plan()
	var played: PackedByteArray = map.state.duplicate()
	for f: Dictionary in plan:
		played[int(f["cell"])] = 1  # cleaned
	var moved := Sampler.place(map.grid, played, map.start, 4471, map.keep_clear)
	assert_ne(moved, plan, "fed the played map, the finds jump to other tiles: use the new-game states")


## What ids built on piece ids would do: the real field numbers a tile's pieces by the
## order tiles are made in.
func test_piece_ids_depend_on_stream_order() -> void:
	var plan := _plan()
	var a := int(plan[0]["cell"])
	var b := int(plan[1]["cell"])
	var one: SphereField = map.field()
	one.materialize(a)
	one.materialize(b)
	var two: SphereField = map.field()
	two.materialize(b)
	two.materialize(a)
	assert_gt(one.pieces_in(a).size(), 0)
	assert_ne(one.pieces_in(a), two.pieces_in(a), "same tile, other piece ids when streamed in the other order")
	assert_eq(Sampler.find_id(a), "paint:%d" % a, "the find id does not move")


## The live rule (LumiStyle.find_paint) against the sampler on two opposite routes over
## the same tiles (all junk within 10 tiles' walk): outward from the landing, and inward toward it.
func test_opposite_routes_live_rule_moves_the_paints_sampler_does_not() -> void:
	var dist: Dictionary = Sampler.walk_rings(map.grid, map.state, map.start, 10)
	var tiles: Array = []
	for c: int in dist:
		if map.state[c] == Sampler.JUNK and not map.keep_clear.has(c):
			tiles.append([int(dist[c]), c])
	tiles.sort()
	assert_gt(tiles.size(), 100)
	var plan := _plan()
	var host := {}
	for f: Dictionary in plan:
		host[int(f["cell"])] = int(f["slot"])
	var live: Array = []
	var placed: Array = []
	for reverse: bool in [false, true]:
		var route := tiles.duplicate()
		if reverse:
			route.reverse()
		# The live rule, with a reload (flags through a save copy) every 7 tiles.
		GameState.flags = {}
		GameState.world = {}
		GameState.districts = {0: GameState.world}
		LockerCabinet.provision_landing_yard("verdance")
		var got_live := {}
		var n := 0
		for t: Array in route:
			n += 1
			if n % 7 == 0:
				GameState.flags = str_to_var(var_to_str(GameState.flags))
			var paint := LumiStyle.find_paint()
			if paint != "":
				got_live[paint] = int(t[1])
		live.append(got_live)
		# The sampler with its ledger, same route, same reloads.
		var taken := {}
		var owned := {}
		var got := {}
		n = 0
		for t: Array in route:
			n += 1
			if n % 7 == 0:
				taken = str_to_var(var_to_str(taken))
			var c := int(t[1])
			if host.has(c) and Sampler.claim(taken, Sampler.find_id(c)):
				var paint := Sampler.paint_for(int(host[c]), owned)
				owned[paint] = true
				got[paint] = c
		placed.append(got)
	gut.p("F136 route of %d tiles\nF136 live rule, outward: %s\nF136 live rule, inward:  %s\nF136 sampler, both:      %s" % [tiles.size(), live[0], live[1], placed[0]])
	assert_eq((live[0] as Dictionary).keys(), ["copper", "midnight", "rosegold"])
	assert_eq((live[1] as Dictionary).size(), 3)
	assert_ne(live[0], live[1], "live rule: the same paints, on other tiles")
	assert_eq((placed[0] as Dictionary).size(), 3, "all three hosts are on the route")
	assert_eq(placed[0], placed[1], "sampler: every paint on the same tile both ways")


func test_slots_give_fixed_paints_and_never_a_duplicate() -> void:
	for order: Array in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
		var owned := {}
		var got := {}
		for slot: int in order:
			var p := Sampler.paint_for(slot, owned)
			owned[p] = true
			got[slot] = p
		assert_eq(got, {0: "copper", 1: "midnight", 2: "rosegold"}, "order %s" % [order])
	var rng := RandomNumberGenerator.new()
	rng.seed = 136
	for i: int in 500:
		var owned := {}
		var found := 0
		var bought := 0
		var slots := [0, 1, 2]
		while not slots.is_empty():
			if rng.randf() < 0.3:  # he buys one he lacks in between
				for id: String in Sampler.ORDER:
					if not owned.has(id) and rng.randf() < 0.5:
						owned[id] = true
						bought += 1
						break
			var slot: int = slots.pop_at(rng.randi_range(0, slots.size() - 1))
			var p := Sampler.paint_for(slot, owned)
			if p != "":
				assert_false(owned.has(p), "never one he owns")
				owned[p] = true
				found += 1
		assert_eq(found, 3 - bought, "a find is only empty when nothing is missing")
	var taken := {}
	assert_true(Sampler.claim(taken, "paint:7"))
	assert_false(Sampler.claim(taken, "paint:7"))
