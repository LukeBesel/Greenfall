class_name BotCharacter
extends Node
## What makes one robot of the crew this robot: in the pauses of its work it plays a short habit of its
## machine or of its own (looks up at the suns, straightens a crooked piece, builds a sandcastle and
## admires it), and some wear a small found thing. Which ones, comes from its name (BotCharacterBook);
## the habits themselves are lists of keys in data/robot_character.json (docs/ROBOT_CHARACTER.md).
##
## Lives beside BotLife on a robot with a body. It moves only the drawn RobotVisual, never the robot:
## the crew works, drives, sells and saves exactly as without it. A robot "stopping" at work is drawn
## standing for a moment while its place goes on, and then catches up (never more than lag_m behind).
## Nothing plays while it carries bales, says hello at the Bay, waits for rescue or is out of sight.

## What the robot is doing, as far as habits care.
enum { OFF, PARKED, WORK, ROAD }

const LOOK_EVERY_S: float = 0.5
const FAR_LOOK_S: float = 1.2
const MATE_M: float = 4.5
const STILL: float = 0.15          # m/s: under this it stands
const HEAD_YAW: float = 1.1
const WALK_SPEED: float = 2.1
const WALK_GAP_M: float = 1.5      # behind Lumi
const WALK_CLEAR_M: float = 0.75

static var on_stage: int = 0       # robots playing now
static var _walking: BotCharacter  # one at a time walks with Lumi
static var _next_ms: int = 0       # nobody starts before this
static var _dice := RandomNumberGenerator.new()  # its own: the crew's random order stays the crew's
static var _shore: Dictionary = {} # cell -> its nearest water cell, or -1
static var _shore_of: int = 0      # whose cells those are

var crew: SphereCrew
var unit: Dictionary = {}
var planet: String = ""
var trait_id: String = ""
var keepsake: String = ""
var habits: Array[Dictionary] = []

var _type: String = ""
var _tool: int = 0
var _side: float = 1.0
var _due := PackedFloat32Array()   # seconds until each habit may play again
var _wait: float = 0.0
var _since: float = 0.0
var _worn: MeshInstance3D
# What it noticed last time it looked round.
var _lumi := Vector3.ZERO
var _lumi_v := Vector3.ZERO
var _lumi_m: float = INF
var _junk: float = -1.0
var _cells: float = -1.0
# The act being played.
var _act: Dictionary = {}
var _t: float = 0.0
var _fade: float = 0.0
var _cue: int = 0
var _v := PackedFloat32Array()
var _seen_t: float = 0.0
var _whole: bool = true            # the whole body may move, not only the head
var _put := Vector3.ZERO           # where the last step left the drawn body
var _mate: BotCharacter
var _aim := Vector3.ZERO
var _lean := Quaternion.IDENTITY   # RobotVisual's own lean on the slope, without ours
var _off := Vector3.ZERO           # where it is drawn, in the robot's space
var _anchor := Vector3.ZERO
var _yaw: float = 0.0
var _home: bool = true
var _check_t: float = 0.0
var _tilt_rest: float = 0.0
var _tilt_set: float = 0.0


func setup(p_crew: SphereCrew, p_unit: Dictionary) -> void:
	crew = p_crew
	planet = p_crew.planet_id
	cast(p_unit)


## Takes on the character of `p_unit` (name and type). Apart from setup() for tests and pictures.
func cast(p_unit: Dictionary) -> void:
	unit = p_unit
	_type = str(unit["type"])
	if planet == "":
		planet = PlanetRobots.here()
	trait_id = BotCharacterBook.trait_of(str(unit["name"]), _type, planet)
	keepsake = BotCharacterBook.keepsake_of(str(unit["name"]), _type, planet)
	_tool = BotCharacterBook.tool_of(_type, planet)
	_side = 1.0 if BotCharacterBook.chance("side:" + str(unit["name"])) < 0.5 else -1.0
	_take_habits()
	_v.resize(BotCharacterBook.CHANNELS)
	_wait = _dice.randf() * FAR_LOOK_S  # a crew that got its bodies together looks round one by one


func _take_habits() -> void:
	habits = BotCharacterBook.habits_of(_type, trait_id, planet)
	_due.resize(habits.size())
	for i: int in habits.size():
		_due[i] = float(habits[i]["every"][0]) * _dice.randf_range(0.1, 0.8)


## One line about a robot for a card or a label ("Always looks up."), translated. "" when it has none.
static func line(p_unit: Dictionary, p_planet: String = "") -> String:
	var where: String = p_planet if p_planet != "" else PlanetRobots.here()
	var def: Dictionary = BotCharacterBook.trait_def(BotCharacterBook.trait_of(str(p_unit.get("name", "")), str(p_unit.get("type", "")), where), where)
	return TranslationServer.translate(str(def["text"])) if def.has("text") else ""


## What the bubble over a robot says when Lumi stands by it: what it is doing, and under that what it is
## like. One that needs him says only that.
static func card(p_crew: SphereCrew, p_unit: Dictionary) -> String:
	var does: String = CrewTalk.look_text(p_crew, p_unit)
	var own: String = line(p_unit, p_crew.planet_id) if CrewTalk.state(p_crew, p_unit) != CrewTalk.HELP else ""
	return does if own == "" else does + "\n" + own


func playing() -> String:
	return str(_act.get("id", ""))


func _exit_tree() -> void:
	_leave_stage()


func _process(delta: float) -> void:
	if not _act.is_empty():
		_play()
		return
	_since += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = _look_round(_since)
		_since = 0.0


# --- Choosing ----------------------------------------------------------------------------------------

## Looks at what is going on and starts a habit if one fits. Returns the seconds until the next look.
func _look_round(dt: float) -> float:
	var bot := get_parent() as SphereBot
	var rv: RobotVisual = bot.visual as RobotVisual if bot else null
	if rv == null or not is_instance_valid(crew) or crew.focus == null or not is_instance_valid(crew.focus):
		return FAR_LOOK_S
	var lumi: Vector3 = crew.focus.global_position
	var was: float = _lumi_m
	_lumi_m = lumi.distance_to(bot.global_position)
	_lumi_v = (lumi - _lumi) / maxf(dt, 0.05) if _lumi != Vector3.ZERO else Vector3.ZERO
	_lumi = lumi
	if keepsake != "" and _lumi_m < 45.0 and not is_instance_valid(_worn):  # also after a new level or paint
		_worn = BotKeepsakes.wear(rv, keepsake, planet)
	if rv._is_far and is_instance_valid(_worn):  # the far mesh looks straight ahead: so does what it wears
		rv._head.rotation = Vector3(0, 0, rv._head.rotation.z)
	for i: int in _due.size():
		_due[i] -= dt
	var log_: Dictionary = unit["log"]
	var junk: float = float(log_["junk"]) + float(log_["watered"]) + float(log_["planted"])
	var cells: float = float(log_["cells"])
	var found: bool = _junk >= 0.0 and junk > _junk
	var finished: bool = _cells >= 0.0 and cells > _cells
	_junk = junk
	_cells = cells
	if _lumi_m > BotCharacterBook.tune(planet, "see_m"):
		return FAR_LOOK_S
	if on_stage >= int(BotCharacterBook.by_quality(planet, "at_once")) or Time.get_ticks_msec() < _next_ms:
		return LOOK_EVERY_S
	var now: int = stage(bot)
	# Nor while its body does a small thing of its own (RobotVisual's idle quirk), or is only its light
	# far mesh because others stand nearer (robots/near_crew.gd): that has no head to turn.
	if now == OFF or rv.mood == RobotVisual.MOOD_REST or rv._qk_u >= 0.0 or not rv.full_body or not _in_view(bot):
		return LOOK_EVERY_S
	for i: int in habits.size():
		if _due[i] > 0.0:
			continue
		var h: Dictionary = habits[i]
		var fits: bool = false
		match str(h["when"]):
			"idle":
				fits = now == PARKED
			"work":
				fits = now == WORK
			"road":
				fits = now == ROAD
			"find":
				fits = found
			"finish":
				fits = finished
			"pass":
				var near: float = float(h.get("near", 5.0))
				fits = _lumi_m < near and was >= near
			"mate":
				_mate = _find_mate(bot) if now == PARKED or now == WORK else null
				fits = _mate != null
			"water":
				fits = now != ROAD and _by_water(bot)
		if fits and play(str(h["act"]), bool(h.get("still", false))):
			_due[i] = _dice.randf_range(float(h["every"][0]), float(h["every"][1]))
			break
	return LOOK_EVERY_S


## The crew keeps working during films and dialogue. Its bubbles and little acts give way together.
static func story_busy(lumi: Node3D) -> bool:
	if Subtitles.film_holds_toasts or Subtitles.chat_up or Subtitles.scene_up():
		return true
	var bar := Subtitles.current
	if is_instance_valid(bar) and (bar.is_busy() or bar.is_busy("toast:story")):
		return true
	if is_instance_valid(lumi) and lumi is Patch:
		var pilot := lumi as Patch
		return pilot.cine_hold or StoryScene.busy(pilot.world)
	return false


func _held_for_story() -> bool:
	return is_instance_valid(crew) and story_busy(crew.focus)


## What the robot is at, by the crew's own words for it.
func stage(bot: SphereBot) -> int:
	return OFF if _held_for_story() else _job_stage(bot)


func _job_stage(bot: SphereBot) -> int:
	if not is_instance_valid(crew) or Loader.active or crew.waits(unit) or not (unit["carry"] as Array).is_empty() \
			or (is_instance_valid(crew.world) and crew.world.get("launching") == true):
		return OFF
	if str(unit["idle"]) == "lights":  # it stands and looks at Rime's northern lights (rime/fun/lights.gd)
		return OFF
	match str(unit["mode"]):
		"idle":
			return PARKED if bot.moving_speed < STILL else ROAD
		"work":
			return WORK
		"go":
			return ROAD
	return OFF


func _in_view(bot: SphereBot) -> bool:
	var cam: Camera3D = bot.get_viewport().get_camera_3d()
	return cam == null or cam.is_position_in_frustum(bot.global_position + bot.dir * 0.5)


## The nearest crewmate of the same kind that is free to nod.
func _find_mate(bot: SphereBot) -> BotCharacter:
	if bot.swarm == null:
		return null
	for nb: SphereBot in bot.swarm.neighbor_bots(bot, MATE_M):
		var other := nb.get_node_or_null("Character") as BotCharacter
		if other != null and other._type == _type and other._act.is_empty() and other.stage(nb) in [PARKED, WORK]:
			return other
	return null


## Within a few metres of the edge of a water hex.
func _by_water(bot: SphereBot) -> bool:
	if crew.grid == null or crew.cells == null:
		return false
	if _shore_of != crew.cells.get_instance_id():
		_shore_of = crew.cells.get_instance_id()
		_shore.clear()
	var c: int = crew.unit_cell(unit)
	if not _shore.has(c):
		_shore[c] = -1
		for n: int in crew.grid.neighbors(c):
			if crew.cells.state[n] == 5:
				_shore[c] = n
				break
	var w: int = _shore[c]
	if w < 0:
		return false
	var to: Vector3 = crew.grid.centers[w]
	return bot.dir.angle_to(to) < crew.grid.centers[c].angle_to(to) * 0.5 + 3.5 / crew.surface.radius


# --- Playing -----------------------------------------------------------------------------------------

## Starts an act. `still`: only the head and the tool. False when it can't be played now.
func play(id: String, still: bool = false) -> bool:
	var bot := get_parent() as SphereBot
	var rv: RobotVisual = bot.visual as RobotVisual if bot else null
	var act: Dictionary = BotCharacterBook.act(id, planet)
	if rv == null or rv._head == null or act.is_empty() or not _act.is_empty():
		return false
	if _held_for_story():
		return false
	# On the Bay's deck the Bay lifts the drawn body off the floor; a planter or a waterer has its spray to aim.
	_whole = not still and not Settings.reduced_motion and Vector2(rv.position.x, rv.position.z).length_squared() < 0.0001 \
		and rv.position.y < rv._floor_up + 0.005 and not (str(unit["mode"]) == "work" and str(unit["role"]) in CrewTending.ROLES)
	if act["follow"]:
		if not _whole or stage(bot) != PARKED or is_instance_valid(_walking) or crew == null or str(unit["type"]) in SphereRobotKinds.AFLOAT:
			return false
		_walking = self
	_act = act
	_t = 0.0
	_cue = 0
	_fade = 1.0
	_home = not bool(act["follow"])
	_off = Vector3.ZERO
	_anchor = Vector3.ZERO
	_yaw = 0.0
	_check_t = 0.0
	_lean = rv.quaternion
	_put = rv.position
	_seen_t = rv._t
	_tilt_rest = rv._head.rotation.z
	_tilt_set = INF
	_aim = Vector3.ZERO
	on_stage += 1
	_next_ms = Time.get_ticks_msec() + int(BotCharacterBook.tune(planet, "gap_s") * 1000.0)
	return true


func _leave_stage() -> void:
	if _act.is_empty():
		return
	_act = {}
	_mate = null
	on_stage = maxi(on_stage - 1, 0)
	if _walking == self:
		_walking = null


## One step, right after the robot's own (a child runs after its parent), on top of the pose it took.
func _play() -> void:
	var bot := get_parent() as SphereBot
	var rv: RobotVisual = bot.visual as RobotVisual
	if rv == null or rv._head == null:
		_leave_stage()
		return
	var cut: bool = _held_for_story()
	var dt: float = clampf(rv._t - _seen_t, 0.0, 0.2)
	if dt <= 0.0 and not cut:
		return  # out of view it moves only every few frames
	_seen_t = rv._t
	rv._qk_still = 0.0  # its body's own idle quirk waits for another time
	if _whole and _moved_by_another(rv):  # it rolled onto the Bay's deck: only the head goes on
		_whole = false
		_home = true
		_off = Vector3.ZERO
		_carry_along(bot, _off)
	if cut:  # Skip the normal fade. It would still fire sounds, props and replies.
		for i: int in _cue:
			var cue: Array = _act["cues"][i]
			if cue[1] == "face" and PlanetRobots.expression(rv) == cue[2]:
				rv.set_meta("face_lock", 0.0)  # the robot's own face takes over again
				break
		_finish(bot, rv)
		return
	var now: int = _job_stage(bot)
	var free: bool = now != OFF and not rv._is_far and (now == PARKED or not bool(_act["follow"]))
	if not free:
		_home = true
	_fade = move_toward(_fade, 1.0 if free else 0.0, dt * 5.0)
	_t += dt
	var length: float = _act["s"]
	_v.fill(0.0)
	if _t < length and _fade > 0.0:
		var channels: Array[int] = _act["channels"]
		var keys: Array[PackedFloat32Array] = _act["keys"]
		for i: int in channels.size():
			_v[channels[i]] = BotCharacterBook.sample(keys[i], _t) * _fade
		_play_cues(bot, rv)
	var was: Vector3 = _off
	if _whole:
		_place(bot, rv, dt)
	if (_t >= length or _fade <= 0.0) and _home and _off.length_squared() < 0.0001:
		_finish(bot, rv)
		return
	if _whole:
		_move_body(bot, rv, was, dt)
		_put = rv.position
	if rv._is_far:  # its light far mesh shows: nothing sets the head anew then, so nothing may add to it
		return
	_turn_head(bot, rv)
	_use_tool(rv, dt)


## Whether the drawn body is not where the last step left it. RobotVisual itself only lifts it to its floor.
func _moved_by_another(rv: RobotVisual) -> bool:
	return Vector2(rv.position.x - _put.x, rv.position.z - _put.z).length_squared() > 0.000001 \
		or not (is_equal_approx(rv.position.y, _put.y) or is_equal_approx(rv.position.y, rv._floor_up))


func _finish(bot: SphereBot, rv: RobotVisual) -> void:
	if _whole:
		rv.transform = Transform3D(Basis(_lean), Vector3(0, rv._floor_up, 0))
		_carry_along(bot, Vector3.ZERO)
	if _tilt_set != INF:
		rv._head.rotation.z = _tilt_rest
	_leave_stage()
	_wait = LOOK_EVERY_S


func _play_cues(bot: SphereBot, rv: RobotVisual) -> void:
	var cues: Array = _act["cues"]
	while _cue < cues.size() and _t >= float(cues[_cue][0]):
		var c: Array = cues[_cue]
		_cue += 1
		match str(c[1]):
			"nod":
				rv.nod(float(c[2]))
			"face":
				PlanetRobots.express(rv, str(c[2]), float(c[3]))
			"sound":
				if _lumi_m < 12.0:
					Audio.play_at(str(c[2]), bot.global_position, float(c[3]), float(c[4]))
			"reply":
				if is_instance_valid(_mate):
					_mate.answer(self)
			"prop":
				_leave_behind(bot, rv, str(c[2]))


## A crewmate nodded: nod back, or don't.
func answer(to: BotCharacter) -> void:
	var bot := get_parent() as SphereBot
	if stage(bot) in [PARKED, WORK] and play(BotCharacterBook.reply_of(trait_id, planet)):
		_mate = to


## Sets a small thing on the ground behind the drawn robot and remembers it as something to look at.
func _leave_behind(bot: SphereBot, rv: RobotVisual, id: String) -> void:
	if crew == null or crew.surface == null or not _whole or str(unit["type"]) in SphereRobotKinds.AFLOAT:
		return
	var prop: Dictionary = (BotCharacterBook.of(planet)["props"] as Dictionary)[id]
	var aside: float = float(prop.get("aside", 0.0))  # to Lumi's side, or the robot would hide it
	if is_instance_valid(crew.focus) and rv.to_local(crew.focus.global_position).x < 0.0:
		aside = -aside
	var d: Vector3 = crew.surface.up_at(rv.to_global(Vector3(aside, 0, float(prop["behind"]))))
	var up: Vector3 = crew.surface.ground_normal(d)
	var at: Vector3 = crew.surface.ground(d) + d * rv._floor_up
	# Its front (-z) to the robot that made it.
	BotProps.of(crew).put(id, Transform3D(SphereMath.basis_from_up_fwd(up, SphereMath.heading_to(d, bot.dir, bot.heading)), at), planet)
	_aim = at + up * 0.15


## Where the drawn robot stands, in the robot's own space (_off).
func _place(bot: SphereBot, rv: RobotVisual, dt: float) -> void:
	if bool(_act["follow"]):
		_walk(bot, rv, dt)
		return
	var hold: Vector2 = _act["hold"]
	if _t >= hold.x and _t < hold.y and _fade >= 1.0:
		if _anchor == Vector3.ZERO:
			_anchor = bot.to_global(_off)
		_off = bot.to_local(_anchor)
		var most: float = BotCharacterBook.tune(planet, "lag_m")
		if _off.length() > most:  # pulled along
			_off = _off.normalized() * most
			_anchor = bot.to_global(_off)
	else:
		_off = _off.move_toward(Vector3.ZERO, dt * (0.35 + 1.6 * _off.length()))


## Walks with Lumi for a while and drives home again. Its post, and the crew's idea of it, stay.
func _walk(bot: SphereBot, rv: RobotVisual, dt: float) -> void:
	var lumi: Vector3 = crew.focus.global_position if is_instance_valid(crew.focus) else bot.global_position
	var lumi_at: Vector3 = bot.to_local(lumi)
	var me := Vector3(_off.x, 0, _off.z)
	var to_lumi := Vector3(lumi_at.x, 0, lumi_at.z) - me
	_check_t -= dt
	if not _home and _check_t <= 0.0:
		_check_t = 0.25
		_lumi_v = (lumi - _lumi) / 0.25
		_lumi = lumi
		_home = _t > float(_act["s"]) or me.length() > BotCharacterBook.tune(planet, "follow_m") or to_lumi.length() > 6.5 \
			or not _clear(bot, bot.to_global(_off + to_lumi.limit_length(0.8)))
		if _home:
			rv.nod(0.8)
	var goal := Vector3.ZERO
	if not _home:
		# Behind Lumi: behind where he is going, or on this side of him when he stands.
		var way: Vector3 = bot.global_basis.inverse() * _lumi_v
		way.y = 0.0
		goal = me + to_lumi - (way.normalized() if way.length() > 0.4 else to_lumi.normalized()) * WALK_GAP_M
		if to_lumi.length() < WALK_GAP_M * 0.8:
			goal = me
	var to: Vector3 = goal - me
	var far: float = to.length()
	var top: float = maxf(WALK_SPEED, bot.moving_speed + 1.5) if _home else WALK_SPEED
	if far > 0.12:
		var want: float = atan2(-to.x, -to.z)
		_yaw = rotate_toward(_yaw, want, dt * 4.0)
		var ahead := Vector3(-sin(_yaw), 0, -cos(_yaw))
		var go: float = minf(top, far * 2.0 + 0.2) * maxf(ahead.dot(to / far), 0.0) * dt
		me += ahead * minf(go, far)
	elif _home:
		me = me.move_toward(Vector3.ZERO, dt * 0.5)
		_yaw = rotate_toward(_yaw, 0.0, dt * 3.0)
	if _home and me.length() < 0.02 and absf(wrapf(_yaw, -PI, PI)) < 0.03:
		_off = Vector3.ZERO
		_yaw = 0.0
		_t = maxf(_t, float(_act["s"]))
		return
	# On the ground there, not on the flat plane through its post.
	_off = Vector3(me.x, bot.to_local(bot.surface.ground(bot.surface.up_at(bot.to_global(me)))).y, me.z)


func _clear(bot: SphereBot, at: Vector3) -> bool:
	var d: Vector3 = bot.surface.up_at(at)
	if crew.cells != null and crew.cells.state[crew.grid.cell_at_from(d, crew.unit_cell(unit))] == 5:
		return false
	if bot.swarm == null:
		return true
	if not bot.swarm.obstacles_near(d, WALK_CLEAR_M).is_empty():
		return false
	for nb: SphereBot in bot.swarm.neighbor_bots(bot, 7.0):
		if nb.global_position.distance_to(at) < WALK_CLEAR_M * 1.6:
			return false
	return true


func _move_body(bot: SphereBot, rv: RobotVisual, was: Vector3, dt: float) -> void:
	_lean = _lean.slerp(Quaternion(Vector3.UP, rv._floor_n), clampf(dt * 8.0, 0.0, 1.0))
	var turn: float = _v[BotCharacterBook.TURN] * _side + _yaw
	var tip: float = _v[BotCharacterBook.TIP]
	var lean: float = _v[BotCharacterBook.LEAN]
	var facing := Quaternion(Vector3.UP, turn)
	var step := facing * Vector3(_v[BotCharacterBook.SIDE] * _side, 0, -_v[BotCharacterBook.STEP])
	# It rocks on its wheels, not into the ground.
	var up: float = _v[BotCharacterBook.HOP] + absf(sin(tip)) * 0.3 + absf(sin(lean)) * 0.26
	var to := Transform3D(Basis(_lean * facing * Quaternion(Vector3.RIGHT, tip) * Quaternion(Vector3.BACK, lean)),
		Vector3(_off.x + step.x, rv._floor_up + _off.y + up, _off.z + step.z))
	if not rv.transform.is_equal_approx(to):  # every write goes down through all the robot's parts
		rv.transform = to
	_carry_along(bot, _off)
	# RobotVisual rolled the wheels by the robot's own speed: add what the drawn body does on top.
	var rolled: float = (_off - was).dot(facing * Vector3.FORWARD)
	if absf(rolled) > 0.0001:
		for w: Node3D in rv._wheels:
			w.rotation.x = wrapf(w.rotation.x - rolled / float(w.get_meta("r", 0.12)), -PI, PI)


## The state light goes where the body goes.
func _carry_along(bot: SphereBot, to: Vector3) -> void:
	var badge := bot.get_node_or_null("Badge") as Node3D
	if badge != null and (badge.position.x != to.x or badge.position.z != to.z):
		badge.position = Vector3(to.x, badge.position.y, to.z)


## The head, over the look RobotVisual gave it this frame (it sets both angles anew every time).
func _turn_head(bot: SphereBot, rv: RobotVisual) -> void:
	var head: Node3D = rv._head
	var rot: Vector3 = head.rotation
	var w: float = _v[BotCharacterBook.LOOK]
	if w > 0.0:
		var at: Vector3 = _look_at(bot, rv)
		if at != Vector3.ZERO:
			var l: Vector3 = (head.get_parent() as Node3D).to_local(at) - head.position
			var flat: float = maxf(Vector2(l.x, l.z).length(), 0.2)
			rot.y = lerpf(rot.y, clampf(atan2(-l.x, -l.z), -HEAD_YAW, HEAD_YAW), w)
			rot.x = lerpf(rot.x, clampf(atan2(l.y, flat), -0.45, 0.5), w)
	rot.y = clampf(rot.y + _v[BotCharacterBook.HEAD_TURN] * _side, -1.3, 1.3)
	rot.x = clampf(rot.x + _v[BotCharacterBook.HEAD_NOD], -0.7, 0.6)
	# Some bodies set the head's tilt themselves, others leave it alone.
	if not is_equal_approx(rot.z, _tilt_set):
		_tilt_rest = rot.z
	rot.z = _tilt_rest + _v[BotCharacterBook.HEAD_TILT] * _side
	_tilt_set = rot.z
	if head.rotation != rot:
		head.rotation = rot


func _look_at(bot: SphereBot, rv: RobotVisual) -> Vector3:
	match BotCharacterBook.LOOKS[int(_act["look"])]:
		"lumi":
			if crew != null and is_instance_valid(crew.focus):
				return crew.focus.global_position + bot.dir * BotLife.LOOK_UP_M
		"mate":
			if is_instance_valid(_mate):
				return (_mate.get_parent() as Node3D).global_position + bot.dir * 0.7
		"sky":
			if _aim == Vector3.ZERO:
				_aim = _sun(bot)
			return rv.global_position + _aim * 60.0
		"ground":
			return rv.to_global(Vector3(0, 0, -1.0))
		"side":
			return rv.to_global(Vector3(1.0 * _side, -0.1, -0.35))
		"prop":
			return _aim
	return Vector3.ZERO


## Toward the brighter sun while it is up, else into the open sky ahead.
func _sun(bot: SphereBot) -> Vector3:
	var sky: SkyDirector = crew.world.get("sky_director") as SkyDirector if crew != null and is_instance_valid(crew.world) else null
	if sky != null and sky.sun != null and sky.sun.visible:
		var to: Vector3 = sky.sun.global_basis.z.normalized()
		if to.dot(bot.dir) > 0.1:
			return to
	return (bot.dir - bot.global_basis.z * 0.8 + bot.global_basis.x * 0.4 * _side).normalized()


## The machine's own tool, on top of what it does anyway.
func _use_tool(rv: RobotVisual, dt: float) -> void:
	var v: float = _v[BotCharacterBook.TOOL]
	if v <= 0.0:
		return
	match BotCharacterBook.TOOLS[_tool]:
		"drum":  # an extra twirl
			var drum: Node3D = rv._body.get_meta("sf_drum") if rv._body.has_meta("sf_drum") else null
			if drum != null:
				drum.rotation.z = fmod(drum.rotation.z + v * 8.0 * dt, TAU)
		"arm":  # the scoop comes up: a push on its spring
			rv._arm_v += 130.0 * 0.5 * v * minf(dt, 0.05)
			rv._curl_v += 210.0 * 0.3 * v * minf(dt, 0.05)
		"clamps":
			for c: Node3D in rv._clamps:
				c.rotation.z = lerpf(c.rotation.z, RobotVisual.CLAMP_SHUT * float(c.get_meta("side", 1.0)), clampf(v, 0.0, 1.0))
		"blade":
			if rv.has_meta("fp_blade"):
				(rv.get_meta("fp_blade") as Node3D).rotation.x += deg_to_rad(5.0) * v
		"saw":
			if rv.has_meta("sc"):
				var saw: Dictionary = rv.get_meta("sc")
				saw["spin"] = maxf(float(saw["spin"]), 13.0 * v)
		"net":  # shakes the drips off
			if rv.has_meta("sk") and float((rv.get_meta("sk") as Dictionary)["shake"]) < 0.0 and v > 0.5:
				(rv.get_meta("sk") as Dictionary)["shake"] = 0.0
