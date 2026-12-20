extends Node
## [O221] Yard-to-yard rides on the real game: real globe (--orbit-planet), real SiteManager pads,
## real Patch + SphereMotor + terrain colliders, production HoverSled.mount(), production
## Patch.thermal (systems/thermal_control.gd ticked by Patch._move). The pilot holds the stick
## toward the target pad (world space) and holds boost; the game's thermostat decides when boost
## works. Nothing is saved (--fresh, isolated XDG dirs).
## Prints "[o221] site ..." per pad and "[o221] trip {json}" per ride.

var so: Node
var w: Node
var p: Patch
var sled: HoverSled
var inp: FeelProbe.FeelInput
var trips: PackedStringArray = []
var res_level: int = 0
var limit_s: float = 420.0


func start() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o221-trips="):
			trips = a.split("=")[1].split(",")
		elif a.begins_with("--o221-res="):
			res_level = int(a.split("=")[1])
		elif a.begins_with("--o221-limit="):
			limit_s = float(a.split("=")[1])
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
	var t0: int = Time.get_ticks_msec()
	for k: int in 400000:
		await get_tree().process_frame
		if so == null:
			so = _find_so(get_tree().root)
		if so != null and so.get("w") != null:
			w = so.get("w")
			if not bool(w.get("building")) and w.get("patch") != null and so.get("sites") != null and w.get("hud") != null:
				break
	if so == null or w == null or so.get("sites") == null:
		print("[o221] FAIL world did not come up")
		get_tree().quit(1)
		return
	await _ticks(240)
	p = w.get("patch")
	sled = so.get("sites").sled
	var pid: String = PlanetCfg.current_or()
	var sm: SiteManager = so.get("sites").sm
	var globe: Node = so.get("globe")
	var R: float = float(globe.get("grid").radius_m)
	var home: Vector3 = (sm.sites[0]["transform"] as Transform3D).origin
	print("[o221] world %s up in %d ms, R %.1f m, %d pads, climate %s, AC %s heater %s" % [pid, Time.get_ticks_msec() - t0, R, sm.sites.size(),
		JSON.stringify(PlanetCfg.value(pid, "climate", {})), str(Economy.upgrade_cost("air_conditioner", 0)), str(Economy.upgrade_cost("heater", 0))])
	var far_i: int = 0
	var far_d: float = 0.0
	var dists: Array[float] = []
	for i: int in sm.sites.size():
		var o: Vector3 = (sm.sites[i]["transform"] as Transform3D).origin
		var gc: float = home.angle_to(o) * R
		dists.append(gc)
		if gc > far_d:
			far_d = gc
			far_i = i
		print("[o221] site %s %d %s gc_m %.0f built %d" % [pid, i, HubPlan.hub_name(pid, i), gc, sm.built[i] if i < sm.built.size() else -1])
	# Nearest neighbour gap per pad (the "between distant yards" hop a player actually rides).
	var order: Array = range(dists.size())
	order.sort_custom(func(a: int, b: int) -> bool: return dists[a] < dists[b])
	var mid_i: int = order[order.size() / 2]
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	p.input = inp
	for spec: String in trips:
		var bits: PackedStringArray = spec.split(":")
		var target: int = far_i if bits[0] == "far" else (mid_i if bits[0] == "mid" else int(bits[0]))
		await _trip(pid, R, sm, target, bits[1], home)
	get_tree().quit(0)


func _trip(pid: String, R: float, sm: SiteManager, target: int, mode: String, home: Vector3) -> void:
	var tier: int = int(mode.substr(4)) if mode.begins_with("sled") else 0
	if sled.mounted:
		sled.dismount()
	var module: String = p.thermal.module
	if module != "":
		GameState.upgrades[module] = res_level
	var dest: Vector3 = (sm.sites[target]["transform"] as Transform3D).origin
	# Start 20 m out of the home pad's centre, facing the target.
	var u0: Vector3 = home.normalized()
	var dir0: Vector3 = (dest - u0 * dest.dot(u0)).normalized()
	var start: Vector3 = so.get("globe").terrain.ground((home + dir0 * 20.0).normalized())
	p.place_on_sphere(start, dir0)
	if tier > 0:
		GameState.upgrades[HoverSled.UPGRADE_ID] = tier
		sled.mount()
	p.sphere_motor.hv = Vector3.ZERO
	p.thermal.load_fraction = 0.0
	p.thermal.reset_left = 0.0
	GameState.flags.erase("field_thermostat")
	await _ticks(10)
	var t: float = 0.0
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var gone: float = 0.0
	var prev: Vector3 = p.global_position
	var resets: int = 0
	var was_reset: bool = false
	var reset_s: float = 0.0
	var max_load: float = 0.0
	var slow_s: float = 0.0
	var stuck: bool = false
	var trace: Array = []
	var day0: float = -1.0
	var sky: Variant = w.get("sky_director")
	if sky:
		day0 = float(sky.get("daylight"))
	var start_gc: float = p.global_position.normalized().angle_to(dest.normalized()) * R
	while t < limit_s:
		var pos: Vector3 = p.global_position
		var u: Vector3 = pos.normalized()
		var gc: float = u.angle_to(dest.normalized()) * R
		if gc < 25.0:
			break
		var to: Vector3 = dest - pos
		inp.stick = (to - u * to.dot(u)).normalized()
		inp.boost = true
		await get_tree().physics_frame
		t += dt
		var np: Vector3 = p.global_position
		gone += np.distance_to(prev)
		var v: float = np.distance_to(prev) / dt
		prev = np
		max_load = maxf(max_load, p.thermal.load_fraction)
		var r_now: bool = p.thermal.reset_left > 0.0
		if r_now and not was_reset:
			resets += 1
		if r_now:
			reset_s += dt
		was_reset = r_now
		slow_s = slow_s + dt if v < 0.8 else 0.0
		if slow_s > 6.0:
			stuck = true
			break
		if int(t / dt) % int(10.0 / dt) == 0:
			trace.append([snappedf(t, 0.1), roundi(gc), snappedf(v, 0.1), snappedf(p.thermal.load_fraction, 0.01)])
	var end_gc: float = p.global_position.normalized().angle_to(dest.normalized()) * R
	var row: Dictionary = {"planet": pid, "target": target, "name": HubPlan.hub_name(pid, target), "mode": mode, "res": res_level,
		"module": module, "start_gc_m": roundi(start_gc), "end_gc_m": roundi(end_gc), "t_s": snappedf(t, 0.01), "path_m": roundi(gone),
		"arrived": end_gc < 25.0, "stuck": stuck, "resets": resets, "reset_s": snappedf(reset_s, 0.1),
		"max_load": snappedf(max_load, 0.001), "end_load": snappedf(p.thermal.load_fraction, 0.001), "daylight0": snappedf(day0, 0.01),
		"daylight1": snappedf(float(sky.get("daylight")) if sky else -1.0, 0.01), "trace": trace}
	print("[o221] trip " + JSON.stringify(row))
	inp.stick = Vector3.ZERO
	inp.boost = false
	if sled.mounted:
		sled.dismount()
	await _ticks(30)
