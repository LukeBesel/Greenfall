extends RefCounted
## O084: does a piece Lumi cannot lift stall the Magnet Arm, the hand scoop or
## Auto Collect, so that legal (liftable) pickups are lost?
##
## Method: a real SphereField (production materialize(), production sizes,
## heaps and embeds) and the production selectors only:
##   Pace.find_scoop_target (held scoop), Pace.MagnetArm.nearest_loose
##   (Auto Collect) and Pace.MagnetArm.step (Magnet Arm / Field Magnet).
## Each scenario runs twice from the same snapshot: "mixed" (as laid) and
## "clean" (every piece heavier than the lift class removed first). Any
## difference in the liftable pieces taken, in the order taken or in the
## final positions of liftable pieces is attributable to the heavy pieces.
## Headless, no scene tree; used by tests/test_opus_084.gd.

var grid: SphereGrid
var terrain: SphereTerrain
var field: SphereField
var view: SphereJunkView
var seed_value := 0
var _snap := {}


func setup(p_seed: int, level: int = 4) -> void:
	seed_value = p_seed
	grid = SphereGrid.new()
	grid.generate(level)
	grid.radius_m = SphereGrid.radius_for(level, 10.0)
	terrain = SphereTerrain.new(grid, p_seed)
	field = SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()), p_seed)
	view = SphereJunkView.new()
	view.sfield = field


func free_view() -> void:
	if view != null:
		view.free()
		view = null


## Land cells (deterministic by seed) that hold at least `min_heavy` pieces of
## SIZE_LARGE and `min_light` liftable-at-Lift-0 pieces once materialized.
func mixed_cells(want: int, min_heavy: int = 1, min_light: int = 3, tries: int = 400) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, 84])
	var out: Array[int] = []
	var n := grid.cell_count()
	for t: int in tries:
		if out.size() >= want:
			break
		var c := rng.randi_range(0, n - 1)
		if out.has(c) or field.hex_water[c] != 0 or field.locked.has(c):
			continue
		field.materialize(c)
		var heavy := 0
		var light := 0
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 0:
				continue
			if field.piece_size[pid] >= Pace.SIZE_LARGE:
				heavy += 1
			elif field.piece_size[pid] == Pace.SIZE_SMALL:
				light += 1
		if heavy >= min_heavy and light >= min_light:
			out.append(c)
	return out


func snapshot() -> void:
	_snap = {
		"alive": field.piece_alive.duplicate(), "pos": field.piece_pos.duplicate(),
		"xf": field.piece_xf.duplicate(), "vol": field.piece_vol.duplicate(),
		"left": field.hex_left.duplicate(), "hex": field.piece_hex.duplicate(),
	}


func restore() -> void:
	field.piece_alive = _snap["alive"].duplicate()
	field.piece_pos = _snap["pos"].duplicate()
	field.piece_xf = _snap["xf"].duplicate()
	field.piece_vol = _snap["vol"].duplicate()
	field.hex_left = _snap["left"].duplicate()
	field.piece_hex = _snap["hex"].duplicate()


## Remove every piece heavier than `lift` (the counterfactual "clean" field).
func drop_heavy(lift: int) -> int:
	var n := 0
	for pid: int in field.piece_alive.size():
		if field.piece_alive[pid] == 1 and not Pace.can_lift(field, pid, lift):
			field.piece_alive[pid] = 0
			n += 1
	return n


func heavy_within(origin: Vector3, r: float, lift: int) -> int:
	var n := 0
	for pid: int in field.pieces_within(origin, r):
		if not Pace.can_lift(field, pid, lift):
			n += 1
	return n


func light_within(origin: Vector3, r: float, lift: int) -> int:
	var n := 0
	for pid: int in field.pieces_within(origin, r):
		if Pace.can_lift(field, pid, lift):
			n += 1
	return n


## A point on the ground of `cell`, offset (metres along its frame), lifted like Lumi's scoop mouth.
func origin_in(cell: int, off: Vector2) -> Vector3:
	var c: Vector3 = grid.centers[cell]
	var f: Basis = SphereGrid.frame(c)
	var d: Vector3 = (c + (f.x * off.x + f.z * off.y) / grid.radius_m).normalized()
	return terrain.ground(d) + d * 0.2


func heading(origin: Vector3, deg: float) -> Vector3:
	var u := origin.normalized()
	return SphereGrid.frame(u).z.rotated(u, deg_to_rad(deg))


## Held scoop standing still: take targets until the production selector finds none.
## Whole takes only (piece_alive = 0), the order the selector chose.
func drain_manual(origin: Vector3, fwd: Vector3, reach: float, width: float, lift: int, cap: int = 200) -> PackedInt32Array:
	var took := PackedInt32Array()
	for i: int in cap:
		var pid := Pace.find_scoop_target(field, origin, fwd, reach, width, lift)
		if pid < 0:
			break
		took.append(pid)
		field.piece_alive[pid] = 0
	return took


## Auto Collect standing still: the same with MagnetArm.nearest_loose.
func drain_passive(origin: Vector3, reach: float, lift: int, preferred: int = -1, cap: int = 200) -> PackedInt32Array:
	var took := PackedInt32Array()
	for i: int in cap:
		var pid := Pace.MagnetArm.nearest_loose(field, origin, reach, lift, preferred)
		if pid < 0:
			break
		took.append(pid)
		field.piece_alive[pid] = 0
	return took


## Magnet Arm plus a pickup every scoop period, as Patch._handle_scoop does
## (limit = 2 + round(mag / 0.6), radius = reach + mag, pickup radius = reach).
## passive: Auto Collect picks with nearest_loose; else the held scoop facing `fwd`.
## Returns {took, heavy_slots, slot_ticks, stuck_slot_ticks}.
func magnet_run(origin: Vector3, fwd: Vector3, reach: float, width: float, mag: float, lift: int,
		seconds: float, hz: int, scoop_rate: float, passive: bool) -> Dictionary:
	var arm := Pace.MagnetArm.new()
	var limit := 2 + int(round(mag / 0.6))
	var dt := 1.0 / float(hz)
	var period := 1.0 / maxf(scoop_rate, 0.5)
	var timer := 0.0
	var took := PackedInt32Array()
	var heavy_slots := 0
	var slot_ticks := 0
	var stuck := 0
	for tick: int in int(seconds * hz):
		var before := field.piece_pos.duplicate()
		arm.step(field, view, origin, reach + mag, dt, limit, lift)
		for pid: int in arm._ids:
			slot_ticks += 1
			if field.piece_alive[pid] == 1 and not Pace.can_lift(field, pid, lift):
				heavy_slots += 1
			if field.piece_alive[pid] == 1 and field.piece_pos[pid] == before[pid] \
					and field.piece_pos[pid].distance_to(origin) > reach:
				stuck += 1
		timer -= dt
		if timer > 0.0:
			continue
		var pid := Pace.MagnetArm.nearest_loose(field, origin, reach, lift) if passive \
			else Pace.find_scoop_target(field, origin, fwd, reach, width, lift)
		if pid >= 0:
			took.append(pid)
			field.piece_alive[pid] = 0
			timer = period
	return {"took": took, "heavy_slots": heavy_slots, "slot_ticks": slot_ticks, "stuck_slot_ticks": stuck}


## Positions of the liftable pieces still alive (for an exact mixed/clean comparison).
func liftable_positions(lift: int) -> Dictionary:
	var out := {}
	for pid: int in field.piece_alive.size():
		if field.piece_alive[pid] == 1 and Pace.can_lift(field, pid, lift):
			out[pid] = field.piece_pos[pid]
	return out


## Full bounded search. Returns counters plus the first counterexample (if any).
func search(cells: Array[int], lifts: Array, mags: Array, reach: float, width: float,
		offsets: int = 4, headings: int = 8, seconds: float = 3.0, hz: int = 60, scoop_rate: float = 3.0) -> Dictionary:
	var r := {"scenarios": 0, "with_heavy_in_reach": 0, "with_heavy_in_magnet": 0,
		"manual_taken": 0, "passive_taken": 0, "magnet_taken": 0,
		"blocked_manual": 0, "blocked_passive": 0, "blocked_magnet": 0, "heavy_slots": 0,
		"heavy_selected": 0, "position_diffs": 0, "stuck_slot_ticks": 0, "slot_ticks": 0,
		"embedded_liftable_in_reach": 0, "first": {}}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, 840])
	for cell: int in cells:
		for o: int in offsets:
			var off := Vector2.ZERO if o == 0 else Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0))
			var origin := origin_in(cell, off)
			snapshot()
			for lift: int in lifts:
				for hd: int in headings:
					var fwd := heading(origin, 360.0 * hd / headings)
					r["scenarios"] += 1
					restore()
					if heavy_within(origin, reach, lift) > 0:
						r["with_heavy_in_reach"] += 1
					for pid: int in field.pieces_within(origin, reach):
						if Pace.can_lift(field, pid, lift) and field.piece_embed[pid] > 0.0:
							r["embedded_liftable_in_reach"] += 1
					# Held scoop.
					var a := drain_manual(origin, fwd, reach, width, lift)
					restore()
					drop_heavy(lift)
					var b := drain_manual(origin, fwd, reach, width, lift)
					r["manual_taken"] += a.size()
					_compare(r, "blocked_manual", a, b, lift, {"mode": "manual", "cell": cell, "off": off, "lift": lift, "heading": hd})
					# Auto Collect (heading-free, once per origin and lift).
					if hd == 0:
						restore()
						var pa := drain_passive(origin, reach, lift)
						restore()
						drop_heavy(lift)
						var pb := drain_passive(origin, reach, lift)
						r["passive_taken"] += pa.size()
						_compare(r, "blocked_passive", pa, pb, lift, {"mode": "passive", "cell": cell, "off": off, "lift": lift})
					# Magnet + pickup (two headings per origin keep the run short).
					if hd % maxi(1, headings / 2) != 0:
						continue
					for mag: float in mags:
						for passive: bool in [false, true]:
							restore()
							if heavy_within(origin, reach + mag, lift) > 0:
								r["with_heavy_in_magnet"] += 1
							var ma := magnet_run(origin, fwd, reach, width, mag, lift, seconds, hz, scoop_rate, passive)
							var pos_a := liftable_positions(lift)
							restore()
							drop_heavy(lift)
							var mb := magnet_run(origin, fwd, reach, width, mag, lift, seconds, hz, scoop_rate, passive)
							var pos_b := liftable_positions(lift)
							r["magnet_taken"] += (ma["took"] as PackedInt32Array).size()
							r["heavy_slots"] += int(ma["heavy_slots"])
							r["stuck_slot_ticks"] += int(ma["stuck_slot_ticks"])
							r["slot_ticks"] += int(ma["slot_ticks"])
							var ctx := {"mode": "magnet", "passive": passive, "cell": cell, "off": off, "lift": lift, "heading": hd, "mag": mag}
							_compare(r, "blocked_magnet", ma["took"], mb["took"], lift, ctx)
							if pos_a != pos_b:
								r["position_diffs"] += 1
								if (r["first"] as Dictionary).is_empty():
									r["first"] = ctx.merged({"why": "liftable positions differ"})
			restore()
	return r


func _compare(r: Dictionary, key: String, mixed: PackedInt32Array, clean: PackedInt32Array, lift: int, ctx: Dictionary) -> void:
	for pid: int in mixed:
		if field.piece_size[pid] > lift:
			r["heavy_selected"] += 1
	if mixed != clean:
		r[key] += maxi(1, clean.size() - mixed.size())
		if (r["first"] as Dictionary).is_empty():
			r["first"] = ctx.merged({"mixed": mixed, "clean": clean})
