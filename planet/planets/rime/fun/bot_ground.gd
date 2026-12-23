extends RefCounted
## Where the pieces with robots (snow_bots.gd, iced_bot.gd) may put something at a base, and whether Lumi
## would see it come. `piece` is a piece.gd that is ready.

const FLOOR_UP_M: float = 9.0


## The game's bases, or null on a picture stage and in a test.
static func sites(piece: Node3D) -> OrbitSites:
	return OrbitSites.of(piece.world)


static func crew(piece: Node3D) -> SphereCrew:
	var fleet: SphereFleet = piece.world.get("fleet") as SphereFleet
	return fleet.crew if fleet != null and is_instance_valid(fleet.crew) else null


## The robots of base `site`.
static func crew_at(piece: Node3D, site: int) -> Array[Dictionary]:
	var c: SphereCrew = crew(piece)
	if c == null:
		return []
	return c.hub_robots(hub_cell(piece, site))


## The cell the crew knows a base by.
static func hub_cell(piece: Node3D, site: int) -> int:
	var s: OrbitSites = sites(piece)
	return int(s.sm.sites[site]["cell"]) if s != null else piece.grid.cell_at(piece.hubs[site])


## True when the camera looks at a thing `tall` metres high there, or it is too near not to be noticed.
static func in_sight(piece: Node3D, at: Vector3, tall: float, near_m: float) -> bool:
	if at.distance_to(piece.lumi().global_position) < near_m:
		return true
	var cam: Camera3D = piece.get_viewport().get_camera_3d() if piece.is_inside_tree() else null
	if cam == null:
		return false
	var up: Vector3 = at.normalized()
	var side: Vector3 = up.cross(cam.global_basis.z).normalized() * 0.9
	for p: Vector3 in [at, at + up * tall, at + up * tall * 0.5 + side, at + up * tall * 0.5 - side]:
		if cam.is_position_in_frustum(p):
			return true
	return false


## What is drawn under a point: a base's snow lies up to metres over the globe's own ground. {pos, normal},
## {} when a building, a prop or nothing is there. Without a base (a stage, a test): the globe's ground.
static func floor_at(piece: Node3D, at: Vector3) -> Dictionary:
	var up: Vector3 = at.normalized()
	var low: Vector3 = piece.ground(at)
	if sites(piece) == null or not piece.is_inside_tree():
		return {"pos": low, "normal": up}
	var ray := PhysicsRayQueryParameters3D.create(low + up * FLOOR_UP_M, low - up * 2.0, PhysLayers.SOLID)
	var hit: Dictionary = piece.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return {}
	var body: CollisionObject3D = hit["collider"] as CollisionObject3D
	if body == null or body.collision_layer & PhysLayers.WORLD == 0:
		return {}
	# Snow or the globe's ground, not a roof: the site's own ice hangs beside its body.
	var ice: bool = body.get_parent() != null and body.get_parent().get_node_or_null("SiteIce") != null
	if not ice and ((hit["position"] as Vector3) - low).dot(up) > 0.4:
		return {}
	return {"pos": hit["position"], "normal": hit["normal"]}


## Nothing solid within r_m, a hand above the floor.
static func open_air(piece: Node3D, on: Vector3, r_m: float) -> bool:
	if not piece.is_inside_tree():
		return true
	var ball := SphereShape3D.new()
	ball.radius = r_m
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, on + on.normalized() * (r_m + 0.45))
	q.collision_mask = PhysLayers.SOLID
	return piece.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## No other thing with an E stands within r_m (a machine, a pad, a place where something is built later).
static func no_station(piece: Node3D, at: Vector3, r_m: float) -> bool:
	var use: Interactables = piece.world.get("interactables") as Interactables
	for e: Dictionary in use._items:
		var n: Variant = e["node"]
		if is_instance_valid(n) and (n as Node3D).is_inside_tree() and (n as Node3D).global_position.distance_to(at) < r_m:
			return false
	return true
