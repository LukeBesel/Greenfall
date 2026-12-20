extends Node
## [O224] Dismounting before a town has finished streaming in. Real game (--fresh --orbit, Verdance):
## Lumi rides the production hover-sled (tier 3, boost) at a far hub that is not built yet
## (SiteManager builds a hub only within BUILD_R 420 m and over several frames). He dismounts
## (production HoverSled.dismount()) at a spot inside the town before or while its buildings appear,
## then the town finishes. Checks whether the parked sled is now inside a solid (WORLD|PROP),
## whether Lumi can get back within HoverSled.REACH (the ride prompt shows) by walking at it from 8
## headings, and what Continue would do (OrbitSites._setup re-parks at the home pad).
## --o224-n=K samples per hub (offsets from the hub centre), --o224-seed=S.

var so: Node
var w: Node
var p: Patch
var sled: HoverSled
var inp: FeelProbe.FeelInput
var sm: SiteManager
var rng := RandomNumberGenerator.new()
var nper: int = 4
var R: float
var mode: String = "stream"


func start() -> void:
	rng.seed = 224
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o224-n="):
			nper = int(a.split("=")[1])
		elif a.begins_with("--o224-mode="):
			mode = a.split("=")[1]
		elif a.begins_with("--o224-seed="):
			rng.seed = int(a.split("=")[1])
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
	if so == null or w == null:
		print("[o224] FAIL world did not come up")
		get_tree().quit(1)
		return
	await _ticks(240)
	p = w.get("patch")
	sled = so.get("sites").sled
	sm = so.get("sites").sm
	R = so.get("globe").get("grid").radius_m
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	p.input = inp
	GameState.upgrades[HoverSled.UPGRADE_ID] = 3
	var rows: Array = []
	for i: int in range(1, sm.sites.size()):
		for k: int in nper:
			var r: Dictionary = await _sample(i, k)
			if mode == "level":
				sm.set_level(i, 1)
				sm.set_built(i, false)
			rows.append(r)
			print("[o224] " + JSON.stringify(r))
	var embedded: int = 0
	var unreachable: int = 0
	var pending: int = 0
	for r: Dictionary in rows:
		embedded += 1 if int(r["embedded"]) > 0 else 0
		unreachable += 0 if bool(r["reached"]) else 1
		pending += 1 if not bool(r["built_at_dismount"]) else 0
	print("[o224-sum] samples %d, dismounted before the town was built %d, sled inside a solid after %d, sled out of reach (8 approaches x 6 s) %d" % [rows.size(), pending, embedded, unreachable])
	get_tree().quit(0)


func _embedded(pos: Vector3) -> int:
	var cs: CollisionShape3D = p._shape
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.collision_mask = PhysLayers.SOLID
	q.exclude = [p.get_rid()]
	var u: Vector3 = pos.normalized()
	q.transform = Transform3D(SphereMath.basis_from_up_fwd(u, p.forward()), pos + u * cs.position.y)
	var n: int = 0
	for hit: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var co: Object = hit.get("collider")
		if not (co is Node and (co as Node).is_in_group("ground")):
			n += 1
	return n


## Away (past FREE_R so the hub is freed), mount, place 520 m out, ride in at boost to a spot
## `off` metres from the hub centre, dismount on arrival, then let the town finish.
func _sample(i: int, k: int) -> Dictionary:
	var c: Vector3 = (sm.sites[i]["transform"] as Transform3D).origin
	var u: Vector3 = c.normalized()
	var fr: Basis = SphereGrid.frame(u)
	var a: float = rng.randf() * TAU
	var off: float = rng.randf_range(0.0, 45.0)
	var spot_dir: Vector3 = (u * R + (fr.x * cos(a) + fr.z * sin(a)) * off).normalized()
	var spot: Vector3 = so.get("globe").terrain.ground(spot_dir)
	var b: float = rng.randf() * TAU
	var from_dir: Vector3 = (u * R + (fr.x * cos(b) + fr.z * sin(b)) * 520.0).normalized()
	if sled.mounted:
		sled.dismount()
	# Go far first so this hub is freed (FREE_R 650 m) and streams in afresh.
	var far_dir: Vector3 = (u * R + (fr.x * cos(b) + fr.z * sin(b)) * 900.0).normalized()
	p.place_on_sphere(so.get("globe").terrain.ground(far_dir), -fr.z)
	for t: int in 120:
		await get_tree().physics_frame
		if sm.prefabs[i] == null:
			break
	var start: Vector3 = so.get("globe").terrain.ground(from_dir)
	var us: Vector3 = start.normalized()
	var t0: float = 0.0
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var arrived: bool = false
	if mode == "stream":
		# Fixture: arrive at the spot as the hub starts streaming (a ride beats the build only at
		# the town edge), mounted, and get off at once.
		start = spot
		us = spot.normalized()
		var fw: Vector3 = (fr.x * cos(b) + fr.z * sin(b))
		p.place_on_sphere(spot, (fw - us * fw.dot(us)).normalized())
		arrived = true
	else:
		p.place_on_sphere(start, (spot - us * spot.dot(us)).normalized())
	sled.global_position = p.global_position
	sled.mount()
	await _ticks(5)
	if mode == "level":
		# Ride in normally (the town is built by then), park, then the hub levels up to 5.
		pass
	while t0 < 40.0 and not arrived:
		var pos: Vector3 = p.global_position
		var up: Vector3 = pos.normalized()
		if up.angle_to(spot.normalized()) * R < 4.0:
			arrived = true
			break
		var to: Vector3 = spot - pos
		inp.stick = (to - up * to.dot(up)).normalized()
		inp.boost = true
		await get_tree().physics_frame
		t0 += dt
	inp.stick = Vector3.ZERO
	inp.boost = false
	var pf: SitePrefab = sm.prefabs[i] as SitePrefab
	var built_at: bool = pf != null and pf.is_built
	var lumi_at: Vector3 = p.global_position
	sled.dismount()
	var sled_at: Vector3 = sled.global_position
	var emb0: int = _embedded(sled_at)
	var lv0: int = int(sm.levels[i])
	if mode == "level":
		# The hub wakes and grows while the sled is parked: production SiteManager.set_built + set_level.
		await _ticks(30)
		sm.set_built(i, true)
		sm.set_level(i, 5)
	# Let the town finish.
	var wait: float = 0.0
	while wait < 20.0:
		await get_tree().physics_frame
		wait += dt
		pf = sm.prefabs[i] as SitePrefab
		if pf != null and pf.is_built and wait > 2.0:
			break
	await _ticks(60)
	var emb_old: int = _embedded(sled_at)
	var moved: float = sled.global_position.distance_to(sled_at)
	sled_at = sled.global_position  # where the sled is now (a fix may have moved it)
	var emb1: int = _embedded(sled_at)
	var kb: bool = false
	var ko: Variant = so.get("sites").get("keep_out") if so.get("sites").get("keep_out") != null else null
	# Walk at the sled from 8 headings, 6 s each, from 12 m out; reached = the ride prompt showed.
	var reached: bool = sled.prompt() != ""
	var best: float = p.global_position.distance_to(sled_at)
	if not reached:
		for h: int in 8:
			var ang: float = TAU * h / 8.0
			var su: Vector3 = sled_at.normalized()
			var f2: Basis = SphereGrid.frame(su)
			var st: Vector3 = so.get("globe").terrain.ground((su * R + (f2.x * cos(ang) + f2.z * sin(ang)) * 12.0).normalized())
			p.place_on_sphere(st, (sled_at - st).normalized())
			await _ticks(10)
			var tt: float = 0.0
			while tt < 6.0:
				var pos2: Vector3 = p.global_position
				var u2: Vector3 = pos2.normalized()
				var to2: Vector3 = sled_at - pos2
				inp.stick = (to2 - u2 * to2.dot(u2)).normalized()
				await get_tree().physics_frame
				tt += dt
				best = minf(best, p.global_position.distance_to(sled_at))
				if sled.prompt() != "":
					reached = true
					break
			inp.stick = Vector3.ZERO
			if reached:
				break
	return {"hub": i, "k": k, "off_m": snappedf(off, 0.1), "arrived": arrived, "ride_s": snappedf(t0, 0.1), "built_at_dismount": built_at,
		"lumi_embedded_at_dismount": _embedded(lumi_at), "embedded_at_dismount": emb0, "embedded": emb1, "reached": reached,
		"closest_m": snappedf(best, 0.1), "built_after": pf != null and pf.is_built, "spot_buried": emb_old, "sled_moved_m": snappedf(moved, 0.1), "mode": mode, "level": [lv0, int(sm.levels[i])]}
