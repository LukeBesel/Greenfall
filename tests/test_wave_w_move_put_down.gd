extends GutTest
## Where a bale goes when Lumi puts it down on the round world (Patch._put_down_spot). It went 1.25 m
## ahead whatever stood there: into the wall he faced, over the fence, onto the roof over his head.

const R: float = 1840.0

var lumi: Patch
var _yard: Node3D
var _was: float
var _put_at: Vector3  # the last bale put down, from Lumi


func before_each() -> void:
	_was = JunkCube.planet_radius
	JunkCube.planet_radius = 0.0
	_yard = Node3D.new()
	add_child_autofree(_yard)
	var cubes := Node3D.new()
	cubes.name = "Cubes"
	_yard.add_child(cubes)
	lumi = Patch.new()
	lumi.input = FeelProbe.FeelInput.new()
	lumi.enable_sphere(SphereSurface.new(R), null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3.UP * R, SphereMath.any_perpendicular(Vector3.UP))


func after_each() -> void:
	JunkCube.planet_radius = _was


## A solid box, its middle this far ahead of Lumi (or that way, `turn` radians round) and this high
## over the ground. `far`: as the houses between the bases, whose one body stands at the planet's centre.
func _box(size: Vector3, ahead: float, height: float, layer: int, far: bool = false, turn: float = 0.0) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	_yard.add_child(b)
	var way: Vector3 = lumi.forward().rotated(Vector3.UP, turn)
	var at := Transform3D(Basis.looking_at(way, Vector3.UP), Vector3.UP * (R + height) + way * ahead)
	if far:
		cs.transform = at
	else:
		b.global_transform = at


func _bale() -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0, "colors": [Color(0.5, 0.45, 0.4)]})
	_yard.get_node("Cubes").add_child(c)
	c.freeze = true
	c.global_position = lumi.global_position + Vector3.UP * 3.0
	return c


## Puts a bale down and says where it will lie: x = metres ahead of him, y = its middle over the
## ground, z = metres from him.
func _put_down() -> Vector3:
	for k: int in 3:
		await get_tree().physics_frame
	var c := _bale()
	lumi.pick_up(c)
	var fwd: Vector3 = lumi.forward()
	var from: Vector3 = lumi.global_position
	lumi.world = _yard  # only for the call: the yard has nothing else a world has
	lumi.place_top_cube()
	lumi.world = null
	var at: Vector3 = (c.get_meta(Patch.DROP_POSE) as Transform3D).origin
	c.free()
	_put_at = at - from
	return Vector3((at - from).dot(fwd), at.length() - R, (at - from).slide(Vector3.UP).length())


func _size() -> float:
	var c := _bale()
	var s: float = c.size
	c.free()
	return s


func test_on_open_ground_it_goes_ahead_as_always() -> void:
	var at: Vector3 = await _put_down()
	assert_almost_eq(at.x, 1.25, 0.03)
	assert_almost_eq(at.y, _size() * 0.5 + 0.02, 0.03)


func test_facing_a_wall_it_does_not_go_into_the_wall() -> void:
	for layer: int in [PhysLayers.WORLD, PhysLayers.PROP]:
		_box(Vector3(6, 4, 3), 2.3, 2.0, layer)  # its face 0.8 m ahead
		var at: Vector3 = await _put_down()
		assert_lt(at.x + _size() * 0.5, 0.85, "clear of the wall (layer %d)" % layer)
		assert_lt(at.z, Patch.PICKUP_RANGE - 0.4, "still in reach")
		assert_almost_eq(at.y, _size() * 0.5 + 0.02, 0.03, "on the ground")
		_yard.get_child(1).free()


func test_a_fence_in_between_keeps_it_on_his_side() -> void:
	_box(Vector3(6, 1.2, 0.08), 0.75, 0.6, PhysLayers.PROP)
	var at: Vector3 = await _put_down()
	assert_lt(at.x, 0.75, "not over the fence")


## On the sled he rides 0.55 m higher: a barrier he can't reach over on foot stays one.
func test_on_the_sled_it_does_not_go_over_a_barrier_either() -> void:
	for ride: float in [0.0, HoverSled.RIDE_LIFT]:
		lumi.sphere_motor.ride_height = ride
		lumi.place_on_sphere(Vector3.UP * R, lumi.forward())
		_box(Vector3(6, 0.8, 0.08), 0.75, 0.4, PhysLayers.PROP)
		var at: Vector3 = await _put_down()
		assert_almost_eq(lumi.global_position.length() - R, ride, 0.05, "he rides that high")
		assert_lt(at.x + _size() * 0.5, 0.75, "on his side (%.2f m up)" % ride)
		assert_almost_eq(at.y, _size() * 0.5 + 0.02, 0.03, "on the ground")
		_yard.get_child(1).free()


func test_the_houses_and_fences_between_the_bases_are_walls_too() -> void:
	for high: float in [4.0, 1.7]:
		for deep: float in [3.0, 0.08]:
			_box(Vector3(6, high, deep), 0.8 + deep * 0.5, high * 0.5, PhysLayers.WORLD, true)
			var at: Vector3 = await _put_down()
			assert_lt(at.x + _size() * 0.5, 0.85, "%.1f m high, %.2f m deep: on his side" % [high, deep])
			assert_almost_eq(at.y, _size() * 0.5 + 0.02, 0.03, "on the ground")
			_yard.get_child(1).free()


## Between two houses, 1.3 m apart, and he looks 23 degrees past the gap's line: straight ahead is the
## one house, 46 degrees round the other.
func test_in_a_gap_he_looks_into_askew_it_goes_along_the_gap() -> void:
	for askew: float in [0.4, -0.4]:
		for side: float in [PI * 0.5, -PI * 0.5]:
			_box(Vector3(6, 4, 3), 0.65 + 1.5, 2.0, PhysLayers.WORLD, true, askew + side)
		var at: Vector3 = await _put_down()
		var across: float = absf(_put_at.dot(lumi.forward().rotated(Vector3.UP, askew + PI * 0.5)))
		assert_lt(across + _size() * 0.5, 0.65, "clear of both houses (%.1f)" % askew)
		assert_almost_eq(at.y, _size() * 0.5 + 0.02, 0.03, "on the ground")
		_yard.get_child(1).free()
		_yard.get_child(1).free()


## Nowhere to put it: on top of what stands ahead, as before, not inside it.
func test_walled_in_all_round_it_goes_on_top() -> void:
	for k: int in 4:
		_box(Vector3(6, 1.7, 1), 1.15, 0.85, PhysLayers.WORLD, true, k * PI * 0.5)
	var at: Vector3 = await _put_down()
	assert_almost_eq(at.x, 1.25, 0.03)
	assert_almost_eq(at.y, 1.7 + _size() * 0.5 + 0.02, 0.03)


## The streamer's own collider is no wall: a bale still goes ahead on a slope.
func test_the_ground_is_no_wall() -> void:
	var g: SphereGrid = SphereGrid.for_hex_size(6, 10.0)
	var t := SphereTerrain.new(g, 4471)
	var s := SphereStreamer.new()
	add_child_autofree(s)
	s.setup(g, t, SphereCells.new(g.cell_count()))
	var d: Vector3 = g.centers[g.cell_at(Vector3(0.1, 1, 0))]
	s.set_centre("lumi", t.ground(d) + d, SphereStreamer.BODY)
	s.set_centre("view", t.ground(d) + d * 6.0, SphereStreamer.VIEW)
	s.settle()
	for k: int in 3:
		await get_tree().physics_frame
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = BoxShape3D.new()
	q.transform = Transform3D(Basis(), t.ground(d))
	q.collision_mask = PhysLayers.SOLID
	assert_false(lumi.get_world_3d().direct_space_state.intersect_shape(q).is_empty(), "the ground's collider is there")
	assert_false(lumi._blocked(Vector3.ONE, q.transform), "and blocks nothing")


func test_under_a_low_roof_it_goes_on_the_ground() -> void:
	_box(Vector3(3, 0.1, 3), 2.4, 2.1, PhysLayers.WORLD)
	var at: Vector3 = await _put_down()
	assert_almost_eq(at.y, _size() * 0.5 + 0.02, 0.03, "not on the roof")
	assert_almost_eq(at.x, 1.25, 0.03)


func test_a_low_plate_carries_it() -> void:
	_box(Vector3(1.4, 0.3, 1.0), 1.25, 0.15, PhysLayers.PROP)
	var at: Vector3 = await _put_down()
	assert_almost_eq(at.y, 0.3 + _size() * 0.5 + 0.02, 0.03, "on top of it, not inside")
	assert_almost_eq(at.x, 1.25, 0.03)


func test_a_tower_grows_also_close_to_a_wall() -> void:
	var first := _bale()
	first.global_position = lumi.global_position + lumi.forward() * 1.25 + Vector3.UP * first.size * 0.5
	first.global_basis = Basis.looking_at(lumi.forward(), Vector3.UP)
	_box(Vector3(6, 4, 1), 1.25 + first.size * 0.53 + 0.5, 2.0, PhysLayers.WORLD)
	var at: Vector3 = await _put_down()
	assert_almost_eq(at.x, 1.25, 0.03)
	assert_almost_eq(at.y, first.size * 1.5 + 0.02, 0.05, "on the bale that lies there")
