extends GutTest
## [v11jump] Owner, 20 Nov: "Also build in jump mechanic". Lumi's hop on a round planet: along his
## own up anywhere on the globe, a held hop reaches the height in data/patch.json, a tap is a small
## one, a press just before landing and just after gliding off an edge still hops, a junk heap stops him
## on foot and a hop puts him on it (Lucas, 23 Dec), a bale holds him but is no stair over a wall, a leap from a height does not
## clear what a hop from the ground could not, and Space / A are the keys (A shared with "use").

const R: float = 1840.0
## The tests count in 60ths of a second; the game's physics may tick faster (120 Hz).
var SCALE: int = maxi(1, roundi(Engine.physics_ticks_per_second / 60.0))

var _clock := preload("res://tests/support/physics_clock.gd").new()
var lumi: Patch
var inp: FeelProbe.FeelInput
var _up := Vector3.UP


func before_each() -> void:
	# Start between physics batches, before making Lumi or changing the clock.
	await get_tree().process_frame
	_place(Vector3.UP)


## Only the long, fixed-step cases opt in. SCALE keeps its original value.
## The camera and _hop (which measures seconds against engine Hz) run at normal speed.
func after_each() -> void:
	if _clock.running:
		var dt := get_physics_process_delta_time()
		_clock.restore()
		assert_almost_eq(dt, _clock.step_s, 0.0000001, "the physics step did not change")


func _place(up: Vector3) -> void:
	if lumi:
		lumi.free()
	_up = up.normalized()
	var surf := SphereSurface.new(R)
	lumi = Patch.new()
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	lumi.input = inp
	lumi.enable_sphere(surf, null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(_up * R, SphereMath.any_perpendicular(_up))


func _cfg() -> Dictionary:
	return Economy.read_json("res://data/patch.json").get("jump", {})


func _alt() -> float:
	return lumi.sphere.altitude(lumi.global_position)


func _solid(shape: Shape3D, at: Vector3, layer: int = PhysLayers.PROP) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	add_child_autofree(b)
	b.global_position = Vector3(at.x, R + at.y, at.z)
	return b


func _box(size: Vector3, at: Vector3, layer: int = PhysLayers.PROP) -> StaticBody3D:
	var s := BoxShape3D.new()
	s.size = size
	return _solid(s, at, layer)


func _ticks(n: int) -> void:
	for k: int in n * SCALE:
		await get_tree().physics_frame


## Presses the hop for `hold_ticks` physics ticks; returns [peak height, seconds in the air,
## landings, largest sideways drift from the start].
func _hop(hold_ticks: int, max_ticks: int = 120) -> Array:
	var landed: Array = [0]
	var cb := func(_i: float) -> void: landed[0] += 1
	lumi.sphere_motor.landed.connect(cb)
	var a0: float = _alt()
	var p0: Vector3 = lumi.global_position
	inp.jump = true
	inp.jump_hold = hold_ticks > 0
	var peak: float = 0.0
	var air_ticks: int = 0
	var drift: float = 0.0
	for k: int in max_ticks * SCALE:
		await get_tree().physics_frame
		if k + 1 >= hold_ticks * SCALE:
			inp.jump_hold = false
		peak = maxf(peak, _alt() - a0)
		var d: Vector3 = lumi.global_position - p0
		drift = maxf(drift, (d - _up * d.dot(_up)).length())
		if not lumi.sphere_motor.grounded:
			air_ticks += 1
		elif air_ticks > 0:
			break
	lumi.sphere_motor.landed.disconnect(cb)
	return [peak, float(air_ticks) / Engine.physics_ticks_per_second, landed[0], drift]


func test_held_hop_reaches_the_set_height_and_lands_once() -> void:
	await _ticks(20)
	var j: Dictionary = _cfg()
	var r: Array = await _hop(60)
	var h: float = float(j["height_m"])
	assert_almost_eq(float(r[0]), h, 0.08, "a held hop rises %.2f m (rose %.2f)" % [h, float(r[0])])
	assert_almost_eq(float(r[1]), float(j["rise_s"]) + float(j["fall_s"]), 0.08, "in the air %.2f s" % float(r[1]))
	assert_eq(int(r[2]), 1, "lands once")
	await _ticks(20)
	assert_almost_eq(_alt(), 0.0, 0.03, "back on the hover spring")
	assert_true(lumi.sphere_motor.grounded)


func test_tilted_berth_starts_the_first_hop_on_the_deck() -> void:
	_place(Vector3(0.7364, -0.1948, -0.648))
	var pad := Transform3D(SphereGrid.frame(_up) * Basis(Vector3.UP, 0.7), _up * (R + 0.75))
	var deck := _box(Vector3(14, 1.2, 14), Vector3.ZERO, PhysLayers.WORLD)
	deck.global_transform = pad.translated_local(Vector3.DOWN * 0.6)
	await _ticks(2)
	# HubHop re-enables Lumi and gives him the terrain under the step-off point.
	var step := pad * Vector3(4.5, 0, 3)
	lumi.process_mode = Node.PROCESS_MODE_DISABLED
	lumi.process_mode = Node.PROCESS_MODE_INHERIT
	lumi.place_on_sphere(lumi.sphere.project(step), -pad.basis.z)
	assert_lt(lumi.global_position.distance_to(step), 0.003)
	var report := await _hop(60)
	assert_almost_eq(float(report[0]), float(_cfg()["height_m"]), 0.08)
	assert_eq(report[2], 1)
	await _ticks(30)
	assert_lt(lumi.global_position.distance_to(step), 0.03)
	inp.stick = -pad.basis.z
	await _ticks(30)
	assert_gt((lumi.global_position - step).dot(-pad.basis.z), 0.8)


func test_continue_finds_the_deck_built_after_placement() -> void:
	_place(Vector3(-0.6, -0.7, 0.3))
	lumi.set_physics_process(false)
	# An old save can be below the deck. Casting only from ray_top here
	# starts inside the thicker platform and misses its top.
	var pad := Transform3D(SphereGrid.frame(_up), _up * (R + 1.22))
	lumi.place_on_sphere(pad.origin - _up * 0.2, -pad.basis.z)
	var deck := _box(Vector3(14, 1.2, 14), Vector3.ZERO, PhysLayers.WORLD)
	deck.global_transform = pad.translated_local(Vector3.DOWN * 0.6)
	await _ticks(2)
	lumi.set_physics_process(true)
	await _ticks(1)
	assert_lt(lumi.global_position.distance_to(pad.origin), 0.003)
	assert_true(lumi.sphere_motor.grounded)
	# The same contact applies when the hub is ready before restore.
	lumi.place_on_sphere(pad.origin, -pad.basis.z)
	assert_lt(lumi.global_position.distance_to(pad.origin), 0.003)


func test_placement_leaves_clear_ground_roofs_and_obstructions_alone() -> void:
	_box(Vector3(2, 0.1, 2), Vector3(3, 1.45, 0), PhysLayers.WORLD)
	_box(Vector3(2, 0.2, 2), Vector3(6, 4, 0), PhysLayers.WORLD)
	_box(Vector3(2, 0.75, 2), Vector3(9, 0.375, 0), PhysLayers.PROP)
	_box(Vector3(2, 0.75, 2), Vector3(12, 0.375, 0), PhysLayers.WORLD)
	_box(Vector3(2, 0.2, 2), Vector3(12, 1.8, 0), PhysLayers.PROP)
	await _ticks(2)
	for x: int in [0, 3, 6, 9, 12]:
		lumi.place_on_sphere(Vector3(x, R + 0.75, 0), Vector3.FORWARD)
		assert_almost_eq(_alt(), 0.0, 0.002, "terrain at x=%d" % x)


func test_height_is_small_on_purpose() -> void:
	# What he can get onto is about height_m + 0.25 m (his body rides 0.25 m up): bales and kerbs,
	# never a 1 m fence or bin. Raising it needs the world audits rerun (docs/ADJUSTING.md).
	assert_between(float(_cfg()["height_m"]), 0.4, 0.65)


func test_tap_is_a_small_hop() -> void:
	await _ticks(20)
	var tap: Array = await _hop(1)
	await _ticks(20)
	var held: Array = await _hop(60)
	assert_between(float(tap[0]), 0.1, float(held[0]) * 0.6, "tap %.2f m, held %.2f m" % [float(tap[0]), float(held[0])])
	assert_lt(float(tap[1]), float(held[1]) - 0.1, "and it is shorter")


func test_hop_is_along_his_own_up_anywhere() -> void:
	for up: Vector3 in [Vector3.DOWN, Vector3(1, 0, 0), Vector3(-0.4, -0.7, 0.6), Vector3(0.2, 0.3, -0.9)]:
		_place(up)
		await _ticks(20)
		var r: Array = await _hop(60)
		assert_almost_eq(float(r[0]), float(_cfg()["height_m"]), 0.08, "height at up %s" % str(up))
		assert_lt(float(r[3]), 0.02, "no sideways drift at up %s (%.3f m)" % [str(up), float(r[3])])
		assert_eq(int(r[2]), 1, "lands once at up %s" % str(up))
		assert_lt(SphereMath.ortho_error(lumi.global_basis), 1e-4)
		assert_gt(lumi.global_basis.y.dot(_up), 0.9999, "he stays upright")


func test_press_just_before_landing_hops_again() -> void:
	_clock.start(4)
	await _ticks(20)
	inp.jump = true
	inp.jump_hold = true
	var hops: Array = [0]
	lumi.sphere_motor.jumped.connect(func() -> void: hops[0] += 1)
	await _ticks(4)
	assert_eq(hops[0], 1)
	# Wait until he is on the way down and close to the ground, then press (still in the air).
	for k: int in 60 * SCALE:
		await get_tree().physics_frame
		if lumi.sphere_motor.vv < 0.0 and _alt() < 0.25:
			break
	assert_false(lumi.sphere_motor.grounded, "still in the air at the press")
	inp.jump = true
	await _ticks(12)
	assert_eq(hops[0], 2, "the early press hopped on landing")
	# A press at the top of a hop is too early: no second hop from it.
	await _ticks(60)
	hops[0] = 0
	inp.jump = true
	await _ticks(10)
	inp.jump = true
	await _ticks(60)
	assert_eq(hops[0], 1, "a press at the top is forgotten (no double hop, no hop a second later)")


## The yard game Beetle Bop unlocks gliding, on the hop's own button: it must not take the early press.
func test_with_the_glide_a_press_just_before_landing_still_hops_again() -> void:
	var won: Variant = GameState.flags.get("games_won")
	GameState.flags["games_won"] = ["bop"]
	await _ticks(20)
	assert_gt(lumi.sphere_motor.glide_sink, 0.0, "he can glide")
	var air: float = (await _hop(60))[1]
	for before_s: float in [0.12, 0.08, 0.04]:
		await _ticks(30)
		var hops: Array = [0]
		var cb := func() -> void: hops[0] += 1
		lumi.sphere_motor.jumped.connect(cb)
		inp.jump = true
		inp.jump_hold = true
		await _ticks(roundi((air - before_s) * 60.0))
		assert_false(lumi.sphere_motor.grounded, "still in the air at the press")
		inp.jump = true
		await _ticks(12)
		assert_eq(hops[0], 2, "pressed %.2f s before landing: the next hop comes" % before_s)
		inp.jump_hold = false
		await _ticks(40)
		lumi.sphere_motor.jumped.disconnect(cb)
	# At the top the same press is a glide, and the hop is not remembered after it.
	inp.jump = true
	inp.jump_hold = true
	await _ticks(13)
	inp.jump = true
	await _ticks(12)
	assert_true(lumi.sphere_motor.gliding, "a press at the top glides")
	inp.jump_hold = false
	await _ticks(60)
	assert_true(lumi.sphere_motor.grounded)
	if won == null:
		GameState.flags.erase("games_won")
	else:
		GameState.flags["games_won"] = won


func test_coyote_hop_after_gliding_off_an_edge() -> void:
	_clock.start(4)
	# A platform 1.6 m high that ends 1 m ahead of him.
	_box(Vector3(3, 1.6, 4), Vector3(0, 0.8, 1.0))
	lumi.place_on_sphere(Vector3(0, R + 1.6, 0), Vector3(0, 0, -1))
	lumi.global_position = Vector3(0, R + 1.6, 0)
	await _ticks(30)
	assert_almost_eq(_alt(), 1.6, 0.06, "stands on the platform")
	inp.stick = Vector3(0, 0, -1)
	var hops: Array = [0]
	lumi.sphere_motor.jumped.connect(func() -> void: hops[0] += 1)
	for k: int in 120 * SCALE:
		await get_tree().physics_frame
		if not lumi.sphere_motor.grounded:
			break
	assert_false(lumi.sphere_motor.grounded, "glided off the edge")
	await _ticks(3)  # 0.05 s later, inside coyote_s
	inp.jump = true
	inp.jump_hold = true
	await _ticks(3)
	assert_eq(hops[0], 1, "he still hops just after the edge")
	# Much later in the fall: nothing.
	await _ticks(12)
	inp.jump = true
	await _ticks(3)
	assert_eq(hops[0], 1, "no hop in mid fall")
	await _ticks(90)
	assert_true(lumi.sphere_motor.grounded, "and he lands on the ground below")
	assert_almost_eq(_alt(), 0.0, 0.05)


func test_no_hop_while_pressing_a_bale_or_in_a_film() -> void:
	await _ticks(20)
	lumi._cubing = 1.0
	inp.jump = true
	inp.jump_hold = true
	await _ticks(6)
	assert_true(lumi.sphere_motor.grounded, "pressing a bale: no hop")
	lumi._cubing = 0.0
	lumi.cine_hold = true
	inp.jump = true
	await _ticks(6)
	assert_true(lumi.sphere_motor.grounded, "a film is acting with Lumi: no hop")
	lumi.cine_hold = false
	await _ticks(30)
	assert_true(lumi.sphere_motor.grounded, "and the blocked press does not fire afterwards")


func test_hops_onto_a_low_crate() -> void:
	_clock.start(4)
	var h: float = float(_cfg()["height_m"])
	# A crate just under what he can reach (his body rides 0.25 m up), 2 m ahead.
	var top: float = h + 0.1
	_box(Vector3(2.4, top, 2.4), Vector3(0, top * 0.5, -3.0))
	await _ticks(20)
	inp.stick = Vector3(0, 0, -1)
	await _ticks(60)
	assert_almost_eq(_alt(), 0.0, 0.05, "walking does not climb it")
	for k: int in 4:
		inp.jump = true
		inp.jump_hold = true
		await _ticks(40)
		if _alt() > top - 0.1:
			break
	inp.stick = Vector3.ZERO
	await _ticks(30)
	assert_almost_eq(_alt(), top, 0.08, "stands on the %.2f m crate (at %.2f)" % [top, _alt()])
	assert_true(lumi.sphere_motor.grounded)
	assert_lt(lumi.global_position.z, -1.9, "on it, not at its edge")
	# Off the far side: a drop, no harm.
	inp.stick = Vector3(0, 0, -1)
	await _ticks(90)
	inp.stick = Vector3.ZERO
	await _ticks(30)
	assert_almost_eq(_alt(), 0.0, 0.05, "and down the other side")
	assert_true(lumi.sphere_motor.grounded)


func test_cannot_hop_a_fence_or_onto_the_workbench() -> void:
	_clock.start(4)
	# The workbench's top is 0.95 m, a fence 1.8 m: both stay out of reach, however often he hops.
	_box(Vector3(12, 0.95, 0.8), Vector3(0, 0.475, -3.0))
	await _ticks(20)
	inp.stick = Vector3(0, 0, -1)
	var top: float = 0.0
	for k: int in 6:
		await _ticks(25)
		inp.jump = true
		inp.jump_hold = true
		for t: int in 20 * SCALE:
			await get_tree().physics_frame
			top = maxf(top, _alt())
	inp.stick = Vector3.ZERO
	await _ticks(40)
	assert_gt(lumi.global_position.z, -2.2, "still on his side (z %.2f)" % lumi.global_position.z)
	assert_almost_eq(_alt(), 0.0, 0.05)
	assert_lt(top, float(_cfg()["height_m"]) + 0.05, "no boost from clipping its top edge (rose %.2f m)" % top)


func test_a_top_at_090_m_is_out_of_reach() -> void:
	_clock.start(4)
	# Street furniture has tops at 0.85 to 0.90 m. The audit (planet/sites/jump_reach.gd) counts
	# 0.90 m as out of a hop's reach; this holds the motor to that.
	_box(Vector3(6, 0.9, 3), Vector3(0, 0.45, -4.0))
	await _ticks(20)
	var r: Array = await _hop_north(8)
	assert_lt(float(r[0]), 2.2, "he does not get onto it (z -%.2f; its edge is at -2.5)" % float(r[0]))
	assert_almost_eq(_alt(), 0.0, 0.05, "he ends on the ground")


func test_a_thin_090_m_rail_is_not_hopped_over() -> void:
	_clock.start(4)
	# The audit's leaps (planet/sites/jump_reach.gd _leaps) let his underside pass over tops up to
	# the reach of a step up, so a 0.90 m top is out of reach there too. A thin rail of 0.90 m,
	# with no top to stand on: running hops do not carry him over it, with the boost or without.
	_box(Vector3(6, 0.9, 0.3), Vector3(0, 0.45, -3.0))
	await _ticks(20)
	var r: Array = await _hop_north(8)
	assert_gt(float(r[1]), 0.5, "he did hop (%.2f m up)" % float(r[1]))
	assert_lt(float(r[0]), 2.9, "not over the rail (z -%.2f; its near side is at -2.85)" % float(r[0]))
	inp.boost = true
	var rb: Array = await _hop_north(8)
	inp.boost = false
	assert_gt(float(rb[1]), 0.5, "boosted, he did hop (%.2f m up)" % float(rb[1]))
	assert_lt(float(rb[0]), 2.9, "boosted, not over the rail either (z -%.2f)" % float(rb[0]))
	assert_gt(lumi.global_position.z, -2.9, "he ends on his side")


func test_junk_heap_stops_him_on_foot_and_a_hop_puts_him_on_it() -> void:
	_clock.start(4)
	# Lucas, 23 Dec 2026: trash is not walked through; "if you jump on it you can walk on it and
	# stuff and get higher". A low heap (0.5 m at its top) dead ahead: on foot it stops him; a hop
	# sets him on it and he stands there; walking on takes him down its far side to the ground.
	var holder := Node3D.new()
	add_child_autofree(holder)
	holder.global_position = Vector3(0, R, 0)
	var m: StaticBody3D = MoundColliders.make(holder, Vector4(0.0, -4.0, 1.6, 0.5))
	MoundColliders.update(m, Vector3(1.7, 0.5, 1.7), true, 1.0)
	await _ticks(20)
	inp.stick = Vector3(0, 0, -1)
	await _ticks(150)
	var walked: float = Vector2(lumi.global_position.x, lumi.global_position.z + 4.0).length()
	assert_gt(walked, 1.2, "on foot the heap stops him (%.2f m from its middle)" % walked)
	assert_lt(_alt(), 0.12, "and he stays on the ground")
	var nearest: float = 99.0
	var highest: float = 0.0
	for k: int in 6:
		inp.jump = true
		inp.jump_hold = true
		for t: int in 40 * SCALE:
			await get_tree().physics_frame
			var d: float = Vector2(lumi.global_position.x, lumi.global_position.z + 4.0).length()
			if d < nearest:
				nearest = d
			if d < 1.0 and lumi.sphere_motor.grounded:
				highest = maxf(highest, _alt())
	assert_lt(nearest, 0.8, "hopping gets him onto it (nearest %.2f m from its middle)" % nearest)
	assert_gt(highest, 0.2, "and he stands on it, not in it (%.2f m up)" % highest)
	inp.jump = false
	await _ticks(200)
	inp.stick = Vector3.ZERO
	await _ticks(40)
	assert_lt(lumi.global_position.z, -5.5, "he walked on over it")
	assert_almost_eq(_alt(), 0.0, 0.06, "down on the ground behind it")
	assert_true(lumi.sphere_motor.grounded)


func test_he_climbs_a_high_heap_from_a_hop_onto_its_side() -> void:
	_clock.start(4)
	var holder := Node3D.new()
	add_child_autofree(holder)
	holder.global_position = Vector3(0, R, 0)
	# A heap as stacked trash lies: 1.4 m high, its side about 30 degrees, a 0.2 m edge at its foot.
	var m: StaticBody3D = MoundColliders.make(holder, Vector4(0.0, -6.0, 3.0, 1.4))
	var hull := PackedVector3Array([Vector3(0, 1.4, 0)])
	for k: int in 12:
		var side := Vector3(cos(k * TAU / 12.0), 0.0, sin(k * TAU / 12.0))
		hull.append_array([side * 0.6 + Vector3.UP * 1.35, side * 2.6 + Vector3.UP * 0.2, side * 2.6 - Vector3.UP * 0.3])
	MoundColliders.update(m, Vector3(2.6, 1.4, 2.6), true, 1.0, hull)
	await _ticks(20)
	inp.stick = Vector3(0, 0, -1)
	var highest: float = 0.0
	for k: int in 14:
		inp.jump = true
		inp.jump_hold = true
		for t: int in 30 * SCALE:
			await get_tree().physics_frame
			if lumi.sphere_motor.grounded:
				highest = maxf(highest, _alt())
	inp.stick = Vector3.ZERO
	inp.jump = false
	await _ticks(60)
	assert_gt(highest, 1.0, "he got up it (%.2f m of 1.4)" % highest)
	assert_true(lumi.sphere_motor.grounded, "and is not left hanging")


func test_one_hop_takes_him_onto_a_heap_and_over_it() -> void:
	_clock.start(4)
	# From a standstill against its foot, one press: he lands on the edge, not back in front of it,
	# and walks up and over. It took two to four hops, and at a steep edge he never got up.
	var holder := Node3D.new()
	add_child_autofree(holder)
	holder.global_position = Vector3(0, R, 0)
	var m: StaticBody3D = MoundColliders.make(holder, Vector4(0.0, -5.0, 3.0, 1.4))
	var hull := PackedVector3Array([Vector3(0, 1.4, 0)])
	for k: int in 12:
		var side := Vector3(cos(k * TAU / 12.0), 0.0, sin(k * TAU / 12.0))
		hull.append_array([side * 0.7 + Vector3.UP * 1.35, side * 2.2 + Vector3.UP * 0.5, side * 2.2 - Vector3.UP * 0.3])
	MoundColliders.update(m, Vector3(2.2, 1.4, 2.2), true, 1.0, hull)
	await _ticks(20)
	inp.stick = Vector3(0, 0, -1)
	await _ticks(150)
	assert_lt(_alt(), 0.12, "on foot he stays on the ground")
	assert_gt(lumi.global_position.z, -2.9, "in front of it")
	inp.jump = true
	inp.jump_hold = true
	await _ticks(20)
	inp.jump = false
	var highest: float = 0.0
	for t: int in 240 * SCALE:
		await get_tree().physics_frame
		highest = maxf(highest, _alt())
		if lumi.global_position.z < -8.0:
			break
	assert_gt(highest, 1.0, "he walks up it (%.2f m of 1.4)" % highest)
	assert_lt(lumi.global_position.z, -7.9, "and down behind it, all from one hop")


func test_lands_on_a_bale_and_stays_put() -> void:
	_clock.start(4)
	# A bale (CUBE layer: the ground ray does not see it) under his landing: he rests on it, with
	# one landing, not a fall every few frames.
	var s := BoxShape3D.new()
	s.size = Vector3(0.6, 0.6, 0.6)
	_solid(s, Vector3(0, 0.3, -1.6), PhysLayers.CUBE)
	await _ticks(20)
	inp.stick = Vector3(0, 0, -1)
	await _ticks(5)
	var landed: Array = [0]
	lumi.sphere_motor.landed.connect(func(_i: float) -> void: landed[0] += 1)
	inp.jump = true
	inp.jump_hold = true
	await _ticks(16)
	inp.stick = Vector3.ZERO
	await _ticks(80)
	if _alt() > 0.2:  # he came down on it
		assert_almost_eq(_alt(), 0.6 - 0.25, 0.08, "resting on the bale's top")
		assert_eq(landed[0], 1, "one landing")
		var a: float = _alt()
		await _ticks(40)
		assert_almost_eq(_alt(), a, 0.01, "no bobbing on it")
		# Walking off it sets him down on the ground.
		inp.stick = Vector3(0, 0, -1)
		await _ticks(60)
		inp.stick = Vector3.ZERO
		await _ticks(30)
	assert_almost_eq(_alt(), 0.0, 0.05, "on the ground at the end")
	assert_true(lumi.sphere_motor.grounded)


func test_space_and_a_are_the_hop_and_rebindable() -> void:
	assert_true(InputMap.has_action("jump"))
	var k: InputEventKey = Settings.binding("jump", false) as InputEventKey
	assert_eq(k.physical_keycode, KEY_SPACE)
	var b: InputEventJoypadButton = Settings.binding("jump", true) as InputEventJoypadButton
	assert_eq(b.button_index, JOY_BUTTON_A)
	var names: Array = Settings.REBINDABLE.map(func(e: Array) -> String: return e[0])
	assert_true(names.has("jump"), "in the Controls list")
	assert_eq(Settings.conflicts(), {}, "A for use and hop is meant (no conflict shown)")
	var sp := InputEventKey.new()
	sp.physical_keycode = KEY_SPACE
	assert_false(InputMap.action_has_event("scoop", sp), "Space no longer scoops")
	assert_eq(Settings.find_conflict("drop", b), "interact", "a third action on A is still a conflict")


func test_use_wins_the_shared_button() -> void:
	await _ticks(20)
	lumi.prompt = "pick_up"
	assert_true(lumi.has_use_target(), "the station takes A before pressing it")
	inp.interact = true
	assert_true(lumi._use_takes_press(), "something to use: the press is 'use'")
	lumi.prompt = ""
	assert_false(lumi.has_use_target(), "A can hop on open ground")
	inp.interact = true
	assert_false(lumi._use_takes_press(), "nothing to use: the press is the hop")
	# A bale in reach is picked up by E / A (Patch._handle_interact) even on a frame before the
	# prompt shows it: that press is 'use' too, never a hop.
	var b := JunkCube.new()
	b.freeze = true
	add_child_autofree(b)
	b.global_position = lumi.global_position + lumi.forward() * 0.8
	await _ticks(2)
	assert_eq(lumi.nearest_loose_cube(), b, "the test bale is in reach")
	lumi.prompt = ""
	assert_true(lumi.has_use_target(), "a loose bale takes A before the prompt")
	inp.interact = true
	assert_true(lumi._use_takes_press(), "a bale in reach, no prompt yet: the press is 'use'")


func test_camera_leaves_out_most_of_a_hop() -> void:
	var cam := SphereCam.new()
	cam.surface = lumi.sphere
	cam.target = lumi
	cam.input_enabled = false
	add_child_autofree(cam)
	await _ticks(10)
	cam.reset_frame(Vector3(0, 0, -1))
	await _ticks(40)
	var c0: float = cam.camera.global_position.y
	var a0: float = _alt()
	inp.jump = true
	inp.jump_hold = true
	var peak: float = 0.0
	var cam_move: float = 0.0
	for k: int in 70 * SCALE:
		await get_tree().physics_frame
		await get_tree().process_frame
		peak = maxf(peak, _alt() - a0)
		cam_move = maxf(cam_move, absf(cam.camera.global_position.y - c0))
	assert_gt(peak, 0.5, "he hopped")
	assert_lt(cam_move, peak * 0.3, "the camera moved %.2f m for a %.2f m hop" % [cam_move, peak])
	# Three hops in a row: still calm.
	cam_move = 0.0
	for h: int in 3:
		inp.jump = true
		for k: int in 40 * SCALE:
			await get_tree().physics_frame
			await get_tree().process_frame
			cam_move = maxf(cam_move, absf(cam.camera.global_position.y - c0))
	assert_lt(cam_move, peak * 0.3, "hopping again and again: %.2f m" % cam_move)


func test_puff_and_dust_rise_along_the_local_up() -> void:
	# Bursts used the world's Y: sideways or into the ground away from the start.
	var was: float = JunkCube.planet_radius
	JunkCube.planet_radius = R
	for up: Vector3 in [Vector3.DOWN, Vector3(1, 0, 0), Vector3(-0.4, -0.7, 0.6).normalized(), Vector3.UP]:
		for kind: String in ["puff", "dust"]:
			var i0: int = Vfx._pool_idx[kind]
			Vfx.burst(kind, up * R, Color.WHITE, 1.0)
			var p: CPUParticles3D = (Vfx._pools[kind] as Array)[i0]
			assert_gt(p.global_basis.y.dot(up), 0.999, "%s points up at %s" % [kind, str(up)])
			assert_gt(p.gravity.normalized().dot(up), 0.999, "%s drifts up there too" % kind)
	JunkCube.planet_radius = was


func _bale(at: Vector3, size: float = 0.6) -> StaticBody3D:
	var s := BoxShape3D.new()
	s.size = Vector3(size, size, size)
	return _solid(s, at + Vector3(0, size * 0.5, 0), PhysLayers.CUBE)


## Walks north and hops `n` times; returns the furthest north he got (m) and his greatest height.
func _hop_north(n: int) -> Array:
	inp.stick = Vector3(0, 0, -1)
	var far: float = 0.0
	var top: float = 0.0
	for k: int in n:
		await _ticks(14)
		inp.jump = true
		inp.jump_hold = true
		for t: int in 26 * SCALE:
			await get_tree().physics_frame
			far = maxf(far, -lumi.global_position.z)
			top = maxf(top, _alt())
	inp.stick = Vector3.ZERO
	await _ticks(40)
	return [far, top]


func test_a_bale_is_no_stair_over_a_wall() -> void:
	_clock.start(4)
	# A wall 1.0 m high (a hop from the ground reaches 0.85 m) with two bales before it. Hopping
	# from a bale his body is above the wall's top, and still he does not cross.
	_box(Vector3(12, 1.0, 0.3), Vector3(0, 0.5, -3.0))
	_bale(Vector3(0, 0, -2.5))
	_bale(Vector3(0, 0, -1.85))
	await _ticks(20)
	var r: Array = await _hop_north(10)
	assert_gt(float(r[1]), 0.8, "he did get up on the bales (%.2f m up)" % float(r[1]))
	assert_lt(float(r[0]), 2.9, "but not over the wall (z -%.2f)" % float(r[0]))
	assert_gt(lumi.global_position.z, -2.9, "he ends on his side")


func test_hop_from_a_bale_like_from_the_ground() -> void:
	_clock.start(4)
	_bale(Vector3(0, 0, -1.6))
	await _ticks(20)
	# Up onto it (a running hop; again from further back if he misses).
	for attempt: int in 4:
		inp.stick = Vector3(0, 0, -1)
		await _ticks(5)
		inp.jump = true
		inp.jump_hold = true
		await _ticks(14 + attempt * 2)
		inp.stick = Vector3.ZERO
		await _ticks(60)
		if lumi.sphere_motor.altitude > 0.2 and lumi.sphere_motor.grounded:
			break
		lumi.place_on_sphere(Vector3(0, R, 0.1 * attempt), Vector3(0, 0, -1))
		await _ticks(20)
	assert_gt(lumi.sphere_motor.altitude, 0.2, "he is on the bale")
	var a0: float = _alt()
	var hops: Array = [0]
	lumi.sphere_motor.jumped.connect(func() -> void: hops[0] += 1)
	inp.jump = true
	inp.jump_hold = true
	var top: float = 0.0
	for k: int in 50 * SCALE:
		await get_tree().physics_frame
		top = maxf(top, _alt() - a0)
	assert_eq(hops[0], 1, "he hops from a bale")
	assert_almost_eq(top, float(_cfg()["height_m"]), 0.1, "as high as from the ground (%.2f m above the bale)" % top)
	await _ticks(40)
	assert_true(lumi.sphere_motor.grounded)


func test_a_leap_from_a_height_does_not_clear_a_wall() -> void:
	_clock.start(4)
	# He stands on a 1.6 m platform; 1.5 m past its edge runs a 1.2 m wall. Leaping off he is far
	# above the wall's top, and still comes down on the platform's side of it.
	_box(Vector3(3, 1.6, 4), Vector3(0, 0.8, 1.0))  # the platform ends at z = -1
	_box(Vector3(12, 1.2, 0.3), Vector3(0, 0.6, -2.65))  # the wall's near face at z = -2.5
	lumi.place_on_sphere(Vector3(0, R + 1.6, 0), Vector3(0, 0, -1))
	lumi.global_position = Vector3(0, R + 1.6, 1.5)
	await _ticks(30)
	assert_almost_eq(_alt(), 1.6, 0.06, "stands on the platform")
	inp.stick = Vector3(0, 0, -1)
	inp.boost = true
	await _ticks(36)
	inp.jump = true
	inp.jump_hold = true
	var north: float = 0.0
	for k: int in 120 * SCALE:
		await get_tree().physics_frame
		north = maxf(north, -lumi.global_position.z)
	inp.stick = Vector3.ZERO
	inp.boost = false
	await _ticks(40)
	assert_gt(north, 1.2, "he left the platform (z -%.2f)" % north)
	assert_lt(north, 2.1, "and did not pass the wall (z -%.2f; its near face is at -2.5)" % north)
	assert_almost_eq(_alt(), 0.0, 0.06, "down on the ground between them")
	assert_true(lumi.sphere_motor.grounded)


func test_walk_stall_probes_only_after_sustained_stationary_input() -> void:
	var here := Vector3.UP * R
	assert_false(lumi._stall_due(10.0, false, here), "standing idle")
	assert_false(lumi._stall_due(5.0, true, here))
	assert_false(lumi._stall_due(0.1, false, here), "release resets the wait")
	assert_false(lumi._stall_due(5.0, true, here))
	var beyond := here + Vector3.RIGHT
	assert_false(lumi._stall_due(1.0, true, beyond), "walking resets the wait")
	assert_true(lumi._stall_due(5.0, true, beyond + Vector3.RIGHT * 0.02), "a tiny collision jitter is not travel")
	assert_false(lumi._stall_due(0.1, true, beyond), "no flood check on every tick")


## A nook the quick look calls shut and his body fits out of is no reason to lift him, however long he
## leans on its wall; only after three such waits on one spot is it (he does not find the gap).
class NookLumi extends Patch:
	var fits_out := true
	var lifts := 0
	func _is_shut(close: bool = false) -> bool:
		return not (close and fits_out)
	func _rescue(_wedged: bool = false) -> void:
		lifts += 1


class FieldWorld extends Node3D:
	var field: SphereField
	var orbit: Object


func test_the_lift_waits_where_his_body_fits_out() -> void:
	var grid := SphereGrid.for_hex_size(5, 40.0)
	var w := FieldWorld.new()
	w.field = SphereField.new(grid, SphereTerrain.new(grid, 4471), SphereCells.new(grid.cell_count()), 4471)
	add_child_autofree(w)
	for fits: bool in [true, false]:
		var nook := NookLumi.new()
		nook.fits_out = fits
		nook.input = FeelProbe.FeelInput.new()
		nook.enable_sphere(lumi.sphere, null)
		add_child(nook)
		nook.set_physics_process(false)
		nook.world = w
		for k: int in 7:
			nook._pocket_watch(1.0, true, Vector3.FORWARD)
		assert_eq(nook.lifts, 0 if fits else 1, "after 7 s, fits out %s" % fits)
		for k: int in 12:
			nook._pocket_watch(1.0, true, Vector3.FORWARD)
		assert_gt(nook.lifts, 0, "after 19 s on one spot he is lifted all the same")
		nook.free()


## Off the ground in a notch he is neither walking nor shut in, and hung there for good (a wrecked
## outpost, 23 Dec 2026). Tried one way and then the other for a while, and he is lifted out.
func test_hung_up_off_the_ground_he_is_freed_after_trying_both_ways() -> void:
	var high: Vector3 = Vector3.UP * (R + lumi.sphere_motor.ride_height + 1.6)
	var ground: Vector3 = Vector3.UP * (R + lumi.sphere_motor.ride_height)
	assert_false(lumi._hang_due(10.0, Vector3.FORWARD, high), "pushing at one wall from a crate is no notch")
	assert_false(lumi._hang_due(3.0, Vector3.ZERO, high), "standing there is fine")
	assert_true(lumi._hang_due(0.1, Vector3.BACK, high), "both ways, and still there")
	assert_false(lumi._hang_due(3.0, Vector3.FORWARD, high + Vector3.RIGHT), "he got away: from the start")
	assert_false(lumi._hang_due(2.0, Vector3.BACK, high + Vector3.RIGHT))
	assert_false(lumi._hang_due(10.0, Vector3.FORWARD, ground), "on the ground the other look has him")
	assert_false(lumi._hang_due(10.0, Vector3.BACK, ground))


## Lumi on the very edge of a hut's roof (Gantry Works' third outpost, 23 Dec 2026): his middle is right
## over the hut's side, and every way was shut, also the one off the roof. He walks off, on foot.
func test_he_walks_off_the_edge_of_a_roof_higher_than_a_hop() -> void:
	_clock.start(4)
	_box(Vector3(4.0, 1.9, 4.0), Vector3(0, 0.95, 0))
	for k: int in 9:
		var side: float = 2.0 + (k - 4) * 0.05
		_place(Vector3.UP)
		lumi.global_position = Vector3(0, R + lumi.sphere_motor.ride_height + 3.0, side)
		lumi.sphere_motor.grounded = false
		await _ticks(90)
		inp.stick = Vector3(0, 0, 1)
		await _ticks(75)
		inp.stick = Vector3.ZERO
		assert_gt(lumi.global_position.z, 3.5, "off the roof from %.2f m" % side)
		assert_lt(_alt() - lumi.sphere_motor.ride_height, 0.5, "and down from %.2f m" % side)


## A test player goes at a heap as a person does: it hops on and over. On foot it stayed there, and
## pace runs came out far too slow (the Ochre thread, 23 Dec 2026).
func test_a_test_player_hops_over_a_heap_in_its_way() -> void:
	_clock.start(4)
	for hops: bool in [false, true]:
		_place(Vector3.UP)
		var way: Vector3 = lumi.forward()
		var start: Vector3 = lumi.global_position
		var holder := Node3D.new()
		add_child_autofree(holder)
		holder.global_position = Vector3(0, R, 0) + way * 4.0
		var m: StaticBody3D = MoundColliders.make(holder, Vector4(0.0, 0.0, 2.6, 1.0))
		var hull := PackedVector3Array([Vector3(0, 1.0, 0)])
		for k: int in 12:
			var side := Vector3(cos(k * TAU / 12.0), 0.0, sin(k * TAU / 12.0))
			hull.append_array([side * 0.6 + Vector3.UP * 0.95, side * 2.4 + Vector3.UP * 0.35, side * 2.4 - Vector3.UP * 0.3])
		MoundColliders.update(m, Vector3(2.4, 1.0, 2.4), true, 1.0, hull)
		await _ticks(20)
		var auto := SphereAutoInput.new(Vector3(0, 0, -1), false)
		auto.body = lumi if hops else null
		lumi.input = auto
		var highest: float = 0.0
		for k: int in 330:
			await _ticks(1)
			highest = maxf(highest, _alt())
		var gone: Vector3 = lumi.global_position - start
		if hops:
			assert_gt(gone.dot(way), 8.0, "past the heap")
			assert_gt(highest, 0.8, "over it, not round it")
		else:
			assert_lt(gone.dot(way), 4.0, "on foot the heap stops him")
		lumi.input = inp
		holder.free()


## 1.2 m between two bollards by Gantry Works' yard was his own width: he stuck there (23 Dec 2026).
func test_he_walks_between_a_streets_bollards() -> void:
	_clock.start(4)
	assert_gt(StreetFurniture.BOLLARD_STEP - 0.2, Patch.BODY_R * 2.0 + 0.25)
	for x: float in [-0.5, 0.5]:
		_box(Vector3(0.2, 0.85, 0.2), Vector3(x * StreetFurniture.BOLLARD_STEP, 0.42, -1.5))
	await _ticks(20)
	inp.stick = Vector3(0, 0, -1)
	await _ticks(60)
	assert_lt(lumi.global_position.z, -2.5, "straight through")
