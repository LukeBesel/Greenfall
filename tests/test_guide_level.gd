extends GutTest
## The guide's strength (Settings.guide_level), "Show me the way", the help for a player who is busy in
## the wrong place, and the way of Tidewell's mail boat. Normal is the game as it was.

const GuideLight := preload("res://systems/glim/glim_projection.gd")
const Route := preload("res://systems/glim/glim_route.gd")


class Card extends Objectives:
	var target := {"to": "place", "pos": Vector3(9, 3, 7)}
	var spot: Variant = null
	var task: Dictionary = {}

	func current() -> Dictionary:
		return task if not task.is_empty() else super.current()

	func step_target(_def: Dictionary) -> Dictionary:
		return target

	func _step_price() -> Dictionary:
		return {}

	func waypoint_target() -> Variant:
		return spot

	func guide_off() -> bool:
		return false


class World extends Node3D:
	var objectives: Objectives
	var patch: Node3D
	var field: HexField
	var hud: CanvasLayer
	var wren: Wren
	var tutorial: Tutorial
	var orbit: SliceOrbit
	var goals: Goals


class Pilot extends Patch:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


class Juno extends GlimDirector:
	var asked := 0
	var bar_free := true

	func say_lost() -> bool:
		asked += 1
		return bar_free


## The mail boat's two answers: the letter box behind an island, and the lane round it.
class MailBoat extends Node:
	var letter := Vector3(0, 0, -400)
	var lane := Vector3(28, 0, 0)

	func trail_target(_def: Dictionary) -> Variant:
		return letter

	func trail_way(_def: Dictionary) -> Variant:
		return lane


class LampRoad extends Node:
	func trail_target(_def: Dictionary) -> Variant:
		return Vector3(0, 0, -400)


const SELL := {"id": "power", "text": "Burn 3 bales", "desc": "Press {cube} for a bale.", "type": "stat", "key": "cubes_cashed", "target": 3}

var _saved: Dictionary
var _level: int
var _hud: int
var _subtitles: bool
var _planet: String
var _bar: Subtitles


func before_each() -> void:
	_saved = GameState.to_dict()
	_level = Settings.guide_level
	_hud = Settings.hud_mode
	_subtitles = Settings.subtitles_enabled
	_planet = PlanetCfg.current
	_bar = Subtitles.current
	GameState.new_game()
	PlanetCfg.current = "verdance"
	Settings.guide_level = Access.Guide.NORMAL
	Settings.hud_mode = Settings.HudMode.MINIMAL
	Settings.subtitles_enabled = true


func after_each() -> void:
	GameState.from_dict(_saved)
	Settings.guide_level = _level
	Settings.hud_mode = _hud
	Settings.subtitles_enabled = _subtitles
	PlanetCfg.current = _planet
	Subtitles.current = _bar


func _world(chain: Array = [SELL]) -> World:
	var w := World.new()
	add_child_autofree(w)
	var o := Card.new()
	autofree(o)
	o.world = w
	o.chain = chain
	o.revealed = true
	w.objectives = o
	return w


func _juno(w: World) -> Juno:
	var j := Juno.new()
	j.name = "GlimDirector"
	j.world = w
	w.add_child(j)
	j.set_process(false)
	return j


func _marker(w: World) -> Waypoint:
	var m := Waypoint.new()
	m.world = w
	w.add_child(m)
	m.set_process(false)
	w.objectives.waypoint = m
	return m


func _nudge(o: Objectives, seconds: float) -> void:
	for i: int in ceili(seconds / Objectives.REFRESH_S):
		o._nudge_tick(Objectives.REFRESH_S, o.current())


func _lost(o: Objectives, seconds: float) -> void:
	for i: int in ceili(seconds / Objectives.LOST_LOOK_S):
		o._lost_tick(Objectives.LOST_LOOK_S, o.current())


# --- The nudge --------------------------------------------------------------------------------------

func test_a_strong_guide_nudges_sooner_and_more_often() -> void:
	var o := _world().objectives
	_nudge(o, Objectives.NUDGE_STRONG_S + 2.0)
	assert_eq(o.nudges, 0, "Normal waits as before")
	Settings.guide_level = Access.Guide.STRONG
	_nudge(o, 1.0)
	assert_eq(o.nudges, 1, "read live")
	_nudge(o, Objectives.NUDGE_STRONG_GAP_S + 1.0)
	assert_eq(o.nudges, 2)


func test_only_a_strong_guide_has_a_hint_for_every_step() -> void:
	var w := _world()
	var o := w.objectives as Card
	assert_eq(o.stuck_hint(SELL), "")
	Settings.guide_level = Access.Guide.STRONG
	o.spot = Vector3(9, 3, 7)
	assert_eq(o.stuck_hint(SELL), tr("Follow the amber marker."))
	assert_eq(o.stuck_hint({"id": "a", "hint": "Under Base."}), "Under Base.")
	assert_eq(o.stuck_hint({"id": "haul", "hint": "Keep cleaning.", "wait_flag": "haul_rig"}), tr("Follow the amber marker."), "a waiting line is wrong once the wait is over")


# --- Lost but busy ---------------------------------------------------------------------------------

func test_juno_speaks_up_when_only_trash_moves() -> void:
	var w := _world()
	var o := w.objectives
	var juno := _juno(w)
	for i: int in int(Objectives.LOST_S) - 5:
		GameState.stats["junk_scooped"] = float(i)
		_lost(o, 1.0)
	assert_eq(juno.asked, 0)
	_lost(o, 10.0)
	assert_eq(o.lost_tips, 1)
	_lost(o, Objectives.LOST_GAP_S - 20.0)
	assert_eq(o.lost_tips, 1, "at most once in ten minutes")
	_lost(o, 30.0)
	assert_eq(o.lost_tips, 2)


func test_a_step_that_moves_is_not_lost() -> void:
	var w := _world([{"id": "hex_20", "type": "stat", "key": "hexes_cleaned", "target": 20}, SELL])
	var o := w.objectives
	var juno := _juno(w)
	for i: int in int(Objectives.LOST_S) * 2:
		GameState.stats["junk_scooped"] = float(i)
		_lost(o, 1.0)
	assert_eq(juno.asked, 0, "any trash is this step's job")
	o.step = 1
	for sale: int in 2:
		GameState.stats["cubes_cashed"] = float(sale + 1)
		_lost(o, Objectives.LOST_S - 10.0)
	assert_eq(juno.asked, 0, "each sale starts the wait again")


func test_coming_nearer_to_the_marker_is_getting_on() -> void:
	var w := _world()
	var o := w.objectives as Card
	var juno := _juno(w)
	w.patch = Pilot.new()
	w.add_child(w.patch)
	o.spot = Vector3(4000, 0, 0)
	for i: int in int(Objectives.LOST_S) + 60:
		w.patch.position.x += 5.0
		_lost(o, 1.0)
	assert_eq(juno.asked, 0)
	for i: int in int(Objectives.LOST_S) + 5:
		w.patch.position.z += 5.0 if i % 2 == 0 else -5.0
		_lost(o, 1.0)
	assert_eq(juno.asked, 1, "to and fro on one spot is not")
	o._lost_gap = 0.0
	_lost(o, Objectives.LOST_S * 2.0)
	assert_eq(juno.asked, 1, "and a player who left the game running is not lost")


func test_lost_follows_the_level_and_waits_for_the_bar() -> void:
	var w := _world()
	var o := w.objectives
	var juno := _juno(w)
	Settings.guide_level = Access.Guide.OFF
	_lost(o, Objectives.LOST_S * 2.0)
	assert_eq(juno.asked, 0)
	Settings.guide_level = Access.Guide.STRONG
	juno.bar_free = false
	_lost(o, Objectives.LOST_STRONG_S + 3.0)
	assert_gt(juno.asked, 0)
	assert_eq(o.lost_tips, 0)
	juno.bar_free = true
	_lost(o, 1.0)
	assert_eq(o.lost_tips, 1, "said as soon as the bar is free")


func test_a_wait_is_not_lost() -> void:
	var w := _world([{"id": "wait", "text": "Wait", "type": "stat", "key": "test_guide_level", "target": 1, "wait_flag": "test_guide_level_plans"}])
	var o := w.objectives as Card
	var juno := _juno(w)
	_lost(o, Objectives.LOST_S * 2.0)
	assert_eq(juno.asked, 0, "the plans come by themselves")
	GameState.flags["test_guide_level_plans"] = true
	o.target = {"to": "", "row": []}
	_lost(o, Objectives.LOST_S * 2.0)
	assert_eq(juno.asked, 0, "nor is a step without a place")
	o.target = {"to": "bench", "row": []}
	_lost(o, Objectives.LOST_S + 5.0)
	assert_eq(juno.asked, 1)


# --- Show me the way ---------------------------------------------------------------------------------

func _asker(w: World) -> GlimDirector:
	var d := GlimDirector.new()
	d.name = "GlimDirector"
	d.world = w
	w.add_child(d)
	d.set_process(false)
	var bar := Subtitles.new()
	w.add_child(bar)
	bar.set_process(false)
	return d


func test_juno_says_the_task_again_and_the_marker_swells() -> void:
	var w := _world([{"id": "bench2", "key": "test_guide_level", "target": 1}])
	var marker := _marker(w)
	var d := _asker(w)
	Glim.set_found(true)
	d.bot = autofree(GlimBot.new())
	var heard: Array[String] = []
	d.guide_spoke.connect(func(line: String) -> void: heard.append(line))
	GameState.flags["glim_guide"] = {"bench2": true}
	d.ask_way()
	d.ask_way()
	assert_eq(heard.size(), 2, "also when it was said before")
	assert_eq(heard[0], tr("Let's build a Bot Bay at the workbench. I could use a hand."))
	assert_eq(marker.pulses, 2)
	assert_true(w.objectives.way_shown())
	assert_true(marker.badge_stays())
	w.objectives.way_left_s = 0.0
	assert_false(marker.badge_stays())


func test_without_a_line_of_his_own_juno_reads_the_card() -> void:
	var w := _world([{"id": "glim", "text": "Repair", "desc": "It is on the pod.", "key": "test_guide_level", "target": 1}])
	var d := _asker(w)
	assert_eq(str(d.guide.task_again(w.objectives).get("text", "")), "It is on the pod.")


func test_before_juno_the_way_shows_without_a_voice() -> void:
	var w := _world()
	var marker := _marker(w)
	var d := _asker(w)
	Glim.set_found(false)
	w.patch = Pilot.new()
	w.add_child(w.patch)
	watch_signals(d)
	d.ask_way()
	assert_signal_not_emitted(d, "guide_spoke")
	assert_eq(marker.pulses, 1)
	assert_true(is_instance_valid(d._steps))
	if is_instance_valid(d._steps):
		d._steps.set_process(false)
	(w.objectives as Card).spot = Vector3(9, 3, 7)
	assert_eq(w.objectives.guide_target(), Vector3(9, 3, 7), "the trail has its goal")
	w.objectives.way_left_s = 0.0
	assert_null(w.objectives.guide_target(), "and none unasked")


# --- The marker --------------------------------------------------------------------------------------

func test_off_leaves_the_badge_without_swell_and_arrow() -> void:
	var w := _world()
	var marker := _marker(w)
	assert_false(marker.quiet() or marker.badge_stays(), "Normal is neither")
	Settings.guide_level = Access.Guide.OFF
	marker.pulse()
	assert_eq(marker.pulses, 0)
	assert_true(marker.quiet())
	w.objectives.way_left_s = 5.0
	assert_false(marker.quiet(), "a question gets its answer")
	w.objectives.way_left_s = 0.0
	Settings.guide_level = Access.Guide.STRONG
	assert_true(marker.badge_stays())


func test_the_mail_boat_steers_along_its_lane() -> void:
	var w := _world()
	(w.objectives as Card).task = {"id": "tw_mail_leg", "trail": "mail"}
	var marker := _marker(w)
	var boat := MailBoat.new()
	boat.add_to_group("planet_trail")
	w.add_child(boat)
	marker.set_target(boat.letter)
	assert_eq(marker.walk_heading(Vector3.ZERO, boat.letter), boat.lane)
	marker._lane_until = 0
	marker.set_target(Vector3(50, 0, 0))
	assert_eq(marker.walk_heading(Vector3.ZERO, Vector3(50, 0, 0)), Vector3(50, 0, 0), "another errand goes straight")


func test_other_trails_keep_the_straight_way() -> void:
	var w := _world()
	(w.objectives as Card).task = {"id": "lamps", "trail": "lamps"}
	var marker := _marker(w)
	var lamps := LampRoad.new()
	lamps.add_to_group("planet_trail")
	w.add_child(lamps)
	var at := Vector3(0, 0, -400)
	marker.set_target(at)
	assert_eq(marker.walk_heading(Vector3.ZERO, at), at)


# --- The trail ---------------------------------------------------------------------------------------

func test_the_trail_has_three_steps_and_the_long_one_eight() -> void:
	var at := Vector3.UP * 840.0
	var open := func(p: Vector3, stride: Vector3) -> Variant: return p + stride
	assert_eq(Route.steps(at, at + Vector3.FORWARD * 70.0, open).size(), Route.COUNT)
	assert_eq(Route.steps(at, at + Vector3.FORWARD * 70.0, open, false, false, GuideLight.LONG_COUNT).size(), 8)
	assert_eq(Route.new().count, Route.COUNT)


func test_junos_light_follows_the_level() -> void:
	var w := _world()
	var o := w.objectives as Card
	Glim.set_found(true)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	w.patch = Pilot.new()
	w.add_child(w.patch)
	w.patch.position = Vector3.UP * 1840.0
	cam.position = w.patch.position + Vector3(1, 4, 8)
	var d := _asker(w)
	d.bot = GlimBot.new()
	w.add_child(d.bot)
	d.bot.target = w.patch
	d.bot.snap_to_target()
	o.spot = w.patch.position + Vector3(2, 0, -5)
	var light := GuideLight.new()
	light.setup(d)
	light.set_process(false)
	light._process(0.1)
	light._process(0.3)
	assert_true(light.visible)
	assert_false(light._long)
	Settings.guide_level = Access.Guide.OFF
	light._process(0.1)
	assert_false(light.visible, "off is dark")
	o.way_left_s = 5.0
	light._process(0.1)
	light._process(0.3)
	assert_true(light.visible, "until the player asks")
	o.way_left_s = 0.0
	Settings.guide_level = Access.Guide.STRONG
	Settings.hud_mode = Settings.HudMode.HIDDEN
	light._process(0.1)
	light._process(GuideLight.SHOW_S + 1.0)
	assert_true(light.visible, "strong: longer, and also with the HUD hidden")
	assert_eq(light._route.count, GuideLight.LONG_COUNT)
	Settings.guide_level = Access.Guide.NORMAL
	light._process(0.1)
	assert_false(light.visible, "Normal still hides it with the HUD")
	assert_eq(light._route.count, Route.COUNT)


# --- The card ----------------------------------------------------------------------------------------

func test_a_hint_folds_the_instruction_away_only_without_a_strong_guide() -> void:
	var w := _world()
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	card.set_process(false)
	card.bind(w.objectives)
	card._hint_now = "A hint."
	card._set_texts(w.objectives.current())
	assert_false(card._why.visible)
	Settings.guide_level = Access.Guide.STRONG
	card._set_texts(w.objectives.current())
	assert_true(card._why.visible and card._hint.visible)
