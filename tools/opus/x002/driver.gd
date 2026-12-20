extends Node
## [O222] Forced dismount by reload. Lumi rides the production hover-sled (HoverSled.mount()) at
## boost with a carried bale stack, built with the production JunkCube.create, world.add_cube and
## Patch.pick_up as the --orbit-carry dev hook does. The production SaveManager.save_game() runs
## while the deck is moving, then the process quits (a crash or quit-to-desktop). Phase "read"
## continues the same save in a new process and checks the stack, Lumi's spot, the motor tuning,
## the sled and the way out of the water. Isolated XDG dirs + --save-dir.
## write: probe.gd -- --fresh --orbit --no-intro --orbit-sled=1 --save-dir=o222_<case> --x002-phase=write --x002-case=lake|land
## read:  probe.gd -- --orbit --no-intro --save-dir=o222_<case> --x002-phase=read --x002-case=lake|land

const BALES: int = 3
const VALUE0: float = 777001.0

var so: Node
var w: Node
var p: Patch
var sled: HoverSled
var inp: FeelProbe.FeelInput
var phase: String = "write"
var kase: String = "lake"
var jets: bool = false
var islet_r: float = 1500.0
var wait_planet: String = ""
var travelled: bool = false
var grid: SphereGrid
var R: float


func start() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--x002-phase="):
			phase = a.split("=")[1]
		elif a.begins_with("--x002-case="):
			kase = a.split("=")[1]
		elif a == "--x002-jets":
			jets = true
		elif a.begins_with("--x002-r="):
			islet_r = float(a.split("=")[1])
		elif a.begins_with("--x002-wait-planet="):
			wait_planet = a.split("=")[1]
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
		if so != null and not is_instance_valid(so):
			so = null
		if so == null:
			so = _find_so(get_tree().root)
		# [X002] A real campaign arrival (--orbit-planet-hop=K): wait for the destination's globe.
		if so != null and wait_planet != "" and (PlanetCfg.current != wait_planet or Homeward.current_planet() != Homeward.planet_index(wait_planet)):
			# The rocket's own hand-off (OrbitSites.launch_planet -> Homeward.travel_to_planet), once.
			if not travelled and so.get("w") != null and not bool(so.get("w").get("building")) and so.get("sites") != null:
				await _ticks(120)
				var sx = so.get("sites")
				if sx.sled.mounted:
					sx.sled.dismount()
				GameState.flags["arrived_from_rocket"] = true
				travelled = true
				print("[x002] travel_to_planet(%s) -> %s" % [wait_planet, str(Homeward.travel_to_planet(Homeward.planet_index(wait_planet), get_tree()))])
				so = null
			continue
		if so != null and so.get("w") != null:
			w = so.get("w")
			if not bool(w.get("building")) and w.get("patch") != null and so.get("sites") != null and w.get("hud") != null:
				break
	if so == null or w == null or so.get("sites") == null:
		print("[x002] FAIL world did not come up")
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
	var cells: PackedInt32Array = grid.cells_within(home.normalized(), islet_r)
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
	print("[x002] islet cell %d (%d cells)" % [best, best_n])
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
	print("[x002] planet %s, sled tier %d, hover_water before jets %s" % [PlanetCfg.current, HoverSled.owned_tier(), str(p.can_hover_water())])
	if jets:
		# [X002] Hover Jets owned (data/upgrades.json hover_jets, travels): the production level table.
		GameState.upgrades["hover_jets"] = 1
		print("[x002] jets owned: stat hover_water %.1f" % p.stat("hover_water"))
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
			print("[x002] FAIL no lake within 1200 m")
			return
		dest = so.get("globe").terrain.ground(grid.center(int(lt[0])).normalized())
		print("[x002] lake target cell %d, %d hops from land, %.0f m from home" % [lt[0], lt[1], home.normalized().angle_to(dest.normalized()) * R])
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
		print("[x002] start on shore %.0f m from the lake centre (shore cell %.0f m from it), water=%s" % [u0.angle_to(dest.normalized()) * R, sd, str(p._water_at(p.global_position))])
	elif kase == "islet":
		var ic: int = _islet(home)
		if ic < 0:
			print("[x002] FAIL no islet")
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
			print("[x002] FAIL no shore start for the islet")
			return
		var us: Vector3 = start2.normalized()
		p.place_on_sphere(start2, (at - us * at.dot(us)).normalized())
		await _ticks(30)
		print("[x002] islet: start on land %.0f m away across water" % (us.angle_to(u1) * R))
		dest = at
	else:
		var fwd: Vector3 = p.forward()
		dest = so.get("globe").terrain.ground((home + fwd * 250.0).normalized())
	var t: float = await _drive_to(dest, 8.0, 240.0)
	print("[x002] reached target in %.1f s" % t)
	print("[x002] before_save " + JSON.stringify(_state("before_save")))
	# The deck is moving: the autosave's own call, mid-ride.
	# The autosave timer's own call (SaveManager.gd:220): gather now, write on the worker thread.
	var ok: bool = SaveManager.save_game(true, true)
	SaveManager.finish_write()
	print("[x002] saved %s" % str(ok))
	print("[x002] after_save " + JSON.stringify(_state("after_save")))


func _read() -> void:
	await _ticks(60)
	print("[x002] read planet %s, sled tier %d, jets lv %d" % [PlanetCfg.current, HoverSled.owned_tier(), int(GameState.upgrades.get("hover_jets", 0))])
	var ld: Dictionary = _state("loaded")
	ld["ride_prompt"] = sled.prompt()
	print("[x002] loaded " + JSON.stringify(ld))
	if sled.prompt() != "":
		# The fix parks the sled under him: get back on and ride 150 m toward home.
		var at0: Vector3 = p.global_position
		sled.mount()
		var homev0: Vector3 = (so.get("sites").sm.sites[0]["transform"] as Transform3D).origin
		var tt: float = await _drive_to(homev0, 8.0, 12.0)
		print("[x002] remounted at load: rode %.0f m in 12 s, on the sled %s, in water %s" % [p.global_position.distance_to(at0), str(sled.mounted), str(p._water_at(p.global_position))])
		inp.stick = Vector3.ZERO
		get_tree().quit(0)
		return
	var sled_at_load: float = sled.global_position.distance_to(p.global_position)
	# Way out: walk (boost held) to the nearest land cell, measured from here.
	var field = w.get("field")
	var best: int = -1
	var best_d: float = INF
	for c: int in grid.cells_within(p.global_position.normalized(), 600.0):
		if not field.is_water(c):
			var d: float = grid.center(c).angle_to(p.global_position.normalized()) * R
			if d < best_d:
				best_d = d
				best = c
	var t_out: float = -1.0
	var gone: float = 0.0
	if p._water_at(p.global_position) and best >= 0:
		var dest: Vector3 = so.get("globe").terrain.ground(grid.center(best).normalized())
		var t: float = 0.0
		var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
		var prev: Vector3 = p.global_position
		while t < 300.0:
			if not p._water_at(p.global_position):
				t_out = t
				break
			var pos: Vector3 = p.global_position
			var u: Vector3 = pos.normalized()
			var to: Vector3 = dest - pos
			inp.stick = (to - u * to.dot(u)).normalized()
			inp.boost = true
			await get_tree().physics_frame
			t += dt
			gone += p.global_position.distance_to(prev)
			prev = p.global_position
	var rescued: bool = false
	if kase == "islet":
		var start_pos: Vector3 = p.global_position
		var homev: Vector3 = (so.get("sites").sm.sites[0]["transform"] as Transform3D).origin
		var t2: float = 0.0
		var dt2: float = 1.0 / float(Engine.physics_ticks_per_second)
		while t2 < 20.0:
			var pos2: Vector3 = p.global_position
			var u2: Vector3 = pos2.normalized()
			var to2: Vector3 = homev - pos2
			inp.stick = (to2 - u2 * to2.dot(u2)).normalized()
			await get_tree().physics_frame
			t2 += dt2
			if p.global_position.distance_to(pos2) > 5.0:
				rescued = true
				print("[x002] islet: lifted %.1f m at %.1f s" % [p.global_position.distance_to(pos2), t2])
				break
		print("[x002] islet: moved %.1f m from the load spot in %.1f s, rescued %s" % [p.global_position.distance_to(start_pos), t2, str(rescued)])
		# Every way a player can try: 16 headings x (walk, boost, hop spam), 6 s each (the rescue's
		# RESCUE_AFTER_S), from the islet's middle. Records any spot that is in water or off the islet.
		var islet_dir: Vector3 = start_pos.normalized()
		# [X002] The load spot's dry component (bounded flood-fill): "left" = on a cell outside it.
		var comp: Dictionary = {}
		var f3 = w.get("field")
		var c0: int = grid.cell_at(islet_dir)
		var cq: Array = [c0]
		comp[c0] = true
		var ci: int = 0
		while ci < cq.size() and cq.size() < 5000:
			var cx: int = cq[ci]
			ci += 1
			for nb: int in grid.neighbors(cx):
				if not comp.has(nb) and not f3.is_water(nb):
					comp[nb] = true
					cq.append(nb)
		var home_in: bool = comp.has(grid.cell_at((so.get("sites").sm.sites[0]["transform"] as Transform3D).origin.normalized()))
		print("[x002] load spot dry component: %d cells%s, home pad in it %s" % [cq.size(), " (capped)" if cq.size() >= 5000 else "", str(home_in)])
		var off_comp: bool = false
		var left_islet: bool = false
		var wet: bool = false
		var max_off: float = 0.0
		for mode: String in ["walk", "boost", "hop"]:
			for k: int in 16:
				var ang: float = TAU * k / 16.0
				var fr: Basis = SphereGrid.frame(p.global_position.normalized())
				var dir: Vector3 = (fr.x * cos(ang) + fr.z * sin(ang)).normalized()
				var t3: float = 0.0
				while t3 < 6.0:
					var u3: Vector3 = p.global_position.normalized()
					inp.stick = (dir - u3 * dir.dot(u3)).normalized()
					inp.boost = mode == "boost"
					if mode == "hop" and int(t3 * 120.0) % 30 == 0:
						inp.jump = true
						inp.jump_hold = true
					await get_tree().physics_frame
					t3 += 1.0 / 120.0
					if p._water_at(p.global_position):
						wet = true
					var pc: int = grid.cell_at(p.global_position.normalized())
					if not comp.has(pc) and not f3.is_water(pc):
						off_comp = true
					max_off = maxf(max_off, p.global_position.normalized().angle_to(islet_dir) * R)
				inp.jump_hold = false
				if p.global_position.normalized().angle_to(islet_dir) * R > 60.0:
					left_islet = true
		print("[x002] islet sweep: reached dry land off the islet %s; ends on islet %s" % [str(off_comp), str(comp.has(grid.cell_at(p.global_position.normalized())))])
		print("[x002] islet escape sweep: 48 tries x 6 s, ever in water %s, max distance from the load spot %.1f m, left %s, rescued-by-now %s, sled %.0f m away, carried %s" % [
			str(wet), max_off, str(left_islet), str(p.global_position.normalized().angle_to(islet_dir) * R > 60.0), sled.global_position.distance_to(p.global_position), str(_carried_values())])
	inp.stick = Vector3.ZERO
	inp.boost = false
	await _ticks(30)
	var st: Dictionary = _state("after_escape")
	st["rescued"] = rescued
	st["nearest_land_m"] = roundi(best_d)
	st["t_out_s"] = snappedf(t_out, 0.1)
	st["walked_m"] = roundi(gone)
	st["sled_from_lumi_at_load_m"] = roundi(sled_at_load)
	print("[x002] escape " + JSON.stringify(st))
