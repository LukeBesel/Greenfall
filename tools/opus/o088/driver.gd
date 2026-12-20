extends Node
## [O088] Dismount clearance sweep on the real game (boot.tscn, --fresh --orbit, real Verdance
## seed, real Bellford bridge, real town colliders). Calls the production HoverSled.mount() /
## dismount(), Patch.place_on_sphere(), the real SphereMotor ticks, Patch._is_shut() /
## _rescue() and TargetReach.shut_in(). Nothing is saved (--fresh, isolated XDG dirs).
##
## Run (headless, isolated XDG dirs):
##   godot --headless --path . -s res://tools/opus/o088/sweep.gd -- --fresh --orbit --no-intro \
##     --orbit-sled=1 --o088-seed=88 --o088-n=40
## Prints "[o088] {json}" per sample and "[o088-sum] ..." lines; exit 0.
## Extra flags: --o088-fix (apply the proposed clearance search in systems/opus/o088 before each
## dismount instead of the production side step), --o088-only=kind[,kind].

const Fix := preload("res://systems/opus/o088/dismount_clearance.gd")

var so: SliceOrbit
var w: Node
var p: Patch
var sled: HoverSled
var reach: TargetReach
var junk: Node
var rng := RandomNumberGenerator.new()
var inp: FeelProbe.FeelInput
var rows: Array[Dictionary] = []
var fix: bool = false
var only: PackedStringArray = []
var nper: int = 40
var home := Vector3.ZERO


func start() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o088-seed="):
			rng.seed = int(a.split("=")[1])
		elif a.begins_with("--o088-n="):
			nper = int(a.split("=")[1])
		elif a == "--o088-fix":
			fix = true
		elif a.begins_with("--o088-only="):
			only = a.split("=")[1].split(",")
	_run.call_deferred()


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _run() -> void:
	var t0: int = Time.get_ticks_msec()
	for k: int in 2400:
		await get_tree().create_timer(0.25).timeout
		if so == null:
			so = _find_so(get_tree().root)
		if so != null and so.w != null:
			w = so.w
			if not bool(w.get("building")) and w.get("patch") != null and so.sites != null and w.get("hud") != null:
				break
	if so == null or w == null or so.sites == null:
		print("[o088] FAIL world did not come up")
		get_tree().quit(1)
		return
	await _ticks(240)
	p = w.get("patch")
	sled = so.sites.sled
	home = p.global_position
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	p.input = inp
	reach = TargetReach.for_world(w, true, p)
	junk = p._junk_node()
	print("[o088] world up in %d ms, home %s, sled tier %d, bellford %s, fix %s" % [Time.get_ticks_msec() - t0, str(home.snapped(Vector3.ONE * 0.1)), HoverSled.owned_tier(), str(Bellford.active()), str(fix)])
	for kind: String in ["random", "wall", "water", "steep", "rail_fixed", "rail_broken", "gap_broken", "island", "pen", "fence_ride", "deck_walk", "fence_scan"]:
		if not only.is_empty() and not only.has(kind):
			continue
		await call("_kind_" + kind)
	_summary()
	get_tree().quit(0)


# --- One sample ---------------------------------------------------------------------------------

func _up(at: Vector3) -> Vector3:
	return at.normalized()


func _ground(d: Vector3) -> Vector3:
	return so.globe.terrain.ground(d.normalized())


## Mounted at `at` with Lumi's right (basis.x, dismount's side) along `side` (tangent), settle,
## dismount, settle, measure. Returns the row.
func _sample(kind: String, at: Vector3, side: Vector3, extra: Dictionary = {}) -> Dictionary:
	inp.stick = Vector3.ZERO
	if not sled.mounted:
		sled.mount()
	var u: Vector3 = _up(at)
	side = (side - u * side.dot(u)).normalized()
	# basis_from_up_fwd: x = right. Pick fwd so that basis.x == side.
	var fwd: Vector3 = u.cross(side).normalized()
	p.place_on_sphere(_ground(u), fwd)
	if p.global_basis.x.dot(side) < 0.0:
		p.place_on_sphere(_ground(u), -fwd)
	await _ticks(12)
	var u0: Vector3 = p.up()
	var pos0: Vector3 = p.global_position
	var foot0: float = (pos0 - so.globe.terrain.ground(u0)).dot(u0) - p.sphere_motor.ride_height  # >0: on a deck / prop
	var side0: Vector3 = p.global_basis.x
	var intended: Vector3 = pos0 + side0 * 1.6
	if fix:
		Fix.dismount(sled)
	else:
		sled.dismount()
	var pos_after: Vector3 = p.global_position
	await _ticks(60)
	var pos1: Vector3 = p.global_position
	var u1: Vector3 = p.up()
	var foot1: float = (pos1 - so.globe.terrain.ground(u1)).dot(u1) - p.sphere_motor.ride_height
	var r: Dictionary = {"kind": kind, "at": _fmt(pos0), "foot0": snappedf(foot0, 0.01), "foot1": snappedf(foot1, 0.01),
		"drift": snappedf(_tan(pos1 - pos_after, u1).length(), 0.01),
		"drop": snappedf((pos0 - u0 * (p.sphere_motor.ride_height + HoverSled.RIDE_LIFT)).length() - (pos1 - u1 * p.sphere_motor.ride_height).length(), 0.01)}
	r["crossed"] = _crossed(pos0 - u0 * HoverSled.RIDE_LIFT, pos_after)
	r["embedded0"] = _embedded(pos_after)
	r["embedded"] = _embedded(pos1)
	r["water"] = p._water_at(pos1)
	r["building"] = reach.keep_out != null and reach.keep_out.in_building(u1)
	r["shut"] = reach.shut_in(pos1, junk, p.can_hover_water())
	r["remount"] = sled.prompt() != ""
	r["sled_water"] = p._water_at(sled.global_position)
	r["grounded"] = p.sphere_motor.grounded
	r.merge(extra)
	# The production safety net, as the game would run it after 6 s of trying to move.
	# Only when the game's own gate (_is_shut) says so; the 6 s input timer is skipped.
	if r["shut"]:
		r["is_shut"] = p._is_shut()
	if r.get("is_shut", false):
		var before: Vector3 = p.global_position
		if fix:
			Fix.rescue_with_sled(p, sled)
		else:
			p._rescue()
		await _ticks(10)
		r["rescue_m"] = snappedf(before.distance_to(p.global_position), 0.1)
		r["remount_after_rescue"] = sled.prompt() != ""
		r["sled_open"] = not reach.shut_in(sled.global_position, junk, false)
		if not r["remount_after_rescue"]:
			r["sled_dist"] = snappedf(sled.global_position.distance_to(p.global_position), 0.1)
			r["walk_back"] = await _walk_to_sled(8.0)
	elif not r["remount"]:
		r["walk_back"] = await _walk_to_sled(12.0)
	rows.append(r)
	print("[o088] " + JSON.stringify(r))
	return r


## On foot, stick straight at the parked sled for up to `secs`: true once it offers the ride.
func _walk_to_sled(secs: float) -> bool:
	var n: int = int(secs * Engine.physics_ticks_per_second)
	for k: int in n:
		if sled.prompt() != "":
			inp.stick = Vector3.ZERO
			return true
		var u: Vector3 = p.up()
		inp.stick = _tan(sled.global_position - p.global_position, u).normalized()
		await get_tree().physics_frame
	inp.stick = Vector3.ZERO
	return sled.prompt() != ""


func _tan(v: Vector3, u: Vector3) -> Vector3:
	return v - u * v.dot(u)


func _fmt(v: Vector3) -> String:
	return "%.1f,%.1f,%.1f" % [v.x, v.y, v.z]


func _not_ground(hit: Dictionary) -> bool:
	var co: Object = hit.get("collider")
	return not (co is Node and (co as Node).is_in_group("ground"))


## A solid (not the ground) between the mounted body and where dismount put him, at body height.
func _crossed(a: Vector3, b: Vector3) -> bool:
	var space := p.get_world_3d().direct_space_state
	for h: float in [0.35, 0.75]:
		var ex: Array[RID] = [p.get_rid()]
		for i: int in 6:
			var q := PhysicsRayQueryParameters3D.create(a + _up(a) * h, b + _up(b) * h, PhysLayers.SOLID, ex)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			if _not_ground(hit):
				return true
			ex.append(hit["rid"])
	return false


## Solids (not the ground) overlapping Lumi's own collision cylinder at `pos`.
func _embedded(pos: Vector3) -> int:
	var cs: CollisionShape3D = p._shape
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.collision_mask = PhysLayers.SOLID
	q.exclude = [p.get_rid()]
	q.transform = Transform3D(SphereMath.basis_from_up_fwd(_up(pos), p.forward()), pos + _up(pos) * cs.position.y)
	var n: int = 0
	for hit: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if _not_ground(hit):
			n += 1
	return n


func _rand_dir(u: Vector3) -> Vector3:
	var f: Basis = SphereGrid.frame(u)
	var a: float = rng.randf() * TAU
	return f.x * cos(a) + f.z * sin(a)


func _disc(center: Vector3, r_m: float) -> Vector3:
	var u: Vector3 = _up(center)
	var d: Vector3 = _rand_dir(u) * sqrt(rng.randf()) * r_m
	return _ground((center + d).normalized())


# --- Kinds --------------------------------------------------------------------------------------

func _kind_random() -> void:
	for i: int in nper:
		var at: Vector3 = _disc(home, 220.0)
		await _sample("random", at, _rand_dir(_up(at)))


## Beside a solid: a body-height ray toward it hits within 0.2-1.6 m; Lumi's side faces it.
func _kind_wall() -> void:
	var got: int = 0
	var space := p.get_world_3d().direct_space_state
	for tries: int in nper * 60:
		if got >= nper:
			break
		var at: Vector3 = _disc(home, 220.0)
		var u: Vector3 = _up(at)
		if reach.why_ground(u) != "":
			continue
		var c: Vector3 = at + u * 0.7
		for k: int in 12:
			var d: Vector3 = _rand_dir(u)
			var q := PhysicsRayQueryParameters3D.create(c, c + d * 1.6, PhysLayers.SOLID, [p.get_rid()])
			var hit := space.intersect_ray(q)
			if hit.is_empty() or not _not_ground(hit):
				continue
			var dist: float = c.distance_to(hit["position"])
			if dist < 0.55 or reach._solid(u):
				continue
			var co: Object = hit["collider"]
			var layer: int = (co as CollisionObject3D).collision_layer if co is CollisionObject3D else 0
			await _sample("wall", at, d, {"wall_m": snappedf(dist, 0.01), "layer": layer, "collider": str((co as Node).name) if co is Node else "?"})
			got += 1
			break


## Land within 1.6 m of water with the side toward it, plus points over water (mounted hovers).
func _kind_water() -> void:
	var got: int = 0
	for tries: int in nper * 200:
		if got >= nper:
			break
		var at: Vector3 = _disc(home, 900.0)
		var u: Vector3 = _up(at)
		var d: Vector3 = _rand_dir(u)
		var here_w: bool = p._water_at(at)
		var there_w: bool = p._water_at(_ground((at + d * 1.6).normalized()))
		if here_w == there_w:
			continue
		await _sample("water", at, d, {"from_water": here_w})
		got += 1


func _kind_steep() -> void:
	var got: int = 0
	for tries: int in nper * 200:
		if got >= nper:
			break
		var at: Vector3 = _disc(home, 900.0)
		var u: Vector3 = _up(at)
		if p._water_at(at) or not reach._steep(u):
			continue
		await _sample("steep", at, _rand_dir(u))
		got += 1


func _bridge_rows(kind: String, fixed: bool, gap_only: bool) -> void:
	if not Bellford.active():
		print("[o088] %s skipped: no Bellford" % kind)
		return
	var br: BellfordBridge = Bellford.inst.bridge
	var was: bool = Bellford.bridge_fixed()
	GameState.flags[Bellford.FLAG_FIXED] = fixed
	br.set_fixed(fixed, false)
	await _ticks(4)
	var gap: Vector2 = br._gap()
	for i: int in nper:
		var x: float
		if gap_only:
			x = rng.randf_range(gap.x + 0.5, gap.y - 0.5)
		else:
			x = rng.randf_range(0.5, br.length - 0.5)
			if not fixed and x > gap.x - 0.5 and x < gap.y + 0.5:
				x = rng.randf_range(0.5, gap.x - 0.8) if rng.randf() < 0.5 else rng.randf_range(gap.y + 0.8, br.length - 0.5)
		var zs: float = -1.0 if rng.randf() < 0.5 else 1.0
		var inset: float = rng.randf_range(0.6, 2.2)
		var z: float = zs * (br.width * 0.5 - inset)
		if gap_only:
			z = rng.randf_range(-br.width * 0.5, br.width * 0.5)
		var at: Vector3 = br.global_transform * Vector3(x, 0, z)
		var side: Vector3 = br.global_basis.z * zs
		await _sample(kind, at, side, {"x": snappedf(x, 0.1), "z": snappedf(z, 0.1), "inset": snappedf(inset, 0.01)})
	GameState.flags[Bellford.FLAG_FIXED] = was
	br.set_fixed(was, false)


func _kind_rail_fixed() -> void:
	await _bridge_rows("rail_fixed", true, false)


func _kind_rail_broken() -> void:
	await _bridge_rows("rail_broken", false, false)


func _kind_gap_broken() -> void:
	await _bridge_rows("gap_broken", false, true)


## Dry pockets ringed by water (islands) within 2 km of home, by flooding the real grid.
func _kind_island() -> void:
	var g: SphereGrid = so.globe.grid
	var field: SphereField = w.get("field")
	var hc: int = g.cell_at(home.normalized())
	var seen: Dictionary = {}
	var islands: Array = []
	for c: int in g.cell_count():
		if seen.has(c) or field.is_water(c) or g.center(c).normalized().distance_to(home.normalized()) * so.globe.terrain.R > 2000.0:
			continue
		var comp: Array[int] = []
		var st: Array[int] = [c]
		seen[c] = true
		var touches_home := false
		while not st.is_empty() and comp.size() < 400:
			var a: int = st.pop_back()
			comp.append(a)
			if a == hc:
				touches_home = true
			for b: int in g.neighbors(a):
				if not seen.has(b) and not field.is_water(b):
					seen[b] = true
					st.append(b)
		if st.is_empty() and not touches_home and comp.size() < 400:
			islands.append(comp)
	islands.sort_custom(func(a: Array, b: Array) -> bool: return a.size() < b.size())
	print("[o088] islands within 2 km: %d (sizes %s)" % [islands.size(), str(islands.map(func(a: Array) -> int: return a.size()).slice(0, 20))])
	var n: int = 0
	for comp: Array in islands:
		if n >= nper:
			break
		var at: Vector3 = _ground(g.center(int(comp[0])).normalized())
		await _sample("island", at, _rand_dir(_up(at)), {"cells": comp.size()})
		n += 1


## Boxed-in vehicle: a fixture pen of four PROP walls (1.2 m tall) round a mounted Lumi on real
## dry ground, interior half-width h. Mounted, no rescue applies; dismount, then the pocket
## rescue (production _is_shut / _rescue).
func _kind_pen() -> void:
	for h: float in [0.9, 1.3, 1.7, 2.2, 3.0]:
		for i: int in maxi(2, nper / 8):
			var at: Vector3
			for t: int in 200:
				at = _disc(home, 220.0)
				if reach.is_free(_up(at)) and not reach._steep(_up(at)):
					break
			var pen := _pen(at, h)
			await _ticks(2)
			var r: Dictionary = await _sample("pen", at, _rand_dir(_up(at)), {"half": h})
			# Mounted-in-pen escape attempt (drive 3 s each way) after remounting where possible.
			pen.queue_free()
			await _ticks(2)


## A fence the sled rides over and a walker cannot hop (hop tops out near 0.85 m): fixture pen,
## half-width 3 m, walls `tall` m, on real ground. Mounted Lumi starts outside and drives in.
func _kind_fence_ride() -> void:
	for tall: float in [0.8, 0.95, 1.1, 1.3]:
		for i: int in maxi(2, nper / 8):
			var at: Vector3
			for t: int in 200:
				at = _disc(home, 220.0)
				if reach.is_free(_up(at)) and not reach._steep(_up(at)) and not reach._solid(_up(at)):
					break
			var pen := _pen(at, 3.0, tall)
			var u: Vector3 = _up(at)
			var d: Vector3 = _rand_dir(u)
			var start: Vector3 = _ground((at + d * 7.0).normalized())
			if not sled.mounted:
				sled.mount()
			p.place_on_sphere(start, -d)
			await _ticks(10)
			for k: int in int(2.5 * Engine.physics_ticks_per_second):
				inp.stick = _tan(at - p.global_position, p.up()).normalized() if _tan(at - p.global_position, p.up()).length() > 0.6 else Vector3.ZERO
				await get_tree().physics_frame
			inp.stick = Vector3.ZERO
			await _ticks(120)
			var inside: bool = _tan(p.global_position - at, p.up()).length() < 3.0
			# Ride back out the way he came (does a mounted rider get out again?).
			var out_ok := false
			if inside:
				var t_pos: Vector3 = p.global_position
				for k: int in int(3.0 * Engine.physics_ticks_per_second):
					inp.stick = d
					await get_tree().physics_frame
				inp.stick = Vector3.ZERO
				out_ok = _tan(p.global_position - at, p.up()).length() > 3.6
				# back in for the dismount
				p.place_on_sphere(t_pos, -d)
				await _ticks(10)
			if inside:
				await _sample("fence_ride", p.global_position, _rand_dir(p.up()), {"tall": tall, "rode_in": true, "rode_out": out_ok})
			else:
				print("[o088] " + JSON.stringify({"kind": "fence_ride_blocked", "tall": tall, "dist": snappedf(_tan(p.global_position - at, p.up()).length(), 0.1)}))
			pen.queue_free()
			await _ticks(2)


## A walker (no sled) on the repaired Wend Bridge: one hop, then the stick held along the deck,
## as a player crossing would. Counts production pocket rescues (Patch.rescues) on the way.
func _kind_deck_walk() -> void:
	if not Bellford.active():
		return
	var br: BellfordBridge = Bellford.inst.bridge
	var was: bool = Bellford.bridge_fixed()
	GameState.flags[Bellford.FLAG_FIXED] = true
	br.set_fixed(true, false)
	if sled.mounted:
		sled.dismount()
	for i: int in maxi(4, nper / 4):
		var x0: float = rng.randf_range(br.water_a, br.water_b)
		var z0: float = rng.randf_range(-1.5, 1.5)
		var east: bool = rng.randf() < 0.5
		var at: Vector3 = br.global_transform * Vector3(x0, 0, z0)
		var along: Vector3 = br.global_basis.x * (1.0 if east else -1.0)
		p.place_on_sphere(_ground(_up(at)), along)
		await _ticks(30)
		p._was_hop = false
		var r0: int = p.rescues
		var a0: Vector3 = p.global_position
		inp.jump = true
		inp.jump_hold = true
		await _ticks(30)
		inp.jump_hold = false
		var jumps: int = 0
		var max_step: float = 0.0
		var prev: Vector3 = p.global_position
		var on_deck_ticks: int = 0
		var n: int = int(9.0 * Engine.physics_ticks_per_second)
		for k: int in n:
			inp.stick = along
			await get_tree().physics_frame
			max_step = maxf(max_step, prev.distance_to(p.global_position))
			prev = p.global_position
			if br.on_deck(p.global_position):
				on_deck_ticks += 1
		inp.stick = Vector3.ZERO
		var row := {"kind": "deck_walk", "x0": snappedf(x0, 0.1), "z0": snappedf(z0, 0.1), "east": east, "rescues": p.rescues - r0,
			"max_tick_jump_m": snappedf(max_step, 0.01), "walked_m": snappedf(a0.distance_to(p.global_position), 0.1),
			"is_shut_on_deck_mid": reach.shut_in(br.global_transform * Vector3((br.water_a + br.water_b) * 0.5, 0, 0), junk, false)}
		print("[o088] " + JSON.stringify(row))
	GameState.flags[Bellford.FLAG_FIXED] = was
	br.set_fixed(was, false)


## Real PROP / WORLD box colliders within 400 m of home whose top is between a walker's hop
## reach (~0.85 m) and the mounted body's underside (~1.05 m): what the sled rides over and a
## walker cannot get back over. Counted by box height only (a census, not a pocket proof).
func _kind_fence_scan() -> void:
	var counts := {"lt_0.85": 0, "0.85_1.05": 0, "ge_1.05": 0}
	var names := {}
	var st: Array[Node] = [w]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c: Node in n.get_children():
			st.append(c)
		if n is CollisionShape3D and (n as CollisionShape3D).shape is BoxShape3D and n.get_parent() is StaticBody3D:
			var b: StaticBody3D = n.get_parent()
			if (b.collision_layer & PhysLayers.SOLID) == 0 or b.is_in_group("ground"):
				continue
			var cs: CollisionShape3D = n
			if cs.global_position.distance_to(home) > 400.0:
				continue
			var u: Vector3 = _up(cs.global_position)
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			var top: float = (cs.global_position - _ground(u)).dot(u) + absf((cs.global_basis * Vector3(0, sz.y * 0.5, 0)).dot(u))
			var key: String = "lt_0.85" if top < 0.85 else ("0.85_1.05" if top < 1.05 else "ge_1.05")
			counts[key] += 1
			if key == "0.85_1.05":
				var nm: String = str(b.name) + "/" + str(b.get_parent().name if b.get_parent() else "")
				names[nm] = int(names.get(nm, 0)) + 1
	print("[o088] " + JSON.stringify({"kind": "fence_scan", "counts": counts, "band_owners": names}))


func _pen(at: Vector3, h: float, tall: float = 1.2) -> Node3D:
	var u: Vector3 = _up(at)
	var f: Basis = SphereMath.basis_from_up_fwd(u, SphereGrid.frame(u).z)
	var root3 := Node3D.new()
	w.add_child(root3)
	root3.global_transform = Transform3D(f, at)
	for k: int in 4:
		var b := StaticBody3D.new()
		b.collision_layer = PhysLayers.PROP
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0 * h + 0.6, tall, 0.3)
		cs.shape = box
		b.add_child(cs)
		root3.add_child(b)
		var ang: float = k * PI * 0.5
		b.transform = Transform3D(Basis(Vector3.UP, ang), Basis(Vector3.UP, ang) * Vector3(0, tall * 0.5, h + 0.15))
	return root3


func _summary() -> void:
	var by: Dictionary = {}
	for r: Dictionary in rows:
		var k: String = r["kind"]
		if not by.has(k):
			by[k] = {"n": 0, "crossed": 0, "embedded0": 0, "embedded": 0, "water": 0, "building": 0, "shut": 0, "no_remount": 0, "drop_gt1": 0, "stranded": 0, "rescued": 0}
		var s: Dictionary = by[k]
		s["n"] += 1
		s["crossed"] += int(r["crossed"])
		s["embedded0"] += int(int(r["embedded0"]) > 0)
		s["embedded"] += int(int(r["embedded"]) > 0)
		s["water"] += int(r["water"])
		s["building"] += int(r["building"])
		s["shut"] += int(r["shut"])
		s["no_remount"] += int(not r["remount"])
		s["drop_gt1"] += int(float(r["drop"]) > 1.0)
		if r.has("rescue_m"):
			s["rescued"] += int(float(r["rescue_m"]) > 0.5)
		if r.has("walk_back"):
			s["stranded"] += int(not r["walk_back"])
	for k: String in by:
		print("[o088-sum] %s %s" % [k, JSON.stringify(by[k])])
