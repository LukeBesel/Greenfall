extends GutTest
## Fewer triangles on Low (docs/PERFORMANCE.md "Triangles on Low"): parked vehicles from a lighter
## model past 42 m, street furniture in
## squares the camera can leave behind, far junk with fewer triangles. Medium, High and Ultra keep what they had.

const Parked := preload("res://planet/street_vehicles.gd")

var _was: int = 0


func before_each() -> void:
	_was = Settings.quality


func after_each() -> void:
	Settings.quality = _was


func _tris(m: Mesh) -> int:
	@warning_ignore("integer_division")
	return m.get_faces().size() / 3


## A row of cars along X, every 10 m from 0: saloon, hatchback, van in turn.
func _park(n: int) -> Array:
	var town := Node3D.new()
	add_child_autofree(town)
	var parked := Parked.new()
	for i: int in n:
		var at := Transform3D(Basis.IDENTITY, Vector3(i * 10.0, 0, 0))
		parked.cars.append({"kind": i % 3, "key": Vector2i.ZERO, "paint": Color.RED, "upright": at, "wreck": at, "stripped": i == 1})
	parked.build(town, 136.0)
	return [town, parked]


func _shown(town: Node3D, batch: String) -> int:
	var g := town.get_node_or_null(batch) as MultiMeshInstance3D
	if g == null:
		return 0
	return g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count


func test_the_lighter_vehicle_keeps_its_shape() -> void:
	for kind: int in 3:
		var full: ArrayMesh = Parked._model(kind)
		var far: ArrayMesh = Parked._model(kind + Parked.FAR_KIND)
		assert_lt(_tris(far), _tris(full) * 0.7, "kind %d is lighter" % kind)
		assert_gt(_tris(far), 300, "kind %d still has its shell, glass and lamps" % kind)
		var a: AABB = full.get_aabb()
		var b: AABB = far.get_aabb()
		assert_lt(a.position.distance_to(b.position), 0.05, "kind %d stands in the same place" % kind)
		assert_lt(a.end.distance_to(b.end), 0.05, "kind %d is the same size" % kind)
		assert_same(far.surface_get_material(0), full.surface_get_material(0))
	assert_lt(_tris(Parked._model(Parked.TYRE + Parked.FAR_KIND)), _tris(Parked._model(Parked.TYRE)) * 0.4)
	assert_almost_eq(Parked._model(Parked.TYRE + Parked.FAR_KIND).get_aabb().size.y, Parked._model(Parked.TYRE).get_aabb().size.y, 0.02, "a wheel as tall")
	assert_false(Parked._lite, "the next full model is built in full")


func test_only_trim_too_small_to_see_is_left_off() -> void:
	assert_true(Parked.too_small(Vector3(0.045, 0.04, 0.19)), "a door handle")
	assert_true(Parked.too_small(Vector3(0.018, 0.5, 0.019)), "a door's shut line")
	assert_false(Parked.too_small(Vector3(0.345, 0.12, 0.08)), "a tail lamp")
	assert_false(Parked.too_small(Vector3(0.079, 0.6, 0.079)), "a window pillar")
	# 6 cm at 42 m is under a pixel and a half of a 1080p picture drawn at 67%.
	assert_lt(Parked.FAR_THIN_M / Parked.FAR_M * 724.0 / (2.0 * tan(deg_to_rad(30.0))), 1.5)


func test_far_vehicles_move_to_the_lighter_batches_on_low() -> void:
	Settings.quality = Settings.Quality.LOW
	var made: Array = _park(9)  # 0 to 80 m
	var town: Node3D = made[0]
	var parked: RefCounted = made[1]
	assert_eq(_shown(town, "SaloonsFar"), 0, "all in full until the camera is known")
	assert_eq(_shown(town, "Saloons") + _shown(town, "Hatches") + _shown(town, "Vans"), 9)
	assert_true(parked.sort_far(Vector3.ZERO))
	# Cars at 50, 60, 70, 80 m are past FAR_M.
	assert_eq(_shown(town, "SaloonsFar") + _shown(town, "HatchesFar") + _shown(town, "VansFar"), 4)
	assert_eq(_shown(town, "Saloons") + _shown(town, "Hatches") + _shown(town, "Vans"), 5)
	# Every car keeps four wheels or four blocks, in one batch or the other.
	assert_eq(_shown(town, "Wheels") + _shown(town, "WheelsFar") + _shown(town, "Brakes") + _shown(town, "BrakesFar"), 36)
	assert_eq(_shown(town, "Brakes"), 4, "the stripped car at 10 m")
	for far: String in Parked.FAR_NAMES:
		var g := town.get_node_or_null(far) as MultiMeshInstance3D
		if g:
			assert_eq(g.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, far + " is past the sun's shadows on Low")
	assert_gt(Parked.FAR_M - Parked.FAR_BACK_M, 35.0, "nearer than this the sun's shadow of a car shows on Low")
	assert_false(parked.sort_far(Vector3.ZERO), "nothing moves while the camera stands")


func test_a_vehicle_does_not_flicker_at_the_edge() -> void:
	Settings.quality = Settings.Quality.LOW
	var made: Array = _park(1)
	var town: Node3D = made[0]
	var parked: RefCounted = made[1]
	parked.sort_far(Vector3(Parked.FAR_M + 1.0, 0, 0))
	assert_eq(_shown(town, "SaloonsFar"), 1)
	parked.sort_far(Vector3(Parked.FAR_M - 2.0, 0, 0))
	assert_eq(_shown(town, "SaloonsFar"), 1, "still the lighter one just inside")
	parked.sort_far(Vector3(Parked.FAR_M - Parked.FAR_BACK_M - 1.0, 0, 0))
	assert_eq(_shown(town, "SaloonsFar"), 0)
	assert_eq(_shown(town, "Saloons"), 1)


func test_other_presets_keep_full_vehicles_nearer_and_their_shadows() -> void:
	# Ultra draws every vehicle in full.
	Settings.quality = Settings.Quality.ULTRA
	var made: Array = _park(9)
	var town: Node3D = made[0]
	assert_null(town.get_node_or_null("SaloonsFar"))
	assert_null(town.get_node_or_null("VehicleDistance"))
	assert_eq(_shown(town, "Saloons") + _shown(town, "Hatches") + _shown(town, "Vans"), 9)
	assert_eq(_shown(town, "Wheels") + _shown(town, "Brakes"), 36)
	# High has the lighter ones past 80 m only, and they keep their shadows.
	assert_gt(Parked.FAR_HIGH_M, Parked.FAR_M)
	Settings.quality = Settings.Quality.HIGH
	made = _park(9)
	town = made[0]
	var parked: RefCounted = made[1]
	parked.watch(Vector3.ZERO)
	assert_eq(_shown(town, "SaloonsFar") + _shown(town, "HatchesFar") + _shown(town, "VansFar"), 0, "the last car is 80 m off")
	parked.watch(Vector3(-15, 0, 0))
	assert_eq(_shown(town, "SaloonsFar") + _shown(town, "HatchesFar") + _shown(town, "VansFar"), 2)
	assert_eq((town.get_node("SaloonsFar") as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	# The player picks Low, then Ultra, without a new town.
	Settings.quality = Settings.Quality.LOW
	parked.watch(Vector3.ZERO)
	assert_eq(_shown(town, "SaloonsFar") + _shown(town, "HatchesFar") + _shown(town, "VansFar"), 4)
	assert_eq((town.get_node("SaloonsFar") as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	Settings.quality = Settings.Quality.ULTRA
	parked.watch(Vector3.ZERO)
	assert_eq(_shown(town, "SaloonsFar") + _shown(town, "HatchesFar") + _shown(town, "VansFar") + _shown(town, "WheelsFar") + _shown(town, "BrakesFar"), 0)
	assert_eq(_shown(town, "Saloons") + _shown(town, "Hatches") + _shown(town, "Vans"), 9)


func test_street_furniture_squares_are_smaller_on_low_only() -> void:
	Settings.quality = Settings.Quality.LOW
	assert_eq(StreetFurniture.cell_m(), StreetFurniture.CELL_LOW)
	assert_eq(StreetFurniture.cell_m(true), StreetFurniture.CELL, "the boats stay as they were")
	for q: int in [Settings.Quality.MEDIUM, Settings.Quality.HIGH, Settings.Quality.ULTRA]:
		Settings.quality = q
		assert_eq(StreetFurniture.cell_m(), 144.0)
	Settings.quality = Settings.Quality.LOW
	var street := StreetFurniture.new()
	add_child_autofree(street)
	street.state = "broken"
	assert_ne(street._builder(Vector2(10, 10)), street._builder(Vector2(60, 10)), "50 m apart: two squares")
	assert_eq(street._builder(Vector2(10, 10)), street._builder(Vector2(40, 30)))


func test_the_other_presets_keep_their_junk() -> void:
	assert_eq(JunkLod.FAR_TRIS, [80, 120, 180, 240] as Array[int])
	assert_eq(JunkLod.NEAR_RADIUS.slice(1), [32.0, 32.0, 44.0] as Array[float])
	assert_eq(JunkLod.FAR_OFF_M.slice(1), [0.0, 0.0, 0.0] as Array[float], "Medium, High and Ultra keep their far shapes")


## Far junk was 680,000 of the 2.5 million triangles of a frame in the start yard on Low.
func test_far_junk_is_lighter_on_low_and_keeps_its_size() -> void:
	var looks: PackedStringArray = ["trashbag#2", "trashbag#3", "trashbag#4", "can_rusted#1", "dirty_football#0", "bleach_bottle#1"]
	for look: String in looks:
		Settings.quality = Settings.Quality.LOW
		var low: Mesh = JunkLooks.look_mesh(look, 1)
		var near: AABB = JunkLooks.look_mesh(look, 0).get_aabb()
		assert_between(_tris(low), JunkLod.LEAST_TRIS, 44, look)
		assert_not_null(low.surface_get_material(0), look)
		assert_lt(low.get_aabb().size.distance_to(near.size), maxf(near.size.length() * 0.25, 0.05), "%s is as big as close up" % look)
		Settings.quality = Settings.Quality.MEDIUM
		assert_gt(_tris(JunkLooks.look_mesh(look, 1)), _tris(low), "%s keeps more on Medium" % look)
	assert_same(JunkLod.far_for("trashbag", 1), JunkLod.far_mesh("trashbag", 120))


func test_a_lighter_mesh_stays_within_what_was_asked() -> void:
	var ball := SphereMesh.new()
	var full := ArrayMesh.new()
	full.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ball.get_mesh_arrays())
	assert_same(JunkLod.lighter(full, 0.0), full, "nothing asked, nothing done")
	var light: Mesh = JunkLod.lighter(full, 0.12)
	assert_lt(_tris(light), _tris(full))
	for v: Vector3 in light.get_faces():
		assert_almost_eq(v.length(), 0.5, 0.01)
		if v.length() < 0.49:
			return
