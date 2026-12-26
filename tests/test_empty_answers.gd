extends GutTest
## Losing the yard while a job is in progress. Exercise the real landmark lookup, including its
## empty answer between SitePrefab.build() starting and the new content standing.

const ClockPost := preload("res://planet/planets/anvil/fun/clock.gd")
const Counter := preload("res://planet/planets/anvil/fun/counter.gd")
const Gardens := preload("res://planet/planets/anvil/fun/gardens.gd")
const Life := preload("res://planet/planets/anvil/fun/life.gd")
const Spotless := preload("res://planet/planets/anvil/fun/spotless.gd")


class World extends Node3D:
	var orbit: SliceOrbit
	var field: SphereField
	var patch: Patch
	var interactables: Interactables


class Yard extends HubPurpose:
	var reads: int = 0
	var leave_on_miss: bool = false

	func landmark(i: int) -> Dictionary:
		reads += 1
		var mark: Dictionary = super(i)
		if mark.is_empty() and leave_on_miss:
			set_deferred("site", -1)  # the director has not noticed the departure yet
		return mark


class TideJobs extends "res://planet/planets/tidewell/island_jobs.gd":
	var saved: Dictionary = {}
	var plans: int = 0

	func _state() -> Dictionary:
		return saved

	func _plan_spots() -> Array:
		plans += 1
		await get_tree().process_frame
		_purpose.sm.prefab(_site).is_built = false
		return [[5.0, 100.0, 3.0, 8]]

	# Leave out the terrain and models. Use the real spot and dock registration.
	func _dock_point(foot: Vector3) -> Vector3:
		return foot + Vector3.RIGHT

	func _make_room(_at: Vector3) -> void:
		pass

	func _dress(_k: int) -> void:
		pass

	func _dress_dock() -> void:
		pass


class SnowGame extends "res://planet/planets/rime/jobs/rime_job.gd":
	func plan() -> Array:
		await get_tree().process_frame
		return [[2.0, 100.0, 4.0, 7]]

	func lay_out() -> void:
		await get_tree().process_frame


class SnowJobs extends "res://planet/planets/rime/jobs/rime_jobs.gd":
	var saved: Dictionary = {}

	func _state() -> Dictionary:
		return saved

	func _new_job(_id: String) -> Node3D:
		return SnowGame.new()


class NoRoom extends "res://planet/planets/anvil/fun/life.gd":
	func _in_yard(i: int, _key: String, _wish_m: float) -> Vector3:
		await get_tree().process_frame
		fun.purpose.sm.prefab(i).is_built = false
		return Vector3.ZERO


var _flags: Dictionary
var _world: World
var _purpose: Yard
var _prefab: SitePrefab


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}
	_world = add_child_autofree(World.new())
	_world.process_mode = Node.PROCESS_MODE_DISABLED
	_world.interactables = autofree(Interactables.new())
	_purpose = autofree(Yard.new())
	_purpose.sm = autofree(SiteManager.new())
	_prefab = SitePrefab.new()
	_world.add_child(_prefab)
	_prefab.position = Vector3.UP * 100.0
	_replace_content()


func after_each() -> void:
	GameState.flags = _flags


func _replace_content() -> void:
	if _prefab.content != null:
		_prefab.content.free()
	_prefab.content = Node3D.new()
	_prefab.add_child(_prefab.content)
	_prefab.is_built = true


func _at(i: int) -> void:
	_purpose.site = i
	_purpose.sm.prefabs.resize(i + 1)
	_purpose.sm.prefabs[i] = _prefab


func _plan_at(i: int) -> TideJobs:
	_at(i)
	var jobs := TideJobs.new()
	_world.add_child(jobs)
	jobs._purpose = _purpose
	jobs._site = i
	jobs._step = TideJobs._step_of(i)
	assert_true(_purpose.landmark(i).has("pos"))
	await jobs._arrive()
	assert_false(jobs._laying_out)
	assert_null(jobs._play)
	assert_true(jobs._nodes.is_empty())
	assert_null(jobs._dock)
	assert_eq(jobs.saved["spots"], [[5.0, 100.0, 3.0, 8]])
	return jobs


func test_terns_wait_for_the_landmark_before_building_nests() -> void:
	var jobs := await _plan_at(9)
	assert_eq(jobs._step["play"], "terns")


func test_valves_wait_for_the_landmark_before_building_the_board() -> void:
	var jobs := await _plan_at(10)
	assert_eq(jobs._step["play"], "valves")


func test_freight_retries_the_saved_plan_and_registers_one_dock() -> void:
	var jobs := await _plan_at(7)
	assert_eq(jobs._step["carry"], "bring")
	assert_true(_world.interactables._items.is_empty())
	_prefab.is_built = true
	jobs._process(1.0)
	await wait_process_frames(2)
	jobs._process(1.0)
	assert_false(jobs._laying_out)
	assert_eq(jobs.plans, 1)
	assert_eq(jobs._nodes.size(), 1)
	assert_not_null(jobs._dock)
	assert_eq(_world.interactables._items.size(), 2, "one spot and one dock")


func _snow_jobs() -> SnowJobs:
	_at(14)
	var jobs := SnowJobs.new()
	_world.add_child(jobs)
	jobs._purpose = _purpose
	jobs._site = _purpose.site
	jobs._step = SnowJobs._step_of(14, "rime")
	return jobs


func test_rime_discards_an_interrupted_plan_then_retries() -> void:
	var jobs := _snow_jobs()
	get_tree().process_frame.connect(func() -> void: _prefab.is_built = false, CONNECT_ONE_SHOT)
	await jobs._arrive()
	assert_null(jobs.game)
	assert_false(jobs._laying_out)
	assert_false(jobs.saved.has("spots"))
	_prefab.is_built = true
	await jobs._arrive()
	assert_not_null(jobs.game)
	assert_eq(jobs.saved["spots"], [[2.0, 100.0, 4.0, 7]])


func test_rime_replaces_a_half_built_game_even_back_at_the_same_site() -> void:
	var jobs := _snow_jobs()
	var saved := [[3.0, 100.0, 1.0, 11]]
	jobs.saved["spots"] = saved
	get_tree().process_frame.connect(_replace_content, CONNECT_ONE_SHOT)
	await jobs._arrive()
	assert_null(jobs.game)
	assert_false(jobs._laying_out)
	assert_same(jobs.saved["spots"], saved)
	await jobs._arrive()
	assert_not_null(jobs.game)
	assert_same(jobs.saved["spots"], saved)


func _anvil(part: FunPart, i: int = 2) -> void:
	_at(i)
	part.world = _world
	part.fun = autofree(AnvilFun.new())
	part.fun.world = _world
	part.fun.site = i
	part.fun.purpose = _purpose
	_world.add_child(part)
	_prefab.is_built = false


func test_a_search_gets_the_real_landmark_once_the_yard_stands() -> void:
	var part := FunPart.new()
	_anvil(part)
	get_tree().process_frame.connect(func() -> void: _prefab.is_built = true, CONNECT_ONE_SHOT)
	var mark: Dictionary = await part.wait_for_landmark(2)
	assert_eq(_purpose.reads, 2)
	assert_eq(mark, _purpose.landmark(2))
	assert_true(mark.has("pos"))


func test_clock_never_falls_back_to_open_land_on_departure() -> void:
	var clock := ClockPost.new()
	_anvil(clock)
	_purpose.leave_on_miss = true
	await clock._build_post(2)
	assert_eq(_purpose.site, -1)
	assert_eq(clock.fun.site, 2, "still between director polls")
	assert_null(clock._clock)
	assert_true(AnvilFun.state("spots").is_empty())


func test_counter_releases_its_search_when_the_yard_goes() -> void:
	var counter := Counter.new()
	_anvil(counter)
	_purpose.leave_on_miss = true
	await counter._hang(2, false)
	assert_eq(_purpose.site, -1)
	assert_false(counter._hanging)
	assert_true(AnvilFun.state("spots").is_empty())
	assert_false(AnvilFun.state("counter").has("hung_t"))


func test_lantern_shelf_cannot_commit_a_position_after_leaving() -> void:
	var gardens := Gardens.new()
	_anvil(gardens, Gardens.SHELF_SITE)
	_purpose.leave_on_miss = true
	await gardens._show_shelf()
	assert_eq(_purpose.site, -1)
	assert_false(gardens.st().has("shelf_at"))
	assert_true(gardens._kept.is_empty())


func test_life_defers_the_yard_search_until_the_landmark_stands() -> void:
	var life := Life.new()
	_anvil(life)
	life._site = 2
	var at: Vector3 = await life._in_yard(2, "life_mugs", 22.0)
	assert_eq(at, Vector3.ZERO)
	assert_eq(_purpose.reads, 1)


func test_life_checks_again_after_searching_the_yard() -> void:
	var life := NoRoom.new()
	_anvil(life)
	life._site = 2
	_prefab.is_built = true
	var spot: Dictionary = await life._find(2, "life_mugs", life._table(2)[0])
	assert_true(spot.is_empty())
	assert_true(AnvilFun.state("spots").is_empty())
	assert_eq(_purpose.reads, 1)


func test_closing_skips_steam_and_rotors_during_a_rebuild() -> void:
	var spotless := Spotless.new()
	_anvil(spotless)
	_prefab.content.add_child(AnvilRotor.new())
	var before: int = get_tree().get_processed_tweens().size()
	spotless._run_down(2)
	assert_eq(_purpose.reads, 1)
	assert_eq(get_tree().get_processed_tweens().size(), before)
