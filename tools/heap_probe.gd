extends RefCounted
## [todo-qa] GF-061 check with real input: junk heaps are solid (planet/mound_colliders.gd), so
## Lumi can't stand inside a pile and vacuum it all from the middle. Stands him 5 m in front of
## each of the nearest N heaps (camera behind him), holds forward for 4 s, then hops at it, and
## reads how close his body got to the heap's centre. A heap passes when he stays outside half
## its radius (the hull is 0.92 of the mound's radius; his own body is about 0.5 m).
## godot --headless --path . -- --fresh --orbit --no-intro --heap-probe=6 --save-dir=heap
## ([heap] lines; exit 1 when he got into any heap.)

const TAG := "[heap]"


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await WalkPlanets._ready(so)
	await WalkTravel._wait(tree, 3.0)
	var p: Patch = so.w.get("patch") as Patch
	var cam: Camera3D = p.get_viewport().get_camera_3d()
	var want: int = maxi(1, int(DevHooks.get_f("heap-probe", 6.0)))
	# Hub sites keep loose junk only (no heaps): go out to the nearest dirty open-country cell.
	var g: OrbitPlanet = so.globe
	var here: int = g.grid.cell_at(p.global_position.normalized())
	for c: int in g.grid.cells_around(here, 30):
		if g.cells.is_dirty(c) and not g.cells.has_flag(c, SphereCells.F_SITE) and g.field.hex_water[c] == 0 and g.cells.junk[c] > 0.5:
			var d: Vector3 = g.grid.centers[c]
			p.place_on_sphere(g.terrain.ground(d) + d * 1.5, p.forward())
			print("%s out to cell %d, %.0f m from the start" % [TAG, c, OrbitUp.ground_dist(g.terrain.ground(d), g.terrain.ground(g.grid.centers[here]))])
			break
	await WalkTravel._wait(tree, 8.0)
	var heaps: Array = []
	for n: Node in tree.root.find_children("Mound*", "Node3D", true, false):
		var body: StaticBody3D = n.get_node_or_null("MoundBody") as StaticBody3D
		if body == null or (body.get_child(0) as CollisionShape3D).disabled:
			continue
		var mi: MeshInstance3D = n.get_child(0) as MeshInstance3D
		if mi == null or not mi.visible or mi.scale.y < 0.3 or mi.scale.x < 0.8:
			continue
		heaps.append([OrbitUp.ground_dist(p.global_position, (n as Node3D).global_position), n, mi.scale])
	print("%s %d heaps up (of %d mound roots)" % [TAG, heaps.size(), tree.root.find_children("Mound*", "Node3D", true, false).size()])
	heaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var fails: int = 0
	var tried: int = 0
	for h: Array in heaps.slice(0, want):
		var mound: Node3D = h[1]
		var sc: Vector3 = h[2]
		var c: Vector3 = mound.global_position
		var up: Vector3 = c.normalized()
		var f: Vector3 = (-cam.global_basis.z).slide(up).normalized()
		p.place_on_sphere(c - f * (sc.x + 4.0) + up * 1.0, f)
		await WalkTravel._wait(tree, 1.5)
		f = (c - p.global_position).slide(up).normalized()
		var cf: Vector3 = (-cam.global_basis.z).slide(up).normalized()
		var near: float = INF
		WalkTravel._send("move_forward", true)
		for k: int in 40:
			await WalkTravel._wait(tree, 0.1)
			near = minf(near, OrbitUp.ground_dist(p.global_position, c))
		for k: int in 3:
			WalkTravel._send("jump", true)
			await WalkTravel._wait(tree, 0.4)
			WalkTravel._send("jump", false)
			for j: int in 6:
				await WalkTravel._wait(tree, 0.1)
				near = minf(near, OrbitUp.ground_dist(p.global_position, c))
		WalkTravel._send("move_forward", false)
		tried += 1
		var ok: bool = near >= sc.x * 0.5
		if not ok:
			fails += 1
		print("%s %s %s radius %.1f m, height %.1f m: closest %.2f m from its centre (camera aim %.2f)" % [TAG, "ok" if ok else "FAIL",
			mound.name, sc.x, sc.y, near, cf.dot(f)])
	print("%s RESULT heaps=%d fail=%d" % [TAG, tried, fails])
	tree.quit(1 if fails > 0 or tried == 0 else 0)
