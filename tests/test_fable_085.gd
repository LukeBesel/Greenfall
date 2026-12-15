extends GutTest
## [F085] The pity rule of systems/fable/f085/scan_pity.gd against real SphereFields:
## save rerolls, early windfalls, repeated visits, and what it costs and gives over a
## wide seed sample. F085_SEEDS sets the sample (default 400).

const Pity := preload("res://systems/fable/f085/scan_pity.gd")
const Supply := preload("res://systems/fable/f081/parts_supply.gd")
const PartLedger := preload("res://systems/fable/f082/part_ledger.gd")
const HOME := 100

var grid: SphereGrid
var _old: Array


func before_all() -> void:
	grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)


func before_each() -> void:
	_old = [GameState.stats, GameState.orbit, GameState.currencies.duplicate()]
	GameState.stats = {}
	GameState.orbit = {}


func after_each() -> void:
	GameState.stats = _old[0]
	GameState.orbit = _old[1]
	GameState.currencies = _old[2]


func _field(world_seed: int) -> SphereField:
	var cells := SphereCells.new(grid.cell_count())
	return autofree(SphereField.new(grid, SphereTerrain.new(grid), cells, world_seed)) as SphereField


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


## The values of the parts a player digs up, nearest hex first, without making any cell.
func _dig_values(world_seed: int, digs: int, cells: PackedInt32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for c: int in cells:
		for r: int in Pity.rarities_in(world_seed, c):
			out.append(RobotParts.value(r))
			if out.size() == digs:
				return out
	return out


func _pct(values: Array, p: float) -> float:
	var v := values.duplicate()
	v.sort()
	return float(v[clampi(int(round(p * (v.size() - 1))), 0, v.size() - 1)])


## The module's seeded draw is the field's own draw (guards against the two drifting apart).
func test_rarities_read_from_the_seed_match_the_fields_roll() -> void:
	var checked := 0
	for world_seed: int in [4471, 9, 123456, 77, 2026]:
		var f := _field(world_seed)
		for c: int in Supply.order(f, HOME, 150):
			if not f._cell_parts.has(c):
				f._roll_parts(c)
			var mine := Pity.rarities_in(world_seed, c)
			var theirs := PackedInt32Array()
			for i: int in f.parts_in(c):
				theirs.append(f.part_rarity[i])
			assert_eq(mine, theirs, "seed %d cell %d" % [world_seed, c])
			checked += theirs.size()
	assert_gt(checked, 250, "several hundred parts compared")


## The order of digs can change the total, but only inside hard bounds: never under the
## floor line, never over the per-part ceiling; best parts first is the least, worst
## parts first the most.
func test_order_of_digs_moves_the_total_only_inside_the_bounds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 85
	var mean := Pity.mean_value()
	for world_seed: int in [11, 12, 13, 14, 15, 16]:
		var f := _field(world_seed)
		var values: Array = Array(_dig_values(world_seed, 40, Supply.order(f, HOME, 200)))
		var base_all := 0.0
		for v: float in values:
			base_all += v
		var low := maxf(base_all, floorf(Pity.FLOOR * values.size() * mean))
		var high := base_all + Pity.ceiling(values)
		var totals: Array[float] = []
		for trial: int in 25:
			var order := values.duplicate()
			if trial == 1:
				order.sort()
			elif trial == 2:
				order.sort()
				order.reverse()
			elif trial > 2:
				for i: int in range(order.size() - 1, 0, -1):
					var j := rng.randi_range(0, i)
					var tmp: float = order[i]
					order[i] = order[j]
					order[j] = tmp
			var n := 0
			var base := 0.0
			var paid := 0.0
			for v: float in order:
				var extra := Pity.bonus(n, base, v)
				assert_gte(extra, 0.0, "a bonus is never negative")
				paid += v + extra
				n += 1
				base += v
				assert_gte(paid + 0.001, floorf(Pity.FLOOR * n * mean), "never under the floor line at any point")
			totals.append(paid)
			assert_gte(paid + 0.001, low, "at least the floor")
			assert_lte(paid, high + 0.001, "at most the ceiling")
		assert_gt(totals[1], totals[0] - 0.001, "worst parts first pays the most")
		assert_almost_eq(totals[2], low, 0.001, "best parts first pays only the floor")
		gut.p("F085 seed %d, 40 digs worth %.0f: as found %.0f, best first %.0f, worst first %.0f (ceiling %.0f)" % [
			world_seed, base_all, totals[0], totals[2], totals[1], high])


## Digging on a real field with a save and reload before every dig pays exactly what one
## unbroken session pays, and a part already found pays nothing on any later visit.
func test_reloading_before_each_dig_changes_nothing_and_revisits_pay_nothing() -> void:
	for world_seed: int in [21, 22, 23]:
		var plain := _field(world_seed)
		var cells := Supply.order(plain, HOME, 60)
		var keys: Array[int] = []
		for c: int in cells:
			plain.materialize(c)
			for i: int in plain.parts_in(c):
				keys.append(PartLedger.key_of(plain, i))
		keys = keys.slice(0, 20)
		var start := _parts()
		var plain_pay: Array = []
		for key: int in keys:
			plain_pay.append(Pity.claim(plain, key))
		var plain_total := _parts() - start
		# The same digs, each after a save, a fresh field and a load.
		start = _parts()
		var saved := {}
		var reload_pay: Array = []
		var f: SphereField
		for key: int in keys:
			f = _field(world_seed)
			if not saved.is_empty():
				f.apply_dict(JSON.parse_string(JSON.stringify(saved)))
			f.materialize(key >> 2)
			# A reload "reroll": ask twice, from two loads of the same save.
			var twin := _field(world_seed)
			if not saved.is_empty():
				twin.apply_dict(JSON.parse_string(JSON.stringify(saved)))
			twin.materialize(key >> 2)
			var before := Pity.progress_of(twin)
			var i := PartLedger.index_of(twin, key)
			var offered := Pity.bonus(int(before[0]), float(before[1]), RobotParts.value(twin.part_rarity[i]))
			var got: Array = Pity.claim(f, key)
			assert_almost_eq(float(got[1]), offered, 0.0001, "the bonus on offer is the same on every load")
			reload_pay.append(got)
			assert_eq(Pity.claim(f, key), [0.0, 0.0], "the same part again pays nothing")
			saved = f.to_dict()
		assert_eq(reload_pay, plain_pay, "seed %d: every dig pays the same with or without reloads" % world_seed)
		assert_almost_eq(_parts() - start, plain_total, 0.001, "seed %d: the wallet agrees" % world_seed)
		# A later visit: a new session walks over every hex again.
		var again := _field(world_seed)
		again.apply_dict(JSON.parse_string(JSON.stringify(saved)))
		var held := _parts()
		for key: int in keys:
			again.materialize(key >> 2)
			assert_eq(Pity.claim(again, key), [0.0, 0.0])
		assert_eq(_parts(), held, "a return visit pays nothing")
		assert_eq(Pity.progress_of(again), Pity.progress(saved), "progress is read from the save alone")
		gut.p("F085 seed %d: 20 digs paid %.0f Parts, %.0f of it bonus" % [world_seed, plain_total, plain_total - float(Pity.progress(saved)[1])])


## A lucky start is used up before any bonus: no bonus while the finds are above the floor.
func test_an_early_windfall_is_spent_before_any_bonus() -> void:
	var mean := Pity.mean_value()
	for first: float in [75.0, 200.0]:
		var n := 1
		var base := first
		var dry := 0
		while Pity.bonus(n, base, 5.0) == 0.0 and n < 500:
			n += 1
			base += 5.0
			dry += 1
		gut.p("F085 a first find of %.0f Parts: the next %d rusty finds pay no bonus" % [first, dry])
		assert_almost_eq(float(dry), floorf((first - Pity.FLOOR * mean) / (Pity.FLOOR * mean - 5.0)), 1.5, "until the floor line catches up")
		assert_gt(dry, 10, "a windfall buys a long stretch without pity")
	assert_eq(Pity.bonus(0, 0.0, 200.0), 0.0, "a windfall itself gets no bonus")
	assert_eq(Pity.bonus(0, 0.0, 30.0), 0.0, "an above-floor find gets no bonus")
	assert_almost_eq(Pity.bonus(0, 0.0, 5.0), floorf(Pity.FLOOR * mean) - 5.0, 0.0001, "a rusty first find is topped up to the floor")


## Across a wide seed sample: what the unlucky get, what the lucky do not, and what it costs.
func test_wide_seed_sample_helps_the_unlucky_and_stays_bounded() -> void:
	var seeds := int(OS.get_environment("F085_SEEDS")) if OS.has_environment("F085_SEEDS") else 400
	var probe := _field(1)
	var cells := Supply.order(probe, HOME, 400)
	var mean := Pity.mean_value()
	var marks: Array[int] = [5, 10, 20, 50, 100]
	var worst_streak := 0
	for share: float in [0.4, 0.5, 0.6]:
		var rows: Array[String] = []
		for mark: int in marks:
			var plain: Array = []
			var with: Array = []
			var helped := 0
			for s: int in seeds:
				var values := _dig_values(1000 + s, mark, cells)
				var n := 0
				var base := 0.0
				var paid := 0.0
				var streak := 0
				for v: float in values:
					paid += v + Pity.bonus(n, base, v, share)
					n += 1
					base += v
					streak = streak + 1 if v <= 5.0 else 0
					worst_streak = maxi(worst_streak, streak)
				plain.append(base)
				with.append(paid)
				helped += int(paid > base + 0.001)
				assert_gte(paid + 0.001, maxf(base, floorf(share * n * mean)), "never under the floor line")
				assert_lte(paid - base, Pity.ceiling(Array(values), share) + 0.001, "bonus under its ceiling")
			var mean_plain := 0.0
			var mean_with := 0.0
			for i: int in plain.size():
				mean_plain += float(plain[i]) / plain.size()
				mean_with += float(with[i]) / with.size()
			rows.append("%d digs: 5th pct %.0f -> %.0f, median %.0f -> %.0f, mean +%.1f%%, %d%% of seeds helped" % [
				mark, _pct(plain, 0.05), _pct(with, 0.05), _pct(plain, 0.5), _pct(with, 0.5),
				(mean_with / mean_plain - 1.0) * 100.0, roundi(100.0 * helped / seeds)])
			if share == Pity.FLOOR:
				assert_gte(_pct(with, 0.05), _pct(plain, 0.05), "the unlucky end is never worse")
				assert_lt(_pct(with, 0.95) / _pct(plain, 0.95), 1.03, "the lucky end gains under 3%")
				if mark >= 50:
					assert_lt(mean_with / mean_plain - 1.0, 0.02, "under 2% more Parts on average from 50 digs on")
		gut.p("F085 floor %.0f%% of the %.2f mean, %d seeds:\n      %s" % [share * 100.0, mean, seeds, "\n      ".join(rows)])
	gut.p("F085 longest run of rusty finds in the sample: %d" % worst_streak)
