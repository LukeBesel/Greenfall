extends RefCounted
## CHECK-verdance-<site>-<state> (issue #98). On one far hub of Verdance, in one state, traces:
##  - every station Lumi can press E at round the pad (Interactables within 45 m: bin, far-yard
##    spots / machines, the rocket, the landmark's console spot) and the far workbench;
##  - straight walk-ins with the left stick from N directions to each station: reached (the station
##    itself owns the nearest E entry and a prompt shows) / stopped (what was in the way);
##  - the rocket pad: walk-ins to the pad centre; TargetReach at the pad;
##  - the landmark: foot position, prompt, whether its E spot stands on free ground;
##  - the robots' lane: a Scoopie + a Haul Bug of this base worked for --chk-lane game s (cells
##    worked, cubes from bales, time inside buildings, stalls, closest pass to each E point).
## States: sleeping (as landed, nothing woken; the yard machines are traced unbuilt then built),
## restored (woken free, machines built, level 5 / state 5), live (steps FORCED done, the wake
## paid with a real E press at the landmark, traced during the wake), reloaded (two runs: save /
## load). FORCED / SIMULATED steps are printed as such. Lines: [chk] ...; exit 1 on a FAIL.

const TAG: String = "[chk]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var args: Dictionary = {}
var fails: Array[String] = []
var site: int = 8
var state: String = "sleeping"
var inv: Transform3D


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	site = int(args.get("chk-site", "8"))
	state = str(args.get("chk-state", "sleeping"))
	var phase: String = str(args.get("chk-phase", ""))
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	if so == null:
		print("%s FAIL no SliceOrbit" % TAG)
		tree.quit(2)
		return
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	var sm: SiteManager = so.sites.sm
	print("%s site %d '%s' state %s%s; Lumi near hub %d" % [TAG, site, HubPlan.hub_name(sm.planet_id, site), state, (" phase " + phase) if phase != "" else "", sm.nearest])
	if phase != "load":
		GameState.flags["onboard_brief"] = true
		GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
		_money(1.0e7, 1.0e6)
		print("%s SIMULATED: tutorial flags done, wallet set to 1e7 cubes / 1e6 parts (every price prompt shows)" % TAG)
		if not await _go_to(site):
			_fail("hop to site %d" % site)
			_end()
			return
	else:
		await _settle_load()
	inv = sm.pad_xf(site).affine_inverse()
	var fy: FarYard = FarYard.of(w)
	for k: int in 40:
		if fy and fy.site() == site:
			break
		await tree.create_timer(0.5).timeout
	_check(fy != null and fy.site() == site, "the far yard of site %d stands (FarYard.site() = %d)" % [site, fy.site() if fy else -99])
	if state == "sleeping":
		_check(not HubPlan.woken(site), "state sleeping: the base is not woken")
	match state:
		"sleeping":
			if not args.has("chk-lane-only"):
				await _trace("unbuilt")
			for id: String in FarYard.ORDER:
				fy.build(site, id, true)
			print("%s SIMULATED: Workbench, Locker, Bot Bay built free (base still asleep: woken=%s)" % [TAG, str(HubPlan.woken(site))])
			await _wait_s(3.0)
			if not args.has("chk-lane-only"):
				await _trace("built")
			await _lane()
		"restored":
			await _restore()
			await _trace("restored")
			await _lane()
		"reloaded":
			if phase == "save":
				await _restore()
				await _trace("before save")
				var crew: SphereCrew = so.crews.crew
				var hub: int = int(sm.sites[site]["cell"])
				for t: String in ["scoopie", "haulbug"]:
					crew.spawn(t, 0, crew.grid.cell_at(sm.pad_xf(site).origin.normalized()), hub)
				print("%s SIMULATED: a Scoopie and a Haul Bug of this base spawned before the save" % TAG)
				await _wait_s(20.0)
				var pp: Patch = w.get("patch") as Patch
				var ok: Variant = SaveManager.save_game()
				print("%s saved: %s (woken %s, level %d, Lumi at %s, robots of this base %d, cubes %.0f, parts %.0f)" % [TAG, str(ok), str(HubPlan.woken(site)), sm.levels[site], _v2(pp.global_position),
					int(so.sites.purpose.crew_summary(site).get("robots", 0)), GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()])
			else:
				var pp: Patch = w.get("patch") as Patch
				print("%s loaded: Lumi at %s (near hub %d), robots of this base %d, cubes %.0f, parts %.0f" % [TAG, _v2(pp.global_position), sm.nearest,
					int(so.sites.purpose.crew_summary(site).get("robots", 0)), GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()])
				_check(int(so.sites.purpose.crew_summary(site).get("robots", 0)) >= 2, "after Continue the base's robots are still its own")
				_check(HubPlan.woken(site), "after Continue the base is still woken")
				_check(sm.levels[site] >= 5, "after Continue the base level is kept (%d)" % sm.levels[site])
				for id: String in FarYard.ORDER:
					_check(FarYard.is_built(site, id), "after Continue the %s is still built" % id)
				await _trace("after Continue")
				await _lane()
		"live":
			await _live()
		"spot":  # --chk-spot=x,z[;x,z]: what stands there asleep, then restored
			_hull()
			_spots("asleep")
			await _restore()
			_spots("restored")
	_end()


## The parked ship's hull against the spots: for each spot, rays from 9 m out along its bearing to
## the pad axis that stop only on the ship's own solid; the hull's distance from the pad centre at
## each height, against the spot's.
func _hull() -> void:
	var p: Patch = w.get("patch") as Patch
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var pad: Vector3 = so.sites.sm.pad_xf(site).origin
	for xz: String in str(args.get("chk-spot", "0,0")).split(";"):
		var x: float = float(xz.get_slice(",", 0))
		var z: float = float(xz.get_slice(",", 1))
		var r0: float = Vector2(x, z).length()
		var dir2: Vector2 = Vector2(x, z).normalized()
		var row: Array[String] = []
		for hk: int in 14:
			var h: float = 0.25 + hk * 0.5
			var g0: Vector3 = _g(dir2.x * 9.0, dir2.y * 9.0)
			var u: Vector3 = g0.normalized()
			var from: Vector3 = g0 + u * h
			var to: Vector3 = so.globe.terrain.ground(pad.normalized()) + pad.normalized() * h
			var ex: Array[RID] = [p.get_rid()]
			var got: String = "-"
			for tries: int in 12:
				var q := PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, ex)
				var hit: Dictionary = space.intersect_ray(q)
				if hit.is_empty():
					break
				var col: Object = hit["collider"]
				if col is Node and str((col as Node).get_path()).contains("ParkedShip"):
					got = "%.2f" % _flat(hit["position"], pad)
					break
				ex.append(hit["rid"])
			row.append("%.2fm:%s" % [h, got])
		print("%s hull along the bearing of (%.2f, %.2f) (%.2f m from the pad centre): ship surface at %s" % [TAG, x, z, r0, ", ".join(row)])


func _spots(label: String) -> void:
	# Every StreetDressing of this site: its frame against the pad, its yard pole corners.
	var pf: SitePrefab = so.sites.sm.prefab(site)
	var st: Array[Node] = [pf]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is StreetDressing:
			var dx: Transform3D = (n as Node3D).global_transform
			var lb: Basis = (inv.basis * dx.basis).orthonormalized()
			var corners: Array[String] = []
			for t: Vector3 in (n as StreetDressing)._pole_tops():
				corners.append(_v2(dx * Vector3(t.x, 0, t.z)))
			print("%s spot %s dressing %s: origin %s, yaw %.1f deg against the pad, kit_yard %s, yard pole corners %s" % [TAG, label, str(n.get_path()).right(80), _v2(dx.origin), rad_to_deg(atan2(lb.x.z * -1.0, lb.x.x)), str(n.get("kit_yard")), ", ".join(corners)])
		for c: Node in n.get_children():
			st.append(c)
	var p: Patch = w.get("patch") as Patch
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	for xz: String in str(args.get("chk-spot", "0,0")).split(";"):
		var x: float = float(xz.get_slice(",", 0))
		var z: float = float(xz.get_slice(",", 1))
		var g: Vector3 = _g(x, z)
		var u: Vector3 = g.normalized()
		var q := PhysicsShapeQueryParameters3D.new()
		var cyl := SphereShape3D.new()
		cyl.radius = float(args.get("chk-spot-r", "0.8"))
		q.shape = cyl
		q.collision_mask = 0xFFFFFFFF
		q.exclude = [p.get_rid()]
		var seen: Dictionary = {}
		for h: float in [0.5, 1.2, 2.0]:
			q.transform = Transform3D(Basis(), g + u * h)
			for r: Dictionary in space.intersect_shape(q, 32):
				var col: Object = r["collider"]
				var key: String = (str((col as Node).get_path()) if col is Node else str(col)) + "#" + str(r["shape"])
				if seen.has(key):
					continue
				seen[key] = true
				var info: String = ""
				if col is CollisionObject3D:
					var co: CollisionObject3D = col
					var owner: int = co.shape_find_owner(int(r["shape"]))
					var sh: Shape3D = co.shape_owner_get_shape(owner, 0) if owner >= 0 else null
					var ox: Transform3D = co.global_transform * co.shape_owner_get_transform(owner) if owner >= 0 else co.global_transform
					info = "layer %d, shape %s %s, shape centre %s" % [co.collision_layer, sh.get_class() if sh else "?", str((sh as BoxShape3D).size) if sh is BoxShape3D else "", _v2(ox.origin)]
					var on: Object = co.shape_owner_get_owner(owner) if owner >= 0 else null
					if on is Node:
						info += ", owner node " + str((on as Node).name)
				print("%s spot %s (%.2f, %.2f) at +%.1f m: %s [%s]" % [TAG, label, x, z, h, key.right(110), info])
		print("%s spot %s (%.2f, %.2f): TargetReach '%s', %d colliders" % [TAG, label, x, z, tr_.why(u), seen.size()])
		# Drawn things over the spot (mesh origins / multimesh instances within 1.2 m along the ground).
		var stack: Array[Node] = [so.sites.sm.prefab(site)]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n == null:
				continue
			if n is Node3D and not (n as Node3D).visible:
				continue
			if n is MeshInstance3D:
				var mp: Vector3 = (n as Node3D).global_position
				if _flat(mp, g) < 1.2:
					print("%s spot %s (%.2f, %.2f) mesh %s at %s, %.1f m up, mesh %s" % [TAG, label, x, z, str(n.get_path()).right(90), _v2(mp), (mp - g).dot(u), (n as MeshInstance3D).mesh.resource_path if (n as MeshInstance3D).mesh else "-"])
			elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
				var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
				var gx: Transform3D = (n as Node3D).global_transform
				var cnt: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
				for k: int in cnt:
					var ip: Vector3 = gx * mm.get_instance_transform(k).origin
					if _flat(ip, g) < 1.2:
						var aabb: AABB = mm.mesh.get_aabb() if mm.mesh else AABB()
						print("%s spot %s (%.2f, %.2f) multimesh %s #%d at %s, %.1f m up, mesh aabb size %s, name '%s'" % [TAG, label, x, z, str(n.get_path()).right(90), k, _v2(ip), (ip - g).dot(u), str(aabb.size.snapped(Vector3.ONE * 0.01)), (mm.mesh.resource_name if mm.mesh else "")])
			for c: Node in n.get_children():
				stack.append(c)


# --- states ------------------------------------------------------------------------------------

func _go_to(i: int) -> bool:
	var sm: SiteManager = so.sites.sm
	var ok: bool = await so.sites.hop_to(i)
	for k: int in 80:
		if not so.sites.hop.flying and sm.prefab(i) != null and sm.prefab(i).is_built:
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(3.0).timeout
	return ok and sm.prefab(i) != null


func _settle_load() -> void:
	var sm: SiteManager = so.sites.sm
	for k: int in 80:
		if sm.prefab(site) != null and sm.prefab(site).is_built and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await _wait_s(3.0)


func _restore() -> void:
	var sm: SiteManager = so.sites.sm
	var fy: FarYard = FarYard.of(w)
	so.sites.purpose.wake(site, true)
	for id: String in FarYard.ORDER:
		fy.build(site, id, true)
	sm.set_level(site, 5)
	var pf: SitePrefab = sm.prefab(site)
	if pf:
		pf.set_state(5, 1.0)
	print("%s SIMULATED: woken free (HubPurpose.wake(free)), machines built free, level 5, prefab state 5 / 1.0" % TAG)
	for k: int in 60:
		await _wait_s(0.5)
		if (pf == null or pf.is_built) and not BuildBudget.active() and k >= 16:
			break
	for k: int in 8:
		await tree.physics_frame


## Live: every step before the wake FORCED done, Lumi put by the landmark, E pressed for real; the
## stations are traced while the wake's rebuild runs.
func _live() -> void:
	var sm: SiteManager = so.sites.sm
	var hp: HubPurpose = so.sites.purpose
	var fy: FarYard = FarYard.of(w)
	for d: Dictionary in hp.steps(site):
		match str(d["do"]):
			"clean":
				HubPlan.state(site)["seen"] = true
				HubPlan.state(site)["clean_best"] = int(d["need"])
			"build":
				fy.build(site, str(d["id"]), true)
			"robot":
				var crew: SphereCrew = so.crews.crew
				var hub: int = int(sm.sites[site]["cell"])
				for n: int in int(d["need"]):
					crew.spawn("scoopie", 0, crew.grid.cell_at(sm.pad_xf(site).origin.normalized()), hub)
			"outposts":
				HubPlan.state(site)["outposts"] = int(d["need"])
	print("%s FORCED: steps before the wake: %s" % [TAG, str(hp.steps(site).map(func(d: Dictionary) -> String: return "%s %s/%s %s" % [d["do"], d["have"], d["need"], "done" if d["done"] else "open"]))])
	_check(hp.can_wake(site), "after the FORCED steps the base can be woken (step: %s)" % str(hp.current_step(site)))
	await _trace("before the wake")
	var lm: Dictionary = hp.landmark(site)
	var p: Patch = w.get("patch") as Patch
	var ia: Interactables = w.get("interactables") as Interactables
	var spot: Node3D = hp.get("_spot") as Node3D
	# Stand Lumi on open ground in the landmark's reach, nearest to the pad (as a player comes).
	var best: Variant = null
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var pad: Vector3 = sm.pad_xf(site).origin
	for k: int in 48:
		var a: float = TAU * float(k % 16) / 16.0
		var r: float = [4.0, 7.0, 9.5][k / 16]
		var lp: Vector3 = _loc(lm["pos"]) + Vector3(sin(a) * r, 0, -cos(a) * r)
		var g: Vector3 = _g(lp.x, lp.z)
		if tr_.why(g.normalized()) == "" and tr_.escapes(g.normalized()):
			if best == null or g.distance_to(pad) < (best as Vector3).distance_to(pad):
				best = g
	if best == null:
		_fail("live: no open ground within 9.5 m of the landmark foot to press E from")
		return
	_place(best, (lm["pos"] as Vector3) - (best as Vector3))
	for k: int in 20:
		await tree.physics_frame
	await _wait_s(1.2)  # HubPurpose polls
	var nn: Dictionary = ia.nearest(p.global_position)
	var pr: String = so.interact_prompt(p)
	print("%s live: Lumi at %s (%.1f m from the landmark foot), nearest E entry %s, prompt '%s'" % [TAG, _v2(best), (best as Vector3).distance_to(lm["pos"]), _nm(nn), pr.replace("\n", " ")])
	_check(nn.get("node") == spot, "live: the landmark's E entry is the nearest in reach")
	var c0: float = GameState.get_currency("cubes").to_float()
	var p0: float = GameState.get_currency("parts").to_float()
	var lumi0: Vector3 = p.global_position
	var cost: Dictionary = HubPlan.wake_cost(sm.planet_id)
	var woke: Array = [-1.0]
	var t0: int = Time.get_ticks_msec()
	hp.woke.connect(func(i: int) -> void: if i == site: woke[0] = (Time.get_ticks_msec() - t0) / 1000.0)
	_key(KEY_E, true)
	await tree.process_frame
	await tree.physics_frame
	_key(KEY_E, false)
	await _wait_s(0.5)
	var spent: float = c0 - GameState.get_currency("cubes").to_float()
	print("%s live: E pressed; woke after %.2f s, cubes spent %.0f (wake cost %s), woken %s, level %d" % [TAG, woke[0], spent, str(cost), str(HubPlan.woken(site)), sm.levels[site]])
	_check(HubPlan.woken(site) and woke[0] >= 0.0, "live: a real E at the landmark wakes the base")
	var gift: Dictionary = HubPlan.entry(sm.planet_id, site).get("gift", {})
	spent += float(gift.get("cubes", 0.0))  # the wake's own gift lands in the same frame: count it back
	var spent_p: float = p0 - GameState.get_currency("parts").to_float() + float(gift.get("parts", 0.0))
	print("%s live: wake gift %s counted back into the spend" % [TAG, str(gift)])
	_check(absf(spent - float(cost.get("cubes", 0.0))) < 1.0 and absf(spent_p - float(cost.get("parts", 0.0))) < 1.0, "live: the wake is charged once at its price (%.0f cubes / %.0f parts vs %s)" % [spent, spent_p, str(cost)])
	# During the wake: sample stations at once and a few times while the site rebuilds.
	var pf: SitePrefab = sm.prefab(site)
	for k: int in 6:
		var st: Array[Dictionary] = _stations()
		var prompt_now: String = so.interact_prompt(p)
		print("%s live t+%.1f s: site built %s, budget active %s, stations %d [%s], level %d, prompt at Lumi '%s'" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0,
			str(pf.is_built if is_instance_valid(pf) else false), str(BuildBudget.active()), st.size(), ", ".join(st.map(func(d: Dictionary) -> String: return str(d["name"]))), sm.levels[site], prompt_now.replace("\n", " ")])
		await _wait_s(1.5)
	# Lumi where he pressed E: not shoved, not inside anything the new level put there.
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	q.shape = ball
	q.collision_mask = PhysLayers.SOLID
	q.exclude = [p.get_rid()]
	var inside: Array[String] = []
	for h: float in [0.4, 0.9]:
		q.transform = Transform3D(Basis(), p.global_position + p.global_position.normalized() * h)
		for r: Dictionary in space.intersect_shape(q, 8):
			if r["collider"] is Node and not str((r["collider"] as Node).get_path()).contains("Streamer"):
				inside.append(str((r["collider"] as Node).get_path()).right(70))
	print("%s live: after the wake Lumi moved %.2f m from where he pressed E; colliders in his body: %s" % [TAG, p.global_position.distance_to(lumi0), str(inside)])
	_check(inside.is_empty() and p.global_position.distance_to(lumi0) < 0.5, "live: the wake does not shove Lumi or build into him")
	await _trace("during / after the wake")
	_check(not ia.nearest(p.global_position).get("node") == spot, "live: after the wake the landmark gives no second wake prompt")
	await _lane()


# --- trace -------------------------------------------------------------------------------------

func _stations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sm: SiteManager = so.sites.sm
	var pad: Vector3 = sm.pad_xf(site).origin
	var ia: Interactables = w.get("interactables") as Interactables
	for e: Dictionary in ia._items:
		var nv: Variant = e["node"]
		if not is_instance_valid(nv):
			continue
		var n: Node3D = nv
		if not n.is_inside_tree() or not n.is_visible_in_tree() or bool(e.get("low", false)):
			continue
		if n.global_position.distance_to(pad) > 45.0 or str(n.get_parent().name) in ["EasterEggs", "Treasures", "Fauna"]:
			continue  # finds and animals (the bird-feed anchor follows a bird that walks off), not stations
		var en: Callable = e["enabled"]
		if en.is_valid() and not bool(en.call()):
			continue
		out.append({"pos": n.global_position, "r": float(e["r"]), "node": n, "name": _nm(e), "entry": e})
	var fy: FarYard = FarYard.of(w)
	var dep: Depot = fy.depot(site) if fy else null
	if dep and dep.is_inside_tree():
		out.append({"pos": dep.bin_world(), "r": Pace.BIN_RADIUS, "node": dep, "name": "Bin(dump %.1f m / scale)" % Pace.BIN_RADIUS, "bin": true})
	var bp: Variant = so.sites.purpose.bench_point()
	if bp is Vector3:
		out.append({"pos": bp, "r": SliceOrbit.BENCH_RANGE, "node": null, "name": "Workbench(model)", "bench": true})
	return out


## Whether a collider belongs to the station walked at (its machine, its bin), not to something else.
func _own_body(s: Dictionary, col: Node) -> bool:
	var path: String = str(col.get_path())
	if s.get("bin", false):
		return path.contains(str((s["node"] as Node).get_path()))
	var i: int = path.find("/Spot_")
	if i < 0 or not path.contains("FarYard_%d/" % site):
		return false
	var id: String = path.substr(i + 6).get_slice("/", 0)
	var sp: Variant = FarYard.of(w).spot_point(site, id)
	return sp is Vector3 and _flat(sp, s["pos"]) < 2.5


func _nm(e: Dictionary) -> String:
	if e.is_empty() or not is_instance_valid(e.get("node")):
		return "-"
	var n: Node = e["node"]
	return (str(n.get_parent().name) + "/" + str(n.name)) if n.get_parent() else str(n.name)


func _trace(label: String) -> void:
	var sm: SiteManager = so.sites.sm
	var hp: HubPurpose = so.sites.purpose
	var p: Patch = w.get("patch") as Patch
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var ia: Interactables = w.get("interactables") as Interactables
	inv = sm.pad_xf(site).affine_inverse()
	print("%s ==== trace '%s': woken %s, level %d, step '%s'" % [TAG, label, str(HubPlan.woken(site)), sm.levels[site], hp.step_text(site, hp.current_step(site))])
	# Landmark.
	var lm: Dictionary = hp.landmark(site)
	if lm.is_empty():
		_fail("%s: no landmark found" % label)
	else:
		var lf: Vector3 = lm["pos"]
		print("%s %s landmark foot at %s (%.1f m from the pad centre), top %.1f m up, foot ground '%s'" % [TAG, label, _v2(lf), lf.distance_to(sm.pad_xf(site).origin),
			((lm["top"] as Vector3) - lf).length(), tr_.why(lf.normalized())])
	# Pad.
	var pad: Vector3 = sm.pad_xf(site).origin
	var pw: String = tr_.why(pad.normalized())
	print("%s %s pad centre ground '%s' escapes %s; parked ship %s" % [TAG, label, pw, str(tr_.escapes(pad.normalized())), str(w.get_node_or_null("HubHop/ParkedShip") != null)])
	# Stations.
	var st: Array[Dictionary] = _stations()
	for s: Dictionary in st:
		var sp: Vector3 = s["pos"]
		var pr: String = ""
		if s.has("entry"):
			var pv: Variant = (s["entry"] as Dictionary)["prompt"]
			pr = str((pv as Callable).call()) if pv is Callable else str(pv)
		print("%s %s station %s at %s r %.1f m, ground '%s', prompt '%s'" % [TAG, label, s["name"], _v2(sp), float(s["r"]), tr_.why(sp.normalized()), pr.replace("\n", " ").left(70)])
	await _walks(label, st)
	await _pad_walks(label)


## Straight left-stick walk-ins to each station from `chk-dirs` directions.
func _walks(label: String, st: Array[Dictionary]) -> void:
	var p: Patch = w.get("patch") as Patch
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var ia: Interactables = w.get("interactables") as Interactables
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var dirs: int = int(args.get("chk-dirs", "8"))
	for s: Dictionary in st:
		var tp: Vector3 = s["pos"]
		var tl: Vector3 = _loc(tp)
		var start_r: float = float(s["r"]) + 4.0
		var ok: int = 0
		var tried: int = 0
		var line: String = ""
		for k: int in dirs:
			var a: float = TAU * k / dirs
			var sx: float = tl.x + sin(a) * start_r
			var sz: float = tl.z - cos(a) * start_r
			var g: Vector3 = _g(sx, sz)
			var why: String = tr_.why(g.normalized())
			if why != "" or not tr_.escapes(g.normalized()):
				line += "-"
				continue
			tried += 1
			_place(g, tp - g)
			for f: int in 8:
				await tree.physics_frame
			_stick(-1.0)
			var secs: float = 0.0
			var stuck: float = 0.0
			var last: Vector3 = p.global_position
			var reached: bool = false
			while secs < start_r / 2.0 + 4.0:
				await tree.physics_frame
				secs += 1.0 / float(Engine.physics_ticks_per_second)
				var mine: bool
				if s.get("bin", false):
					mine = _flat(p.global_position, tp) < Pace.BIN_RADIUS or (s["node"] as Depot).pad_contains(p.global_position)
				elif s.get("bench", false):
					mine = so.near_bench() and ia.nearest(p.global_position).is_empty()
				else:
					mine = ia.nearest(p.global_position).get("node") == s["node"]
				if mine and (s.get("bin", false) or so.interact_prompt(p).strip_edges() != ""):
					reached = true
					break
				# Re-aim at the station each tick (a player keeps the stick pointed at it).
				var fwd: Vector3 = tp - p.global_position
				var u: Vector3 = p.global_position.normalized()
				fwd = (fwd - u * fwd.dot(u))
				if fwd.length() > 0.3:
					so.cam.reset_frame(fwd.normalized())
				if p.global_position.distance_to(last) < 0.004:
					stuck += 1.0 / float(Engine.physics_ticks_per_second)
				else:
					stuck = 0.0
				last = p.global_position
				if stuck > 0.8:
					break
			_stick(0.0)
			for f: int in 4:
				await tree.physics_frame
			if reached:
				ok += 1
				line += "o"
			else:
				var gu: Vector3 = p.global_position.normalized()
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + gu * 0.5, tp + tp.normalized() * 0.5, PhysLayers.SOLID, [p.get_rid()]))
				var what: String = "nothing on the ray"
				if not hit.is_empty():
					var col: Object = hit["collider"]
					what = "%s at %s" % [str((col as Node).get_path()).right(60) if col is Node else "?", _v2(hit["position"])]
				var own: bool = not hit.is_empty() and hit["collider"] is Node and _own_body(s, hit["collider"] as Node)
				if own:
					tried -= 1
				line += "b" if own else "X"
				var nn: Dictionary = ia.nearest(p.global_position)
				print("%s %s walk %s from %d deg: start (%.1f, %.1f), %s after %.1f s, ended %s %.2f m from E, nearest E '%s', prompt '%s'; in the way: %s" % [TAG, label, s["name"], roundi(rad_to_deg(a)), sx, sz,
					"STOPPED" if stuck > 0.8 else "not there", secs, _v2(p.global_position), _flat(p.global_position, tp), _nm(nn), so.interact_prompt(p).replace("\n", " ").left(40), what])
		print("%s %s walks %s: %d/%d straight approaches reach its E (%s; - = start not open ground, b = stopped by the station's own body (came from behind it, not counted), from site -z clockwise)" % [TAG, label, s["name"], ok, tried, line])
		if tried > 0 and ok * 2 < tried:
			_fail("%s: %s reached from only %d of %d directions" % [label, s["name"], ok, tried])
		if tried == 0:
			_fail("%s: %s has no open start point round it" % [label, s["name"]])


## The rocket pad: straight walks from 14 m to within 2 m of the pad centre.
func _pad_walks(label: String) -> void:
	var sm: SiteManager = so.sites.sm
	var p: Patch = w.get("patch") as Patch
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var pad: Vector3 = sm.pad_xf(site).origin
	var ok: int = 0
	var tried: int = 0
	var line: String = ""
	for k: int in 8:
		var a: float = TAU * k / 8.0
		var g: Vector3 = _g(sin(a) * 14.0, -cos(a) * 14.0)
		if tr_.why(g.normalized()) != "" or not tr_.escapes(g.normalized()):
			line += "-"
			continue
		tried += 1
		_place(g, pad - g)
		for f: int in 8:
			await tree.physics_frame
		_stick(-1.0)
		var secs: float = 0.0
		var best: float = INF
		var stuck: float = 0.0
		var last: Vector3 = p.global_position
		while secs < 9.0:
			await tree.physics_frame
			secs += 1.0 / float(Engine.physics_ticks_per_second)
			var d: float = _flat(p.global_position, pad)
			best = minf(best, d)
			if d < 2.0:
				break
			var fwd: Vector3 = pad - p.global_position
			var u: Vector3 = p.global_position.normalized()
			fwd = (fwd - u * fwd.dot(u))
			if fwd.length() > 0.3:
				so.cam.reset_frame(fwd.normalized())
			if p.global_position.distance_to(last) < 0.004:
				stuck += 1.0 / float(Engine.physics_ticks_per_second)
			else:
				stuck = 0.0
			last = p.global_position
			if stuck > 0.8:
				break
		_stick(0.0)
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		var gu: Vector3 = p.global_position.normalized()
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + gu * 0.5, pad + pad.normalized() * 0.5, PhysLayers.SOLID, [p.get_rid()]))
		var by: String = str((hit["collider"] as Node).get_path()) if not hit.is_empty() and hit["collider"] is Node else "nothing"
		if by == "nothing":  # what touches him: a sphere round his body
			var q := PhysicsShapeQueryParameters3D.new()
			var ball := SphereShape3D.new()
			ball.radius = 0.9
			q.shape = ball
			q.transform = Transform3D(Basis(), p.global_position + gu * 0.8)
			q.collision_mask = PhysLayers.SOLID
			q.exclude = [p.get_rid()]
			var names: Array[String] = []
			for r: Dictionary in space.intersect_shape(q, 8):
				if r["collider"] is Node:
					names.append(str((r["collider"] as Node).get_path()).right(60))
			if not names.is_empty():
				by = "touching " + ", ".join(names)
		var at_ship: bool = by.contains("ParkedShip") or by.contains("HubHop")
		if best < 2.0 or at_ship:
			ok += 1
			line += "o"
			print("%s %s pad walk from %d deg: closest %.2f m to the pad centre, stopped by %s" % [TAG, label, k * 45, best, "the parked ship" if at_ship else "nothing (on the pad)"])
		else:
			line += "X"
			print("%s %s pad walk from %d deg: closest %.2f m, ended %s, in the way: %s at %s" % [TAG, label, k * 45, best, _v2(p.global_position), by.right(70), _v2(hit["position"]) if not hit.is_empty() else "-"])
	print("%s %s pad walks: %d/%d straight approaches reach the pad (within 2 m of its centre, or up against the parked ship) (%s)" % [TAG, label, ok, tried, line])
	if tried > 0 and ok * 2 < tried:
		_fail("%s: the pad reached from only %d of %d directions" % [label, ok, tried])


# --- robots' lane ------------------------------------------------------------------------------

func _lane() -> void:
	var lane_s: float = float(args.get("chk-lane", "150"))
	if lane_s <= 0.0:
		return
	var sm: SiteManager = so.sites.sm
	var crew: SphereCrew = so.crews.crew
	var hp: HubPurpose = so.sites.purpose
	var hub: int = int(sm.sites[site]["cell"])
	var pad: Vector3 = sm.pad_xf(site).origin
	var cell: int = crew.grid.cell_at(pad.normalized())
	var made: Array[Dictionary] = []
	for t: String in ["scoopie", "haulbug"]:
		made.append(crew.spawn(t, 0, cell, hub))
	print("%s SIMULATED: a Scoopie and a Haul Bug of this base spawned at the pad (SphereCrew.spawn, hub cell %d); lane watch %.0f game s at time scale 4" % [TAG, hub, lane_s])
	var st: Array[Dictionary] = _stations()
	print("%s lane: Haul Bug drop point %s" % [TAG, _v2(crew.surface.ground(crew.drop_dir(hub)))])
	if args.has("chk-track"):
		await _wait_s(2.5)  # the swarm takes the circles on its 2 s refresh
		for ob: Array in crew.swarm.obstacles:
			var op: Vector3 = crew.surface.ground(ob[0])
			if _flat(op, pad) < 25.0:
				print("%s circle %s r %.2f" % [TAG, _v2(op), float(ob[1])])
	var track: Dictionary = {}
	var closest: Dictionary = {}
	var worked: Dictionary = {}
	var cashed: Array = [0.0, 0]
	var on_cell: Callable = func(c: int) -> void:
		if crew.nearest_hub(crew.grid.centers[c]) == hub:
			worked[c] = true
	var on_cash: Callable = func(v: float) -> void:
		cashed[0] += v
		cashed[1] += 1
	crew.cell_worked.connect(on_cell)
	crew.bale_cashed.connect(on_cash)
	var inside: Dictionary = {}
	var grazes: Dictionary = {}
	var stall: Dictionary = {}
	var lastp: Dictionary = {}
	var still: Dictionary = {}
	var modes: Dictionary = {}
	var old_ts: float = Engine.time_scale
	Engine.time_scale = 4.0
	var t: float = 0.0
	while t < lane_s:
		await tree.create_timer(0.5, true, false, false).timeout
		t += 0.5
		for u: Dictionary in made:
			var nm: String = "%s %s" % [u["type"], u["name"]]
			var d: Vector3 = crew.unit_dir(u)
			var gp: Vector3 = crew.surface.ground(d)
			var lp: Vector3 = _loc(gp)
			if args.has("chk-track") and str(u["type"]) == "haulbug":
				var tr_line: String = "%.1f %s %s" % [t, u["mode"], _v2(gp)]
				print("%s track %s" % [TAG, tr_line])
			modes[nm + ":" + str(u["mode"])] = int(modes.get(nm + ":" + str(u["mode"]), 0)) + 1
			if absf(lp.x) < 25.0 and absf(lp.z) < 25.0 and crew._inside_building(d, 0.0):
				# Graze: the centre inside a building circle. Deep: inside 0.7 of its radius, the
				# rule of the game's own --bot-motion probe (robots/sphere/crew_probe.gd: "inside the box").
				var deep: bool = false
				for ob: Array in crew.swarm.obstacles_near(d, 0.05):
					if d.angle_to(ob[0]) * crew.surface.radius < float(ob[1]) * 0.7:
						deep = true
				grazes[nm] = int(grazes.get(nm, 0)) + 1
				if deep:
					inside[nm] = int(inside.get(nm, 0)) + 1
				if int(grazes[nm]) <= 6:
					var why: Array[String] = []
					for ob: Array in crew.swarm.obstacles_near(d, 0.05):
						var cdist: float = d.angle_to(ob[0]) * crew.surface.radius
						if cdist < float(ob[1]):
							why.append("circle at %s r %.2f m, robot %.2f m from its centre" % [_v2(crew.surface.ground(ob[0])), float(ob[1]), cdist])
					var space: PhysicsDirectSpaceState3D = (w as Node3D).get_world_3d().direct_space_state
					var q := PhysicsShapeQueryParameters3D.new()
					var ball := SphereShape3D.new()
					ball.radius = 0.25
					q.shape = ball
					q.collision_mask = PhysLayers.SOLID
					q.transform = Transform3D(Basis(), gp + gp.normalized() * 0.5)
					var cols: Array[String] = []
					for r: Dictionary in space.intersect_shape(q, 8):
						if r["collider"] is Node and not str((r["collider"] as Node).get_path()).contains("Streamer"):
							cols.append(str((r["collider"] as Node).get_path()).right(70))
					var goal_s: String = "-"
					for bl: Dictionary in crew.bales:
						if int(bl["id"]) == int(u["bale"]):
							goal_s = "bale %d at %s" % [int(bl["id"]), _v2(crew.surface.ground(bl.get("dir", crew.grid.centers[int(bl["cell"])])))]
					var steer: String = ""
					if crew.is_near(u):
						var sb: SphereBot = u["bot"]
						steer = "goal %s, path %d pts%s, avoid_static %s, working %s" % [_v2(crew.surface.ground(sb.goal)) if sb.has_goal() else "-", sb.path.size(),
							(" next " + _v2(crew.surface.ground(sb.path[0]))) if not sb.path.is_empty() else "", str(sb.avoid_static), str(sb.working)]
					print("%s lane t %.1f: %s (%s) inside a crew obstacle at %s: %s; solid colliders at 0.5 m: %s; near %s; target %s; %s" % [TAG, t, nm, u["mode"], _v2(gp), "; ".join(why), str(cols), "yes" if crew.is_near(u) else "no (far sim)", goal_s, steer])
			for s: Dictionary in st:
				var dd: float = _flat(gp, s["pos"])
				var key: String = "%s|%s" % [nm, s["name"]]
				if dd < float(closest.get(key, INF)):
					closest[key] = dd
			if lastp.has(nm) and (lastp[nm] as Vector3).distance_to(gp) < 0.05 and str(u["mode"]) != "idle":
				still[nm] = int(still.get(nm, 0)) + 1
				if int(still[nm]) == 10:
					stall[nm] = int(stall.get(nm, 0)) + 1
					print("%s lane t %.0f: %s (%s) has not moved for 10 s at %s" % [TAG, t, nm, u["mode"], _v2(gp)])
			else:
				still[nm] = 0
			lastp[nm] = gp
	Engine.time_scale = old_ts
	crew.cell_worked.disconnect(on_cell)
	crew.bale_cashed.disconnect(on_cash)
	print("%s lane: %d hexes of this base worked, %d bales sold for %.0f cubes in %.0f game s; robots of this base %d" % [TAG, worked.size(), int(cashed[1]), float(cashed[0]), lane_s, int(hp.crew_summary(site).get("robots", 0))])
	print("%s lane: modes (samples) %s" % [TAG, str(modes)])
	print("%s lane: samples every 0.5 game s; centre in a building circle (graze) %s, inside 0.7 r (deep) %s, 10 s stalls %s" % [TAG, str(grazes), str(inside), str(stall)])
	for k: String in closest:
		print("%s lane closest pass %s: %.1f m" % [TAG, k, float(closest[k])])
	for u: Dictionary in made:
		print("%s lane end: %s %s mode %s idle '%s' at %s" % [TAG, u["type"], u["name"], u["mode"], str(u.get("idle", "")), _v2(crew.surface.ground(crew.unit_dir(u)))])
	_check(worked.size() >= 1, "lane: the Scoopie works this base's hexes (%d)" % worked.size())
	_check(int(cashed[1]) >= 1, "lane: a bale is sold (%d, %.0f cubes)" % [int(cashed[1]), float(cashed[0])])
	_check(inside.is_empty(), "lane: no robot deep inside a building near the yard (0.7 r rule) (%s)" % str(inside))
	_check(stall.is_empty(), "lane: no robot stands still 10 s while busy (%s)" % str(stall))


# --- helpers -----------------------------------------------------------------------------------

func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _loc(pw: Vector3) -> Vector3:
	return inv * pw


func _g(x: float, z: float) -> Vector3:
	var d: Vector3 = (so.sites.sm.pad_xf(site) * Vector3(x, 0.0, z)).normalized()
	return so.globe.terrain.ground(d)


func _v2(pw: Vector3) -> String:
	var l: Vector3 = _loc(pw)
	return "(%.2f, %.2f)" % [l.x, l.z]


func _flat(a: Vector3, b: Vector3) -> float:
	var u: Vector3 = a.normalized()
	var v: Vector3 = b - a
	return (v - u * v.dot(u)).length()


func _place(g: Vector3, fwd_raw: Vector3) -> void:
	var p: Patch = w.get("patch") as Patch
	var up: Vector3 = g.normalized()
	var fwd: Vector3 = (fwd_raw - up * fwd_raw.dot(up)).normalized()
	p.place_on_sphere(g, fwd)
	so.cam.reset_frame(fwd)
	if so.cam.has_method("snap"):
		so.cam.snap()


func _stick(y: float) -> void:
	var m := InputEventJoypadMotion.new()
	m.device = 0
	m.axis = JOY_AXIS_LEFT_Y
	m.axis_value = y
	Input.parse_input_event(m)
	Input.flush_buffered_events()


func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _money(c: float, pz: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(c)
	GameState.currencies["parts"] = BigNum.from_float(pz)
	EventBus.currency_changed.emit("cubes", GameState.currencies["cubes"])
	EventBus.currency_changed.emit("parts", GameState.currencies["parts"])


func _wait_s(s: float) -> void:
	await tree.create_timer(s, true, false, true).timeout


func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		fails.append(what)


func _fail(what: String) -> void:
	_check(false, what)


func _end() -> void:
	print("%s %s" % [TAG, "ALL PASS" if fails.is_empty() else "FAILED %d: %s" % [fails.size(), " | ".join(fails)]])
	tree.quit(0 if fails.is_empty() else 1)
