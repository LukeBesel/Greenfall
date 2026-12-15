extends RefCounted
## F117: a child who only ever walks where the detector reads stronger.
##
## The walker stands on the real ground, reads the game's own detector value
## (ReachClue.direct: nearest unfound part, 1 - d / (range x signal)), tries the eight compass
## steps of STEP_M and takes the strongest one if it beats where they stand. No map, no memory.
## It stops when it can dig (the game's dig range), when the detector is silent, or when no step
## is stronger: a local maximum.
##
## The escape cue is one rule, with no state, worked out from where Lumi stands (`shown`):
##   1. the detector's part has a dry straight line from Lumi: the game's reading, keep climbing
##      (if no compass step on land reads stronger, point straight along that line);
##   2. else some part in the detector's range can be walked to (within walk_limit): read THAT
##      part by its walk, never under FLOOR, and show the first leg of the walk;
##   3. else: the lamp is dark ("off"), nothing in range can be reached on foot.
## Rule 2 has to change the reading and not only add an arrow: a strong rare part over water
## out-reads a common part on Lumi's side, so an arrow alone leads the child back and the
## reading pulls them to the water again (tests/test_fable_117.gd builds that case).

const ReachClue := preload("res://systems/fable/f116/reach_clue.gd")

const STEP_M := 1.0
const DIG_M := 1.4
const EPS := 0.0005
const MAX_STEPS := 400
const FLOOR := 0.02

var clue: ReachClue
var terrain: SphereTerrain
var range_m: float = 17.0


func _init(p_clue: ReachClue, p_terrain: SphereTerrain) -> void:
	clue = p_clue
	terrain = p_terrain


func _step(pos: Vector3, k: int) -> Vector3:
	var up := pos.normalized()
	var f := SphereGrid.frame(up)
	var a := TAU * float(k) / 8.0
	var dir: Vector3 = f.x * cos(a) + f.z * sin(a)
	return terrain.ground((up + dir * (STEP_M / clue.grid.radius_m)).normalized())


func _land(pos: Vector3) -> bool:
	return clue.walkable(clue.grid.cell_at_exact(pos))


## What the detector shows at `pos`: {part, d, strength, leg, nothing}. Without the cue this is
## the game's reading. `leg`: rule 2 applies. `nothing`: no part can be reached on foot.
func shown(pos: Vector3, cue: bool) -> Dictionary:
	var here := clue.direct(pos, range_m)
	here["leg"] = false
	here["nothing"] = false
	if not cue or int(here.part) < 0:
		return here
	if clue.dry_line(pos, clue.field.part_pos[int(here.part)], clue.grid.cell_at_exact(pos)):
		return here
	var mine := on_foot(pos)
	if int(mine.part) < 0:
		here.nothing = true
		here.strength = 0.0
		return here
	mine["leg"] = true
	mine["nothing"] = false
	return mine


## The part in the detector's range with the shortest walk, however weak its walking reading
## (the reading never drops under FLOOR, so the lamp stays lit while the arrow shows).
func on_foot(pos: Vector3) -> Dictionary:
	var dist := clue.walk_field(pos, walk_limit())
	var grid := clue.grid
	var best := {"part": -1, "d": INF, "strength": 0.0}
	for c: int in grid.cells_around(grid.cell_at(pos), int(ceil(range_m / 17.3)) + 1):
		for i: int in clue.field.parts_in(c):
			if clue.field.part_found[i] == 1 or clue.field.part_distance(i, pos) >= range_m:
				continue
			var d := clue.walk_to_part(i, pos, dist)
			if d < float(best.d):
				best = {"part": i, "d": d, "strength": maxf(FLOOR, clue._strength(i, d, range_m))}
	return best


func walk_limit() -> float:
	return range_m * 1.6 + 4.0 * GlobeSpec.HEX_M


## One walk from `pos`. {end: "dig" | "silent" | "stuck" | "off" | "long", steps, probes, part,
## first_part, first_d, reading, pos, cued_steps}. With `cue` the escape rule is followed.
func walk(pos: Vector3, cue: bool = false) -> Dictionary:
	var first := clue.direct(pos, range_m)
	var out := {"end": "long", "steps": 0, "probes": 0, "part": -1, "first_part": int(first.part), "first_d": float(first.d),
		"reading": float(first.strength), "pos": pos, "cued_steps": 0}
	if int(first.part) < 0:
		out.end = "silent"
		return out
	for _i: int in MAX_STEPS:
		var near := clue.direct(pos, range_m)
		var here := shown(pos, cue)
		out.reading = float(here.strength)
		out.pos = pos
		if int(here.part) < 0:
			out.end = "silent"
			return out
		if float(near.d) <= DIG_M:
			out.end = "dig"
			out.part = int(near.part)
			return out
		if bool(here.nothing):
			out.end = "off"  # no part in range can be walked to: the lamp is dark here
			return out
		if bool(here.leg):
			pos = leg_toward(pos, int(here.part))
			out.steps += 1
			out.cued_steps += 1
			continue
		var best := -1
		var best_s := float(here.strength) + EPS
		for k: int in 8:
			var p := _step(pos, k)
			out.probes += 1
			if not _land(p):
				continue
			var s := float(shown(p, cue).strength)
			if s > best_s:
				best_s = s
				best = k
		if best < 0 and cue:
			# A dry line but no compass step that is both on land and stronger (the line skirts
			# water): the cue points straight at the part.
			pos = _toward(pos, clue.field.part_pos[int(here.part)])
			out.steps += 1
			out.cued_steps += 1
			continue
		if best < 0:
			out.end = "stuck"
			return out
		pos = _step(pos, best)
		out.steps += 1
	return out


## The next metre of the walk to `part`: straight when the line is dry, else toward the
## neighbour block that is nearest to the part on foot.
func leg_toward(pos: Vector3, part: int) -> Vector3:
	var cell := clue.grid.cell_at_exact(pos)
	var target: Vector3 = clue.field.part_pos[part]
	if clue.dry_line(pos, target, cell):
		return _toward(pos, target)
	var back := clue.walk_field(target, walk_limit() + 2.0 * GlobeSpec.HEX_M)
	var best := -1
	var best_d := float(back.get(cell, INF))
	for n: int in clue.grid.neighbors(cell):
		if clue.walkable(n) and float(back.get(n, INF)) < best_d:
			best_d = float(back[n])
			best = n
	if best < 0:
		return _toward(pos, target)
	return _toward(pos, terrain.ground(clue.grid.centers[best]))


func _toward(pos: Vector3, goal: Vector3) -> Vector3:
	var up := pos.normalized()
	var v := goal - pos
	v -= up * v.dot(up)
	if v.length() <= STEP_M:
		return goal
	return terrain.ground((up + v.normalized() * (STEP_M / clue.grid.radius_m)).normalized())
