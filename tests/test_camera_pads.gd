extends GutTest
## G123. Record the nearest triangle and its distance, including cases where
## the follow camera already comes in front of the obstruction.
## See docs/audit/camera_pads.md for the smaller source-only comparison.

const BEARINGS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]


class Piece:
	var mesh: Mesh
	var pose: Transform3D
	var inv: Transform3D
	var path: String

	func _init(m: Mesh, xf: Transform3D, label: String) -> void:
		mesh = m
		pose = xf
		inv = xf.affine_inverse()
		path = label


func _pieces(root: Node3D, bounds: AABB) -> Array[Piece]:
	var out: Array[Piece] = []
	for n: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree() or n.visibility_range_begin > 0.0 or n.get_parent() is RocketPlume:
			continue
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh and absf(mi.global_basis.determinant()) > 0.000001 and bounds.intersects(mi.global_transform * mi.get_aabb()):
				out.append(Piece.new(mi.mesh, mi.global_transform, str(root.get_path_to(mi))))
		elif n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			if not mm or not mm.mesh or mm.transform_format != MultiMesh.TRANSFORM_3D:
				continue
			var total := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for k: int in total:
				var xf := n.global_transform * mm.get_instance_transform(k)
				if absf(xf.basis.determinant()) > 0.000001 and bounds.intersects(xf * mm.mesh.get_aabb()):
					out.append(Piece.new(mm.mesh, xf, "%s[%d]" % [root.get_path_to(n), k]))
	return out


## A merged kit node may cover half the yard. Only a triangle counts as a
## hit. Return the pad-local point too, so a builder can find that piece.
func _first(pieces: Array[Piece], cache: Dictionary, chest: Vector3, eye: Vector3, pad_inv: Transform3D) -> String:
	var nearest := INF
	var result := "-"
	for piece: Piece in pieces:
		var a := piece.inv * chest
		var b := piece.inv * eye
		if piece.mesh.get_aabb().intersects_segment(a, b) == null:
			continue
		if not cache.has(piece.mesh):
			cache[piece.mesh] = piece.mesh.generate_triangle_mesh()
		var triangles := cache[piece.mesh] as TriangleMesh
		if not triangles:
			continue
		var hit := triangles.intersect_segment(a, b)
		if hit.is_empty():
			continue
		var point := piece.pose * (hit["position"] as Vector3)
		var metres := chest.distance_to(point)
		if metres < nearest:
			nearest = metres
			result = "%s %.2fm @%s" % [piece.path, metres, pad_inv * point]
	return result


func test_trace_uses_nearest_triangle_in_metres() -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	var pieces: Array[Piece] = [
		Piece.new(cube, Transform3D(Basis(), Vector3(6, 0, 0)), "far"),
		Piece.new(cube, Transform3D(Basis.from_scale(Vector3(2, 1, 1)), Vector3(4, 0, 0)), "near"),
	]
	var cache := {}
	var hit := _first(pieces, cache, Vector3.ZERO, Vector3.RIGHT * 8, Transform3D.IDENTITY)
	assert_true(hit.begins_with("near 3.00m"), hit)
	assert_eq(_first(pieces, cache, Vector3.ZERO, Vector3.RIGHT * 2, Transform3D.IDENTITY), "-")


## G132. The painted board alone occupies Salvage. Its face sits beyond
## the 5 m cutoff for bus shelters, where the arm cannot find a body.
func _sign_panel(layer: Node3D, tag: String) -> CollisionShape3D:
	var panels := layer.get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"shelter_panel"))
	assert_eq(panels.size(), 1, tag + " has one view panel")
	if panels.size() != 1:
		return null
	var panel := panels[0] as CollisionShape3D
	assert_true(panel != null and panel.shape is BoxShape3D, tag)
	if not panel or not panel.shape is BoxShape3D:
		return null
	assert_true(panel.is_visible_in_tree() and not panel.disabled, tag)
	assert_null(panel.get_parent() as CollisionObject3D, tag + " leaves the walk open")
	assert_eq((panel.shape as BoxShape3D).size, Vector3(4.8, 1.3, 0.08), tag)
	return panel


func _trace(p: SitePrefab, cam: SphereCam, pad: Transform3D, tag: String, upright: StreetDressing = null) -> int:
	var reach := Vector3.ONE * (HubHop.STEP_OFF.length() + cam.distance + 2.0)
	var bounds := AABB(pad.origin - reach, reach * 2.0)
	var pieces := _pieces(p, bounds)
	var board: Array[Piece] = []
	var panel: CollisionShape3D
	var crossings := 0
	if upright:
		var layer := upright.get_node_or_null("Salvage") as Node3D
		assert_not_null(layer, tag)
		if layer:
			panel = _sign_panel(layer, tag)
			if panel:
				var centre := Vector3(upright._sign_x, 2.85, upright._sign_z + 0.1)
				assert_almost_eq(upright.to_local(panel.global_position), centre, Vector3.ONE * 0.01, tag)
			board = _pieces(layer, bounds)
			assert_gt(board.size(), 0, tag + " visible sign geometry")
	var cache := {}
	assert_gt(pieces.size(), 1, tag)
	var count := 0
	cam._panels_n = -1  # a freshly streamed base may have the previous one's panel count
	for side: float in [1.0, -1.0]:
		var foot := pad * (HubHop.STEP_OFF * Vector3(side, 1, 1))
		cam.target.global_position = foot
		var row := PackedStringArray()
		for k: int in BEARINGS.size():
			var a := k * TAU / BEARINGS.size()
			var back := pad.basis * Vector3(sin(a), 0, -cos(a))
			var chest := foot + pad.basis.y * 0.6
			var eye := foot + pad.basis.y * (1.1 - sin(cam.pitch) * cam.distance) + back * cos(cam.pitch) * cam.distance
			var raw := _first(pieces, cache, chest, eye, pad.affine_inverse())
			cam.reset_frame(-back)
			var placed := cam.camera.global_position
			assert_true(placed.is_finite(), tag)
			var pivot := foot + cam.surface.up_at(foot) * 0.6
			var actual := _first(pieces, cache, pivot, placed, pad.affine_inverse())
			if upright:
				var note := "%s %s %s" % [tag, "+X" if side > 0 else "-X", BEARINGS[k]]
				var cut := _first(board, cache, chest, eye, pad.affine_inverse())
				assert_eq(cut != "-", k == 0 and side * upright._sign_x > 0.0, note + " raw " + cut)
				assert_eq(_first(board, cache, pivot, placed, pad.affine_inverse()), "-", note + " after snap")
				if cut != "-":
					crossings += 1
					# The ray reaches the paint at 5.62 m and the padded panel at 5.43 m.
					assert_almost_eq(cam._shelter_limit(chest, eye, 0.0), 5.43, 0.03, note)
					if panel and panel.visible:
						panel.hide()
						var without := cam._shelter_limit(chest, eye, 0.0)
						panel.show()
						assert_gt(without, 5.62, note + " hidden panel releases the view")
			row.append("%s %s => %s" % [BEARINGS[k], raw, actual])
			count += 1
		print("[pad sight] %s %s | %s" % [tag, "+X" if side > 0 else "-X", " | ".join(row)])
	if upright:
		assert_eq(crossings, 0 if upright.start_base else 1, tag)
	return count


func _world(id: String) -> void:
	var saved_planet := HubPlan.active_planet
	HubPlan.active_planet = id
	var spec := GlobeSpec.of(id)
	var total := int(spec["hub_count"])
	var radius := float(spec["radius"]) * 1840.0
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(radius)
	cam.input_enabled = false
	cam.target = Node3D.new()
	add_child_autofree(cam.target)
	add_child_autofree(cam)
	cam.set_process(false)
	cam.set_physics_process(false)
	var framing := PlanetCfg.block(id, "play_camera")
	cam.distance = float(framing.get("distance", cam.distance))
	cam.pitch = float(framing.get("pitch", cam.pitch))
	assert_eq(total, HubPlan.entries(id).size(), id)
	var count := 0
	for i: int in total:
		var hub := HubPlan.entry(id, i)
		assert_false(hub.is_empty(), "%s %d" % [id, i])
		var p := SitePrefab.new()
		p.planet_id = id
		p.site_id = SiteBuilders.site_for_hub(id, i)
		p.start_yard = i == 0
		p.stage = 1 if id == "verdance" else 2
		p.restoration = 0.0 if id == "verdance" else 0.5
		p.position = Vector3.UP * radius
		add_child(p)
		var opts := {"hub_index": i, "name": hub["name"], "seed": int(spec.get("seed", 4471))}
		assert_true(SiteBuilders.configure(p, opts))
		await p.build()
		assert_not_null(p.anchor("rocket_pad"))
		var pad := p.anchor_xf("rocket_pad")
		var ship := ShipModel.new()
		ship.name = "ParkedShip"
		p.add_child(ship)
		ship.set_look(7, PackedStringArray(), ShipModel.COND_SOUND)
		ship.global_transform = pad
		HubHop.set_solid(ship, true)
		await wait_physics_frames(2)
		var tag := "%s %d %s" % [id, i, hub["name"]]
		count += _trace(p, cam, pad, tag + " L%d" % p.stage)
		if id == "verdance":
			# Also measure the upright name board, which replaces the
			# broken board at level two and the hologram replaces at three.
			var town := p.content.get_child(0) as VerdanceSite
			assert_not_null(town)
			if town and town.dressing:
				town.dressing.set_level(2, false)
				await wait_physics_frames(2)
				count += _trace(p, cam, pad, tag + " L2 dressing", town.dressing)
		p.free()
	HubPlan.active_planet = saved_planet
	assert_eq(count, total * 2 * BEARINGS.size() * (2 if id == "verdance" else 1), id)


func test_verdance_pads() -> void:
	await _world("verdance")


func test_ochre_pads() -> void:
	await _world("ochre")


func test_rime_pads() -> void:
	await _world("rime")


func test_anvil_pads() -> void:
	await _world("anvil")
