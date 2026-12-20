extends RefCounted
## [O088] Prototype of the proposed dismount clearance search (not loaded by the game). The
## production HoverSled.dismount() moves Lumi 1.6 m along his right (global_basis.x) with no check.
## Proposed: try right, left, back, forward at 1.6 m (then 2.4 m); take the first offset where
## - his collision cylinder fits (no WORLD / PROP overlap outside the "ground" group),
## - nothing solid lies between the sled and that spot at body height (no step through a wall,
##   fence or bridge railing),
## - there is ground within STEP_DROP of the deck he rode on (no step off a bridge, a roof, a crate),
## - it is not water he could not walk on (unless the sled itself is parked over water),
## otherwise he gets off in place (over the parked sled, which has no collider), so he can always
## get back on. Mirrors docs/opus/O088.md's diff 1 (player/vehicle.gd), which calls the same
## search as HoverSled._clear_step().

const OFFSETS: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
const RANGES: Array[float] = [1.6, 2.4]
const STEP_DROP: float = 0.6


## The production dismount with the side step replaced by the clearance search.
static func dismount(sled: HoverSled) -> void:
	if not sled.mounted or sled.lumi == null:
		return
	var lumi: Patch = sled.lumi
	var pos0: Vector3 = lumi.global_position
	var basis0: Basis = lumi.global_basis
	var step: Vector3 = clear_step(lumi, pos0, basis0, HoverSled.RIDE_LIFT)
	sled.dismount()
	lumi.global_position = pos0 + step


## Offset (world) from the riding body position to where he stands after getting off.
static func clear_step(lumi: Patch, pos: Vector3, b: Basis, lift: float) -> Vector3:
	var u: Vector3 = lumi.up()
	var space := lumi.get_world_3d().direct_space_state if lumi.is_inside_tree() else null
	if space == null:
		return b.x * 1.6
	var deck: Vector3 = pos - u * (lumi.sphere_motor.ride_height)  # the ground under the sled
	var over_water: bool = lumi._water_at(pos)
	for r: float in RANGES:
		for o: Vector2 in OFFSETS:
			var d: Vector3 = (b.x * o.x + b.z * o.y) * r
			if _fits(lumi, space, u, pos, deck, d, over_water):
				return d
	return Vector3.ZERO  # in place: over the parked sled


static func _fits(lumi: Patch, space: PhysicsDirectSpaceState3D, u: Vector3, pos: Vector3, deck: Vector3, d: Vector3, over_water: bool) -> bool:
	var to: Vector3 = deck + d
	if not over_water and lumi._water_at(to) and not _hover_after(lumi):
		return false
	# Ground under the spot: the deck he rides on (a ray from above) or the planet's own.
	var ex: Array[RID] = [lumi.get_rid()]
	var q := PhysicsRayQueryParameters3D.create(to + u * 1.2, to - u * 3.0, PhysLayers.WORLD | PhysLayers.PROP, ex)
	var hit := space.intersect_ray(q)
	var gnd: Vector3 = to - u * lumi.sphere.altitude(to)
	if not hit.is_empty() and ((hit["position"] as Vector3) - gnd).dot(u) > 0.0:
		gnd = hit["position"]
	if (deck - gnd).dot(u) > STEP_DROP:
		return false  # off a deck, a roof or a crate
	# Nothing solid on the way at body height: a slim box swept from the sled to the spot (rays
	# slipped between a railing's two bars).
	var sweep := PhysicsShapeQueryParameters3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.3, 0.9, 0.3)
	sweep.shape = slab
	sweep.collision_mask = PhysLayers.SOLID
	sweep.exclude = ex
	sweep.transform = Transform3D(lumi.global_basis, deck + u * 0.75)
	sweep.motion = gnd - deck
	if space.cast_motion(sweep)[0] < 1.0:
		return false
	# His cylinder fits there.
	var cs: CollisionShape3D = lumi._shape
	if cs == null or cs.shape == null:
		return true
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = cs.shape
	sq.collision_mask = PhysLayers.SOLID
	sq.exclude = ex
	sq.transform = Transform3D(lumi.global_basis, gnd + u * (cs.position.y + 0.02))
	for h2: Dictionary in space.intersect_shape(sq, 8):
		if not _ground(h2):
			return false
	return true


static func _hover_after(lumi: Patch) -> bool:
	return lumi.stat("hover_water") >= 1.0 or (lumi.world != null and lumi.world.has_meta("hover_water"))


static func _ground(hit: Dictionary) -> bool:
	var co: Object = hit.get("collider")
	return co is Node and (co as Node).is_in_group("ground")


## Proposed diff 2 (player/patch.gd _rescue): the pocket rescue brings a parked sled that was
## left in the pocket (within SLED_CARRY_M of where he was and itself shut in on foot) to where it
## puts him, so a rider who got off in a pocket the sled could reach and a walker cannot leave
## (an islet, a low fence, a yard) does not lose the sled. Same production _rescue first.
const SLED_CARRY_M: float = 12.0


static func rescue_with_sled(lumi: Patch, sled: HoverSled) -> void:
	var from: Vector3 = lumi.global_position
	var r0: int = lumi.rescues
	lumi._rescue()
	if lumi.rescues == r0 or sled == null or sled.mounted:
		return
	if sled.global_position.distance_to(from) > SLED_CARRY_M:
		return
	var t: TargetReach = TargetReach.for_world(lumi.world, true, lumi)
	if t == null or not t.shut_in(sled.global_position, lumi._junk_node(), false):
		return  # he can walk back to it
	var u: Vector3 = lumi.up()
	sled.global_transform = Transform3D(lumi.global_basis, lumi.global_position - u * lumi.sphere_motor.ride_height - lumi.global_basis.z * 1.2)
