extends GutTest
## [todo-qa] GF-002: nothing can leave you stuck. The pocket watch lifts Lumi out of a shut-in
## pocket on the ground; Patch._perch_watch does the same up on things (a ledge of a wreck with
## no hop back down). Lumi stands on a 0.7 m crate here; _perch_watch is driven by hand and
## _perch_rescue is counted, not run (no world in a unit test).

const R: float = 1840.0

class CountingPatch extends Patch:
	var asked: int = 0

	func _perch_rescue() -> void:
		asked += 1


var lumi: CountingPatch
var inp: FeelProbe.FeelInput


func before_each() -> void:
	var surf := SphereSurface.new(R)
	lumi = CountingPatch.new()
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	lumi.input = inp
	lumi.enable_sphere(surf, null)
	add_child_autofree(lumi)
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.PROP
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 0.7, 3.0)
	cs.shape = box
	b.add_child(cs)
	add_child_autofree(b)
	b.global_position = Vector3(0, R + 0.35, 0)
	lumi.place_on_sphere(Vector3(0, R + 0.7, 0), Vector3.FORWARD)
	for k: int in 30:
		await get_tree().physics_frame


func _watch(secs: float, trying: bool = true) -> void:
	var dt: float = 1.0 / 60.0
	for k: int in int(secs / dt):
		lumi._perch_watch(dt, trying)


func test_he_stands_up_on_the_crate() -> void:
	assert_true(lumi.sphere_motor.grounded)
	assert_true(lumi._perched_up(), "up on something, %.2f m" % lumi.sphere.altitude(lumi.global_position))


func test_trying_and_hopping_up_there_gets_a_lift() -> void:
	_watch(0.1)
	for k: int in Patch.PERCH_HOPS:
		lumi._on_hop()
	_watch(Patch.PERCH_RESCUE_S + 0.2)
	assert_eq(lumi.asked, 1, "lifted to open ground once")


func test_standing_still_up_there_is_left_alone() -> void:
	_watch(0.1)
	for k: int in Patch.PERCH_HOPS:
		lumi._on_hop()
	_watch(Patch.PERCH_RESCUE_S * 2.0, false)
	assert_eq(lumi.asked, 0, "no input, no lift")


func test_no_hops_no_lift() -> void:
	_watch(Patch.PERCH_RESCUE_S * 2.0)
	assert_eq(lumi.asked, 0, "pushing without trying a hop is not being stuck")


func test_in_a_film_no_lift() -> void:
	_watch(0.1)
	for k: int in Patch.PERCH_HOPS:
		lumi._on_hop()
	lumi.cine_hold = true
	_watch(Patch.PERCH_RESCUE_S + 0.2)
	assert_eq(lumi.asked, 0)
