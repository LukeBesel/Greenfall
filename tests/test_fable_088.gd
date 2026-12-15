extends GutTest
## [F088] Proximity pickup against focused scanner retrieval at every reach level, on the
## junk and buried parts of real SphereFields (systems/fable/f088/part_reach.gd).
## F088_SEEDS sets the sample (default 12 seeds x 40 hexes).

const Reach := preload("res://systems/fable/f088/part_reach.gd")
const Supply := preload("res://systems/fable/f081/parts_supply.gd")
const HOME := 100
const HEXES := 40

var grid: SphereGrid
var _old: Array
var _fields: Array = []


func before_all() -> void:
	grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)
	_old = [GameState.stats, GameState.orbit]
	GameState.stats = {}
	GameState.orbit = {}
	var seeds := int(OS.get_environment("F088_SEEDS")) if OS.has_environment("F088_SEEDS") else 12
	for s: int in seeds:
		var cells := SphereCells.new(grid.cell_count())
		var f := SphereField.new(grid, SphereTerrain.new(grid), cells, 8800 + s)
		var order := Supply.order(f, HOME, HEXES)
		for c: int in order:
			f.materialize(c)
		_fields.append([f, order])


func after_all() -> void:
	GameState.stats = _old[0]
	GameState.orbit = _old[1]
	_fields.clear()


func _stat(id: String, level: int) -> float:
	var uid := ""
	for u: String in Economy.upgrade_defs:
		if str(Economy.upgrade_defs[u].get("stat", "")) == id:
			uid = u
	return Economy.stat(id, {uid: level})


func _max_level(id: String) -> int:
	for u: String in Economy.upgrade_defs:
		if str(Economy.upgrade_defs[u].get("stat", "")) == id:
			return int(Economy.upgrade_defs[u].get("max_level", 0))
	return 0


## Totals over the whole sample for one rule set.
func _run(scoop_m: float, pickup_m: float, scan_m: float, retrieve_m: float, auto_max: int = 4) -> Dictionary:
	var speed := Economy.base_stat("move_speed")
	var t := {"near": 0.0, "focused": 0.0, "missed": 0.0, "detour_s": 0.0, "walk_m": 0.0, "near_n": 0, "focused_n": 0, "missed_n": 0, "hexes": 0}
	for pair: Array in _fields:
		var f: SphereField = pair[0]
		var at: Vector3 = f.terrain.ground(grid.centers[HOME])
		for c: int in pair[1]:
			var h := Reach.hex(f, c, at, scoop_m, pickup_m, scan_m, retrieve_m, speed, auto_max)
			at = h["end"]
			for k: String in t:
				if k != "hexes":
					t[k] += h[k]
			t["hexes"] += 1
	t["all"] = float(t["near"]) + float(t["focused"]) + float(t["missed"])
	t["walk_s"] = float(t["walk_m"]) / speed
	return t


func _row(label: String, t: Dictionary) -> String:
	var per_min := float(t["focused"]) / maxf(float(t["detour_s"]), 0.001) * 60.0
	return "%-34s near %3.0f%% | scanner adds %3.0f%% | missed %3.0f%% | Parts/hex %5.2f + %5.2f | scan pays %4.0f Parts per minute off the line" % [
		label, 100.0 * t["near"] / t["all"], 100.0 * t["focused"] / t["all"], 100.0 * t["missed"] / t["all"],
		float(t["near"]) / t["hexes"], float(t["focused"]) / t["hexes"], per_min]


## The walk model is sane: longer reach, shorter walk; every piece ends within reach.
func test_the_cleaning_walk_reaches_every_piece_and_shortens_with_reach() -> void:
	var f: SphereField = _fields[0][0]
	var last := INF
	for level: int in [0, 3, 6, 10]:
		var reach := _stat("scoop_reach", level)
		var metres := 0.0
		var at: Vector3 = f.terrain.ground(grid.centers[HOME])
		for c: int in (_fields[0][1] as PackedInt32Array).slice(0, 15):
			var path := Reach.walk(f, c, reach, at)
			for p: int in f.pieces_in(c):
				assert_lte(Reach.off_line_m(path, f.piece_xf[p].origin), reach + 0.01, "piece within reach of the walk")
			metres += Reach.length_m(path)
			at = path[path.size() - 1]
		gut.p("F088 scoop reach level %d (%.1f m): %.0f m walked over 15 hexes" % [level, reach, metres])
		assert_lt(metres, last + 0.01, "a longer reach never lengthens the walk")
		last = metres


## Rule A: proximity radius = scoop reach (it grows with the Laser Reach upgrade).
## The question: how much is left for the scanner at each level?
func test_proximity_tied_to_scoop_reach_starves_the_scanner_as_reach_grows() -> void:
	var scan0 := _stat("detector_range", 0)
	var left_first := 0.0
	var left_last := 0.0
	for level: int in range(0, _max_level("scoop_reach") + 1):
		var reach := _stat("scoop_reach", level)
		var t := _run(reach, reach, scan0, reach)
		gut.p("F088 A " + _row("reach L%d %.1f m, pickup = reach" % [level, reach], t))
		var scanner_share: float = float(t["focused"]) / t["all"]
		if level == 0:
			left_first = scanner_share
		left_last = scanner_share
	assert_lt(left_last, left_first, "the scanner's share shrinks as scoop reach grows")
	gut.p("F088 A scanner's share of all buried Parts: %.0f%% at level 0, %.0f%% at the top level" % [left_first * 100.0, left_last * 100.0])


## Rule B: proximity is a fixed small radius (today's dig range) and only for common
## parts; Restored and better always need the scanner. Reach upgrades shorten the detour
## (retrieve from scoop reach) and the Detector Coil widens what is seen.
func test_fixed_proximity_and_rarity_gate_keep_the_scanner_worth_using_at_every_level() -> void:
	var dig_m := float(Economy.parts.get("detector", {}).get("dig_range", 1.4))
	var worst_share := 1.0
	var worst_rate := INF
	for level: int in range(0, _max_level("scoop_reach") + 1):
		var reach := _stat("scoop_reach", level)
		var t := _run(reach, dig_m, _stat("detector_range", 0), reach, 1)
		gut.p("F088 B " + _row("reach L%d %.1f m, pickup %.1f m common" % [level, reach, dig_m], t))
		worst_share = minf(worst_share, float(t["focused"]) / t["all"])
		worst_rate = minf(worst_rate, float(t["focused"]) / maxf(float(t["detour_s"]), 0.001) * 60.0)
	assert_gt(worst_share, 0.6, "the scanner brings in most of the Parts at every reach level")
	var clean_rate: float = HexSalvage.per_hex() / (float(_run(_stat("scoop_reach", 0), 0.0, 0.0, 0.0)["walk_s"]) / (_fields.size() * HEXES)) * 60.0
	gut.p("F088 B for scale: cleaning itself pays about %.1f Parts per minute of walking (salvage only)" % clean_rate)
	assert_gt(worst_rate, clean_rate * 3.0, "a minute of scanning beats a minute of plain cleaning by a wide margin")
	# The Detector Coil still matters: each level sees more from the line.
	var last := -1.0
	for level: int in range(0, _max_level("detector_range") + 1):
		var t := _run(_stat("scoop_reach", 0), dig_m, _stat("detector_range", level), _stat("scoop_reach", 0), 1)
		gut.p("F088 B " + _row("coil L%d %.0f m" % [level, _stat("detector_range", level)], t))
		assert_gte(float(t["focused"]) + 0.001, last, "a longer coil never finds less")
		last = float(t["focused"])


## Today's game for reference: no proximity pickup at all, the scanner plus a dig.
func test_reference_todays_dig_only() -> void:
	var dig_m := float(Economy.parts.get("detector", {}).get("dig_range", 1.4))
	var dig_s := float(Economy.parts.get("detector", {}).get("dig_time", 1.3))
	var t := _run(_stat("scoop_reach", 0), 0.0, _stat("detector_range", 0), dig_m)
	var with_dig: float = float(t["detour_s"]) + (dig_s - Reach.FOCUS_S) * int(t["focused_n"])
	gut.p("F088 today " + _row("no proximity, dig at %.1f m" % dig_m, t))
	gut.p("F088 today: %.0f Parts per minute off the line with the %.1f s dig; %.1f buried Parts per hex, %.2f parts per hex" % [
		float(t["focused"]) / with_dig * 60.0, dig_s, float(t["all"]) / t["hexes"], float(int(t["near_n"]) + int(t["focused_n"]) + int(t["missed_n"])) / t["hexes"]])
	assert_almost_eq(float(t["missed"]), 0.0, 0.001, "inside a hex every part is within the base scanner range of the walk")


## Ground the crew already cleaned: no junk walk leads Lumi over the parts, he just
## crosses it. Here the Detector Coil decides what he sees from his line, and proximity
## pickup barely matters whatever its radius. This is where scanning stays a skill.
func test_on_crew_cleaned_ground_the_coil_decides_and_proximity_barely_matters() -> void:
	var speed := Economy.base_stat("move_speed")
	var worlds: Array = []
	for s: int in 4:
		var cells := SphereCells.new(grid.cell_count())
		var f := SphereField.new(grid, SphereTerrain.new(grid), cells, 8900 + s)
		# A straight crossing of 24 hexes away from the yard.
		var far: int = Supply.order(f, HOME, 900)[899]
		var line := PackedInt32Array([HOME])
		while line.size() < 24:
			var here := line[line.size() - 1]
			var best := here
			var best_d := grid.distance_m(here, far)
			for nb: int in grid.neighbors(here):
				if grid.distance_m(nb, far) < best_d and f.cells.state[nb] != 5:
					best_d = grid.distance_m(nb, far)
					best = nb
			if best == here:
				break
			line.append(best)
		var path := PackedVector3Array()
		var corridor := {}
		for c: int in line:
			path.append(f.terrain.ground(grid.centers[c]))
			for near: int in grid.cells_around(c, 3):
				corridor[near] = true
		for c: int in corridor:
			if f.cells.state[c] != 5:
				f._roll_parts(c) if not f._cell_parts.has(c) else null
		worlds.append([f, path, corridor.keys()])
	var rows: Array[Dictionary] = []
	for coil: int in range(0, _max_level("detector_range") + 1):
		var scan := _stat("detector_range", coil)
		var row := {"coil": coil, "scan": scan, "seen": 0.0, "detour_s": 0.0, "walk_s": 0.0, "near14": 0.0, "near64": 0.0}
		for w: Array in worlds:
			var f: SphereField = w[0]
			var path: PackedVector3Array = w[1]
			row["walk_s"] += Reach.length_m(path) / speed
			for c: int in w[2]:
				for i: int in f.parts_in(c):
					var d := Reach.off_line_m(path, f.part_pos[i])
					var v := RobotParts.value(f.part_rarity[i])
					if d <= 1.4:
						row["near14"] += v
					if d <= _stat("scoop_reach", _max_level("scoop_reach")):
						row["near64"] += v
					if d <= scan * float(Economy.rarity(f.part_rarity[i]).get("signal", 1.0)):
						row["seen"] += v
						row["detour_s"] += 2.0 * maxf(0.0, d - _stat("scoop_reach", 0)) / speed + Reach.FOCUS_S
		rows.append(row)
		gut.p("F088 C coil L%d %.0f m: scanner sees %.0f Parts along 4 crossings (%.0f per minute incl. detours); proximity alone takes %.0f at 1.4 m, %.0f at 6.4 m" % [
			coil, scan, row["seen"], float(row["seen"]) / (float(row["walk_s"]) + float(row["detour_s"])) * 60.0, row["near14"], row["near64"]])
	for i: int in range(1, rows.size()):
		assert_gt(float(rows[i]["seen"]), float(rows[i - 1]["seen"]), "every coil level shows more from the line")
	assert_gt(float(rows[0]["seen"]), 3.0 * float(rows[0]["near64"]), "even the largest proximity radius takes a fraction of what the base scanner shows")
	assert_gt(float(rows[rows.size() - 1]["seen"]), 1.8 * float(rows[0]["seen"]), "the full coil about doubles the base scanner's take or better")
