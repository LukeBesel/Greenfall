class_name TargetAudit
extends RefCounted
## [v4world] Dev: --target-reach. Owner playtest 3 #55: every collectible and objective target on
## the globe must be reachable. Builds each hub site in turn (as --site-reach does), stands the hub
## frame there so its outposts and eggs are placed as in play, lets the hub's cells
## materialize round its pad (parts, wrecks), then tests every target with TargetReach (with the
## colliders loaded): memory shards (where each surfaces), CDs (where each would turn up, every
## 3rd hex), outposts, eggs and gnomes, the First Seed greenhouse, buried parts,
## the hub's build anchors (SiteReach.audit), no shut-in pocket round each outpost (TargetReach.pockets), and the purple beacon's point for raw hex centres
## (TargetReach.beacon_point, every 3rd hex). Prints a [targets] line per hub and kind, the
## failures, and "[targets] N unreachable" with PASS/FAIL; exits 1 on any failure.
## [v11jump] Also per hub: no spot Lumi's hop gets into and not out of (planet/sites/jump_reach.gd).
## Run: godot --headless --path . -- --fresh --orbit --target-reach

const CD_EVERY: int = 3


## [v15qa] A site is ready to be measured when its own after-build work is done: SiteManager's
## footprint probe (cells under its buildings go clean: that changes which hexes count) and its
## anchor fix, which runs spread over frames with SiteReach's shared budget. Measured before that,
## the numbers moved with the machine's load: hub 1's walkable area read 15500 / 14665 / 11411 /
## 10399 m2 on one tree, and the targets 1423 or 1426 (art guard, 8 Dec). Waits for
## `SiteManager.probed[i]`, then three physics frames; prints how long it waited.
static func site_settled(sm: SiteManager, i: int, tree: SceneTree) -> void:
	var t0: int = Time.get_ticks_msec()
	while (not sm.probed.has(i) or BuildBudget.active()) and Time.get_ticks_msec() - t0 < 180000:
		await tree.process_frame
	for k: int in 6:
		await tree.physics_frame
	if not sm.probed.has(i):
		print("[settle] FAIL hub %d: its footprint probe did not finish in 180 s; the numbers below are not to be trusted" % i)
	elif DevHooks.has("settle-log"):
		print("[settle] hub %d ready after %d ms" % [i, Time.get_ticks_msec() - t0])
		census(sm, i)


## --settle-log: what is solid round hub i's pad right now, by owner: enabled collision shapes
## within 130 m, counted per top node under the world (two runs that differ here differ in what
## they measure).
static func census(sm: SiteManager, i: int) -> void:
	var pad: Vector3 = sm.pad_xf(i).origin
	var root: Node = sm.get_tree().current_scene
	var by: Dictionary = {}
	for n: Node in root.find_children("*", "CollisionShape3D", true, false):
		var cs: CollisionShape3D = n
		if cs.disabled or cs.shape == null or not cs.is_inside_tree() or cs.global_position.distance_to(pad) > 130.0:
			continue
		var top: Node = cs
		var path: Array[String] = []
		while top.get_parent() != null and top.get_parent() != root:
			top = top.get_parent()
			path.push_front(str(top.name))
		var key: String = "/".join(path.slice(0, 4))
		by[key] = int(by.get(key, 0)) + 1
	var keys: Array = by.keys()
	keys.sort()
	for k: String in keys:
		print("[settle]   hub %d  %5d  %s" % [i, int(by[k]), k])


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(DevHooks.get_f("target-reach", 3.0)).timeout
	while so.hub_frame == null or bool(so.w.get("building")):  # [v6qa] a slow load (busy box) outlasted the 3 s timer: hub_frame was still null
		await tree.process_frame
	var sm: SiteManager = so.globe.site_manager
	SiteManager.probe_at_once = true  # [v15qa] see site_settled
	var hf: HubFrame = so.hub_frame
	var patch: Node3D = so.w.get("patch")
	var t_all: int = Time.get_ticks_msec()
	var bad: Array[String] = []
	var notes: Array[String] = []  # [v8fix] pockets inside outpost ruins (info)
	var total: int = 0
	var hubs: int = sm.sites.size() if not DevHooks.has("target-reach-hubs") else mini(sm.sites.size(), int(DevHooks.get_f("target-reach-hubs", 1.0)))
	for i: int in hubs:
		var p: SitePrefab = sm.build_hub(i, true)
		if not p.is_built:
			await p.rebuilt
		# Lumi on the hub's pad: the cells round it materialize (parts, wrecks), colliders load.
		# [v15qa] Before the wait below, not after it: with Lumi still at the last hub's outpost the
		# site manager frees a far hub it was just asked to build (and builds it again later), and the
		# audit held a freed site.
		var pad: Transform3D = sm.pad_xf(i)
		patch.global_position = so.globe.terrain.ground(pad.origin.normalized()) + pad.origin.normalized() * 0.3
		await site_settled(sm, i, tree)  # [v15qa]
		if not is_instance_valid(p) or sm.prefab(i) != p:
			bad.append("hub %d: its site was freed and built again while the audit waited" % i)
			p = sm.prefab(i)
			if p == null:
				continue
		pad = sm.pad_xf(i)
		patch.global_position = so.globe.terrain.ground(pad.origin.normalized()) + pad.origin.normalized() * 0.3
		for k: int in 20:
			await tree.process_frame
		# [v15qa] The ground round him comes in over frames (the streamer's ring, then each cell's
		# pieces a few ms a frame). Counting while it did gave 18 or 19 buried parts at hub 1 from run
		# to run. Wait until the pad's own cell is in the ring, then fill every near cell now.
		var pad_cell: int = so.globe.grid.cell_at(pad.origin)
		var t_ring: int = Time.get_ticks_msec()
		while not so.globe.streamer.is_near(pad_cell) and Time.get_ticks_msec() - t_ring < 60000:
			await tree.process_frame
		so.globe.refresh_junk_now()
		for k: int in 3:
			await tree.physics_frame
		if hf.hub != i:
			hf._set_hub(i)
			for k: int in 4:
				await tree.process_frame
		var t_wait: int = Time.get_ticks_msec()  # [v8fix] the frame's systems build over frames (a play budget): outposts were 0 past hub 0
		while Time.get_ticks_msec() - t_wait < 60000 and (bool(hf.get("_switching")) or hf.node("Outposts") == null or bool(hf.node("Outposts").get("building"))):
			await tree.process_frame
		var counts: Dictionary = {}
		var fails: Array[String] = []
		var check := func(kind: String, at: Vector3, own: Node) -> void:
			var t: TargetReach = TargetReach.for_world(so.w, true, own)
			var r: String = t.reach(at)
			counts[kind] = int(counts.get(kind, 0)) + 1
			if r != "":
				fails.append("%s@%s(%s)" % [kind, _where(so, i, at), r])
		var outs: Node = hf.node("Outposts")
		if outs is Outposts:
			for o: Outpost in (outs as Outposts).items:
				check.call("outpost", o.anchor.global_position if o.get("anchor") is Node3D else o.global_position, o)
		var eggs: Node = hf.node("EasterEggs")
		if eggs is EasterEggs:
			for e: Dictionary in (eggs as EasterEggs).placed:
				var en: Node3D = e["node"]
				check.call("gnome" if str(e.get("kind", "")).contains("gnome") else "egg", en.global_position, en)
		var cells: PackedInt32Array = hf.region()
		var cdf: Node = so.w.get_node_or_null("CdFinds")
		if cdf == null:
			cdf = so.w.find_child("CdFinds", true, false)
		var f: SphereField = so.globe.field
		var n_cd: int = 0
		for c: int in cells:
			if f.hex_hub[c] != 0 or f.is_water(c):
				continue
			n_cd += 1
			if n_cd % CD_EVERY == 0 and cdf != null and cdf.has_method("spot"):
				check.call("cd", cdf.call("spot", c, false), null)
			if n_cd % CD_EVERY == 1:  # the beam on a raw hex centre (inside a building or not) stands on open ground
				check.call("beacon", TargetReach.beacon_point(so.w, f.hex_center(c)), null)
			if f.materialized[c] != 0:
				for pi: int in f.parts_in(c) if f.has_method("parts_in") else []:
					if f.part_found[pi] == 0:
						check.call("part", f.part_pos[pi], null)
		if i == 0:
			if cdf != null and cdf.has_method("first_spot") and (cdf.call("first_spot") as Vector3).is_finite():  # [v10snd]
				var fsp: Vector3 = cdf.call("first_spot")
				check.call("first_cd", fsp - fsp.normalized() * 0.55, null)
			elif cdf != null and cdf.has_method("first_hex") and not Tunes.first_cd_found():  # not put out yet: where it will lie
				var fh: int = cdf.call("first_hex")
				if fh >= 0:
					check.call("first_cd", cdf.call("spot", fh, false), null)
				else:
					fails.append("first_cd(no dirty hex by the bin to lie in)")
			var fs: Variant = so.w.get("first_seed")
			if fs is FirstSeed:
				check.call("first_seed", (fs as FirstSeed).greenhouse_point(), fs as Node)
		var sh: Variant = so.w.get("shards")
		if sh is ShardSystem:  # the start region's shards at hub 0, each base's own shard at its hub
			for hid: int in (sh as ShardSystem)._placed:
				if int((sh as ShardSystem).site_of.get(hid, 0)) == i:
					check.call("shard", (sh as ShardSystem).spot(hid), null)
		if outs is Outposts:  # last: it moves Lumi off the pad
			# [v8fix] No junk heap or junk piece collider inside an outpost's ruin (Lumi stood by it, so
			# its cells, heaps and junk colliders are made): the Gantry Works bot trap was a heap
			# wedged in among the ruin's colliders (Outposts._clear_heaps).
			for o: Outpost in (outs as Outposts).items:
				var up: Vector3 = o.global_position.normalized()
				patch.global_position = so.globe.terrain.ground((o.global_position + o.global_basis.z * 9.0).normalized()) + up * 0.3
				for k: int in 20:
					await tree.process_frame
				for k: int in 3:
					await tree.physics_frame
				counts["outpost_ground"] = int(counts.get("outpost_ground", 0)) + 1
				var junk: Array[String] = _junk_in_ruin(so, o)
				if not junk.is_empty():
					fails.append("outpost_ground@%s(%s)" % [_where(so, i, o.global_position), ", ".join(junk)])
				# Pockets the ruin's own pieces close off (Lumi can't walk in; noted, not failed).
				var shut: int = TargetReach.for_world(so.w, true, patch).pockets(o.global_position)
				if shut > 0:
					notes.append("hub %d %s: %d" % [i, _where(so, i, o.global_position), shut])
		# [v11jump] No spot in the hub's town that a hop gets into and not out of (JumpReach). Lumi back
		# on the pad first: the junk colliders round it are the ones a player meets.
		patch.global_position = so.globe.terrain.ground(pad.origin.normalized()) + pad.origin.normalized() * 0.3
		for k: int in 6:
			await tree.physics_frame
		var jr := JumpReach.new(so.w.get_world_3d().direct_space_state, so.globe.terrain, so.globe.field, p.global_transform, (VerdanceSite.TOWN_R if i == 0 else VerdanceSite.HUB_TOWN_R) + 14.0)
		var pl: Vector3 = p.global_transform.affine_inverse() * pad.origin
		var jres: Dictionary = jr.run(_free_start(jr, Vector2(pl.x, pl.z)))
		for line: String in JumpReach.report("[targets] hub %d" % i, jres):
			print(line)
		counts["hop_trap_check"] = 1
		if jres.has("error"):
			fails.append("hop(%s)" % str(jres["error"]))
		for e: Array in jres.get("bad_traps", []):
			fails.append("hop_trap@(%.0f,%.0f)" % [(e[1] as Vector2).x, (e[1] as Vector2).y])
		await SiteReach.fix_anchors(p, so.globe.terrain)
		var ra: Dictionary = await SiteReach.audit(p, so.globe.terrain)
		if not ra.is_empty():
			counts["anchor"] = (ra["anchors"] as Dictionary).size()
			for nm: String in ra["cut"]:
				fails.append("anchor %s" % nm)
		var n: int = 0
		var parts: PackedStringArray = []
		for k2: String in counts:
			n += int(counts[k2])
			parts.append("%s %d" % [k2, int(counts[k2])])
		total += n
		print("[targets] hub %d (%s): %d targets (%s), %d unreachable%s" % [i, p.site_id, n, ", ".join(parts), fails.size(),
			"" if fails.is_empty() else ": " + ", ".join(fails.slice(0, 14))])
		bad.append_array(fails)
		if i > 0:
			sm.free_hub(i)
			await tree.process_frame
	print("[targets] %d targets on %d hubs, %d unreachable (%d ms)" % [total, hubs, bad.size(), Time.get_ticks_msec() - t_all])
	if not notes.is_empty():
		print("[targets] note: shut-in spots inside outpost ruins (0.5 m grid, can't be walked into): %s" % ", ".join(notes))
	print("[targets] %s" % ("PASS" if bad.is_empty() else "FAIL"))
	tree.quit(0 if bad.is_empty() else 1)


## [v11jump] A free ground cell at or near `at` (site-local) for the hop audit to start from.
static func _free_start(jr: JumpReach, at: Vector2) -> Vector2:
	for r: float in [0.0, 2.0, 4.0, 6.0, 9.0, 12.0]:
		for k: int in (1 if r == 0.0 else 12):
			var q: Vector2 = at + Vector2.from_angle(TAU * k / 12.0) * r
			var c: int = jr.cell_of(q.x, q.y)
			if c >= 0 and not jr.levels(c).is_empty() and jr.levels(c)[jr.levels(c).size() - 1] == 0.0:
				return q
	return at


## [v8fix] Junk colliders (heaps, big pieces) standing on an outpost's ruin footprint
## (Outposts.RUIN_FOOT, in the outpost's frame): names of what is there, empty when clear.
static func _junk_in_ruin(so: SliceOrbit, o: Outpost) -> Array[String]:
	var out: Array[String] = []
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 7.5
	q.shape = sph
	q.collision_mask = PhysLayers.SOLID
	q.transform = Transform3D(Basis(), o.global_position)
	var jv: Node = so.globe.junk_view
	for hit: Dictionary in so.w.get_world_3d().direct_space_state.intersect_shape(q, 64):
		var co: CollisionObject3D = hit.get("collider") as CollisionObject3D
		if co == null or not jv.is_ancestor_of(co):
			continue
		var own: Object = co.shape_owner_get_owner(co.shape_find_owner(int(hit.get("shape", 0))))
		var at: Vector3 = o.to_local((own as Node3D).global_position if own is Node3D else co.global_position)
		if Outposts.RUIN_FOOT.has_point(Vector2(at.x, at.z)):
			out.append("%s at (%.1f,%.1f)" % [co.name, at.x, at.z])
	return out


static func _where(so: SliceOrbit, i: int, at: Vector3) -> String:
	var lp: Vector3 = (so.globe.sites[i]["transform"] as Transform3D).affine_inverse() * at
	return "(%.0f,%.0f)" % [lp.x, lp.z]
