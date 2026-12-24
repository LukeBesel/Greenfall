extends RefCounted
## Dev (--beds-check, on the stage or in the game): can something as wide as Lumi walk from the launch plate
## to every place of the keeper's beds, and out of every corner between them? Prints one line each.

const STEP: float = 0.25
const BODY_R: float = 0.48


static func run(job: Node3D, spots: Dictionary) -> void:
	await job.get_tree().physics_frame
	await job.get_tree().physics_frame
	var site: Node3D = job.call("base")
	var space: PhysicsDirectSpaceState3D = job.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = BODY_R
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.collision_mask = PhysLayers.PROP
	var free: Callable = func(c: Vector2i) -> bool:
		ask.transform = Transform3D(Basis(), (job.call("base_point", c.x * STEP, c.y * STEP) as Vector3) + site.global_basis.y * (BODY_R + 0.12))
		return space.intersect_shape(ask, 1).is_empty()
	var from := Vector2i(0, roundi(-10.8 / STEP))
	var seen: Dictionary = {from: true}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if seen.has(n) or n.x * STEP < -4.0 or n.x * STEP > 14.0 or n.y * STEP < -17.5 or n.y * STEP > -9.0:
				continue
			if free.call(n):
				seen[n] = true
				todo.append(n)
	for called: String in spots:
		var at: Vector3 = site.to_local(spots[called])
		var best: float = INF
		for c: Vector2i in seen:
			best = minf(best, Vector2(c.x * STEP - at.x, c.y * STEP - at.z).length())
		print("[stage] %s %s: Lumi gets within %.2f m" % ["ok  " if best < 1.3 else "FAIL", called, best])
	for z: int in range(roundi(-17.0 / STEP), roundi(-9.0 / STEP)):
		var line: String = ""
		for x: int in range(roundi(-4.0 / STEP), roundi(14.0 / STEP)):
			line += "." if seen.has(Vector2i(x, z)) else "#"
		print("[stage] %6.2f %s" % [z * STEP, line])
