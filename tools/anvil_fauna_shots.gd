extends RefCounted
## Dev: pictures of Anvil's animals as they come by the game's own rules (nothing is put down for the frame).
## Attached by fauna/planets/anvil_life.gd in a rendered run:
##   --anvil-fauna-shots=PREFIX --anvil-fauna-list="goat:anvil_goat:0.5:16,bats:works_bat:0.85:14:30"
##   each: name : species : local time of day : Lumi's distance (m) [: frames for a clip]
##         (night animals want 0.8 to 0.95 or 0 to 0.2; a name that begins with "tumble": the jackdaws' flight;
##         slag_toad: Lumi is first put by the nearest pond and the ground there is cleaned)
##   --anvil-fauna-start=S   wall seconds before the first (the world settles)
##   --anvil-fauna-hub=N     flies to base N first (4 Slagback: the goats' terraces) and cleans round it
##   --anvil-fauna-level=L   that base's own build level first (its lamps light from 2)
## Writes PREFIX_<name>_play.png (the play camera behind Lumi, turned to the animal), _close.png (a long
## lens on it) and _b<k>.png; prints a [shots] line each. Use with --fixed-fps 10 --no-hud --no-banner and
##   --fresh --orbit --orbit-planet=anvil --no-intro --life-clean=8,5 --life-grown --fauna-lakes --fauna-planet=0.5

const WAIT_FRAMES: int = 700  # for an animal to come: 70 s of game time at --fixed-fps 10


static func run(fa: Fauna) -> void:
	var tree: SceneTree = fa.get_tree()
	if tree.root.has_meta("anvil_fauna_shots"):
		return  # (another base has a Fauna of its own, which asks again)
	tree.root.set_meta("anvil_fauna_shots", true)
	var world: Node = fa.world
	var prefix: String = DevHooks.get_s("anvil-fauna-shots", "/tmp/s")
	GameState.flags["core_beats"] = range(0, 101)  # no story film over the pictures
	await DevHooks.wait_wall(DevHooks.get_f("anvil-fauna-start", 200.0))
	tree.root.disable_3d = true  # the flight and the wait need no picture: minutes faster without a graphics card
	var patch: Patch = world.get("patch")
	var sites: OrbitSites = OrbitSites.of(world)
	var hub: int = int(DevHooks.get_f("anvil-fauna-hub", 0.0))
	if hub > 0 and not await _fly(tree, sites, hub):
		print("[shots] base %d: no flight there" % hub)
		tree.quit(1)
		return
	tree.root.disable_3d = true  # (the flight switches it on)
	if DevHooks.has("anvil-fauna-level"):
		sites.sm.set_level(hub, int(DevHooks.get_f("anvil-fauna-level", 3.0)))
		await FaunaTour._frames(tree, 100)
	if hub > 0:
		LifeDev._clean_one(sites.so, "16,5")  # this base is wide: its yard alone reaches 50 m
		await FaunaTour._frames(tree, 60)
	fa = world.get("fauna")
	fa._hide_hud()
	var cam: SphereCam = FaunaTour._find_cam(tree.root)
	var lens := Camera3D.new()
	lens.top_level = true
	lens.near = 0.05
	world.add_child(lens)
	var home: Vector3 = patch.global_position
	var was: float = -1.0
	for item: String in DevHooks.get_s("anvil-fauna-list", "").split(",", false):
		var q: PackedStringArray = item.split(":")
		var tod: float = float(q[2])
		tree.root.disable_3d = true  # nothing to look at while they come
		if patch.global_position.distance_to(home) > 12.0:  # the last one led away from the base and its lamps
			patch.place_on_sphere(home, patch.global_basis.z)
		if q[1] == "slag_toad":
			_to_water(fa, patch)
			LifeDev._clean_one(sites.so, "5,5")
		if tod != was:
			was = tod
			var sky: SkyDirector = world.get("sky_director")
			sky.time_of_day = tod
			sky.spin = sky.phase_for(tod, patch.global_position)
			sky.frozen = true
		await FaunaTour._frames(tree, 20)
		var a: Fauna.Animal = null
		for k: int in WAIT_FRAMES:  # till one is there
			a = _pick(fa, q[1])
			if a:
				break
			await tree.process_frame
		if a == null:
			print("[shots] %s: none here (night %.2f) %s" % [q[0], fa._night, str(fa.census())])
			continue
		if q[0].begins_with("tumble"):  # the flock's next flight, now
			a.base = 0.0
			await FaunaTour._frames(tree, 25)
		tree.root.disable_3d = false
		var at: Vector3 = _stand(fa, a, float(q[3]))
		var wp: Vector3 = fa._w(at)
		var up: Vector3 = wp.normalized()
		var aim: Vector3 = _aim(fa, a)
		var fwd: Vector3 = aim - wp
		fwd = (fwd - up * fwd.dot(up)).normalized()
		patch.place_on_sphere(wp, fwd)
		cam.distance = 6.2
		cam.pitch = clampf(atan2((aim - wp).dot(up) - 1.5, maxf(aim.distance_to(wp), 1.0) + 5.0) - 0.1, -0.35, 0.6)
		cam.reset_frame(fwd)
		cam.snap()
		(cam.get("camera") as Camera3D).current = true
		await FaunaTour._frames(tree, 6)
		print("[shots] %s: %s %s, night %.2f, %.1f m from Lumi, %.1f m up, %s; %s" % [q[0], Fauna.St.keys()[a.state], a.act, fa._night, a.pos.distance_to(fa._lumi_pos), a.pos.y - fa._ground_y(a.pos), FaunaTour._inside(fa, a), str(fa.census())])
		DevHooks.save_viewport("%s_%s_play.png" % [prefix, q[0]])
		for b: int in (int(q[4]) if q.size() > 4 else 0):
			await FaunaTour._frames(tree, 1)
			DevHooks.save_viewport("%s_%s_b%02d.png" % [prefix, q[0], b])
		var size: float = maxf(fa._body_size(a), 0.3) if a.kind != "swarm" else 0.5
		aim = _aim(fa, a) + up * size * (0.45 if a.kind != "swarm" else 0.0)
		var eye: Vector3 = Vector3.ZERO
		for k: int in 12:  # a side it can be seen from
			var ang: float = 0.7 + k * TAU / 12.0
			eye = aim + (fa.global_basis.orthonormalized() * Vector3(sin(a.yaw + ang + PI), 0.22, cos(a.yaw + ang + PI)).normalized()) * maxf(size * 5.0, 6.5)
			if fa._ground_y(fa._l(eye)) < fa._l(eye).y - 0.2 and _sees(fa, eye, aim):
				break
		lens.global_transform = Transform3D(Basis.looking_at(aim - eye, up), eye)
		lens.fov = clampf(rad_to_deg(2.0 * atan(size * 0.85 / eye.distance_to(aim))), 2.0, 40.0)
		lens.current = true
		await FaunaTour._frames(tree, 2)
		aim = _aim(fa, a) + up * size * (0.45 if a.kind != "swarm" else 0.0)
		lens.global_transform = Transform3D(Basis.looking_at(aim - eye, up), eye)
		await FaunaTour._frames(tree, 1)
		DevHooks.save_viewport("%s_%s_close.png" % [prefix, q[0]])
		(cam.get("camera") as Camera3D).current = true
	tree.quit()


## A rocket hop to base i, as anvil_tour.gd makes it. False: it was refused, or the base never stood.
static func _fly(tree: SceneTree, sites: OrbitSites, i: int) -> bool:
	while Loader.active:
		await tree.process_frame
	if not DevHooks.has("rocket-tier"):
		DevHooks.args["rocket-tier"] = str(RocketTiers.max_tier())
	DevHooks.args["hop-skip"] = "1"
	if not await sites.hop_to(i):
		return false
	var t0: int = Time.get_ticks_msec()
	while sites.sm.prefab(i) == null or not sites.sm.prefab(i).is_built:
		if Time.get_ticks_msec() - t0 > 240000:
			return false
		await tree.process_frame
	await FaunaTour._frames(tree, 60)
	return true


## Puts Lumi on dry ground by the nearest pond of this base's land.
static func _to_water(fa: Fauna, patch: Patch) -> void:
	var f: HexField = fa.world.field
	var best: Vector3 = Vector3.INF
	for h: int in fa.frame_cells:
		if f.is_water(h) and (best == Vector3.INF or fa._hex_c(h).distance_to(fa._lumi_pos) < best.distance_to(fa._lumi_pos)):
			best = fa._hex_c(h)
	if best == Vector3.INF:
		print("[shots] no pond on this base's land")
		return
	for r: float in [8.0, 12.0, 16.0, 22.0]:
		for k: int in 16:
			var p: Vector3 = best + Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * r
			if f.is_water(fa._hex_at(p)) or fa._props_blocked(p, 0.6):
				continue
			p.y = fa._ground_y(p)
			var wp: Vector3 = fa._w(p)
			var to: Vector3 = fa._w(best) - wp
			patch.place_on_sphere(wp, (to - wp.normalized() * to.dot(wp.normalized())).normalized())
			return


static func _pick(fa: Fauna, sid: String) -> Fauna.Animal:
	var best: Fauna.Animal = null
	for a: Fauna.Animal in fa.animals:
		if a.sp == sid and a.state != Fauna.St.LEAVE and a.fade > 0.9 and (best == null or (a.pos.distance_to(fa._lumi_pos) + (0.0 if a.key.ends_with("|0") else 30.0) < best.pos.distance_to(fa._lumi_pos) + (0.0 if best.key.ends_with("|0") else 30.0))):
			best = a
	return best


static func _aim(fa: Fauna, a: Fauna.Animal) -> Vector3:
	if a.sp == "works_bat":
		var t: float = fa.age - a.base
		var p: Vector3 = AnvilFauna.bat_at(a, 0, t)
		return fa._w(p if p != Vector3.INF else a.target)
	if a.sp == "lantern_moth":
		return fa._w(AnvilFauna.moth_at(a, 0, fa.age))
	return fa._w(a.pos)


static func _sees(fa: Fauna, eye: Vector3, aim: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(eye, aim.lerp(eye, 0.06), 0xFFFFFFFF)
	return fa.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Open ground that far from it from where the play camera would see it.
static func _stand(fa: Fauna, a: Fauna.Animal, gap: float) -> Vector3:
	var aim: Vector3 = _aim(fa, a)
	var c: Vector3 = fa._l(aim)
	var best: Vector3 = c + Vector3(0, 0, gap)
	for k: int in 32:
		var p: Vector3 = c + Vector3(cos(TAU * k / 32.0 + a.yaw), 0, sin(TAU * k / 32.0 + a.yaw)) * gap
		p.y = fa._ground_y(p)
		if fa.world.field.is_water(fa._hex_at(p)) or fa._props_blocked(p, 0.6) or not fa._phys_clear(p, 0.6):
			continue
		var back: Vector3 = (p - c) * Vector3(1, 0, 1)
		if _sees(fa, fa._w(p + back.normalized() * 5.5 + Vector3(0, 2.4, 0)), aim) and _sees(fa, fa._w(p + Vector3(0, 1.0, 0)), aim):
			return p
		best = p
	best.y = fa._ground_y(best)
	return best
