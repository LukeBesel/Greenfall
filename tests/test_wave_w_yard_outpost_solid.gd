extends GutTest
## A repaired outpost's sign, lamp, dial, water tank and recharge pad were solid only until the game
## was continued or Lumi came back to the base: Outpost.set_level (the repair) gave them their
## colliders, Outpost.setup (built again from the save) did not, so he walked through them.


class FakeWorld:
	extends Node3D
	var field: HexField
	var patch: Node3D
	var outposts: Outposts


var _old: Array


func before_each() -> void:
	_old = [GameState.world, GameState.stats.duplicate(true)]
	GameState.world = {}


func after_each() -> void:
	GameState.world = _old[0]
	GameState.stats = _old[1]


func _world() -> FakeWorld:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var w := FakeWorld.new()
	w.field = HexField.new(3, 10.0, 4471, CityLayout.new(4471, 150.0, false))
	w.field.generate(types, Vector2i(1, 2))
	add_child_autofree(w)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.outposts = Outposts.new()
	w.outposts.world = w
	w.add_child(w.outposts)
	w.outposts.setup()
	return w


## Every solid part of the outpost: its size and where it stands, in the outpost's own frame.
func _solids(o: Outpost) -> Array[String]:
	var out: Array[String] = []
	var body: Node = o._fixed.get_node_or_null("Props") if o._fixed else null
	if body == null:
		return out
	for n: Node in body.get_children():
		var cs := n as CollisionShape3D
		if cs == null:
			continue
		var size: Vector3 = (cs.shape as BoxShape3D).size if cs.shape is BoxShape3D else Vector3((cs.shape as CylinderShape3D).radius, (cs.shape as CylinderShape3D).height, 0.0)
		out.append("%s at %s" % [size.snappedf(0.05), o.to_local(cs.global_position).snappedf(0.05)])
	out.sort()
	return out


## A ray 0.6 m above the ground from 1.2 m away (`from`: +1 in front, -1 behind) to the middle of a part.
func _bumps_into(o: Outpost, at: Vector3, from: float = 1.0) -> bool:
	var a: Vector3 = o.to_global(at + Vector3(0.0, 0.6, 1.2 * from))
	var b: Vector3 = o.to_global(at + Vector3(0.0, 0.6, 0.0))
	return not o.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b)).is_empty()


func test_an_outpost_from_the_save_is_as_solid_as_on_the_day_it_was_repaired() -> void:
	var w: FakeWorld = _world()
	assert_true(w.outposts.repair(0, false, true))
	assert_true(w.outposts.repair(1, false, true))
	assert_true(w.outposts.upgrade(1, false, true))
	assert_true(w.outposts.upgrade(1, false, true))
	await get_tree().process_frame
	var first: Array[String] = _solids(w.outposts.items[0])
	var third: Array[String] = _solids(w.outposts.items[1])
	assert_gt(first.size(), 3, "a repaired outpost has solid parts")
	assert_gt(third.size(), 3, "and one at the top level")
	GameState.world = JSON.parse_string(JSON.stringify(GameState.world))  # save and Continue
	var again: FakeWorld = _world()
	assert_eq(again.outposts.items[0].level, 1)
	assert_eq(again.outposts.items[1].level, 3)
	assert_eq(_solids(again.outposts.items[0]), first, "level 1 after Continue")
	assert_eq(_solids(again.outposts.items[1]), third, "level 3 after Continue")
	assert_null(again.outposts.items[2]._fixed, "the third is still a wreck")


func test_lumi_cannot_walk_through_the_sign_and_the_tank_of_a_saved_outpost() -> void:
	var o := Outpost.new()
	add_child_autofree(o)
	o.setup(0, 1, null)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(_bumps_into(o, Outpost.SIGN), "the sign's post")
	assert_true(_bumps_into(o, Outpost.DRUM), "the water tank")
	assert_true(_bumps_into(o, Outpost.DIAL), "the dial's post")
	assert_true(_bumps_into(o, Outpost.LAMP, -1.0), "the lamp's mast")
