extends RefCounted
## Where things can stand round a landmark: what bell, carousel and sprout ask of the ground.
## A base's floor may be land, a deck or a raft, so the solid world is asked before the terrain.

const UP_M: float = 3.0
const DOWN_M: float = 4.0
const FAR_CONSOLE_M: float = 7.5
const DECK_M: float = SphereWater.BELOW_LAND + 0.15
const PAD_CLEAR_M: float = 9.5


## The point on the ground under the landmark's crown. An act's foot may be the console in front of it.
static func middle(a: WakeAct) -> Vector3:
	return a.top - a.up * (a.top - a.foot).dot(a.up)


## What small things gather round: the landmark's middle, or on the big ones, whose console stands
## well away from them, that console.
static func heart(a: WakeAct) -> Vector3:
	var mid: Vector3 = middle(a)
	return mid if (a.foot - mid).length() < FAR_CONSOLE_M else a.foot


## The floor at a place: {"pos", "up", "water"}.
static func floor_at(a: WakeAct, p: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(p + a.up * UP_M, p - a.up * DOWN_M, PhysLayers.WORLD)
	var hit: Dictionary = a.get_world_3d().direct_space_state.intersect_ray(q)
	var land: Vector3 = surface(a, p)
	var wet: bool = is_water(a, p)
	if not hit.is_empty() and (hit["normal"] as Vector3).dot(a.up) > 0.7:
		var at: Vector3 = hit["position"]
		if not wet or (at - land).dot(a.up) > DECK_M:  # a deck over the water, not the shore's own ground
			return {"pos": at, "up": hit["normal"], "water": false}
	return {"pos": land, "up": a.up, "water": wet}


static func is_water(a: WakeAct, p: Vector3) -> bool:
	var sea: Node3D = own_sea(a)
	if sea != null:
		var at: Vector3 = sea.to_local(p)
		if Vector2(at.x, at.z).length() < float(sea.get("radius")) * 0.88:
			return (sea.call("bed_at", at.x, at.z) as Vector2).x < _level(sea) - 0.05
	var f: SphereField = a.world.get("field") as SphereField
	return f != null and f.is_water(f.grid.cell_at(p.normalized()))


## A base out at sea brings a round of water of its own, over cells the planet counts as land.
static func own_sea(a: WakeAct) -> Node3D:
	if a.has_meta("own_sea"):
		var kept: Variant = a.get_meta("own_sea")
		return kept as Node3D if kept is Object and is_instance_valid(kept) else null
	var found: Node3D = null
	var prefab: SitePrefab = a.purpose.sm.prefab(a.site)
	if prefab and prefab.content:
		for c: Node in prefab.content.get_children():
			if c is Node3D and c.has_method("bed_at") and c.get("ocean") is Node3D and c.get("radius") != null:
				found = c
	a.set_meta("own_sea", found if found else false)
	return found


static func _level(sea: Node3D) -> float:
	return (sea.get("ocean") as Node3D).position.y


## The land's surface at a place, or the water's.
static func surface(a: WakeAct, p: Vector3) -> Vector3:
	var sea: Node3D = own_sea(a)
	if sea != null and is_water(a, p):
		var at: Vector3 = sea.to_local(p)
		if Vector2(at.x, at.z).length() < float(sea.get("radius")) * 0.88:
			return sea.to_global(Vector3(at.x, _level(sea), at.z))
	var f: SphereField = a.world.get("field") as SphereField
	if f == null or f.terrain == null:
		return p
	var u: Vector3 = p.normalized()
	return f.terrain.ground(u) - (u * SphereWater.BELOW_LAND if is_water(a, p) else Vector3.ZERO)


## Nothing solid within r of a place (from knee height up to high), and not on the rocket's pad.
static func is_free(a: WakeAct, p: Vector3, r: float, high: float) -> bool:
	if (p - a.pad()).slide(a.up).length() < PAD_CLEAR_M:
		return false
	var box := BoxShape3D.new()
	box.size = Vector3(r * 2.0, maxf(high - 0.4, 0.1), r * 2.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = PhysLayers.SOLID
	q.transform = Transform3D(a.global_basis.orthonormalized(), p + a.up * (0.4 + box.size.y * 0.5))
	return a.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## A direction on the ground, degrees round from the side that faces the pad.
static func way(a: WakeAct, deg: float) -> Vector3:
	return (-a.global_basis.z).rotated(a.up, deg_to_rad(deg)).slide(a.up).normalized()


## The planet's own ground colours (data/planets/<id>/planet.json look.ground).
static func colours() -> Dictionary:
	var g: Variant = PlanetCfg.look(PlanetCfg.current_or("verdance")).get("ground", {})
	return g if g is Dictionary else {}


static func colour(v: Variant, fallback: Color) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color.html(v) if v is String and (v as String).is_valid_html_color() else fallback


## A skin over a stack of rings with the same number of points (closed rings, bottom to top).
static func loft(rings: Array[PackedVector3Array], colours_: Array[Color]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var n: int = rings[0].size()
	for i: int in rings.size():
		for p: Vector3 in rings[i]:
			st.set_color(colours_[i])
			st.add_vertex(p)
	for i: int in rings.size() - 1:
		for k: int in n:
			var a0: int = i * n + k
			var a1: int = i * n + (k + 1) % n
			for v: int in [a0, a0 + n, a1, a1, a0 + n, a1 + n]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()
