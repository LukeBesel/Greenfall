extends GutTest
## A real follow camera at both step-offs on each authored berth, then
## short sight lines at places that are out of reach from the pad.

const R := 2400.0


func _camera() -> SphereCam:
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.input_enabled = false
	cam.target = Node3D.new()
	add_child_autofree(cam.target)
	add_child_autofree(cam)
	cam.set_process(false)
	cam.set_physics_process(false)
	return cam


func _crosses(mi: MeshInstance3D, eye: Vector3, chest: Vector3, cache: Dictionary) -> bool:
	var inv := mi.global_transform.affine_inverse()
	var a := inv * eye
	var b := inv * chest
	if mi.get_aabb().intersects_segment(a, b) == null:
		return false
	if not cache.has(mi.mesh):
		cache[mi.mesh] = mi.mesh.generate_triangle_mesh()
	var mesh := cache[mi.mesh] as TriangleMesh
	return mesh != null and not mesh.intersect_segment(a, b).is_empty()


func _pads(cam: SphereCam, p: SitePrefab, site: TideSite) -> int:
	var pad := p.anchor_xf("rocket_pad")
	var cache := {}
	var meshes := site.find_children("*", "MeshInstance3D", true, false)
	var count := 0
	for st: int in 3:
		site.set_state(st, st * 0.5)
		for side: float in [1.0, -1.0]:
			var foot := pad * (HubHop.STEP_OFF * Vector3(side, 1, 1))
			var chest := foot + cam.surface.up_at(foot) * 0.6
			cam.target.global_position = foot
			for k: int in 8:
				var angle := k * TAU / 8.0
				cam.reset_frame(pad.basis * Vector3(-sin(angle), 0, cos(angle)))
				var eye := cam.camera.global_position
				var tag := "%s stage %d side %d angle %d" % [site.hub["name"], st, side, k * 45]
				assert_true(eye.is_finite() and eye.distance_to(chest) > 0.1, tag)
				for mi: MeshInstance3D in meshes:
					if not mi.is_visible_in_tree() or mi.visibility_range_begin > 0.0 or not mi.mesh:
						continue
					if _crosses(mi, eye, chest, cache):
						# Report even single thin rail or wire hits. A board or a
						# broad obstruction across the pilot must never remain.
						var across := cam.camera.global_basis.x * 0.24
						var wide := _crosses(mi, eye, chest + across, cache) and _crosses(mi, eye, chest - across, cache)
						var note := "%s behind %s" % [tag, site.get_path_to(mi)]
						print("[tide sight] ", note)
						assert_false(wide or mi.name == &"NameBoard", note)
				count += 1
	return count


func test_every_berth_at_all_stages() -> void:
	var cam := _camera()
	var spec := GlobeSpec.of("tidewell")
	var total := int(spec["hub_count"])
	assert_eq(total, HubPlan.entries("tidewell").size())
	var lines := 0
	for i: int in total:
		var p := SitePrefab.new()
		p.planet_id = "tidewell"
		p.site_id = SiteBuilders.site_for_hub(p.planet_id, i)
		p.start_yard = i == 0
		p.position = Vector3.UP * R
		add_child(p)
		assert_true(SiteBuilders.configure(p, {"hub_index": i, "seed": spec["seed"]}))
		await p.build()
		await wait_physics_frames(2)
		var site := p.content.get_child(0) as TideSite
		assert_not_null(site)
		assert_not_null(p.anchor("rocket_pad"))
		if site:
			assert_eq(int(site.hub["site"]), i)
			cam._panels_n = -1  # the previous streamed site may have had the same number
			lines += _pads(cam, p, site)
			match site.variant:
				"home":
					_saltpan(cam, site, p.anchor_xf("rocket_pad"))
				"quay":
					_quay(cam, site, p.anchor_xf("rocket_pad"))
			if site.site_id == "wreck" and site.variant == "":
				_barge(cam, site)
		p.free()
	assert_eq(lines, total * 3 * 2 * 8)


func _cut(cam: SphereCam, mi: MeshInstance3D, chest: Vector3, eye: Vector3, tag: String) -> void:
	var cache := {}
	assert_true(_crosses(mi, eye, chest, cache), tag + " crosses real geometry")
	var room := cam._shelter_limit(chest, eye, 0.0)
	assert_true(is_finite(room), tag + " draws the camera in")
	if is_finite(room):
		assert_false(_crosses(mi, chest.move_toward(eye, room), chest, cache), tag + " leaves a clear line")


func _saltpan(cam: SphereCam, site: TideSite, pad: Transform3D) -> void:
	var step := HubHop.STEP_OFF * Vector3(-1, 1, 1)
	var eye := step + Vector3(0, 1.1 - sin(cam.pitch) * cam.distance, cos(cam.pitch) * cam.distance)
	_cut(cam, site.get_node("Always/NameBoard") as MeshInstance3D, pad * (step + Vector3.UP * 0.6), pad * eye, "berth board")
	var crowns := 0
	for n: Node in site._groups["green"].get_children():
		if not n.is_in_group(&"shelter_panel"):
			continue
		var panel := n as CollisionShape3D
		var half := (panel.shape as BoxShape3D).size.x * 0.5
		var d := Vector3.RIGHT * (half + 1.0)
		var c := panel.global_position
		assert_lt(cam._shelter_limit(c - d, c + d, 0.0), 1.01, "the view stops before Saltpan's leaves")
		crowns += 1
	assert_gt(crowns, 0)
	site.set_state(0, 0.0)
	for n: Node in site._groups["green"].get_children():
		if n.is_in_group(&"shelter_panel"):
			assert_false((n as Node3D).is_visible_in_tree(), "no invisible bushes in the ruin")


func _quay(cam: SphereCam, site: TideSite, pad: Transform3D) -> void:
	var kit := site.get_node("Always/Kit_always") as MeshInstance3D
	var quay := site.global_transform * Transform3D(Basis(Vector3.UP, 0.3), Vector3.ZERO)
	var slope := Vector3(-4.5, 0.75 + 3.2 + tan(deg_to_rad(20.0)) * 1.4, -2.5 - 1.4)
	_cut(cam, kit, quay * (slope + Vector3.UP), quay * (slope + Vector3.DOWN), "workshop roof")
	var hop := HubHop.new()
	add_child(hop)
	var ship := hop.park(pad, 6)
	ship.set_look(6, PackedStringArray(), ShipModel.COND_SOUND)
	site._process(0.0)
	var a := pad * Vector3(-3, 1, 5.15)
	var b := pad * Vector3(3, 1, 5.15)
	_cut(cam, ship.get_node("hull_front") as MeshInstance3D, a, b, "Mk VI nose")
	_cut(cam, ship.get_node("wing_big") as MeshInstance3D, pad * Vector3(5.22, 0.8, -4), pad * Vector3(5.22, 0.8, 0), "outer wing")
	ship.hide()
	site._process(0.0)
	assert_false(is_finite(cam._shelter_limit(a, b, 0.0)), "hidden ship")
	ship.show()
	ship.set_look(1, PackedStringArray(), ShipModel.COND_SOUND)
	site._process(0.0)
	assert_false(is_finite(cam._shelter_limit(a, b, 0.0)), "short nose after a refit")
	hop.flying = true
	site._process(0.0)
	assert_false(site._quay_panels.is_visible_in_tree(), "the panels stay behind on take-off")
	hop.free()


func _barge(cam: SphereCam, site: TideSite) -> void:
	var kit := site.get_node("Always/Kit_always") as MeshInstance3D
	var roll := Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, deg_to_rad(5.0)) * Basis(Vector3.FORWARD, deg_to_rad(7.0))
	var frame := site.global_transform * Transform3D(roll, Vector3.DOWN * 2.3)
	var deck := 5.98 + 1.4 * pow(42.0 / 52.0, 2.2)
	var base := Vector3(0, deck, 16.0)
	var turn := base + Vector3.UP * 0.8
	_cut(cam, kit, frame * (turn + Vector3.LEFT * 3.0), frame * (turn + Vector3.RIGHT * 3.0), "barge turret")
	var boom := base + Vector3(0.8, 8.5, 6.5)
	_cut(cam, kit, frame * (boom + Vector3.LEFT * 3.0), frame * (boom + Vector3.RIGHT * 3.0), "barge truss")
