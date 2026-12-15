extends GutTest
## The card and the service lane follow the same short arc on a round world.

var _r: float


func before_each() -> void:
	_r = JunkCube.planet_radius


func after_each() -> void:
	JunkCube.planet_radius = _r


func test_distance_to_other_towns_includes_the_far_hemisphere() -> void:
	JunkCube.planet_radius = 1840.0
	var a := Vector3.RIGHT * 1843.0
	for angle: float in [0.0, 0.05, 1.0, 1.7, 2.4, PI]:
		var b := Vector3.RIGHT.rotated(Vector3.UP, angle) * 1841.0
		assert_almost_eq(OrbitUp.ground_dist(a, b), angle * 1840.0, 0.002)
		assert_almost_eq(OrbitUp.ground_dist(b, a), angle * 1840.0, 0.002)
	JunkCube.planet_radius = 0.0
	assert_eq(OrbitUp.ground_dist(Vector3(3, 6, 4), Vector3.ZERO), 5.0)


func test_lane_has_ends_and_allows_loose_pickups_near_the_pads() -> void:
	var t := SphereTerrain.new(SphereGrid.for_freq(16))
	var a := Vector3.RIGHT
	var b := Vector3.BACK
	var middle := (a + b).normalized()
	assert_false(t.on_service_road(middle))
	t.service_road(a, b, 6.0, 34.0)
	assert_false(t.on_service_road(a))
	assert_false(t.on_service_road(b))
	assert_true(t.on_service_road(middle))
	assert_false(t.on_service_road(-middle))
	assert_true(t.on_service_road(middle * t.R + Vector3.UP * 5.0))
	assert_false(t.on_service_road(middle * t.R + Vector3.UP * 8.0))
	assert_true(t.on_service_road(middle * t.R + Vector3.UP * 8.0, 3.0))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/sphere/sphere_ground.gdshader")
	t.bind_service_road(mat)
	var lane: Vector4 = mat.get_shader_parameter("service_lane")
	var span: Vector4 = mat.get_shader_parameter("service_span")
	assert_almost_eq(lane.w, t.R, 0.01)
	assert_true(Vector3(span.x, span.y, span.z).is_equal_approx(middle))
	assert_almost_eq(span.w, cos(PI / 4.0 - 34.0 / t.R), 0.0001)
	t.service_road(a, a, 6.0, 34.0)
	assert_false(t.on_service_road(middle))
	t.service_road(a, -a, 6.0, 34.0)
	assert_false(t.on_service_road(middle))
