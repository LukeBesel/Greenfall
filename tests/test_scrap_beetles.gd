extends GutTest

const Beetles := preload("res://planet/sites/scrap_beetles.gd")
const TICK := 1.0 / 60.0
const CLEAN := 1

var _flags: Dictionary
var _parts: BigNum
var _cubes: BigNum


## The world the beetle asks about screens and titles.
class World extends Node3D:
	var hud: HUD
	var modal := false
	func any_modal_open() -> bool:
		return modal


class Hands extends InputSource:
	var scoop := false
	func scoop_held() -> bool:
		return scoop


func before_each() -> void:
	_flags = GameState.flags
	_parts = GameState.get_currency("parts")
	_cubes = GameState.get_currency("cubes")
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.currencies["parts"] = _parts
	GameState.currencies["cubes"] = _cubes


func test_beetle_reward_is_once_per_cell_even_on_continue() -> void:
	var flags := {}
	assert_false(Beetles.claim(flags, -1))
	assert_true(Beetles.claim(flags, 173))
	assert_false(Beetles.claim(flags, 173))
	var restored: Dictionary = JSON.parse_string(JSON.stringify(flags))
	assert_false(Beetles.claim(restored, 173))
	assert_true(Beetles.claim(restored, 174))


func test_toss_uses_local_up_and_aim_cone() -> void:
	var a := Vector3(1000, 0, 0)
	var b := Vector3(1000, 0, -12)
	assert_true(Beetles.in_reach(b - a, Vector3.FORWARD))
	assert_false(Beetles.in_reach(b - a, Vector3.BACK))
	assert_false(Beetles.in_reach((b - a) * 2, Vector3.FORWARD))
	assert_eq(Beetles.arc(a, b, Vector3.RIGHT, 0), a)
	assert_gt(Beetles.arc(a, b, Vector3.RIGHT, 0.5).x, a.x)
	assert_eq(Beetles.arc(a, b, Vector3.RIGHT, 1), b)


func test_clear_resets_inflight_tin_and_body() -> void:
	var bugs := Beetles.new()
	add_child_autofree(bugs)
	bugs.set_physics_process(false)
	bugs._model()
	assert_eq(bugs._legs.size(), 6)
	bugs._tin.show()
	bugs.cell = 3
	bugs.hits = 1
	bugs._flight = 0.3
	bugs._clear()
	assert_false(bugs._tin.visible)
	assert_false(bugs.visible)
	assert_eq(bugs.cell, -1)
	assert_eq(bugs.hits, 0)
	assert_lt(bugs._flight, 0.0)


func test_near_and_far_bodies_share_their_hinges_and_each_beetle_has_its_own_lamps() -> void:
	var glow: Array[Material] = []
	for k: int in 2:
		var bugs := Beetles.new()
		add_child_autofree(bugs)
		bugs.set_physics_process(false)
		bugs._model()
		assert_eq(bugs._feelers.size(), 2)
		var tris: Array[int] = [0, 0, 0]
		var from: Array[float] = [0.0, Beetles.num("mid_from_m"), Beetles.num("far_from_m"), 0.0]
		for joint: Node in bugs._rig.get_children():
			assert_eq(joint.get_child_count(), 3, "%s has a near, a middle and a far mesh" % joint.name)
			for level: int in 3:
				var seen: MeshInstance3D = joint.get_child(level)
				for i: int in seen.mesh.get_surface_count():
					tris[level] += seen.mesh.surface_get_array_index_len(i) / 3
				assert_eq(seen.visibility_range_begin, from[level])
				assert_eq(seen.visibility_range_end, from[level + 1])
		assert_lt(tris[0], 6000)
		assert_lt(tris[1], 2600)
		assert_lt(tris[2], 1250)
		var body: Node = bugs._rig.get_node("Body")
		assert_same((body.get_child(0) as MeshInstance3D).get_surface_override_material(1), bugs._eyes[0])
		assert_same((body.get_child(1) as MeshInstance3D).get_surface_override_material(1), bugs._eyes[0])
		assert_same((body.get_child(2) as MeshInstance3D).get_surface_override_material(1), bugs._eyes[0])
		glow.append(bugs._eyes[0])
		# Godot writes one shader per set of material settings: the beetle wears sets the game has.
		var had: Array = Economy.read_json("res://data/shader_preheat.json")["materials"].map(func(d: Dictionary) -> String: return var_to_str(_plain(d)))
		for seen: MeshInstance3D in bugs._rig.find_children("*", "MeshInstance3D", true, false):
			for i: int in seen.mesh.get_surface_count():
				var wears := var_to_str(_plain(ShaderPreheat.settings_of(seen.get_active_material(i))))
				assert_true(had.has(wears), "%s: a new shader for %s" % [seen.get_parent().name, wears])
	assert_not_same(glow[0], glow[1], "a warning flash is one beetle's own")


func _plain(d: Dictionary) -> Dictionary:
	var out := {}
	var keys := d.keys()
	keys.sort()
	for k: Variant in keys:
		out[str(k)] = int(d[k]) if not d[k] is String else d[k]
	return out


## Every mood, folding in and out, flat ground and rough: no shoe goes into the ground and one stands on it.
func test_shoes_stay_on_the_ground() -> void:
	for rough: float in [0.0, 1.2]:
		var bugs := _scene(11.0)
		var globe: OrbitPlanet = bugs.sites.so.globe
		globe.terrain.set_noise(rough, 0.05, rough, 0.1)
		bugs._stand_at(globe.terrain.ground(bugs.global_position.normalized()))
		var low := INF
		var high := -INF
		var steep := 0.0
		var bumped := 0
		bugs._size = 0.05
		for i: int in 1500:
			if i == 700:
				bugs.hits = 1
				bugs._recover = 0.32
			bugs._physics_process(TICK)
			if bugs.cell < 0:
				break
			var at: float = bugs.lowest_shoe()
			low = minf(low, at)
			high = maxf(high, at)
			bumped = maxi(bumped, bugs.bumps)
			steep = maxf(steep, (bugs._under as Array).max())
		gut.p("rough %.1f: lowest shoe %.1f to %.1f mm, ground under the shoes up to %.0f mm off the plane" % [rough, low * 1000.0, high * 1000.0, steep * 1000.0])
		assert_between(low, -0.002, 0.002)
		assert_between(high, -0.002, 0.002)
		assert_gt(bumped, 0, "the run holds a tell, a walk and a bump")


func test_only_dirty_open_country_can_spawn_a_beetle() -> void:
	var bugs := Beetles.new()
	add_child_autofree(bugs)
	bugs.set_physics_process(false)
	bugs.lumi = Patch.new()
	add_child_autofree(bugs.lumi)
	bugs.lumi.set_physics_process(false)
	bugs.sites = autofree(OrbitSites.new())
	bugs.sites.sm = autofree(SiteManager.new())
	bugs.sites.so = autofree(SliceOrbit.new())
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	bugs.sites.so.globe = globe
	globe.grid = SphereGrid.for_freq(16)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.terrain = SphereTerrain.new(globe.grid)
	var yard := globe.terrain.ground(globe.grid.centers[0])
	bugs.sites.sm.sites.append({"transform": Transform3D(Basis.IDENTITY, yard)})
	bugs.lumi.global_position = yard
	bugs._find()
	assert_eq(bugs.cell, -1, "never on a base")
	for i: int in range(0, globe.grid.cell_count(), 31):
		bugs.lumi.global_position = globe.terrain.ground(globe.grid.centers[i])
		bugs._find()
		if bugs.cell >= 0:
			break
	assert_gte(bugs.cell, 0, "at least one real survey cell qualifies")
	assert_gte(bugs.global_position.distance_to(yard), Beetles.num("yard_clear_m"))
	globe.cells.state.fill(1)
	if bugs.cell >= 0:
		bugs._clear()
	bugs._find()
	assert_eq(bugs.cell, -1, "restoration clears encounters")


# --- A beetle in a small dry world ------------------------------------------------------------

## A resting beetle with Lumi `gap` metres from it. No physics tick runs by itself.
func _scene(gap: float) -> Node3D:
	var bugs := Beetles.new()
	bugs.set_physics_process(false)
	var so: SliceOrbit = autofree(SliceOrbit.new())
	var world := World.new()
	add_child_autofree(world)
	so.w = world
	so.cam = autofree(SphereCam.new())
	so.cam.view = "follow"
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	so.globe = globe
	globe.grid = SphereGrid.for_freq(32)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.terrain = SphereTerrain.new(globe.grid)
	globe.terrain.set_noise(0.0, 0.01, 0.0, 0.1)
	bugs.sites = autofree(OrbitSites.new())
	bugs.sites.so = so
	bugs.sites.sm = autofree(SiteManager.new())
	var lumi := Patch.new()
	lumi.input = Hands.new()
	add_child_autofree(lumi)
	lumi.set_physics_process(false)
	lumi.sphere = SphereSurface.new(globe.terrain.R)
	lumi.sphere_motor = SphereMotor.new(lumi.sphere)
	bugs.lumi = lumi
	add_child_autofree(bugs)
	var id := 100
	var spot := globe.terrain.ground(globe.grid.centers[id])
	_put(bugs, spot, gap)
	bugs._appear(id, spot)
	bugs._size = 1.0
	return bugs


func _put(bugs: Node3D, from: Vector3, gap: float) -> void:
	var globe: OrbitPlanet = bugs.sites.so.globe
	var side := SphereGrid.frame(from.normalized()).x
	bugs.lumi.global_position = globe.terrain.ground((from + side * gap).normalized())


func _run(bugs: Node3D, secs: float) -> void:
	for i: int in int(secs / TICK):
		bugs._physics_process(TICK)


func _clean(bugs: Node3D) -> void:
	bugs.sites.so.globe.cells.set_state(bugs.cell, CLEAN)


func _cubes_now() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts_now() -> float:
	return GameState.get_currency("parts").to_float()


func test_pays_once_in_every_order_of_cleaning_and_hits() -> void:
	# "c" the hex comes clean, "h" a tin lands, "t" a tin leaves Lumi's hand and is still flying.
	for order: String in ["hh", "chh", "hch", "hhc", "htc", "tch", "hct", "cht", "ctt", "hhh"]:
		var bugs := _scene(9.0)
		GameState.flags = {}
		var before := _cubes_now()
		var id: int = bugs.cell
		for step: String in order:
			match step:
				"c":
					bugs.sites.so.globe.cells.set_state(id, CLEAN)
					if order.begins_with("c"):
						bugs.mood = Beetles.Mood.HUNT  # it was already after him
					_run(bugs, 0.1)
				"h":
					if bugs.cell >= 0:
						bugs._impact(bugs.global_position)
				"t":
					bugs._flight = 0.0
					bugs._from = bugs.lumi.global_position
			_run(bugs, 0.05)
		_run(bugs, 0.6)
		if order in ["tch", "htc", "hct", "cht", "ctt"] and bugs.cell >= 0:
			bugs._impact(bugs.global_position)
		assert_almost_eq(_cubes_now() - before, Beetles.reward(), 0.001, "order %s pays once" % order)
		assert_eq(bugs.cell, -1, "order %s ends the fight" % order)
		assert_true(GameState.flags.has("scrap_beetle_%d" % id))
		assert_false(GameState.flags.has(Beetles.FIGHT))


func test_untouched_beetle_leaves_restored_ground_unpaid() -> void:
	var bugs := _scene(30.0)
	var before := _cubes_now()
	_clean(bugs)
	_run(bugs, 2.0)
	assert_eq(bugs.cell, -1)
	assert_eq(_cubes_now(), before)
	assert_false(GameState.flags.has("scrap_beetle_100"))


func test_tin_in_the_air_lands_even_when_lumi_is_far() -> void:
	var bugs := _scene(9.0)
	var before := _cubes_now()
	bugs.hits = 1
	bugs._flight = 0.1
	bugs._from = bugs.lumi.global_position
	_put(bugs, bugs.home, 90.0)
	_run(bugs, 1.0)
	assert_almost_eq(_cubes_now() - before, Beetles.reward(), 0.001)


func test_notices_then_walks_at_lumi_across_hexes_and_bumps() -> void:
	var bugs := _scene(12.0)
	var globe: OrbitPlanet = bugs.sites.so.globe
	_run(bugs, 0.2)
	assert_eq(bugs.mood, Beetles.Mood.NOTICE, "first the tell")
	assert_lt(bugs.global_position.distance_to(bugs.home), 0.1)
	var fastest := 0.0
	var last: Vector3 = bugs.global_position
	var crossed := false
	for i: int in 60 * 8:
		bugs._physics_process(TICK)
		fastest = maxf(fastest, bugs.global_position.distance_to(last) / TICK)
		last = bugs.global_position
		crossed = crossed or globe.grid.cell_at(last.normalized()) != bugs.cell
		if bugs.bumps > 0:
			break
	assert_eq(bugs.bumps, 1)
	assert_true(crossed, "it leaves its hex")
	assert_eq(bugs.cell, 100, "and keeps its own name for the reward")
	assert_lt(fastest, bugs.lumi.stat("move_speed"), "slower than Lumi")
	assert_gt(bugs.lumi.sphere_motor.hv.length(), 0.5, "a small push")
	assert_eq(bugs.mood, Beetles.Mood.BACK)
	var near: float = bugs.global_position.distance_to(bugs.lumi.global_position)
	_run(bugs, 1.4)
	assert_gt(bugs.global_position.distance_to(bugs.lumi.global_position), near + 1.0, "it backs off")
	_run(bugs, 1.5)
	assert_eq(bugs.bumps, 1, "and waits")


func test_gives_up_past_its_leash_and_walks_home() -> void:
	var bugs := _scene(10.0)
	_run(bugs, 1.5)
	assert_eq(bugs.mood, Beetles.Mood.HUNT)
	for gap: float in [16.0, 20.0, 24.0, 28.0]:
		_put(bugs, bugs.home, gap)
		_run(bugs, 1.5)
	assert_eq(bugs.mood, Beetles.Mood.HUNT)
	_put(bugs, bugs.home, Beetles.num("leash_m") + 4.0)
	_run(bugs, 0.1)
	assert_eq(bugs.mood, Beetles.Mood.HOME)
	_run(bugs, 14.0)
	assert_eq(bugs.mood, Beetles.Mood.REST)
	assert_lt(bugs.global_position.distance_to(bugs.home), 1.0)


func test_never_enters_water_a_yard_or_a_road() -> void:
	for what: String in ["water", "yard", "road"]:
		var bugs := _scene(12.0)
		var globe: OrbitPlanet = bugs.sites.so.globe
		_run(bugs, 1.6)
		assert_eq(bugs.mood, Beetles.Mood.HUNT)
		var at: Vector3 = bugs.lumi.global_position
		match what:
			"water":
				globe.cells.set_state(globe.grid.cell_at(at.normalized()), OrbitPlanet.WATER)
			"yard":
				var way := (at - bugs.home as Vector3).normalized()
				bugs.sites.sm.sites.append({"transform": Transform3D(Basis.IDENTITY, at + way * 185.0)})
			"road":
				var side: Vector3 = at.normalized().cross(at - bugs.home).normalized()
				globe.terrain.service_road(at + side * 60.0, at - side * 60.0, 3.0, 0.0)
		assert_true(bugs.off_limits(at), what)
		for i: int in 60 * 10:
			bugs._physics_process(TICK)
			if i % 30 == 0:
				assert_false(bugs.off_limits(bugs.global_position), what)
		assert_eq(bugs.bumps, 0, "Lumi is safe on " + what)
		assert_ne(bugs.mood, Beetles.Mood.HUNT)


func test_goes_home_after_a_few_bumps_and_never_takes_money() -> void:
	var bugs := _scene(5.0)
	var cash := GameState.get_currency("cubes").to_float()
	var parts := _cubes_now()
	var chest: Compartment = bugs.lumi.compartment
	chest.add("metal", 6.0)
	chest.add("plastic", 2.0)
	_run(bugs, 30.0)
	assert_eq(_cubes_now(), parts)
	assert_eq(GameState.get_currency("cubes").to_float(), cash)
	assert_eq(bugs.bumps, 0, "it went home and calmed down")
	assert_gt(chest.fill, 5.5, "only a little falls out")
	var lying := 0.0
	for piece: Dictionary in bugs._spills:
		lying += piece["vol"]
	assert_gt(lying, 0.0)
	assert_almost_eq(chest.fill + lying, 8.0, 0.001, "and all of it lies on the ground")


func test_spilled_junk_is_scooped_up_again_and_survives_a_save() -> void:
	var bugs := _scene(9.0)
	var lumi: Patch = bugs.lumi
	lumi.compartment.add("metal", 8.0)
	bugs._spill(Vector3.RIGHT.slide(lumi.up()).normalized())
	assert_eq(bugs._spills.size(), 1)
	assert_lt(lumi.compartment.fill, 8.0)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var again := Beetles.new()
	again.set_physics_process(false)
	again.sites = bugs.sites
	again.lumi = lumi
	add_child_autofree(again)
	assert_eq(again._spills.size(), 1, "Continue lays it out again")
	var at: Vector3 = again._spills[0]["at"]
	var up := at.normalized()
	var fwd := SphereGrid.frame(up).x
	lumi.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, fwd), at - fwd * 1.2)
	_run(again, 0.5)
	assert_eq(again._spills.size(), 1, "not without the scoop")
	(lumi.input as Hands).scoop = true
	_run(again, 1.0)
	assert_eq(again._spills.size(), 0)
	assert_almost_eq(lumi.compartment.fill, 8.0, 0.001)
	assert_almost_eq(lumi.compartment.pending, 0.0, 0.001)
	assert_false(GameState.flags.has(Beetles.SPILL))


func test_asleep_during_films_titles_menus_driving_and_flying() -> void:
	for why: String in ["film", "menu", "title", "view", "sled", "flight"]:
		var bugs := _scene(6.0)
		_run(bugs, 1.5)
		assert_eq(bugs.mood, Beetles.Mood.HUNT)
		var at: Vector3 = bugs.global_position
		match why:
			"film":
				bugs.lumi.cine_hold = true
			"menu":
				bugs.sites.so.w.modal = true
			"title":
				var hud: HUD = autofree(HUD.new())
				hud.visible = false
				bugs.sites.so.w.hud = hud
			"view":
				bugs.sites.so.cam.view = "command"
			"sled":
				var sled: HoverSled = autofree(HoverSled.new())
				sled.name = "HoverSled"
				sled.process_mode = Node.PROCESS_MODE_DISABLED
				bugs.lumi.add_child(sled)
				sled.mounted = true
			"flight":
				bugs.lumi.process_mode = Node.PROCESS_MODE_DISABLED
		_run(bugs, 5.0)
		assert_eq(bugs.global_position, at, why)
		assert_eq(bugs.bumps, 0, why)
		if why == "film":
			bugs.lumi.cine_hold = false
			_run(bugs, 5.0)
			assert_gt(bugs.bumps, 0, "it wakes again after")


func test_only_one_beetle_at_a_time() -> void:
	var bugs := _scene(6.0)
	var owner_sites: OrbitSites = autofree(OrbitSites.new())
	Beetles.attach(owner_sites, bugs.lumi)
	Beetles.attach(owner_sites, bugs.lumi)
	assert_eq(owner_sites.get_child_count(), 1)
	bugs._wait = 0.0
	_run(bugs, 3.0)
	assert_eq(bugs.cell, 100, "no second one turns up while this one lives")
	bugs._impact(bugs.global_position)
	bugs._impact(bugs.global_position)
	assert_gte(bugs._wait, float(Beetles._cfg()["wait_s"][0]), "the next one takes its time")
	_run(bugs, 20.0)
	assert_eq(bugs.cell, -1)


func test_saving_mid_fight_keeps_the_fight_and_pays_once() -> void:
	var bugs := _scene(9.0)
	var before := _cubes_now()
	bugs._impact(bugs.global_position)
	_clean(bugs)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(_cubes_now(), before, "one hit pays nothing yet")
	bugs._clear()
	bugs._scan = 0.0
	_run(bugs, 0.1)
	assert_eq(bugs.cell, 100, "Continue brings it back though its hex is clean now")
	assert_eq(bugs.hits, 1)
	bugs._impact(bugs.global_position)
	assert_almost_eq(_cubes_now() - before, Beetles.reward(), 0.001)
	bugs._scan = 0.0
	_run(bugs, 1.0)
	assert_eq(bugs.cell, -1)
	assert_almost_eq(_cubes_now() - before, Beetles.reward(), 0.001)


func test_finds_a_free_spot_beside_a_heap() -> void:
	var bugs := _scene(9.0)
	var globe: OrbitPlanet = bugs.sites.so.globe
	var centre := globe.terrain.ground(globe.grid.centers[100])
	assert_lt(bugs._spot(100).distance_to(centre), 0.1, "the middle when it is free")
	var heap := StaticBody3D.new()
	heap.collision_layer = PhysLayers.MOUND | PhysLayers.PROP
	var cs := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.5
	cs.shape = ball
	heap.add_child(cs)
	add_child_autofree(heap)
	heap.global_position = centre
	await wait_physics_frames(2)
	var spot: Vector3 = bugs._spot(100)
	assert_ne(spot, Vector3.ZERO, "it does not give the hex up")
	assert_gt(spot.distance_to(centre), 2.0)
	assert_eq(globe.grid.cell_at(spot.normalized()), 100)


func test_leaves_a_lumi_alone_who_cannot_toss() -> void:
	for what: String in ["planting", "hauling"]:
		var bugs := _scene(8.0)
		if what == "planting":
			bugs.lumi.tool = Patch.Tool.PLANT
		else:
			bugs.lumi.carried.append(autofree(JunkCube.new()))
		_run(bugs, 6.0)
		assert_eq(bugs.mood, Beetles.Mood.REST, what)
		assert_eq(bugs.bumps, 0, what)
		bugs.lumi.tool = Patch.Tool.SCOOP
		bugs.lumi.carried.clear()
		_run(bugs, 0.2)
		assert_eq(bugs.mood, Beetles.Mood.NOTICE, "scoop out and hands free again")


func test_juno_names_the_first_beetle_once_per_save() -> void:
	var bugs := _scene(8.0)
	assert_false(GameState.flags.has(Beetles.MET))
	_run(bugs, 0.2)
	assert_eq(bugs.mood, Beetles.Mood.NOTICE)
	assert_true(GameState.flags.has(Beetles.MET))


func test_loses_interest_after_being_sent_home_with_no_tin_thrown() -> void:
	var bugs := _scene(5.0)
	var homes := 0
	var was: int = bugs.mood
	for i: int in 60 * 240:
		bugs._physics_process(TICK)
		if bugs.cell < 0:
			break
		if bugs.mood == Beetles.Mood.HOME and was != Beetles.Mood.HOME:
			homes += 1
		was = bugs.mood
	assert_eq(homes, int(Beetles.num("trips")))
	assert_eq(bugs.cell, -1, "it folded away")
	assert_false(bugs.visible)
	assert_false(GameState.flags.has("scrap_beetle_100"), "unpaid: it can turn up again")


func test_a_hit_beetle_never_loses_interest() -> void:
	var bugs := _scene(5.0)
	bugs.hits = 1
	GameState.flags[Beetles.FIGHT] = {"cell": 100, "hits": 1}
	_run(bugs, 240.0)
	assert_eq(bugs.cell, 100, "a started fight stays to be finished")


## Lucas: a beetle pays money. Parts come only out of junk, from Lumi's scoop and the finder robot.
func test_pays_cubes_and_never_parts() -> void:
	var bugs := _scene(30.0)
	var parts := _parts_now()
	var cubes := _cubes_now()
	for i: int in 2:
		bugs._impact(bugs.global_position)
	assert_eq(bugs.cell, -1)
	assert_eq(_parts_now(), parts)
	assert_gt(Beetles.reward(), 0.0)
	assert_almost_eq(_cubes_now() - cubes, Beetles.reward(), 0.001)
