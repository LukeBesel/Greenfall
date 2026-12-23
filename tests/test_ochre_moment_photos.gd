extends GutTest
## Sam's photographs (planet/planets/ochre/moments/ochre_moment_photos.gd) on a small globe without the
## planet: which base is next, what is saved, and that things can be built and taken down again and again.

const Photos: GDScript = preload("res://planet/planets/ochre/moments/ochre_moment_photos.gd")
const Art: GDScript = preload("res://planet/planets/ochre/moments/ochre_moment_photos_art.gd")
const View: GDScript = preload("res://planet/planets/ochre/moments/ochre_moment_photos_view.gd")


class World extends Node3D:
	var interactables: Interactables


## The moment with its ground made flat and every base always standing.
class Here extends "res://planet/planets/ochre/moments/ochre_moment_photos.gd":
	func on_ground(x: float, z: float, yaw: float = 0.0, site: int = -1) -> Transform3D:
		var up: Vector3 = all.land.hub_dirs[base() if site < 0 else site]
		var f: Basis = SphereGrid.frame(up)
		return Transform3D(f * Basis(Vector3.UP, yaw), up * all.land.terrain.R + f * Vector3(x, 0, z))

	func site_xf(site: int = -1) -> Transform3D:
		return on_ground(0, 0, 0, site)

	func _stands(_i: int) -> bool:
		return true


var world: World
var all: OchreMoments
var m: OchreMoment
var lumi: Node3D
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	lumi = Node3D.new()
	world.add_child(lumi)
	var grid := SphereGrid.for_freq(40, 20.0)
	var land := OchreHinter.new()
	land.terrain = SphereTerrain.new(grid)
	land.focus = lumi
	for i: int in 8:
		land.hub_dirs.append(Vector3(sin(i * 0.7), cos(i * 0.7), 0.2 * (i % 3)).normalized())
	world.add_child(land)
	land.set_process(false)
	all = OchreMoments.new()
	all.land = land
	all.world = world
	world.add_child(all)
	all.set_process(false)
	m = _fresh()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _fresh() -> OchreMoment:
	var n := Here.new()
	n.id = "photos"
	n.all = all
	all.add_child(n)
	return n


func _stand_at(site: int) -> void:
	lumi.global_position = all.land.hub_dirs[site] * all.land.terrain.R
	m.clear()
	m.built = true
	m.build()


func test_the_box_comes_first() -> void:
	assert_eq(m.base(), 5)
	assert_eq(m._near(all.land.hub_dirs[1]), 5, "no camera stands before he has the pictures")
	_stand_at(5)
	assert_true(m.target() is Vector3)
	assert_true(m.wants_press())
	assert_eq(m.count(), 0)
	m._open_box()
	assert_ne(m.base(), 5, "the next place is at another base")
	assert_null(m.target(), "so the marker leads to the rocket")
	assert_eq(m.count(), 0, "taking the box is no part")


func test_e_at_the_box_turns_to_the_next_open_picture() -> void:
	_stand_at(5)
	m._open_box()
	var seen: Dictionary = {}
	for i: int in 6:
		seen[m.base()] = true
		m._open_box()
	assert_eq(seen.size(), 6)
	assert_false(seen.has(5))


func test_every_camera_counts_once_and_the_next_one_is_open() -> void:
	_stand_at(5)
	m._open_box()
	for k: int in 6:
		var site: int = m.base()
		assert_ne(site, 5)
		_stand_at(site)
		assert_true(m.target() is Vector3, "camera %d" % k)
		var i: int = Photos._shot_at(site)
		m._found(i)
		m._found(i)
		assert_eq(m.count(), k + 1)
	assert_true(m.is_done())
	assert_eq(m.base(), 5, "it ends at the truck stop")
	assert_null(m.target())


func test_another_base_on_the_way_is_as_good() -> void:
	_stand_at(5)
	m._open_box()
	var other: int = 7 if m.base() != 7 else 0
	m.state()["now"] = Photos._shot_at(other)
	assert_eq(m.base(), other)


func test_a_save_in_the_middle_comes_back() -> void:
	_stand_at(5)
	m._open_box()
	var first: int = m.base()
	_stand_at(first)
	m._found(Photos._shot_at(first))
	var next: int = m.base()
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	m.queue_free()
	m = _fresh()
	assert_eq(m.count(), 1)
	assert_true(m._has_box())
	assert_eq(m.base(), next)
	_stand_at(5)
	assert_not_null(m.get_node_or_null("Pictures"), "the found pair hangs")


func test_build_clear_build() -> void:
	m.finish_all()
	for site: int in [5, 0, 5, 7]:
		_stand_at(site)
		assert_eq(world.interactables.count(), 1, "one place to press E")
		m.clear()
		assert_eq(world.interactables.count(), 0)
	await wait_physics_frames(2)
	assert_eq(m.get_child_count(), 0)


func test_the_old_picture_lies_exactly_on_the_view() -> void:
	for screen: Vector2 in [Vector2(1280, 720), Vector2(1720, 720), Vector2(1280, 960), Vector2(853, 480)]:
		var r: Rect2 = View.layout(screen)[0]
		assert_almost_eq(r.get_center(), screen * 0.5, Vector2(0.01, 0.01))
		assert_true(Rect2(Vector2.ZERO, screen).encloses(r))
		var whole: float = tan(deg_to_rad(View.screen_fov(44.0, screen)) * 0.5)
		assert_almost_eq(whole * r.size.y / screen.y, tan(deg_to_rad(22.0)), 0.0001)


func test_there_is_a_drawing_of_each() -> void:
	for s: Dictionary in Photos.SHOTS:
		var img: Image = Art.picture(str(s["kind"]))
		assert_eq(img.get_size(), Art.SIZE)
		assert_ne(img.get_data(), Art.picture(str(s["kind"]), false).get_data())
