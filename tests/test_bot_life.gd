extends GutTest
## A robot's bearing (BotLife): it looks at Lumi when she comes by, nods hello and on a finished
## hex, rests when it has nothing to do and wakes for company, looks about when it needs the
## player, and keeps its eyes on the job at work. The same name gives the same temper.

var _reduced: bool
var _flags: Dictionary


func before_each() -> void:
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false
	_flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	Settings.reduced_motion = _reduced
	GameState.flags = _flags


func _bot(robot_name: String = "Pip", type_id: String = "scoopie", look: String = "salvage", design: String = "@worn") -> Array:
	var v := RobotVisual.new()
	add_child_autofree(v)
	v.build(type_id, look, design)
	var l := BotLife.new()
	add_child_autofree(l)
	l.set_temper(robot_name)
	return [v, l]


func _run(v: RobotVisual, l: BotLife, seconds: float, state: int, lumi: Vector3, speed: float = 0.0, cells: float = 0.0, lumi_speed: float = 2.0) -> void:
	for i: int in int(seconds / 0.05):
		l.tick(v, 0.05, state, speed, v.global_position, lumi, lumi_speed, cells)
		v.animate(speed, state == CrewTalk.WORK, 0.05)


func test_temper_is_fixed_by_the_name_and_differs_between_robots() -> void:
	var a := BotLife.new()
	var b := BotLife.new()
	var c := BotLife.new()
	a.set_temper("Pip")
	b.set_temper("Pip")
	c.set_temper("Rollo")
	assert_eq([a.curious, a.calm, a.brisk], [b.curious, b.calm, b.brisk])
	assert_ne([a.curious, a.calm, a.brisk], [c.curious, c.calm, c.brisk])
	for l: BotLife in [a, b, c]:
		for x: float in [l.curious, l.calm, l.brisk]:
			assert_between(x, 0.0, 1.0)
		l.free()


func test_a_parked_robot_turns_its_head_to_lumi_and_a_working_one_does_not() -> void:
	var p: Array = _bot()
	var v: RobotVisual = p[0]
	var l: BotLife = p[1]
	_run(v, l, 1.0, CrewTalk.IDLE, Vector3.ZERO)
	# Lumi walks up on the robot's right (+x; its nose points at -z).
	var lumi := v.global_position + Vector3(3.5, 0.5, -1.0)
	_run(v, l, 1.0, CrewTalk.IDLE, lumi)
	assert_eq(v.attend, lumi, "it looks at Lumi")
	assert_lt(v._head_yaw, -0.5, "head turned right, toward her (yaw %.2f)" % v._head_yaw)
	assert_true(v._head.transform.is_finite())
	var q: Array = _bot()
	_run(q[0], q[1], 1.0, CrewTalk.WORK, Vector3.ZERO)
	_run(q[0], q[1], 1.0, CrewTalk.WORK, (q[0] as RobotVisual).global_position + Vector3(3.5, 0.5, -1.0))
	assert_eq((q[0] as RobotVisual).attend, Vector3.ZERO, "eyes stay on the job")


func test_it_looks_in_bouts_not_for_ever() -> void:
	var p: Array = _bot()
	var v: RobotVisual = p[0]
	var l: BotLife = p[1]
	var lumi := v.global_position + Vector3(4.0, 0.5, 0.0)
	var looked: int = 0
	var away: int = 0
	for i: int in 400:  # 20 s with Lumi walking about near by
		l.tick(v, 0.05, CrewTalk.MOVE, 1.0, v.global_position, lumi, 2.0, 0.0)
		if v.attend != Vector3.ZERO:
			looked += 1
		else:
			away += 1
	assert_gt(looked, 10, "one look as she comes into range")
	assert_gt(away, 300, "under way it is a short look, then back to the road")


func test_a_finished_hex_and_a_hello_are_one_nod_each() -> void:
	var p: Array = _bot()
	var v: RobotVisual = p[0]
	var l: BotLife = p[1]
	_run(v, l, 1.0, CrewTalk.WORK, Vector3.ZERO, 0.0, 3.0)
	var before: float = v._head_pitch_v
	l.tick(v, 0.05, CrewTalk.WORK, 0.0, v.global_position, Vector3.ZERO, 0.0, 4.0)
	assert_lt(v._head_pitch_v, before - 1.0, "the head dips for the hex")
	var again: float = v._head_pitch_v
	l.tick(v, 0.05, CrewTalk.WORK, 0.0, v.global_position, Vector3.ZERO, 0.0, 4.0)
	assert_eq(v._head_pitch_v, again, "once")
	# Hello: Lumi stands still right by it.
	var q: Array = _bot()
	var w: RobotVisual = q[0]
	var m: BotLife = q[1]
	var lumi := w.global_position + Vector3(0.0, 0.5, -2.0)
	_run(w, m, 0.5, CrewTalk.IDLE, lumi, 0.0, 0.0, 0.0)
	var nods: int = 0
	for i: int in 400:
		var pv: float = w._head_pitch_v
		m.tick(w, 0.05, CrewTalk.IDLE, 0.0, w.global_position, lumi, 0.0, 0.0)
		if w._head_pitch_v < pv - 1.0:
			nods += 1
	assert_eq(nods, 0, "no second hello inside %d s" % int(BotLife.HELLO_GAP_S))


func test_bay_turn_has_one_greeting_and_the_tool_is_ready_by_departure() -> void:
	var designs := ["aurora", "bolt", "sprout", "pixel", "nova", "patch"]
	GameState.flags = {"locker_owned": true, "skins_unlocked": designs.duplicate()}
	var lumi := Vector3(1.7, 0.6, -1.9)
	for design: String in [""] + designs:
		var pair: Array = _bot("Pip", "scoopie", "restored", design)
		var v: RobotVisual = pair[0]
		var life: BotLife = pair[1]
		assert_eq(v.theme_id, design)
		life.unit = {"work_t": 0.0, "log": {"hauled": 0}}
		var nods := 0
		for i: int in int(SphereCrew.HELLO_S * 20):
			life.unit.work_t = i * 0.05
			var old: float = v._head_pitch_v
			life.tick(v, 0.05, CrewTalk.HELLO, 0.0, v.global_position, lumi, 0.0, 0.0)
			if v._head_pitch_v < old - 1.0:
				nods += 1
			v.animate(0.0, false, 0.05)
			if i == 30:
				assert_eq(v.attend, Vector3.ZERO, "watch the rollout")
				assert_lt(v._arm_a, 0.03)
			if i == 47:
				assert_eq(v.attend, lumi, "look at Lumi during the turn")
				assert_lt(v._head_yaw, -0.4)
				assert_gt(v._arm_a, 0.38, "the empty bucket tips up")
				assert_eq(PlanetRobots.expression(v), "happy", design)
		assert_eq(nods, 1, design)
		assert_eq(v.salute, 0.0)
		assert_lt(absf(v._arm_a), 0.03, "ready on time")
		_run(v, life, 0.2, CrewTalk.IDLE, lumi, 0.0, 0.0, 0.0)
		assert_eq(v._happy_t, 0.0, "no repeat as the job is assigned")
		_run(v, life, 0.2, CrewTalk.WORK, lumi)
		assert_eq(v.attend, Vector3.ZERO)


func test_one_quiet_nod_per_local_drop_and_no_replay_on_return() -> void:
	var pair: Array = _bot("Rollo", "haulbug")
	var v: RobotVisual = pair[0]
	var life: BotLife = pair[1]
	var lumi := Vector3(0.0, 0.5, -2.0)
	life.unit = {"log": {"hauled": 27}}
	life.tick(v, 0.05, CrewTalk.CARRY, 1.0, v.global_position, lumi, 0.0, 0.0)
	assert_eq(v._head_pitch_v, 0.0, "a restored total is history")
	life.unit.log.hauled = 36
	life.tick(v, 0.05, CrewTalk.IDLE, 0.0, v.global_position, lumi, 0.0, 0.0)
	assert_between(v._head_pitch_v, -2.0, -1.0, "one half nod for nine bales, even parked beside Lumi")
	var once := v._head_pitch_v
	life.tick(v, 0.05, CrewTalk.IDLE, 0.0, v.global_position, lumi, 0.0, 0.0)
	assert_eq(v._head_pitch_v, once)
	v.animate(0.0, false, 0.05)
	assert_eq(PlanetRobots.expression(v), "happy")
	_run(v, life, 3.5, CrewTalk.IDLE, lumi, 0.0, 0.0, 0.0)
	assert_eq(v._happy_t, 0.0, "no extra parked hello while waiting on a bale")
	life.unit.log.hauled = 37
	once = v._head_pitch_v
	life.tick(v, 0.05, CrewTalk.IDLE, 0.0, v.global_position, Vector3.ZERO, 0.0, 0.0)
	life.tick(v, 0.05, CrewTalk.MOVE, 1.0, v.global_position, lumi, 0.0, 0.0)
	assert_eq(v._head_pitch_v, once, "an unseen drop is never replayed")


func test_reduced_motion_greeting_and_delivery_are_face_only() -> void:
	Settings.reduced_motion = true
	for kind: String in ["scoopie", "haulbug"]:
		var pair: Array = _bot("Pip", kind)
		var v: RobotVisual = pair[0]
		var life: BotLife = pair[1]
		life.unit = {"work_t": 2.3, "log": {"hauled": 0}}
		var state: int = CrewTalk.HELLO
		if kind == "haulbug":
			life.tick(v, 0.05, CrewTalk.CARRY, 1.0, v.global_position, Vector3.ZERO, 0.0, 0.0)
			life.unit.log.hauled = 1
			state = CrewTalk.IDLE
		life.tick(v, 0.05, state, 0.0, v.global_position, Vector3(1.0, 0.5, -2.0), 0.0, 0.0)
		assert_eq(v.salute, 0.0)
		assert_eq([v._head_pitch_v, v._sq_v, v._whip_v], [0.0, 0.0, 0.0])
		if state == CrewTalk.HELLO:
			assert_eq(v.attend, Vector3.ZERO)
		v.animate(0.0, false, 0.05)
		assert_eq(PlanetRobots.expression(v), "happy")


# Compare each posture between blinks. Either single frame can catch a blink,
# including the second blink near the start of a cycle.
func _lid_height(v: RobotVisual, l: BotLife) -> float:
	var height := 0.0
	for i: int in 10:
		_run(v, l, 0.05, CrewTalk.IDLE, Vector3.ZERO)
		height = maxf(height, v._eye.scale.y)
	return height


func test_rest_comes_with_time_and_lumi_wakes_it() -> void:
	var p: Array = _bot()
	var v: RobotVisual = p[0]
	var l: BotLife = p[1]
	v._blink_phase = 3.45  # a blink at the five-second mark
	_run(v, l, 4.5, CrewTalk.IDLE, Vector3.ZERO)
	var open_lid := _lid_height(v, l)
	assert_eq(v.mood, RobotVisual.MOOD_READY, "not at once")
	assert_gt(open_lid, 0.9, "awake between blinks")
	_run(v, l, 50.0, CrewTalk.IDLE, Vector3.ZERO)
	assert_eq(v.mood, RobotVisual.MOOD_REST)
	assert_gt(v._rest, 0.9, "settled")
	var lid := _lid_height(v, l)
	assert_lt(lid, open_lid * 0.6, "lids half shut (%.2f against %.2f)" % [lid, open_lid])
	assert_lt(v._head_pitch, -0.1, "head down")
	_run(v, l, 1.0, CrewTalk.IDLE, v.global_position + Vector3(0.0, 0.5, -3.0))
	assert_eq(v.mood, RobotVisual.MOOD_READY, "Lumi wakes it")
	assert_ne(v.attend, Vector3.ZERO, "and it looks at her")
	_run(v, l, 90.0, CrewTalk.IDLE, v.global_position + Vector3(0.0, 0.5, -3.0), 0.0, 0.0, 0.0)
	assert_eq(v.mood, RobotVisual.MOOD_READY, "it stays awake while she stands by it")
	# A job wakes it too.
	_run(v, l, 60.0, CrewTalk.IDLE, Vector3.ZERO)
	assert_eq(v.mood, RobotVisual.MOOD_REST)
	_run(v, l, 0.2, CrewTalk.MOVE, Vector3.ZERO, 1.5)
	assert_eq(v.mood, RobotVisual.MOOD_READY)


func test_waiting_for_the_player_is_its_own_mood_and_never_rest() -> void:
	var p: Array = _bot()
	var v: RobotVisual = p[0]
	var l: BotLife = p[1]
	_run(v, l, 80.0, CrewTalk.HELP, Vector3.ZERO)
	assert_eq(v.mood, RobotVisual.MOOD_WAIT, "it does not doze off while it needs something")
	assert_eq(v._status_mat.emission, RobotVisual.AMBER, "status light amber")
	assert_true(v._body.transform.is_finite() and v._head.transform.is_finite())


func test_every_land_robot_of_every_tier_has_it() -> void:
	# Planters, waterers and multibots share the worker body, so they look, rest and wake too.
	for t: String in ["scoopie", "haulbug", "seedling", "drip", "multibot"]:
		for lk: String in ["salvage", "restored", "modern", "hover"]:
			var p: Array = _bot("Pip", t, lk)
			var v: RobotVisual = p[0]
			var l: BotLife = p[1]
			_run(v, l, 1.0, CrewTalk.IDLE, Vector3.ZERO)
			_run(v, l, 1.0, CrewTalk.IDLE, v.global_position + Vector3(3.5, 0.5, -1.0))
			assert_lt(v._head_yaw, -0.5, "%s/%s turns its head to Lumi" % [t, lk])
			_run(v, l, 60.0, CrewTalk.IDLE, Vector3.ZERO)
			assert_gt(v._rest, 0.9, "%s/%s rests" % [t, lk])
			assert_true(v._body.transform.is_finite() and v._head.transform.is_finite())


func test_a_parked_robot_glances_at_a_crewmate_driving_past_once() -> void:
	var p: Array = _bot()
	var v: RobotVisual = p[0]
	var l: BotLife = p[1]
	var mate := v.global_position + Vector3(-3.0, 0.5, -1.0)  # on its left
	var looked: int = 0
	for i: int in 400:  # 20 s of traffic past it
		l.tick(v, 0.05, CrewTalk.IDLE, 0.0, v.global_position, Vector3.ZERO, 0.0, 0.0, mate)
		v.animate(0.0, false, 0.05)
		if v.attend == mate:
			looked += 1
			if looked == 15:
				assert_gt(v._head_yaw, 0.4, "head turned left, to the crewmate (yaw %.2f)" % v._head_yaw)
	assert_between(looked, 20, 120, "one or two glances in 20 s, not a stare (%d ticks)" % looked)
	# Lumi comes first; a working, driving or resting robot does not glance.
	var q: Array = _bot()
	var w: RobotVisual = q[0]
	var m: BotLife = q[1]
	var lumi := w.global_position + Vector3(3.0, 0.5, -1.0)
	m.tick(w, 0.05, CrewTalk.IDLE, 0.0, w.global_position, lumi, 2.0, 0.0, mate)
	assert_eq(w.attend, lumi, "Lumi first")
	for st: int in [CrewTalk.WORK, CrewTalk.MOVE, CrewTalk.CARRY]:
		var r: Array = _bot()
		(r[1] as BotLife).tick(r[0], 0.05, st, 1.0 if st != CrewTalk.WORK else 0.0, (r[0] as RobotVisual).global_position, Vector3.ZERO, 0.0, 0.0, mate)
		assert_eq((r[0] as RobotVisual).attend, Vector3.ZERO, "busy: no glance")
	var z: Array = _bot()
	_run(z[0], z[1], 60.0, CrewTalk.IDLE, Vector3.ZERO)
	(z[1] as BotLife).tick(z[0], 0.05, CrewTalk.IDLE, 0.0, (z[0] as RobotVisual).global_position, Vector3.ZERO, 0.0, 0.0, mate)
	assert_eq((z[0] as RobotVisual).attend, Vector3.ZERO, "at rest it sleeps through traffic")
	assert_eq((z[0] as RobotVisual).mood, RobotVisual.MOOD_REST)


func test_the_skimmer_has_it_too() -> void:
	for lk: String in ["salvage", "restored", "modern", "hover"]:
		var p: Array = _bot("Pip", "skimmer", lk)
		var v: RobotVisual = p[0]
		var l: BotLife = p[1]
		if v._head == null:
			continue
		_run(v, l, 1.0, CrewTalk.IDLE, Vector3.ZERO)
		_run(v, l, 1.5, CrewTalk.IDLE, v._head.global_position + Vector3(3.5, 0.3, -1.0))
		assert_lt(v._head.rotation.y, -0.5, "skimmer/%s turns its head to Lumi (%.2f)" % [lk, v._head.rotation.y])
		_run(v, l, 60.0, CrewTalk.IDLE, Vector3.ZERO)
		assert_gt(v._rest, 0.9, "skimmer/%s rests" % lk)
		assert_lt(v._head.rotation.x, -0.1, "skimmer/%s head down at rest" % lk)
		var before: float = v._head_pitch_v
		v.nod()
		assert_lt(v._head_pitch_v, before - 1.0)
		_run(v, l, 2.0, CrewTalk.MOVE, Vector3.ZERO, 1.0)
		assert_lt(v._rest, 0.1, "skimmer/%s wakes for a job" % lk)
		v.animate(0.0, true, 0.7)
		assert_true(v._head.transform.is_finite(), "a long frame does not blow it up")


func test_a_near_crew_robot_gets_its_life() -> void:
	var src: String = FileAccess.get_file_as_string("res://robots/sphere/sphere_crew.gd")
	assert_true(src.contains("BotLife.new()"), "SphereCrew._promote adds BotLife beside the Badge")
