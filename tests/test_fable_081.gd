extends GutTest
## [F081] The Parts a player can have before each early crew purchase, across world seeds, for
## a crew that only cleans and a player who also digs; and three scarcity remedies compared on
## the same seeds. F081_REPORT=1 prints the tables (tools/fable/f081/supply.sh).

const Supply := preload("res://systems/fable/f081/parts_supply.gd")
const HOME := 100
const HEXES := 320

var grid: SphereGrid
var _old: Array


func before_all() -> void:
	grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)


func before_each() -> void:
	_old = [GameState.stats, GameState.orbit]
	GameState.stats = {}
	GameState.orbit = {}


func after_each() -> void:
	GameState.stats = _old[0]
	GameState.orbit = _old[1]


func _field(world_seed: int) -> SphereField:
	var cells := SphereCells.new(grid.cell_count())
	return autofree(SphereField.new(grid, SphereTerrain.new(grid), cells, world_seed)) as SphereField


func _pct(values: Array, p: float) -> float:
	var v := values.duplicate()
	v.sort()
	return float(v[clampi(int(round(p * (v.size() - 1))), 0, v.size() - 1)])


func test_the_series_is_the_games_own_roll_and_the_same_on_a_second_read() -> void:
	var f := _field(4471)
	var a := Supply.series(f, HOME, 120)
	var b := Supply.series(_field(4471), HOME, 120)
	assert_eq(a, b, "same seed, same buried parts")
	assert_ne(a, Supply.series(_field(4472), HOME, 120), "another seed, another layout")
	var with_parts := 0
	var worth := 0.0
	for h: Vector2 in a:
		assert_eq(h.x, HexSalvage.per_hex())
		with_parts += int(h.y > 0.0)
		worth += h.y
	var chance := float(Economy.parts.get("chance_per_hex", 0.0))
	assert_almost_eq(float(with_parts) / a.size(), chance, 0.15, "about the table's chance of a part per hex")
	assert_gt(worth, 0.0)
	# The roll is the field's: what the module reports is what a dig would pay.
	var c := Supply.order(f, HOME, 120)[0]
	var listed := Supply.buried(f, c)
	assert_eq(listed.size(), f.parts_in(c).size())


func test_the_bill_uses_the_games_prices() -> void:
	var bill := Supply.bill()
	assert_eq(bill.size(), 6)
	assert_eq(float(bill[0].parts), float(Economy.robots["scoopie"]["parts"]))
	assert_gt(float(bill[1].parts), float(bill[0].parts), "the second Scoopie costs more Parts")
	assert_lte(float(bill[0].parts), Supply.KIT_PARTS, "the kit covers the first hire")
	assert_gt(float(bill[1].total), Supply.KIT_PARTS, "and not the second")


func test_remedies_are_bounded_and_leave_the_search_ahead() -> void:
	var totals := {}
	for s: int in 24:
		var hexes := Supply.series(_field(1000 + 37 * s), HOME, HEXES)
		var front := Supply.extras(Supply.FRONT, hexes, false)
		var dry_passive := Supply.extras(Supply.DRY, hexes, false)
		var dry_search := Supply.extras(Supply.DRY, hexes, true)
		var sum := func(a: PackedFloat32Array) -> float:
			var t := 0.0
			for v: float in a:
				t += v
			return t
		assert_eq(sum.call(front), Supply.FRONT_HEXES * Supply.FRONT_EXTRA, "front: the same fixed sum on every seed")
		assert_lte(sum.call(dry_passive), Supply.DRY_CAP * ceilf(float(HEXES) / (Supply.DRY_AFTER + Supply.DRY_RESET)), "dry: capped per spell")
		assert_lte(sum.call(dry_search), sum.call(dry_passive) + Supply.DRY_CAP, "dry: a searcher is paid no more than a crew, bar one spell")
		for remedy: String in [Supply.NONE, Supply.FRONT, Supply.DRY]:
			var passive := Supply.curve(hexes, remedy, false)
			var search := Supply.curve(hexes, remedy, true)
			for n: int in [39, 99, 199]:
				assert_gt(search[n], passive[n] * 2.0, "%s seed %d: after %d hexes digging still more than doubles the crew's Parts" % [remedy, s, n + 1])
			totals[remedy] = float(totals.get(remedy, 0.0)) + passive[199]
	assert_gt(float(totals[Supply.FRONT]), float(totals[Supply.NONE]))


func test_front_loading_halves_the_crew_only_wait_for_the_first_yard() -> void:
	var bill := Supply.bill()
	var yard := float(bill[2].total)  # two Scoopies and a Haul Bug
	for s: int in 12:
		var hexes := Supply.series(_field(2000 + 41 * s), HOME, HEXES)
		var before := Supply.hexes_until(Supply.curve(hexes, Supply.NONE, false), yard)
		var after := Supply.hexes_until(Supply.curve(hexes, Supply.FRONT, false), yard)
		assert_eq(before, int(ceil((yard - Supply.KIT_PARTS) / HexSalvage.per_hex())), "today a crew-only player needs one hex per Part short")
		assert_eq(after, int(ceil((yard - Supply.KIT_PARTS) / (HexSalvage.per_hex() + Supply.FRONT_EXTRA))))


func test_report() -> void:
	if OS.get_environment("F081_REPORT") == "":
		pass_test("table off (F081_REPORT=1 prints it)")
		return
	var seeds := 200
	var bill := Supply.bill()
	var need := {}   # "remedy|style|k" -> [hexes per seed]
	var held := {}   # "remedy|style|n" -> [Parts per seed]
	var styles := {"crew only": [false, 0.0], "digs half": [true, 0.5], "digs all": [true, 1.0]}
	var dry_hexes: Array = []
	for s: int in seeds:
		var hexes := Supply.series(_field(5000 + 101 * s), HOME, HEXES)
		var longest := 0
		var run := 0
		for h: Vector2 in hexes:
			run = 0 if h.y > 0.0 else run + 1
			longest = maxi(longest, run)
		dry_hexes.append(longest)
		for remedy: String in [Supply.NONE, Supply.FRONT, Supply.DRY, Supply.FLAT]:
			for style: String in styles:
				var c := Supply.curve(hexes, remedy, styles[style][0], styles[style][1])
				for k: int in bill.size():
					var key := "%s|%s|%d" % [remedy, style, k]
					if not need.has(key):
						need[key] = []
					var n := Supply.hexes_until(c, float(bill[k].total))
					need[key].append(n if n >= 0 else HEXES + 1)
				for n: int in [20, 40, 80, 160, 320]:
					var key2 := "%s|%s|n%d" % [remedy, style, n]
					if not held.has(key2):
						held[key2] = []
					held[key2].append(c[n - 1])
	print("[f081] %d seeds, %d hexes nearest the yard, kit %d Parts, %.1f Parts salvage a hex" % [seeds, HEXES, int(Supply.KIT_PARTS), HexSalvage.per_hex()])
	print("[f081] longest run of hexes with nothing buried: median %d, 90th %d, worst %d" % [int(_pct(dry_hexes, 0.5)), int(_pct(dry_hexes, 0.9)), int(_pct(dry_hexes, 1.0))])
	print("[f081] BILL | " + " | ".join(bill.map(func(b: Dictionary) -> String: return "%s %d (total %d)" % [b.what, int(b.parts), int(b.total)])))
	print("[f081] HEXES to afford each step: remedy | style | per step: 10th / median / 90th percentile seed")
	for remedy: String in [Supply.NONE, Supply.FRONT, Supply.DRY, Supply.FLAT]:
		for style: String in styles:
			var cols: Array[String] = []
			for k: int in bill.size():
				var v: Array = need["%s|%s|%d" % [remedy, style, k]]
				cols.append("%d / %d / %d" % [int(_pct(v, 0.1)), int(_pct(v, 0.5)), int(_pct(v, 0.9))])
			print("[f081] NEED %s | %s | %s" % [remedy, style, " | ".join(cols)])
	print("[f081] PARTS held after N hexes (nothing spent): remedy | style | N=20, 40, 80, 160, 320 as 10th / median / 90th")
	for remedy: String in [Supply.NONE, Supply.FRONT, Supply.DRY, Supply.FLAT]:
		for style: String in styles:
			var cols: Array[String] = []
			for n: int in [20, 40, 80, 160, 320]:
				var v: Array = held["%s|%s|n%d" % [remedy, style, n]]
				cols.append("%d / %d / %d" % [int(_pct(v, 0.1)), int(_pct(v, 0.5)), int(_pct(v, 0.9))])
			print("[f081] HELD %s | %s | %s" % [remedy, style, " | ".join(cols)])
	pass_test("tables printed")
