class_name ShoreEscape
extends RefCounted
const Towns := preload("res://tools/walk_opening_garden.gd")
## Can Lumi walk away from the water? With --full-run on a save (docs/QA_LOG.md):
##   --shore-escape=X,Y,Z[;X,Y,Z...]  world points: each of the 8 key directions for 8 s, walking and hopping
##   --shore-sweep=N                  N spots at the water within 700 m of the start; TRAPPED = under 4 m on every key
##   --shore-walk-home=X,Y,Z          the walk driver goes from there to the workbench

static func run() -> void:
	var W := WalkOpening
	await W._secs(1.0)
	print("[escape] input %s paused %s" % [W._input_on(), W._tree.paused])
	var combos: Array = [["move_forward"], ["move_forward", "move_right"], ["move_right"], ["move_right", "move_back"], ["move_back"], ["move_back", "move_left"], ["move_left"], ["move_left", "move_forward"]]
	if DevHooks.has("shore-walk-home"):
		var q := DevHooks.get_s("shore-walk-home", "").split(",")
		W._stand(W._so.globe.terrain.ground(Vector3(float(q[0]), float(q[1]), float(q[2])).normalized()), W._w.call("bench_pos"))
		await W._secs(1.0)
		var t0 := W._gt()
		await Towns._walk(W._w.call("bench_pos"), "the workbench", 3.0)
		print("[escape] walk home: %.0f s, ends %s, near bench %s" % [W._gt() - t0, W._yard(W._p.global_position), str(W._w.call("near_bench"))])
	if DevHooks.has("shore-sweep"):
		await _sweep(int(DevHooks.get_f("shore-sweep", 60)))
	for sp: String in DevHooks.get_s("shore-escape", "").split(";", false):
		var xz := sp.split(",")
		var at: Vector3 = W._so.globe.terrain.ground(Vector3(float(xz[0]), float(xz[1]), float(xz[2])).normalized())
		W._stand(at, W._w.call("bench_pos"))
		await W._secs(1.0)
		print("[escape] %s: stands at %s, water here %s, hits %d" % [sp, W._yard(W._p.global_position), str(W._p.call("_water_at", W._p.global_position)), (W._p.get("sphere_motor") as SphereMotor).hits.size()])
		W._freeze_report("escape", W._w.call("bench_pos"))
		for hop: bool in [false, true]:
			for c: Array in combos:
				W._stand(at, W._w.call("bench_pos"))
				await W._secs(0.6)
				var p0: Vector3 = W._p.global_position
				var far := 0.0
				for a: String in c:
					W._hold_action(a, true)
				for i: int in 16:
					if hop and i % 3 == 0:
						W._hold_action("jump", true)
						await W._secs(0.1)
						W._hold_action("jump", false)
					await W._secs(0.5)
					far = maxf(far, W._flat(W._p.global_position - p0).length())
				W._release_all()
				print("[escape] %s hop %s %s: %.1f m in 8 s, farthest %.1f, ends %s" % [sp, str(hop), "+".join(PackedStringArray(c)), W._flat(W._p.global_position - p0).length(), far, W._yard(W._p.global_position).split(" =")[0]])


## Dry spots 0.3 to 1.5 m from the water, within 700 m of the start: 8 keys for 3 s each. Under 4 m on all of them = trapped.
static func _sweep(want: int) -> void:
	var W := WalkOpening
	var g: OrbitPlanet = W._so.globe
	var f: SphereField = g.field
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var spots: Array[Vector3] = []
	var cells: PackedInt32Array = g.grid.cells_within(g.grid.centers[g.start_cell()], 700.0, g.start_cell())
	var shore: Array[int] = []
	for c: int in cells:
		if f.is_water(c):
			continue
		for n: int in g.grid.neighbors(c):
			if f.is_water(n):
				shore.append(c)
				break
	print("[escape] shore cells %d of %d within 700 m" % [shore.size(), cells.size()])
	while spots.size() < want and not shore.is_empty():
		var c2: int = shore[rng.randi() % shore.size()]
		for k: int in 40:
			var u: Vector3 = g.grid.centers[c2].normalized()
			var t: Vector3 = u.cross(Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5)).normalized()
			var at: Vector3 = g.terrain.ground((g.grid.centers[c2].normalized() * 1840.0 + t * rng.randf() * 9.0).normalized())
			if W._p.call("_water_at", at):
				continue
			var near := false
			for a: int in 8:
				if W._p.call("_water_at", at + t.rotated(u, a * PI / 4.0) * 1.0):
					near = true
			if near:
				spots.append(at)
				break
	var bad := 0
	for at2: Vector3 in spots:
		var best := 0.0
		var line := ""
		for c3: Array in [["move_forward"], ["move_right"], ["move_back"], ["move_left"], ["move_forward", "move_right"], ["move_right", "move_back"], ["move_back", "move_left"], ["move_left", "move_forward"]]:
			W._stand(at2, W._w.call("bench_pos"))
			await W._secs(0.3)
			var p0: Vector3 = W._p.global_position
			for a2: String in c3:
				W._hold_action(a2, true)
			await W._secs(3.0)
			W._release_all()
			var d := W._flat(W._p.global_position - p0).length()
			best = maxf(best, d)
			line += " %.1f" % d
			if best > 6.0:
				break
		if best < 4.0:
			bad += 1
			print("[escape] TRAPPED %s:%s" % [W._yard(at2), line])
	print("[escape] sweep %d spots, trapped %d" % [spots.size(), bad])
