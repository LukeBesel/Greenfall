extends Node
## [X028] X001's blind spots, in the real game (scenes/boot.tscn, production SaveManager, HoverSled,
## Patch, Bellford). Adapted from tools/opus/x001 and x002 (O222's write/read pattern).
## --x028-phase=census                  every dry component of the globe; the ones > 4096 cells cut off from home
## --x028-phase=write --x028-case=wade  ride to the water ~2 cells off an islet, dismount, save on foot in the water,
##                                      then (same session) wade onto the islet and try to get back to the sled
## --x028-phase=read  --x028-case=wade  Continue: X001 skip? wade onto the islet, try home, save on the islet, quit
## --x028-phase=read2 --x028-case=wade  Continue the islet save: rescued? ride home
## --x028-phase=write --x028-case=bridge [--x028-fix]  Lumi on foot on Bellford's east bank (bridge repaired or not), save
## --x028-phase=read  --x028-case=bridge                Continue: Bellford state, X001 verdict, walk home over the bridge
## --x028-phase=write|read --x028-case=islet            X002's islet ride + mid-ride autosave (Ochre/Rime/Anvil)

var so: Node
var w: Node
var p: Patch
var sled: HoverSled
var inp: FeelProbe.FeelInput
var phase: String = "census"
var kase: String = ""
var grid: SphereGrid
var R: float
var islet_r: float = 1500.0
var fix: bool = false


func start() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--x028-phase="):
			phase = a.split("=")[1]
		elif a.begins_with("--x028-case="):
			kase = a.split("=")[1]
		elif a.begins_with("--x028-r="):
			islet_r = float(a.split("=")[1])
		elif a == "--x028-fix":
			fix = true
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
		print("[x028] FAIL world did not come up")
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
	print("[x028] up: planet %s phase %s case %s, cells %d, R %.0f m, sled tier %d, hover %s" % [PlanetCfg.current, phase, kase, grid.cell_count(), R, HoverSled.owned_tier(), str(p.can_hover_water())])
	if phase == "census":
		_census()
	elif kase == "wade":
		if phase == "write":
			await _write_wade()
		elif phase == "read":
			await _read_wade()
		else:
			await _read2()
	elif kase == "bridge":
		if phase == "write":
			await _write_bridge()
		else:
			await _read_bridge()
	elif kase == "islet":
		if phase == "write":
			await _write_islet()
		else:
			await _read2()
	get_tree().quit(0)


func _home() -> Vector3:
	return (so.get("sites").sm.sites[0]["transform"] as Transform3D).origin


func _alt() -> float:
	var u: Vector3 = p.global_position.normalized()
	return (p.global_position - so.get("globe").terrain.ground(u)).dot(u)


func _state(tag: String) -> Dictionary:
	var sites: Node = so.get("sites")
	return {"tag": tag, "dirh": so.get("globe").to_dirh(p.global_position), "alt": snappedf(_alt(), 0.01),
		"water": p._water_at(p.global_position), "mounted": sled.mounted, "sled_d": roundi(sled.global_position.distance_to(p.global_position)),
		"prompt": sled.prompt(), "hover_water": p.can_hover_water(), "land_cells": _land(p.global_position),
		"home_m": roundi(p.global_position.distance_to(_home())), "unstrand_us": sites.get("unstrand_us"), "rescues": p.rescues}


func _drive_to(dest: Vector3, stop_m: float, limit_s: float, boost: bool = true) -> float:
	var t: float = 0.0
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	while t < limit_s:
		var pos: Vector3 = p.global_position
		var u: Vector3 = pos.normalized()
		if u.angle_to(dest.normalized()) * R < stop_m:
			inp.stick = Vector3.ZERO
			return t
		var to: Vector3 = dest - pos
		inp.stick = (to - u * to.dot(u)).normalized()
		inp.boost = boost
		await get_tree().physics_frame
		t += dt
	inp.stick = Vector3.ZERO
	return -1.0


## The driver's own count of the dry cells joined to the spot under `at` (-1: more than 4096). No deck.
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


## X001's islet: the smallest dry component (>= 3 cells) closed within islet_r of home.
func _islet_cells(home: Vector3) -> Array:
	var cells: PackedInt32Array = grid.cells_within(home.normalized(), islet_r)
	var field = w.get("field")
	var inset: Dictionary = {}
	for c: int in cells:
		inset[c] = true
	var comp: Dictionary = {}
	var home_c: int = grid.cell_at(home.normalized())
	var best: Array = []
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
		if best.is_empty() or q.size() < best.size():
			best = q
	return best


## A start on other dry land 60-200 m from `at` across water, facing it.
func _shore_start(at: Vector3) -> Vector3:
	var u1: Vector3 = at.normalized()
	var fr: Basis = SphereGrid.frame(u1)
	var field = w.get("field")
	for dist: float in [60.0, 90.0, 120.0, 160.0, 200.0]:
		for k: int in 16:
			var a: float = TAU * k / 16.0
			var dd: Vector3 = (u1 * R + (fr.x * cos(a) + fr.z * sin(a)) * dist).normalized()
			var mid: Vector3 = (u1 * R + (fr.x * cos(a) + fr.z * sin(a)) * dist * 0.5).normalized()
			if not field.is_water(grid.cell_at(dd)) and field.is_water(grid.cell_at(mid)) and _land(so.get("globe").terrain.ground(dd)) == -1:
				return so.get("globe").terrain.ground(dd)
	return Vector3.ZERO


func _ride_from_shore_to(dest: Vector3) -> bool:
	var st: Vector3 = _shore_start(dest)
	if st == Vector3.ZERO:
		print("[x028] FAIL no mainland shore start")
		return false
	var us: Vector3 = st.normalized()
	p.place_on_sphere(st, (dest - us * dest.dot(us)).normalized())
	await _ticks(30)
	sled.mount()
	await _ticks(10)
	print("[x028] ride start on the mainland %.0f m from the target, across water" % (us.angle_to(dest.normalized()) * R))
	var t: float = await _drive_to(dest, 3.0, 120.0)
	print("[x028] reached the target in %.1f s" % t)
	return t >= 0.0


# --- (a) save in water, then wade onto an islet --------------------------------------------------

func _write_wade() -> void:
	var field = w.get("field")
	var isl: Array = _islet_cells(_home())
	if isl.is_empty():
		print("[x028] FAIL no islet")
		return
	var iset: Dictionary = {}
	for c: int in isl:
		iset[c] = true
	# Water cells exactly 2 hops off the islet (one water cell between him and its shore).
	var ring1: Dictionary = {}
	for c: int in isl:
		for nb: int in grid.neighbors(c):
			if field.is_water(nb):
				ring1[nb] = true
	var target: int = -1
	for c: int in ring1:
		for nb: int in grid.neighbors(c):
			if field.is_water(nb) and not ring1.has(nb) and not iset.has(nb):
				var ok: bool = true
				for n2: int in grid.neighbors(nb):
					if not field.is_water(n2) and not iset.has(n2):
						ok = false  # touches other land: not "only the islet" in reach
				if ok:
					target = nb
					break
		if target >= 0:
			break
	var ic: Vector3 = grid.center(isl[isl.size() / 2])
	print("[x028] islet %d cells, water target cell %d, %.1f m from the islet centre" % [isl.size(), target, grid.center(target).angle_to(ic) * R])
	if target < 0:
		return
	var dest: Vector3 = so.get("globe").terrain.ground(grid.center(target))
	if not await _ride_from_shore_to(dest):
		return
	for k: int in 240:
		inp.stick = Vector3.ZERO
		await get_tree().physics_frame
	sled.dismount()  # E in the water: the production dismount leaves the sled where it is
	await _ticks(60)
	print("[x028] before_save " + JSON.stringify(_state("before_save")))
	var ok2: bool = SaveManager.save_game(true, true)
	SaveManager.finish_write()
	print("[x028] saved on foot in the water %s" % str(ok2))
	if "--x028-no-insession" in OS.get_cmdline_user_args():
		return  # quit now: the quit save is made in the water too
	# Same session, no reload: wade onto the islet, then try to get back to the sled.
	var sled_pos: Vector3 = sled.global_position
	var t: float = await _drive_to(so.get("globe").terrain.ground(ic), 2.0, 30.0, false)
	await _ticks(30)
	print("[x028] in-session: waded onto the islet %s (%.1f s): %s" % [str(t >= 0.0), t, JSON.stringify(_state("on_islet"))])
	var best: float = INF
	var prompt_seen: bool = false
	for tries: int in 3:
		var tt: float = 0.0
		while tt < 8.0:
			var pos: Vector3 = p.global_position
			var u: Vector3 = pos.normalized()
			var to: Vector3 = sled_pos - pos
			inp.stick = (to - u * to.dot(u)).normalized()
			inp.boost = tries == 1
			if tries == 2 and int(tt * 120.0) % 30 == 0:
				inp.jump = true
				inp.jump_hold = true
			await get_tree().physics_frame
			tt += 1.0 / 120.0
			best = minf(best, p.global_position.distance_to(sled.global_position))
			if sled.prompt() != "":
				prompt_seen = true
	inp.stick = Vector3.ZERO
	print("[x028] in-session: back toward the sled 3 x 8 s (walk, boost, hop): closest %.1f m (reach %.1f), prompt seen %s, %s" % [best, HoverSled.REACH, str(prompt_seen), JSON.stringify(_state("after_try"))])


func _read_wade() -> void:
	await _ticks(60)
	print("[x028] loaded " + JSON.stringify(_state("loaded")))
	var isl: Array = _islet_cells(_home())
	var ic: Vector3 = so.get("globe").terrain.ground(grid.center(isl[isl.size() / 2]))
	var t: float = await _drive_to(ic, 2.0, 30.0, false)
	await _ticks(30)
	print("[x028] waded onto the islet %s (%.1f s): %s" % [str(t >= 0.0), t, JSON.stringify(_state("on_islet"))])
	var a0: Vector3 = p.global_position
	await _drive_to(_home(), 4.0, 15.0, false)
	await _ticks(30)
	print("[x028] toward home 15 s on foot: moved %.1f m, %s" % [p.global_position.distance_to(a0), JSON.stringify(_state("after_walk"))])
	var ok: bool = SaveManager.save_game(true, true)  # the next autosave, made on the islet
	SaveManager.finish_write()
	print("[x028] saved on the islet %s" % str(ok))


func _read2() -> void:
	await _ticks(60)
	var ld: Dictionary = _state("loaded")
	print("[x028] loaded " + JSON.stringify(ld))
	var at0: Vector3 = p.global_position
	if sled.prompt() != "":
		sled.mount()
		var tt: float = await _drive_to(_home(), 10.0, 30.0)
		await _ticks(60)
		print("[x028] rode on the parked sled: %.0f m from the load spot, reached home %s (%.1f s), %s" % [p.global_position.distance_to(at0), str(tt >= 0.0), tt, JSON.stringify(_state("after_ride"))])
		sled.dismount()
		await _ticks(30)
	else:
		await _drive_to(_home(), 4.0, 15.0, false)
		await _ticks(30)
		print("[x028] no prompt; on foot toward home 15 s: moved %.1f m, %s" % [p.global_position.distance_to(at0), JSON.stringify(_state("after_walk"))])


# --- (d) X002's islet ride with the autosave mid-ride ---------------------------------------------

func _write_islet() -> void:
	var isl: Array = _islet_cells(_home())
	if isl.is_empty():
		print("[x028] FAIL no islet within %.0f m" % islet_r)
		return
	var at: Vector3 = so.get("globe").terrain.ground(grid.center(isl[isl.size() / 2]))
	print("[x028] islet %d cells, %.0f m from home" % [isl.size(), at.distance_to(_home())])
	await _ride_from_shore_to(at)
	print("[x028] before_save " + JSON.stringify(_state("before_save")))
	var ok: bool = SaveManager.save_game(true, true)  # mid-ride, the autosave's own call
	SaveManager.finish_write()
	print("[x028] saved mounted %s" % str(ok))


# --- (b) Bellford: east bank, bridge repaired or broken --------------------------------------------

func _bridge_ends() -> Array:
	var br: Node3D = Bellford.inst.bridge
	var a: Vector3 = br.global_transform * Vector3(-2.0, 0, 0)
	var b: Vector3 = br.global_transform * Vector3(br.length + 2.0, 0, 0)
	return [b, a] if Bellford.on_east(a) else [a, b]  # [west end, east end]


func _write_bridge() -> void:
	if not Bellford.active():
		print("[x028] FAIL no Bellford")
		return
	if fix:
		Bellford.inst._fix(true)  # the repair's own state change (flag + bridge), at once
		await _ticks(30)
	var ends: Array = _bridge_ends()
	var east: Vector3 = ends[1]
	var out: Vector3 = (east - (ends[0] as Vector3)).normalized()
	var spot: Vector3 = so.get("globe").terrain.ground((east + out * 40.0).normalized())
	var u: Vector3 = spot.normalized()
	p.place_on_sphere(spot, -(out - u * out.dot(u)).normalized())
	await _ticks(60)
	print("[x028] bridge fixed %s, Lumi on the east bank %s, 40 m past the east end; %s" % [str(Bellford.bridge_fixed()), str(Bellford.on_east(p.global_position)), JSON.stringify(_state("before_save"))])
	var ok: bool = SaveManager.save_game(true, true)
	SaveManager.finish_write()
	print("[x028] saved %s" % str(ok))


func _read_bridge() -> void:
	await _ticks(60)
	var sites: Node = so.get("sites")
	var br: Node3D = Bellford.inst.bridge if Bellford.active() else null
	var mid: Vector3 = br.global_transform * Vector3(br.length * 0.5, 0, 0) if br else Vector3.ZERO
	var ld: Dictionary = _state("loaded")
	ld["bridge_fixed"] = Bellford.bridge_fixed()
	ld["deck_mid"] = Bellford.deck_at(mid)
	ld["on_east"] = Bellford.on_east(p.global_position)
	ld["stranded_land_now"] = sites.call("stranded_land", p.global_position) if sites.has_method("stranded_land") else -2
	print("[x028] loaded " + JSON.stringify(ld))
	# Deck cells for X001's BFS: water cells whose centre is on the deck.
	var field = w.get("field")
	var deck_cells: int = 0
	var deck_any: int = 0
	for c: int in grid.cells_within(mid.normalized(), 60.0):
		if field.is_water(c):
			if br.on_deck(so.get("globe").terrain.ground(grid.center(c))):
				deck_cells += 1
	print("[x028] water cells within 60 m of the bridge whose centre is on the deck: %d" % deck_cells)
	var ends: Array = _bridge_ends()
	var a0: Vector3 = p.global_position
	var t1: float = await _drive_to(ends[1], 3.0, 20.0, false)
	var t2: float = await _drive_to(ends[0], 3.0, 20.0, false)
	await _ticks(30)
	print("[x028] walk over the bridge: east end %s (%.1f s), west end %s (%.1f s), on_east now %s, moved %.0f m, %s" % [
		str(t1 >= 0.0), t1, str(t2 >= 0.0), t2, str(Bellford.on_east(p.global_position)), p.global_position.distance_to(a0), JSON.stringify(_state("after_walk"))])


# --- (c) census -----------------------------------------------------------------------------------

func _census() -> void:
	var t0: int = Time.get_ticks_msec()
	var field = w.get("field")
	var n: int = grid.cell_count()
	var comp := PackedInt32Array()
	comp.resize(n)
	comp.fill(-1)
	var sizes: Array = []
	var water: int = 0
	for c: int in n:
		if field.is_water(c):
			water += 1
			continue
		if comp[c] >= 0:
			continue
		var id: int = sizes.size()
		var q := PackedInt32Array([c])
		comp[c] = id
		var qi: int = 0
		while qi < q.size():
			var x: int = q[qi]
			qi += 1
			for nb: int in grid.neighbors(x):
				if comp[nb] < 0 and not field.is_water(nb):
					comp[nb] = id
					q.append(nb)
		sizes.append(q.size())
	var cell_m2: float = 4.0 * PI * R * R / n
	var home: Vector3 = _home()
	var home_id: int = comp[grid.cell_at(home.normalized())]
	var sm = so.get("sites").sm
	# Sites (pad, rocket, benches, hubs) and X001's 40 m rule: which components hold one.
	var site_comp: Dictionary = {}
	for i: int in sm.sites.size():
		var s: Dictionary = sm.sites[i]
		var o: Vector3 = (s["transform"] as Transform3D).origin
		var keys: Array = []
		for k in s.keys():
			if k != "transform" and (s[k] is String or s[k] is int or s[k] is float or s[k] is bool):
				keys.append("%s=%s" % [k, str(s[k])])
		var ids: Dictionary = {}
		for c: int in grid.cells_within(o.normalized(), 40.0):
			if comp[c] >= 0:
				ids[comp[c]] = true
		for id: int in ids:
			if not site_comp.has(id):
				site_comp[id] = []
			(site_comp[id] as Array).append(i)
		print("[x028] site %d %s: %.0f m from home, components within 40 m %s %s" % [i, str(keys.slice(0, 4)), o.distance_to(home), str(ids.keys()), "(home)" if ids.has(home_id) else ""])
	var bins: Dictionary = {"1-2": 0, "3-100": 0, "101-4096": 0, ">4096": 0}
	var big: Array = []
	for id: int in sizes.size():
		var s2: int = sizes[id]
		if s2 <= 2:
			bins["1-2"] += 1
		elif s2 <= 100:
			bins["3-100"] += 1
		elif s2 <= 4096:
			bins["101-4096"] += 1
		else:
			bins[">4096"] += 1
			big.append(id)
	# Per big component: nearest cell to home, bridge link, sites.
	var bridge_join: Dictionary = {}
	if Bellford.active() and Bellford.inst.bridge:
		var br: Node3D = Bellford.inst.bridge
		var mid: Vector3 = br.global_transform * Vector3(br.length * 0.5, 0, 0)
		for c: int in grid.cells_within(mid.normalized(), 80.0):
			if field.is_water(c) and br.on_deck(so.get("globe").terrain.ground(grid.center(c))):
				for nb: int in grid.neighbors(c):
					if comp[nb] >= 0:
						bridge_join[comp[nb]] = true
		var eh: Dictionary = {}
		for c: int in Bellford.inst.east_cells:
			eh[comp[c]] = int(eh.get(comp[c], 0)) + 1
		var wh: Dictionary = {}
		for c: int in Bellford.inst.west_cells:
			wh[comp[c]] = int(wh.get(comp[c], 0)) + 1
		print("[x028] bellford: east bank cells by component %s, west bank %s, components touching a deck-centre water cell %s (home %d)" % [JSON.stringify(eh), JSON.stringify(wh), str(bridge_join.keys()), home_id])
	var near_d: Dictionary = {}
	var hu: Vector3 = home.normalized()
	for c: int in n:
		var id2: int = comp[c]
		if id2 >= 0 and sizes[id2] > 4096:
			var d: float = grid.center(c).angle_to(hu) * R
			if d < float(near_d.get(id2, INF)):
				near_d[id2] = d
	big.sort_custom(func(a: int, b: int) -> bool: return sizes[a] > sizes[b])
	for id: int in big:
		print("[x028] big component %d: %d cells (%.2f km2)%s, nearest cell %.0f m from home, sites %s, bridge-joined %s" % [
			id, sizes[id], sizes[id] * cell_m2 / 1e6, " HOME" if id == home_id else "", float(near_d.get(id, -1.0)),
			str(site_comp.get(id, [])), str(bridge_join.has(id))])
	var others: Array = []
	for id3: int in sizes.size():
		if id3 != home_id:
			others.append(sizes[id3])
	others.sort()
	others.reverse()
	print("[x028] largest cut-off components (cells): %s; cap %d" % [str(others.slice(0, 4)), 4096])
	print("[x028] census %s: cells %d (water %d, %.1f%%), cell %.1f m2, dry components %d by size %s, home component %d (%d cells), %.0f ms" % [
		PlanetCfg.current, n, water, 100.0 * water / n, cell_m2, sizes.size(), JSON.stringify(bins), home_id, sizes[home_id], Time.get_ticks_msec() - t0])
