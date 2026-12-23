extends GutTest
## The robots' walls at every base of the prefab planets (SphereObstacles). The bumpy ground of Rime
## and Anvil is a collider too, and its bounding box once walled in the whole yard: the crew that
## came along drove against it and cleaned nothing. From the trash bin a robot must get out of the
## base, and the buildings must still be in its way.

const CLEAR_M := 0.35  # SphereCrew._inside_building's margin
const OUT_M := 46.0

var _planet: String


func before_each() -> void:
	_planet = PlanetCfg.current


func after_each() -> void:
	PlanetCfg.use_planet(_planet)


func _site(id: String, hub: int, surface: SphereSurface) -> SitePrefab:
	var p := SitePrefab.new()
	p.planet_id = id
	p.site_id = SiteBuilders.hub_prefab(id, hub)
	p.start_yard = hub == 0
	SiteBuilders.configure(p, {"hub_index": hub, "seed": 4471})
	add_child_autofree(p)
	var up := Vector3(0.4, 0.8, -0.3).normalized()
	p.global_transform = Transform3D(SphereGrid.frame(up), surface.ground(up))
	await p.build()
	return p


## Metre squares round the pad a robot can stand on, and how far out it gets from `from`.
func _reach(p: SitePrefab, walls: Array, surface: SphereSurface, from: Vector3) -> Dictionary:
	var local: Array = []
	var inv := p.global_transform.affine_inverse()
	for w: Array in walls:
		var q: Vector3 = inv * surface.ground(w[0])
		local.append([Vector2(q.x, q.z), float(w[1])])
	var shut: Dictionary = {}
	for w: Array in local:
		var r: float = float(w[1]) + CLEAR_M
		var c: Vector2 = w[0]
		for x: int in range(floori(c.x - r), ceili(c.x + r) + 1):
			for y: int in range(floori(c.y - r), ceili(c.y + r) + 1):
				if Vector2(x, y).distance_to(c) < r:
					shut[Vector2i(x, y)] = true
	var start := Vector2i(roundi(from.x), roundi(from.z))
	# A robot parked in a wall is moved to the nearest free spot (SphereCrew._free_spot).
	var best := INF
	var at := start
	for x: int in range(-17, 18):
		for y: int in range(-17, 18):
			var c := start + Vector2i(x, y)
			if not shut.has(c) and Vector2(x, y).length() < best:
				best = Vector2(x, y).length()
				at = c
	var seen := {at: true}
	var todo: Array[Vector2i] = [at]
	var far := 0.0
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		far = maxf(far, Vector2(c).length())
		if far >= OUT_M:
			break
		for s: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not shut.has(c + s) and not seen.has(c + s) and Vector2(c + s).length() < OUT_M + 2.0:
				seen[c + s] = true
				todo.append(c + s)
	return {"far": far, "moved": best, "shut": shut.size()}


func test_a_robot_gets_out_of_every_base(id: String = use_parameters(["ochre", "tidewell", "rime", "anvil"])) -> void:
	PlanetCfg.use_planet(id)
	var surface := SphereSurface.new(2000.0)
	var done: Dictionary = {}
	for e: Dictionary in HubPlan.entries(id):
		var hub := int(e["site"])
		var kind := "%s/%s" % [e.get("prefab", ""), e.get("variant", "")]
		if done.has(kind):
			continue
		done[kind] = true
		var p := await _site(id, hub, surface)
		var t0 := Time.get_ticks_msec()
		var walls := SphereObstacles.circles(p, surface)
		var ms := Time.get_ticks_msec() - t0
		var bin: Marker3D = p.anchor("depot")
		var got := _reach(p, walls, surface, bin.position if bin else Vector3.ZERO)
		gut.p("%s %d %s: %d circles, %d m2 shut, bin %.1f m from free ground, gets %.0f m out, %d ms" % [id, hub, kind, walls.size(), got.shut, got.moved, got.far, ms])
		assert_gt(got.shut, 20, "%s: the buildings are walls" % e["id"])
		assert_lt(got.moved, 6.0, "%s: the bin stands on open ground" % e["id"])
		assert_gte(got.far, OUT_M, "%s: a robot can leave the base" % e["id"])
		p.free()


## Every base has the landmark its data names, near open ground (decks are walls to a robot, not to
## Lumi: --walk-planets walks Lumi up to each).
func test_every_tidewell_and_rime_base_has_its_landmark(id: String = use_parameters(["tidewell", "rime"])) -> void:
	PlanetCfg.use_planet(id)
	var surface := SphereSurface.new(2000.0)
	for e: Dictionary in HubPlan.entries(id):
		var hub := int(e["site"])
		var p := await _site(id, hub, surface)
		var info: Dictionary = {}
		for c: Node in p.content.get_children():
			if c.has_method("landmark_info"):
				info = c.call("landmark_info")
		assert_eq(str(info.get("kind", "")), HubPlan.landmark_kind(id, hub), "%s: the landmark in the data" % e["id"])
		if not info.is_empty():
			var got := _reach(p, SphereObstacles.circles(p, surface), surface, info["pos"])
			gut.p("%s %s at %s: %.1f m from open ground" % [e["id"], info["kind"], info["pos"], got.moved])
			assert_lt(got.moved, 5.0, "%s: open ground at the wake point" % e["id"])
			assert_gte(got.far, OUT_M, "%s: the wake point is not walled in" % e["id"])
			assert_gt((info["top"] as Vector3).y, (info["pos"] as Vector3).y + 3.0)
		p.free()
