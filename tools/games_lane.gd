extends Node
## Dev: looks for level, free ground for a yard game (planet/games/) near a base.
##   godot --headless --path . -- --fresh --save-dir=X --planet-start=PLANET --orbit-planet=PLANET \
##       --no-intro --rocket-tier=9 --hop-skip --games-lane=SITE [--lane-long=28] [--lane-wide=12] [--lane-far=90]
## Prints the best lanes, nearest to the pad first: its start and heading in the base's own frame (data/yard_games.json
## "at" and "turn"), the hexes it lies on, the trash on them, how uneven it is and how near a race's course runs.

const STEP: float = 2.0

var world: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	world = get_parent()
	RenderingServer.render_loop_enabled = not DevHooks.has("lane-map")
	while Loader.busy() or OrbitSites.of(world) == null or OrbitSites.of(world).purpose == null:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var so: SliceOrbit = world.get("orbit")
	var site: int = int(DevHooks.get_f("games-lane", 0.0))
	if site > 0:
		await so.sites.hop_to(site)
		while so.sites.hop.flying or so.globe.site_manager.prefab(site) == null:
			await get_tree().process_frame
		await get_tree().create_timer(6.0).timeout
	var f: Transform3D = so.globe.site_manager.sites[site]["transform"]
	if DevHooks.has("lane-map"):
		await _map(so, f, site)
		return
	var reach: TargetReach = TargetReach.for_world(world, true)
	var field: SphereField = world.get("field")
	var races: Races = world.get_node("Races")
	var long: float = DevHooks.get_f("lane-long", 28.0)
	var wide: float = DevHooks.get_f("lane-wide", 12.0)
	var far: float = DevHooks.get_f("lane-far", 90.0)
	var free: Dictionary = {}
	var is_free: Callable = func(x: float, z: float) -> bool:
		var k := Vector2i(roundi(x / STEP), roundi(z / STEP))
		if not free.has(k):
			free[k] = reach.why(_up(f, k.x * STEP, k.y * STEP)) == ""
		return free[k]
	var found: Array = []
	for z: float in range(-int(far), int(far) + 1, 4):
		for x: float in range(-int(far), int(far) + 1, 4):
			if not is_free.call(x, z):
				continue
			for turn: int in range(0, 360, 45):
				var on := Vector2(0, -1).rotated(deg_to_rad(turn))
				var side := Vector2(-on.y, on.x)
				var good: bool = true
				var lo: float = INF
				var hi: float = -INF
				for a: float in range(0, int(long) + 1, 2):
					for s: float in range(-int(wide * 0.5), int(wide * 0.5) + 1, 2):
						var p: Vector2 = Vector2(x, z) + on * (a - 3.0) + side * s
						if not is_free.call(p.x, p.y):
							good = false
							break
						var h: float = f.affine_inverse().basis.y.dot(Vector3.ZERO) + (so.globe.terrain.ground(_up(f, p.x, p.y)).length())
						lo = minf(lo, h)
						hi = maxf(hi, h)
					if not good:
						break
				if good and hi - lo < 1.6:
					found.append({"at": Vector2(x, z), "turn": turn, "m": Vector2(x, z).length(), "rough": hi - lo, "on": on, "side": side})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["m"] < b["m"])
	var kept: Array = []
	for d: Dictionary in found:
		if kept.any(func(k: Dictionary) -> bool: return (k["at"] as Vector2).distance_to(d["at"]) < 14.0):
			continue
		kept.append(d)
		if kept.size() > 14:
			break
		var cells: Dictionary = {}
		var near: float = INF
		var low: float = INF
		for a: float in range(0, int(long) + 1, 2):
			for s: float in [-wide * 0.5, 0.0, wide * 0.5]:
				var p: Vector2 = d["at"] + d["on"] * (a - 3.0) + d["side"] * s
				var up: Vector3 = _up(f, p.x, p.y)
				cells[so.globe.grid.cell_at(up)] = true
				low = minf(low, so.globe.terrain.ground(up).length() - f.origin.length())
				for id: String in races._ways:
					var way: RefCounted = races._ways[id]
					near = minf(near, way.at(way.nearest_m(up)).angle_to(up) * way.radius)
		var trash: Array = cells.keys().map(func(c: int) -> String: return "%s%d" % ["" if field.counts_hex(c) else "x", int(field.hex_left[c]) if "hex_left" in field else int(field.hex_clean[c] == 0)])
		print("[lane] at %s turn %d: %.0f m from the pad, uneven %.2f m, %d hexes, trash %s, race %.0f m, lowest %.1f m from the pad's height, water %s" % [d["at"], d["turn"], d["m"], d["rough"], cells.size(), trash, near, low, cells.keys().any(func(c: int) -> bool: return field.is_water(c))])
	print("[lane] done, %d places" % found.size())
	get_tree().quit()


func _up(f: Transform3D, x: float, z: float) -> Vector3:
	return (f * Vector3(x, 0, z)).normalized()


## The base from straight above, 80 m across, with a post every 10 m: heaps and drifts without a body show here.
## `--lane-map=FILE.png` (drawn run). Up in the picture is -z, right is +x.
func _map(so: SliceOrbit, f: Transform3D, site: int) -> void:
	HubPlan.state(site)["woken"] = true
	so.globe.site_manager.set_level(site, 2)
	for x: int in range(-40, 41, 10):
		for z: int in range(-40, 41, 10):
			var l := Label3D.new()
			l.text = "%d,%d" % [x, z]
			l.font_size = 64
			l.pixel_size = 0.022
			l.no_depth_test = true
			world.add_child(l)
			var up: Vector3 = _up(f, x, z)
			l.global_transform = Transform3D(f.basis.orthonormalized() * Basis(Vector3.RIGHT, -PI * 0.5), so.globe.terrain.ground(up) + up * 3.0)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 84.0
	cam.far = 400.0
	world.add_child(cam)
	cam.global_transform = Transform3D(f.basis.orthonormalized() * Basis(Vector3.RIGHT, -PI * 0.5), f.origin + f.origin.normalized() * 90.0)
	(world.get("hud") as CanvasLayer).visible = false
	await get_tree().create_timer(6.0).timeout
	RenderingServer.render_loop_enabled = true
	cam.make_current()
	for k: int in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(DevHooks.get_s("lane-map", "/tmp/lane_map.png"))
	print("[lane] map saved")
	get_tree().quit()
