extends GutTest
## Juno uses the active mission and the real chin lamp. The walking marks
## are short, follow the ground and are never shown over a menu or flight.

const GuideLight := preload("res://systems/glim/glim_projection.gd")
const Route := preload("res://systems/glim/glim_route.gd")

class Mission extends Objectives:
	var spot: Variant
	var walk: Variant
	var returning := false
	var flying := false

	func current() -> Dictionary:
		if returning:
			return {"id": "hub_wake_2"}
		return {"walk_to": 2} if walk != null else {}

	func walk_point(_def: Dictionary) -> Variant:
		return walk

	func walk_name(_def: Dictionary) -> String:
		return "Garden Row"

	func guide_target() -> Variant:
		return spot

	func guide_off() -> bool:
		return flying


class Yard extends Node3D:
	var objectives: Mission
	var field: SphereField
	var hud: CanvasLayer
	var orbit: SliceOrbit
	var menu := false

	func any_screen_open() -> bool:
		return menu


var yard: Yard
var bot: GlimBot
var guide: GuideLight
var _hud: int
var _reduced: bool


func before_each() -> void:
	_hud = Settings.hud_mode
	_reduced = Settings.reduced_motion
	Settings.hud_mode = Settings.HudMode.MINIMAL
	Settings.reduced_motion = false
	yard = Yard.new()
	add_child_autofree(yard)
	var cam := Camera3D.new()
	yard.add_child(cam)
	cam.current = true
	var pilot := Node3D.new()
	yard.add_child(pilot)
	pilot.position = Vector3.UP * 1840.0
	cam.position = pilot.position + Vector3(1, 4, 8)
	bot = GlimBot.new()
	yard.add_child(bot)
	bot.target = pilot
	bot.snap_to_target()
	var director := GlimDirector.new()
	autofree(director)
	director.world = yard
	director.bot = bot
	yard.objectives = Mission.new()
	autofree(yard.objectives)
	yard.objectives.spot = pilot.position + Vector3(2, 0, -5)
	guide = GuideLight.new()
	guide.setup(director)


func after_each() -> void:
	Settings.hud_mode = _hud
	Settings.reduced_motion = _reduced


func test_lamp_aim_and_pause_after_a_gesture() -> void:
	guide._process(0.1)
	guide._process(0.3)
	assert_true(guide.visible)
	assert_gt(guide._corner, 0)
	assert_eq(guide.global_position, bot.projection_origin())
	assert_lt(bot._guide_target.distance_to(yard.objectives.spot), 0.3)
	bot.global_position += Vector3(0.3, 0.18, 0.2)
	guide._process(0.02)
	assert_eq(guide.global_position, bot.projection_origin())
	guide._process(GuideLight.SHOW_S)
	assert_false(guide.visible)
	assert_null(bot._guide_target)
	guide._director.guide_spoke.emit("Here")
	guide._process(0.05)
	assert_true(guide.visible)
	yard.objectives.completed.emit(0)
	assert_false(guide.visible, "completion extinguishes the old beam immediately")
	assert_null(bot._guide_target)


func test_pause_rocket_and_hidden_hud_clear_the_projection_immediately() -> void:
	guide._process(0.1)
	yard.menu = true
	guide._process(0.01)
	assert_false(guide.visible)
	assert_null(bot._guide_target)
	yard.menu = false
	guide._process(0.01)
	assert_true(guide.visible)
	yard.objectives.flying = true
	guide._process(0.01)
	assert_false(guide.visible)
	yard.objectives.flying = false
	guide._process(0.01)
	Settings.hud_mode = Settings.HudMode.HIDDEN
	guide._process(0.01)
	assert_false(guide.visible)
	Settings.hud_mode = Settings.HudMode.FULL
	yard.objectives.spot = null
	guide._process(0.25)
	assert_false(guide.visible)


func test_first_gesture_waits_for_the_arrival_title_then_tracks_the_live_task() -> void:
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(hud)
	yard.hud = hud
	guide._process(0.1)
	hud.hold_corner(4.95, true)
	guide._process(0.01)
	assert_false(guide.visible)
	assert_null(bot._guide_target)
	# Held movement and a completed step while the name is still up.
	bot.target.position += Vector3.FORWARD * 3.0
	bot.snap_to_target()
	yard.objectives.spot = bot.target.position + Vector3(-3.0, 0.0, -4.0)
	guide._process(GuideLight.SHOW_S + 0.3)
	assert_null(guide._goal)
	hud.hold_corner(0.0)
	guide._process(0.01)
	guide._process(0.3)
	assert_true(guide.visible)
	assert_lt(bot._guide_target.distance_to(yard.objectives.spot), 0.3)
	assert_lt(guide._age, 0.4, "the arrival did not spend the first gesture")


func test_a_wall_cannot_be_the_contact_point_for_a_distant_item() -> void:
	guide.set_process(false)
	var wall := StaticBody3D.new()
	yard.add_child(wall)
	wall.position = bot.target.position + Vector3(1.0, 0.85, -2.8)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.5, 0.2)
	shape.shape = box
	wall.add_child(shape)
	await get_tree().physics_frame
	guide._process(0.1)
	assert_null(guide._hit, "the wall is in the way")
	assert_false(guide.visible, "without a walkable detour the lamp stays dark")
	yard.objectives.spot = wall.position
	guide._process(0.3)
	assert_not_null(guide._hit, "a station can be lit on its facing surface")
	assert_gt(guide._hit.z, wall.position.z)


func test_arrival_clears_the_beam_and_celebrates_only_once() -> void:
	guide._process(0.1)
	bot.target.global_position = yard.objectives.spot
	guide._process(0.3)
	assert_true(guide._arrived)
	assert_false(guide.visible)
	assert_gt(bot._joy, 0.0)
	bot._joy = 0.0
	bot.target.global_position += Vector3.RIGHT * 3.0
	guide._process(0.3)
	bot.target.global_position = yard.objectives.spot
	guide._process(0.3)
	assert_eq(bot._joy, 0.0, "no repeated celebration on the arrival boundary")
	Settings.reduced_motion = true
	bot.target.global_position += Vector3.RIGHT * 7.0
	guide._process(0.3)
	assert_true(guide.visible, "a still pointer keeps the task readable")
	bot.target.global_position = yard.objectives.spot
	guide._process(0.3)
	assert_eq(bot._joy, 0.0)


func test_short_walk_follows_a_slope_and_turns_before_an_obstruction() -> void:
	var at := Vector3.RIGHT * 840.0
	var goal := at + Vector3.FORWARD * 70.0
	var path := Route.steps(at, goal, func(p: Vector3, stride: Vector3) -> Variant:
		if absf(stride.y) < 0.5:
			return null
		return p + stride + Vector3.RIGHT * 0.17)
	assert_eq(path.size(), 3)
	for step: Transform3D in path:
		assert_gt(-step.basis.z.dot(Vector3.FORWARD), 0.8, "point along the detour")
		assert_gt(step.basis.y.dot(Vector3.RIGHT), 0.95, "aligned to local ground")
		assert_gt(step.origin.x, at.x, "the trail climbs the steps")
		assert_lt(step.origin.distance_to(at), 7.0)
	assert_true(Route.steps(at, goal, func(_p: Vector3, _d: Vector3) -> Variant: return null).is_empty())


func test_distant_goal_projects_a_short_walk_and_stops_at_water() -> void:
	var grid := SphereGrid.for_freq(4)
	var field := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	yard.field = field
	var at := field.terrain.ground(grid.centers[0])
	var ahead := SphereGrid.frame(at.normalized()).z
	bot.target.position = at
	bot.snap_to_target()
	var camera := yard.get_viewport().get_camera_3d()
	camera.global_position = at - ahead * 7.0 + at.normalized() * 3.0
	camera.look_at(at + ahead * 2.0, at.normalized())
	yard.objectives.spot = at + ahead * 18.0
	guide._process(0.1)
	assert_eq(guide._marks.size(), 3)
	assert_null(guide._hit)
	assert_true(guide.visible)
	assert_eq(guide.global_position, bot.projection_origin())
	assert_eq(bot._guide_target, guide._marks[0].origin)
	var ahead_mark := guide._marks[1].origin
	bot.target.position = guide._marks[0].origin
	guide._process(0.05)
	assert_eq(bot._guide_target, ahead_mark, "the cone no longer points at Lumi's feet")
	field.hex_water.fill(1)
	assert_true(guide._route.guide(at, yard.objectives.spot).is_empty())


func test_loose_bales_turn_the_arrows_from_lumis_feet_until_picked_up() -> void:
	guide.set_process(false)
	bot.set_process(false)
	var grid := SphereGrid.for_freq(32, 10.0)
	var ground := SphereTerrain.new(grid)
	var pad: Transform3D = ground.reserve_site(100, 24.0).transform
	yard.field = SphereField.new(grid, ground, SphereCells.new(grid.cell_count()))
	guide._objectives = yard.objectives
	guide._route.setup(yard)
	var at := pad.origin
	var ahead := pad.basis.z
	bot.target.position = at
	bot.position = at + pad.basis.x * 1.16 + pad.basis.y
	yard.objectives.spot = at + ahead * 18.0
	guide._sample(at)
	var straight := guide._marks.duplicate()
	assert_eq(straight.size(), Route.COUNT)
	# A small bale is below the wall ray, and on the far side of Juno's
	# offset. It still blocks a full-width walk from Lumi to the first mark.
	var bale := JunkCube.create(BigNum.from_float(10.0), {"fill": 0.5})
	bale.freeze = true
	yard.add_child(bale)
	bale.set_physics_process(false)
	bale.transform = pad.translated_local(Vector3(0.0, bale.size * 0.52, 1.3))
	await get_tree().physics_frame
	guide._marks.clear()
	guide._sample(at)
	assert_eq(guide._goal, yard.objectives.spot)
	assert_false(guide._marks.is_empty(), "there is room to pass")
	var last := at
	for mark: Transform3D in guide._marks:
		var closest := Geometry3D.get_closest_point_to_segment(bale.position, last, mark.origin)
		var gap := (bale.position - closest).slide(pad.basis.y).length()
		assert_gt(gap, Patch.BODY_R + bale.size * 0.5, "guide leaves body clearance")
		last = mark.origin
	bale.set_carried(true)
	await get_tree().physics_frame
	guide._sample(at)
	assert_eq(guide._marks, straight, "pickup reopens the lane without moving Lumi")


func test_starting_against_a_bale_allows_a_step_out_but_never_through(distance: float = use_parameters([18.0, 10.0])) -> void:
	guide.set_process(false)
	bot.set_process(false)
	var grid := SphereGrid.for_freq(32, 10.0)
	var ground := SphereTerrain.new(grid)
	var pad: Transform3D = ground.reserve_site(100, 24.0).transform
	yard.field = SphereField.new(grid, ground, SphereCells.new(grid.cell_count()))
	var route := guide._route
	route.setup(yard)
	var bale := JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0})
	bale.freeze = true
	yard.add_child(bale)
	bale.set_physics_process(false)
	# A centimetre of overlap represents a bale that just settled at the scoop.
	var contact := Patch.BODY_R + bale.size * 0.515 - 0.01
	bale.transform = pad.translated_local(Vector3(0.0, bale.size * 0.52, contact))
	await get_tree().physics_frame
	route.space = yard.get_world_3d().direct_space_state
	var at := pad.origin
	var ahead := pad.basis.z
	assert_false(route._bale_clear(at, at + ahead * Route.STEP_M))
	assert_true(route._bale_clear(at, at - ahead * Route.STEP_M))
	bot.target.position = at
	bot.position = at + pad.basis.y
	yard.objectives.spot = at + ahead * distance
	var camera := yard.get_viewport().get_camera_3d()
	camera.global_position = at - ahead * 7.0 + pad.basis.y * 3.0
	camera.look_at(at + ahead * 2.0, pad.basis.y)
	guide._process(0.1)
	assert_null(guide._hit, "even the short beam must wait for a clear first step")
	assert_eq(guide._goal, yard.objectives.spot)
	assert_false(guide._marks.is_empty(), "step clear of the stack")
	if not guide._marks.is_empty():
		assert_lt((guide._marks[0].origin - at).dot(ahead), 0.0)
	assert_true(guide._turning, "the first side step is behind the camera")
	# A driver lifts the obstructing bale. Another bale beside the route
	# keeps the local pile present even though the straight path is clear.
	var other := JunkCube.new()
	other.freeze = true
	yard.add_child(other)
	other.set_physics_process(false)
	other.transform = pad.translated_local(Vector3(4.0, 0.3, 0.0))
	bale.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	guide._process(GuideLight.CHECK_S + 0.01)
	assert_true(route.bales_near(at))
	assert_false(guide._turning)
	assert_true(guide.visible, "the lamp resumes without a move or a camera turn")
	if distance <= GuideLight.LASER_M:
		assert_not_null(guide._hit, "the bale beside the lane leaves the direct beam clear")
		assert_true(guide._marks.is_empty())
	elif not guide._marks.is_empty():
		assert_gt((guide._marks[0].origin - at).dot(ahead), 2.0)


func test_juno_holds_the_road_between_boost_gestures_only_for_the_walk_to_the_pad(back = use_parameters([false, true])) -> void:
	var grid := SphereGrid.for_freq(32)
	var ground := SphereTerrain.new(grid)
	var pad := ground.ground(Vector3.FORWARD)
	ground.service_road(Vector3.RIGHT, pad, 6.0, 34.0)
	yard.field = SphereField.new(grid, ground, SphereCells.new(grid.cell_count()))
	var at := ground.ground((ground.service_mid * ground.R + Vector3.UP * 5.0).normalized())
	bot.target.position = at
	bot.position = at + Vector3.UP
	yard.objectives.returning = back
	yard.objectives.walk = pad
	yard.objectives.spot = pad
	guide._process(0.1)
	assert_eq(guide._goal, pad, "the beacon still stands at Garden Row")
	assert_false(guide._marks.is_empty())
	if guide._marks.is_empty():
		return
	var dir := -guide._marks[0].basis.z
	assert_gt(dir.dot(Vector3.UP.cross(at.normalized())), 0.98)
	assert_lt(absf((at + dir * 90.0).y), 1.5, "coast at 22 m/s until the next gesture")
	var detour := ground.ground((pad.normalized() + Vector3.UP * 0.6).normalized())
	yard.objectives.spot = detour
	guide._process(0.25)
	var shoulder := at + (bot.position - at).slide(at.normalized()).normalized() * 1.16
	assert_eq(guide._marks, guide._route.guide(shoulder, detour), "a detour uses the ordinary street")
	yard.objectives.spot = pad
	yard.objectives.walk = null
	guide._process(0.25)
	assert_eq(guide._marks, guide._route.guide(shoulder, pad), "only the coast walk steers to the lane")


func test_fallen_wheel_marks_lead_around_the_rim_on_the_real_slope() -> void:
	guide.set_process(false)
	var grid := SphereGrid.for_freq(32, 10.0)
	var terrain := SphereTerrain.new(grid)
	var route := Route.new()
	route.field = SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()))
	route.terrain = terrain
	var site := SitePrefab.new()
	add_child_autofree(site)
	site.planet_id = "ochre"
	site.global_transform = terrain.reserve_site(100, 72.0).transform
	site.builder = func(holder: Node3D, stage: int, restored: float) -> Node3D:
		return OchreSites.build("toppled_excavator", holder, stage, restored, {"hub_index": 1})
	site.build()
	route._sites = autofree(OrbitSites.new())
	route._sites.sm = autofree(SiteManager.new())
	route._sites.sm.prefabs = [null, site]
	route._sites.purpose = autofree(HubPurpose.new())
	route._sites.purpose.site = 1
	await get_tree().physics_frame
	route.space = site.get_world_3d().direct_space_state
	# The first marked block in an earned landing is behind the whole wheel.
	var pad := site.to_global(Vector3(4.5, 0, -4.8))
	var goal := site.to_global(Vector3(60.16, 0, 1.64))
	var wheel := site.content.find_child("Wheel", true, false) as Node3D
	var center := site.to_local(wheel.global_position)
	var at := pad
	var closest := INF
	for i: int in 42:
		if at.distance_to(goal) <= 3.0:
			break
		var marks := route.guide(at, goal)
		if marks.is_empty():
			break
		at = marks[0].origin
		var point := site.to_local(at)
		closest = minf(closest, Vector2(point.x - center.x, point.z - center.z).length())
	assert_lt(at.distance_to(goal), 3.0, "follow the marks to the block")
	assert_gt(closest, 12.5, "room past the bucket teeth (11.3 m)")
	route.field.hex_water.fill(1)
	assert_true(route.guide(pad, goal).is_empty(), "the detour still checks the ground")
	route._sites.purpose.site = -1
	assert_eq(route._around_site(pad, goal), Vector3.ZERO, "leave the rig behind on departure")


func test_spring_terraces_from_the_ship_to_the_block_back_to_the_bench_and_then_to_the_dome() -> void:
	await _walk_ochre(false)


func test_bench_cut_from_the_paid_wind_pump_to_the_first_marked_block_then_the_scale() -> void:
	await _walk_ochre(true)


func _walk_ochre(quarry: bool) -> void:
	guide.set_process(false)
	var grid := SphereGrid.for_freq(32, 10.0)
	var terrain := SphereTerrain.new(grid)
	guide._objectives = yard.objectives
	var route := guide._route
	route.field = SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()))
	route.terrain = terrain
	var site := SitePrefab.new()
	add_child_autofree(site)
	site.planet_id = "ochre"
	site.global_transform = terrain.reserve_site(100, 72.0).transform
	site.builder = func(holder: Node3D, stage: int, restored: float) -> Node3D:
		if quarry:
			return OchreSites.build("hub_base", holder, stage, restored, {"hub_index": 3, "hub": {"variant": "bench"}})
		return OchreSites.build("oasis", holder, stage, restored, {"hub_index": 2})
	site.build()
	route._sites = autofree(OrbitSites.new())
	route._sites.sm = autofree(SiteManager.new())
	route._sites.sm.planet_id = "ochre"
	route._sites.sm.prefabs = [null, null]
	if quarry:
		route._sites.sm.prefabs.append(null)
	route._sites.sm.prefabs.append(site)
	route._sites.purpose = autofree(HubPurpose.new())
	route._sites.purpose.site = 3 if quarry else 2
	if quarry:
		route.space = site.get_world_3d().direct_space_state
		var street := site.to_global(Vector3(69.3, 0, 35.1))
		var spot := site.to_global(Vector3(-5.55, 0, 2.05))
		assert_eq(route.terrace_turn(street, spot), Vector3.ZERO, "the first bench still uses the ordinary street")
		site.set_stage(2)  # the repaired truck has all four wheels
	var ship := ShipModel.new()
	site.add_child(ship)
	ship.position = Vector3(0, 0, -7.8)
	ship.build(5)
	ship.set_lift(0.0)
	HubHop.set_solid(ship, true)
	await get_tree().physics_frame
	# Physical positions from the Spring landing and paid Wind Pump.
	var at := site.to_global(Vector3(7.19, 0, -4.88) if quarry else Vector3(4.5, 0, -4.8))
	var stops := [Vector3(-43.82, 0, -44.26), Vector3(-4.3, 0, 3.6), Vector3(-17.5, 0, 6.5)]
	if quarry:
		stops = [Vector3(7.27, 0, -63.24), Vector3(6, 0, 3.6)]
	var pilot := SphereShape3D.new()
	pilot.radius = Patch.BODY_R
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = pilot
	q.collision_mask = PhysLayers.SOLID
	var space := site.get_world_3d().direct_space_state
	if not quarry:
		# Walk the same body straight through all three retaining walls.
		for i: int in OchreSites.TERRACE_PATHS:
			var axis := Vector3.RIGHT.rotated(Vector3.UP, -TAU * i / 40.0)
			var entrance := site.to_global(axis * 13.9 + Vector3.UP * 0.8)
			q.transform = Transform3D(Basis(), entrance)
			q.motion = site.to_global(axis * 28 + Vector3.UP * 0.8) - entrance
			assert_eq(space.cast_motion(q)[0], 1.0, "open terrace crossing %d" % i)
	var orbit_save := GameState.orbit
	GameState.orbit = {"schema": 1}
	if quarry:
		route.space = space
		var scale := site.to_global(Vector3(6, 0, 3.6))
		var outside := site.to_global(Vector3(90.4, 0, -14.8))
		assert_eq(route.terrace_turn(outside, scale), Vector3.ZERO, "use the land route until we reach the quarry rim")
	for local: Vector3 in stops:
		if local.x == -17.5:
			# Installing the solid bench changes the path to the Dome.
			var holder := Node3D.new()
			site.add_child(holder)
			holder.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-6, 0, 3.6))
			var far: FarYard = autofree(FarYard.new())
			FarYard.mark_built(2, "bench")
			far._stand(2, "bench", holder)
			await get_tree().physics_frame
			at = site.to_global(Vector3(-3, 0, 3.4))
		var goal := site.to_global(local)
		# The console sits on the Dome wall. E works from the planting bed.
		var reach := HubPurpose.LANDMARK_REACH_M if local.x == -17.5 else GuideLight.ARRIVAL_M
		yard.objectives.spot = goal
		for i: int in 45:
			if at.distance_to(goal) <= reach:
				break
			bot.target.global_position = at
			bot.snap_to_target()
			guide._sample(at)
			var next := goal if guide._hit != null else at
			if not guide._marks.is_empty():
				next = guide._marks[-1].origin
			if next == at:
				break
			q.transform = Transform3D(Basis(), at + at.normalized() * 0.8)
			q.motion = next - at
			if space.cast_motion(q)[0] < 1.0:
				GameState.orbit = orbit_save
				fail_test("Lumi cannot follow the arrows from %s to %s" % [site.to_local(at), site.to_local(next)])
				return
			at = next
			guide._marks.clear()  # consumed all three as the follow camera would
		assert_lte(at.distance_to(goal), reach, "walk to %s, stopped at %s" % [local, site.to_local(at)])
	GameState.orbit = orbit_save


func test_turn_marker_owns_the_route_behind_the_camera() -> void:
	var camera := yard.get_viewport().get_camera_3d()
	var at := bot.target.global_position
	var step := Transform3D(Basis(Vector3.UP, PI), at + Vector3.BACK * 2.5)
	guide._marks.append(step)
	guide._age = 1.9
	guide._check = 30.0
	camera.look_at(at, Vector3.UP)
	assert_true(camera.is_position_in_frustum(step.origin), "visible across the lower edge like the landing pad")
	guide._project(camera, at)
	assert_false(guide.visible, "the fan would land over the player's shoulders")
	assert_null(bot._guide_target)
	guide._director.guide_spoke.emit("Turn around")
	guide._check = 30.0
	guide._objectives = yard.objectives
	guide._process(GuideLight.SHOW_S + 1.0)
	assert_eq(guide._marks.size(), 1, "waiting to turn never consumes a step")
	camera.position = at + Vector3(0, 4, -8)
	camera.look_at(at, Vector3.UP)
	guide._process(0.1)
	guide._process(0.31)
	assert_true(guide.visible)
	assert_lt(guide._age, 0.4)
	assert_eq(bot._guide_target, step.origin)
	assert_gt(guide._corner, 0)
	camera.position = at + Vector3(0, 4, 8)
	camera.look_at(at, Vector3.UP)
	guide._project(camera, at)
	assert_false(guide.visible, "turning away clears the previous mesh immediately")
	assert_null(bot._guide_target)


func test_first_sweep_stays_visible_beside_lumi_once_the_first_pickup_turns_him() -> void:
	var camera := yard.get_viewport().get_camera_3d()
	var at := bot.target.global_position
	camera.position = at + Vector3(0.0, 6.0, 6.0)
	camera.look_at(at, Vector3.UP)
	var size := camera.get_viewport().get_visible_rect().size
	guide._objectives = yard.objectives
	yard.objectives.target_hex = 1
	yard.objectives._local_sweep._cell = 1
	var cases := {
		Vector2(0.15, 0.56): true,   # left of the bench at the first pickup
		Vector2(0.84, 0.65): true,   # a similar sweep to the right
		Vector2(0.5, 0.56): false,   # over Lumi
		Vector2(0.15, 0.74): false,  # prompt height
		Vector2(-0.1, 0.56): false,  # off screen
	}
	for uv: Vector2 in cases:
		var contact := camera.project_position(size * uv, 7.0)
		assert_gt(contact.z, at.z, "the camera is looking slightly past the pile")
		guide._hit = contact
		guide._goal = contact - Vector3.UP * 0.27
		yard.objectives._local_sweep._spot = guide._goal
		guide._project(camera, at)
		assert_eq(guide.visible, cases[uv], "contact at %s" % uv)
		guide._goal = at + Vector3.FORWARD  # a machine with its facing edge at the same position
		guide._project(camera, at)
		assert_false(guide.visible)


func test_side_target_outside_view_does_not_cast_a_stray_laser() -> void:
	yard.objectives.spot = bot.target.position + Vector3(11.8, 0, -0.1)
	var camera := yard.get_viewport().get_camera_3d()
	camera.fov = 25
	guide._process(0.1)
	assert_not_null(guide._hit, "the machine is in reach of the lamp")
	assert_false(guide.visible)
	camera.look_at(yard.objectives.spot, Vector3.UP)
	guide._process(0.2)
	assert_true(guide.visible)


func test_top_bearing_and_command_take_junos_first_safe_step_past_a_wall(side: float = use_parameters([0.0, 0.68, -0.68])) -> void:
	guide.set_process(false)
	var grid := SphereGrid.for_freq(32)
	var ground := SphereTerrain.new(grid)
	var pad := ground.ground(Vector3.FORWARD)
	ground.service_road(Vector3.RIGHT, pad, 6.0, 34.0)
	yard.field = SphereField.new(grid, ground, SphereCells.new(grid.cell_count()))
	var at := ground.ground(ground.service_mid)
	var ahead := Vector3.UP.cross(at.normalized())
	bot.target.position = at
	bot.position = at + Vector3.UP
	yard.objectives.walk = pad
	yard.objectives.spot = pad
	var marker := Waypoint.new()
	yard.add_child(marker)
	marker.set_process(false)
	marker.world = yard
	yard.objectives.waypoint = marker
	marker._raw = pad
	var wall := StaticBody3D.new()
	yard.add_child(wall)
	wall.collision_layer = PhysLayers.PROP
	# A centre ray misses the offset boxes but Lumi's half-metre body clips them.
	wall.position = at + ahead * 1.6 + at.normalized() * 0.7 + Vector3.UP * side
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.8
	shape.shape = box
	wall.add_child(shape)
	await get_tree().physics_frame
	guide._process(0.1)
	assert_eq(marker._destination_name(pad), "Garden Row")
	var aim := marker.walk_heading(at, pad)
	assert_false(guide._marks.is_empty())
	if not guide._marks.is_empty():
		assert_eq(aim, guide._marks[0].origin)
	assert_lt((aim - at).normalized().dot(ahead), 0.97, "turn before the wall")
	assert_eq(marker._raw, pad, "the final destination still owns the distance")
	var sale := ground.ground(Vector3.LEFT)
	marker._raw = sale
	assert_eq(marker._destination_name(sale), "", "do not label the scale Garden Row")
	assert_eq(marker.walk_heading(at, sale), sale, "a delivery interrupts road guidance immediately")


## Its buffers are written over by hand, so their layout must be the engine's.
func test_the_light_keeps_one_mesh_and_writes_it_in_the_engines_layout() -> void:
	guide._process(0.1)
	guide._process(0.3)
	assert_true(guide.visible)
	var mesh := guide.mesh as ArrayMesh
	assert_eq(mesh.get_surface_count(), 1)
	var format := mesh.surface_get_format(0)
	var corners := mesh.surface_get_array_len(0)
	assert_eq(corners, guide._spots.size())
	assert_eq(RenderingServer.mesh_surface_get_format_vertex_stride(format, corners), 12)
	assert_eq(RenderingServer.mesh_surface_get_format_attribute_stride(format, corners), GuideLight.LOOK)
	assert_eq(RenderingServer.mesh_surface_get_format_offset(format, corners, Mesh.ARRAY_TEX_UV), 4)
	assert_eq(RenderingServer.mesh_surface_get_format_offset(format, corners, Mesh.ARRAY_TEX_UV2), 12)
	for i: int in range(guide._corner, corners):
		assert_eq(guide._spots[i], guide._spots[guide._corner - 1], "a corner not in use covers nothing")
	assert_true(guide.custom_aabb.has_volume() or guide.custom_aabb.has_surface())
	var rid := mesh.get_rid()
	guide._process(0.1)
	assert_eq(guide.mesh.get_rid(), rid)
