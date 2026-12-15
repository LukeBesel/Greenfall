extends GutTest
## The first tenth of Verdance belongs to the whole crew. The visible
## goal completion, never a count on load, starts Juno's response.

class Survey extends OrbitSites:
	var clean := 872

	func planet_fraction() -> float:
		return float(clean) / 8726.0


class Yard extends Node3D:
	var goals: Goals
	var orbit: SliceOrbit
	var menu := false

	func any_modal_open() -> bool:
		return menu


var _old: Array
var _yard: Yard
var _guide: GlimDirector
var _life: Flutter


func before_each() -> void:
	_old = [GameState.to_dict(), CradleMode.profile, Settings.reduced_motion]
	CradleMode.profile = CradleMode.default_profile()
	Settings.reduced_motion = false
	GameState.new_game()
	GameState.flags["verdance_repair_route"] = true
	_yard = add_child_autofree(Yard.new())
	_yard.goals = Goals.new()
	_yard.add_child(_yard.goals)
	_yard.goals.driven = true
	_yard.goals.world = _yard
	_yard.goals.chain = _yard.goals.cfg.goals.filter(func(g: Dictionary) -> bool: return g.id in ["pct_17", "pct_21"])
	_guide = autofree(GlimDirector.new())
	_guide.world = _yard
	_guide.bot = GlimBot.new()
	_yard.add_child(_guide.bot)
	_guide.bot.transform = Transform3D(SphereGrid.frame(Vector3.LEFT), Vector3.LEFT * 1840.0)
	_yard.goals.completed.connect(_guide._on_goal)
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.terrain = SphereTerrain.new(SphereGrid.new())
	_life = Flutter.new()
	_yard.add_child(_life)
	_life.setup(_yard, globe)
	_life.set_process(false)


func after_each() -> void:
	GameState.from_dict(_old[0])
	CradleMode.profile = _old[1]
	Settings.reduced_motion = _old[2]


func test_a_remote_crew_can_start_the_flock_and_it_waits_for_play() -> void:
	var bot := _guide.bot
	_yard.orbit = autofree(SliceOrbit.new())
	var survey: Survey = autofree(Survey.new())
	_yard.orbit.sites = survey
	_yard.goals.driven = false
	assert_eq(_yard.goals.check(), -1, "872 of 8,726 is just short")
	assert_false(_guide._first_flock)
	survey.clean += 1
	_guide._on_cleaned(0, Vector3.RIGHT * 1840.0, BigNum.zero())
	assert_eq(bot._joy, 0.0)
	assert_eq(_yard.goals.check(), 0)
	_yard.goals.driven = true
	assert_true(_guide._first_flock)
	_yard.menu = true
	_guide._welcome_flock()
	assert_null(_life.get_node_or_null("FirstFlock"))
	_yard.menu = false
	_guide._welcome_flock()
	assert_gt(bot._joy, 0.0)
	var flock := _life.get_node("FirstFlock") as MultiMeshInstance3D
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(flock.multimesh.visible_instance_count, 4)
	assert_eq(flock.multimesh.mesh, _life._bfly.multimesh.mesh)
	assert_gt(flock.global_basis.y.normalized().dot(Vector3.LEFT), 0.99)
	assert_lt(flock.global_position.distance_to(bot.global_position), 2.0)
	_yard.goals.complete(0)
	_yard.goals.complete(1)
	assert_false(_guide._first_flock, "no second flight at 13%")
	await flock.tree_exited
	await get_tree().process_frame  # queue_free completes after the exit signal
	assert_false(is_instance_valid(flock))
	assert_eq(_life.get_child_count(), 2, "only the ordinary daytime and nighttime wildlife remain")


func test_a_local_clear_and_night_goal_share_one_wing_lift() -> void:
	_life._night = 1.0
	var bot := _guide.bot
	_guide._on_cleaned(0, bot.global_position, BigNum.zero())
	bot._process(0.2)
	var joy := bot._joy
	assert_gt(joy, 0.0)
	_yard.goals.complete(0)
	_guide._welcome_flock()
	assert_eq(bot._joy, joy)
	var flock := _life.get_node("FirstFlock") as MultiMeshInstance3D
	assert_eq(flock.multimesh.mesh, _life._ffly.multimesh.mesh)
	assert_ne(flock.material_override, _life._fmat, "no fading out the whole planet's fireflies")


func test_reduced_motion_keeps_the_smile_only() -> void:
	Settings.reduced_motion = true
	_yard.goals.complete(0)
	_guide._welcome_flock()
	var bot := _guide.bot
	bot._process(0.1)
	assert_eq(bot._joy, 0.0)
	assert_eq(bot._display.get_shader_parameter("cheer"), 1.0)
	assert_null(_life.get_node_or_null("FirstFlock"))


func test_silent_continue_and_other_worlds_stay_quiet() -> void:
	_yard.goals.quiet = true
	_yard.goals.complete(0)
	assert_false(_guide._first_flock)
	_yard.goals.quiet = false
	_yard.goals.complete(0)
	assert_false(_guide._first_flock, "already earned")
	_yard.goals.load_chain()
	CradleMode.current_world()["planet"] = "ochre"
	_yard.goals.chain = [{"id": "pct_17"}]
	_guide._on_goal(0)
	assert_false(_guide._first_flock)
