extends RefCounted
## F118: drives the game's own PartDetector node and the sticky prototype over the same
## positions on the real Verdance ground, frame by frame, and counts target flips.

const Compare := preload("res://tools/fable/f116/compare.gd")
const Sticky := preload("res://systems/fable/f118/sticky_target.gd")

const FPS := 60.0
const SPEED := 4.6  # data/patch.json move_speed

var c: Compare
var det: PartDetector
var lumi: Node3D


## `host` must be in the tree. The detector listens when tutorial_step is past the checklist
## (tests set the flag) or with --detector-on.
func build(host: Node) -> void:
	c = Compare.new()
	c.build()
	lumi = Node3D.new()
	host.add_child(lumi)
	det = PartDetector.new()
	lumi.add_child(det)
	det.set_process(false)
	det.patch = lumi
	det.field = c.field


func free_all() -> void:
	lumi.queue_free()
	c.free_all()


func _ground(dir: Vector3) -> Vector3:
	return c.g.globe.terrain.ground(dir.normalized())


## The game's detector at `pos` for one frame: {target, strength, strong}.
func game_frame(pos: Vector3, level: int) -> Dictionary:
	lumi.global_position = pos
	GameState.upgrades["detector_range"] = level
	det._process(1.0 / FPS)
	return {"target": det.target, "strength": det.strength, "strong": det.target >= 0 and det.strength >= 0.5}


## Runs both detectors over `path`. Counts per detector: switches (target changed between two
## frames with a target), strong flips, biggest one-frame jump of the reading, shortest hold (s).
func replay(path: Array[Vector3], level: int, event_part: int = -1) -> Dictionary:
	var r := c.range_at(level)
	var st := Sticky.new(c.field)
	var out := {"frames": path.size(), "game": _tally(), "sticky": _tally(), "stale_frames": 0, "stale_max_m": 0.0, "lost_dig_frames": 0,
		"other_strong_frames": 0, "left_the_beam": 0, "off_beam_in_range": 0}
	var locked := false
	var saved: Variant = GameState.upgrades.get("detector_range")
	for pos: Vector3 in path:
		var a := game_frame(pos, level)
		var b := st.update(pos, r, event_part)
		_count(out.game, a)
		_count(out.sticky, b)
		if int(a.target) >= 0 and int(b.target) >= 0 and int(a.target) != int(b.target):
			out.stale_frames += 1
			out.stale_max_m = maxf(float(out.stale_max_m), float(b.d) - c.field.part_distance(int(a.target), pos))
			if c.field.part_distance(int(a.target), pos) <= 1.4 and float(b.d) > 1.4:
				out.lost_dig_frames += 1
		if event_part >= 0:
			if int(b.target) == event_part:
				locked = true
			elif locked:
				out.left_the_beam += 1
			if int(a.target) != event_part and c.field.part_distance(event_part, pos) < r:
				out.off_beam_in_range += 1
		if event_part >= 0 and bool(a.strong) and int(a.target) != event_part:
			out.other_strong_frames += 1
	if saved == null:
		GameState.upgrades.erase("detector_range")
	else:
		GameState.upgrades["detector_range"] = saved
	return out


func _tally() -> Dictionary:
	return {"switches": 0, "strong_flips": 0, "jump": 0.0, "shortest_hold_s": INF, "_last": -2, "_strong": false, "_s": -1.0, "_held": 0}


func _count(t: Dictionary, f: Dictionary) -> void:
	var tg := int(f.target)
	if int(t._last) != -2:
		if tg != int(t._last) and tg >= 0 and int(t._last) >= 0:
			t.switches += 1
			t.shortest_hold_s = minf(float(t.shortest_hold_s), float(t._held) / FPS)
			t.jump = maxf(float(t.jump), absf(float(f.strength) - float(t._s)))
		if bool(f.strong) != bool(t._strong):
			t.strong_flips += 1
	t._held = int(t._held) + 1 if tg == int(t._last) else 1
	t._last = tg
	t._strong = bool(f.strong)
	t._s = float(f.strength)


## Rapid scanning in place: `seconds` of stepping `amp_m` either side of `mid` along `axis`.
func jitter(mid: Vector3, axis: Vector3, amp_m: float, seconds: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var k := amp_m / c.g.globe.grid.radius_m
	for i: int in int(seconds * FPS):
		out.append(_ground(mid.normalized() + axis * (k if i % 2 == 0 else -k)))
	return out


## A run at Lumi's speed round a circle of `radius_m` about `centre`.
func circle(centre: Vector3, radius_m: float, laps: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var f := SphereGrid.frame(centre.normalized())
	var n := int(laps * TAU * radius_m / SPEED * FPS)
	var k := radius_m / c.g.globe.grid.radius_m
	for i: int in n:
		var a := float(i) * SPEED / FPS / radius_m
		out.append(_ground(centre.normalized() + (f.x * cos(a) + f.z * sin(a)) * k))
	return out


## A straight run at Lumi's speed from a to b.
func line_run(a: Vector3, b: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var n := maxi(1, int(a.distance_to(b) / SPEED * FPS))
	for i: int in n + 1:
		out.append(_ground(a.lerp(b, float(i) / n)))
	return out


## Pairs of unfound parts whose midpoint hears exactly those two as its nearest: [[a, b, mid]].
func pairs(level: int, stride: int) -> Array:
	var r := c.range_at(level)
	var f := c.field
	var out: Array = []
	for a: int in range(0, f.part_pos.size(), stride):
		if f.part_found[a] == 1:
			continue
		var b := -1
		var bd := 2.0 * r
		for cell: int in c.g.globe.grid.cells_around(c.g.globe.grid.cell_at(f.part_pos[a]), int(ceil(2.0 * r / 17.3)) + 1):
			for i: int in f.parts_in(cell):
				if i != a and f.part_found[i] == 0 and f.part_distance(i, f.part_pos[a]) < bd:
					bd = f.part_distance(i, f.part_pos[a])
					b = i
		if b < 0 or (b < a and b % stride == 0):
			continue
		var mid := _ground(f.part_pos[a] + f.part_pos[b])
		var axis := (f.part_pos[b] - f.part_pos[a]).normalized()
		var k := 0.2 / c.g.globe.grid.radius_m
		var one := f.nearest_part(_ground(mid.normalized() - axis * k), r)
		var two := f.nearest_part(_ground(mid.normalized() + axis * k), r)
		if one == a and two == b:
			out.append([a, b, mid, axis])
	return out


## Every pair jittered for two seconds, 5 cm either side of the midline.
func jitter_sweep(level: int, stride: int) -> Dictionary:
	var out := {"level": level, "pairs": 0, "mixed_rarity": 0, "game_flip_every_frame": 0, "game_strong_flicker": 0, "game_jump_max": 0.0,
		"sticky_switches": 0, "sticky_strong_flips": 0, "example": {}}
	for p: Array in pairs(level, stride):
		var a: int = p[0]
		var b: int = p[1]
		var res := replay(jitter(p[2], p[3], 0.05, 2.0), level)
		out.pairs += 1
		if c.field.part_rarity[a] != c.field.part_rarity[b]:
			out.mixed_rarity += 1
		if int(res.game.switches) >= int(res.frames) - 2:
			out.game_flip_every_frame += 1
		if int(res.game.strong_flips) >= 10:
			out.game_strong_flicker += 1
		if float(res.game.jump) > float(out.game_jump_max):
			out.game_jump_max = float(res.game.jump)
			out.example = {"parts": [a, b], "rarities": [c.field.part_rarity[a], c.field.part_rarity[b]],
				"apart_m": snappedf(c.field.part_distance(a, c.field.part_pos[b]), 0.1), "jump": snappedf(float(res.game.jump), 0.01),
				"strong_flips_in_2s": int(res.game.strong_flips)}
		out.sticky_switches += int(res.sticky.switches)
		out.sticky_strong_flips += int(res.sticky.strong_flips)
	return out


## Lumi runs two laps of a 6 m circle from every `stride`-th shore block.
func circle_sweep(level: int, stride: int) -> Dictionary:
	var out := {"level": level, "runs": 0, "seconds": 0.0, "game_switches": 0, "sticky_switches": 0, "game_strong_flips": 0,
		"sticky_strong_flips": 0, "game_short_holds": 0, "sticky_short_holds": 0, "game_shortest_s": INF, "sticky_shortest_s": INF,
		"stale_frames": 0, "frames": 0, "stale_max_m": 0.0, "lost_dig_frames": 0}
	for k: int in range(0, c.shore.size(), stride):
		var res := replay(circle(c.g.globe.grid.centers[c.shore[k]], 6.0, 2.0), level)
		out.runs += 1
		out.frames += int(res.frames)
		out.seconds += float(res.frames) / FPS
		for who: String in ["game", "sticky"]:
			out[who + "_switches"] += int(res[who].switches)
			out[who + "_strong_flips"] += int(res[who].strong_flips)
			out[who + "_shortest_s"] = minf(float(out[who + "_shortest_s"]), float(res[who].shortest_hold_s))
			if float(res[who].shortest_hold_s) < 0.25:
				out[who + "_short_holds"] += 1
		out.stale_frames += int(res.stale_frames)
		out.stale_max_m = maxf(float(out.stale_max_m), float(res.stale_max_m))
		out.lost_dig_frames += int(res.lost_dig_frames)
	return out


## The part the game's rare signal picks from `pos` (systems/events.gd _start_signal: flat x/z
## distance nearest to 25 m and at least 8 m), with its real ground distance.
func event_pick(pos: Vector3) -> Dictionary:
	var f := c.field
	var best := -1
	var best_d := INF
	for i: int in f.part_pos.size():
		if f.part_found[i] == 1:
			continue
		var dd := Vector2(f.part_pos[i].x - pos.x, f.part_pos[i].z - pos.z).length()
		var score := absf(dd - 25.0)
		if dd >= 8.0 and score < best_d:
			best_d = score
			best = i
	return {"part": best, "flat_m": 25.0 + best_d if best >= 0 else -1.0, "ground_m": f.part_distance(best, pos) if best >= 0 else -1.0}


## A straight run from every `stride`-th shore block to the part the rare signal picked.
func event_sweep(level: int, stride: int) -> Dictionary:
	var out := {"level": level, "runs": 0, "game_other_targets": 0, "game_runs_called_elsewhere": 0, "sticky_switches": 0, "sticky_left_the_beam": 0, "game_frames_off_the_beam_in_range": 0,
		"pick_ground_max_m": 0.0, "pick_over_60m": 0, "up_y": 0.0}
	for k: int in range(0, c.shore.size(), stride):
		var start := _ground(c.g.globe.grid.centers[c.shore[k]])
		var pick := event_pick(start)
		if int(pick.part) < 0:
			continue
		out.up_y = absf(start.normalized().y)
		out.pick_ground_max_m = maxf(float(out.pick_ground_max_m), float(pick.ground_m))
		if float(pick.ground_m) > 60.0:
			out.pick_over_60m += 1
			continue
		var res := replay(line_run(start, c.field.part_pos[int(pick.part)]), level, int(pick.part))
		out.runs += 1
		out.game_other_targets += int(res.game.switches)
		if int(res.other_strong_frames) > 0:
			out.game_runs_called_elsewhere += 1
		out.sticky_switches += int(res.sticky.switches)
		out.sticky_left_the_beam += int(res.left_the_beam)
		out.game_frames_off_the_beam_in_range += int(res.off_beam_in_range)
	return out
