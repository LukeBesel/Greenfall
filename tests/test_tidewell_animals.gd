extends GutTest
## Tidewell's animals: who comes to an island and when (data/planets/tidewell/fauna.json), and the
## life of the sea (planet/planets/tidewell/sea_life.gd) on a new game and on an old save. How they
## move is looked at with tools/tw_fauna_look.gd (--tw-fauna).

const SeaLife := preload("res://planet/planets/tidewell/sea_life.gd")
const Life := preload("res://fauna/planets/tidewell_life.gd")
const Own := preload("res://fauna/models/tidewell.gd")

var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, FaunaRules.planet_clean]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	FaunaRules.planet_clean = _old[2]


func _regs(hub: int) -> Array:
	return FaunaRules.planet_regions("tidewell", hub) + [FaunaRules.planet_tag("tidewell")]


func _here(level: int, area: float, night: bool = false, more: Dictionary = {}) -> Array[String]:
	var ctx: Dictionary = {"hex": 1, "level": level, "clean": true, "area": area}
	ctx.merge(more)
	var out: Array[String] = []
	for d: Dictionary in FaunaRules.defs():
		if FaunaRules.suits(d, ctx, _regs(2), night):
			out.append(str(d["id"]))
	return out


func test_an_island_without_a_shore_has_animals_soon_and_more_later() -> void:
	FaunaRules.planet_clean = 0.0
	var first: Array[String] = _here(1, 0.45)
	for id: String in ["hooded_gull", "quay_sparrow", "oystercatcher", "cormorant"]:
		assert_has(first, id, "on the first clean ground")
	assert_does_not_have(first, "flamingo")
	assert_has(_here(1, 0.45, true), "hooded_gull", "asleep there at night, not gone")
	FaunaRules.planet_clean = 0.3
	var late: Array[String] = _here(3, 0.9)
	for id: String in ["pelican", "flamingo", "salt_lizard"]:
		assert_has(late, id, "once it is green")
	assert_has(_here(1, 0.45, false, {"shore": true, "sea_shore": true}), "shore_crab")


func test_no_cats_no_deer_and_nobody_from_verdance() -> void:
	for night: bool in [false, true]:
		var all: Array[String] = _here(5, 1.0, night, {"edge": true, "shore": true, "sea_shore": true})
		for id: String in ["cat", "deer", "skipper", "longback", "driftbell", "rat"]:
			assert_does_not_have(all, id)


func test_the_sea_has_only_animals_with_a_page_and_a_model() -> void:
	var sea: Node3D = autofree(SeaLife.new())
	for id: String in sea.cfg:
		if not sea.cfg[id] is Dictionary or id in ["whales", "gull"]:
			continue
		assert_true(FaunaModels.has(id), id)
		assert_false(Codex.entry("animals:" + id).is_empty(), id)
		assert_false(_here(5, 1.0, false, {"water": true, "sea": true, "sea_clean": true}).has("tern"), "Fauna leaves the sea's own to sea_life.gd")
	assert_eq(sea.census(), {}, "nothing before it knows where Lumi is")


func test_the_whales_wait_for_the_end_of_their_song() -> void:
	var sea: Node3D = autofree(SeaLife.new())
	assert_false(sea._song_done(), "a new game")
	GameState.stats["tw_song_deep"] = 1
	assert_false(sea._song_done(), "the farewell is still going on")
	GameState.stats["tw_song_log"] = 1
	assert_true(sea._song_done())
	GameState.stats = {"tw_song_deep": 1}
	GameState.flags = {"tw_harbour_answered": true}
	assert_true(sea._song_done(), "a save from before the song")


func test_poses_are_models_that_exist() -> void:
	for id: String in Own.IDS:
		assert_not_null(FaunaModels.mesh(id), id)
	var a := Fauna.Animal.new()
	a.sp = "cormorant"
	a.state = Fauna.St.PERCH
	assert_eq(Life.model(a), "")
	a.base = 5.0
	assert_eq(Life.model(a), "cormorant_dry")
	a.act = "sleep"
	assert_eq(Life.model(a), "", "asleep with its wings folded")
	a.sp = "flamingo"
	assert_eq(Life.model(a), "flamingo_rest")


## An animal on a beach stands on the ground that is drawn: FaunaBank against a near chunk's triangles.
func test_the_bank_is_the_drawn_shore() -> void:
	var grid := SphereGrid.for_freq(32, GlobeSpec.HEX_M)
	var terrain := SphereTerrain.new(grid, 7)
	var cells := SphereCells.new(grid.cell_count())
	for c: int in grid.cells_around(500, 4):
		cells.state[c] = FaunaBank.WATER
	var field := SphereField.new(grid, terrain, cells)
	var job := SphereChunkJob.new()
	job.chunk = grid.cell_chunk[grid.cells_around(500, 5)[-1]]
	job.lod = 0
	job.grid = grid
	job.terrain = terrain
	job.state = cells.state.duplicate()
	for k: int in 3:
		var nz := FastNoiseLite.new()
		nz.seed = terrain.seed_value + 300 + k
		nz.frequency = 1.0 / 26.0
		job.warp.append(nz)
	job.run()
	var bank := FaunaBank.of(field)
	var sloped: int = 0
	var worst: float = 0.0
	for i: int in range(0, job.indices.size(), 3):
		var p: Vector3 = (job.verts[job.indices[i]] + job.verts[job.indices[i + 1]] * 2.0 + job.verts[job.indices[i + 2]]) / 4.0
		var dip: float = bank.dip(p.normalized())
		if dip <= 0.0 or dip >= SphereWater.BELOW_LAND:
			continue
		sloped += 1
		worst = maxf(worst, absf(terrain.ground(p).length() - dip - p.length()))
	assert_gt(sloped, 10, "part of the chunk is a shore")
	assert_lt(worst, 0.06, "metres off the drawn ground")
	# Where no water is near, nothing is left to look up: no slope and no wet ground anywhere in the cell.
	var dry: int = 0
	for c: int in grid.cells_around(500, 8):
		if not bank.inland(c):
			continue
		dry += 1
		for i: int in grid.nbr_count[c]:
			var d: Vector3 = grid.centers[c].lerp(grid.tri_center[grid.cell_tri[c * SphereGrid.MAX_N + i]], 0.9).normalized()
			assert_eq(bank.dip(d), 0.0)
			assert_eq(bank._job._wetness(d, c), 0.0)
	assert_gt(dry, 20)
	assert_false(bank.inland(500), "a lake")
	# The quick answer for dry ground is the same as the long one, in whatever order the spots are asked.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var wrong: int = 0
	var fresh := FaunaBank.new()
	fresh.setup(field)
	for i: int in 6000:
		var at: Vector3 = (grid.centers[500] + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * fresh._job._cell_ang * 16.0).normalized()
		var quick: float = fresh.dip(at)
		bank._dry.clear()
		wrong += 0 if quick == bank.dip(at) else 1
	assert_eq(wrong, 0)
	assert_false(bank.inland(-1))
