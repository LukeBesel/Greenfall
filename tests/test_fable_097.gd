extends GutTest
## F097: stage costs of the Command map over thousands of painted tiles, and a bounded query that
## draws the same tiles (systems/fable/f097/zone_query.gd). Real Verdance-sized grid, real
## projection and clustering functions. Headless timings: compare rows with each other, same
## machine and same run, not with a Mac.

const Q := preload("res://systems/fable/f097/zone_query.gd")

var grid: SphereGrid
var surf: SphereSurface
var cam: Camera3D
var size: Vector2
var home: int


func before_all() -> void:
	grid = SphereGrid.for_freq(128, 10.0)  # Verdance: data/planets.json globe.frequency, 10 m hexes
	surf = SphereSurface.new(grid.radius_m)
	assert_almost_eq(grid.radius_m, 1840.0, 40.0, "the Verdance globe")
	cam = Camera3D.new()
	get_tree().root.add_child(cam)
	cam.current = true
	size = get_viewport().get_visible_rect().size
	home = grid.cell_at(Vector3(0.2, 0.9, 0.38).normalized())
	await get_tree().process_frame


func after_all() -> void:
	cam.free()


func _median(run: Callable, repeats: int = 5) -> int:
	var times: Array[int] = []
	for i: int in repeats:
		var t0 := Time.get_ticks_usec()
		run.call()
		times.append(Time.get_ticks_usec() - t0)
	times.sort()
	return times[repeats / 2]


func _sorted(a: PackedInt32Array) -> Array:
	var out := Array(a)
	out.sort()
	return out


func test_bounded_query_draws_the_same_tiles() -> void:
	var zone: Dictionary = Q.disc(grid, home, 600)
	var checked := 0
	for height: float in [30.0, 70.0, 140.0]:
		for tilt: float in [0.0, 0.35, 0.7]:
			for step: int in [0, 6, 14, 60]:
				var at: int = home
				for i: int in step:
					at = grid.nbr[at * 6 + (i % 3)]
				Q.aim(cam, surf, grid.centers[at], height, tilt)
				var live := Q.live_pass(cam, surf, grid, zone, size)
				if live.size() > Q.DRAW_CAP:
					continue  # the live loop cuts off in paint order there; compared separately
				var bounded := Q.bounded_pass(cam, surf, grid, zone, size)
				assert_eq(_sorted(bounded), _sorted(live), "same tiles at height %.0f tilt %.2f, %d cells off home" % [height, tilt, step])
				checked += 1
	assert_gt(checked, 20, "enough camera poses compared")


func test_stage_costs_and_bounded_speed() -> void:
	var slow_far := 0
	var fast_far := 0
	for n: int in [1000, 5000, 20000]:
		var zone: Dictionary = Q.disc(grid, home, n)
		for where: String in ["over the paint", "paint off screen"]:
			var dir: Vector3 = grid.centers[home] if where == "over the paint" else -grid.centers[home]
			Q.aim(cam, surf, dir, 70.0)
			var s: Dictionary = Q.stage_costs(cam, surf, grid, zone, size)
			var live_us: int = _median(func() -> void: Q.live_pass(cam, surf, grid, zone, size))
			var stats := {}
			var bounded_us: int = _median(func() -> void: Q.bounded_pass(cam, surf, grid, zone, size, stats))
			print("[f097] %5d painted | %-16s | geometry %6d us | projection %6d us | live pass %6d us (draws %d) | bounded %5d us (visits %d cells) | %.1fx" % [
				n, where, s.geometry_us, s.projection_us, live_us, s.drawn, bounded_us, int(stats.get("visited", 0)), float(live_us) / maxf(bounded_us, 1.0)])
			if n == 20000 and where == "paint off screen":
				slow_far = live_us
				fast_far = bounded_us
	for robots: int in [20, 100, 400]:
		var c: Dictionary = Q.cluster_cost(robots, size, 4471)
		print("[f097-crew] %3d robots | cluster %5d us | %d marks" % [robots, c.cluster_us, c.marks])
	assert_gt(slow_far, fast_far * 5, "with the paint off screen the bounded query is at least 5 times cheaper")


func test_cap_cuts_in_paint_order() -> void:
	# Zoomed out over more than 900 visible painted tiles the live loop stops in dictionary order,
	# so which tiles are missing depends on the order they were painted, not on where they are.
	var zone: Dictionary = Q.disc(grid, home, 5000)
	Q.aim(cam, surf, grid.centers[home], 300.0, 0.0)
	var live := Q.live_pass(cam, surf, grid, zone, size)
	var all := Q.bounded_pass(cam, surf, grid, zone, size)
	print("[f097-cap] 5000 painted from 300 m: %d tiles are on screen, the live loop draws %d" % [all.size(), live.size()])
	assert_eq(live.size(), Q.DRAW_CAP + 1)
	assert_gt(all.size(), live.size(), "more painted tiles are on screen than the cap draws")
