extends GutTest
## While frost (or heat) has stopped the booster, a held boost key does not run, so it must not
## empty the boost charge either: he would come out of the 7 s stop with no boost left.

class Ground:
	extends Node3D
	var field: HexField = null
	var sky_director: Node = null


var _planet: String


func before_each() -> void:
	_planet = PlanetCfg.current


func after_each() -> void:
	PlanetCfg.use_planet(_planet)
	GameState.flags.erase("field_thermostat")


func _lumi() -> Patch:
	PlanetCfg.use_planet("rime")
	var lumi := Patch.new()
	var inp := FeelProbe.FeelInput.new()
	inp.world_space = true
	inp.stick = Vector3.RIGHT
	inp.boost = true
	lumi.input = inp
	lumi.enable_sphere(SphereSurface.new(1840.0), null)
	add_child_autofree(lumi)
	lumi.set_physics_process(false)
	lumi.place_on_sphere(Vector3.UP * 1840.0, Vector3.FORWARD)
	var w := Ground.new()
	add_child_autofree(w)
	lumi.world = w
	lumi.thermal.configure("rime")
	return lumi


func test_a_frozen_booster_leaves_the_charge_alone() -> void:
	var lumi := _lumi()
	lumi.thermal.reset_left = 7.0
	for i: int in 180:
		lumi._move(1.0 / 60.0)
	assert_gt(lumi.thermal.reset_left, 0.0, "still stopped by the frost")
	assert_almost_eq(lumi.boost_charge.charge, 1.0, 0.001, "a boost that does not run costs no charge")
	assert_almost_eq(lumi.sphere_motor.boost_t, 0.0, 0.001, "and does not run")


func test_a_working_booster_still_drains_and_warms() -> void:
	var lumi := _lumi()
	lumi.thermal.load_fraction = 0.8
	for i: int in 120:
		lumi._move(1.0 / 60.0)
	assert_lt(lumi.boost_charge.charge, 0.9)
	assert_lt(lumi.thermal.load_fraction, 0.8, "boosting shakes the frost off")
