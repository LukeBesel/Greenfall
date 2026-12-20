extends GutTest
## O067: the Anvil quarry hubs (slag_quarry prefab: Slagback, site 4; Blackglass Cut, site 16) keep
## the rocket's boarding ring clear for every base heading and both bench heights.
## Real-game evidence (flights, scans, keyboard walks, Continue of an aged save) is in
## tools/opus/o067/ and docs/opus/O067.md; this suite pins the geometry those runs relied on.
##
## The prefab turns its content by AnvilHubs.variation(...).yaw about the clear core's centre, while
## the anchors (rocket pad at SitePrefab.default_pad(12) = (0, 0, -7.8)) stay put. So the pad meets
## the quarry from a different side at each base. The profile below is _slag_quarry's own.

const C := Vector3(0, 0, -22)


static func _profile(top_h: float) -> Array:
	return [[9.0, 0.0], [10.5, 0.6], [11.6, top_h * 0.33], [15.2, top_h * 0.36], [16.4, top_h * 0.66], [19.8, top_h * 0.7], [21.2, top_h], [25.5, top_h * 1.02], [29.0, top_h * 0.55], [33.0, 0.4], [34.5, 0.0]]


## Closest horizontal distance from `p` to a terrace vertex standing >= min_h over the ground.
static func _closest(faces: PackedVector3Array, yaw: float, p: Vector3, min_h: float) -> float:
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * Transform3D(Basis(), C)
	var best := INF
	for v: Vector3 in faces:
		if v.y + 0.25 < min_h:
			continue
		var w: Vector3 = xf * v
		best = minf(best, Vector2(w.x - p.x, w.z - p.z).length())
	return best


func test_boarding_ring_clear_of_terraces_for_every_heading() -> void:
	var pad: Vector3 = SitePrefab.default_pad(12.0)
	assert_almost_eq(pad, Vector3(0, 0, -7.8), Vector3.ONE * 0.001, "slag_quarry's pad (clear_core_m 12)")
	var need: float = OrbitSites.BOARDING_RADIUS + SiteReach.BOX.x * 0.5
	var worst := INF
	var worst_at := ""
	for top_h: float in [8.5, 10.5]:
		for seed_v: int in [0, 4471 + 4 * 7919, 4471 + 16 * 7919]:
			var faces := AnvilHubs.terraces_mesh(_profile(top_h), deg_to_rad(AnvilHubs.QUARRY_ARC_DEG), 220 + seed_v).get_faces()
			for deg: int in range(0, 360, 5):
				var d := _closest(faces, deg_to_rad(deg), pad, SiteReach.STEP_UP_M)
				if d < worst:
					worst = d
					worst_at = "top %.1f m, seed %d, yaw %d" % [top_h, seed_v, deg]
	gut.p("closest terrace rise (>= %.2f m) to the pad: %.2f m (%s); boarding ring + half of Lumi %.2f m" % [SiteReach.STEP_UP_M, worst, worst_at, need])
	assert_gt(worst, need, "a terrace rise stands inside the boarding ring at " + worst_at)


func test_step_off_spot_clear_of_terraces_for_every_heading() -> void:
	var step: Vector3 = SitePrefab.default_pad(12.0) + HubHop.STEP_OFF
	var faces := AnvilHubs.terraces_mesh(_profile(10.5), deg_to_rad(AnvilHubs.QUARRY_ARC_DEG), 220).get_faces()
	var worst := INF
	for deg: int in range(0, 360, 5):
		worst = minf(worst, _closest(faces, deg_to_rad(deg), step, SiteReach.STEP_UP_M))
	gut.p("closest terrace rise to the step-off spot: %.2f m" % worst)
	assert_gt(worst, SiteReach.BOX.x, "Lumi steps off the ship into a terrace")


func test_live_bases_get_distinct_headings_from_the_production_variation() -> void:
	# The two live quarry bases must not collapse onto one heading (the runs saw the pit centre at
	# pad-local (-1.4, -14.2) on site 4 and (21.0, 14.2) on site 16).
	var a := AnvilHubs.variation("slag_quarry", SiteBuilders.site_opts("anvil", "slag_quarry", {"hub_index": 4}))
	var b := AnvilHubs.variation("slag_quarry", SiteBuilders.site_opts("anvil", "slag_quarry", {"hub_index": 16}))
	assert_true(a.varied and b.varied)
	assert_ne(snappedf(a.yaw, 0.001), snappedf(b.yaw, 0.001))
