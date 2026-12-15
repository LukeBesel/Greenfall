extends GutTest
## [f120] The personal scanner upgrades at the game's prices: what each Detector Coil level and
## the Signal Finder add to Parts a minute, and to the wait for the next robot.
## docs/fable/F120.md has the tables this prints.

const Scanner := preload("res://systems/fable/f120/scanner_path.gd")
const SEEDS: Array[int] = [4471, 9001, 77]
const MINUTES: float = 6.0

var _fields: Array = []
var _rates: Array = []
var _runs: Array = []


func before_all() -> void:
	for sd: int in SEEDS:
		var f := Scanner.make_field(sd)
		_fields.append(f)
		var per: Array = []
		var runs: Array = []
		for level: int in 7:
			# Four headings per field, so one lucky first reading does not decide a level.
			var set: Array = []
			var sum := 0.0
			for heading: float in [0.0, 1.6, 3.1, 4.7]:
				var r := Scanner.hunt(f, level, MINUTES, heading)
				set.append(r)
				sum += float(r.parts_per_min)
			per.append(sum / set.size())
			runs.append(set)
		_rates.append(per)
		_runs.append(runs)


func test_the_field_matches_the_globe_and_is_left_untouched() -> void:
	var f: HexField = _fields[0]
	var gap := INF
	for i: int in range(1, 40):
		gap = minf(gap, f.hex_center(0).distance_to(f.hex_center(i)))
	assert_almost_eq(gap, 17.0, 0.05, "hexes 17 m apart, as on Verdance")
	var open := 0
	for i: int in f.hex_count():
		open += int(f.hex_hub[i] == 0)
	assert_almost_eq(float(f.part_pos.size()) / float(open), float(Economy.parts.chance_per_hex), 0.06, "buried at the data file's chance")
	for field: HexField in _fields:
		assert_eq(field.part_found.count(1), 0, "the hunts put every part back")
	for runs: Array in _runs:
		for pair: Array in runs:
			for r: Dictionary in pair:
				assert_gt(int(r.left_buried), int(r.dug) / 2, "no run emptied its field (level %d)" % int(r.level))


func test_prices_and_ranges_are_the_benchs_own() -> void:
	var want_range := [16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0]
	var dm := Designs.mult("detector_range")
	var total := 0.0
	for level: int in 7:
		assert_almost_eq(Scanner.range_at(level), want_range[level] * dm, 0.01)
		assert_almost_eq(Scanner.price_to(level), total, 0.01)
		if level < 6:
			total += Economy.upgrade_cost("detector_range", level).to_float()
	assert_eq(Economy.upgrade_cost("detector_range", 0).to_float(), 160.0)
	assert_eq(Economy.upgrade_cost("signal_finder", 0).to_float(), 400.0)
	assert_eq(Scanner.price_to(1, true), 560.0, "the Signal Finder needs Coil 1 first")
	gut.p("all six Coil levels: %d cubes" % int(Scanner.price_to(6)))


func test_hunting_with_the_base_detector_already_pays_far_more_than_waiting() -> void:
	gut.p("level  range  price   Parts/min by seed %s   no-reading share" % str(SEEDS))
	for level: int in 7:
		var row := "  %d    %4.0f m  %5d  " % [level, Scanner.range_at(level), int(Scanner.price_to(level))]
		var blind := 0.0
		for s: int in SEEDS.size():
			row += " %5.0f" % float(_rates[s][level])
			for r: Dictionary in _runs[s][level]:
				blind += float(r.blind_share) / 4.0 / SEEDS.size()
		gut.p(row + "     %4.1f%%" % (blind * 100.0))
	for s: int in SEEDS.size():
		assert_gt(float(_rates[s][0]), 60.0, "over 60 Parts a minute with no upgrade (seed %d)" % SEEDS[s])
	# The first Haul Bug's 40 Parts took a hands-off player 7.8 min (docs/fable/F015.md): 5 a minute.
	var passive := 40.0 / 7.8
	for type_id: String in ["scoopie", "haulbug"]:
		for owned: int in [0, 1, 2, 4, 8]:
			var need := Scanner.bot_parts(type_id, owned)
			var worst := INF
			for s: int in SEEDS.size():
				worst = minf(worst, float(_rates[s][0]))
			gut.p("%s number %d: %d Parts. Waiting %.1f min, hunting with no upgrade %.1f min" % [type_id, owned + 1, int(need), need / passive, need / worst])
			assert_lt(need / worst, need / passive / 8.0, "at least 8 times sooner by hunting")


func test_the_coil_stops_helping_at_level_two() -> void:
	var dominated := Scanner.dominated_levels(_rates)
	gut.p("strictly dominated Coil levels (cost more, hunt no faster on any seed): %s" % str(dominated))
	for level: int in [5, 6]:
		assert_has(dominated, level, "level %d" % level)
	for s: int in SEEDS.size():
		var at_two := maxf(float(_rates[s][1]), float(_rates[s][2]))
		for level: int in range(3, 7):
			assert_lt(float(_rates[s][level]), at_two * 1.10, "level %d is within 10%% of levels 1 and 2 (seed %d)" % [level, SEEDS[s]])
		assert_gt(at_two, float(_rates[s][0]) * 1.04, "levels 1 and 2 do help a hunter (seed %d)" % SEEDS[s])
	for level: int in range(1, 7):
		var lo := INF
		var hi := -INF
		for s: int in SEEDS.size():
			var gain := float(_rates[s][level]) / float(_rates[s][0]) - 1.0
			lo = minf(lo, gain)
			hi = maxf(hi, gain)
		gut.p("level %d: %+.0f%% to %+.0f%% Parts a minute over the base detector, %d cubes in all" % [level, lo * 100.0, hi * 100.0, int(Scanner.price_to(level))])
		assert_lt(hi, 0.5, "no level adds half again (level %d)" % level)


func test_the_signal_finder_adds_less_than_a_minute_of_hunting_per_event() -> void:
	var early := Scanner.finder_parts_per_min(["supply_drop", "robot_hiccup", "rare_part_signal"])
	var late := Scanner.finder_parts_per_min(["supply_drop", "rain_shower", "robot_hiccup", "wildlife_visit", "rare_part_signal"])
	gut.p("Signal Finder early: %s" % early)
	gut.p("Signal Finder late: %s" % late)
	assert_almost_eq(float(early.parts_each), 181.25, 0.01, "75 Parts and a Vintage or Legendary part on average")
	assert_gt(float(early.minutes_between), 20.0)
	for s: int in SEEDS.size():
		assert_gt(float(_rates[s][0]), float(early.parts_per_min) * 8.0, "plain hunting brings over 8 times its Parts a minute")
		assert_gt(float(_rates[s][0]) * 2.0, float(early.parts_each), "one signal is under two minutes of plain hunting")
