extends GutTest
## Bug hunt, travel: the parked hover-sled on a floor that lies over the planet's own ground (Tidewell's
## decks, a base's dunes, the mended Wend Bridge). It was put on the globe's ground there: inside the
## planks, or in the river under the bridge.


class World extends Node3D:
	var field: SphereField
	var orbit: Variant = null
	var patch: Patch
	var launching: bool = false


class Sites extends OrbitSites:
	func stranded_land(_at: Vector3) -> int:
		return 3


var _world: World
var _lumi: Patch
var _sled: HoverSled
var _fr: Transform3D  # open, level ground: +Y up
var _had: Dictionary


func after_each() -> void:
	GameState.upgrades = _had


func _own_the_sled() -> void:
	HoverSled.register_upgrade()
	GameState.upgrades = {HoverSled.UPGRADE_ID: 1}


func before_each() -> void:
	_had = GameState.upgrades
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
	_lumi = Patch.new()
	_lumi.input = InputSource.new()
	var surface := SphereSurface.new(terrain.R)
	surface.height_fn = terrain.height
	_lumi.enable_sphere(surface, null)
	_world.add_child(_lumi)
	_lumi.world = _world
	_lumi.set_physics_process(false)
	_world.patch = _lumi
	_sled = HoverSled.new()
	_sled.name = "HoverSled"
	_sled.lumi = _lumi
	_world.add_child(_sled)
	_sled.set_process(false)


func _level(terrain: SphereTerrain, d: Vector3) -> bool:
	var f: Basis = SphereGrid.frame(d)
	for k: int in 8:
		var o: Vector3 = (f.x * cos(k * PI / 4.0) + f.z * sin(k * PI / 4.0)) * 9.0
		if absf(terrain.height((d * terrain.R + o).normalized()) - terrain.height(d)) > 0.25:
			return false
	return true


## A solid box: its middle at `at` and leaning `lean` degrees about X, in the test ground's frame.
func _solid(at: Vector3, size: Vector3, layer: int = PhysLayers.WORLD, lean: float = 0.0) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = size
	b.add_child(cs)
	_world.add_child(b)
	b.global_transform = _fr * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(lean)), at)


## A quay as Tidewell's: its planks `top` m over the ground, `thick` m of it solid.
func _deck(top: float, thick: float) -> void:
	_solid(Vector3(0, top - thick * 0.5, 0), Vector3(16, thick, 16))


func _put(n: Node3D, at: Vector3) -> void:
	n.global_transform = _fr * Transform3D(Basis.IDENTITY, at)


func _at(n: Node3D) -> Vector3:
	return _fr.affine_inverse() * n.global_position


func test_parked_by_a_crate_on_a_deck_the_sled_stays_on_the_deck() -> void:
	_deck(0.75, 1.75)
	_solid(Vector3(0, 1.15, -1.0), Vector3(0.8, 0.8, 0.8), PhysLayers.PROP)
	await wait_physics_frames(3)
	_put(_lumi, Vector3(1.6, 0.75, 0))
	_put(_sled, Vector3(0, 0.75, 0))
	_sled._unbury()
	assert_almost_eq(_at(_sled).y, 0.75, 0.1, "on the planks, not in them")
	assert_lt(_at(_sled).length(), 6.0, "and close by")


func test_a_sled_down_in_the_deck_comes_up_onto_it() -> void:
	_deck(0.75, 1.75)
	await wait_physics_frames(3)
	_put(_lumi, Vector3(1.6, 0.75, 0))
	_put(_sled, Vector3.ZERO)  # a save from before
	_sled._unbury()
	assert_almost_eq(_at(_sled).y, 0.75, 0.1)


func test_parked_on_a_dune_the_sled_does_not_jump_away() -> void:
	_solid(Vector3(0, 1.2, 0) - Basis(Vector3.RIGHT, deg_to_rad(20.0)).y * 0.5, Vector3(12, 1, 12), PhysLayers.WORLD, 20.0)
	await wait_physics_frames(3)
	_put(_lumi, Vector3(1.6, 1.2, 0))
	_put(_sled, Vector3(0, 1.2, 0))
	_sled._unbury()
	assert_almost_eq(_at(_sled).distance_to(Vector3(0, 1.2, 0)), 0.0, 0.01, "it stays where Lumi got off")


func test_a_sled_inside_a_house_still_comes_out() -> void:
	_solid(Vector3(0, 2, 0), Vector3(5, 5, 5))
	await wait_physics_frames(3)
	_put(_lumi, Vector3(5, 0, 0))
	_put(_sled, Vector3.ZERO)
	_sled._unbury()
	var at: Vector3 = _at(_sled)
	assert_gt(maxf(absf(at.x), absf(at.z)), 2.5, "out of the walls")
	assert_almost_eq(_lumi.sphere.altitude(_sled.global_position), 0.0, 0.05, "on the ground, not on the roof")


func test_the_sled_brought_to_an_islet_stands_on_it() -> void:
	_own_the_sled()
	var sites: OrbitSites = autofree(Sites.new())
	sites.so = autofree(SliceOrbit.new())
	sites.so.w = _world
	sites.so.globe = autofree(OrbitPlanet.new())
	sites.so.globe.field = _world.field
	sites.sm = autofree(SiteManager.new())
	sites.sled = _sled
	_put(_lumi, Vector3.ZERO)
	_put(_sled, Vector3(40, 0, 0))
	assert_true(sites.unstrand(), "cut off by water with the sled out of reach: it is brought to him")
	assert_almost_eq(_at(_sled).y, 0.0, 0.05, "on the ground, not half a metre in it")


# --- Calling it (player/sled_call.gd) ---------------------------------------------------------------

## Lumi at `lumi_at`, his sled 60 m off, and what calls it.
func _call(lumi_at: Vector3) -> SledCall:
	_own_the_sled()
	var sites: OrbitSites = autofree(Sites.new())
	sites.so = autofree(SliceOrbit.new())
	sites.so.w = _world
	sites.sled = _sled
	var c := SledCall.new()
	c.sites = sites
	add_child_autofree(c)
	c.set_process(false)
	_put(_lumi, lumi_at)
	_put(_sled, Vector3(60, 0, 0))
	return c


func _lands(c: SledCall) -> Vector3:
	for k: int in 200:
		c._process(0.05)
	assert_false(c.flying, "it has landed")
	return _at(_sled)


func test_called_to_a_quay_it_lands_on_the_planks() -> void:
	_deck(0.75, 1.75)
	await wait_physics_frames(3)
	var c := _call(Vector3(0, 0.75, 0))
	assert_true(c.call_to_lumi())
	assert_almost_eq(_lands(c).y, 0.75, 0.1)
	assert_true(_sled.takes_e(), "E takes it")


func test_called_to_the_bridge_it_lands_on_the_bridge() -> void:
	_deck(2.2, 0.5)  # the Wend's deck: air and water under it
	await wait_physics_frames(3)
	var c := _call(Vector3(0, 2.2, 0))
	assert_true(c.call_to_lumi())
	assert_almost_eq(_lands(c).y, 2.2, 0.1)
	assert_true(_sled.takes_e(), "in reach, not under his feet where no key gets at it")
	assert_ne(c.reason(), "", "and here: no second call")


func test_called_on_a_dune_it_lands_beside_him() -> void:
	_solid(Vector3(0, 1.2, 0) - Basis(Vector3.RIGHT, deg_to_rad(15.0)).y * 0.5, Vector3(14, 1, 14), PhysLayers.WORLD, 15.0)
	await wait_physics_frames(3)
	var c := _call(Vector3(0, 1.2, 0))
	assert_true(c.call_to_lumi())
	assert_lt(_lands(c).distance_to(Vector3(0, 1.2, 0)), HoverSled.REACH)


func test_called_beside_a_wall_it_lands_on_his_free_side() -> void:
	_solid(Vector3(1.6, 1.0, 0), Vector3(0.4, 3.0, 9.0))
	await wait_physics_frames(3)
	var c := _call(Vector3.ZERO)
	assert_true(c.call_to_lumi())
	var at: Vector3 = _lands(c)
	assert_lt(at.x, 1.0, "not behind the wall")
	assert_lt(at.length(), HoverSled.REACH)


func test_called_to_the_post_on_a_quay_it_lands_on_the_quay() -> void:
	_deck(0.75, 1.75)
	await wait_physics_frames(3)
	var c := _call(Vector3(-5, 0.75, 0))
	assert_true(c.call_to(_fr * Vector3(3, 0.75, 2), _fr.basis.z))
	assert_almost_eq(_lands(c).y, 0.75, 0.1)
