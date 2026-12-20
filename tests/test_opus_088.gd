extends GutTest
## [O088] Dismount clearance. Real HoverSled.mount() / dismount() and Patch on its SphereMotor
## (flat_slide, the game's tuning) on a bare SphereSurface with fixture solids, as tests/test_jump.gd
## builds Lumi. The defect_ tests pin today's behaviour on 6762a034 (they pass while the defect
## stands; flip them when diff 1 lands). The fix_ tests run the prototype in
## systems/opus/o088/dismount_clearance.gd, which is diff 1's search.
## The real-map sweep is tools/opus/o088/sweep.gd (see docs/opus/O088.md).

const Fix := preload("res://systems/opus/o088/dismount_clearance.gd")
const R: float = 1840.0

var lumi: Patch
var sled: HoverSled
var inp: FeelProbe.FeelInput


func before_each() -> void:
	var surf := SphereSurface.new(R)
	lumi = Patch.new()
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	lumi.input = inp
	lumi.enable_sphere(surf, null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)
	sled = HoverSled.new()
	sled.lumi = lumi
	add_child_autofree(sled)


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _box(size: Vector3, at: Vector3, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	add_child_autofree(b)
	b.global_position = Vector3(at.x, R + at.y, at.z)
	return b


## Mounted, settled, then the given dismount. Returns Lumi's position after `settle` ticks.
func _ride_then_get_off(use_fix: bool, settle: int = 60) -> Vector3:
	sled.mount()
	await _ticks(20)
	if use_fix:
		Fix.dismount(sled)
	else:
		sled.dismount()
	await _ticks(settle)
	return lumi.global_position


## A 2.5 m wall 1.0 m to his right (dismount's side is global_basis.x).
func _wall_right() -> float:
	var side: Vector3 = lumi.global_basis.x
	var at: Vector3 = side * 1.15
	var b := _box(Vector3(0.3, 2.5, 6.0) if absf(side.x) > 0.5 else Vector3(6.0, 2.5, 0.3), Vector3(at.x, 1.25, at.z), PhysLayers.WORLD)
	return side.x if absf(side.x) > 0.5 else side.z


func test_defect_dismount_steps_through_a_wall_on_his_right() -> void:
	await _ticks(5)
	var sgn: float = _wall_right()
	var side: Vector3 = lumi.global_basis.x
	var end: Vector3 = await _ride_then_get_off(false)
	assert_false(sled.mounted)
	var across: float = end.dot(side)
	assert_gt(across, 1.3, "today: the side step puts him past the wall face at 1.0 m (%.2f m)" % across)


func test_fix_dismount_keeps_the_wall_side() -> void:
	await _ticks(5)
	_wall_right()
	var side: Vector3 = lumi.global_basis.x
	var end: Vector3 = await _ride_then_get_off(true)
	assert_false(sled.mounted)
	assert_lt(end.dot(side), 0.9, "on the open side of the wall (%.2f m along his right)" % end.dot(side))
	assert_lt(end.distance_to(sled.global_position), HoverSled.REACH, "and the sled is still in reach")
	assert_lt(lumi.global_position.distance_to(sled.global_position), HoverSled.REACH, "he can get back on")


## A raised deck (WORLD slab 1.4 m up, 3 m wide): mounted near its right edge.
func _deck() -> void:
	var side: Vector3 = lumi.global_basis.x
	var b := _box(Vector3(3.0, 0.4, 3.0) if absf(side.x) > 0.5 else Vector3(3.0, 0.4, 3.0), Vector3(-side.x * 0.8, 1.2, -side.z * 0.8), PhysLayers.WORLD)


func test_defect_dismount_off_a_raised_deck_drops_him() -> void:
	_deck()
	lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)
	sled.mount()
	await _ticks(40)
	var h0: float = lumi.sphere.altitude(lumi.global_position)
	sled.dismount()
	await _ticks(90)
	var h1: float = lumi.sphere.altitude(lumi.global_position)
	assert_gt(h0, 1.4, "riding on the deck (%.2f)" % h0)
	assert_lt(h1, 0.6, "today: the side step goes off the edge and he drops to the ground (%.2f)" % h1)


func test_fix_dismount_stays_on_the_deck() -> void:
	_deck()
	lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)
	sled.mount()
	await _ticks(40)
	var h0: float = lumi.sphere.altitude(lumi.global_position)
	Fix.dismount(sled)
	await _ticks(90)
	var h1: float = lumi.sphere.altitude(lumi.global_position)
	assert_gt(h0, 1.4)
	assert_gt(h1, 1.2, "still on the deck (%.2f)" % h1)
	assert_lt(lumi.global_position.distance_to(sled.global_position), HoverSled.REACH, "back on from here")


func test_fix_open_ground_is_unchanged() -> void:
	await _ticks(5)
	var p0: Vector3 = lumi.global_position
	var side: Vector3 = lumi.global_basis.x
	var end: Vector3 = await _ride_then_get_off(true)
	assert_almost_eq(end.dot(side) - p0.dot(side), 1.6, 0.15, "open ground: the same 1.6 m step to the right")


func test_fix_boxed_in_gets_off_in_place() -> void:
	# A tight pen (half-width 0.9 m, 1.2 m PROP walls): no side fits, he gets off over the sled.
	await _ticks(5)
	for k: int in 4:
		var a: float = k * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		var size := Vector3(0.3, 1.2, 2.4) if absf(d.x) > 0.5 else Vector3(2.4, 1.2, 0.3)
		_box(size, Vector3(d.x * 1.05, 0.6, d.z * 1.05), PhysLayers.PROP)
	var p0: Vector3 = lumi.global_position
	var end: Vector3 = await _ride_then_get_off(true)
	var off: Vector3 = end - p0
	off -= Vector3.UP * off.y
	assert_lt(off.length(), 0.6, "inside the pen (%.2f m from where he rode)" % off.length())
	assert_lt(lumi.global_position.distance_to(sled.global_position), HoverSled.REACH, "and can get straight back on")


func test_defect_boxed_in_dismount_lands_in_or_on_a_wall() -> void:
	await _ticks(5)
	for k: int in 4:
		var a: float = k * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		var size := Vector3(0.3, 1.2, 2.4) if absf(d.x) > 0.5 else Vector3(2.4, 1.2, 0.3)
		_box(size, Vector3(d.x * 1.05, 0.6, d.z * 1.05), PhysLayers.PROP)
	var p0: Vector3 = lumi.global_position
	var end: Vector3 = await _ride_then_get_off(false)
	var off: Vector3 = end - p0
	off -= Vector3.UP * off.y
	var h: float = lumi.sphere.altitude(end) - lumi.sphere_motor.ride_height
	assert_true(off.length() > 0.9 or h > 0.5, "today: past the pen wall or on top of it (%.2f m out, %.2f m up)" % [off.length(), h])
