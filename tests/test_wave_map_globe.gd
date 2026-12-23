extends GutTest
## The globe map on its own: opening it leaves Lumi where he stands, a base's picture follows its
## state, and the names keep clear of each other with their second line.

const R: float = 1840.0
const DECK: float = 4.0  # m over the ground, more than a floor he could step on to


func _solid(size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	add_child_autofree(b)
	b.global_position = at


## Lumi on the round ground, with a raised floor over it and a wall close in front of him up there,
## so that the map has to float on another side of him. `size` and `middle` (m over the floor) make
## it a beam he can run under.
func _lumi_before_a_wall(size := Vector3(6, 5, 0.4), middle: float = 2.5) -> Patch:
	var lumi := Patch.new()
	var inp := FeelProbe.FeelInput.new()
	inp.world_space = true
	lumi.input = inp
	lumi.enable_sphere(SphereSurface.new(R), null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)
	_solid(Vector3(14, 1, 14), Vector3.UP * (R + DECK - 0.5))
	_solid(size, Vector3(0, R + DECK + middle, -1.25))
	for k: int in 4:
		await get_tree().physics_frame
	lumi.place_on_sphere(Vector3.UP * (R + DECK), Vector3.FORWARD, true)
	assert_almost_eq(lumi.sphere.altitude(lumi.global_position), DECK, 0.1, "he stands on the raised floor")
	return lumi


func _pick_side(lumi: Patch) -> void:
	var g: GlobeView = autofree(GlobeView.new())
	g.holder = lumi
	g._pick_hand_side()
	assert_ne(g._hand_turn_deg, 0.0, "the wall is in the way of the map in front of him")
	assert_lt(lumi.forward().angle_to(g._hand_fwd), 0.05, "he faces the side the map is on")


func test_opening_the_map_on_a_raised_floor_leaves_lumi_on_it() -> void:
	var lumi: Patch = await _lumi_before_a_wall()
	_pick_side(lumi)
	assert_almost_eq(lumi.sphere.altitude(lumi.global_position), DECK, 0.1, "and still does with the map up")


func test_opening_the_map_in_a_jump_does_not_put_lumi_on_the_ground() -> void:
	var lumi: Patch = await _lumi_before_a_wall()
	lumi.global_position += Vector3.UP * 0.8
	_pick_side(lumi)
	assert_almost_eq(lumi.sphere.altitude(lumi.global_position), DECK + 0.8, 0.1, "the jump goes on")


## A beam at the height of the map, so nothing but the map itself could stop his run.
func test_opening_the_map_on_the_run_keeps_lumi_turned_to_it() -> void:
	var lumi: Patch = await _lumi_before_a_wall(Vector3(6, 1.2, 0.4), 2.1)
	lumi.sphere_motor.hv = lumi.forward() * 6.0
	_pick_side(lumi)
	var to_map := lumi.forward()
	for k: int in 30:
		await get_tree().physics_frame
	assert_lt(lumi.forward().angle_to(to_map), 0.1, "he still faces the map, not the way he ran")
	assert_almost_eq(lumi.sphere.altitude(lumi.global_position), DECK, 0.1, "on the raised floor")


## Only the bases of the main route have a row in the list. The others have their picture on the globe.
func test_the_picture_of_a_side_town_follows_its_state() -> void:
	var town := {"name": "Side", "ok": 0, "n": 4, "kind": "awake", "here": true}
	var g := GlobeView.new()
	g.planet = PlanetData.new()
	g.areas_fn = func() -> Array: return [{"name": "Main", "ok": 1, "n": 6, "kind": "home", "here": false}]
	g.survey_fn = func() -> Dictionary: return {"counts": Vector2i(1, 10), "local": town, "side_areas": [town]}
	g.hub_dirs = func() -> Array: return [Vector3.UP, Vector3.RIGHT]
	g.hub_names = func() -> Array: return ["Main", "Side"]
	g.pod_dir = func() -> Vector3: return Vector3.BACK
	add_child_autofree(g)
	g._refresh_text()
	g._here_pin(Vector3.UP)
	for step: Array in [[0, "dirty"], [2, "progress"], [4, "sprout"]]:
		town["ok"] = step[0]
		g._refresh_text()
		var glyph := g._glyphs.get_child(1) as Sprite3D
		assert_same(glyph.texture, MapGlyphs.texture(str(step[1])), "%d of 4 hexes clean: %s" % step)
	await get_tree().process_frame  # the rows and pictures it replaced


## Near the end of a planet the hexes left stand under each base's name.
func test_the_box_of_a_name_with_a_second_line() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.position = Vector3(0, 0, 5)
	var one := Label3D.new()
	var two := Label3D.new()
	for l: Label3D in [one, two]:
		autofree(l)
		l.font_size = 30
		l.pixel_size = 0.01
	one.text = "12 hexes left"
	two.text = "Side\n12 hexes left"
	var a := GlobeView.name_box(cam, Vector3.ZERO, one).grow(-4.0)  # without its margin
	var b := GlobeView.name_box(cam, Vector3.ZERO, two).grow(-4.0)
	assert_almost_eq(b.size.x, a.size.x, 0.01, "as wide as the longer line, not both in a row: names beside it went away for nothing")
	assert_almost_eq(b.size.y, a.size.y * 2.0, 0.01, "as high as both lines: a name could lie over the second one")


## A Chinese or Japanese character is as wide as it is high.
func test_the_box_of_a_chinese_or_japanese_name() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.position = Vector3(0, 0, 5)
	var l: Label3D = autofree(Label3D.new())
	l.font_size = 30
	l.pixel_size = 0.01
	l.text = "Side"
	var latin := GlobeView.name_box(cam, Vector3.ZERO, l).grow(-4.0)
	var line_height := latin.size.y / 1.25  # the size of the font on the screen
	assert_almost_eq(latin.size.x, line_height * 4.0 * 0.56, 0.01, "four Latin letters, as before")
	for four: String in ["中文名字", "カタカナ", "ひらがな"]:
		l.text = four
		assert_almost_eq(GlobeView.name_box(cam, Vector3.ZERO, l).grow(-4.0).size.x, line_height * 4.0, 0.01, "%s: four square characters" % four)
	l.text = "Side\n中文名字"
	assert_almost_eq(GlobeView.name_box(cam, Vector3.ZERO, l).grow(-4.0).size.x, line_height * 4.0, 0.01, "the wider line counts, with as many characters")
