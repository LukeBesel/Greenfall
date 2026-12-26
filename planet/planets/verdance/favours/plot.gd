extends RefCounted
## One test per physics step. Check the old place first on a return flight.
## Positions are relative to HubFrame. Re-probe the actual floor after a
## yard upgrade. Never trust absolute coordinates saved on a different globe.

const TRIES := 192
const FRONT_M := 1.9
const PAD_M := 18.0
const WALK_M := 75.0

var frame: Node3D
var field: SphereField
var use: Interactables
var town: VerdanceSite
var decor: Decor
var reach: TargetReach
var kept: Array[Rect2] = []


func survey(host: Node3D, world: Node, site: int, yard: SitePrefab) -> void:
	frame = host
	field = world.get("field") as SphereField
	use = world.get("interactables") as Interactables
	reach = TargetReach.for_field(field, host.get_world_3d().direct_space_state, host)
	if host.get_parent() is HubFrame:
		decor = (host.get_parent() as HubFrame).node("Decor") as Decor
	for child: Node in yard.content.get_children() if yard.content else []:
		if child is VerdanceSite:
			town = child as VerdanceSite
			kept.append_array(town.footprints())
			kept.append_array(town.prop_rects())
	for key: String in ["spot", "line"]:
		var a: Variant = TownEvenings.peek(site).get(key)
		if a is Array and a.size() >= 3:
			_reserve(Vector3(float(a[0]), float(a[1]), float(a[2])), 5.0)
	for game: Dictionary in YardGames.all():
		if game["planet"] == "verdance" and int(game["site"]) == site:
			kept.append(lane(game))
	var races := world.get_node_or_null("Races") as Races
	for race: Dictionary in races.defs if races else []:
		_reserve(frame.to_local(races.board_xf(race).origin), 6.0)


## Keep the line, its approach, the targets and the board free even before
## the yard game unlocks. Yard positions and turns are in this frame.
static func lane(game: Dictionary) -> Rect2:
	var origin := Vector2(game["at"][0], game["at"][1])
	var angle := deg_to_rad(float(game["turn"]))
	var forward := Vector2(sin(angle), -cos(angle))
	var right := Vector2(cos(angle), sin(angle))
	var side := float(game["wide_m"]) * 0.5
	var box := Rect2(origin, Vector2.ZERO)
	for end: float in [-3.0, float(game["long_m"])]:
		box = box.expand(origin + forward * end + right * side)
		box = box.expand(origin + forward * end - right * side)
	return box.expand(origin + right * 4.7 + forward).grow(1.5)


func _reserve(local: Vector3, m: float) -> void:
	kept.append(Rect2(local.x - m, local.z - m, 2.0 * m, 2.0 * m))


## The old object is close to the pad. The three places that can help are
## roughly one short street apart. The second pass can use a different street.
static func candidate(site: int, station: int, trial: int) -> Vector3:
	var a := site * 1.618034
	var spin := trial * 2.399963
	var r := PAD_M + 4.0 + 5.0 * sin(0.7 * spin)
	if station == 0:
		a += PI + spin
		if trial >= 48:
			r = 28.0 + 18.0 * absf(sin(0.76 * spin))
	else:
		a += (station - 1) * TAU / 3.0
		if trial < 64:
			a += 0.48 * sin(spin)
			r = WALK_M + 14.0 * sin(0.73 * spin)
		else:
			a += spin
			r = 58.0 + 28.0 * sin(0.51 * spin)
	return Vector3(sin(a), 0, -cos(a)) * r


func _dry(d: Vector3, g: Vector3) -> bool:
	var c := field.hex_at(g)
	if c < 0 or field.hex_hub[c] != 0 or field.is_water(c) or field.ground_height(c, g) > 0.04:
		return false
	if field.keep_out.is_valid() and bool(field.keep_out.call(d)):
		return false
	return not (TrashPileView.keep_free.is_valid() and bool(TrashPileView.keep_free.call(g, 1.45)))


## Returns a local transform, or null to keep looking.
func try_at(q: Vector3, placed: Array[Transform3D], last_pass: bool) -> Variant:
	var centre := Vector2(q.x, q.z)
	for old: Transform3D in placed:
		if centre.distance_to(Vector2(old.origin.x, old.origin.z)) < (13.0 if last_pass else 36.0):
			return null
	for r: Rect2 in kept:
		if r.grow(1.7).has_point(centre):
			return null
	if is_instance_valid(town) and town.layout and town.layout.surface_at(q.x, q.z) == CityLayout.Surface.ROAD:
		return null
	if is_instance_valid(decor) and decor._near_anchor(q):
		return null
	var up := frame.to_global(q).normalized()
	var g: Vector3 = field.terrain.ground(up)
	if not _dry(up, g) or use.crowds(g, 4.5) or not reach.is_free(up):
		return null
	var front := (frame.global_position - g).slide(up).normalized()
	if front.is_zero_approx():
		return null
	var right := up.cross(front)
	var high := 0.0
	for side: float in [-0.88, 0.88]:
		for depth: float in [-0.52, 0.52]:
			var corner := (g + right * side + front * depth).normalized()
			var p: Vector3 = field.terrain.ground(corner)
			var h := (p - g).dot(up)
			if absf(h) > 0.09 or not _dry(corner, p) or not reach.is_free(corner):
				return null
			high = maxf(h, high)
	var approach := (g + front * FRONT_M).normalized()
	if not reach.escapes(approach):
		return null
	# The feet extend into the soil. Leave height for a pavement over it.
	var hit := frame.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(g + up * 0.45, g, PhysLayers.WORLD))
	if not hit.is_empty():
		high = maxf(high, ((hit["position"] as Vector3) - g).dot(up))
	if high > 0.19:
		return null
	return frame.global_transform.affine_inverse() * Transform3D(Basis(right, up, front), g + up * high)
