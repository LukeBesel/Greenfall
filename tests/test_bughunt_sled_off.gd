extends GutTest
## Bug hunt, 23 Dec: getting off the hover-sled (player/vehicle.gd).
## - At speed he kept the sled's speed: 20 m and more past the sled, over 50 m from level 3.
## - In the air (over a crest, off a ledge, on the boost's lift) the sled stayed parked up there.
## - Beside a bale, or with one in his hands, the screen said "pick up" while E rode the sled, and at
##   the workbench every E after the ride put him back on the sled: the bench never opened.

const R: float = 1840.0
const DT: float = 1.0 / 60.0


class Screen:
	extends Node
	var is_open: bool = false


class Yard:
	extends Node3D
	var field: HexField = null
	var sky_director: Node = null
	var orbit: SliceOrbit
	var bench: Vector3 = Vector3.INF
	var upgrades := Screen.new()
	var radio := Screen.new()
	var depot: Depot = null
	var interactables: Interactables = null

	func _ready() -> void:
		add_child(upgrades)
		add_child(radio)

	func any_screen_open() -> bool:
		var bar := MouseBar.of(self)
		return upgrades.is_open or radio.is_open or (bar != null and bar.is_open)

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


func test_getting_off_at_speed_in_the_air_he_lands_by_the_sled() -> void:
	_sled.mount()
	_keys.stick = Vector3.RIGHT
	_keys.boost = true
	_run(5.0)
	_lumi.global_position += _lumi.up() * 4.0  # over a crest
	_lumi.sphere_motor.grounded = false
	_keys.stick = Vector3.ZERO
	_keys.boost = false
	_sled.dismount()
	_run(3.0)
	assert_lt(_lumi.global_position.distance_to(_sled.global_position), HoverSled.REACH, "E still reaches the sled")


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


func test_at_the_workbench_e_opens_it_after_the_ride_and_then_rides_on() -> void:
	_world.bench = _lumi.global_position + Vector3(0, 0, -2)
	_sled.mount()
	_run(0.5)
	assert_eq(_world.interact_prompt(_lumi), "E   Open the workbench", "(set-up) on offer while he rides")
	_sled.dismount()
	assert_true(_world.near_bench())
	assert_false(_sled.takes_e(), "he rode up to the workbench: it has E")
	assert_eq(_world.interact_prompt(_lumi), "E   Open the workbench", "and the screen still offers it")
	_world.upgrades.is_open = true
	_sled._process(0.1)
	_world.upgrades.is_open = false
	assert_true(_sled.takes_e(), "it has been open: E rides on")
	_sled.mount()
	_sled.dismount()
	assert_false(_sled.takes_e())
	_lumi.global_position = _world.bench + Vector3(0, 0, -30)
	_sled._process(0.1)
	_lumi.global_position = _sled.global_position + Vector3(1, 0, 0)
	assert_true(_sled.takes_e(), "walked off and back to the sled: he rides again")


func test_the_screen_says_ride_when_e_rides_beside_a_bale() -> void:
	var bale := JunkCube.create(BigNum.from_float(1.0), {})
	_world.add_child(bale)
	bale.freeze = true
	bale.global_position = _lumi.global_position + Vector3(0, 0.45, -0.9)
	_sled.global_position = _lumi.global_position + Vector3(20, 0, 0)
	_lumi._update_hints(DT)
	assert_eq(_lumi.prompt, "pick_up", "away from the sled the bale has E")
	_sled.global_position = _lumi.global_position + Vector3(2, 0, 0)
	_lumi._update_hints(DT)
	assert_true(_sled.takes_e(), "(set-up) E rides the sled")
	assert_eq(_lumi.prompt, "E   " + tr("Ride the hover-sled"), "a bale at his feet: the screen says what E does")
	_world.depot = Depot.new()
	_world.depot.bare = true
	_world.add_child(_world.depot)
	_world.depot.global_position = _lumi.global_position + Vector3(0, 0, 60)
	_lumi.pick_up(bale)
	_lumi._update_hints(DT)
	assert_true(_sled.takes_e(), "(set-up) E rides the sled, bales and all")
	assert_eq(_lumi.prompt, "E   " + tr("Ride the hover-sled"), "and with a bale in his hands")


## A step to the right, as everywhere else, took him out of the bench's reach from most places round it.
func test_he_steps_off_within_reach_of_the_workbench() -> void:
	for at: Vector3 in [Vector3(0, 0, -3.0), Vector3(-2.5, 0, 0), Vector3(0, 0, 2.8), Vector3(1.5, 0, 0)]:
		_lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)
		_world.bench = Vector3.UP * R + at
		_sled.mount()
		_run(0.5)
		_sled.dismount()
		_run(1.0)
		assert_true(_world.near_bench(), "the bench at %s: still in reach (%.1f m)" % [at, _lumi.global_position.distance_to(_world.bench)])
		assert_false(_sled.takes_e(), "and it has E")


func _rocket() -> Node3D:
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	var rocket := Node3D.new()
	_world.add_child(rocket)
	rocket.global_position = Vector3.UP * R + Vector3(-5.8, 0, 0)
	_world.interactables.register(rocket, 6.5, "E   Rocket", func() -> void: pass)["over_sled"] = true
	return rocket


func test_he_steps_off_within_reach_of_the_rocket() -> void:
	var rocket: Node3D = _rocket()
	_sled.mount()
	_run(0.5)
	_sled.dismount()
	_run(1.0)
	assert_false(_sled.takes_e(), "he rode up to the rocket: it has E")
	assert_eq(_world.interactables.nearest(_lumi.global_position).get("node"), rocket)


func test_on_trash_the_sled_is_left_on_the_ground_under_it() -> void:
	await _off_on_a_piece(_world, PhysLayers.MOUND | PhysLayers.PROP)


func test_on_a_junk_wreck_the_sled_is_left_on_the_ground_under_it() -> void:
	var view := SphereJunkView.new()
	_world.add_child(view)
	view.set_process(false)
	_world.orbit.globe = autofree(OrbitPlanet.new())
	_world.orbit.globe.junk_view = view
	await _off_on_a_piece(view, PhysLayers.PROP)


func _off_on_a_piece(parent: Node, layer: int) -> void:
	var piece := StaticBody3D.new()
	piece.collision_layer = layer
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(1.5, 0.8, 1.5)
	piece.add_child(cs)
	parent.add_child(piece)
	piece.global_position = Vector3.UP * (R + 0.4)
	await wait_physics_frames(2)
	_sled.mount()
	_lumi.global_position = Vector3.UP * (R + 0.8 + HoverSled.RIDE_LIFT)
	_sled.dismount()
	assert_almost_eq(_high(), 0.0, 0.1, "trash is scooped away: the sled would hang where it lay")


func test_off_in_the_air_he_comes_down_beside_the_sled_and_the_bench_keeps_e() -> void:
	_world.bench = _lumi.global_position + Vector3(0, 0, -2)
	_sled.mount()
	_run(0.5)
	_lumi.global_position += _lumi.up() * 4.0
	_lumi.sphere_motor.grounded = false
	_lumi._move(DT)
	_sled.dismount()
	for i: int in 120:
		_lumi._move(DT)
		_sled._process(DT)
	assert_true(_lumi.sphere_motor.grounded, "(set-up) he is down")
	assert_between(_lumi.global_position.distance_to(_sled.global_position), 1.0, HoverSled.REACH, "beside the sled, not on top of it")
	assert_true(_world.near_bench())
	assert_false(_sled.takes_e(), "the way down is no walk away: the workbench still has E")


func test_beside_the_radio_e_is_the_sleds_again_once_that_has_been_open() -> void:
	_world.bench = _lumi.global_position + Vector3(0, 0, -2)
	_sled.mount()
	_run(0.5)
	_sled.dismount()
	assert_false(_sled.takes_e(), "(set-up) the workbench has E")
	_world.radio.is_open = true
	_sled._process(0.1)
	_world.radio.is_open = false
	assert_true(_sled.takes_e(), "a screen has been open: he can ride on")


func test_after_a_look_at_the_rockets_list_e_is_still_the_rockets() -> void:
	_rocket()
	_sled.mount()
	_run(0.5)
	_sled.dismount()
	_run(1.0)
	assert_false(_sled.takes_e(), "(set-up) he rode up to the rocket: it has E")
	_world.radio.is_open = true  # its list: a screen that does not pause the game
	_sled._process(0.1)
	_world.radio.is_open = false
	_sled._process(0.1)
	assert_false(_sled.takes_e(), "closed again: E opens the list, not the sled")
	_lumi.global_position = _sled.global_position + Vector3(0, 0, 30)
	_sled._process(0.1)
	_lumi.global_position = _sled.global_position + Vector3(1, 0, 0)
	assert_true(_sled.takes_e(), "walked off and back to the sled: he rides")


## Whoever plays with the mouse alone presses Use on a bar, and the bar counts as a screen: opened again
## for the workbench, it gave E back to the sled, and Use rode the sled every time.
func test_the_mouse_bar_is_no_screen_he_has_looked_at() -> void:
	var bar := MouseBar.new()
	_world.add_child(bar)
	bar.set_process(false)
	_world.bench = _lumi.global_position + Vector3(0, 0, -2)
	_sled.mount()
	_run(0.5)
	assert_true(_sled.use(), "the bar's Use gets him off")
	bar.is_open = true
	assert_true(_world.any_screen_open(), "(set-up) the bar counts as a screen")
	_sled._process(0.1)
	bar.is_open = false
	assert_false(_sled.use(), "the next Use is the workbench's")
	assert_false(_sled.mounted)
	bar.is_open = true
	_world.upgrades.is_open = true
	_sled._process(0.1)
	assert_false(_sled.takes_e(), "(set-up) the bar is still up")
	bar.is_open = false
	_sled._process(0.1)
	_world.upgrades.is_open = false
	assert_true(_sled.use(), "the workbench has been open: Use rides on")
	assert_true(_sled.mounted)
