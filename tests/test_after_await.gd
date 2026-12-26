extends GutTest
## A wait does not keep the scene it started in. These fixtures leave the old objects
## alive so a validity check alone cannot accidentally pass the regression tests.

const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")


class Stage extends Node3D:
	var patch: Node3D
	var launching := false
	var district_name := "Test"
	var hex_levels: HexLevels


class CameraRoll extends PhotoAlbum:
	signal drawn
	var writes := 0

	func _render() -> Image:
		await drawn
		return Image.create(1, 1, false, Image.FORMAT_RGB8)

	func _save_async(_img: Image, _path: String) -> void:
		writes += 1


class Works extends LateWorks:
	var checks := 0

	func blocked(_p: Vector3) -> bool:
		checks += 1
		return false


class Pilot extends Patch:
	var steps := 0

	func step_out_of_buildings() -> void:
		steps += 1


class Towns extends SiteManager:
	var probes := 0
	var power_checks := 0

	func probe_cells(_i: int, _p: SitePrefab) -> int:
		probes += 1
		return 0

	func _power_of(_i: int) -> StreetPower:
		power_checks += 1
		return null


var _kept: Array
var _world: Stage


func before_each() -> void:
	_kept = [GameState.flags, GameState.stats, GameState.current_hub, CradleMode.persist, PlanetCfg.current, Audio._sounds, Audio._fetched]
	GameState.flags = {}
	GameState.stats = {}
	CradleMode.persist = false
	_world = Stage.new()
	_world.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(_world)


func after_each() -> void:
	GameState.flags = _kept[0]
	GameState.stats = _kept[1]
	GameState.current_hub = _kept[2]
	CradleMode.persist = _kept[3]
	PlanetCfg.current = _kept[4]
	Audio._sounds = _kept[5]
	Audio._fetched = _kept[6]


func test_a_picture_cannot_be_adopted_by_the_next_album() -> void:
	var roll := CameraRoll.new()
	roll.world = _world
	_world.add_child(roll)
	roll.capture("before")
	GameState.current_hub += 1
	roll.drawn.emit()
	assert_false(roll._busy)
	assert_false(GameState.flags.has("album"))
	roll.capture("before")
	PlanetCfg.current = "anvil" if PlanetCfg.current != "anvil" else "rime"
	roll.drawn.emit()
	assert_false(GameState.flags.has("album"), "the same hub number on another planet")
	roll.capture("before")
	GameState.flags = {}  # Continue on the same planet
	roll.drawn.emit()
	assert_false(GameState.flags.has("album"))
	roll.capture("before")
	_world.remove_child(roll)
	roll.drawn.emit()
	assert_eq(roll.writes, 0)
	assert_false(GameState.stats.has("album_shots"))
	_world.add_child(roll)
	roll.capture("before")
	roll.drawn.emit()
	assert_eq(roll.writes, 1, "a cancelled shot can be taken again")
	assert_true(PhotoAlbum.has_shot(GameState.current_hub, "before"))


func test_settled_colliders_do_not_move_a_replacement_pilot() -> void:
	var town := Towns.new()
	var site := SitePrefab.new()
	var works := Works.new()
	var first := Pilot.new()
	var second := Pilot.new()
	_world.add_child(town)
	town.add_child(site)
	_world.add_child(works)
	_world.add_child(first)
	_world.add_child(second)
	works.world = _world
	town.prefabs = [site]
	town.focus_node = first
	_world.patch = first
	works._step_clear(site)
	town._let_lumi_out(site)
	_world.patch = second
	town.focus_node = second
	for k: int in 4:
		await get_tree().physics_frame
	assert_eq(works.checks, 0)
	assert_eq(first.steps + second.steps, 0)
	works._step_clear(site)
	second.cine_hold = true
	town._let_lumi_out(site)
	for k: int in 4:
		await get_tree().physics_frame
	assert_eq(works.checks, 1, "the current pilot gets the usual collision check")
	town.remove_child(site)
	second.cine_hold = false
	await get_tree().process_frame
	assert_eq(second.steps, 0, "the town went away during the scene")
	town.add_child(site)
	await town._let_lumi_out(site)
	assert_eq(second.steps, 1)


func test_retired_town_releases_held_bodies_and_cannot_take_power() -> void:
	var town := Towns.new()
	var site := SitePrefab.new()
	var body := StaticBody3D.new()
	town.globe = Node3D.new()
	_world.add_child(town.globe)
	town.globe.add_child(town)
	town.add_child(site)
	site.content = Node3D.new()
	site.add_child(site.content)
	site.content.add_child(body)
	town.prefabs = [null, site]
	town.levels = PackedInt32Array([1, 1])
	town.cells = SphereCells.new(1)
	town._attach_power(1, site)
	town._reprobe(1, site)
	town._probe_footprints(1, site)
	assert_eq(body.disable_mode, CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE)
	town.prefabs.clear()
	_world.hex_levels = HexLevels.new()
	_world.add_child(_world.hex_levels)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(town.power_checks, 0)
	assert_eq(town.probes, 0)
	assert_eq(body.disable_mode, CollisionObject3D.DISABLE_MODE_REMOVE)
	assert_false(town.probed.has(1))


func test_leaving_during_the_sparks_keeps_the_repair_pending() -> void:
	var director := GlimDirector.new()
	director.world = _world
	_world.add_child(director)
	_world.patch = Node3D.new()
	_world.add_child(_world.patch)
	var stuck: GlimBot = GlimDirector.cling_to(_world)
	director.play_repair()
	assert_true(director._moment)
	_world.remove_child(_world.patch)
	await get_tree().create_timer(0.6).timeout
	assert_false(director._moment)
	assert_true(stuck.broken)
	assert_true(GameState.flags.get("glim_repair_pending", false))
	assert_false(Glim.is_found())
	_world.add_child(_world.patch)


class Jobs extends Node:
	var _purpose: HubPurpose
	var _site := 1


class Receiver extends "res://planet/planets/rime/jobs/memos.gd":
	var sky_count := 0

	func state() -> Dictionary:
		return {"dishes": []}

	func _count_signals() -> void:
		pass

	func _put_receiver() -> void:
		pass

	func _put_sky_dish() -> void:
		sky_count += 1

	func _put_dish(_k: int) -> void:
		pass

	func _put_cable(_k: int) -> void:
		pass

	func _dress() -> void:
		pass


class Flight extends "res://planet/planets/rime/jobs/balloons.gd":
	var camera: SphereCam

	func _cam() -> SphereCam:
		return camera


func _jobs() -> Jobs:
	var owner_ := Jobs.new()
	_world.add_child(owner_)
	owner_._purpose = autofree(HubPurpose.new())
	owner_._purpose.site = 1
	var town := Towns.new()
	_world.add_child(town)
	owner_._purpose.sm = town
	town.prefabs = [null, _town(town)]
	return owner_


func _town(town: Towns) -> SitePrefab:
	var site := SitePrefab.new()
	town.add_child(site)
	site.content = RimeHubSite.new()
	site.add_child(site.content)
	site.is_built = true
	return site


func test_same_site_new_yard_discarded_before_placing_the_relay_dish() -> void:
	var jobs := _jobs()
	var town := jobs._purpose.sm as Towns
	var job := Receiver.new()
	jobs.add_child(job)
	job.setup(jobs, _world, {})
	var former: RimeHubSite = job.base()
	job.lay_out()
	town.prefabs[1] = _town(town)
	await get_tree().process_frame
	assert_true(former.is_inside_tree(), "the old base has not been freed")
	assert_eq(job.sky_count, 0, "no second half built against another yard")
	await job.lay_out()
	assert_eq(job.sky_count, 1, "an uninterrupted visit finishes")


func test_balloon_camera_waits_for_a_real_landmark() -> void:
	var jobs := _jobs()
	var site: SitePrefab = jobs._purpose.sm.prefab(1)
	site.is_built = false
	_world.patch = Node3D.new()
	_world.add_child(_world.patch)
	_world.patch.position = Vector3(0, 10, 0)
	var flight := Flight.new()
	jobs.add_child(flight)
	flight.setup(jobs, _world, {})
	flight.camera = autofree(SphereCam.new())
	var initial: Basis = flight.camera.frame
	assert_eq(flight.landmark_foot(), Vector3.ZERO)
	flight._show_view(0.1)
	assert_eq(flight.camera.frame, initial)
	site.is_built = true
	assert_eq(flight.landmark_foot(), Vector3(-9, 0, -6))
	flight._show_view(0.1)
	assert_ne(flight.camera.frame, initial)


class Coast extends Node:
	var calls := 0

	func circles(_dir: Vector3, _m: float) -> Array:
		calls += 1
		if calls == 1:
			get_parent().remove_child(self)
			OS.delay_usec(Lane.LOOK_USEC + 1)  # force the next slice of this otherwise tiny search
		return []


class Mail extends "res://planet/planets/tidewell/mail_run.gd":
	signal planned

	func _look_at_sea() -> void:
		var grid := SphereGrid.for_freq(4, GlobeSpec.HEX_M)
		lane = Lane.new()
		lane.setup(grid, SphereCells.new(grid.cell_count()), grid.radius_m)

	func _plan() -> Dictionary:
		await planned
		return {}


class Song extends "res://planet/planets/tidewell/song_run.gd":
	signal planned

	func _plan() -> Dictionary:
		await planned
		return {}


func test_lane_does_not_call_a_retired_field_on_the_next_slice() -> void:
	var mail := Mail.new()
	_world.add_child(mail)
	mail._look_at_sea()
	var coast := Coast.new()
	_world.add_child(coast)
	mail.lane.solids = coast.circles
	var path := PackedInt32Array([0, 1, 2, 3, 4])
	await mail.lane._shut_solids(path, 0, 4, get_tree())
	assert_eq(coast.calls, 1)
	assert_false(mail.lane.here(mail))
	_world.add_child(coast)
	assert_true(mail.lane.here(mail))
	coast.free()
	assert_false(mail.lane.here(mail))


func test_an_interrupted_sea_search_cannot_skip_a_chapter_in_a_new_save() -> void:
	var mail := Mail.new()
	mail._world = _world
	_world.add_child(mail)
	var song := Song.new()
	song.mail = mail
	_world.add_child(song)
	assert_false(mail._hopping(), "no rocket or hop in this world")
	mail._lay_out()
	song._lay_out()
	GameState.flags = {}
	mail.planned.emit()
	song.planned.emit()
	assert_false(mail._laying)
	assert_false(song._laying)
	assert_false(mail.left_out)
	assert_false(GameState.stats.has(Mail.BOAT_STEP))
	assert_false(GameState.stats.has(Song.BOAT_STEP))
	_world.launching = true
	assert_true(mail._hopping())


func test_a_listed_whale_call_without_takes_does_not_start_a_player() -> void:
	var song := Song.new()
	_world.add_child(song)
	song.whale = Song.Whale.new()
	song.add_child(song.whale)
	Audio._sounds = Audio._sounds.duplicate()
	Audio._fetched = Audio._fetched.duplicate()
	Audio.override("tw_song_whale_far", [])
	assert_true(Audio.has_sound("tw_song_whale_far"))
	song._say_far("tw_song_whale_far", Vector3.ZERO, 0.0, 1.0)
	assert_null(song._far)


class Skiff extends Node3D:
	var lumi: Node3D


class DelayedLane extends "res://planet/planets/tidewell/mail_lane.gd":
	signal ready_to_land

	func find(a: int, b: int, _tree: SceneTree) -> PackedInt32Array:
		await ready_to_land
		return PackedInt32Array([a, b])


class Guide extends "res://planet/planets/tidewell/sea_guide.gd":
	var lays := 0

	func _lay() -> void:
		lays += 1


func test_cleared_boat_guide_discards_the_pending_line() -> void:
	var mail := Mail.new()
	_world.add_child(mail)
	var pending_lane := DelayedLane.new()
	var grid := SphereGrid.for_freq(4, GlobeSpec.HEX_M)
	pending_lane.setup(grid, SphereCells.new(grid.cell_count()), grid.radius_m)
	mail.lane = pending_lane
	var boat := Skiff.new()
	mail.boat = boat
	mail.add_child(boat)
	boat.lumi = Node3D.new()
	boat.add_child(boat.lumi)
	boat.lumi.global_position = grid.centers[0] * grid.radius_m
	var guide := Guide.new()
	guide.mail = mail
	mail.add_child(guide)
	guide.lead(grid.centers[1])
	guide.clear()
	pending_lane.ready_to_land.emit()
	assert_eq(guide.lays, 0)
	guide.lead(grid.centers[1])
	guide.clear()
	guide.lead(grid.centers[2])
	pending_lane.ready_to_land.emit()
	assert_eq(guide.lays, 0, "the guide is visible again but its destination has changed")
	assert_false(guide._looking)
	guide.lead(grid.centers[2])
	pending_lane.ready_to_land.emit()
	assert_eq(guide.lays, 1)
	assert_eq(guide._to, 2)
