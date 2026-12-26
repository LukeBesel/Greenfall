extends GutTest
## Bug hunt, travel: walled in on a floor that lies more than 0.45 m over the planet's own ground (a quay,
## a base's plateau) Lumi was never lifted out: the look for a pocket took the deck for a crate.

const TOP: float = 0.8


class World extends Node3D:
	var field: SphereField
	var orbit: Variant = null


var _world: World
var _lumi: Patch
var _fr: Transform3D  # open, level ground: +Y up
var _was: String


func before_each() -> void:
	_was = PlanetCfg.current
	PlanetCfg.current = "ochre"
	var grid := SphereGrid.for_hex_size(7, 10.0)
	_world = World.new()
	_world.field = SphereField.new(grid, SphereTerrain.new(grid, 4471), SphereCells.new(grid.cell_count()), 4471)
	add_child_autofree(_world)
	var terrain: SphereTerrain = _world.field.terrain
	var t: TargetReach = TargetReach.for_field(_world.field)
	var dir := Vector3.ZERO
	for k: int in 3000:
		var d: Vector3 = Vector3(sin(k * 1.7), cos(k * 2.3), sin(k * 0.9)).normalized()
		if _level(terrain, d) and t.escapes(d):
			dir = d
			break
	assert_ne(dir, Vector3.ZERO, "the test needs level open ground")
	_fr = Transform3D(SphereGrid.frame(dir), terrain.ground(dir))
	_solid(Vector3(0, TOP - 1.0, 0), Vector3(12, 2, 12))
	_lumi = Patch.new()
	_lumi.input = InputSource.new()
	var surface := SphereSurface.new(terrain.R)
	surface.height_fn = terrain.height
	_lumi.enable_sphere(surface, null)
	_world.add_child(_lumi)
	_lumi.world = _world
	_lumi.set_physics_process(false)
	_lumi.global_transform = _fr * Transform3D(Basis.IDENTITY, Vector3(0, TOP, 0))


func after_each() -> void:
	PlanetCfg.current = _was


func _level(terrain: SphereTerrain, d: Vector3) -> bool:
	var f: Basis = SphereGrid.frame(d)
	for k: int in 8:
		var o: Vector3 = (f.x * cos(k * PI / 4.0) + f.z * sin(k * PI / 4.0)) * 7.0
		if absf(terrain.height((d * terrain.R + o).normalized()) - terrain.height(d)) > 0.2:
			return false
	return true


func _solid(at: Vector3, size: Vector3, layer: int = PhysLayers.WORLD) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = size
	b.add_child(cs)
	_world.add_child(b)
	b.global_transform = _fr * Transform3D(Basis.IDENTITY, at)


func _walls() -> void:
	for s: float in [-2.0, 2.0]:
		_solid(Vector3(s, TOP + 1.2, 0), Vector3(0.4, 2.4, 4.4), PhysLayers.PROP)
		_solid(Vector3(0, TOP + 1.2, s), Vector3(4.4, 2.4, 0.4), PhysLayers.PROP)


func _push(secs: int) -> void:
	for k: int in secs * 60:
		_lumi._pocket_watch(1.0 / 60.0, true, _lumi.forward())


func test_walled_in_on_a_deck_he_is_lifted_out() -> void:
	_walls()
	await wait_physics_frames(3)
	_push(8)
	var at: Vector3 = _fr.affine_inverse() * _lumi.global_position
	assert_gt(maxf(absf(at.x), absf(at.z)), 2.2, "outside the four walls")
	if maxf(absf(at.x), absf(at.z)) < 5.5:
		assert_almost_eq(at.y, TOP, 0.1, "on the deck, not in it")


func test_an_open_deck_is_no_pocket() -> void:
	await wait_physics_frames(3)
	_push(30)
	assert_eq(_lumi.rescues, 0, "he steps down off it")


func test_on_a_crate_on_the_deck_he_is_left_alone() -> void:
	_solid(Vector3(0, TOP + 0.35, 0), Vector3(1.2, 0.7, 1.2), PhysLayers.PROP)
	_lumi.global_transform = _fr * Transform3D(Basis.IDENTITY, Vector3(0, TOP + 0.7, 0))
	await wait_physics_frames(3)
	_push(30)
	assert_eq(_lumi.rescues, 0)


## Cinder Gate, 26 Dec 2026: the lift set him down 1.6 m off, his way led back in, 150 times over.
func test_the_same_pocket_again_and_again_lifts_him_farther_off() -> void:
	_walls()
	await wait_physics_frames(3)
	var home: Transform3D = _lumi.global_transform
	var far: Array[float] = []
	for k: int in 5:
		_lumi.global_transform = home
		_lumi.sphere_motor.grounded = true
		_lumi._rescue()
		far.append(_lumi.global_position.distance_to(home.origin))
	assert_eq(_lumi.rescues, 5)
	assert_lt(far[1], 6.0, "the first two times: the nearest open ground")
	assert_gte(far[3], 8.0 - TOP, "then farther")
	assert_gte(far[4], 12.0 - TOP, "and farther")
	_lumi.global_transform = _fr * Transform3D(Basis.IDENTITY, Vector3(40, 0, 0))
	assert_eq(_lumi._rescue_least(_lumi.global_position), 0.0, "another place starts afresh")
