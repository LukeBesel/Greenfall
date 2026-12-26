extends RefCounted
## The number above a stand stays the same across visits. Its spot is disposable:
## a rebuilt base or new machine may have taken it. No clearing, levelling or collision.
const TRIES := 128
const GAP_M := 6.5


## Keep off the throwing line, its approach and the board even before it registers.
## Same site-local heading and board offset as YardGames.line_xf and board_xf.
static func game_lane(site: int, at: Vector2) -> bool:
	for game: Dictionary in YardGames.all():
		if game["planet"] != "ochre" or int(game["site"]) != site:
			continue
		var angle := deg_to_rad(float(game["turn"]))
		var delta := at - Vector2(game["at"][0], game["at"][1])
		var along := delta.dot(Vector2(sin(angle), -cos(angle)))
		var side := delta.dot(Vector2(cos(angle), sin(angle)))
		if along >= -7.0 and along <= float(game["long_m"]) + 3.0 and absf(side) <= float(game["wide_m"]) * 0.5 + 3.0:
			return true
		if Vector2(side, along).distance_to(Vector2(4.7, 1.0)) < YardGames.BOARD_REACH + 2.5:
			return true
	return false


## Try the numbered sectors first. Widen the search to the rest of the ring
## when a building stands in the way. The last stand is the note.
static func offset(site: int, k: int, total: int, trial: int) -> Vector2:
	var angle := 0.71 * site + TAU * k / total
	if trial < 12:
		angle += (1 if trial % 2 == 0 else -1) * 0.043 * trial
	else:
		angle += 2.399963 * trial
	var radius := 16.5 + float((trial * 11 + k * 5) % 15)
	return Vector2(sin(angle), cos(angle)) * radius


static func find_stand(frame: Node3D, world: Node, site: int, at: Vector2, found: Array[Transform3D]) -> Variant:
	if game_lane(site, at):
		return null
	var party := OchreSites.evening_ground(HubPlan.entry("ochre", site))
	if party.has_area() and party.grow(2.5).has_point(at):
		return null
	var spot := frame.to_global(Vector3(at.x, 0, at.y))
	for other: Transform3D in found:
		if other.origin.distance_to(spot) < GAP_M:
			return null
	var use := world.get("interactables") as Interactables
	if use == null or use.crowds(spot, 5.0):
		return null
	var reach := TargetReach.for_world(world)
	if reach == null:
		return null
	var up := spot.normalized()
	var cell := reach.field.grid.cell_at(up)
	if cell < 0 or reach.field.cells.is_dirty(cell) or reach.why_ground(up) != "":
		return null
	if reach.keep_out != null and reach.keep_out.blocks(up):
		return null
	if TrashPileView.keep_free.is_valid() and TrashPileView.keep_free.call(spot, 3.0):
		return null
	var front := (frame.global_position - spot).slide(up).normalized()
	if front == Vector3.ZERO:
		return null
	var space := frame.get_world_3d().direct_space_state
	var feet := floor_at(space, spot, up)
	if feet == Vector3.INF or use.crowds(feet, 5.0):
		return null
	var basis := Basis(up.cross(front).normalized(), up, front)
	for dx: float in [-0.5, 0.5]:
		for dz: float in [-0.28, 0.28]:
			var corner := floor_at(space, spot + basis * Vector3(dx, 0, dz), up)
			if corner == Vector3.INF or absf((corner - feet).dot(up)) > 0.15:
				return null
	var approach := floor_at(space, spot + front * 1.4, up)
	if approach == Vector3.INF or absf((approach - feet).dot(up)) > 0.3:
		return null
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.3, 3.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(basis, feet + up * 1.58 + front * 0.6)
	query.collision_mask = PhysLayers.SOLID | PhysLayers.MOUND
	if not space.intersect_shape(query, 1).is_empty() or reach.reach(approach) != "":
		return null
	return Transform3D(basis, feet)


## Start above the site's own dunes. The sphere alone is below them. Ignore
## roofs, protruding rock, sloping edges and unbuilt or missing colliders.
static func floor_at(space: PhysicsDirectSpaceState3D, spot: Vector3, up: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(spot + up * 4.0, spot - up * 1.8, PhysLayers.SOLID | PhysLayers.MOUND)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or (hit["normal"] as Vector3).dot(up) < 0.95:
		return Vector3.INF
	var body := hit["collider"] as CollisionObject3D
	if body == null or (body.collision_layer & PhysLayers.WORLD) == 0:
		return Vector3.INF
	var at: Vector3 = hit["position"]
	return at if absf((at - spot).dot(up)) <= 1.25 else Vector3.INF
