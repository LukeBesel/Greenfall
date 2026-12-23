extends CrewScene
## At night robots with nothing to do come together: two to five drive a few metres to a calm spot by
## a lamp or a wall, stand in a loose ring or side by side, look at each other and settle one after
## another into the rest they have anyway (RobotVisual.MOOD_REST). A small lantern glows between them.
## Now and then one lifts its head and looks round; when Lumi comes close one or two look up at him.
## At dawn they wake in turn, stretch and drive a little apart.
##
## A robot that gets work leaves in the same frame and the others sleep on. While it is in the group
## its BotLife is off, or every sleeper would wake at once for Lumi.

const DARK: float = 0.25            # SkyDirector.daylight: below, they gather
const LIGHT: float = 0.5            # above, they wake
const MOST_GROUPS: int = 2
const GATHER_M: float = 12.0        # nobody drives further than about this
const REACH_M: float = 14.0         # walls and lamps looked at round the robot that starts it
const LEFT_BEHIND_M: float = 80.0   # Lumi is gone: nobody sees them
const SIDE_M: float = 1.55          # between two robots side by side
const ROOM_M: float = 0.75          # a robot's own room to a wall
const DEPOT_M: float = 9.0          # haulers turn there
const LANE_M: float = 5.0           # nobody drives past this close to the spot when it is chosen
const COME_M: float = 4.5           # Lumi this close is looked up at (BotLife.WAKE_M)
const GONE_M: float = 6.5
const HEAD_M: float = 0.6
const LONG_FORK_M: float = 0.4     # a Haul Bug's fork reaches this much further ahead

enum { DRIVE, TURN, TALK, SLEEP, STIR, LOOK_UP, WAKE, STRETCH, LEAVE }

class Sleeper:
	var bot: SphereBot
	var rv: RobotVisual
	var life: Node
	var seat := Vector3.ZERO    # where it stands in the group
	var home := Vector3.ZERO    # where it came from
	var state: int = DRIVE
	var t: float = 0.0          # in this state
	var for_s: float = 0.0      # how long this one lasts


var _all: Array[Sleeper] = []   # beside `who`, same order
var _seats: Array[Vector3] = []
var _hearth := Vector3.ZERO     # what they stand round
var _lantern: Lantern
var _sky: SkyDirector
var _dawn: bool = false
var _look_t: float = 0.0
var _nod_off_t: float = 0.0     # until the next one falls asleep, or wakes at dawn
var _stir_t: float = 25.0
var _calm_t: float = 0.0        # Lumi was looked up at: not again for a while


func takes_place() -> bool:
	return false


func pause_s() -> float:
	return 60.0


## One that gets work is let go in step(); it does not end the night for the others.
func holds(_u: Dictionary) -> bool:
	return true


func cast(near: Array[Dictionary], _lumi: Vector3) -> Array[Dictionary]:
	var crew: SphereCrew = stage.crew
	_sky = crew.world.get("sky_director") as SkyDirector if is_instance_valid(crew.world) else null
	if _sky == null or _sky.daylight > DARK or crew.swarm == null:
		return []
	if stage.on.filter(func(s: CrewScene) -> bool: return s.get_script() == get_script()).size() >= MOST_GROUPS:
		return []
	var free: Array[Dictionary] = []
	for u: Dictionary in near:
		if _may_rest(u) and _parked(u):
			free.append(u)
	if free.size() < 2:
		return []
	var first: SphereBot = free[randi() % free.size()]["bot"]
	var at: Vector3 = first.global_position
	var mates: Array = []
	for u: Dictionary in free:
		var d: float = (u["bot"] as SphereBot).global_position.distance_to(at)
		if d < GATHER_M:
			mates.append([d, u])
	mates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	mates.resize(mini(mates.size(), [2, 3, 3, 4, 4, 5].pick_random() as int))
	if mates.size() < 2:
		return []
	var group: Array[Dictionary] = []
	for m: Array in mates:
		group.append(m[1])
	return _seated(group) if _find_spot(first, group, near) else ([] as Array[Dictionary])


## Nothing to do and nothing to tell the player: one that waits for him keeps its light on. The idle
## reason is empty between two jobs.
func _may_rest(u: Dictionary) -> bool:
	return CrewScenes.spare(u) and str(u.get("idle", "")) != "" and str(u.get("role", "")) != "skim" \
		and CrewTalk.state(stage.crew, u) == CrewTalk.IDLE


func _parked(u: Dictionary) -> bool:
	var b: SphereBot = u["bot"]
	return not b.has_goal() and b.moving_speed < 0.2 and not (b.crossing != null and b.crossing.on_deck(b.dir))


## A clear spot by a lamp that is lit, else by something with a wall, else where they stand.
func _find_spot(first: SphereBot, group: Array[Dictionary], near: Array[Dictionary]) -> bool:
	var sf: SphereSurface = stage.crew.surface
	var walls: Array = stage.crew.swarm.obstacles_near(first.dir, REACH_M)
	var others: Array[SphereBot] = []
	for u: Dictionary in near:
		if not group.any(func(g: Dictionary) -> bool: return is_same(g, u)):
			others.append(u["bot"])
	var by: Array = []  # [direction, radius]
	if stage.is_inside_tree():
		for n: Node in stage.get_tree().get_nodes_in_group(&"yard_sight_post"):
			if n.name == &"YardLamp" and bool(n.get_meta("yard_on", false)) and (n as Node3D).global_position.distance_to(first.global_position) < REACH_M:
				by.append([sf.up_at((n as Node3D).global_position), 0.3])
	for k: int in mini(3, walls.size()):
		by.append(walls[randi() % walls.size()])
	by.append([first.dir, 0.0])
	for b: Array in by:
		var lone: bool = float(b[1]) < 0.6
		var row: bool = not lone and group.size() <= 3 and randf() < 0.6
		var out: Vector3 = SphereMath.tangent_dir(first.dir - (b[0] as Vector3), b[0], first.heading)
		for turn: float in [0.0, 0.8, -0.8]:
			if _lay_out(b, out.rotated(b[0], turn), row, group) and _clear(walls, others):
				return true
	return false


## Puts the hearth and the seats beside `b`, on the side `out`.
func _lay_out(b: Array, out: Vector3, row: bool, group: Array[Dictionary]) -> bool:
	var sf: SphereSurface = stage.crew.surface
	var n: int = group.size()
	var fork: float = LONG_FORK_M if group.any(func(u: Dictionary) -> bool: return str(u.get("type", "")) == "haulbug") else 0.0
	var ring: float = maxf(1.6, SIDE_M * 0.5 / sin(PI / n)) + fork
	var wall: float = float(b[1]) + ROOM_M + 0.1 if float(b[1]) > 0.0 else 0.0
	var away: float = wall + (1.7 + fork if row else (ring if wall > 0.0 else 0.0))
	var mid: Vector3 = SphereMath.advance(b[0], out, away / sf.radius)[0]
	out = SphereMath.tangent_dir(out, mid)
	_hearth = sf.ground(mid)
	if sf.ground_normal(mid).dot(mid) < 0.985:
		return false  # a slope
	var side: Vector3 = mid.cross(out).normalized()
	_seats.clear()
	for i: int in n:
		var off: Vector3
		if row:
			off = -out * (1.7 + fork) + side * (i - (n - 1) * 0.5) * SIDE_M
		else:
			# Loose: nobody stands to the inch. Half a step off the wall's own line.
			var a: float = TAU * (i + 0.5) / n + randf_range(-0.1, 0.1)
			off = (out * cos(a) + side * sin(a)) * (ring + randf_range(0.0, 0.15))
		_seats.append(sf.ground(sf.up_at(_hearth + off)))
	return true


func _clear(walls: Array, others: Array[SphereBot]) -> bool:
	var crew: SphereCrew = stage.crew
	var mid: Vector3 = crew.surface.up_at(_hearth)
	var cell: int = crew.surface.cell_at(_hearth, maxi(crew.hub_cell, 0))
	# Not on a lake, and not on dirty ground: a cleaner may have to sweep there.
	if cell >= 0 and (crew.cells.state[cell] == 5 or crew.blocked.has(cell) or crew.cells.is_dirty(cell)):
		return false
	for d: Vector3 in crew.depot_points.values():
		if d.distance_to(mid) * crew.surface.radius < DEPOT_M:
			return false
	for b: SphereBot in others:
		var m: float = b.global_position.distance_to(_hearth)
		if b.moving_speed > 0.3 and m < LANE_M:
			return false
		if m < 4.5 and _seats.any(func(s: Vector3) -> bool: return s.distance_to(b.global_position) < SIDE_M):
			return false
	if crew.focus.global_position.distance_to(_hearth) < 3.5:
		return false
	return _seats.all(func(s: Vector3) -> bool: return _off_walls(s, walls))


func _off_walls(p: Vector3, walls: Array) -> bool:
	var sf: SphereSurface = stage.crew.surface
	var d: Vector3 = sf.up_at(p)
	for o: Array in walls:
		if d.distance_to(o[0]) * sf.radius < float(o[1]) + ROOM_M:
			return false
	return true


## Everybody to the nearest seat, and only those with a free way there.
func _seated(group: Array[Dictionary]) -> Array[Dictionary]:
	var sf: SphereSurface = stage.crew.surface
	var out: Array[Dictionary] = []
	var taken: Array[Vector3] = []
	var left: Array[Vector3] = _seats.duplicate()
	for u: Dictionary in group:
		var from: Vector3 = (u["bot"] as SphereBot).global_position
		left.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
		var to: Vector3 = left[0]
		var walls: Array = stage.crew.swarm.obstacles_near(sf.up_at(from.lerp(to, 0.5)), GATHER_M)
		var free: bool = from.distance_to(to) < REACH_M + 2.0
		for k: int in range(1, 5):
			# A robot parked against a wall leaves it first; a wall between here and there is a no.
			free = free and _off_walls(from.lerp(to, k / 5.0), walls)
		if free:
			out.append(u)
			taken.append(to)
			left.remove_at(0)
	_seats = taken
	return out if out.size() >= 2 else ([] as Array[Dictionary])


func begin() -> void:
	for i: int in who.size():
		var s := Sleeper.new()
		s.bot = body(i)
		s.rv = look(i)
		s.life = s.bot.get_node_or_null(^"Life")
		if s.life != null:
			s.life.set_process(false)
		s.seat = _seats[i]
		s.home = s.bot.global_position
		s.for_s = 0.6 * i + randf() * 0.8  # they do not start as one
		s.rv.mood = RobotVisual.MOOD_READY
		s.rv.attend = Vector3.ZERO
		_all.append(s)


func step(delta: float) -> bool:
	for i: int in range(_all.size() - 1, -1, -1):
		if not _may_rest(who[i]):
			_let_go(i)
	if _all.is_empty() or (_all.size() < 2 and not _dawn):
		return false
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.5
		if not _look_about():
			return false
	_nod_off_t -= delta
	_calm_t -= delta
	_stirring(delta)
	var lumi: Vector3 = _lumi()
	for i: int in range(_all.size() - 1, -1, -1):
		var s: Sleeper = _all[i]
		s.t += delta
		if s.state == LEAVE and (s.t > 9.0 or (s.t > 0.2 and not s.bot.has_goal())):
			_let_go(i)
		else:
			_act(s, i, lumi)
	return not _all.is_empty()


## Twice a second: the light, Lumi, and the lantern. false: nobody is there to see them.
func _look_about() -> bool:
	if not is_instance_valid(stage.crew.focus) or not is_instance_valid(_sky):
		return false
	var far: float = _lumi().distance_to(_hearth)
	if far > LEFT_BEHIND_M:
		return false
	if not _dawn and _sky.daylight > LIGHT:
		_dawn = true
		_nod_off_t = 1.5
		if _lantern != null:
			_lantern.put_out(5.0)
			_lantern = null
	if _dawn:
		return true
	if _lantern == null and _all.filter(func(s: Sleeper) -> bool: return s.state >= TALK).size() >= 2:
		_lantern = Lantern.new()
		stage.add_child(_lantern)
		# The robots know how high the drawn floor lies over the globe here (a pad, a street).
		_lantern.set_down(_hearth + _all[0].bot.dir * _all[0].rv.position.y, _all[0].bot.dir)
	if far < COME_M + 2.5 and _calm_t <= 0.0:
		_greet()
	return true


## Lumi has come close: the nearest looks up, now and then a second one.
func _greet() -> void:
	var lumi: Vector3 = _lumi()
	var close: Array[Sleeper] = _all.filter(func(s: Sleeper) -> bool:
		return s.state in [SLEEP, STIR] and s.bot.global_position.distance_to(lumi) < COME_M)
	if close.is_empty():
		return
	close.sort_custom(func(a: Sleeper, b: Sleeper) -> bool:
		return a.bot.global_position.distance_squared_to(lumi) < b.bot.global_position.distance_squared_to(lumi))
	# At least one sleeps on, also in a pair.
	for k: int in mini(randi_range(1, 2), maxi(1, mini(close.size(), _all.size() - 1))):
		_to(close[k], LOOK_UP, randf_range(8.0, 14.0))
		close[k].rv.nod(0.0 if Settings.reduced_motion else 0.5)
	_calm_t = 45.0


## One lifts its head and looks round, then sleeps on.
func _stirring(delta: float) -> void:
	_stir_t -= delta
	if _stir_t > 0.0 or _dawn:
		return
	_stir_t = randf_range(20.0, 45.0)
	var s: Sleeper = _all[randi() % _all.size()]
	if s.state == SLEEP and s.t > 8.0 and not Settings.reduced_motion:
		_to(s, STIR, randf_range(4.5, 6.5))


func _act(s: Sleeper, i: int, lumi: Vector3) -> void:
	var rv: RobotVisual = s.rv
	if _dawn and s.state < WAKE and _nod_off_t <= 0.0:
		_nod_off_t = randf_range(2.0, 4.5)
		s.bot.goal = Vector3.ZERO  # one that was still on its way
		_to(s, WAKE, 2.5)
	match s.state:
		DRIVE:
			if s.for_s > 0.0 and s.t > s.for_s:
				s.for_s = 0.0
				s.bot.go_to_point(s.seat)
			elif s.for_s <= 0.0 and (not s.bot.has_goal() or s.t > 20.0):
				s.bot.goal = Vector3.ZERO
				_to(s, TURN, 6.0)
		TURN:
			if _face(s) or s.t > s.for_s:
				_to(s, TALK, randf_range(4.0, 7.0))
		TALK:
			# From one to the next, or at Lumi if he stands by.
			var mate: Sleeper = _all[(i + 1 + int(s.t / 2.6)) % _all.size()]
			var at_him: bool = lumi.distance_to(s.bot.global_position) < COME_M
			rv.attend = lumi if at_him else (_head(mate) if mate != s else Vector3.ZERO)
			if s.t > s.for_s and _nod_off_t <= 0.0:
				_nod_off_t = randf_range(2.5, 5.0)
				_to(s, SLEEP)
		STIR:
			var way: Vector3 = s.bot.heading.rotated(s.bot.dir, 0.8 * sin(s.t / s.for_s * TAU))
			rv.attend = _head(s) + way * 4.0 if s.t > 0.7 else Vector3.ZERO
			if s.t > s.for_s:
				_to(s, SLEEP)
		LOOK_UP:
			rv.attend = lumi
			if s.t > s.for_s or lumi.distance_to(s.bot.global_position) > GONE_M:
				_to(s, SLEEP)
		WAKE:
			if s.t > s.for_s:
				if not Settings.reduced_motion:
					rv.stretch()
				_to(s, STRETCH, 2.6)
		STRETCH:
			if s.t > s.for_s:
				_to(s, LEAVE)
				_part(s)


func _to(s: Sleeper, state: int, for_s: float = 0.0) -> void:
	s.state = state
	s.t = 0.0
	s.for_s = for_s
	s.rv.mood = RobotVisual.MOOD_REST if state == SLEEP else RobotVisual.MOOD_READY
	s.rv.attend = Vector3.ZERO
	s.bot.look_turn = 0.0


## Turns on the spot to the hearth. true: it looks there.
func _face(s: Sleeper) -> bool:
	var to: Vector3 = SphereMath.tangent_dir(_hearth - s.bot.global_position, s.bot.dir, s.bot.heading)
	var a: float = s.bot.heading.signed_angle_to(to, s.bot.dir)
	s.bot.look_turn = clampf(a * 2.0, -1.3, 1.3)
	return absf(a) < 0.06


## A little apart again, the way it came.
func _part(s: Sleeper) -> void:
	var sf: SphereSurface = stage.crew.surface
	var way: Vector3 = SphereMath.tangent_dir(s.home - _hearth, s.bot.dir, -s.bot.heading)
	var to: Vector3 = sf.ground(SphereMath.advance(s.bot.dir, way, randf_range(2.0, 3.5) / sf.radius)[0])
	if _off_walls(to, stage.crew.swarm.obstacles_near(s.bot.dir, 6.0)):
		s.bot.go_to_point(to)


func _head(s: Sleeper) -> Vector3:
	return s.bot.global_position + s.bot.dir * HEAD_M


func _lumi() -> Vector3:
	var f: Node3D = stage.crew.focus
	return f.global_position + f.global_basis.y.normalized() * BotLife.LOOK_UP_M


## Back to its own life. A path to work is already set by then and stays.
func _let_go(i: int) -> void:
	var s: Sleeper = _all[i]
	_all.remove_at(i)
	who.remove_at(i)
	if is_instance_valid(s.bot):
		s.bot.look_turn = 0.0
		s.rv.mood = RobotVisual.MOOD_READY
		s.rv.attend = Vector3.ZERO
		if s.life != null:
			s.life.set_process(true)


func end() -> void:
	for i: int in range(_all.size() - 1, -1, -1):
		_let_go(i)
	if is_instance_valid(_lantern):
		_lantern.put_out(1.0)
	_lantern = null


## A low lantern in the middle: one small light without a shadow. It puts itself away.
class Lantern extends Node3D:
	const GLOW := Color(1.0, 0.7, 0.36)
	const BRIGHT: float = 2.2
	const LIGHT_E: float = 1.6
	var _glass: StandardMaterial3D
	var _light: OmniLight3D
	var _tween: Tween

	func _init() -> void:
		name = "NightLantern"
		var frame := MeshInstance3D.new()
		frame.mesh = KitMesh.cached("night_lantern", _frame) as ArrayMesh
		KitMat.apply(frame)
		frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(frame)
		var glass := MeshInstance3D.new()
		glass.mesh = ProcMesh.cyl(0.062, 0.07, 0.15, 14)
		glass.position.y = 0.135
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glass = Mats.lamp(GLOW, 0.0)
		glass.material_override = _glass
		add_child(glass)
		if Settings.quality > 0:
			_light = OmniLight3D.new()
			_light.light_color = GLOW
			_light.light_energy = 0.0
			_light.omni_range = 4.2
			_light.omni_attenuation = 1.3
			_light.shadow_enabled = false
			_light.distance_fade_enabled = true
			_light.distance_fade_begin = 35.0
			_light.distance_fade_length = 10.0
			_light.position.y = 0.42
			add_child(_light)

	static func _frame() -> ArrayMesh:
		var b := KitMesh.Builder.new(77)
		var iron: String = "paint:#355a57"
		var brass: String = "paint:#bd8544"
		b.cyl(iron, 0.1, 0.045, Transform3D.IDENTITY, 0.012, 14)
		b.cyl(brass, 0.082, 0.018, KitMesh.xf(Vector3(0, 0.044, 0)), 0.005, 14)
		for k: int in 4:
			var a: float = TAU * (k + 0.5) / 4.0
			var ray := Vector3(cos(a), 0.0, sin(a)) * 0.082
			b.rod(iron, ray + Vector3.UP * 0.05, ray + Vector3.UP * 0.225, 0.007, 5)
		b.cyl(brass, 0.092, 0.02, KitMesh.xf(Vector3(0, 0.212, 0)), 0.006, 14)
		b.cyl(iron, 0.066, 0.045, KitMesh.xf(Vector3(0, 0.23, 0)), 0.018, 14)
		b.tube(brass, PackedVector3Array([Vector3(-0.085, 0.225, 0), Vector3(-0.07, 0.34, 0), Vector3(0.07, 0.34, 0), Vector3(0.085, 0.225, 0)]), 0.006, 5, 0.05)
		return b.commit()

	func set_down(at: Vector3, up: Vector3) -> void:
		global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, SphereMath.any_perpendicular(up)), at)
		scale = Vector3.ONE * 0.01
		_tween = create_tween()
		_tween.tween_property(self, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_SINE)
		_tween.tween_method(_shine, 0.0, 1.0, 2.5)

	func _shine(k: float) -> void:
		_glass.emission_energy_multiplier = BRIGHT * k
		if _light != null:
			_light.light_energy = LIGHT_E * k

	func put_out(over_s: float) -> void:
		if not is_inside_tree():
			queue_free()
			return
		_tween.kill()
		_tween = create_tween()
		_tween.tween_method(_shine, _glass.emission_energy_multiplier / BRIGHT, 0.0, over_s)
		_tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.4).set_trans(Tween.TRANS_SINE)
		_tween.tween_callback(queue_free)
