extends GutTest
## CHECK-verdance-tank_hill-live (issue #98, Claude QA). Q04 saw "a large pale slab" between the
## play camera and Lumi at Tank Hill's wake console. Traced in play (tools/claude/check_vd_steps.gd,
## docs/qa/claude/CHECK-verdance-tank_hill-live.md): it is the roof of a bus shelter
## (StreetFurniture._bus_stop: a 3.6 x 0.1 x 1.65 m roof 2.45-2.6 m up). With Lumi at the E point
## the play camera's eye rests 0.6 m above that roof (site-local (24.46, -31.11), straight over the
## shelter's back wall at (24.50, -31.00)), and the eye-to-Lumi line passes through the roof at
## 0.24 of the way. SphereCam shortens its arm only for colliders (_collide: WORLD, then PROP from
## PROP_NEAR out); the shelter's solids are its back wall, end wall and pole (2.45 m tall), so the
## roof over them is invisible to the arm and the camera settles on top of it.
##
## The record: build a town's street furniture as VerdanceSite does and ask, for every bus shelter,
## that something solid stands where its roof is (the roof's centre, 2.52 m up), so the camera's
## prop sweep can see it. Expected to FAIL at c11b84d9 (a regression record, not a fix).

const WALL := Vector3(3.4, 2.45, 0.25)  # the shelter's back wall solid (_bus_stop: w, h, 0.25)
const ROOF_Y: float = 2.52
const ROOF_FWD: float = 0.68  # the roof's centre from the back wall's centre along the shelter (d / 2 - 0.1 + 0.08)


func _furniture(seed_value: int) -> StreetFurniture:
	var layout := CityLayout.new(seed_value, VerdanceSite.START_EXTENT)
	var f := StreetFurniture.new()
	f.town_r = VerdanceSite.HUB_TOWN_R
	f.goal_r = 18.0
	f.state = "broken"
	add_child_autofree(f)
	f.build(layout, seed_value)
	return f


func _boxes(f: StreetFurniture) -> Array:
	var out: Array = []
	for b: Node in f.find_children("*", "StaticBody3D", true, false):
		for cs: Node in b.get_children():
			if cs is CollisionShape3D and not (cs as CollisionShape3D).disabled:
				out.append(cs)
	return out


func _solid_at(boxes: Array, p: Vector3) -> bool:
	for cs: CollisionShape3D in boxes:
		var l: Vector3 = cs.transform.affine_inverse() * p
		if cs.shape is BoxShape3D:
			var h: Vector3 = (cs.shape as BoxShape3D).size * 0.5
			if absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z:
				return true
		elif cs.shape is CylinderShape3D:
			var c: CylinderShape3D = cs.shape
			if Vector2(l.x, l.z).length() <= c.radius and absf(l.y) <= c.height * 0.5:
				return true
	return false


func test_every_shelter_roof_is_seen_by_the_camera() -> void:
	var shelters: int = 0
	var open_roofs: Array[String] = []
	for k: int in 6:
		var s: int = 4471 + k * 7919
		var f := _furniture(s)
		var boxes: Array = _boxes(f)
		for cs: CollisionShape3D in boxes:
			if not (cs.shape is BoxShape3D and (cs.shape as BoxShape3D).size.is_equal_approx(WALL)):
				continue
			shelters += 1
			var fwd: Vector3 = cs.transform.basis.z.normalized()
			var roof: Vector3 = Vector3(cs.position.x, ROOF_Y, cs.position.z) + fwd * ROOF_FWD
			if not _solid_at(boxes, roof):
				open_roofs.append("seed %d: shelter at (%.1f, %.1f): nothing solid at its roof (%.1f, %.2f, %.1f)" % [s, cs.position.x, cs.position.z, roof.x, roof.y, roof.z])
		remove_child(f)
		f.free()
	for o: String in open_roofs.slice(0, 6):
		gut.p(o)
	gut.p("%d bus shelters, %d with a roof the play camera's prop sweep cannot see" % [shelters, open_roofs.size()])
	assert_gt(shelters, 0, "the fixture builds bus shelters")
	assert_eq(open_roofs.size(), 0, "every shelter roof has a solid the camera sees (%d of %d have none)" % [open_roofs.size(), shelters])
