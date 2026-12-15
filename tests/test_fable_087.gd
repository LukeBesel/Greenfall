extends GutTest
## [F087] Discovery rewards under high crew automation: an unattended sweep of the whole start
## region, before the player has ever been near, pays nothing for what is buried, removes no
## part and makes none twice over repeated loads. Also the split of Parts between the sweep
## and the ground (F087_REPORT=1 prints it).

const Replay := preload("res://tools/fable/f090/replay.gd")
const Ledger := preload("res://systems/fable/f082/part_ledger.gd")
const HOME := 100
const RINGS := 8

var grid: SphereGrid
var _old: Array


func before_all() -> void:
	grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)


func before_each() -> void:
	_old = [GameState.stats, GameState.orbit, GameState.currencies, GameState.flags]
	GameState.stats = {}
	GameState.orbit = {}
	GameState.flags = {}
	GameState.currencies = {"parts": BigNum.zero()}


func after_each() -> void:
	GameState.stats = _old[0]
	GameState.orbit = _old[1]
	GameState.currencies = _old[2]
	GameState.flags = _old[3]


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _all(s: Dictionary, order: PackedInt32Array) -> Dictionary:
	for c: int in order:
		Replay.visit(s, c, 0)
	return Replay.ledger(s)


func test_an_unattended_sweep_removes_no_part_and_no_load_makes_one_twice() -> void:
	var rng := RandomNumberGenerator.new()
	for n: int in 6:
		var world_seed := 9001 + n * 53
		rng.seed = world_seed
		GameState.currencies = {"parts": BigNum.zero()}
		var region := grid.cells_around(HOME, RINGS)
		# What the ground holds if no robot ever works: the untouched world.
		var untouched := Replay.open(grid, world_seed)
		var book0 := _all(untouched, region)
		assert_gt(book0.size(), 20, "seed %d has parts to lose" % world_seed)
		# The crews clean every hex of the region while none of it is made (the player is away).
		var s := Replay.open(grid, world_seed)
		var swept := Replay.sweep(s, region, 1.0, rng)
		assert_gt(swept, 100)
		assert_eq(_parts(), 0.0, "the sweep is paid nothing for buried parts (hex salvage is paid by HexSalvage, not here)")
		var saved := Replay.save(s)
		var junk: PackedFloat32Array = (s["field"] as SphereField).cells.junk
		# Five loads in five orders, the player digging a few each time.
		var paid := 0.0
		var dug := 0
		for load: int in 5:
			var again := Replay.open(grid, world_seed, saved, junk)
			var order := region.duplicate()
			match load % 3:
				1:
					order.reverse()
				2:
					order.sort()
			var book := _all(again, order)
			assert_eq(book.size(), book0.size(), "seed %d load %d: every part of the untouched world is there" % [world_seed, load])
			var acc := Replay.account(book)
			assert_eq(int(acc["most_copies"]), 1)
			assert_eq(int(acc["claimed"]), dug, "only what the player dug is claimed")
			assert_almost_eq(float(acc["claimed_worth"]) + float(acc["unclaimed_worth"]), Ledger.total(book0), 0.001, "the ground's worth never changes")
			var f: SphereField = again["field"]
			for key: int in book:
				if not book[key]["claimed"]:
					var i: int = book[key]["index"]
					assert_false(f.cells.is_dirty(key >> 2))
					if f.nearest_part(f.part_pos[i], 0.5) != i:
						fail_test("part %d on a swept hex does not answer the detector" % key)
			dug += Replay.dig(again, order, 0.2, rng)
			paid += float(again["paid"])
			assert_almost_eq(_parts(), paid, 0.001)
			saved = Replay.save(again)
		assert_gt(dug, 0)


func test_report_split_between_sweep_and_ground() -> void:
	var salvage := 0.0
	var ground := 0.0
	var parts := 0
	var hexes := 0
	for n: int in 12:
		var s := Replay.open(grid, 9001 + n * 53)
		var f: SphereField = s["field"]
		for c: int in grid.cells_around(HOME, RINGS):
			if f.cells.state[c] == Replay.WATER_STATE or f.hex_hub[c] == 1:
				continue
			hexes += 1
			Replay.visit(s, c, 0)
		var book := Replay.ledger(s)
		parts += book.size()
		ground += Ledger.total(book)
	salvage = float(hexes) * float(HexSalvage.per_hex())
	assert_gt(ground, salvage, "the ground holds more than the sweep is paid: digging stays worth it")
	if OS.get_environment("F087_REPORT") != "":
		print("F087 | 12 seeds, %d land hexes | sweep paid %.0f Parts (%.2f a hex) | buried %d parts worth %.0f (%.2f a hex) | the sweep takes %.0f%% of all Parts there" % [
			hexes, salvage, salvage / hexes, parts, ground, ground / hexes, 100.0 * salvage / (salvage + ground)])
