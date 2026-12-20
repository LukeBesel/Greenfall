extends RefCounted
## O201/O202 (from O046's final_race.gd, opus/O046-6762a034 7add25b): the same race and
## ledger, stepped with a frame-time schedule instead of a fixed 1/30 s:
##   "dt": fixed step; "jitter": [lo, hi] seeded uniform frame times; "spike": [at_s, len_s]
##   one long frame. Every frame calls crew.tick(dt) and SphereBot.step(dt) as the live tree does.
##
## O046: two cleaners and Lumi race for the final piece of a block.
## Real SphereCrew + SphereField + SphereBot (near) or crew records (far) on a
## level-5 test globe (the same rig as tests/test_g11_robots.gd). Lumi's take is
## the production sequence of Patch._take_piece + SliceOrbit.collect_piece /
## piece_bitten, with SliceOrbit.on_hex_clean replaced by a ledger. Robot
## completions reach the same ledger through crew.cell_cleaned, as wired in
## OrbitCrews (planet/orbit/orbit_crews.gd).
##
## Independent ledger per run:
##   units_start = junk units left on the block when the race starts
##   robot units = sum of log.junk deltas of every robot
##   lumi units  = volume Lumi bit * units_per / hex_total
##   crumbs      = volume swept away by the 95 % rule (paid to nobody, by design)
##   L1 robot + lumi + crumbs == units_start (no duplicated, no lost junk)
##   L2 exactly one on_hex_clean for the block, from whoever took the last bite
##   L3 the robot hub log credits the block only when a robot finished it
##   L4 no claim left on the block; no robot still holding it as its job
##   L5 field.cleaned_count == clean land blocks; cells and field agree

const DT := 1.0 / 30.0
const PULSE_S := 0.3  # one scoop pulse at Lumi's base scoop rate

var g: SphereGrid
var t5: SphereTerrain
var host: Node

# Results
var clean_calls: Array = []  # [cell, by_lumi, from]
var lumi_units := 0.0
var lumi_vol := 0.0
var lumi_last := false
var crumbs := 0.0
var units_start := 0.0
var robot_units := 0.0
var robot_cells := 0.0
var hub_cells := 0.0
var faults: Array[String] = []
var second_order_taken := false
var finish_t := -1.0
var lumi_took_t := -1.0
var _last_line := ""
var frames := 0


class FakeWorld extends Node3D:
	var _cubes_root: Node3D
	var depot: Node3D = null

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)


func _init(p_g: SphereGrid, p_t: SphereTerrain, p_host: Node) -> void:
	g = p_g
	t5 = p_t
	host = p_host


static func new_globe() -> Array:
	var g5 := SphereGrid.new()
	g5.generate(5)
	g5.radius_m = SphereGrid.radius_for(5, 10.0)
	return [g5, SphereTerrain.new(g5, 7)]


## params: seed, near (bool), left_pieces (int, pieces to leave before the
## flip point), lumi_at (s, -1 = never), lumi_first (bool: Lumi acts before
## crew.tick in that frame), lumi_bites (int, scoop pulses), second (bool:
## also order robot B onto the same block), horizon (s)
func run(p: Dictionary) -> Dictionary:
	var hub := 100
	var cells := SphereCells.new(g.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	var c: int = g.cells_around(hub, 1)[2]
	cells.state[c] = 0
	cells.junk[c] = 1.0
	cells.refresh_all()
	var surface := SphereSurface.new(g.radius_m)
	surface.height_fn = t5.height
	surface.cell_fn = func(q: Vector3, _h: int) -> int: return g.cell_at(q)
	surface.center_fn = func(k: int) -> Vector3: return g.centers[k]
	var w := FakeWorld.new()
	host.add_child(w)
	w._cubes_root = Node3D.new()
	w.add_child(w._cubes_root)
	var crew := SphereCrew.new()
	w.add_child(crew)
	crew.setup(g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = hub
	crew.depot_cell = hub
	crew.world = w
	crew.add_cube_fn = Callable(w, "add_cube")
	crew.set_process(false)
	crew.bale_view.set_process(false)
	var field := SphereField.new(g, t5, cells, int(p.get("seed", 7)))
	crew.field = field
	field.materialize(c)
	var lumi := Node3D.new()
	w.add_child(lumi)
	var near: bool = bool(p.get("near", true))
	# Far records: Lumi stands on the far side of the globe.
	lumi.global_position = surface.ground(g.centers[c]) if near else surface.ground(-g.centers[c])
	crew.focus = lumi
	crew.cell_cleaned.connect(func(k: int) -> void: clean_calls.append([k, false, "robot"]))
	# Bring the block to just short of its flip: the race is for the final piece(s).
	var order_ids: Array = Array(field.pieces_in(c))
	seed(int(p.get("seed", 7)))  # Array.shuffle uses the global RNG
	order_ids.shuffle()
	var pre: float = float(p.get("pre", 0.85))
	for pid: int in order_ids:
		if field.removed_fraction(c) >= pre:
			break
		var vol: float = field.piece_vol[pid]
		var after: float = 1.0 - (field.hex_left[c] - vol) / maxf(field.hex_total[c], 0.001)
		if after >= field.clean_threshold:
			continue  # this one would flip the block: leave it for the race
		field.remove_piece(pid)
	SphereWork.write_cell(cells, field, c, 1.0 - field.removed_fraction(c))
	var alive0 := 0
	for q: int in field.pieces_in(c):
		alive0 += field.piece_alive[q]
	if bool(p.get("verbose", false)):
		print("[o046] start alive=%d removed=%.3f thr=%.3f total=%.3f" % [alive0, field.removed_fraction(c), field.clean_threshold, field.hex_total[c]])
	units_start = (1.0 - field.removed_fraction(c)) * crew.units_per(c)
	var start_cleaned: int = field.cleaned_count
	# Two cleaners from the hub, both told to take this block.
	var a: Dictionary = crew.spawn("scoopie", int(p.get("tier", 0)), hub)
	var b: Dictionary = crew.spawn("scoopie", int(p.get("tier", 0)), g.cells_around(hub, 1)[4])
	crew.order(a, c)
	if bool(p.get("second", true)):
		crew.order(b, c)
		second_order_taken = int(b["job"]) == c
	var log0 := {}
	for u: Dictionary in crew.robots():
		log0[u["name"]] = float(u["log"]["junk"])
	var cells0: float = 0.0
	for u: Dictionary in crew.robots():
		cells0 += float(u["log"]["cells"])
	var hl0: float = float(crew._hub_log(hub).get("cells", 0.0))
	var lumi_at: float = float(p.get("lumi_at", -1.0))
	var lumi_first: bool = bool(p.get("lumi_first", true))
	var bites_left: int = int(p.get("lumi_bites", 99))
	var t := 0.0
	var next_pulse := 0.0
	var horizon: float = float(p.get("horizon", 240.0))
	var vol_before_sweep := 0.0
	field.hex_swept.connect(func(_k: int, pids: PackedInt32Array) -> void:
		for q: int in pids:
			crumbs += field.piece_vol[q] * crew.units_per(c) / maxf(field.hex_total[c], 0.001))
	var flip_every: float = float(p.get("flip_every", 0.0))
	var next_flip: float = flip_every if flip_every > 0.0 else INF
	var reload_at: float = float(p.get("reload_at", -1.0))
	var near_now := near
	var frng := RandomNumberGenerator.new()
	frng.seed = int(p.get("frame_seed", 1))
	var base_dt: float = float(p.get("dt", DT))
	var jit: Array = p.get("jitter", [])
	var spike: Array = p.get("spike", [])
	var spiked := false
	while t < horizon:
		var dt: float = base_dt
		if jit.size() == 2:
			dt = frng.randf_range(float(jit[0]), float(jit[1]))
		if spike.size() == 2 and not spiked and t >= float(spike[0]):
			spiked = true
			dt = float(spike[1])
		frames += 1
		if t >= next_flip:
			next_flip += flip_every
			near_now = not near_now
			lumi.global_position = surface.ground(g.centers[c]) if near_now else surface.ground(-g.centers[c])
		if reload_at >= 0.0 and t >= reload_at:
			reload_at = -1.0
			var logs := {}
			for u: Dictionary in crew.robots():
				logs[u["name"]] = [float(u["log"]["junk"]), float(u["log"]["cells"])]
			var saved: Dictionary = crew.to_dict()
			crew.from_dict(saved)
			# The saved log is the robot's; the ledger keeps counting from its own start.
			for u: Dictionary in crew.robots():
				if not logs.has(u["name"]):
					faults.append("R robot %s appeared on reload" % u["name"])
			if crew.robots().size() != logs.size():
				faults.append("R %d robots after reload, %d before" % [crew.robots().size(), logs.size()])
			# Re-issue the player's order, as a player would after Continue (orders are not saved).
			if not crew.robots().is_empty():
				a = crew.robots()[0]
				if field.hex_clean[c] == 0:
					crew.order(a, c)
		var lumi_now: bool = lumi_at >= 0.0 and t >= lumi_at and bites_left > 0 and field.hex_clean[c] == 0 and t >= next_pulse
		if lumi_now and lumi_first:
			bites_left -= _lumi_pulse(crew, field, cells, c, a)
			lumi_took_t = t
			next_pulse = t + PULSE_S
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).set_process(false)
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)
		if lumi_now and not lumi_first and field.hex_clean[c] == 0:
			bites_left -= _lumi_pulse(crew, field, cells, c, a)
			lumi_took_t = t
			next_pulse = t + PULSE_S
		if bool(p.get("trace", false)):
			var line := "%.3f" % t
			for u: Dictionary in crew.robots():
				line += " | %s %s job=%d %s log=%.4f acc=%.3f pid=%d" % [u["name"], "N" if u["bot"] != null else "F", int(u["job"]), u["mode"], float(u["log"]["junk"]) - float(log0.get(u["name"], 0.0)), float(u.get("acc", 0.0)), int(u.get("pid", -1))]
			line += " | real=%.4f left=%s crumbs=%.4f lumi=%.4f" % [(1.0 - field.removed_fraction(c)) * crew.units_per(c) if field.hex_clean[c] == 0 else 0.0, str(crew._left.get(c, [])), crumbs, lumi_units]
			if line.substr(line.find(" ")) != _last_line:
				print("[trace] ", line)
				_last_line = line.substr(line.find(" "))
		t += dt
		if finish_t < 0.0 and field.hex_clean[c] == 1:
			finish_t = t
		if finish_t >= 0.0 and t > finish_t + 3.0:
			break
	# Ledger
	for u: Dictionary in crew.robots():
		robot_units += float(u["log"]["junk"]) - float(log0.get(u["name"], 0.0))
		robot_cells += float(u["log"]["cells"])
	robot_cells -= cells0
	hub_cells = float(crew._hub_log(hub).get("cells", 0.0)) - hl0
	var calls_here: Array = clean_calls.filter(func(e: Array) -> bool: return int(e[0]) == c)
	var by_lumi: bool = not calls_here.is_empty() and bool(calls_here[0][1])
	if field.hex_clean[c] == 0:
		faults.append("block never finished in %.0f s" % horizon)
	else:
		if absf(robot_units + lumi_units + crumbs - units_start) > 0.01:
			faults.append("L1 robot %.4f + lumi %.4f + crumbs %.4f != start %.4f" % [robot_units, lumi_units, crumbs, units_start])
		if calls_here.size() != 1:
			faults.append("L2 on_hex_clean x%d %s" % [calls_here.size(), str(calls_here)])
		var want: float = 0.0 if by_lumi else 1.0
		if robot_cells != want or hub_cells != want:
			faults.append("L3 robot log cells %.0f, hub log %.0f, block finished by %s" % [robot_cells, hub_cells, "Lumi" if by_lumi else "a robot"])
		if crew.is_claimed(c):
			faults.append("L4 block still claimed")
		for u: Dictionary in crew.robots():
			if int(u["job"]) == c:
				faults.append("L4 %s still on the finished block" % u["name"])
		var clean_land := 0
		for k: int in g.cell_count():
			if field.hex_clean[k] == 1 and field.hex_hub[k] == 0 and field.hex_water[k] == 0 and field.materialized[k] == 1:
				clean_land += 1
		if field.cleaned_count - start_cleaned != 1:
			faults.append("L5 cleaned_count moved by %d" % (field.cleaned_count - start_cleaned))
		if cells.is_dirty(c):
			faults.append("L5 cells still dirty")
	var out := {"faults": faults.duplicate(), "by_lumi": by_lumi, "robot_units": robot_units, "lumi_units": lumi_units,
		"crumbs": crumbs, "units_start": units_start, "finish_t": finish_t, "second": second_order_taken,
		"robot_cells": robot_cells, "hub_cells": hub_cells, "lumi_t": lumi_took_t, "calls": calls_here.size(), "frames": frames}
	w.queue_free()
	return out


## One scoop pulse of Lumi on the piece robot `a` is after (else any piece of the block):
## Patch._take_piece, then SliceOrbit.collect_piece(by_lumi) or piece_bitten.
func _lumi_pulse(crew: SphereCrew, field: SphereField, cells: SphereCells, c: int, a: Dictionary) -> int:
	var pid: int = int(a.get("pid", -1))
	if pid < 0 or field.piece_alive[pid] == 0 or field.piece_hex[pid] != c:
		pid = -1
		for q: int in field.pieces_in(c):
			if field.piece_alive[q] == 1:
				pid = q
				break
	if pid < 0:
		return 0
	var vol: float = field.bite(pid, SphereField.FLAT_BITE_VOL)
	var whole: bool = field.is_whole_take(pid, vol)
	lumi_vol += vol
	lumi_units += vol * crew.units_per(c) / maxf(field.hex_total[c], 0.001)
	var became: bool
	if whole:
		became = field.remove_piece(pid)
	else:
		became = field.check_clean(c)
	# globe.write_cell
	var left: float = 1.0 - field.removed_fraction(c)
	cells.set_junk(c, left if field.hex_clean[c] == 0 else 0.0)
	if became:
		if field.hex_water[c] == 0:
			cells.set_state(c, 1)
		clean_calls.append([c, true, "lumi"])
	return 1
