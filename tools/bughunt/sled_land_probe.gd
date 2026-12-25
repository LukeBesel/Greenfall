extends SceneTree
## Bug hunt probe (getting off the hover-sled, and where a called one lands), in the real game:
##   godot --headless --path . -s tools/bughunt/sled_land_probe.gd -- --fresh --orbit --no-intro --save-dir=bh --bh=town
##   godot --headless --path . -s tools/bughunt/sled_land_probe.gd -- --fresh --orbit --no-intro --save-dir=bh --planet-start=tidewell --rocket --bh=decks
## town: gets off during a boost, uses the workbench after a ride (real E presses), and compares the
##   straight line a called sled used to take with the way it takes now, at spots round four towns.
## decks: at every base, Lumi on the berth's deck, a call: the height of the deck, of the ground the
##   search gives back, and of the sled once it has landed; and the call from the water beside it.
## snow: at two bases, a call from the highest open snow round them (--planet-start=rime --rocket).
var t := 0.0
var done := false
var mode := "town"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bh="):
			mode = a.get_slice("=", 1)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))

func _process(delta: float) -> bool:
	if done:
		return false
	var l = root.get_node_or_null("Loader")
	var cs = current_scene
	if cs == null or cs.get("orbit") == null or (l != null and l.get("active")):
		t = 0.0
		return false
	t += delta
	if t < 3.0:
		return false
	done = true
	_go(cs)
	return false

func _secs(s: float) -> void:
	await create_timer(s, false, true).timeout

func _press_e() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
		e.pressed = down
		Input.parse_input_event(e)
		await _secs(0.15)
	await _secs(0.35)

## Metres over the globe's ground.
func _alt(so, p: Vector3) -> float:
	return p.length() - so.globe.terrain.ground(p.normalized()).length()

func _hits(w, at: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = r
	q.shape = ball
	q.collision_mask = 33  # PhysLayers.SOLID
	q.transform = Transform3D(Basis.IDENTITY, at)
	for h in w.get_world_3d().direct_space_state.intersect_shape(q, 4):
		if not h["collider"].is_in_group("ground"):
			return true
	return false

## How many of 60 points on the way from `a` down to `b` lie inside something solid.
func _inside(w, a: Vector3, b: Vector3) -> int:
	var n := 0
	var u := b.normalized() * 0.8
	for i in 60:
		if _hits(w, a.lerp(b, i / 60.0) + u, 0.4):
			n += 1
	return n

func _go(cs) -> void:
	var so = cs.get("orbit")
	var patch = cs.get("patch")
	for k in 120:
		if patch.input.get("enabled") == true:
			break
		await _secs(0.5)
	root.get_node("GameState").upgrades["hover_sled"] = 3
	await _secs(1.2)
	print("[land] planet %s, input %s" % [so.sites.sm.planet_id, patch.input.get("enabled")])
	if mode == "snow":
		await _snow(cs, so, patch)
	elif mode == "decks":
		await _decks(cs, so, patch)
	else:
		await _rides(cs, so, patch)
		await _bench(cs, so, patch)
		await _towns(cs, so, patch)
	print("[land] done")
	quit(0)

func _rides(cs, so, patch) -> void:
	var sled = so.sites.sled
	var g = so.globe
	var keys = patch.input
	var auto = load("res://planet/sphere/sphere_auto_input.gd").new(Vector3(0, 0, -1), true)
	for k in 6:
		var a := TAU * k / 6.0
		var d: Vector3 = g.terrain.local_to_dir(g.start_cell(), 220.0 * cos(a), 220.0 * sin(a))
		var fr: Basis = load("res://planet/sphere/sphere_grid.gd").frame(d)
		patch.place_on_sphere(g.terrain.ground(d), fr.x * cos(a) + fr.z * sin(a))
		await _secs(1.0)
		if not sled.mounted:
			sled.global_position = patch.global_position
			sled.mount()
		patch.input = auto
		patch.boost_charge.refill()
		var air := 0.0
		for i in 360:
			await physics_frame
			air = maxf(air, patch.sphere_motor.altitude)
			if i > 150 and patch.sphere_motor.altitude > 1.6:
				break  # in the air over a crest: off now
		var v: float = patch.sphere_motor.hv.length()
		var up_there: float = patch.sphere_motor.altitude
		patch.input = keys
		sled.dismount()
		var high: float = _alt(so, sled.global_position)
		await _secs(2.5)
		print("[land] ride %d: off at %.1f m/s, %.2f m over what was under him (most on the ride %.2f): sled %.2f m over the ground, Lumi %.1f m from it after 2.5 s, E rides: %s" % [k, v, up_there, air, high, sled.global_position.distance_to(patch.global_position), sled.takes_e()])

func _bench(cs, so, patch) -> void:
	var sled = so.sites.sled
	var b: Vector3 = so.bench_position()

	load("res://systems/camp/yard_builds.gd").state()["bench"] = true
	var fr: Vector3 = (patch.global_position - b).slide(b.normalized()).normalized()
	patch.place_on_sphere(so.globe.terrain.ground((b + fr * 2.0).normalized()), -fr)
	await _secs(0.5)
	sled.global_position = patch.global_position
	sled.mount()
	await _secs(0.5)
	print("[land] bench: riding, %.1f m from it, the screen: '%s'" % [patch.global_position.distance_to(b), patch.prompt])
	for k in 4:
		await _press_e()
		print("[land] bench: E number %d: riding %s, workbench open %s, the screen: '%s'" % [k + 1, sled.mounted, cs.get("upgrades").get("is_open"), patch.prompt])
		if cs.get("upgrades").get("is_open"):
			cs.get("upgrades").call("close_screen")
			await _secs(0.8)
			print("[land] bench: closed again, the screen: '%s'" % patch.prompt)
	if sled.mounted:
		sled.dismount()

func _towns(cs, so, patch) -> void:
	var sm = so.sites.sm
	var caller = so.sites.get_node("SledCall")
	var sled = so.sites.sled
	var reach_of = load("res://planet/sites/target_reach.gd")
	var all := 0
	var was := 0
	var now := 0
	var above := 0
	var took: Array[int] = []  # microseconds of each look for a way in
	for i in 4:
		var pad: Transform3D = sm.pad_xf(i)
		patch.place_on_sphere(so.globe.terrain.ground(pad.origin.normalized()), -pad.basis.z)
		for k in 40:
			await _secs(0.5)
			if sm.prefab(i) != null and sm.prefab(i).is_built:
				break
		await _secs(4.0)
		var u := pad.origin.normalized()
		var spots := 0
		var w0 := 0
		var n0 := 0
		for k in 24:
			var a := TAU * k / 24.0 * 5.0
			var at: Vector3 = pad.origin + (pad.basis.x * cos(a) + pad.basis.z * sin(a)) * (12.0 + 2.5 * k)
			patch.place_on_sphere(so.globe.terrain.ground(at.normalized()), pad.basis.x)
			await physics_frame
			await physics_frame
			var reach = reach_of.for_world(cs, true, patch)
			var spot: Vector3 = reach.open_spot(at)
			for s in 4:
				var away: Vector3 = pad.basis.x.rotated(u, TAU * s / 4.0 + 0.3).slide(spot.normalized()).normalized()
				spots += 1
				if _inside(cs, spot + away * 26.0 + spot.normalized() * 16.0, spot) > 0:
					w0 += 1
				if caller.has_method("_way_in"):
					var t0: int = Time.get_ticks_usec()
					var from: Vector3 = caller._way_in(spot, spot.normalized(), away).origin
					took.append(Time.get_ticks_usec() - t0)
					if _inside(cs, from, spot) > 0:
						n0 += 1
					if (from - spot).slide(spot.normalized()).length() < 1.0:
						above += 1
		all += spots
		was += w0
		now += n0
		print("[land] town %d: %d calls, the straight line runs through something solid in %d, the way it takes now in %d" % [i, spots, w0, n0])
	print("[land] towns together: %d calls, before %d, now %d, straight down %d" % [all, was, now, above])
	if not took.is_empty():
		took.sort()
		print("[land] one look for a way in: middle %.2f ms, slowest %.2f ms (%d looks)" % [took[took.size() / 2] / 1000.0, took[-1] / 1000.0, took.size()])

func _snow(cs, so, patch) -> void:
	var sm = so.sites.sm
	var caller = so.sites.get_node("SledCall")
	for i in 2:
		var pad: Transform3D = sm.pad_xf(i)
		patch.place_on_sphere(so.globe.terrain.ground(pad.origin.normalized()), -pad.basis.z)
		for k in 60:
			await _secs(0.5)
			if sm.prefab(i) != null and sm.prefab(i).is_built:
				break
		await _secs(2.0)
		pad = sm.pad_xf(i)
		var reach = load("res://planet/sites/target_reach.gd").for_world(cs, true, patch)
		var best := 0.0
		var top := Vector3.ZERO
		for k in 36:
			for r in range(14, 42, 2):
				var d: Vector3 = (pad.origin + (pad.basis.x * cos(TAU * k / 36.0) + pad.basis.z * sin(TAU * k / 36.0)) * r).normalized()
				var h: float = reach._own_h(d, 60.0)
				if h <= best or h > 4.0 or reach.why_ground(d) != "":
					continue
				reach._own_top = h + 1.0
				if reach._why_own(d) == "":
					best = h
					top = so.globe.terrain.ground(d) + d * h
		reach._own_top = 0.0
		if best <= 0.0:
			print("[land] snow %d: none found" % i)
			continue
		var u := top.normalized()
		var from_below := PhysicsRayQueryParameters3D.create(top - u * (best - 0.2), top + u * 0.5, 1)
		from_below.hit_back_faces = false
		var seen: Dictionary = cs.get_world_3d().direct_space_state.intersect_ray(from_below)
		patch.place_on_sphere(top, pad.basis.x, true)
		await _secs(1.0)
		so.sites.sled.global_position = so.globe.terrain.ground((top + pad.basis.x * 150.0).normalized())
		caller._wait = 0.0
		var ok: bool = caller.call_to_lumi()
		await _secs(4.0)
		var at: Vector3 = so.sites.sled.global_position
		print("[land] snow %d: %.2f m deep, a look from below that leaves out back faces meets %s; Lumi %.2f m up; called %s: sled %.1f m from Lumi, %.2f m up, %.2f m over the snow, prompt '%s'" % [
			i, best, "nothing" if seen.is_empty() else str(seen["collider"]), _alt(so, patch.global_position), ok, at.distance_to(patch.global_position), _alt(so, at), _alt(so, at) - reach._own_h(at.normalized(), 60.0), so.sites.sled.prompt()])

func _decks(cs, so, patch) -> void:
	var sm = so.sites.sm
	var caller = so.sites.get_node("SledCall")
	var sled = so.sites.sled
	var reach_of = load("res://planet/sites/target_reach.gd")
	for i in sm.sites.size():
		var pad: Transform3D = sm.pad_xf(i)
		patch.place_on_sphere(so.globe.terrain.ground(pad.origin.normalized()), -pad.basis.z)
		for k in 60:
			await _secs(0.5)
			if sm.prefab(i) != null and sm.prefab(i).is_built:
				break
		await _secs(2.0)
		pad = sm.pad_xf(i)
		for side in [3.0, 30.0]:
			var at: Vector3 = pad.origin + pad.basis.z * side
			patch.place_on_sphere(so.globe.terrain.ground(at.normalized()), -pad.basis.z)
			await _secs(1.0)
			sled.global_position = so.globe.terrain.ground((at + pad.basis.x * 150.0).normalized())
			caller._wait = 0.0
			var reach = reach_of.for_world(cs, true, patch)
			var want: Vector3 = patch.global_position + patch.global_basis.x * 2.6
			var spot: Vector3 = reach.open_spot(want)
			var ok: bool = caller.call_to_lumi()
			await _secs(3.2)
			print("[land] base %d (%s), %.0f m from the berth's middle: Lumi %.2f m over the ground, water there %s, search gives %.1f m away at %.2f m ('%s'); called %s: sled %.1f m from Lumi, %.2f m over the ground, in something solid %s, over water %s, prompt '%s'" % [
				i, sm.prefab(i).site_id if sm.prefab(i) else "?", side, _alt(so, patch.global_position), patch._water_at(patch.global_position), spot.distance_to(patch.global_position), _alt(so, spot), reach.why(want.normalized()),
				ok, sled.global_position.distance_to(patch.global_position), _alt(so, sled.global_position), _hits(cs, sled.global_position + sled.global_position.normalized() * 0.5, 0.3), patch._water_at(sled.global_position), sled.prompt()])
