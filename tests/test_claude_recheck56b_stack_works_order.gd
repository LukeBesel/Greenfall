extends GutTest
## RECHECK 56b6e46e copy (ra): the same record as test_claude_check_stack_works_reloaded.gd, but
## built in the order VerdanceSite uses at 56b6e46e (dressing, then furniture with
## reserve_landmark). Not a production test; a recheck measurement.
## CHECK-verdance-stack_works-reloaded (issue #98, Claude QA). Q04 saw "a rusty car wreck" stand
## against Stack Works' wake console. Traced in play, saved and after Continue
## (tools/claude/check_vd_steps.gd, docs/qa/claude/CHECK-verdance-stack_works-reloaded.md): a
## StreetFurniture car wreck (_car: 1.78 x 4.3 m footprint, site-local x -15.64..-13.86,
## z -45.77..-41.47) lies 3.6 m from the Tall Stack's centre, inside its 7.3 m footprint, and the
## console's kiosk solid (1.1 x 1.4 x 0.7 m at (-14.43, -42.67)) stands inside the wreck's
## footprint; the E point (-14.06, -41.52) is 0.05 m off it. VerdanceSite builds the street
## furniture (wrecks, shelters, benches) first and the dressing (the kit landmark) after it, and
## StreetDressing._far_spot / _spot_blocked only look at junk hexes and BUILDING surface, never at
## the furniture's footprints (StreetFurniture.prop_rects).
##
## The record: build a town's furniture and then its dressing on the same layout, as VerdanceSite
## does, over a sweep of town seeds for Verdance's four kit-landmark hubs, and ask that no
## furniture footprint covers the wake console's E point or kiosk, or lies inside the landmark's
## footprint. Expected to FAIL at c11b84d9 (a regression record, not a fix).

const SEEDS: int = 30
const HUBS: Dictionary = {1: "tower_crane", 3: "water_tower", 4: "smokestack", 6: "lighthouse"}
const KIOSK := Vector3(1.1, 1.4, 0.7)  # the kit console's solid (data/landmarks.json via HubLandmarkNode)


func _town(seed_value: int, hub: int, kind: String) -> Array:
	var layout := CityLayout.new(seed_value, VerdanceSite.START_EXTENT)
	# 56b6e46e order (verdance_site.gd ~289-312): a far town's dressing is built first, then the
	# furniture with reserve_landmark(dressing.landmark_clearance).
	var d := StreetDressing.new()
	d.kit_yard = true
	d.lm_kind_override = kind
	add_child_autofree(d)
	await d.build(layout, null, hub, "Test", "", 1)
	var f := StreetFurniture.new()
	f.town_r = VerdanceSite.HUB_TOWN_R
	f.goal_r = 18.0
	add_child_autofree(f)
	f.reserve_landmark(d.landmark_clearance)
	await f.build(layout, seed_value)
	return [f, d]


func _kiosk(d: StreetDressing) -> Vector3:
	for cs: Node in d.find_children("*", "CollisionShape3D", true, false):
		if (cs as CollisionShape3D).shape is BoxShape3D and ((cs as CollisionShape3D).shape as BoxShape3D).size.is_equal_approx(KIOSK):
			var p: Vector3 = (cs as Node3D).position
			return Vector3(p.x, 0, p.z)
	return Vector3.INF


func test_no_furniture_on_the_wake_console() -> void:
	var bad: Array[String] = []
	var n: int = 0
	for hub: int in HUBS:
		for k: int in SEEDS:
			var s: int = 2000 + k * 41 + hub * 7919
			var fd: Array = await _town(s, hub, HUBS[hub])
			var f: StreetFurniture = fd[0]
			var d: StreetDressing = fd[1]
			var lm: Node3D = d.get("_lm_node") as Node3D
			if lm == null:
				continue
			n += 1
			var e3: Vector3 = d.get("_lm_pos")
			var e := Vector2(e3.x, e3.z)
			var c := Vector2(lm.position.x, lm.position.z)
			var kio3: Vector3 = _kiosk(d)
			var kio := Vector2(kio3.x, kio3.z)
			var foot: float = HubLandmarks.foot(HUBS[hub], "verdance")
			for r: Rect2 in f.prop_rects:
				var why: String = ""
				if r.has_point(e):
					why = "covers the E point"
				elif kio3 != Vector3.INF and r.has_point(kio):
					why = "covers the console kiosk"
				elif r.get_center().distance_to(c) < foot:
					why = "lies %.2f m from the landmark's centre (foot %.2f)" % [r.get_center().distance_to(c), foot]
				if why != "":
					bad.append("hub %d %s seed %d: furniture footprint %s %s" % [hub, HUBS[hub], s, str(r), why])
			remove_child(f)
			f.free()
			remove_child(d)
			d.free()
	for b: String in bad.slice(0, 12):
		gut.p(b)
	gut.p("%d furniture footprints on a wake console or in a landmark's footprint, in %d towns" % [bad.size(), n])
	assert_gt(n, 0, "the fixture builds towns with a kit landmark")
	assert_eq(bad.size(), 0, "no furniture on a wake console (%d found in %d towns)" % [bad.size(), n])
