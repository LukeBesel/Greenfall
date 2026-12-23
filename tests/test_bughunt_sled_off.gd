extends GutTest
## Bug hunt, 23 Dec: getting off the hover-sled (player/vehicle.gd).
## - At speed he kept the sled's speed: 20 m and more past the sled, over 50 m from level 3.
## - In the air (over a crest, off a ledge, on the boost's lift) the sled stayed parked up there.
## - Beside a bale, or with one in his hands, the screen said "pick up" while E rode the sled, and at
##   the workbench every E after the ride put him back on the sled: the bench never opened.

const R: float = 1840.0
const DT: float = 1.0 / 60.0


class Yard:
	extends Node3D
	var field: HexField = null
	var sky_director: Node = null
	var orbit: SliceOrbit
	var bench: Vector3 = Vector3.INF

	func near_bench() -> bool:
		return bench != Vector3.INF and _lumi().global_position.distance_to(bench) < 3.2

	func bench_pos() -> Vector3:
		return bench

	func _lumi() -> Patch:
		return get_node("Lumi") as Patch

	func interact_prompt(_p: Patch) -> String:
		var ride: String = orbit.sites.interact_prompt()
		return ride if ride != "" else ("E   Open the workbench" if near_bench() else "")


var _world: Yard
var _lumi: Patch
var _keys: FeelProbe.FeelInput
var _sled: HoverSled
var _upgrades: Dictionary
var _planet: String


func before_each() -> void:
	_planet = PlanetCfg.current
	PlanetCfg.use_planet("verdance")
	HoverSled.register_upgrade()
	_upgrades = GameState.upgrades.duplicate(true)
	GameState.upgrades[HoverSled.UPGRADE_ID] = 3
	_world = Yard.new()
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.sites = autofree(OrbitSites.new())
	add_child_autofree(_world)
	_lumi = Patch.new()
	_lumi.name = "Lumi"
	_keys = FeelProbe.FeelInput.new()
	_keys.world_space = true
	_lumi.input = _keys
	_lumi.enable_sphere(SphereSurface.new(R), null)
	_world.add_child(_lumi)
	_lumi.set_physics_process(false)
	_lumi.world = _world
	_lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)
	_sled = HoverSled.new()
	_sled.name = "HoverSled"
	_sled.lumi = _lumi
	_world.add_child(_sled)
	_sled.set_process(false)
	_sled.global_position = _lumi.global_position
	_world.orbit.sites.sled = _sled


func after_each() -> void:
	GameState.upgrades = _upgrades
	PlanetCfg.use_planet(_planet)


func _run(seconds: float) -> void:
	for i: int in int(seconds / DT):
		_lumi._move(DT)


## Metres of the sled over the planet's ground.
func _high() -> float:
	return _sled.global_position.length() - R


func test_getting_off_at_full_speed_he_stays_by_the_sled() -> void:
	_sled.mount()
	_keys.stick = Vector3.RIGHT
	_keys.boost = true
	_run(5.0)
	assert_gt(_lumi.sphere_motor.hv.length(), 40.0, "(set-up) level 3, boosting")
	_keys.stick = Vector3.ZERO
	_keys.boost = false
	_sled.dismount()
	_run(3.0)
	assert_lt(_lumi.global_position.distance_to(_sled.global_position), HoverSled.REACH, "he stands beside the sled he got off")
	assert_true(_sled.takes_e(), "and E takes him on again")


func test_getting_off_in_the_air_leaves_the_sled_on_the_ground() -> void:
	_sled.mount()
	_run(1.0)
	_lumi.global_position += _lumi.up() * 4.0  # over a crest at speed, or off a ledge
	_lumi.sphere_motor.grounded = false
	_lumi._move(DT)
	_sled.dismount()
	assert_almost_eq(_high(), 0.0, 0.1, "the sled does not hang in the air")
	_run(2.0)
	assert_true(_sled.takes_e(), "and he can get on it where he lands")


func test_getting_off_during_a_boost_leaves_the_sled_on_the_ground() -> void:
	_sled.mount()
	_keys.stick = Vector3.RIGHT
	_keys.boost = true
	_run(3.0)
	_sled.dismount()
	assert_almost_eq(_high(), 0.0, 0.1, "not up on the boost's lift")


func test_over_a_deck_the_sled_is_left_on_the_deck() -> void:
	var deck := StaticBody3D.new()
	deck.collision_layer = PhysLayers.WORLD
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(12, 1.2, 12)
	deck.add_child(cs)
	_world.add_child(deck)
	deck.global_position = Vector3.UP * (R + 0.15)  # its top 0.75 m up, as at Tidewell's bases
	await wait_physics_frames(2)
	_sled.mount()
	_lumi.global_position = Vector3.UP * (R + 5.5)
	_lumi.sphere_motor.grounded = false
	_lumi._move(DT)
	_sled.dismount()
	assert_almost_eq(_high(), 0.75, 0.1, "on the boards, neither in the air nor under them")
