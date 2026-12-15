extends RefCounted
## [claude Q08-Q11] The steps of tools/claude/q08_probe.gd (a -s script cannot name autoloads).

const MIN_CLEAR_M: float = 1.0      # walk_travel's own rule: never through a building
const NOSE_MIN: float = 0.9         # walk_travel: flies nose first
const PAD_SKY_M: float = 40.0       # nothing over the pad this low
const PAD_HALF_M: float = 5.0       # the four corner rays

var t: SceneTree


func _find_so() -> SliceOrbit:
	var stack: Array[Node] = [t.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is SliceOrbit:
			return n
		stack.append_array(n.get_children())
	return null


func run(tree: SceneTree) -> void:
	t = tree
	var so: SliceOrbit = null
	for k: int in 600:
		so = _find_so()
		if so != null and so.w != null and not bool(so.w.get("building")) and so.sites != null and so.sites.hop != null and so.globe != null:
			break
		await t.create_timer(0.5).timeout
	if so == null or so.sites == null:
		print("[q08] FAIL the world never came up")
		t.quit(1)
		return
	await t.create_timer(4.0).timeout
	var os_: OrbitSites = so.sites
	var sm: SiteManager = os_.sm
	var hop: HubHop = os_.hop
	var p: Patch = so.w.get("patch") as Patch
	var only: String = DevHooks.get_s("q08-sites", "")
	var order: Array[int] = []
	for i: int in range(1, sm.sites.size()):
		if str(sm.sites[i].get("kind", "hub")) == "hub" and (only == "" or str(i) in only.split(",")):
			order.append(i)
	order.append(0)  # and home last
	print("[q08] planet %s: %d hops %s" % [sm.planet_id, order.size(), str(order)])
	var fails: int = 0
	var worst: Dictionary = {}
	var from_i: int = sm.nearest if sm.nearest >= 0 else 0
	for to_i: int in order:
		if to_i == from_i:
			continue
		hop.clear_min = INF
		hop.nose_dot_min = 1.0
		var ok: bool = await hop.hop_with(sm, p, so.cam, so.globe.terrain, from_i, to_i)
		for f: int in 6:
			await t.physics_frame
		var name: String = str(HubPlan.entry(sm.planet_id, to_i).get("name", sm.sites[to_i].get("id", "?"))) if HubPlan.has_plan(sm.planet_id) else str(sm.sites[to_i].get("id", "?"))
		var pad: Transform3D = sm.pad_xf(to_i)
		var up: Vector3 = pad.origin.normalized()
		var space: PhysicsDirectSpaceState3D = so.w.get_viewport().get_world_3d().direct_space_state
		var ex: Array[RID] = []
		var ship: ShipModel = hop.parked()
		if ship:
			for co: Node in ship.find_children("*", "CollisionObject3D", true, false):
				ex.append((co as CollisionObject3D).get_rid())
		ex.append(p.get_rid())
		var over: float = INF
		var over_what: String = ""
		for c: Vector2 in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var at: Vector3 = pad * Vector3(c.x * PAD_HALF_M, 0.0, c.y * PAD_HALF_M)
			var q := PhysicsRayQueryParameters3D.create(at + up * 1.0, at + up * PAD_SKY_M)
			q.exclude = ex
			var h: Dictionary = space.intersect_ray(q)
			if not h.is_empty():
				var hh: float = ((h["position"] as Vector3) - at).dot(up)
				if hh < over:
					over = hh
					over_what = str((h["collider"] as Node).get_path()) if h["collider"] is Node else "?"
		# The globe's ground colliders stream in round Lumi a few frames after a landing (sphere_streamer
		# collide_m): wait up to 60 s for any ground under the pad before measuring, and say how long it took.
		var waited := 0
		while waited < 3600:
			var wq := PhysicsRayQueryParameters3D.create(pad * Vector3(0.05, 0, 0.05) + up * 12.0, pad * Vector3(0.05, 0, 0.05) - up * 80.0)
			wq.exclude = ex
			if not space.intersect_ray(wq).is_empty():
				break
			await t.physics_frame
			waited += 1
		if waited > 0:
			print("[q08]   site %d: ground under the pad showed up %d physics frames after landing%s" % [to_i, waited, " (never, 60 s)" if waited >= 3600 else ""])
		# What the ship stands on: the first solid under the pad's middle, from 12 m up.
		var dq := PhysicsRayQueryParameters3D.create(pad.origin + up * 12.0, pad.origin - up * 6.0)
		dq.exclude = ex
		var dh: Dictionary = space.intersect_ray(dq)
		if dh.is_empty():
			# A ray straight down a vertex or edge of a trimesh can slip through (seen on Rime 8 and 13, where
			# rays 5 cm off the middle, or from 1 m up, all hit). Try 5 cm off before calling it a hole.
			for o: Vector3 in [Vector3(0.05, 0, 0), Vector3(0, 0, 0.05), Vector3(-0.05, 0, -0.05)]:
				var oq := PhysicsRayQueryParameters3D.create(pad * o + up * 12.0, pad * o - up * 6.0)
				oq.exclude = ex
				dh = space.intersect_ray(oq)
				if not dh.is_empty():
					break
		var deck: float = ((dh["position"] as Vector3) - pad.origin).dot(up) if not dh.is_empty() else NAN
		var deck_note := ""
		if is_nan(deck):
			# Nothing solid within 6 m under the pad: look 80 m down and name what is there (a hole or no collider).
			var dq2 := PhysicsRayQueryParameters3D.create(pad.origin + up * 12.0, pad.origin - up * 80.0)
			dq2.exclude = ex
			var dh2: Dictionary = space.intersect_ray(dq2)
			if dh2.is_empty():
				deck_note = ("nothing solid under the pad down to 80 m (the ship stands on no collider)")
			else:
				deck_note = ("nothing solid under the pad for %.1f m (first: %s)" % [-((dh2["position"] as Vector3) - pad.origin).dot(up), str((dh2["collider"] as Node).get_path()) if dh2["collider"] is Node else "?"])
		if deck_note != "":
			# Where round the pad is there ground? Rays every 2 m out to 10 m on 8 headings, and from 1 m up only.
			var rows: Array[String] = []
			for r_m: float in [0.0, 2.0, 4.0, 6.0, 10.0]:
				var hits := 0
				var tot := 0
				for k in 8:
					var a := TAU * k / 8.0
					var at2: Vector3 = pad * Vector3(cos(a) * r_m, 0.0, sin(a) * r_m)
					for top: float in [1.0, 12.0]:
						var rq := PhysicsRayQueryParameters3D.create(at2 + up * top, at2 - up * 6.0)
						rq.exclude = ex
						rq.hit_back_faces = true
						tot += 1
						if not space.intersect_ray(rq).is_empty():
							hits += 1
				rows.append("%.0fm %d/%d" % [r_m, hits, tot])
			print("[q08]   ground rays round site %d's pad (hits/rays): %s" % [to_i, ", ".join(rows)])
			# The middle, from several heights, back faces and inside hits on: what is there and how high.
			for top: float in [40.0, 12.0, 3.0, 1.0, 0.2]:
				var mq := PhysicsRayQueryParameters3D.create(pad.origin + up * top, pad.origin - up * 80.0)
				mq.exclude = ex
				mq.hit_back_faces = true
				mq.hit_from_inside = true
				var mh: Dictionary = space.intersect_ray(mq)
				print("[q08]     from %4.1f m up: %s" % [top, "nothing" if mh.is_empty() else "%+.2f m %s" % [((mh["position"] as Vector3) - pad.origin).dot(up), str((mh["collider"] as Node).get_path()) if mh["collider"] is Node else "?"]])
			var lp: Vector3 = p.global_position
			print("[q08]     Lumi stands %+.2f m off the pad's plane, on_floor %s" % [(lp - pad.origin).dot(up), str(p.is_on_floor())])
			var lq := PhysicsRayQueryParameters3D.create(lp + up * 2.0, lp - up * 20.0)
			lq.exclude = ex
			var lh: Dictionary = space.intersect_ray(lq)
			print("[q08]     under Lumi: %s" % ("nothing" if lh.is_empty() else "%+.2f m %s" % [((lh["position"] as Vector3) - lp).dot(up), str((lh["collider"] as Node).get_path()) if lh["collider"] is Node else "?"]))
			var sph := SphereShape3D.new()
			sph.radius = 15.0
			var sp := PhysicsShapeQueryParameters3D.new()
			sp.shape = sph
			sp.transform = Transform3D(Basis(), pad.origin)
			sp.exclude = ex
			var names: Array[String] = []
			for r: Dictionary in space.intersect_shape(sp, 24):
				names.append(str((r["collider"] as Node).get_path()) if r["collider"] is Node else "?")
			print("[q08]     colliders within 15 m: %s" % ", ".join(names))
			var ss: Variant = so.globe.get("streamer") if so.globe else null
			if ss and ss.get("stats") is Dictionary:
				print("[q08]     streamer stats: %s" % str(ss.stats))
		var overlap: Array[String] = []
		if ship:
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = HubHop.solid_shape(ship)
			sq.transform = ship.global_transform.translated(up * 0.35)  # off its gear: the deck it stands on is not a hit
			sq.exclude = ex
			for r: Dictionary in space.intersect_shape(sq, 8):
				var col: Object = r.get("collider")
				var nm: String = str((col as Node).get_path()) if col is Node else "?"
				if not nm.contains("Terrain") and not nm.contains("Ground") and not nm.contains("Pad") and not overlap.has(nm):
					overlap.append(nm)
		var lumi_d: float = p.global_position.distance_to(pad.origin)
		var bad: Array[String] = []
		if deck_note != "":
			bad.append(deck_note)
		if not ok:
			bad.append("hop refused")
		if hop.clear_min < MIN_CLEAR_M:
			bad.append("clearance %.1f m" % hop.clear_min)
		if hop.nose_dot_min < NOSE_MIN:
			bad.append("nose %.2f" % hop.nose_dot_min)
		if over < PAD_SKY_M:
			bad.append("something %.1f m over the pad (%s)" % [over, over_what])
		if not overlap.is_empty():
			bad.append("parked ship overlaps %s" % ", ".join(overlap))
		if not is_nan(deck) and absf(deck) > 0.3:
			bad.append("the ground under the pad is %.2f m %s the pad (the ship %s)" % [absf(deck), "above" if deck > 0 else "below", "sinks into it" if deck > 0 else "floats over it"])
		if lumi_d > 12.0:
			bad.append("Lumi %.1f m from the pad" % lumi_d)
		var yaw: float = rad_to_deg(atan2(pad.basis.z.dot(SphereGrid.frame(up).x), pad.basis.z.dot(SphereGrid.frame(up).z)))
		print("[q08] site %d %s (from %d): %s  least clearance %.1f m, nose %.2f, pad sky %s, Lumi %.1f m from pad, ground under the pad %+.2f m; pad at dir (%.4f, %.4f, %.4f) yaw %.0f deg%s" % [
			to_i, name, from_i, "PASS" if bad.is_empty() else "FAIL", hop.clear_min, hop.nose_dot_min,
			("clear to %.0f m" % PAD_SKY_M) if over == INF else ("%.1f m" % over), lumi_d, deck, up.x, up.y, up.z, yaw,
			"" if bad.is_empty() else "  <- " + "; ".join(bad)])
		if not bad.is_empty():
			fails += 1
		if worst.is_empty() or hop.clear_min < float(worst["clear"]):
			worst = {"site": to_i, "name": name, "clear": hop.clear_min}
		from_i = to_i if ok else from_i
		await t.create_timer(1.0).timeout
	if not worst.is_empty():
		print("[q08] least clearance on %s: site %d %s, %.1f m" % [sm.planet_id, worst["site"], worst["name"], worst["clear"]])
	print("[q08] %s (%d of %d sites flagged)" % ["PASS" if fails == 0 else "FAIL", fails, order.size()])
	t.quit(0 if fails == 0 else 1)
