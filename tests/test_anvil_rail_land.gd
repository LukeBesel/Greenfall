extends GutTest
## Engine Nine's track on the globe (rail_land.gd), on Anvil's real ground with the three real
## places of its yards: it runs on without gaps, steps and kinks, lies on its ground, keeps clear of the
## bases, and everything that stands by it stands beside the rails.

const Land := preload("res://planet/planets/anvil/rail_land.gd")
const Line := preload("res://planet/planets/anvil/rail_line.gd")
const FREQ: int = 256
## Where the game puts Anvil's sites 17, 12 and 4.
const HUBS: Dictionary = {
	17: Vector3(0.199186027, 0.975680828, 0.09149842),
	12: Vector3(0.336147934, 0.843968034, -0.417998224),
	4: Vector3(-0.373582959, 0.58044225, -0.723548591),
}


class Trail:
	extends Node
	var ctx: Dictionary = {}
	var land: Node = null
	var world: Node = null


var land: Land
var trail: Trail


func before_all() -> void:
	var grid: SphereGrid = SphereGrid.for_freq(FREQ, GlobeSpec.HEX_M)
	# The real ground of Anvil, as OrbitPlanet makes it
	var entry: Dictionary = AnvilEnv.planet_entry()
	var seed_v: int = int(entry["globe"]["seed"])
	var planet := PlanetData.new(seed_v, SphereGrid.level_of_freq(FREQ), GlobeSpec.HEX_M, GeoSphere.from_grid(grid))
	planet.mix = entry["mix"]
	planet.generate()
	var heights: PackedFloat32Array = planet.elevation.duplicate()
	heights.sort()
	var terrain := SphereTerrain.new(grid, seed_v)
	terrain.set_cell_elevation(planet.elevation, 14.0, heights[int(heights.size() * float(entry["mix"]["water_fraction"]))])
	var hubs: Array[Vector3] = []
	hubs.resize(20)
	hubs.fill(Vector3.DOWN)
	for site: int in HUBS:
		var c: int = grid.cell_at((HUBS[site] as Vector3).normalized())
		terrain.reserve_site(c, 82.0, 40.0)
		hubs[site] = grid.centers[c]
	trail = Trail.new()
	add_child(trail)
	var home := {"transform": Transform3D(SphereGrid.frame(hubs[17]), hubs[17] * terrain.R)}
	trail.ctx = {"planet": "anvil", "grid": grid, "terrain": terrain, "hubs": hubs, "keep_out": YardKeepOut.for_ground(home, terrain)}
	land = Land.new()
	trail.add_child(land)
	land.setup(trail, Line)


func after_all() -> void:
	trail.free()


func _ground_off(p: Vector3) -> float:
	return p.length() - Land.RAIL - land.mesh_ground(p.normalized()).length()


func test_all_tracks_and_marks_of_the_contract_are_there() -> void:
	for id: String in ["main", "A", "B", "C", "loop", "spur", "turn", "garden_0", "garden_1", "garden_2", "garden_3", "garden_4"]:
		assert_true(land.tracks().has(id), id)
	for nm: String in ["shed", "board", "yard_end", "pipe", "gate1", "kiln", "pots", "loader", "crane", "gate2", "quarry", "turntable", "garden_0", "garden_4"]:
		assert_true(land.marks.has(nm), nm)
	assert_not_null(land.line)
	assert_between(land.length("main"), 4900.0, 5600.0, "no detour in the main line")
	var order: Array[String] = ["shed", "board", "yard_end", "pipe", "gate1", "kiln", "crane", "gate2", "quarry"]
	for i: int in range(1, order.size()):
		assert_gt(float(land.marks[order[i]]["m"]), float(land.marks[order[i - 1]]["m"]), "%s after %s" % [order[i], order[i - 1]])


func test_marks_lie_on_their_tracks() -> void:
	for nm: String in land.marks:
		var id: String = land.marks[nm]["track"]
		var m: float = land.marks[nm]["m"]
		assert_between(m, 0.0, land.length(id), nm)
		var at: Vector3 = land.mark_frame(nm).origin
		var near: float = INF
		var pts: PackedVector3Array = land.tracks()[id]
		for i: int in pts.size() - 1:
			near = minf(near, Geometry3D.get_closest_point_to_segment(at, pts[i], pts[i + 1]).distance_to(at))
		assert_lt(near, 0.02, nm)


func test_tracks_meet_at_their_joins() -> void:
	assert_eq(land.joins().size(), 12)
	for j: Dictionary in land.joins():
		var pts: PackedVector3Array = land.tracks()[j["to"]]
		var end: Vector3 = pts[0] if int(j["to_end"]) == 0 else pts[pts.size() - 1]
		var f: Transform3D = land.frame(str(j["from"]), float(j["at"]))
		assert_lt(f.origin.distance_to(end), 0.02, "%s to %s" % [j["id"], j["to"]])
		if str(j["id"]) == "table":
			continue  # there the deck turns
		var on: Vector3 = pts[2] - pts[0] if int(j["to_end"]) == 0 else pts[pts.size() - 3] - pts[pts.size() - 1]
		assert_lt(rad_to_deg(on.angle_to(-f.basis.z * int(j["dir"]))), 4.0, "%s leaves along its track" % j["id"])


func test_no_steps_no_kinks_no_tight_curves() -> void:
	for id: String in land.tracks():
		var p: PackedVector3Array = land.tracks()[id]
		var kink: float = 0.0
		var tight: float = INF
		var longest: float = 0.0
		var steep: float = 0.0
		for i: int in range(1, p.size()):
			longest = maxf(longest, p[i].distance_to(p[i - 1]))
			steep = maxf(steep, absf((p[i] - p[i - 1]).normalized().dot(p[i].normalized())))
			if i < p.size() - 1:
				kink = maxf(kink, rad_to_deg((p[i] - p[i - 1]).angle_to(p[i + 1] - p[i])))
			if i > 8 and i < p.size() - 8:
				# The radius over some metres, so that a point's own place doesn't count
				var up: Vector3 = p[i].normalized()
				var a: Vector3 = (p[i] - p[i - 8]).slide(up)
				var b: Vector3 = (p[i + 8] - p[i]).slide(up)
				var turn: float = a.angle_to(b)
				if turn > 0.02:
					tight = minf(tight, (a.length() + b.length()) * 0.5 / turn)
		assert_lt(kink, 4.0, "%s bends at a point" % id)
		assert_lt(longest, 4.6, "%s has a gap" % id)
		assert_lt(steep, 0.16, "%s is too steep" % id)
		assert_gt(tight, 22.0, "%s bends too tightly" % id)


func test_heights_follow_the_ground() -> void:
	for id: String in land.tracks():
		var worst: float = 0.0
		var p: PackedVector3Array = land.tracks()[id]
		for i: int in p.size() - 1:
			for k: float in [0.0, 0.5]:
				worst = maxf(worst, absf(_ground_off(p[i].lerp(p[i + 1], k))))
		assert_lt(worst, 0.35, id)


func test_tracks_that_run_side_by_side_leave_room() -> void:
	# Wagons are 2.6 m wide: past the points, two tracks are at least 4 m apart.
	for pair: Array in [["A", "B"], ["B", "C"], ["A", "C"], ["A", "main"], ["B", "main"], ["C", "main"], ["loop", "main"], ["spur", "main"]]:
		var a: PackedVector3Array = land.tracks()[pair[0]]
		var b: PackedVector3Array = land.tracks()[pair[1]]
		var mid: Vector3 = a[a.size() >> 1] if pair[0] == "loop" else (a[a.size() - 1] if pair[0] == "spur" else a[0])
		var near: float = INF
		for q: Vector3 in b:
			near = minf(near, q.distance_to(mid))
		assert_gt(near, 4.0, "%s beside %s" % pair)


func test_no_base_stands_on_the_rails() -> void:
	var by_site: Dictionary = {}
	for h: Dictionary in AnvilEnv.planet_entry().get("hubs", []):
		by_site[int(h["site"])] = h
	for site: int in HUBS:
		var f: Transform3D = land._site_frame(site)
		var inv: Transform3D = f.affine_inverse()
		var near: Array[Vector3] = []
		for id: String in land.tracks():
			for m: int in range(0, int(land.length(id)), 2):
				var q: Vector3 = inv * land.frame(id, m).origin
				if Vector2(q.x, q.z).length() < 130.0:
					near.append(q)
		assert_gt(near.size(), 20)
		for stage: int in [1, 5]:
			var root := Node3D.new()
			add_child(root)
			var built: Node3D = AnvilSites.build(root, str(by_site[site]["prefab"]), stage, 1.0 if stage >= 4 else 0.0,
				{"hub_index": site, "seed": 4471 + site * 7919, "hub": by_site[site]})
			var back: Transform3D = built.global_transform.affine_inverse()
			var hits: int = 0
			for n: Node in built.find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = n
				if mi.mesh == null or String(mi.name) == "Ground":
					continue
				var box: AABB = back * mi.global_transform * mi.get_aabb()
				var close: Array = near.filter(func(q: Vector3) -> bool: return box.grow(2.0).has_point(Vector3(q.x, clampf(q.y, box.position.y, box.end.y), q.z)))
				if close.is_empty():
					continue
				var xf: Transform3D = back * mi.global_transform
				for v: Vector3 in mi.mesh.get_faces():
					var w: Vector3 = xf * v
					if w.y < 0.5 or w.y > 4.5:
						continue
					for q: Vector3 in close:
						if Vector2(w.x - q.x, w.z - q.z).length() < 2.0:
							hits += 1
			assert_eq(hits, 0, "site %d stage %d" % [site, stage])
			root.free()


func test_what_stands_beside_the_rails_leaves_them_free() -> void:
	for nm: String in land._stands:
		var node: Node3D = land.thing(nm)
		assert_gt(node.get_child_count(), 0, "%s has a model" % nm)
		if nm == "turntable" or nm == "pipe":
			continue
		for body: Node in node.find_children("Solid", "StaticBody3D", true, false):
			for c: Node in body.get_children():
				var shape: CollisionShape3D = c as CollisionShape3D
				var size: Vector3 = (shape.shape as BoxShape3D).size
				var inv: Transform3D = shape.global_transform.affine_inverse()
				for id: String in land.tracks():
					var whole: float = land.length(id)
					for m: int in int(whole) + 1:
						var f: Transform3D = land.frame(id, m)
						if f.origin.distance_to(shape.global_position) > 14.0 or (nm == "shed" and m < 2):
							continue
						if nm.begins_with("buffer_") and nm.trim_prefix("buffer_") == id:
							continue
						if nm == "shed" and String(node.name) == "shed" and body.get_parent() != node:
							continue  # the doors swing
						for x: float in [-1.4, 0.0, 1.4]:
							var q: Vector3 = inv * (f * Vector3(x, 1.0, 0.0))
							var hit: bool = absf(q.x) < size.x * 0.5 and absf(q.y) < size.y * 0.5 and absf(q.z) < size.z * 0.5
							assert_false(hit, "%s stands on %s at %d m" % [nm, id, m]) if hit else pass_test("")


func test_lever_and_signal_show_what_is_set() -> void:
	var post: Node3D = land.thing("gate1")
	assert_true((post.get_node("Lamp/Red") as Node3D).visible)
	land.gate("gate1").open(false)
	assert_true((post.get_node("Lamp/Green") as Node3D).visible)
	land.gate("gate1").close(false)
	# The arrow over the points shows the side the train will go to.
	for j: Dictionary in land.joins():
		if str(j["id"]) == "table":
			continue
		var stand: Node3D = land.thing("points_" + str(j["id"]))
		var f: Transform3D = land.frame(str(j["from"]), float(j["at"]))
		var left: bool = str(j["side"]) == "left"
		for way: int in [0, 1]:
			land.throw_points(str(j["id"]), way, false)
			var points: Vector3 = (stand.get_node("Arrow") as Node3D).global_basis.x
			assert_eq(points.dot(f.basis.x) < 0.0, left == (way == 1), "%s way %d" % [j["id"], way])


func test_the_deck_lines_up_with_the_chosen_garden() -> void:
	var deck: Node3D = land.thing("turntable").get_node("Deck")
	for k: int in 5:
		land.throw_points("table", k + 1, false)
		var g: Vector3 = land.frame("garden_%d" % k, land.length("garden_%d" % k) - 6.0).basis.z
		assert_gt(absf(deck.global_basis.z.dot(g)), 0.9995, "garden %d" % k)


func test_no_ground_shows_through_the_turntable() -> void:
	var xf: Transform3D = land.thing("turntable").global_transform
	for r: float in [1.5, 3.0, 4.5, 5.0]:
		for k: int in 24:
			var g: Vector3 = land.mesh_ground((xf * (Vector3(cos(k * TAU / 24.0), 0.0, sin(k * TAU / 24.0)) * r)).normalized())
			assert_between((xf.affine_inverse() * g).y, -0.45, 0.03, "%.1f m out" % r)


func test_cleared_lengths_are_saved_and_come_back() -> void:
	land.open()
	assert_false(land.is_clear("main", 400.0))
	var f: Transform3D = land.frame("main", 400.0)
	land.plough(f, 2.7, 8.0)
	assert_true(land.is_clear("main", 400.0))
	var d: Dictionary = JSON.parse_string(JSON.stringify(land.to_state()))
	var again: Land = Land.new()
	trail.add_child(again)
	again.setup(trail, Line)
	again.from_state(d)
	again.open()
	while again.clearing():
		again._clear_some()
	assert_true(again.is_clear("main", 400.0), "ploughed before the save")
	assert_false(again.is_clear("main", 900.0), "not ploughed yet")
	assert_true(again.is_clear("A", 20.0), "the yards are clear from the start")
	assert_eq(again.to_state(), land.to_state())
	var keep: YardKeepOut = trail.ctx["keep_out"]
	assert_true(keep.blocks(f.origin.normalized()), "no junk is laid on it again")
	assert_false(again.grows_at(f.origin), "no plant either")
	again.queue_free()


func test_the_track_near_lumi_is_drawn_piece_by_piece() -> void:
	var at: Vector3 = land.frame("main", 3000.0).origin
	land._look_t = 0.0
	var before: int = land._shown.size()
	land.show_near(at)
	assert_lte(land._shown.size() - before, 1, "one a call")
	for i: int in 60:
		land.show_near(at)
	assert_between(land._shown.size(), 20, 40)
	land._look_t = 0.0
	land.show_near(land.frame("main", 1000.0).origin)
	assert_lt(land._shown.size(), 5, "what is far goes again")
