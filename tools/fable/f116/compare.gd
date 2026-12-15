extends RefCounted
## F116: the game's straight-line detector reading against a walking-distance reading, on the real
## Verdance starter ground (seed 4471, the Wend and the lakes as water), at every Detector Coil
## level. Same seed, same parts, same standing points for both.

const Ground := preload("res://systems/fable/f116/ground.gd")
const ReachClue := preload("res://systems/fable/f116/reach_clue.gd")

const AREA_M := 700.0
const STRONG := 0.5  # PartDetector.strong_signal: the reading the HUD calls out

var g: Ground
var field: SphereField
var clue: ReachClue
var area := PackedInt32Array()
var shore := PackedInt32Array()
var parts_rolled := 0
var _rolled: Dictionary = {}


func build() -> void:
	g = Ground.new()
	g.build()
	field = SphereField.new(g.globe.grid, g.globe.terrain, g.globe.cells, Ground.SEED)
	clue = ReachClue.new(g.globe.grid, g.globe.cells, field)
	var grid := g.globe.grid
	area = grid.cells_within(grid.centers[g.home], AREA_M, g.home)
	for c: int in area:
		if g.globe.cells.state[c] == 0:
			_rolled[c] = true
			field._roll_parts(c)
			parts_rolled += field.parts_in(c).size()
	# Standing points: land blocks with water within two blocks.
	for c: int in area:
		if g.globe.cells.state[c] == ReachClue.WATER:
			continue
		for n: int in grid.cells_around(c, 2):
			if g.globe.cells.state[n] == ReachClue.WATER:
				shore.append(c)
				break


## Every shore block on the planet instead of the home area (parts are rolled as points need them).
func whole_planet(stride: int) -> void:
	var grid := g.globe.grid
	var st := g.globe.cells.state
	shore = PackedInt32Array()
	var seen := 0
	for c: int in grid.cell_count():
		if st[c] == ReachClue.WATER:
			continue
		var wet := false
		for n: int in grid.neighbors(c):
			if st[n] == ReachClue.WATER:
				wet = true
				break
		if not wet:
			continue
		seen += 1
		if seen % stride != 0:
			continue
		shore.append(c)
		for n: int in grid.cells_around(c, 6):
			if st[n] == 0 and not _rolled.has(n):
				_rolled[n] = true
				field._roll_parts(n)
				parts_rolled += field.parts_in(n).size()


func free_all() -> void:
	g.free_all()


func range_at(level: int) -> float:
	return Economy.stat("detector_range", {"detector_range": level})


## Standing points in block c: its centre and a point halfway to each land neighbour.
func points(c: int) -> Array[Vector3]:
	var grid := g.globe.grid
	var out: Array[Vector3] = [g.globe.terrain.ground(grid.centers[c])]
	for n: int in grid.neighbors(c):
		if g.globe.cells.state[n] != ReachClue.WATER:
			out.append(g.globe.terrain.ground((grid.centers[c] * 0.7 + grid.centers[n] * 0.3).normalized()))
	return out


## One coil level over every `stride`-th shore block.
func run(level: int, stride: int = 1) -> Dictionary:
	var r := range_at(level)
	var out := {"level": level, "range_m": r, "points": 0, "reading": 0, "strong": 0, "detour_2x": 0, "false_hot": 0,
		"other_target": 0, "silenced": 0, "worst_ratio": 1.0, "worst": {}, "max_expanded": 0, "usec": 0,
		"only_far_side": 0, "only_far_side_strong": 0, "far_max": 0.0, "false_max": 0.0}
	var t0 := Time.get_ticks_usec()
	var spent := 0
	for k: int in range(0, shore.size(), stride):
		for pos: Vector3 in points(shore[k]):
			out.points += 1
			var game := clue.direct(pos, r)
			if int(game.part) < 0:
				continue
			out.reading += 1
			var t1 := Time.get_ticks_usec()
			var dist := clue.walk_field(pos, r * 1.6 + 2.0 * GlobeSpec.HEX_M)
			var walk := clue.walk_to_part(int(game.part), pos, dist)
			var mine := clue.reachable(pos, r)
			spent += Time.get_ticks_usec() - t1
			out.max_expanded = maxi(int(out.max_expanded), clue.last_expanded)
			var sig := float(Economy.rarity(field.part_rarity[int(game.part)]).get("signal", 1.0))
			var strong := float(game.strength) >= STRONG
			if strong:
				out.strong += 1
			if walk >= 2.0 * float(game.d) and walk - float(game.d) > GlobeSpec.HEX_M:
				out.detour_2x += 1
			if walk > r * sig:
				out.false_max = maxf(float(out.false_max), float(game.strength))
			if strong and walk > r * sig:
				out.false_hot += 1
			if int(mine.part) != int(game.part):
				out.other_target += 1
				if int(mine.part) < 0:
					out.silenced += 1
			var ratio := walk / maxf(float(game.d), 0.5) if walk < INF else 999.0
			if ratio > float(out.worst_ratio):
				out.worst_ratio = ratio
				out.worst = {"cell": shore[k], "straight_m": snappedf(float(game.d), 0.1), "walk_m": snappedf(walk, 0.1) if walk < INF else -1.0,
					"game_reads": snappedf(float(game.strength), 0.01)}
			# The home side dug out: what does the game read when only far-side parts are left?
			var far := _nearest_unreachable(pos, r, dist)
			if int(far.part) >= 0:
				out.only_far_side += 1
				out.far_max = maxf(float(out.far_max), float(far.strength))
				if float(far.strength) >= STRONG:
					out.only_far_side_strong += 1
	out.usec = spent
	out["total_usec"] = Time.get_ticks_usec() - t0
	return out


## The game's reading once every part Lumi can walk to (within its own signal reach) is found.
func _nearest_unreachable(pos: Vector3, r: float, dist: Dictionary) -> Dictionary:
	var best := {"part": -1, "d": INF, "strength": 0.0}
	var grid := g.globe.grid
	for c: int in grid.cells_around(grid.cell_at(pos), int(ceil(r / 17.3)) + 1):
		for i: int in field.parts_in(c):
			var d := field.part_distance(i, pos)
			if d >= r or d >= float(best.d):
				continue
			var sig := float(Economy.rarity(field.part_rarity[i]).get("signal", 1.0))
			if clue.walk_to_part(i, pos, dist) > r * sig:
				best = {"part": i, "d": d, "strength": clampf(1.0 - d / (r * sig), 0.0, 1.0)}
	return best


static func line(o: Dictionary) -> String:
	return "coil %d (%.0f m): %d points, %d with a reading, %d strong | walk at least twice the straight line %d | strong but out of reach on foot %d | walking picks another part %d (silence %d) | strongest reading for a part out of reach %.2f | reachable parts dug out: far-side reading %d, strong %d, strongest %.2f | worst %s | search %d blocks at most, %.0f us a reading" % [
		int(o.level), float(o.range_m), int(o.points), int(o.reading), int(o.strong), int(o.detour_2x), int(o.false_hot), int(o.other_target),
		int(o.silenced), float(o.false_max), int(o.only_far_side), int(o.only_far_side_strong), float(o.far_max), str(o.worst), int(o.max_expanded), float(o.usec) / maxf(1.0, float(o.reading))]
