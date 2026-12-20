extends GutTest
## [O230] A saved spot on a raised deck (the repaired Wend Bridge stands up to ~3 m over the river
## bed). Continue puts Lumi back with Patch.place_on_sphere (SliceOrbit.restore_world), which drops
## him to the analytic ground and only looks SiteReach.FLOOR_UP_M (1.6 m) up for a floor. Real Patch
## and SphereMotor (flat_slide, the game's tuning) on a bare SphereSurface with fixture slabs, as
## tests/test_jump.gd builds Lumi. defect_ tests pin 6762a034 (flip them when diff 1 lands); fix_
## tests run the prototype systems/opus/o230/keep_height_place.gd (diff 1's rule).
## The real-map reboot run is tools/opus/o230/run.sh (docs/opus/O230.md).

const Keep := preload("res://systems/opus/o230/keep_height_place.gd")
const R: float = 1840.0

var lumi: Patch
var inp: FeelProbe.FeelInput


func before_each() -> void:
	var surf := SphereSurface.new(R)
	lumi = Patch.new()
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	lumi.input = inp
	lumi.enable_sphere(surf, null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3.UP * R + Vector3(30, 0, 0), Vector3.FORWARD)


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


## A WORLD slab with its top `top` m over the ground at the pole, `w` x `d` m.
func _slab(top: float, w: float = 7.0, d: float = 20.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(w, 0.5, d)
	cs.shape = s
	b.add_child(cs)
	add_child_autofree(b)
	b.global_position = Vector3(0, R + top - 0.25, 0)
	return b


func _alt() -> float:
	return lumi.sphere.altitude(lumi.global_position) - lumi.sphere_motor.ride_height


## Stands him on the deck top the way play does (a placement on the slab when it is in reach), and
## returns the spot a save would write (Patch.global_position).
func _saved_on_deck(top: float) -> Vector3:
	return Vector3(0, R + top + lumi.sphere_motor.ride_height, 0)


func test_defect_continue_on_a_3m_deck_puts_him_under_it() -> void:
	_slab(3.0)
	await _ticks(3)
	var saved: Vector3 = _saved_on_deck(3.0)
	lumi.place_on_sphere(saved, Vector3.FORWARD)
	await _ticks(60)
	assert_lt(_alt(), 0.3, "today: on the ground under the deck (%.2f m up, saved 3.0)" % _alt())


func test_low_deck_is_found_today() -> void:
	_slab(1.2)
	await _ticks(3)
	lumi.place_on_sphere(_saved_on_deck(1.2), Vector3.FORWARD)
	await _ticks(60)
	assert_almost_eq(_alt(), 1.2, 0.15, "within FLOOR_UP_M the production look finds the deck")


func test_fix_continue_on_a_3m_deck_keeps_him_on_it() -> void:
	_slab(3.0)
	await _ticks(3)
	Keep.place(lumi, _saved_on_deck(3.0), Vector3.FORWARD)
	await _ticks(60)
	assert_almost_eq(_alt(), 3.0, 0.15, "on the deck top (%.2f)" % _alt())
	inp.stick = Vector3.FORWARD
	await _ticks(120)
	inp.stick = Vector3.ZERO
	assert_almost_eq(_alt(), 3.0, 0.15, "and he walks on it (%.2f)" % _alt())


func test_fix_saved_under_a_deck_stays_under_it() -> void:
	# Saved on the river bed under the deck (where today's bug leaves him): the deck is a roof there.
	_slab(3.0)
	await _ticks(3)
	Keep.place(lumi, Vector3(0, R + lumi.sphere_motor.ride_height, 0), Vector3.FORWARD)
	await _ticks(60)
	assert_lt(_alt(), 0.3, "a saved ground spot never lifts him onto the slab above (%.2f)" % _alt())


func test_fix_saved_on_open_ground_is_unchanged() -> void:
	await _ticks(3)
	var at: Vector3 = Vector3(12, R + lumi.sphere_motor.ride_height, 3)
	Keep.place(lumi, at, Vector3.FORWARD)
	var a: Vector3 = lumi.global_position
	lumi.place_on_sphere(at, Vector3.FORWARD)
	assert_lt(a.distance_to(lumi.global_position), 0.001, "same as place_on_sphere")
