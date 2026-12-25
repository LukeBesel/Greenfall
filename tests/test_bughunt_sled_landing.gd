extends GutTest
## Bug hunt, 23 Dec: where a called hover-sled lands and how it gets there (player/sled_call.gd), on a
## real globe field with real colliders.
## - On a raised deck (Tidewell's bases, 0.75 m) it was set down at the globe's ground, in the boards.
## - In a town it flew in on one straight line, through the houses.

const DECK: float = 0.75


class Yard:
	extends Node3D
	var field: SphereField
	var patch: Patch
	var orbit: SliceOrbit
	var launching: bool = false


class Pieces:
	extends Node3D
	var settled: bool = false

	func is_settled() -> bool:
		return settled


var _grid: SphereGrid
var _terrain: SphereTerrain
var _field: SphereField
var _dir: Vector3  # an open, dry, level spot
var _fr: Transform3D
var _world: Yard
var _call: SledCall
var _sled: HoverSled
var _upgrades: Dictionary
var _planet: String


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)
	_field = SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)
	var t := TargetReach.for_field(_field)
	var base: Vector3 = Vector3(0.3, 0.8, 0.2).normalized()
	for k: int in 200:
		var d: Vector3 = (base + Vector3(sin(k * 1.7), cos(k * 2.3), sin(k * 0.9)) * 0.01 * k).normalized()
		if t.escapes(d) and _level(d):
			_dir = d
			break
	_fr = Transform3D(SphereGrid.frame(_dir), _terrain.ground(_dir))


func _level(d: Vector3) -> bool:
	var f: Basis = SphereGrid.frame(d)
	for k: int in 16:
		var a: float = TAU * k / 16.0
		if absf(_terrain.height((d * _terrain.R + (f.x * cos(a) + f.z * sin(a)) * 12.0).normalized()) - _terrain.height(d)) > 0.5:
			return false
	return true


func after_each() -> void:
	GameState.upgrades = _upgrades
	PlanetCfg.use_planet(_planet)


func before_each() -> void:
	_planet = PlanetCfg.current
	PlanetCfg.use_planet("verdance")
	HoverSled.register_upgrade()
	_upgrades = GameState.upgrades.duplicate(true)
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	_world = Yard.new()
	_world.field = _field
	add_child_autofree(_world)
	_world.patch = Patch.new()
	_world.patch.enable_sphere(SphereSurface.new(_terrain.R), null)
	_world.add_child(_world.patch)
	_world.patch.set_physics_process(false)
	_world.patch.global_transform = _fr
	_sled = HoverSled.new()
	_sled.lumi = _world.patch
	_world.add_child(_sled)
	_sled.set_process(false)
	_sled.global_position = _fr * Vector3(200, 0, 0)
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = autofree(SliceOrbit.new())
	sites.so.w = _world
	sites.sled = _sled
	_call = autofree(SledCall.new())
	_call.sites = sites


## Lumi stands on this ground and can ride.
func _on_foot(height: Callable) -> void:
	var keys := FeelProbe.FeelInput.new()
	keys.world_space = true
	_world.patch.input = keys
	_world.patch.world = _world
	_world.patch.sphere.height_fn = height


func _block(at: Vector3, size: Vector3, layer: int = PhysLayers.WORLD) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = size
	b.add_child(cs)
	_world.add_child(b)
	b.global_transform = Transform3D(_fr.basis, _fr * at)


## Flies the call to its end. How many of its steps had the sled inside something solid (`shape`: inside
## that shape of its body only).
func _fly(shape: int = -1) -> int:
	var inside: int = 0
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.5, 1.6)
	q.shape = box
	q.collision_mask = PhysLayers.SOLID
	for i: int in 200:
		_call._process(1.0 / 60.0)
		q.transform = _sled.global_transform.translated_local(Vector3(0, 0.5, 0))
		var hits := _world.get_world_3d().direct_space_state.intersect_shape(q, 8)
		inside += 1 if hits.any(func(h: Dictionary) -> bool: return shape < 0 or int(h["shape"]) == shape) else 0
		if not _call.flying:
			break
	assert_false(_call.flying, "(set-up) it has landed")
	return inside


func test_open_ground() -> void:
	assert_ne(_dir, Vector3.ZERO, "the test needs open ground")
	assert_true(_call._send(_fr.origin, _fr.basis.z))
	_fly()
	assert_almost_eq(_sled.global_position.distance_to(_fr.origin), 0.0, 0.05, "on open ground it lands where it was wanted")


func test_on_a_raised_deck_it_lands_on_the_boards() -> void:
	_block(Vector3(0, DECK - 0.6, 0), Vector3(14, 1.2, 14))
	await wait_physics_frames(2)
	for planet: String in ["verdance", "tidewell"]:  # a town, and a base with ground of its own
		PlanetCfg.use_planet(planet)
		assert_true(_call._send(_fr.origin, _fr.basis.z))
		assert_almost_eq((_fr.affine_inverse() * _call.landing().origin).y, DECK, 0.05, planet + ": a save made now keeps the deck")
		_fly()
		var at: Vector3 = _fr.affine_inverse() * _sled.global_position
		assert_almost_eq(at.y, DECK, 0.05, "on the boards, not in them")
		assert_lt(Vector2(at.x, at.z).length(), 0.1, "where it was wanted")


func test_a_crate_on_the_deck_is_not_landed_on() -> void:
	_block(Vector3(0, DECK - 0.6, 0), Vector3(14, 1.2, 14))
	_block(Vector3(0, DECK + 0.4, 0), Vector3(1.6, 0.8, 1.6))
	await wait_physics_frames(2)
	for planet: String in ["verdance", "tidewell"]:
		PlanetCfg.use_planet(planet)
		assert_true(_call._send(_fr.origin, _fr.basis.z))
		var at: Vector3 = _fr.affine_inverse() * _call.landing().origin
		assert_almost_eq(at.y, DECK, 0.05, planet + ": on the boards beside it")
		assert_between(Vector2(at.x, at.z).length(), 1.0, 5.0)


## Metres over the globe's own ground. A few metres off the spot that is up to half a metre higher or lower
## than the spot itself (_level).
func _over_ground(p: Vector3) -> float:
	return (p - _terrain.ground(p.normalized())).dot(p.normalized())


## A wide, flat heap passed for a deck, and the sled was set down on top of trash.
func test_a_flat_heap_of_trash_is_not_landed_on() -> void:
	_block(Vector3(0, 0.4, 0), Vector3(4, 1.0, 4), PhysLayers.MOUND | PhysLayers.PROP)  # 0.9 m high
	await wait_physics_frames(2)
	for planet: String in ["verdance", "tidewell"]:
		PlanetCfg.use_planet(planet)
		assert_true(_call._send(_fr.origin, _fr.basis.z))
		var at: Vector3 = _fr.affine_inverse() * _call.landing().origin
		assert_between(maxf(absf(at.x), absf(at.z)), 2.0, 6.0, planet + ": beside the heap")
		assert_almost_eq(_over_ground(_call.landing().origin), 0.0, 0.05, planet + ": on the ground")


func test_it_flies_round_a_house_and_not_through_it() -> void:
	_block(Vector3(11, 6, 0), Vector3(12, 12, 12))  # between the place it was left and Lumi
	await wait_physics_frames(2)
	assert_true(_call._send(_fr.origin, _fr.basis.z))
	assert_eq(_fly(), 0, "never inside the house")
	assert_almost_eq(_sled.global_position.distance_to(_fr.origin), 0.0, 0.05, "and it lands where it was wanted")


func test_between_houses_on_every_side_it_comes_from_above() -> void:
	for at: Vector3 in [Vector3(11, 6, 0), Vector3(-11, 6, 0), Vector3(0, 6, 11), Vector3(0, 6, -11)]:
		_block(at, Vector3(12 if at.x != 0.0 else 40, 12, 12 if at.z != 0.0 else 40))
	await wait_physics_frames(2)
	assert_true(_call._send(_fr.origin, _fr.basis.z))
	assert_eq(_fly(), 0)
	assert_almost_eq(_sled.global_position.distance_to(_fr.origin), 0.0, 0.05)


func test_with_the_way_clear_it_comes_from_where_it_was_left() -> void:
	await wait_physics_frames(2)
	assert_true(_call._send(_fr.origin, _fr.basis.z))
	var from: Vector3 = _fr.affine_inverse() * _sled.global_position
	assert_gt(from.x, 20.0, "it was left on this side")
	assert_almost_eq(from.z, 0.0, 1.0)


## The globe's own cells know nothing of decks: a base's deck reaching out over a lake cell was "water",
## and the sled went to the nearest dry ground, up to 64 m away.
func test_on_a_deck_over_a_lake_it_lands_beside_him() -> void:
	var water: PackedByteArray = _field.hex_water.duplicate()
	for c: int in _grid.cells_within(_dir, 16.0, _grid.cell_at(_dir)):
		_field.hex_water[c] = 1
	_block(Vector3(0, DECK - 0.6, 0), Vector3(14, 1.2, 14))
	await wait_physics_frames(2)
	assert_true(_field.is_water(_grid.cell_at(_dir)), "(set-up) a lake cell")
	for planet: String in ["verdance", "tidewell"]:
		PlanetCfg.use_planet(planet)
		assert_true(_call._send(_fr.origin, _fr.basis.z))
		var at: Vector3 = _fr.affine_inverse() * _call.landing().origin
		assert_almost_eq(at.y, DECK, 0.05, planet + ": on the boards")
		assert_lt(Vector2(at.x, at.z).length(), 0.1, "where it was wanted")
	_field.hex_water = water
	TargetReach._out.clear()


func test_on_the_repaired_wend_bridge_it_lands_on_the_deck() -> void:
	var previous := Bellford.inst
	var yard := WendYard.new()
	yard.build(self)
	Bellford.inst = yard.town
	yard.set_bridge(true)
	_world.field = SphereField.new(yard.globe.grid, yard.globe.terrain, yard.globe.cells, 4471)
	await wait_physics_frames(2)
	var b: BellfordBridge = yard.town.bridge
	var mid: Vector3 = b.to_global(Vector3((b.water_a + b.water_b) * 0.5, b.deck_y, 0.0))
	assert_true(_call._send(mid, b.global_basis.x))
	var at: Vector3 = b.to_local(_call.landing().origin)
	assert_between(at.x, b.water_a, b.water_b, "over the river")
	assert_almost_eq(at.y, b.deck_y, 0.1, "on the deck, not on the river bed (%.1f m under it)" % (b.deck_y - b.to_local(yard.globe.terrain.ground(mid.normalized())).y))
	Bellford.inst = previous
	yard.free_all()


## The bed rises to both banks, so the level deck over it did not count as level there: near the banks the
## sled went down under the bridge. The same with something standing on the deck.
func test_from_bank_to_bank_it_never_lands_under_the_wend_bridge() -> void:
	var previous := Bellford.inst
	var yard := WendYard.new()
	yard.build(self)
	Bellford.inst = yard.town
	yard.set_bridge(true)
	_world.field = SphereField.new(yard.globe.grid, yard.globe.terrain, yard.globe.cells, 4471)
	await wait_physics_frames(2)
	var b: BellfordBridge = yard.town.bridge
	var wrong: PackedStringArray = []
	var x: float = 3.0
	while x <= b.length - 3.0:
		for z: float in [-1.8, 0.0, 1.8]:
			_call._send(b.to_global(Vector3(x, b.deck_h(x), z)), b.global_basis.x)
			var at: Vector3 = b.to_local(_call.landing().origin)
			if absf(at.y - b.deck_h(at.x)) > 0.15 or Vector2(at.x - x, at.z - z).length() > 1.8:
				wrong.append("asked for %.1f, %.1f: %.1f m from there, %.2f m over the deck" % [x, z, Vector2(at.x - x, at.z - z).length(), at.y - b.deck_h(at.x)])
		x += 1.5
	assert_eq("\n".join(wrong), "", "on the deck, where it was asked for (%.0f m long)" % b.length)
	var crate := StaticBody3D.new()
	crate.collision_layer = PhysLayers.PROP
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(1.2, 0.6, 1.2)
	crate.add_child(cs)
	_world.add_child(crate)
	var mid := Vector3((b.water_a + b.water_b) * 0.5, b.deck_y, 0.0)
	crate.global_transform = b.global_transform * Transform3D(Basis(), mid + Vector3.UP * 0.3)
	await wait_physics_frames(2)
	_call._send(b.to_global(mid), b.global_basis.x)
	var beside: Vector3 = b.to_local(_call.landing().origin)
	assert_almost_eq(beside.y, b.deck_y, 0.1, "beside the crate on the deck, neither on it nor under the bridge")
	assert_between(Vector2(beside.x - mid.x, beside.z - mid.z).length(), 1.0, 5.0)
	Bellford.inst = previous
	yard.free_all()


## A base's meshes are all shapes of one body (SitePrefab.collision_for), and one of them may stand right
## beside the spot.
func test_a_house_in_one_body_with_a_post_beside_the_spot_still_counts() -> void:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.WORLD
	for box: AABB in [AABB(Vector3(5, 0, -6), Vector3(12, 12, 12)), AABB(Vector3(-0.7, 0, -0.1), Vector3(0.2, 1.2, 0.2))]:
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		(cs.shape as BoxShape3D).size = box.size
		cs.position = box.get_center()
		b.add_child(cs)
	_world.add_child(b)
	b.global_transform = _fr
	await wait_physics_frames(2)
	assert_true(_call._send(_fr.origin, _fr.basis.z))
	assert_almost_eq(_call.landing().origin.distance_to(_fr.origin), 0.0, 0.05, "(set-up) the post leaves the spot free")
	assert_eq(_fly(0), 0, "never inside the house")


func test_under_a_wide_roof_it_does_not_come_through_it() -> void:
	_block(Vector3(0, 5, 0), Vector3(60, 0.4, 60))
	await wait_physics_frames(2)
	for planet: String in ["verdance", "tidewell"]:
		PlanetCfg.use_planet(planet)
		assert_true(_call._send(_fr.origin, _fr.basis.z))
		assert_eq(_fly(), 0)
		assert_almost_eq(_sled.global_position.distance_to(_fr.origin), 0.0, 0.05, planet)


## The same rise everywhere round one spot: 37 degrees, across both of TargetReach's axes and under its
## MAX_RISE on each. Lumi walks up 42.
class Slope:
	extends SphereTerrain
	var along: Vector3

	func raw_height(dir: Vector3) -> float:
		return 0.75 * R * asin(clampf(dir.dot(along), -1.0, 1.0))


## The planet's own ground has a collider too (SphereStreamer's chunks near Lumi), and every look for
## obstacles took it for one on a slope: the parked sled was moved away, and Lumi got off in place, on
## top of it.
func test_on_a_slope_the_ground_itself_is_no_obstacle() -> void:
	var t := Slope.new(_grid, 4471)
	t.along = (SphereGrid.frame(_dir).x + SphereGrid.frame(_dir).z).normalized()
	var cells := SphereCells.new(_grid.cell_count())
	var at := Transform3D(SphereGrid.frame(_dir), t.ground(_dir))
	var streamer := SphereStreamer.new()
	add_child_autofree(streamer)
	streamer.setup(_grid, t, cells)
	streamer.set_centre("lumi", at.origin, SphereStreamer.BODY)
	streamer.settle()
	assert_true(streamer.has_collision(_grid.cell_chunk[_grid.cell_at(_dir)]), "(set-up) the ground has its collider")
	_world.field = SphereField.new(_grid, t, cells, 4471)
	var lumi: Patch = _world.patch
	_on_foot(t.height)
	lumi.global_transform = at
	_sled.global_transform = at
	await wait_physics_frames(3)
	assert_eq(TargetReach.for_world(_world, true, lumi).why(_dir), "", "open ground he walks up")
	_sled._unbury()
	assert_almost_eq(_sled.global_position.distance_to(at.origin), 0.0, 0.05, "the parked sled stays where it was left")
	_sled.mount()
	for i: int in 30:
		lumi._move(1.0 / 60.0)
	_sled.dismount()
	for i: int in 60:
		lumi._move(1.0 / 60.0)
	assert_between(lumi.global_position.distance_to(_sled.global_position), 1.0, HoverSled.REACH, "he steps off beside it")
	assert_almost_eq(lumi.sphere.altitude(lumi.global_position), 0.0, 0.3, "and stands on the slope")


## Lumi stranded on an islet gets the sled under him. He is on foot there, and it was put as deep as
## under a rider: 0.55 m down in the ground.
func test_brought_to_an_islet_it_stands_on_the_ground() -> void:
	var sites: OrbitSites = _call.sites
	sites.sm = autofree(SiteManager.new())
	sites.so.globe = autofree(OrbitPlanet.new())
	sites.so.globe.field = _field
	var water: PackedByteArray = _field.hex_water.duplicate()
	for c: int in _grid.neighbors(_field.hex_at_exact(_fr.origin)):
		_field.hex_water[c] = 1
	var moved: bool = sites.unstrand()
	_field.hex_water = water
	assert_true(moved, "(set-up) it is brought to him")
	assert_almost_eq(_sled.global_position.distance_to(_fr.origin), 0.0, 0.05, "on the ground under his feet")


## The sled is left on the ground under a heap and comes out of it at its next look round, with Lumi
## facing each way: the free spot it took lay in a direction of its own.
func test_off_on_a_low_heap_the_sled_comes_out_on_his_side() -> void:
	_on_foot(_terrain.height)
	_block(Vector3(0, 0.1, 0), Vector3(4, 0.8, 4), PhysLayers.MOUND | PhysLayers.PROP)  # 0.5 m high
	await wait_physics_frames(2)
	var lumi: Patch = _world.patch
	for k: int in 4:
		lumi.global_transform = Transform3D(_fr.basis, _fr * Vector3(0, 0.5 + HoverSled.RIDE_LIFT, 0)).rotated_local(Vector3.UP, PI * 0.5 * k)
		_sled.mount()
		_sled.dismount()
		_sled._process(0.6)
		var at: Vector3 = _fr.affine_inverse() * _sled.global_position
		assert_gt(maxf(absf(at.x), absf(at.z)), 2.0, "(set-up) out of the heap")
		assert_true(_sled.takes_e(), "facing %d: E reaches it (%.1f m)" % [k * 90, _sled.global_position.distance_to(lumi.global_position)])


func test_a_sled_an_older_save_left_in_the_air_comes_down() -> void:
	_on_foot(_terrain.height)
	_block(Vector3(8, DECK - 0.6, 0), Vector3(6, 1.2, 6))
	await wait_physics_frames(2)
	_sled.global_transform = Transform3D(_fr.basis, _fr * Vector3(0, 4, 0))
	_sled._process(0.6)
	assert_almost_eq((_fr.affine_inverse() * _sled.global_position).y, 0.0, 0.1, "on the ground under it")
	_sled.global_transform = Transform3D(_fr.basis, _fr * Vector3(8, DECK, 0))
	_sled._process(0.6)
	assert_almost_eq((_fr.affine_inverse() * _sled.global_position).y, DECK, 0.05, "on a deck it stays")


## A drift like those round Rime's bases: a surface with nothing under it, 2.5 m high in the middle.
func _drift(x: float, z: float) -> float:
	return 2.5 * (1.0 - smoothstep(3.0, 10.0, Vector2(x, z).length()))


func _lay_drift() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: int in range(-11, 11):
		for z: int in range(-11, 11):
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				st.add_vertex(Vector3(x + o.x, _drift(x + o.x, z + o.y) + 0.1, z + o.y))
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.WORLD
	var cs := CollisionShape3D.new()
	cs.shape = st.commit().create_trimesh_shape()
	b.add_child(cs)
	_world.add_child(b)
	b.global_transform = _fr


## Metres of a place over the drift's own surface.
func _over_drift(p: Vector3) -> float:
	var at: Vector3 = _fr.affine_inverse() * p
	return at.y - _drift(at.x, at.z) - 0.1


## Rime's bases lie on snow of their own, which the look from the globe's ground up never saw: the sled
## came down inside the drift Lumi stood on, and one parked on a slope of it counted as buried.
func test_on_a_snow_drift_it_lands_on_the_snow_and_stays() -> void:
	PlanetCfg.use_planet("rime")
	assert_false(PlanetCfg.uses_towns("rime"), "(set-up) a planet whose bases have their own ground")
	_lay_drift()
	await wait_physics_frames(2)
	_on_foot(_terrain.height)
	for at: Vector3 in [Vector3(0, 2.6, 0), Vector3(6.5, _drift(6.5, 0) + 0.1, 0)]:
		_world.patch.global_position = _fr * at
		assert_true(_call._send(_fr * at, _fr.basis.z))
		assert_almost_eq(_over_drift(_call.landing().origin), 0.0, 0.15, "on the snow at %s" % at)
		assert_almost_eq(_call.landing().origin.distance_to(_fr * at), 0.0, 0.2, "where it was wanted")
		_fly()
		var there: Vector3 = _sled.global_position
		_sled._process(0.6)
		assert_almost_eq(_sled.global_position.distance_to(there), 0.0, 0.05, "and there it stays")
		_call._process(60.0)


func test_a_crate_in_the_snow_is_not_landed_on() -> void:
	PlanetCfg.use_planet("rime")
	_lay_drift()
	_block(Vector3(0, 2.6 + 0.4, 0), Vector3(1.4, 0.8, 1.4))
	await wait_physics_frames(2)
	assert_true(_call._send(_fr * Vector3(0, 2.6, 0), _fr.basis.z))
	var at: Vector3 = _fr.affine_inverse() * _call.landing().origin
	assert_almost_eq(_over_drift(_call.landing().origin), 0.0, 0.15, "on the snow beside it, not on it and not under the drift")
	assert_between(Vector2(at.x, at.z).length(), 1.0, 5.0)


func test_a_sled_whose_nose_touches_a_fence_stays_where_he_left_it() -> void:
	_on_foot(_terrain.height)
	_block(Vector3(0, 1, -0.95), Vector3(3, 2, 0.2))
	await wait_physics_frames(2)
	_world.patch.global_position = _fr * Vector3(2, 0, 0)
	for planet: String in ["verdance", "tidewell"]:
		PlanetCfg.use_planet(planet)
		_sled.global_transform = _fr
		for i: int in 3:
			_sled._process(0.6)
		assert_almost_eq(_sled.global_position.distance_to(_fr.origin), 0.0, 0.05, planet)


## Between the bases the pier he left it on gets its collider many frames after Continue.
func test_on_a_pier_between_bases_it_waits_until_the_pier_is_there() -> void:
	_on_foot(_terrain.height)
	var sites: OrbitSites = _call.sites
	_world.orbit = sites.so
	sites.so.sites = sites
	sites.so.globe = autofree(OrbitPlanet.new())
	sites.so.globe.grid = _grid
	sites.sm = autofree(SiteManager.new())
	var between: Pieces = autofree(Pieces.new())
	sites.outskirts = between
	var on_pier := Transform3D(_fr.basis, _fr * Vector3(0, 3, 0))
	_sled.global_transform = on_pier
	_sled._process(0.6)
	assert_almost_eq(_sled.global_position.distance_to(on_pier.origin), 0.0, 0.05, "nothing is built yet: it waits")
	between.settled = true
	_world.patch.global_position = _fr * Vector3(50, 0, 0)
	_sled._process(0.6)
	assert_almost_eq(_sled.global_position.distance_to(on_pier.origin), 0.0, 0.05, "colliders stand near Lumi only")
	_world.patch.global_position = _fr.origin
	_block(Vector3(0, 2, 0), Vector3(6, 2, 6))
	await wait_physics_frames(2)
	_sled._process(0.6)
	assert_almost_eq(_sled.global_position.distance_to(on_pier.origin), 0.0, 0.05, "on the pier")
	_world.get_child(-1).free()
	await wait_physics_frames(2)
	_sled._process(0.6)
	assert_almost_eq(_sled.global_position.distance_to(_fr.origin), 0.0, 0.1, "no pier there: down to the ground")


func test_on_a_low_roof_over_his_head_is_no_place() -> void:
	PlanetCfg.use_planet("tidewell")
	_block(Vector3(0, 0.65, 0), Vector3(3, 1.3, 3))
	await wait_physics_frames(2)
	assert_true(_call._send(_fr.origin, _fr.basis.z))
	var at: Vector3 = _fr.affine_inverse() * _call.landing().origin
	assert_almost_eq(_over_ground(_call.landing().origin), 0.0, 0.05, "on the ground beside it")
	assert_between(Vector2(at.x, at.z).length(), 1.5, 5.0)


## With a roof over it the inside of a drift looked like a room.
func test_inside_a_drift_under_a_roof_is_no_place() -> void:
	PlanetCfg.use_planet("rime")
	_lay_drift()
	_block(Vector3(0, 6, 0), Vector3(30, 0.4, 30))
	await wait_physics_frames(2)
	assert_true(_call._send(_fr.origin, _fr.basis.z))  # asked for 2.6 m under the snow
	assert_almost_eq(_over_drift(_call.landing().origin), 0.0, 0.15, "on the snow")
	assert_true(_call._send(_fr * Vector3(0, 2.6, 0), _fr.basis.z))
	assert_almost_eq(_call.landing().origin.distance_to(_fr * Vector3(0, 2.6, 0)), 0.0, 0.2, "on top of it, under the roof, is one")


## The rescue from a pocket asked for open ground on the globe, and that is under a high deck too.
func test_the_rescue_does_not_put_him_under_the_deck_he_was_on() -> void:
	PlanetCfg.use_planet("tidewell")
	_on_foot(_terrain.height)
	_block(Vector3(0, 2.35, 0), Vector3(14, 0.3, 14))
	await wait_physics_frames(2)
	_world.patch.global_transform = Transform3D(_fr.basis, _fr * Vector3(0, 2.5, 0))
	_world.patch._rescue()
	var at: Vector3 = _fr.affine_inverse() * _world.patch.global_position
	assert_gt(maxf(absf(at.x), absf(at.z)), 6.9, "in the open, not under the boards")


func test_the_rescue_under_a_roof_stays_near() -> void:
	PlanetCfg.use_planet("tidewell")
	_on_foot(_terrain.height)
	_block(Vector3(0, 5, 0), Vector3(40, 0.4, 40))
	for x: float in [-1.0, 1.0]:
		_block(Vector3(1.4 * x, 1, 0), Vector3(0.3, 2, 3.1))
		_block(Vector3(0, 1, 1.4 * x), Vector3(3.1, 2, 0.3))
	await wait_physics_frames(2)
	_world.patch._rescue()
	var at: Vector3 = _fr.affine_inverse() * _world.patch.global_position
	assert_between(Vector2(at.x, at.z).length(), 1.5, 6.0, "out of the pen, still in the hall")
