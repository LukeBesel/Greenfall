extends GutTest
## [rime-bases] The seven Rime bases that used to repeat another base's prefab: each hub id gets
## its own site, with the standard yard, and marks the landmark its data names.


func test_each_once_repeated_hub_gets_its_own_site() -> void:
	var seen: Dictionary = {}
	for hub_id: String in RimeBases.BY_HUB:
		var pair: Array = RimeBases.BY_HUB[hub_id]
		var got: String = RimeBases.resolve(str(pair[0]), {"id": hub_id})
		assert_eq(got, str(pair[1]), hub_id)
		assert_true(RimeHubSite.SITES.has(got), "%s is a site" % got)
		assert_true(RimeBases.FLATS.has(got), "%s has flattened ground" % got)
		assert_false(seen.has(got), "%s is used once" % got)
		seen[got] = true
	assert_eq(seen.size(), 7)
	assert_eq(RimeBases.resolve("hub_melt", {"id": "melt_works"}), "hub_melt", "the first base keeps its prefab")
	assert_eq(RimeBases.resolve("hub_coldstore", {"id": "cold_store"}), "hub_coldstore", "data that names the new prefab is left alone")


func test_the_new_sites_keep_the_yard_and_mark_the_named_landmark() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	for hub_id: String in RimeBases.BY_HUB:
		var pair: Array = RimeBases.BY_HUB[hub_id]
		var s: RimeHubSite = RimeHubSite.place(str(pair[0]), root, 0, 0.0, {"hub": {"id": hub_id, "variant": 1, "landmark": {"kind": "lighthouse"}}})
		assert_eq(s.site_id, str(pair[1]))
		var an: Dictionary = s.anchors()
		for nm: String in ["rocket_pad", "bench", "locker", "depot", "bot_bay", "door"]:
			assert_true(an.has(nm), "%s: %s" % [hub_id, nm])
		assert_gt((an["bench"][0] as Vector3).x, 0.0, "%s: the mirrored yard (bench east)" % hub_id)
		var lm: Dictionary = s.landmark_info()
		assert_eq(str(lm.get("kind", "")), "lighthouse", "%s: the landmark kind the data names" % hub_id)
		assert_gt((lm["top"] as Vector3).y, (lm["pos"] as Vector3).y + 8.0, "%s: the landmark stands tall" % hub_id)
		for nm: String in an:
			var p: Vector3 = an[nm][0]
			assert_lt(absf(s.ground_y(p.x, p.z)), 0.8, "%s: %s on the flat yard" % [hub_id, nm])
		s.free()


# --- Robots: out of the base and home again ------------------------------------------------------

const CLEAR_M := 0.35  # SphereCrew._inside_building's margin
const OUT_M := 46.0

var _planet: String


func before_each() -> void:
	_planet = PlanetCfg.current


func after_each() -> void:
	PlanetCfg.use_planet(_planet)


func _hub_site(hub: int, surface: SphereSurface) -> SitePrefab:
	var p := SitePrefab.new()
	p.planet_id = "rime"
	p.site_id = SiteBuilders.hub_prefab("rime", hub)
	p.start_yard = hub == 0
	SiteBuilders.configure(p, {"hub_index": hub, "seed": 4471})
	add_child_autofree(p)
	var up := Vector3(0.4, 0.8, -0.3).normalized()
	p.global_transform = Transform3D(SphereGrid.frame(up), surface.ground(up))
	await p.build()
	return p


## The metre squares the robots' walls shut (SphereObstacles, the crew's own circles), site space.
func _shut(p: SitePrefab, surface: SphereSurface) -> Dictionary:
	var inv := p.global_transform.affine_inverse()
	var shut: Dictionary = {}
	for w: Array in SphereObstacles.circles(p, surface):
		var q: Vector3 = inv * surface.ground(w[0])
		var c := Vector2(q.x, q.z)
		var r: float = float(w[1]) + CLEAR_M
		for x: int in range(floori(c.x - r), ceili(c.x + r) + 1):
			for y: int in range(floori(c.y - r), ceili(c.y + r) + 1):
				if Vector2(x, y).distance_to(c) < r:
					shut[Vector2i(x, y)] = true
	return shut


## The nearest open square to `from` (a robot parked in a wall is moved there) and how far it is.
func _free(shut: Dictionary, from: Vector2i) -> Array:
	var best := INF
	var at := from
	for x: int in range(-12, 13):
		for y: int in range(-12, 13):
			var c := from + Vector2i(x, y)
			if not shut.has(c) and Vector2(x, y).length() < best:
				best = Vector2(x, y).length()
				at = c
	return [at, best]


## Every open square a robot reaches from `at`, out to the edge of the site.
func _flood(shut: Dictionary, at: Vector2i) -> Dictionary:
	var seen := {at: true}
	var todo: Array[Vector2i] = [at]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for s: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not shut.has(c + s) and not seen.has(c + s) and Vector2(c + s).length() < OUT_M + 2.0:
				seen[c + s] = true
				todo.append(c + s)
	return seen


## A crew leaves home and comes back: from the bot bay a robot reaches the trash bin, the launch
## plate's edge and the open ice past the base on every side, and from out there the same ground
## leads home (one connected piece, so no one-way pocket); the bay, the bin and the bench are not
## built into a wall. The seven newer bases, and two of the older ones.
func test_a_crew_leaves_home_and_comes_back() -> void:
	PlanetCfg.use_planet("rime")
	var surface := SphereSurface.new(2000.0)
	var want: Array[String] = ["thaw_springs", "lantern_lake"]
	for hub_id: String in RimeBases.BY_HUB:
		want.append(hub_id)
	var seen_n: int = 0
	for e: Dictionary in HubPlan.entries("rime"):
		if not str(e.get("id", "")) in want:
			continue
		seen_n += 1
		var nm: String = str(e["id"])
		var p := await _hub_site(int(e["site"]), surface)
		var built: String = ""
		for c: Node in p.content.get_children():
			if c is RimeHubSite:
				built = (c as RimeHubSite).site_id
		if RimeBases.BY_HUB.has(nm):
			assert_eq(built, str((RimeBases.BY_HUB[nm] as Array)[1]), "%s: the game builds its own design" % nm)
		var shut := _shut(p, surface)
		assert_gt(shut.size(), 20, "%s: the buildings are walls" % nm)
		var bay: Marker3D = p.anchor("bot_bay")
		var bin: Marker3D = p.anchor("depot")
		assert_not_null(bay, "%s: a bot bay spot" % nm)
		assert_not_null(bin, "%s: a trash bin spot" % nm)
		if bay == null or bin == null:
			p.free()
			continue
		var home: Array = _free(shut, Vector2i(roundi(bay.position.x), roundi(bay.position.z)))
		assert_lt(float(home[1]), 3.0, "%s: the bot bay stands on open ground" % nm)
		var reach := _flood(shut, home[0])
		for spot: String in ["depot", "bench", "door"]:
			var m: Marker3D = p.anchor(spot)
			if m == null:
				continue
			var f: Array = _free(shut, Vector2i(roundi(m.position.x), roundi(m.position.z)))
			assert_lt(float(f[1]), 3.0, "%s: %s on open ground" % [nm, spot])
			assert_true(reach.has(f[0]), "%s: a robot gets from the bay to the %s" % [nm, spot])
		# Out past the base on all four sides, and each of those spots is on the bay's own ground
		# (so the way back exists).
		var sides: int = 0
		for dir: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
			var out: Array = _free(shut, Vector2i((dir.normalized() * (OUT_M - 2.0)).round()))
			if float(out[1]) < 6.0 and reach.has(out[0]):
				sides += 1
				assert_true(_flood(shut, out[0]).has(home[0]) if sides == 1 else true, "%s: the way home from outside" % nm)
		gut.p("%s (%s): %d m2 shut, %d m2 reached from the bay, out on %d of 8 sides" % [nm, built, shut.size(), reach.size(), sides])
		assert_gte(sides, 6, "%s: a robot leaves the base on (nearly) every side and can come back" % nm)
		p.free()
	assert_eq(seen_n, want.size(), "every named base was built")


## The landing pod comes down in the south of the home yard. Two fuel tanks stood there: the pod was
## pushed in between them, and Lumi was shut in on the first walk.
func test_nothing_of_the_camp_stands_where_the_pod_lands() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	RimeHubSite.place("hub_camp", root, 0, 0.0, {})
	var pod: Vector3 = VerdanceSite.START_YARD_ANCHORS["pod"][0]
	var seen: int = 0
	for c: CollisionShape3D in root.find_children("*", "CollisionShape3D", true, false):
		if c.shape is ConcavePolygonShape3D:
			continue  # the ground
		seen += 1
		var box: AABB = c.global_transform * c.shape.get_debug_mesh().get_aabb()
		var near := Vector2(clampf(pod.x, box.position.x, box.end.x), clampf(pod.z, box.position.z, box.end.z))
		assert_gt(near.distance_to(Vector2(pod.x, pod.z)), 3.5, "%s at %s leaves the pod room" % [c.get_parent().name, box.get_center()])
	assert_gt(seen, 10, "the camp's walls were looked at")
