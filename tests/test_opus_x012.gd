extends GutTest
## X012: O081 part a (E picks up a bale before it rides the parked sled) broke walk_input's
## "E by the sled: Lumi gets on". The fixed diff (tools/opus/x012/O081a_fixed.diff) keeps E for
## bales Lumi pressed on the ride he just got off, and leaves E to the sled for any other bale.
## Needs the diff applied: without it the ride-bale tests fail (see docs/opus/X012.md).

const R := 1840.0

var _had_sled: Variant


func before_each() -> void:
	_had_sled = GameState.upgrades.get(HoverSled.UPGRADE_ID)


func after_each() -> void:
	if _had_sled == null:
		GameState.upgrades.erase(HoverSled.UPGRADE_ID)
	else:
		GameState.upgrades[HoverSled.UPGRADE_ID] = _had_sled
	_key(KEY_E, false)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _press_e() -> void:
	_key(KEY_E, true)
	await wait_physics_frames(2)
	_key(KEY_E, false)
	await wait_physics_frames(3)


## As test_opus_081: a real Patch with the real input source and the real HoverSled beside him.
func _lumi_and_sled() -> Array:
	HoverSled.register_upgrade()
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	var lumi := Patch.new()
	lumi.input = SphereInput.new()
	lumi.enable_sphere(SphereSurface.new(R), null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3(0, R, 0), Vector3(0, 0, -1))
	var sled := HoverSled.new()
	sled.name = "HoverSled"
	sled.lumi = lumi
	add_child_autofree(sled)
	sled.global_position = lumi.global_position
	await wait_physics_frames(4)
	return [lumi, sled]


func _bale_at(p: Vector3) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0})
	add_child_autofree(c)
	c.freeze = true
	c.global_position = p
	return c


## What Patch._spawn_cube does for a bale pressed while riding: _ejected_bale is set, then
## EventBus.cube_made. The sled's handler is called directly (the other cube_made listeners would
## count a fake bale in GameState).
func _pressed_on_ride(lumi: Patch, sled: HoverSled, bale: JunkCube) -> void:
	lumi.set("_ejected_bale", bale)
	sled.call("_on_cube_made", {})
	lumi.set("_ejected_bale", null)


## O081's repro: the bale he pressed on the ride, E after getting off picks it up (it rode again).
func test_bale_pressed_on_the_ride_is_picked_up_after_getting_off() -> void:
	var pair: Array = await _lumi_and_sled()
	var lumi: Patch = pair[0]
	var sled: HoverSled = pair[1]
	sled.mount()
	await wait_physics_frames(10)
	var bale := _bale_at(lumi.global_position - lumi.global_basis.z * 0.9)
	_pressed_on_ride(lumi, sled, bale)
	await _press_e()
	assert_false(sled.mounted, "E while riding gets him off")
	assert_false(bale.carried, "and only that")
	bale.global_position = lumi.global_position - lumi.global_basis.z * 0.8
	await wait_physics_frames(2)
	assert_eq(lumi.pickup_target(), bale, "the ride's bale is in pickup range")
	assert_lt(sled.global_position.distance_to(lumi.global_position), HoverSled.REACH, "inside the sled's reach")
	assert_eq(sled.prompt(), "", "the sled's prompt gives way to the pickup")
	await _press_e()
	assert_true(bale.carried, "E picked up the bale he pressed on the ride (O081 a)")
	assert_false(sled.mounted, "and did not ride the sled again")
	assert_ne(sled.prompt(), "", "carried, the sled's prompt is back")
	await _press_e()
	assert_true(sled.mounted, "the next E rides as before")


## walk_input's case: any other bale by the parked sled; E rides and leaves the bale.
func test_other_bale_by_the_parked_sled_e_rides() -> void:
	var pair: Array = await _lumi_and_sled()
	var lumi: Patch = pair[0]
	var sled: HoverSled = pair[1]
	sled.global_position = lumi.global_position + lumi.forward() * 1.6
	var bale := _bale_at(lumi.global_position - lumi.forward() * 0.9)
	await wait_physics_frames(4)
	assert_eq(lumi.pickup_target(), bale, "Patch would pick it up")
	assert_ne(sled.prompt(), "", "the sled shows its prompt")
	await _press_e()
	assert_true(sled.mounted, "E by the sled: Lumi gets on (walk_input)")
	assert_false(bale.carried, "the same E did not also pick up the bale")


## O081's original repro shape, a bale lying there after a ride, but not pressed on it: E rides.
func test_after_a_ride_a_bale_not_pressed_on_it_leaves_e_to_the_sled() -> void:
	var pair: Array = await _lumi_and_sled()
	var lumi: Patch = pair[0]
	var sled: HoverSled = pair[1]
	sled.mount()
	await wait_physics_frames(10)
	sled.dismount()
	await wait_physics_frames(10)
	var bale := _bale_at(lumi.global_position - lumi.global_basis.z * 0.8)
	assert_eq(lumi.pickup_target(), bale)
	await _press_e()
	assert_true(sled.mounted, "E rode the sled")
	assert_false(bale.carried, "and left the bale")


## A ride's bale left on the ground is a plain bale after the next mount.
func test_ride_bale_left_behind_is_plain_after_the_next_ride() -> void:
	var pair: Array = await _lumi_and_sled()
	var lumi: Patch = pair[0]
	var sled: HoverSled = pair[1]
	sled.mount()
	await wait_physics_frames(6)
	var bale := _bale_at(lumi.global_position - lumi.global_basis.z * 0.9)
	_pressed_on_ride(lumi, sled, bale)
	sled.dismount()
	await wait_physics_frames(4)
	sled.mount()  # he rode off without it
	await wait_physics_frames(6)
	sled.dismount()
	await wait_physics_frames(4)
	bale.global_position = lumi.global_position - lumi.global_basis.z * 0.8
	await wait_physics_frames(2)
	assert_eq(lumi.pickup_target(), bale)
	await _press_e()
	assert_true(sled.mounted, "E rides: the bale is from an earlier ride")
	assert_false(bale.carried)


## A ride's bale that was sold or freed does not hold E.
func test_freed_ride_bale_does_not_hold_e() -> void:
	var pair: Array = await _lumi_and_sled()
	var lumi: Patch = pair[0]
	var sled: HoverSled = pair[1]
	sled.mount()
	await wait_physics_frames(6)
	var gone := _bale_at(lumi.global_position - lumi.global_basis.z * 0.9)
	_pressed_on_ride(lumi, sled, gone)
	sled.dismount()
	gone.free()
	await wait_physics_frames(4)
	assert_ne(sled.prompt(), "", "nothing in reach: the sled's prompt")
	await _press_e()
	assert_true(sled.mounted, "E rides")


## The bale pressed on the ride is on Patch: the hook reads _ejected_bale (Patch._spawn_cube sets it
## before it emits cube_made). Guard the name.
func test_patch_still_names_the_ejected_bale() -> void:
	var src: String = (load("res://player/patch.gd") as GDScript).source_code
	var spawn: int = src.find("func _spawn_cube")
	assert_gt(spawn, 0)
	var body: String = src.substr(spawn, src.find("\nfunc ", spawn + 10) - spawn)
	var at_set: int = body.find("_ejected_bale = cube")
	var at_emit: int = body.find("EventBus.cube_made.emit")
	assert_gt(at_set, 0, "_spawn_cube sets _ejected_bale")
	assert_gt(at_emit, at_set, "before cube_made")
