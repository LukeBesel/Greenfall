extends GutTest
## The Low preset's contact shade (planet/ground_shade.gd) lies under what stands on the ground, only there.

const GroundShade := preload("res://planet/ground_shade.gd")


func test_only_things_on_the_ground_get_a_shade() -> void:
	var body: StaticBody3D = PropColliders.body(add_child_autofree(Node3D.new()))
	PropColliders.add_cyl(body, Vector3(3, 0, 1), 0.46, 0.55)  # a tub
	PropColliders.add_box(body, Transform3D(Basis(Vector3.UP, 0.6), Vector3(-4, 0.75, 2)), Vector3(1.9, 1.5, 4.0))  # a car
	PropColliders.add_box(body, Transform3D(Basis(), Vector3(0, 2.5, 0)), Vector3(3.6, 0.1, 1.6))  # a shelter's roof
	PropColliders.add_box(body, Transform3D(Basis(), Vector3(20, 4, 0)), Vector3(12, 8, 12))  # a building
	var shade: MultiMeshInstance3D = autofree(GroundShade.under([body], 0.04))
	assert_eq(shade.multimesh.instance_count, 2)
	# (The headless renderer keeps no instance data: ask for the spots themselves.)
	var tub: Array = GroundShade._spot(body.get_child(0), 0.04)
	assert_almost_eq((tub[0] as Transform3D).origin, Vector3(3, 0.04, 1), Vector3.ONE * 0.001)
	assert_eq((tub[1] as Color).a, 1.0, "a round tub has a round shade")
	var car: Array = GroundShade._spot(body.get_child(1), 0.04)
	assert_gt((car[0] as Transform3D).basis.z.length(), 4.0, "it reaches out from under the car")


func test_nothing_to_stand_on_the_ground_builds_nothing() -> void:
	var body: StaticBody3D = PropColliders.body(add_child_autofree(Node3D.new()))
	assert_null(GroundShade.under([body], 0.0))


func test_only_low_wants_it() -> void:
	var was: int = Settings.quality
	Settings.quality = Settings.Quality.LOW
	assert_true(GroundShade.wanted())
	Settings.quality = Settings.Quality.MEDIUM
	assert_false(GroundShade.wanted())
	Settings.quality = was


func test_the_shade_comes_and_goes_with_the_preset_in_play() -> void:
	var was: int = Settings.quality
	Settings.quality = Settings.Quality.HIGH
	var street: StreetFurniture = autofree(StreetFurniture.new())
	street._body = PropColliders.body(street)
	PropColliders.add_cyl(street._body, Vector3(3, 0, 1), 0.46, 0.55)
	Settings.changed.connect(street._on_settings)
	street._lay_shade()
	assert_null(street._shade, "High has its own contact shade")
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	assert_not_null(street._shade, "Low was picked: it comes")
	var first: MultiMeshInstance3D = street._shade
	Settings.changed.emit()
	assert_eq(street._shade, first, "another setting changed: it is left alone")
	Settings.quality = Settings.Quality.ULTRA
	Settings.changed.emit()
	assert_null(street._shade, "Low was left: it goes")
	Settings.quality = was
	Settings.changed.emit()
