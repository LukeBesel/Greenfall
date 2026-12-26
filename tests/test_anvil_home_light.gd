extends GutTest
## The home light (planet/planets/anvil/home_light.gd): the ground its yard takes, the order of the work,
## what a save keeps, its numbers and its words. The whole chapter is played by
## tools/anvil_chapters_preview.gd (--anvil-chapter=cast).

const HomeLight := preload("res://planet/planets/anvil/home_light.gd")
const Words := preload("res://planet/planets/anvil/light_words.gd")
const Trail := preload("res://planet/planets/anvil/foundry_trail.gd")
const Seat := preload("res://planet/planets/anvil/machine_seat.gd")


## The card stands where the test puts it.
class OnStep extends Trail:
	var def: Dictionary = {}

	func _process(_delta: float) -> void:
		pass

	func step_of(_trail: String) -> Dictionary:
		return def


## The world's own screens: the pause menu, the map.
class Screens extends SliceOrbit:
	var up := false

	func any_screen_open() -> bool:
		return up

	func set_input(_on: bool) -> void:
		pass


class World extends Node3D:
	var patch: Patch
	var orbit: SliceOrbit
	var launching := false


const R: float = 1000.0

var _old: Array
var cfg: Dictionary


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	cfg = JSON.parse_string(FileAccess.get_file_as_string(HomeLight.CONFIG))


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _steps() -> Array:
	var route: Array = PlanetFiles.read("anvil", "route.json")["objectives"]
	return route.filter(func(d: Dictionary) -> bool: return str(d.get("trail")) == "cast")


func _light() -> HomeLight:
	var trail := OnStep.new()
	add_child_autofree(trail)
	trail.seat = Seat.new()
	trail.add_child(trail.seat)
	var home := HomeLight.new()
	trail.add_child(home)
	home.set_process(false)  # in the tree: going in switches it on again
	home.setup(trail)
	return home


func _on(home: HomeLight, part: String) -> void:
	(home.trail as OnStep).def = _steps().filter(func(d: Dictionary) -> bool: return str(d["part"]) == part)[0]


## The yard on top of a bare ball, with the places where E is pressed, and Lumi `away` metres from its middle.
func _yard(home: HomeLight, away: float) -> World:
	var world := World.new()
	add_child_autofree(world)
	world.orbit = autofree(Screens.new())
	var ball := SphereSurface.new(R)
	var cam := SphereCam.new()
	cam.surface = ball
	world.add_child(cam)
	cam.process_mode = Node.PROCESS_MODE_DISABLED
	world.orbit.cam = cam
	world.patch = Patch.new()
	world.patch.input = PlayerInput.new()
	world.patch.enable_sphere(ball, cam)
	world.add_child(world.patch)
	world.patch.process_mode = Node.PROCESS_MODE_DISABLED
	world.patch.global_position = Vector3(away, sqrt(R * R - away * away), 0.0)
	home.trail.world = world
	home.yard = Node3D.new()
	world.add_child(home.yard)
	home.yard.position = Vector3(0.0, R, 0.0)
	for key: String in cfg["stand"]:
		var at := Node3D.new()
		home.yard.add_child(at)
		at.position = Vector3(float(cfg["stand"][key][0]), 0.0, float(cfg["stand"][key][1]))
		home._anchors[key] = at
	return world


# --- The ground ----------------------------------------------------------------------------------

func _globe() -> Dictionary:
	var grid := SphereGrid.for_freq(64, 10.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	var site: Dictionary = terrain.reserve_site(100, OrbitPlanet.HUB_SITE_M, OrbitPlanet.SITE_BLEND_M)
	return {"grid": grid, "terrain": terrain, "cells": cells, "pad": site["transform"]}


func _pick(g: Dictionary, taken := PackedVector3Array(), lumi := Vector3.INF) -> Dictionary:
	return HomeLight.pick_ground(g["pad"], g["terrain"], g["grid"], g["cells"], taken, cfg["place"], lumi)


func test_the_yard_stands_level_outside_the_base() -> void:
	var g: Dictionary = _globe()
	var spot: Dictionary = _pick(g)
	assert_false(spot.is_empty(), "there is room round a base")
	assert_lt(float(spot["uneven"]), 0.5)
	var xf: Transform3D = spot["xf"]
	var pad: Transform3D = g["pad"]
	for x: float in [-22.0, 0.0, 22.0]:
		for z: float in [-15.0, 15.0]:
			var q: Vector3 = pad.affine_inverse() * (xf * Vector3(x, 0, z))
			assert_gt(Vector2(q.x, q.z).length(), 47.0, "clear of the base's own 46 m")
	assert_gt((pad.origin - xf.origin).normalized().dot(xf.basis.z), 0.95, "its open side looks at the base")
	assert_almost_eq(xf.basis.determinant(), 1.0, 0.001)


func test_the_yard_keeps_off_gates_water_and_lumi() -> void:
	var g: Dictionary = _globe()
	var first: Transform3D = _pick(g)["xf"]
	var next: Transform3D = _pick(g, PackedVector3Array([first.origin]))["xf"]
	var q: Vector3 = next.affine_inverse() * first.origin
	assert_true(absf(q.x) > HomeLight.HALF.x or absf(q.z) > HomeLight.HALF.y, "a gate stays free")
	var away: Transform3D = _pick(g, PackedVector3Array(), first.origin)["xf"]
	assert_gt(away.origin.distance_to(first.origin), float(cfg["place"]["apart_m"]) - 0.1, "not on top of Lumi")
	(g["cells"] as SphereCells).state.fill(OrbitPlanet.WATER)
	assert_true(_pick(g).is_empty(), "never on water")


func test_the_place_survives_a_save() -> void:
	var g: Dictionary = _globe()
	var xf: Transform3D = _pick(g)["xf"]
	var home: HomeLight = _light()
	home._state["at"] = JSON.parse_string(JSON.stringify([xf.origin.x, xf.origin.y, xf.origin.z,
			xf.basis.z.x, xf.basis.z.y, xf.basis.z.z, xf.basis.y.x, xf.basis.y.y, xf.basis.y.z]))
	assert_lt(home.place().origin.distance_to(xf.origin), 0.01)
	assert_gt(home.place().basis.x.dot(xf.basis.x), 0.9999)


# --- The order of the work ----------------------------------------------------------------------------

func test_a_ring_goes_round_the_machines() -> void:
	var home: HomeLight = _light()
	home.yard = Node3D.new()
	add_child_autofree(home.yard)
	for part: String in HomeLight.PARTS:
		_on(home, part)
		var key: String = str(home._step()["key"])
		var seen: Array[String] = []
		for n: int in 3:
			GameState.stats[key] = n
			seen.append(home._thing())
		assert_eq(seen, ["crane", "furnace", "ladle"] as Array[String], part)
		if (cfg["rings"][part] as Dictionary).has("cool"):
			home._state["poured"] = true
			assert_eq(home._thing(), "vents", "Rime's ring is cooled before it is lifted")
			home._state["poured"] = false
		GameState.stats[key] = 3
		assert_eq(home._thing(), "mould", "the mould is opened by hand")
		assert_eq(home._job_kind(), "")
		home._state["open"] = true
		assert_eq(home._thing(), "crane")
		assert_eq(home._job_kind(), "lift")
		home._state["open"] = false


func test_the_lamp_comes_before_the_switch() -> void:
	var home: HomeLight = _light()
	home.yard = Node3D.new()
	add_child_autofree(home.yard)
	_on(home, "on")
	assert_eq(home._thing(), "crane")
	home._state["lamp"] = true
	assert_eq(home._thing(), "switch")


func test_covers_of_a_save_that_is_past_them() -> void:
	assert_eq(_light()._state["covers"], "000")
	GameState.stats["anvil_light_open"] = 3.0
	assert_eq(_light()._state["covers"], "111")


# --- On and off the machines -----------------------------------------------------------------------------

## The crane sets down the last metre by itself, the ladle runs out: he may have stepped off and walked away. He was
## pulled back to the machine from there.
func test_a_machine_that_ends_by_itself_leaves_him_where_he_is() -> void:
	var home: HomeLight = _light()
	var world: World = _yard(home, 90.0)
	_on(home, "copper")
	home.cfg["after_s"] = 0.05
	home._begun = "copper:pour"
	var at: Vector3 = world.patch.global_position
	home._on_finished()
	assert_true(home.busy)
	await wait_seconds(0.3)
	assert_false(home.busy)
	assert_eq(int(GameState.stats["anvil_light_r1"]), 3, "it counts all the same")
	assert_lt(world.patch.global_position.distance_to(at), 0.01, "he stands where he went")


## The rocket can be sent off from the map. A save made after that still had him at the machine, and a load pulled him
## to the yard as soon as he came within 900 m of it.
func test_the_rocket_takes_him_off_a_machine_for_good() -> void:
	var home: HomeLight = _light()
	home._state["sat"] = true
	home._keep()
	home.trail.seat.left.emit()  # machine_seat.gd stand(), as he goes aboard
	assert_false(bool(GameState.flags[HomeLight.STATE]["sat"]))


func test_a_load_puts_him_beside_his_machine_only_if_he_is_there() -> void:
	for away: float in [10.0, 700.0]:
		var home: HomeLight = _light()
		var world: World = _yard(home, away)
		_on(home, "copper")
		GameState.stats["anvil_light_r1"] = 1  # the furnace is next
		home._state["sat"] = true
		var at: Vector3 = world.patch.global_position
		home.call("_beside_the_machine")
		assert_false(bool(home._state["sat"]))
		if away < 100.0:
			assert_lt(world.patch.global_position.distance_to(home._at("furnace")), 3.0, "beside the furnace")
		else:
			assert_lt(world.patch.global_position.distance_to(at), 0.01, "he stays where he was saved")


## Esc or the map just after the switch: the last film ran out behind it, and the step was done.
func test_the_last_film_waits_for_a_free_picture() -> void:
	var home: HomeLight = _light()
	var world: World = _yard(home, 10.0)
	home.mast = home.props.call("mast")
	home.yard.add_child(home.mast)
	home.props.call("set_switch", home.mast, 0.0)
	var off: float = (home.mast.get_node("Switch") as Node3D).rotation.x
	(world.orbit as Screens).up = true
	home._throw_switch()
	await wait_seconds(1.3)
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0, "not behind a screen")
	assert_true(home.busy, "it is still to come")
	world.launching = true  # on the map he chose another base
	(world.orbit as Screens).up = false
	await wait_seconds(0.2)
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0, "nor in the rocket")
	assert_false(home.busy)
	assert_almost_eq((home.mast.get_node("Switch") as Node3D).rotation.x, off, 0.001, "the switch waits for him")
	assert_eq(int(GameState.stats.get("anvil_light_lit", 0)), 0)


func test_a_skipped_film_leaves_the_five_rings_alike() -> void:
	var home: HomeLight = _light()
	_yard(home, 10.0)
	home.mast = home.props.call("mast")
	home.yard.add_child(home.mast)
	for part: String in HomeLight.PARTS:
		var ring: Node3D = home.props.call("ring", part)
		home.yard.add_child(ring)
		home.rings.append(ring)
	home._build_light()
	home.glow_ring(4, 1.0, 0.4)  # it warms up in the film
	home.light_up(1.0)           # Esc: the light as it stays
	await wait_seconds(0.7)
	assert_almost_eq(home._ring_k[4], home._ring_k[0], 0.001)


# --- The last shot --------------------------------------------------------------------------------

const LightScene := preload("res://planet/planets/anvil/light_scene.gd")
const FORGE_LAYER := 1 << 19


func test_lamp_stays_visible_from_ten_points_at_every_base_level() -> void:
	var g := _globe()
	var yard: Transform3D = _pick(g)["xf"]
	var hub := HubPlan.entry("anvil", HomeLight.SITE)
	assert_eq(hub["id"], "the_pour")
	var lens: Vector3 = yard * LightScene.LENS
	for level: int in range(1, 6):
		var pad := Node3D.new()
		add_child(pad)
		pad.global_transform = g["pad"]
		var opts := {"hub_index": HomeLight.SITE, "hub": hub}
		var forge := AnvilSites.build(pad, str(hub["prefab"]), level, float(level - 1) / 4.0, opts)
		var boxes := LightScene._obstacles(pad, yard)
		assert_false(boxes.is_empty(), "include the visible forge at level %d" % level)
		var path := LightScene._pullback(yard, g["terrain"], boxes)
		assert_eq(path.size(), 2)
		if path.is_empty():
			pad.free()
			return
		assert_gt(path[0].distance_to(path[1]), 45.0, "room for the full pullback")
		# Verify against actual triangle collision, independent of the camera's boxes.
		var body := SitePrefab.collision_for(forge, pad, {}, true)
		body.collision_layer = FORGE_LAYER
		await wait_physics_frames(2)
		var space := pad.get_world_3d().direct_space_state
		var stove := forge.global_transform * Vector3(-24, 12, -23)
		var across := forge.global_basis.x * 8.0
		var control := PhysicsRayQueryParameters3D.create(stove - across, stove + across, FORGE_LAYER)
		assert_false(space.intersect_ray(control).is_empty(), "a control ray crosses the first stove")
		for i: int in 10:
			var k := (1.0 - cos(PI * i / 9.0)) * 0.5  # the camera's sine easing
			var here := path[0].lerp(path[1], k)
			var aim := LightScene._aim(path[0]).lerp(LightScene._aim(path[1]), k)
			var ray := PhysicsRayQueryParameters3D.create(yard * here, lens, FORGE_LAYER)
			assert_true(space.intersect_ray(ray).is_empty(), "level %d, frame %d" % [level, i])
			assert_lt((aim - here).angle_to(LightScene.LENS - here), deg_to_rad(8.0))
		pad.free()


func test_a_visible_pipe_with_no_collision_turns_the_whole_move() -> void:
	var g := _globe()
	var yard: Transform3D = _pick(g)["xf"]
	var open := LightScene._pullback(yard, g["terrain"], [])
	assert_eq(open.size(), 2)
	if open.is_empty():
		return
	var root := Node3D.new()
	add_child_autofree(root)
	root.global_transform = yard
	var pipe := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(3, 30, 3)
	pipe.mesh = shape
	root.add_child(pipe)
	pipe.position = LightScene.LENS.lerp(open[0], 0.6)
	var boxes := LightScene._obstacles(root, yard)
	assert_false(LightScene._clear(yard, g["terrain"], boxes, open[0], open[1]))
	var plan := LightScene._pullback(yard, g["terrain"], boxes)
	assert_eq(plan.size(), 2)
	if not plan.is_empty():
		assert_true(LightScene._clear(yard, g["terrain"], boxes, plan[0], plan[1]))
		assert_ne(plan[0], open[0])
	pipe.hide()
	assert_true(LightScene._obstacles(root, yard).is_empty())


func test_darker_film_sky_leaves_the_clock_alone() -> void:
	var sky: SkyDirector = autofree(SkyDirector.new())
	var shot: LightScene = autofree(LightScene.new())
	var up := Vector3.BACK
	sky.spin = sky.phase_for(float(cfg["film"]["dusk"]), up)
	var before := sky.spin
	sky.frozen = true
	sky.night_dark = 0.32
	sky.film_sun = LightScene._dusk_offset(sky, up)
	var sun := SkyDirector.sphere_sun_dir(before + sky.film_sun)
	assert_lt(sun.dot(up), -0.24)
	assert_lt(sky.companion_dir(sun).dot(up), -0.24)
	shot._restore_sky(sky, false, 0.0, 0.15)
	assert_false(sky.frozen)
	assert_eq(sky.film_sun, 0.0)
	assert_eq(sky.night_dark, 0.15)
	assert_eq(sky.spin, before)


# --- Numbers and words ----------------------------------------------------------------------------------

func test_the_steps_count_what_the_yard_counts() -> void:
	var parts: Array = _steps().map(func(d: Dictionary) -> String: return str(d["part"]))
	assert_eq(parts, ["yard"] + Array(HomeLight.PARTS) + ["on"])
	for d: Dictionary in _steps():
		var i: int = HomeLight.PARTS.find(str(d["part"]))
		if i >= 0:
			assert_eq(str(d["key"]), "anvil_light_r%d" % (i + 1))
			assert_eq(int(d["target"]), 4)
	assert_eq(int(_steps()[0]["target"]), HomeLight.COVERS.size())


func test_every_ring_can_be_made() -> void:
	for part: String in HomeLight.PARTS:
		var ring: Dictionary = cfg["rings"][part]
		for sign_: String in ring["load"]["need"]:
			var there: int = (ring["load"]["crates"] as Array).filter(func(c: Dictionary) -> bool: return c["sign"] == sign_ and c["good"]).size()
			assert_gte(there, int(ring["load"]["need"][sign_]), "%s: enough %s" % [part, sign_])
		assert_lt(float(ring["heat"]["low"]), float(ring["heat"]["high"]))
		assert_true(Words.ANSWERS.has(part), "%s answers" % part)
	for key: String in cfg["stand"]:
		var at: Array = cfg["stand"][key]
		assert_true(absf(float(at[0])) < HomeLight.HALF.x and absf(float(at[1])) < HomeLight.HALF.y, key + " is in the yard")


func test_wren_says_nothing_twice() -> void:
	var said: String = ""
	for file: String in ["res://data/wren_lines.json", "res://data/planets/anvil/story.json", "res://data/planets/anvil/route.json"]:
		said += FileAccess.get_file_as_string(file).replace("’", "'")
	var lines: Array = Words.FILM.values() + [Words.OPENED]
	for metal: String in Words.ANSWERS:
		lines.append_array(Words.ANSWERS[metal])
	for line: String in lines:
		assert_false(said.contains(line), line)
		assert_false(line.contains("!") or line.contains("—") or line.contains("–"), line)
