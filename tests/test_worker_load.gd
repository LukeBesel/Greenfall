extends GutTest
## A real crew, a materialized pickup and both ways a cleaner empties.
## The meshes only describe the state in the crew's save record.

const HOME := 100
const DT := 1.0 / 60.0

var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var saved: Dictionary
var income: Array[Vector2]
var active: SphereCrew
var motion: bool


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	terrain = SphereTerrain.new(grid, 7)


func before_each() -> void:
	saved = {"flags": GameState.flags, "world": GameState.world, "stats": GameState.stats, "money": GameState.currencies}
	saved["upgrades"] = GameState.upgrades
	GameState.upgrades = {}
	income = GameState._income_log
	active = SphereCrew.active
	motion = Settings.reduced_motion
	GameState.flags = {}
	GameState.world = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	Settings.reduced_motion = false
	var cells := SphereCells.new(grid.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.junk[HOME] = 1.0
	cells.state[HOME] = 0
	cells.refresh_all()
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	add_child_autofree(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.focus = Node3D.new()
	add_child_autofree(crew.focus)
	crew.focus.global_position = surface.ground(grid.centers[HOME])


func after_each() -> void:
	GameState.upgrades = saved.upgrades
	GameState.flags = saved.flags
	GameState.world = saved.world
	GameState.stats = saved.stats
	GameState.currencies = saved.money
	GameState._income_log = income
	SphereCrew.active = active
	Settings.reduced_motion = motion


func _cleaner() -> Dictionary:
	var u := crew.spawn("scoopie", 0, HOME)
	u["mode"] = "work"
	u["job"] = HOME
	return u


func _visual(u: Dictionary) -> RobotVisual:
	return (u["bot"] as SphereBot).visual as RobotVisual


func test_real_junk_reaches_the_bucket_and_does_not_fly_again_on_restore() -> void:
	var field := SphereField.new(grid, terrain, crew.cells, 7)
	crew.field = field
	var pieces := field.materialize(HOME)
	assert_gt(pieces.size(), 0)
	var pid: int = pieces[0]
	for n: int in pieces:
		if field.piece_vol[n] < field.piece_vol[pid]:
			pid = n
	var spot := field.piece_pos[pid]
	var up := crew.surface.up_at(spot)
	var forward := SphereMath.any_perpendicular(up)
	var u := _cleaner()
	var bot: SphereBot = u["bot"]
	bot.setup(crew.surface, SphereMath.advance(up, -forward, 0.72 / grid.radius_m)[0], forward)
	u["pid"] = pid
	u["reach_at"] = spot
	u["acc"] = crew._capacity(u)
	crew._work_pieces(u, HOME, 0.12)
	assert_eq(field.piece_alive[pid], 0)
	assert_gt(float(u.hopper), 0.0)
	var amount := float(u.hopper) / crew._capacity(u)
	var v := _visual(u)
	assert_almost_eq(v._salvage.fill, amount, 0.0001)
	assert_true(v._salvage.handful.visible)
	assert_lt(v._salvage.handful.global_position.distance_to(spot), 0.001)
	var peak := 0.0
	for i: int in 150:
		# The last piece still reaches the hopper after the crew moves on.
		v.animate(0.0, i < 38, DT)
		if v._salvage.handful.visible:
			peak = maxf(peak, v._salvage.handful.position.y)
	assert_gt(peak, 1.0, "loose salvage clears the cab")
	assert_false(v._salvage.handful.visible)
	assert_true(v._salvage.pile.visible)
	assert_eq(v._salvage.pile.mesh.get_surface_count(), 1)
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	u = crew.units[0]
	assert_almost_eq(_visual(u)._salvage.fill, amount, 0.0001)
	assert_false(_visual(u)._salvage.handful.visible)
	crew._demote(u)
	crew._promote(u)
	assert_almost_eq(_visual(u)._salvage.fill, amount, 0.0001)
	assert_false(_visual(u)._salvage.handful.visible)


func test_real_fill_press_haul_and_travel_pay_once() -> void:
	var u := _cleaner()
	var v := _visual(u)
	var capacity := crew._capacity(u)
	var seconds := capacity / CrewRate.unit_rate("scoopie", 0)
	crew._work(u, seconds * 0.2)
	var first := v._salvage.pile.mesh.get_aabb().size.y * v._salvage.pile.scale.y
	crew._work(u, seconds * 0.59)
	var next := v._salvage.pile.mesh.get_aabb().size.y * v._salvage.pile.scale.y
	assert_gt(next, first + 0.1)
	crew._work(u, seconds * 0.22)
	assert_eq(crew.bales.size(), 1)
	assert_eq(float(u.hopper), 0.0)
	assert_false(v._salvage.pile.visible)
	assert_false(v._salvage.handful.visible)
	assert_eq(crew.cashed, 0.0)
	var hauler := crew.spawn("haulbug", 0, HOME)
	var bot: SphereBot = hauler.bot
	assert_true(crew._find_haul(hauler, HOME))
	for i: int in 90:
		bot.step(0.1)
		crew._think(hauler, 0.1)
		if not hauler.carry.is_empty():
			break
	assert_true(crew.bales.is_empty())
	assert_eq(hauler.carry.size(), 1)
	assert_not_null(bot.get_node_or_null("Cargo"))
	assert_eq(crew.cashed, 0.0)
	# Leave with only the strapped bale outstanding and no more work here.
	crew.cells.set_junk(HOME, 0.0)
	crew.focus = null
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	assert_false(crew.is_near(crew.units[1]))
	crew.run_far(30.0, 0.5)
	assert_gt(crew.cashed, 0.0)
	var paid := crew.cashed
	assert_true(crew.units[1]["carry"].is_empty())
	crew.from_dict(crew.to_dict())
	crew.run_far(30.0, 0.5)
	assert_eq(crew.cashed, paid)


func test_arriving_at_auto_baler_empties_the_same_hopper() -> void:
	var stations := Stations.new()
	add_child_autofree(stations)
	stations.baler = autofree(AutoBaler.new())
	var u := _cleaner()
	crew._work(u, 0.6)
	var amount := float(u.hopper)
	assert_gt(amount, 0.0)
	assert_true(_visual(u)._salvage.pile.visible)
	u["mode"] = "to_baler"
	crew._arrive(u)
	assert_false(_visual(u)._salvage.pile.visible)
	assert_almost_eq(stations.baler.store_fill, amount, 0.001)
	assert_eq(float(u.hopper), 0.0)
	assert_true(crew.bales.is_empty())


func test_rapid_pickups_and_a_same_frame_unload_leave_only_the_current_stack() -> void:
	var u := crew.spawn("haulbug", 0, HOME)
	var bot: SphereBot = u.bot
	var v := _visual(u)
	for count: int in [1, 2, 3, 0, 1]:
		SphereBales.dress_cargo(bot, count)
		v.animate(0.0, false, DT)
		var holder := bot.get_node_or_null("Cargo")
		if count == 0:
			assert_null(holder)
		else:
			assert_eq(holder.get_child_count(), 2 * count)
			assert_false(holder.is_queued_for_deletion())
		assert_eq(v._load, count)


func test_larger_bin_after_an_upgrade_shows_the_same_amount_of_salvage() -> void:
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	fleet.set_process(false)
	GameState.currencies = {"cubes": BigNum.from_float(10000), "parts": BigNum.from_float(1000)}
	var u := _cleaner()
	crew._work(u, 0.6)
	var amount := float(u.hopper)
	var old_level := _visual(u)._salvage.fill
	assert_gt(amount, 0.0)
	assert_eq(Economy.buy_upgrade("bot_scoopie_capacity"), 1)
	assert_almost_eq(float(u.hopper), amount, 0.001)
	assert_almost_eq(_visual(u)._salvage.fill, amount / crew._capacity(u), 0.001)
	assert_lt(_visual(u)._salvage.fill, old_level)
	old_level = _visual(u)._salvage.fill
	assert_true(fleet.upgrade_tier("scoopie"))
	assert_almost_eq(float(u.hopper), amount, 0.001)
	assert_almost_eq(_visual(u)._salvage.fill, amount / crew._capacity(u), 0.001)
	assert_lt(_visual(u)._salvage.fill, old_level)
	await get_tree().process_frame  # The old model leaves the tree on upgrade.


func test_leaving_view_or_turning_on_reduced_motion_settles_a_pickup_in_progress() -> void:
	var v := _visual(_cleaner())
	var pickup := v.to_global(Vector3(0.0, 0.1, -0.8))
	v.set_hopper(0.54, pickup)
	assert_true(v._salvage.handful.visible)
	v._is_far = true
	v._lod_t = 10.0
	v.animate(0.0, true, DT)
	assert_false(v._salvage.handful.visible)
	assert_true(v._salvage.pile.visible)
	assert_almost_eq(v._salvage.fill, 0.54, 0.001)
	v._is_far = false
	v.set_hopper(0.82, pickup)
	assert_true(v._salvage.handful.visible)
	Settings.reduced_motion = true
	v.animate(0.0, true, DT)
	assert_false(v._salvage.handful.visible)
	assert_true(v._salvage.pile.visible)
	assert_almost_eq(v._salvage.fill, 0.82, 0.001)


func test_pickup_on_the_return_stroke_adds_to_the_pile_without_flying_through_the_cab() -> void:
	var v := _visual(_cleaner())
	for i: int in 140:
		v.animate(0.0, true, DT)
	assert_gt(v._cycle, 0.8)
	v.set_hopper(0.72, v.to_global(Vector3(0.0, 0.1, -0.8)))
	assert_false(v._salvage.handful.visible)
	assert_true(v._salvage.pile.visible)
	assert_almost_eq(v._salvage.fill, 0.72, 0.001)


func test_reduced_motion_keeps_the_load_on_the_body_through_a_rebuild() -> void:
	Settings.reduced_motion = true
	for kind: String in RobotVisual.WorkerLoad.FIT:
		var v := RobotVisual.new()
		add_child_autofree(v)
		v.build(kind, "salvage")
		v.set_hopper(0.82, Vector3.FORWARD)
		assert_true(v._salvage.pile.visible, kind)
		if v._salvage.handful:
			assert_false(v._salvage.handful.visible)
		v.build(kind, "restored")
		assert_almost_eq(v._salvage.fill, 0.82, 0.001, kind)
		assert_eq(v._salvage.pile.get_parent(), v._body)
		v.set_hopper(0.0)
		assert_false(v._salvage.pile.visible, kind)
	await get_tree().process_frame


class ScaleYard extends Node3D:
	var depot := Depot.new()


func _driver() -> Dictionary:
	crew.set_process(false)
	crew.surface.height_fn = Callable()
	crew.bale_view.set_process(false)
	var yard := ScaleYard.new()
	add_child_autofree(yard)
	crew.world = yard
	yard.depot.bare = true
	yard.depot.mouth_local = Vector3(1.6, 1.5, -0.4)
	yard.add_child(yard.depot)
	yard.depot.set_physics_process(false)
	var u := crew.spawn("haulbug", 3, HOME)
	var bot: SphereBot = u.bot
	bot.set_process(false)
	var up: Vector3 = grid.centers[HOME]
	bot.setup(crew.surface, up, SphereMath.any_perpendicular(up))
	yard.depot.global_transform = bot.global_transform
	crew._next_delivery_fx = 100.0  # no wallet animation in the fixture
	_visual(u)._lod_t = 100.0
	_visual(u).animate(0.0, false, DT)
	return u


## The real pickup happens before the driver reaches the cube's centre.
func _take_live(u: Dictionary, id: int) -> JunkCube:
	var bot: SphereBot = u.bot
	var at: Vector3 = SphereMath.advance(bot.dir, bot.heading, 2.4 / grid.radius_m)[0]
	var info := SphereBales.bale_info(10.0)
	info.perfect = true
	crew.bales.append({"id": id, "cell": grid.cell_at(at), "dir": at, "value": 3.0, "raw": 3.0, "claimed": "", "info": info})
	crew.bale_view.sync()
	var cube := crew.bale_view.cube_of(id)
	u.bale = id
	u.mode = "to_bale"
	bot.go_to_point(crew.surface.ground(at))
	crew._think(u, DT)
	assert_true(cube.claimed)
	assert_true(crew.bales.is_empty())
	return cube


func test_visible_pickups_start_at_the_real_cube_even_after_the_display_is_full(maneuver: String = use_parameters(["tilt", "turn"])) -> void:
	GameState.upgrades = {"bot_haulbug_speed": 4, "bot_haulbug_carry": 2}
	var u := _driver()
	var bot: SphereBot = u.bot
	var v := _visual(u)
	var first: MeshInstance3D
	var top: MeshInstance3D
	var pairs := {}
	var load_count := 16  # [audit] the 2x LOAD_CAP holds this rig at 16 (was 17); still past a full display
	assert_gte(SphereRobotKinds.bale_limit("haulbug", u.tier), load_count)
	for id: int in range(1, load_count + 1):
		var cube := _take_live(u, id)
		var holder: Node3D = bot.get_node("Cargo")
		var bale: MeshInstance3D = holder.get_child(-2)
		var strap: MeshInstance3D = holder.get_child(-1)
		assert_eq(u.carry.size(), id)
		assert_eq(holder.get_child_count(), mini(id, SphereBales.CARGO_SHOWN) * 2)
		for slot: int in range(0, holder.get_child_count(), 2):
			pairs[holder.get_child(slot).get_instance_id()] = true
		# 115 m from the middle of the planet a position is only exact to about 0.02 mm, and
		# is_equal_approx allows 0.01 mm where a coordinate is 0. So: the same place to 0.1 mm.
		assert_lt(bale.global_position.distance_to(cube._visual.global_position), 0.0001)
		assert_true(bale.global_basis.is_equal_approx(cube._visual.global_basis))
		assert_eq(bale.material_override, cube._mat)
		if id == 1:
			first = bale
		if id == SphereBales.CARGO_SHOWN:
			top = bale
		if id > SphereBales.CARGO_SHOWN:
			assert_same(bale, top, "the last pair is reused")
		assert_same(holder.get_child(0), first, "the other bales stay on the bed")
		# Turn on the spot as the hover deck brakes, or tilt the rig
		# through oblique pickup angles while still travelling.
		var heading := bot.heading
		if maneuver == "turn":
			bot.look_turn = 0.6
		for frame: int in 13:
			if maneuver == "turn":
				bot.step(DT)
			else:
				bot.rotate_y(0.01)
				v.animate(1.0, false, DT)
			if frame == 0:
				assert_lt(bale.global_position.distance_to(cube._visual.global_position), 0.08)
			assert_eq(strap.transform, bale.transform)
		if maneuver == "turn":
			assert_almost_eq(heading.angle_to(bot.heading), 0.13, 0.001)
			bot.look_turn = 0.0
		assert_lt(bale.position.z, -1.0)
		for frame: int in 75:
			v.animate(1.0, false, DT)
		assert_almost_eq(bale.position.z, 0.0, 0.001)
		assert_eq(bale.transform, strap.transform)
	assert_eq(pairs.size(), SphereBales.CARGO_SHOWN)
	var saved_load := crew.to_dict()
	crew.from_dict(saved_load)
	var loaded := crew.units[0]
	var restored := _visual(loaded)
	restored.animate(0.0, false, DT)
	assert_lt(restored._lift_time, 0.0, "loading a save never plays the last pickup again")
	var seated: MeshInstance3D = loaded.bot.get_node("Cargo").get_child(-2)
	assert_eq(seated.material_override.get_shader_parameter("perfect"), 1.0)
	assert_eq(loaded.carry.size(), load_count)


func test_drop_uses_the_real_scale_without_delaying_payment_or_following_the_empty_driver() -> void:
	var u := _driver()
	var bot: SphereBot = u.bot
	var pad: Depot = crew.world.depot
	for id: int in range(1, 4):
		_take_live(u, id)
		for frame: int in 90:
			_visual(u).animate(0.0, false, DT)
	var bed := bot.get_node("Cargo") as Node3D
	var top: Node3D = bed.get_child(-2)
	var strap: Node3D = bed.get_child(-1)
	var start := top.global_position
	u.mode = "to_depot"
	crew._arrive(u)
	assert_true(u.carry.is_empty())
	assert_true(crew.to_dict().robots[0].carry.is_empty())
	assert_eq(pad.cashed, 3)
	assert_almost_eq(crew.cashed, 9.0 * pad.sell_factor(), 0.001)
	assert_null(bot.get_node_or_null("Cargo"))
	assert_same(bot.get_node_or_null("Delivery"), bed)
	bot.global_position += bot.global_basis.x * 4.0
	assert_lt(start.distance_to(top.global_position), 0.001)
	await wait_seconds(0.18)
	assert_lt(top.global_position.distance_to(pad.mouth_world()), start.distance_to(pad.mouth_world()))
	assert_eq(top.transform, strap.transform)
	await wait_seconds(0.95)
	assert_false(is_instance_valid(bed), "the visual handoff ends without new objects")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 9.0 * pad.sell_factor(), 0.001)
	assert_eq(pad.cashed, 3)


func test_reduced_motion_seats_a_real_pickup_and_clears_the_paid_display_immediately() -> void:
	var u := _driver()
	var bot: SphereBot = u.bot
	Settings.reduced_motion = true
	var cube := _take_live(u, 1)
	var v := _visual(u)
	v.animate(0.0, false, DT)
	var bale: MeshInstance3D = bot.get_node("Cargo").get_child(0)
	assert_eq(bale.material_override, cube._mat)
	assert_eq(bale.position.z, 0.0)
	assert_lt(v._lift_time, 0.0)
	u.mode = "to_depot"
	crew._arrive(u)
	assert_null(bot.get_node_or_null("Cargo"))
	assert_null(bot.get_node_or_null("Delivery"))
	assert_eq(crew.world.depot.cashed, 1)


func test_a_pickup_beside_the_pad_can_sell_and_reload_mid_lift_without_replaying_it() -> void:
	var u := _driver()
	var bot: SphereBot = u.bot
	_take_live(u, 1)
	var visual := _visual(u)
	for i: int in 30:
		visual.animate(0.0, false, DT)
	var moving: Node3D = bot.get_node("Cargo").get_child(0)
	var pose := moving.global_transform
	u.mode = "to_depot"
	crew._arrive(u)
	assert_true(moving.global_transform.is_equal_approx(pose))
	assert_lt(visual._lift_time, 0.0)
	var paid := crew.cashed
	assert_gt(paid, 0.0)
	crew.from_dict(crew.to_dict())
	await get_tree().process_frame
	var fresh: SphereBot = crew.units[0].bot
	assert_null(fresh.get_node_or_null("Cargo"))
	assert_null(fresh.get_node_or_null("Delivery"))
	assert_true(crew.units[0].carry.is_empty())
	assert_eq(crew.cashed, paid)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), paid, 0.001)
	assert_eq(crew.world.depot.cashed, 1)
