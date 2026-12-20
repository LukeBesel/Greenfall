extends Node
## [X001, from O222] Forced dismount by reload. Lumi rides the production hover-sled (HoverSled.mount()) at
## boost with a carried bale stack, built with the production JunkCube.create, world.add_cube and
## Patch.pick_up as the --orbit-carry dev hook does. The production SaveManager.save_game() runs
## while the deck is moving, then the process quits (a crash or quit-to-desktop). Phase "read"
## continues the same save in a new process and checks the stack, Lumi's spot, the motor tuning,
## the sled and the way out of the water. Isolated XDG dirs + --save-dir.
## write: probe.gd -- --fresh --orbit --no-intro --orbit-sled=1 --save-dir=o222_<case> --x001-phase=write --x001-case=lake|land
## read:  probe.gd -- --orbit --no-intro --save-dir=o222_<case> --x001-phase=read --x001-case=lake|land

const BALES: int = 3
const VALUE0: float = 777001.0

var so: Node
var w: Node
var p: Patch
var sled: HoverSled
var inp: FeelProbe.FeelInput
var phase: String = "write"
var kase: String = "lake"
var grid: SphereGrid
var R: float


func start() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--x001-phase="):
			phase = a.split("=")[1]
		elif a.begins_with("--x001-case="):
			kase = a.split("=")[1]
	_run.call_deferred()


func _find_so(n: Node) -> Node:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: Node = _find_so(c)
		if r:
			return r
	return null


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _run() -> void:
	for k: int in 400000:
		await get_tree().process_frame
		if so == null:
			so = _find_so(get_tree().root)
		if so != null and so.get("w") != null:
			w = so.get("w")
			if not bool(w.get("building")) and w.get("patch") != null and so.get("sites") != null and w.get("hud") != null:
				break
	if so == null or w == null or so.get("sites") == null:
		print("[x001] FAIL world did not come up")
		get_tree().quit(1)
		return
	await _ticks(120)
	p = w.get("patch")
	sled = so.get("sites").sled
	grid = so.get("globe").get("grid")
	R = grid.radius_m
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	p.input = inp
	if phase == "write":
		await _write()
	else:
		await _read()
	get_tree().quit(0)


func _alt() -> float:
	var u: Vector3 = p.global_position.normalized()
	return (p.global_position - so.get("globe").terrain.ground(u)).dot(u)


func _all_cubes(n: Node, r: Array) -> void:
	if n is JunkCube:
		r.append(n)
	for c: Node in n.get_children():
		_all_cubes(c, r)


## Every test bale anywhere in the tree, by value (a duplicate shows as a count of 2).
func _bales_in_tree() -> Dictionary:
	var all: Array = []
	_all_cubes(get_tree().root, all)
	var out: Dictionary = {}
	for c: JunkCube in all:
		if c.is_queued_for_deletion():
			continue
		var v: float = c.value.to_float()
		if v >= VALUE0 and v < VALUE0 + 100.0:
			out[str(v)] = int(out.get(str(v), 0)) + 1
	return out


func _carried_values() -> Array:
	var v: Array = []
	for c: JunkCube in p.carried:
		v.append(c.value.to_float())
	return v


func _state(tag: String) -> Dictionary:
	var m: SphereMotor = p.sphere_motor
	var hv: Vector3 = m.hv
	return {"tag": tag, "case": kase, "dirh": so.get("globe").to_dirh(p.global_position), "alt": snappedf(_alt(), 0.01),
		"water": p._water_at(p.global_position), "speed": snappedf(hv.length(), 0.1), "mounted": sled.mounted,
		"sled_child_of_lumi": sled.get_parent() == p, "sled_d": roundi(sled.global_position.distance_to(p.global_position)),
		"speed_mult": m.speed_mult, "boost_mult": m.boost_mult, "accel": m.accel, "decel": m.decel, "turn": m.turn_rate,
		"ride_height": snappedf(m.ride_height, 0.001), "hover_water": p.can_hover_water(),
		"carried": _carried_values(), "bales_in_tree": _bales_in_tree(), "fill": p.compartment.fill,
		"cubes": GameState.get_currency("cubes").to_float()}


## Lake centre near home: multi-source BFS from land over the water cells within 1200 m.
func _lake_target(home: Vector3) -> Array:
	var cells: PackedInt32Array = grid.cells_within(home.normalized(), 1200.0)
	var field = w.get("field")
	var hops: Dictionary = {}
	var q: Array = []
	var inset: Dictionary = {}
	for c: int in cells:
		inset[c] = true
		if not field.is_water(c):
			hops[c] = 0
			q.append(c)
	var qi: int = 0
	while qi < q.size():
		var c: int = q[qi]
		qi += 1
		for nb: int in grid.neighbors(c):
			if inset.has(nb) and not hops.has(nb):
				hops[nb] = int(hops[c]) + 1
				q.append(nb)
	var best: int = -1
	var best_h: int = 0
	for c: int in cells:
		if field.is_water(c) and int(hops.get(c, 0)) > best_h:
			best_h = int(hops[c])
			best = c
	return [best, best_h]


## A dry pocket ringed by water (no land path to home's land): flood-fill land components within
## 1500 m; the smallest one of at least 3 cells that does not hold home.
func _islet(home: Vector3) -> int:
	var cells: PackedInt32Array = grid.cells_within(home.normalized(), 1500.0)
	var field = w.get("field")
	var inset: Dictionary = {}
	for c: int in cells:
		inset[c] = true
	var comp: Dictionary = {}
	var home_c: int = grid.cell_at(home.normalized())
	var best: int = -1
	var best_n: int = 1 << 30
	for c: int in cells:
		if field.is_water(c) or comp.has(c):
			continue
		var q: Array = [c]
		comp[c] = c
		var qi: int = 0
		var edge: bool = false
		while qi < q.size():
			var x: int = q[qi]
			qi += 1
			for nb: int in grid.neighbors(x):
				if not inset.has(nb):
					edge = true
					continue
				if not field.is_water(nb) and not comp.has(nb):
					comp[nb] = c
					q.append(nb)
		if edge or q.has(home_c) or q.size() < 3:
			continue
		if q.size() < best_n:
			best_n = q.size()
			best = q[q.size() / 2]
	print("[x001] islet cell %d (%d cells)" % [best, best_n])
	return best


func _drive_to(dest: Vector3, stop_m: float, limit_s: float, boost: bool = true) -> float:
	var t: float = 0.0
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	while t < limit_s:
		var pos: Vector3 = p.global_position
		var u: Vector3 = pos.normalized()
		if u.angle_to(dest.normalized()) * R < stop_m:
			return t
		var to: Vector3 = dest - pos
		inp.stick = (to - u * to.dot(u)).normalized()
		inp.boost = boost
		await get_tree().physics_frame
		t += dt
	return -1.0


func _write() -> void:
	var home: Vector3 = p.global_position
	for k: int in BALES:
		var info: Dictionary = Economy.evaluate_cube({"plastic": 6.0 + k, "metal": 2.0, "paper": 1.5}, 10.0)
		var c: JunkCube = JunkCube.create(BigNum.from_float(VALUE0 + k), info)
		w.call("add_cube", c)
		c.global_position = p.global_position + p.up() * 3.0
		p.pick_up(c)
	await _ticks(60)
	sled.mount()
	var dest: Vector3
	if kase == "lake":
		var lt: Array = _lake_target(home)
		if int(lt[0]) < 0:
			print("[x001] FAIL no lake within 1200 m")
			return
		dest = so.get("globe").terrain.ground(grid.center(int(lt[0])).normalized())
		print("[x001] lake target cell %d, %d hops from land, %.0f m from home" % [lt[0], lt[1], home.normalized().angle_to(dest.normalized()) * R])
		# Start on the nearest shore, 20 m inland, facing the lake centre (fixture placement, as O088
		# places a mounted rider; the ride over the water and the save are the real game).
		var field = w.get("field")
		var shore: int = -1
		var sd: float = INF
		for c: int in grid.cells_within(dest.normalized(), 600.0):
			if not field.is_water(c):
				var d: float = grid.center(c).angle_to(dest.normalized()) * R
				if d < sd:
					sd = d
					shore = c
		var sdir: Vector3 = grid.center(shore).normalized()
		var away: Vector3 = (sdir - dest.normalized()).normalized()
		var start: Vector3 = so.get("globe").terrain.ground((sdir + away * (20.0 / R)).normalized())
		var u0: Vector3 = start.normalized()
		var fwd0: Vector3 = (dest - u0 * dest.dot(u0)).normalized()
		p.place_on_sphere(start, fwd0)
		await _ticks(30)
		print("[x001] start on shore %.0f m from the lake centre (shore cell %.0f m from it), water=%s" % [u0.angle_to(dest.normalized()) * R, sd, str(p._water_at(p.global_position))])
	elif kase.begins_with("islet"):
		var ic: int = _islet(home)
		if ic < 0:
			print("[x001] FAIL no islet")
			return
		var at: Vector3 = so.get("globe").terrain.ground(grid.center(ic).normalized())
		var u1: Vector3 = at.normalized()
		# Ride onto it: start on other dry land 60-200 m out, across water, facing the islet.
		var fr: Basis = SphereGrid.frame(u1)
		var field2 = w.get("field")
		var start2: Vector3 = Vector3.ZERO
		for dist: float in [60.0, 90.0, 120.0, 160.0, 200.0]:
			for k: int in 16:
				var a: float = TAU * k / 16.0
				var dd: Vector3 = (u1 * R + (fr.x * cos(a) + fr.z * sin(a)) * dist).normalized()
				var mid: Vector3 = (u1 * R + (fr.x * cos(a) + fr.z * sin(a)) * dist * 0.5).normalized()
				if not field2.is_water(grid.cell_at(dd)) and field2.is_water(grid.cell_at(mid)):
					start2 = so.get("globe").terrain.ground(dd)
					break
			if start2 != Vector3.ZERO:
				break
		if start2 == Vector3.ZERO:
			print("[x001] FAIL no shore start for the islet")
			return
		var us: Vector3 = start2.normalized()
		p.place_on_sphere(start2, (at - us * at.dot(us)).normalized())
		await _ticks(30)
		print("[x001] islet: start on land %.0f m away across water" % (us.angle_to(u1) * R))
		dest = at
	elif kase == "foot":
		sled.dismount()
		await _ticks(30)
		var fwd2: Vector3 = p.forward()
		dest = so.get("globe").terrain.ground((home + fwd2 * 60.0).normalized())
	else:
		var fwd: Vector3 = p.forward()
		dest = so.get("globe").terrain.ground((home + fwd * 250.0).normalized())
	var t: float = await _drive_to(dest, 8.0, 240.0)
	print("[x001] reached target in %.1f s" % t)
	print("[x001] before_save " + JSON.stringify(_state("before_save")))
	# The deck is moving: the autosave's own call, mid-ride.
	# The autosave timer's own call (SaveManager.gd:220): gather now, write on the worker thread.
	if kase == "islet_nosled":
		# Fixture for the no-sled branch: off the sled and the upgrade not owned (no normal way there).
		sled.dismount()
		GameState.upgrades.erase(HoverSled.UPGRADE_ID)
		await _ticks(10)
	var ok: bool = SaveManager.save_game(true, true)
	SaveManager.finish_write()
	print("[x001] saved %s" % str(ok))
	print("[x001] after_save " + JSON.stringify(_state("after_save")))


func _read() -> void:
	await _ticks(60)
	var sites: Node = so.get("sites")
	var ld: Dictionary = _state("loaded")
	ld["ride_prompt"] = sled.prompt()
	ld["sled_at"] = so.get("globe").to_dirh(sled.global_position)
	ld["land_cells"] = _land(p.global_position)
	ld["unstrand_us"] = sites.get("unstrand_us")
	ld["owned_tier"] = HoverSled.owned_tier()
	print("[x001] loaded " + JSON.stringify(ld))
	if sites.has_method("stranded_land"):
		var ts: Array = []
		var r: int = 0
		for k: int in 21:
			var t0: int = Time.get_ticks_usec()
			r = sites.call("stranded_land", p.global_position)
			ts.append(Time.get_ticks_usec() - t0)
		ts.sort()
		print("[x001] cost stranded_land here: median %.3f ms, max %.3f ms over 21 calls, result %d cells" % [ts[10] / 1000.0, ts[20] / 1000.0, r])
	if sites.has_method("stranded_land") and "--x001-sweep" in OS.get_cmdline_user_args():
		# Cost and verdict over every 7th dry cell within 2.5 km of home (fixed order, no RNG).
		var field = w.get("field")
		var hv: Vector3 = (sites.sm.sites[0]["transform"] as Transform3D).origin
		var cs: PackedInt32Array = grid.cells_within(hv.normalized(), 2500.0)
		var us: Array = []
		var hits: Dictionary = {}
		var n: int = 0
		for i: int in range(0, cs.size(), 7):
			var c: int = cs[i]
			if field.is_water(c):
				continue
			var pos: Vector3 = so.get("globe").terrain.ground(grid.center(c))
			var t0: int = Time.get_ticks_usec()
			var r: int = sites.call("stranded_land", pos)
			us.append(Time.get_ticks_usec() - t0)
			n += 1
			if r > 0:
				var own: int = _land(pos)
				hits[str(own)] = int(hits.get(str(own), 0)) + 1
		us.sort()
		print("[x001] sweep: %d dry spots within 2.5 km (cells %d, cell ~%.1f m across): median %.3f ms, p95 %.3f ms, max %.3f ms; stranded verdicts by the driver's own component size %s" % [
			n, grid.cell_count(), sqrt(4.0 * PI * R * R / grid.cell_count()), us[n / 2] / 1000.0, us[int(n * 0.95)] / 1000.0, us[n - 1] / 1000.0, JSON.stringify(hits)])
	var homev: Vector3 = (sites.sm.sites[0]["transform"] as Transform3D).origin
	var at0: Vector3 = p.global_position
	if sled.prompt() != "":
		sled.mount()
		var tt: float = await _drive_to(homev, 10.0, 25.0)
		inp.stick = Vector3.ZERO
		await _ticks(60)
		print("[x001] rode on the parked sled: %.0f m from the load spot, reached home %s (%.1f s), %.0f m from home, land cells under him %d, in water %s" % [
			p.global_position.distance_to(at0), str(tt >= 0.0), tt, p.global_position.distance_to(homev), _land(p.global_position), str(p._water_at(p.global_position))])
		sled.dismount()
		await _ticks(30)
	var at1: Vector3 = p.global_position
	var t2: float = await _drive_to(homev, 4.0, 15.0, false)
	inp.stick = Vector3.ZERO
	await _ticks(30)
	print("[x001] on foot toward home 15 s: moved %.1f m (net %.1f m closer), %.0f m from home, land cells %d, rescues %d, carried %s, bales_in_tree %s, cubes %.1f" % [
		p.global_position.distance_to(at1), at1.distance_to(homev) - p.global_position.distance_to(homev), p.global_position.distance_to(homev),
		_land(p.global_position), p.rescues, str(_carried_values()), JSON.stringify(_bales_in_tree()), GameState.get_currency("cubes").to_float()])


## The driver's own count of the dry cells joined to the spot under `at` (-1: more than 4096,
## i.e. the mainland). Independent of the diff.
func _land(at: Vector3) -> int:
	var field = w.get("field")
	var s: int = field.hex_at_exact(at)
	if s < 0 or field.is_water(s):
		return 0
	var seen: Dictionary = {s: true}
	var q: Array = [s]
	var qi: int = 0
	while qi < q.size():
		var c: int = q[qi]
		qi += 1
		for nb: int in grid.neighbors(c):
			if not seen.has(nb) and not field.is_water(nb):
				seen[nb] = true
				q.append(nb)
				if q.size() > 4096:
					return -1
	return q.size()
