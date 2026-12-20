extends GutTest
## O226: collision support at every Tidewell rocket berth across base levels (site stage 0/1/2)
## and restoration (sea clarity, floating junk). Real SitePrefab + SiteBuilders.configure, the
## live restyler (SitePrefab.set_state -> TideSite.set_state) and a fresh build per state.
## Probe: rays on PhysLayers.SOLID from SiteReach.FLOOR_UP_M above the pad plane, on a 0.5 m grid
## over the 14 x 14 m pad, the HubHop.STEP_OFF spot and every berth ramp lane.

const STATES: Array = [[1, 0.0], [2, 0.2], [3, 0.5], [4, 0.8], [5, 1.0], [3, 0.35], [1, 0.0]]
var lines: PackedStringArray = []


func _prefab(hub: int) -> SitePrefab:
	var root := SitePrefab.new()
	add_child_autofree(root)
	root.position = Vector3(400.0 * hub, 30.0, -300.0)
	root.planet_id = "tidewell"
	root.site_id = SiteBuilders.site_for_hub("tidewell", hub)
	var seed_v := int(GlobeSpec.of("tidewell").get("seed", 4471))
	assert_true(SiteBuilders.configure(root, {"hub_index": hub, "seed": seed_v}))
	return root


func _points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 29:
		for j in 29:
			out.append(Vector3(-7.0 + 0.5 * i, 0, -7.0 + 0.5 * j))
	out.append(HubHop.STEP_OFF)
	# Ramp lanes on all four sides (whatever a site has), 6..11 m out.
	for a: float in [0.0, PI * 0.5, PI, -PI * 0.5]:
		for lane: float in [-3.0, 0.0, 3.0]:
			for k in 11:
				out.append(Basis(Vector3.UP, a) * Vector3(lane, 0, 6.0 + 0.5 * k))
	return out


## [hit 0/1, y above pad (mm), collider path] for every probe point, in the pad frame.
func _profile(p: SitePrefab) -> Array:
	var space := p.get_world_3d().direct_space_state
	var pad := p.anchor_xf("rocket_pad")
	var out: Array = []
	for at: Vector3 in _points():
		var w: Vector3 = pad * at
		var up: Vector3 = pad.basis.y.normalized()
		var q := PhysicsRayQueryParameters3D.create(w + up * SiteReach.FLOOR_UP_M, w - up * 2.0, PhysLayers.SOLID)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			out.append([0, 0, ""])
		else:
			var y: float = ((hit.position as Vector3) - w).dot(up)
			out.append([1, int(round(y * 1000.0)), str(p.get_path_to(hit.collider as Node))])
	return out


func _bodies(p: SitePrefab) -> int:
	return p.find_children("*", "CollisionObject3D", true, false).size()


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _diff(a: Array, b: Array) -> int:
	var n: int = 0
	for i in a.size():
		if a[i][0] != b[i][0] or absi(int(a[i][1]) - int(b[i][1])) > 2:
			n += 1
	return n


func test_berth_support_is_identical_in_every_stage_and_restoration() -> void:
	var pts: Array[Vector3] = _points()
	for hub: int in 12:
		var p := _prefab(hub)
		p.set_state(1, 0.0)
		await p.build()
		await _settle()
		var base: Array = _profile(p)
		var base_bodies: int = _bodies(p)
		var pad_l: Transform3D = p.anchor_local("rocket_pad")
		# The pad itself: center, 4 corners and the step-off spot.
		var core: Array = []
		for k: int in [14 * 29 + 14, 4 * 29 + 4, 4 * 29 + 24, 24 * 29 + 4, 24 * 29 + 24, pts.size() - 133]:
			core.append(base[k])
		var under := 0
		for k: int in 29 * 29:
			if base[k][0] == 1 and absi(int(base[k][1])) <= 40:
				under += 1
		lines.append("[o226] hub %d %s pad %s yaw %.2f: deck cells at pad height %d/841, center %s step-off %s bodies %d" % [hub, p.site_id, str(pad_l.origin.snapped(Vector3.ONE * 0.01)), pad_l.basis.get_euler().y, under, str(core[0]), str(core[5]), base_bodies])
		for st: Array in STATES:
			p.set_state(int(st[0]), float(st[1]))
			await _settle()
			var prof: Array = _profile(p)
			var d: int = _diff(base, prof)
			assert_eq(d, 0, "hub %d %s level %d restore %.2f: %d of %d probes changed" % [hub, p.site_id, st[0], st[1], d, prof.size()])
			assert_eq(_bodies(p), base_bodies, "hub %d restyle keeps the collider count" % hub)
			assert_eq(p.anchor_local("rocket_pad").origin.distance_to(pad_l.origin), 0.0, "hub %d pad anchor stays" % hub)
		# A fresh build at the top state (as Continue or a level change that rebuilds) matches too.
		p.stage = 5
		p.restoration = 1.0
		await p.build()
		await _settle()
		var fresh: Array = _profile(p)
		assert_eq(_diff(base, fresh), 0, "hub %d %s fresh build at level 5 matches level 1" % [hub, p.site_id])
		assert_eq(_bodies(p), base_bodies, "hub %d fresh build keeps the collider count" % hub)
		if p.site_id in TideSite.BERTHS:
			for k: int in [14 * 29 + 14, 4 * 29 + 4, 4 * 29 + 24, 24 * 29 + 4, 24 * 29 + 24]:
				assert_eq(int(base[k][0]), 1, "hub %d deck under the gear" % hub)
				assert_almost_eq(int(base[k][1]), 0, 30, "hub %d deck at pad height" % hub)
		p.queue_free()
		await _settle()
	for l in lines:
		print(l)


## Meshes that SitePrefab.collision_for turns into colliders while their stage group is hidden.
## collision_for skips `not mi.visible` (the node's own flag), but TideSite hides whole groups
## (Ruin / Green / Mid / Future parents), so the own flag stays true.
func _ghosts(p: SitePrefab) -> Array:
	var out: Array = []
	if p.body == null:
		return out
	for n: Node in p.content.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.visible or mi.has_meta("no_collide") or mi.mesh.get_aabb().size.y < SitePrefab.MIN_COLLIDE_H:
			continue
		if not mi.is_visible_in_tree():
			var ab: AABB = p.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
			out.append([str(p.content.get_path_to(mi)), ab])
	return out


func test_overhead_and_hidden_stage_colliders() -> void:
	for hub: int in [2, 4, 8]:
		var p := _prefab(hub)
		for st: Array in [[1, 0.0], [3, 0.5], [5, 1.0]]:
			p.stage = int(st[0])
			p.restoration = float(st[1])
			await p.build()
			await _settle()
			var g: Array = _ghosts(p)
			var walk_band := 0
			for e: Array in g:
				var ab: AABB = e[1]
				if ab.position.y < 2.0 and ab.end.y > 0.3:
					walk_band += 1
			var shapes: int = p.body.get_child_count() if p.body else -1
			print("[o226] hub %d %s built at level %d r %.1f: SiteBody shapes %d, from hidden stage groups %d (in Lumi's band %d) %s" % [hub, p.site_id, st[0], st[1], shapes, g.size(), walk_band, str(g.slice(0, 4))])
			# Overhead at the pad and at the step-off spot.
			var space := p.get_world_3d().direct_space_state
			var pad := p.anchor_xf("rocket_pad")
			for at: Vector3 in [Vector3.ZERO, HubHop.STEP_OFF]:
				var w: Vector3 = pad * at
				var q := PhysicsRayQueryParameters3D.create(w + Vector3.UP * 0.3, w + Vector3.UP * 40.0, 0xFFFFFFFF)
				q.hit_from_inside = false
				var hit := space.intersect_ray(q)
				var vis: Array = []
				for n: Node in p.content.find_children("*", "MeshInstance3D", true, false):
					var mi: MeshInstance3D = n
					if mi.mesh == null or not mi.is_visible_in_tree():
						continue
					var ab: AABB = p.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
					var l: Vector3 = p.global_transform.affine_inverse() * w
					if l.x > ab.position.x and l.x < ab.end.x and l.z > ab.position.z and l.z < ab.end.z and ab.position.y > l.y + 0.3 and ab.position.y < l.y + 30.0:
						vis.append("%s y %.1f..%.1f" % [mi.name, ab.position.y, ab.end.y])
				print("[o226]   overhead at %s: collider %s; visible mesh AABBs above %d %s" % [str(at), "none" if hit.is_empty() else "%s at +%.1f m" % [(hit.collider as Node).name, ((hit.position as Vector3) - w).y], vis.size(), str(vis.slice(0, 5))])
		p.queue_free()
		await _settle()
	pass_test("diagnostic")


## Top surface (site-local y) under each 0.5 m cell of a square, or -INF.
func _tops(p: SitePrefab, half: float) -> PackedFloat32Array:
	var space := p.get_world_3d().direct_space_state
	var out := PackedFloat32Array()
	var n: int = int(half * 4.0) + 1
	for i in n:
		for j in n:
			var l := Vector3(-half + 0.5 * i, 0, -half + 0.5 * j)
			var w: Vector3 = p.global_transform * l
			var q := PhysicsRayQueryParameters3D.create(w + Vector3.UP * 12.0, w + Vector3.DOWN * 6.0, PhysLayers.SOLID)
			var hit := space.intersect_ray(q)
			out.append(-INF if hit.is_empty() else ((hit.position as Vector3) - p.global_position).y)
	return out


func test_reef_hidden_stage_mesh_collides() -> void:
	for hub: int in [4, 8]:
		var p := _prefab(hub)
		for st: Array in [[1, 0.0], [5, 1.0]]:
			p.stage = int(st[0])
			p.restoration = float(st[1])
			await p.build()
			await _settle()
			var g: Array = _ghosts(p)
			var with_g: PackedFloat32Array = _tops(p, 40.0)
			# Switch off just the shapes cooked from hidden meshes.
			var hidden_faces: Array = []
			for e: Array in g:
				hidden_faces.append((p.content.get_node(NodePath(e[0])) as MeshInstance3D).mesh.get_faces())
			var off := 0
			for cs: Node in p.body.get_children():
				var shape := (cs as CollisionShape3D).shape as ConcavePolygonShape3D
				if shape and hidden_faces.has(shape.get_faces()):
					(cs as CollisionShape3D).disabled = true
					off += 1
			await _settle()
			var without: PackedFloat32Array = _tops(p, 40.0)
			var raised := 0
			var walls := 0
			var floors := 0
			var pad_l: Vector3 = p.anchor_local("rocket_pad").origin
			var near_pad := 0
			var n: int = 161
			for k in with_g.size():
				if with_g[k] == without[k]:
					continue
				raised += 1
				var base_y: float = maxf(without[k], 0.0)  # sea / terrain pad when no collider
				if with_g[k] - base_y > SiteReach.STEP_UP_M:
					walls += 1
					var l := Vector3(-40.0 + 0.5 * (k / n), 0, -40.0 + 0.5 * (k % n))
					if l.distance_to(pad_l) < 12.0:
						near_pad += 1
				elif without[k] == -INF:
					floors += 1
			print("[o226] hub %d reef level %d: hidden-group shapes %d (%s); cells changed by them %d of %d, of which >%.2f m above the visible floor %d (within 12 m of the pad %d), only floor %d" % [hub, st[0], off, str(g.map(func(e: Array) -> String: return e[0])), raised, with_g.size(), SiteReach.STEP_UP_M, walls, near_pad, floors])
			# Invariant: nothing hidden by the stage is solid. Fails on 6762a034 (O226 finding).
			assert_eq(off, 0, "hub %d level %d: no collider from a hidden stage group" % [hub, st[0]])
			assert_eq(walls, 0, "hub %d level %d: no invisible obstacle" % [hub, st[0]])
		# Live restyle (SitePrefab.set_state) from ruin to restored and back: the
		# solid set must follow what is shown.
		p.stage = 1
		p.restoration = 0.0
		await p.build()
		await _settle()
		var ruin_tops: PackedFloat32Array = _tops(p, 40.0)
		p.set_state(3, 0.5)
		await _settle()
		p.set_state(1, 0.0)
		await _settle()
		var back: PackedFloat32Array = _tops(p, 40.0)
		var drift := 0
		for k in back.size():
			if absf(back[k] - ruin_tops[k]) > 0.002 and not (is_inf(back[k]) and is_inf(ruin_tops[k])):
				drift += 1
		assert_eq(drift, 0, "hub %d ruin -> restored -> ruin keeps the same support" % hub)
		p.queue_free()
		await _settle()
