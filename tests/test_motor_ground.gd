extends GutTest
## [perf] Lumi's step asks for the height of the planet's ground two to five times (it was seven),
## and a full watering can no longer looks up where he is in every tick. He moves exactly as he did.

const R: float = 600.0
const DT: float = 1.0 / 120.0

var _asked: int = 0


## The ground under him as it was read: the planet's own lean worked out also where the ray's is used.
class OldMotor extends SphereMotor:
	func sample_ground(body: CharacterBody3D, u: Vector3) -> Array:
		var p: Vector3 = body.global_position
		var alt: float = surface.altitude(p)
		set("_own_alt", alt)
		var n: Vector3 = surface.ground_normal(u)
		var was_on: bool = on_junk
		on_junk = false
		if use_ray and body.is_inside_tree():
			var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
			if space:
				var q := PhysicsRayQueryParameters3D.create(p + u * ray_top, p - u * 3.0, ray_mask, [body.get_rid()])
				var hit: Dictionary = space.intersect_ray(q)
				if not hit.is_empty():
					var a2: float = (p - (hit["position"] as Vector3)).dot(u)
					if a2 < alt:
						alt = a2
						n = hit["normal"]
						var co: CollisionObject3D = hit["collider"] as CollisionObject3D
						on_junk = co != null and co.collision_layer & PhysLayers.MOUND != 0 and (was_on or _junk_t > 0.0 or vv < -2.0)
		return [alt, n]


## Says whether the height kept from the start of the step is still the height where it is used.
class CheckedMotor extends SphereMotor:
	var looks: int = 0
	var wrong: int = 0

	func _air_walls(body: CharacterBody3D, u: Vector3, motion: Vector3) -> Vector3:
		looks += 1
		if get("_own_alt") != surface.altitude(body.global_position):
			wrong += 1
		return super._air_walls(body, u, motion)


func _solid(size: Vector3, at: Vector3, layer: int) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	add_child_autofree(b)
	b.global_position = at


## A planet whose own height swings round the solid ground, so now the ray and now the planet is the
## nearer one, with kerbs, a wall, a post and a heap on it.
func _course() -> SphereSurface:
	var ground := StaticBody3D.new()
	ground.collision_layer = PhysLayers.WORLD
	var cs := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = R
	cs.shape = ball
	ground.add_child(cs)
	add_child_autofree(ground)
	_solid(Vector3(6, 0.4, 3), Vector3(0, R, -5), PhysLayers.WORLD)
	_solid(Vector3(3, 0.6, 3), Vector3(4, R, 3), PhysLayers.PROP)
	_solid(Vector3(1, 6, 8), Vector3(-7, R, 0), PhysLayers.WORLD)
	_solid(Vector3(0.3, 5, 0.3), Vector3(1.5, R, 5), PhysLayers.PROP)
	_solid(Vector3(3, 1.6, 3), Vector3(6, R, -6), PhysLayers.MOUND)
	var s := SphereSurface.new(R)
	s.height_fn = func(d: Vector3) -> float:
		_asked += 1
		return sin(d.x * R * 0.5) * 0.12 + sin(d.z * R * 0.35) * 0.1
	return s


## 2,400 ticks of walking, boosting and hopping: everything the step leaves behind.
func _walk(surface: SphereSurface, motor: SphereMotor) -> Array:
	var lumi := Patch.new()
	lumi.enable_sphere(surface, null)
	add_child(lumi)
	lumi.set_physics_process(false)
	lumi.set_process(false)
	var m: SphereMotor = lumi.sphere_motor
	if motor != null:
		for p: Dictionary in m.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				motor.set(p["name"], m.get(p["name"]))
		lumi.sphere_motor = motor
		m = motor
	m.place(lumi, Vector3(0, R, 0), Vector3.FORWARD)
	await wait_physics_frames(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var way := Vector3.FORWARD
	var out: Array = []
	_asked = 0
	for i: int in 2400:
		if i % 90 == 0:  # back toward the middle, then off again another way
			var home: Vector3 = -Vector3(lumi.global_position.x, 0, lumi.global_position.z)
			way = (home.normalized() if home.length() > 9.0 else Vector3.ZERO) + Vector3(rng.randfn(), 0, rng.randfn()) * 0.6
		var stands: bool = i % 700 > 620
		m.jump_hold = i % 140 < 30
		m.step(lumi, Vector3.ZERO if stands else way.limit_length(1.0), DT, i % 400 > 330, i % 140 == 0)
		out.append([lumi.global_transform, m.hv, m.vv, m.altitude, m.ground_normal, m.grounded, m.hopping, m.hop_peak, m.on_junk])
	remove_child(lumi)
	lumi.free()
	await wait_physics_frames(1)
	return out


func test_he_moves_exactly_as_he_did() -> void:
	var surface := _course()
	var now: Array = await _walk(surface, null)
	var asks: float = _asked / 2400.0
	var was: Array = await _walk(surface, OldMotor.new())
	var first: int = -1
	for i: int in now.size():
		if now[i] != was[i]:
			first = i
			break
	assert_eq(first, -1, "the first tick that differs")
	var hops: int = 0
	var up: int = 0
	for i: int in range(1, now.size()):
		hops += 1 if now[i][6] and not now[i - 1][6] else 0
		up += 1 if now[i][3] > 0.05 and now[i][5] else 0
	assert_gt(hops, 5, "he hopped on the way")
	gut.p("[cost] heights asked for in one step of Lumi: %.2f (7 before, 5 at the most now); lifted over something in %d ticks" % [asks, up])
	assert_lte(asks, 5.0)


func test_the_kept_height_is_still_his_height_where_it_is_used() -> void:
	var m := CheckedMotor.new()
	await _walk(_course(), m)
	assert_gt(m.looks, 1000)
	assert_eq(m.wrong, 0)


class Yard extends Node3D:
	var field := Field.new()
	var garden: Variant = null
	var asks: int = 0
	var bench := Vector3.ZERO

	func bench_pos() -> Vector3:
		asks += 1
		return bench


class Field extends RefCounted:
	var hex_hub := PackedByteArray([0])

	func hex_at(_p: Vector3) -> int:
		return 0


func test_a_full_can_does_not_ask_where_he_is_and_an_empty_one_fills() -> void:
	var yard := Yard.new()
	add_child_autofree(yard)
	var lumi := Patch.new()
	lumi.enable_sphere(SphereSurface.new(R), null)
	yard.add_child(lumi)
	lumi.set_physics_process(false)
	lumi.world = yard
	lumi.global_position = Vector3(0, R, 0)
	yard.bench = Vector3(3, R, 0)
	lumi.water = lumi.water_cap()
	lumi._handle_tools(0.1)
	yard.asks = 0
	for i: int in 20:
		lumi._handle_tools(0.1)
	assert_eq(yard.asks, 0, "full")
	assert_eq(lumi.water, lumi.water_cap())
	lumi.water = 1.0
	lumi._handle_tools(0.1)
	assert_almost_eq(lumi.water, 1.8, 0.0001, "fills by the workbench")
	yard.bench = Vector3(300, R, 0)
	lumi._handle_tools(0.1)
	assert_almost_eq(lumi.water, 1.8, 0.0001, "and not away from it")
	lumi.world = null
