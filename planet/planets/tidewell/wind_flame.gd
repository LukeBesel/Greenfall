extends Node3D
## Carrying the flame before the big wind (a job of wind_work.gd): a covered hearth burns by the first
## of a row of storm lamps. Lumi takes a flame from it on a taper and carries it to the next lamp;
## every lit lamp is a source again. A gust blows a bare flame out, unless he stands in the lee of a
## windbreak or right by a hearth or a lamp. A flame blown out is only fetched again, and after three
## on the way to the same lamp the gusts stay too weak for a fourth.
##
## Where things stand is looked for once and saved: run.state["flame"]["site:job"] = {hearth: [x, y, z],
## lamps: [[x, y, z] ..], breaks: [[x, y, z, kind] ..]} (unit directions). run.state["flame_told"]: how the lee works has been
## said. The models: wind_flame_props.gd.

const Props := preload("res://planet/planets/tidewell/wind_flame_props.gd")
const STATE: String = "flame"
const TOLD: String = "flame_told"

const REACH_M: float = 2.6
const SAFE_M: float = 3.0          # round a hearth or a lamp no gust takes the flame
const LEE_M: float = 4.4           # so far behind a windbreak the air is still
const LEE_HALF_M: float = 1.4
const STAND_M: float = 1.25        # where to wait behind it
const SHORE_M: float = 3.0         # dry ground begins so far outside the base's own sea
const LOOKS: int = 500
const WALK_M: float = 34.0         # the longest way between two lamps
const STEP_M: float = 8.5          # of the way from one shelter to the next
## [x, z] round a place that must be open ground: a lamp's or the hearth's, a windbreak's.
const ROUND: Array = [[0, 0], [1.6, 0], [-1.6, 0], [0, 1.6], [0, -1.6], [1.1, 1.1], [-1.1, -1.1]]
const WALL: Array = [[0, 0], [1.25, 0], [-1.25, 0], [2.3, 0.9], [-2.3, 0.9], [2.3, -0.9], [-2.3, -0.9], [0, 1.2], [0, -1.3], [0, -2.4]]
const HEARTH_M: Array[float] = [7.5, 6.5, 8.5, 5.5, 9.5, 4.6, 3.8]
const WARN_S: float = 2.5
const BLOWS: float = 0.55          # a gust this strong takes a bare flame ..
const BLOWS_S: float = 0.45        # .. after so long
const WEAK: float = 0.4            # all a gust reaches once it has taken the flame MISSES times
const MISSES: int = 3
const PACE: float = 4.2            # m/s, a little under Lumi's walk
const ARM := Vector2(1.2, 0.45)    # his right arm raised before him and a little out
const FAR_M: float = 70.0
const STREAKS: int = 26
const STREAKS_M: float = 16.0      # the streaks part round a windbreak this near

var run: Node3D
var site: int = -1
var id: String = ""
var count: int = 0

var _ready_: bool = false          # all stands; it is put up over a few frames
var _first: Vector3
var _sea := Vector3.UP             # the middle of the base's own sea (unit direction) and how far it reaches
var _sea_m: float = 0.0
var _lamps: Array[Node3D] = []
var _lit: Array[bool] = []
var _misses: Array[int] = []
var _hearth: Node3D
var _breaks: Array[Transform3D] = []
var _breaks_in: Array[Transform3D] = []  # their inverses

var _burns: bool = false           # Lumi carries a flame
var _taper: Node3D
var _flame: MeshInstance3D
var _flame_mat: ShaderMaterial
var _glow: OmniLight3D
var _hold: float = 0.0             # 0 .. 1: the arm raised, the taper out
var _life: float = 0.0             # the flame's size
var _bare: float = 0.0             # 0 in still air .. 1 in the open
var _risk: float = 0.0
var _fires: Array[ShaderMaterial] = []  # of hearth and lamps: they stir, they never go out

var _streaks: MultiMeshInstance3D
var _streak_break: int = -1
var _streak: PackedVector3Array = []    # x, z in the windbreak's frame, and how much shows
var _streak_h: PackedVector3Array = []  # its ground: before, at and behind the windbreak


func _init() -> void:
	name = "WindFlame"
	process_priority = 50  # after Lumi's model has set his arms


func setup(p_run: Node3D, p_site: int, p_id: String, spec: Dictionary, at: Array[Transform3D]) -> void:
	run = p_run
	site = p_site
	id = p_id
	count = int(spec["n"])
	_first = at[0].origin
	var plan: Dictionary = await _plan(at)
	_hearth = Props.hearth()
	add_child(_hearth)
	_hearth.global_transform = run.work.frame_at(_dir(plan["hearth"]))
	_find_fires(_hearth)
	run.use_spot(_hearth, REACH_M, tr("%s   take a flame from the hearth") % "E", _take,
		func() -> bool: return _now() and not _burns)
	for e: Array in plan["breaks"]:
		var wall: Node3D = Props.windbreak(int(e[3]), _breaks.size() % 4)
		add_child(wall)
		wall.global_transform = run.work.frame_at(_dir(e))
		_breaks.append(wall.global_transform)
		_breaks_in.append(wall.global_transform.affine_inverse())
		await get_tree().process_frame
	for k: int in count:
		var post := Node3D.new()
		add_child(post)
		post.global_transform = run.work.frame_at(_dir(plan["lamps"][k]))
		_lamps.append(post)
		_misses.append(0)
		_lit.append(run.unit_done(site, _unit(k)))
		_dress(k)
		run.use_spot(post, REACH_M, _lamp_words.bind(k), _use_lamp.bind(k),
			func() -> bool: return _now() and _burns != _lit[k])
		await get_tree().process_frame
	_make_taper()
	_make_streaks()
	_ready_ = true


func _exit_tree() -> void:
	for n: Node3D in _lamps:
		run.free_spot(n)
	if _hearth != null:
		run.free_spot(_hearth)


func _unit(k: int) -> String:
	return "%s:%d" % [id, k]


func _now() -> bool:
	return _ready_ and run.work.is_now(id)


static func _dir(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2]).normalized()


# --- Where things stand ---------------------------------------------------------------------------

func _plan(at: Array[Transform3D]) -> Dictionary:
	if not run.state.has(STATE):
		run.state[STATE] = {}
	var all: Dictionary = run.state[STATE]
	var key: String = "%d:%s" % [site, id]
	if not all.has(key):
		all[key] = await _look(at)
		run.save()
	return all[key]


## The places given, but none in the base's own sea, under a deck or in a wall, and never two lamps on
## the same one: such a lamp goes to the nearest open ground, a walk from the one before.
func _lamp_places(at: Array[Transform3D], reach: TargetReach) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for k: int in count:
		var given: Transform3D = at[mini(k, at.size() - 1)]
		var taken: Array = out.map(func(o: Transform3D) -> Array: return [o.origin, 3.0])
		var near: bool = k == 0 or given.origin.distance_to(out[-1].origin) < WALK_M
		if near and _free(given, ROUND, 1.5, false, reach, taken):
			out.append(given)
		else:
			out.append(await _moved(given if near else out[-1], out, reach))
	return out


func _moved(given: Transform3D, others: Array[Transform3D], reach: TargetReach) -> Transform3D:
	for want: Array in [[14.0, 26.0, true], [14.0, WALK_M, false], [4.0, 60.0, false]]:  # from the last one: at least, at most; clean ground
		var taken: Array = others.map(func(o: Transform3D) -> Array: return [o.origin, want[0]])
		for turn: int in LOOKS:  # outward in a spiral
			if turn % 60 == 59:
				await get_tree().process_frame
			var a: float = 2.4 * turn
			var m: float = 2.2 * sqrt(turn + 1.0)
			var next: Transform3D = run.work.frame_at((given * Vector3(cos(a) * m, 0, sin(a) * m)).normalized())
			if not others.is_empty() and next.origin.distance_to(others[-1].origin) > float(want[1]):
				continue
			if _free(next, ROUND, 1.5, want[2], reach, taken):
				return next
	return given


func _look(at: Array[Transform3D]) -> Dictionary:
	var reach: TargetReach = TargetReach.for_world(run.world(), true)
	for sea: Node in run.purpose().sm.prefab(site).find_children("TideSite_*", "", true, false):
		_sea = (sea as Node3D).global_position.normalized()
		_sea_m = float(sea.get("radius")) + SHORE_M
	var spots: Array[Transform3D] = await _lamp_places(at, reach)
	var taken: Array = []  # [place, room]
	for s: Transform3D in spots:
		taken.append([s.origin, 3.0])
	var works: Array = run.row(site)["work"]
	var places: Array = run.state["places"].get(str(site), [])
	for i: int in places.size():
		if str(i) != id:
			for d: Array in places[i]:
				taken.append([run.work.terrain().ground(_dir(d)), float(run.cfg["room"][works[i]["do"]]) + 0.5])
	await get_tree().process_frame
	var hearth: Transform3D = _hearth_place(spots, reach, taken)
	taken.append([hearth.origin, 3.0])
	var breaks: Array = []
	var from: Vector3 = hearth.origin
	for s: Transform3D in spots:
		var way: Vector3 = s.origin - from
		var n: int = maxi(ceili(way.length() / STEP_M) - 1, 1 if way.length() > 6.5 else 0)
		for i: int in n:
			var side: float = 1.0 if breaks.size() % 2 == 0 else -1.0
			var found: Transform3D = _break_place(from + way * (i + 1.0) / (n + 1.0), way.normalized(), side, reach, taken)
			if found != Transform3D.IDENTITY:
				taken.append([found.origin, 3.4])
				breaks.append(_saved(found) + [breaks.size() % 3])
		from = s.origin
		await get_tree().process_frame
	return {"hearth": _saved(hearth), "lamps": spots.map(_saved), "breaks": breaks}


static func _saved(f: Transform3D) -> Array:
	var d: Vector3 = f.origin.normalized()
	return [d.x, d.y, d.z]


## A short walk from the first lamp, away from the second.
func _hearth_place(spots: Array[Transform3D], reach: TargetReach, taken: Array) -> Transform3D:
	var up: Vector3 = spots[0].origin.normalized()
	var away: Vector3 = spots[0].basis.x
	if spots.size() > 1:
		away = SphereMath.tangent_dir(spots[0].origin - spots[1].origin, up, away)
	for clean: bool in [true, false]:
		for m: float in HEARTH_M:
			for k: int in 12:
				@warning_ignore("integer_division")
				var turn: float = PI / 6.0 * ((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)
				var f: Transform3D = run.work.frame_at((spots[0].origin + away.rotated(up, turn) * m).normalized())
				if _free(f, ROUND, 1.5, clean, reach, taken):
					return f
	return run.work.frame_at((spots[0].origin + away * 3.4).normalized())


## Square to the wind and a step upwind of the way, so that the way leads through its lee; where the
## way runs along with the wind it stands beside it instead. IDENTITY: no room.
func _break_place(mid: Vector3, way: Vector3, side: float, reach: TargetReach, taken: Array) -> Transform3D:
	var f: Transform3D = run.work.frame_at(mid.normalized())
	var along: float = absf(way.dot(f.basis.z))
	var ideal: Vector3 = mid + f.basis.z * STAND_M + f.basis.x * side * 1.9 * along
	for clean: bool in [true, false]:
		for m: float in [0.0, 1.0, 2.0, 3.0, 4.2, 5.6, 7.2, 9.0]:
			for k: int in (1 if m == 0.0 else 12):
				var a: float = TAU * k / 12.0
				var t: Transform3D = run.work.frame_at((ideal + (f.basis.x * cos(a) + f.basis.z * sin(a)) * m).normalized())
				if _free(t, WALL, 1.8, clean, reach, taken):
					return t
	return Transform3D.IDENTITY


## Whether the points [x, z] round a place are open, nearly level ground and nothing else needs it.
func _free(f: Transform3D, points: Array, room: float, clean: bool, reach: TargetReach, taken: Array) -> bool:
	if f.origin.normalized().angle_to(_sea) * run.mail.lane.radius < _sea_m:
		return false
	for t: Array in taken:
		if f.origin.distance_to(t[0]) < float(t[1]) + (room - 1.5):
			return false
	var lane: RefCounted = run.mail.lane
	var cell: int = lane.grid.cell_at_exact(f.origin)
	if clean and lane.cells.is_dirty(cell):
		return false
	var up: Vector3 = f.origin.normalized()
	if lane.solids.is_valid():
		for s: Array in lane.solids.call(up, 16.0):
			if up.angle_to(s[0]) * lane.radius < float(s[1]) + room:
				return false
	for p: Array in points:
		var d: Vector3 = (f * Vector3(p[0], 0, p[1])).normalized()
		if absf(run.work.terrain().ground(d).length() - f.origin.length()) > 0.55 or not reach.is_free(d):
			return false
		if reach._surface_h(d, null) > 0.05:  # under a deck, which the test above takes for a floor
			return false
	return true


# --- What stands there ----------------------------------------------------------------------------

func _dress(k: int) -> void:
	for old: Node in _lamps[k].get_children():
		old.queue_free()
	var look: Node3D = Props.lamp(_lit[k])
	_lamps[k].add_child(look)
	_find_fires(look)


func _find_fires(look: Node3D) -> void:
	for n: Node in look.get_children():
		if n.name.begins_with("Fire"):
			_fires.append((n as MeshInstance3D).material_override as ShaderMaterial)


func _make_taper() -> void:
	_taper = Props.taper()
	_taper.visible = false
	add_child(_taper)
	_flame = Props.flame(0.26, 5.1)
	_flame.position = Vector3(0, Props.TAPER_M - 0.02, 0)
	_flame_mat = _flame.material_override as ShaderMaterial
	_taper.add_child(_flame)
	_glow = Props.light(1.1, 5.0)
	_glow.position = Vector3(0, Props.TAPER_M + 0.12, 0)
	_taper.add_child(_glow)


# --- E --------------------------------------------------------------------------------------------

func _lamp_words(k: int) -> String:
	return (tr("%s   take a flame from the lamp") if _lit[k] else tr("%s   light the storm lamp")) % "E"


func _use_lamp(k: int) -> void:
	if _lit[k]:
		_take()
	elif _burns:
		_light(k)


func _take() -> void:
	_burns = true
	_risk = 0.0
	Audio.play("whoosh", 1.35, -14.0)
	if not run.state.get(TOLD, false):
		run.state[TOLD] = true
		run.save()
		EventBus.toast.emit(tr("A gust blows a bare flame out. Behind a windbreak the air is still. Wait there until it has passed."), "info")


func _light(k: int) -> void:
	_lit[k] = true
	_dress(k)
	var light: OmniLight3D = _lamps[k].get_child(-1).find_children("*", "OmniLight3D", false, false)[0]
	var full: float = light.light_energy
	light.light_energy = 0.0
	light.create_tween().tween_property(light, "light_energy", full, 1.6).set_trans(Tween.TRANS_SINE)
	Audio.play("whoosh", 1.1, -13.0)
	Audio.play("chime", 0.72 + 0.07 * k, -9.0)
	if _next() < 0:
		_burns = false  # the last one: he puts the taper away
	run.finish_unit(site, _unit(k))


func _blown_out() -> void:
	_burns = false
	_risk = 0.0
	var k: int = _next()
	if k >= 0:
		_misses[k] += 1
	Vfx.burst("steam", _flame.global_position, Color(0.72, 0.72, 0.7, 0.55), 0.35)
	Audio.play("whoosh", 1.8, -15.0)


# --- Wind and flame -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _ready_:
		return
	var now: bool = _now()
	var lumi: Patch = run.lumi()
	if lumi == null:
		return
	var at: Vector3 = lumi.global_position
	var busy: bool = run.mail._hopping() or bool(run.world().call("any_modal_open"))
	if _burns and (not now or run.mail._hopping() or run.mail.boat.aboard or at.distance_to(_lamps[_near_lamp(at)].global_position) > FAR_M):
		_burns = false  # he goes to do something else
	var gust: float = _gust()
	var soon: float = clampf(1.0 - run.sky.gust_in() / WARN_S, 0.0, 1.0) if not _weak() else 0.0
	var blow: float = maxf(gust, 0.45 * soon)
	Props.set_gust(maxf(float(run.sky.gust), 0.25 * soon))
	_stir_fires(blow, at)
	var still: bool = sheltered(at)
	_bare = move_toward(_bare, 0.0 if still else 1.0, delta * 4.0)
	if _burns and not busy:
		_risk = _risk + delta if gust > BLOWS and not still else 0.0
		if _risk > BLOWS_S:
			_blown_out()
	_carry(delta, lumi, blow * _bare)
	_drive_streaks(delta, at, blow if now and not busy else 0.0)


## The gust as Lumi's flame feels it: kinder after MISSES flames lost on the way to one lamp.
func _gust() -> float:
	return minf(float(run.sky.gust), WEAK) if _weak() else float(run.sky.gust)


func _weak() -> bool:
	var k: int = _next()
	return k >= 0 and _misses[k] >= MISSES


## Whether the air at a place is still: the way upwind from it meets a windbreak, or a hearth or a
## lamp stands right there.
func sheltered(p: Vector3) -> bool:
	return _near_fire(p) or _lee_of(p) >= 0


func _near_fire(p: Vector3) -> bool:
	if p.distance_to(_hearth.global_position) < SAFE_M:
		return true
	for n: Node3D in _lamps:
		if p.distance_to(n.global_position) < SAFE_M:
			return true
	return false


func _lee_of(p: Vector3) -> int:
	for i: int in _breaks_in.size():
		var l: Vector3 = _breaks_in[i] * p
		if l.z < 0.45 and l.z > -LEE_M and absf(l.x) < LEE_HALF_M:
			return i
	return -1


## The taper in his right hand, held out before him, and what the wind does to its flame.
func _carry(delta: float, lumi: Patch, blow: float) -> void:
	_hold = move_toward(_hold, 1.0 if _burns else 0.0, delta * (4.0 if _burns else 0.9))
	_life = move_toward(_life, 1.0 if _burns else 0.0, delta * (3.0 if _burns else 7.0))
	_taper.visible = _hold > 0.02 and lumi.is_visible_in_tree()
	if not _taper.visible:
		return
	var up: Vector3 = lumi.up()
	var on: Vector3 = lumi.forward()
	var ease_: float = smoothstep(0.0, 1.0, _hold)
	var arm: Node3D = lumi.model.get("_arm_r") as Node3D
	if arm != null and lumi.carried.is_empty():
		arm.rotation.x = lerpf(arm.rotation.x, ARM.x, ease_)
		arm.rotation.z = lerpf(arm.rotation.z, ARM.y, ease_)
	var stick: Vector3 = (up + on * 0.15 + on.cross(up) * 0.3).normalized()  # clear of his head
	_taper.global_transform = Transform3D(SphereMath.basis_from_up_fwd(stick, on).scaled(Vector3.ONE * maxf(ease_, 0.05)), lumi.model.claw_point())
	var life: float = maxf(_life, 0.01)
	_flame.scale = Vector3(0.17, 0.27 * life, 0.17)
	_glow.light_energy = 1.1 * _life
	var lean: Vector3 = run.sky.wind_dir(lumi.global_position) * blow * 0.95 - lumi.sphere_motor.hv * 0.05
	_flame_mat.set_shader_parameter("lean", lean)
	_flame_mat.set_shader_parameter("stir", _calm(0.15 + 0.85 * blow))


## The fires that stay: they duck a little when it blows.
func _stir_fires(blow: float, at: Vector3) -> void:
	if at.distance_to(_hearth.global_position) > FAR_M * 3.0:
		return
	var stir: float = _calm(0.12 + 0.4 * blow)
	for m: ShaderMaterial in _fires:
		m.set_shader_parameter("stir", stir)


static func _calm(stir: float) -> float:
	return stir * 0.35 if Settings.reduced_motion else stir


# --- Sand and spray round a windbreak -------------------------------------------------------------

func _make_streaks() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 4:
		for v: Array in [[0, -1], [1, -1], [0, 1], [1, -1], [1, 1], [0, 1]]:
			var t: float = (k + v[0]) / 4.0
			st.set_color(Color(1, 1, 1, sin(PI * t)))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(0.014 * v[1] * (0.4 + sin(PI * t)), 0.008 * v[1], t - 0.5))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	st.set_material(mat)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = st.commit()
	many.instance_count = STREAKS
	_streaks = MultiMeshInstance3D.new()
	_streaks.multimesh = many
	_streaks.custom_aabb = AABB(Vector3(-6, -2, -9), Vector3(12, 5, 18))
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks.visible = false
	add_child(_streaks)
	_streak.resize(STREAKS)
	_streak_h.resize(STREAKS)


## They come from upwind, part round the windbreak and leave its lee empty.
func _drive_streaks(delta: float, at: Vector3, blow: float) -> void:
	var near: int = _near_break(at)
	if near != _streak_break:
		_streak_break = near
		if near >= 0:
			_streaks.global_transform = _breaks[near]
			for i: int in STREAKS:
				_new_streak(i, randf_range(-7.0, 6.0))
	_streaks.visible = near >= 0 and blow > 0.03
	if not _streaks.visible:
		return
	var many: MultiMesh = _streaks.multimesh
	var pace: float = lerpf(3.0, 9.5, blow) * (0.6 if Settings.reduced_motion else 1.0)
	var strong: float = blow * (0.22 if Settings.reduced_motion else 0.42)
	for i: int in STREAKS:
		var s: Vector3 = _streak[i]
		s.y -= pace * delta
		if s.y < -7.0:
			_new_streak(i, 6.0)
			s = _streak[i]
		var inside: bool = absf(s.x) < LEE_HALF_M + 0.15
		if inside and s.y < 2.2 and s.y > 0.2:  # it is pushed aside, unless it comes in the middle
			s.x += signf(s.x) * delta * pace * 0.45
		var shown: float = 0.0 if inside and s.y < 0.5 and s.y > -LEE_M - 0.8 else 1.0
		s.z = move_toward(s.z, shown, delta * 6.0) if shown > 0.0 else 0.0
		_streak[i] = s
		var h: Vector3 = _streak_h[i]
		var ground: float = lerpf(h.y, h.x, s.y / 6.0) if s.y > 0.0 else lerpf(h.y, h.z, -s.y / 7.0)
		var long: float = 0.7 + 0.12 * (i % 7)
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, 1, long)), Vector3(s.x, ground + 0.05 + 0.055 * (i % 6), s.y)))
		many.set_instance_color(i, Color(0.9, 0.88, 0.8, s.z * strong))


func _new_streak(i: int, z: float) -> void:
	var x: float = randf_range(-3.8, 3.8)
	_streak[i] = Vector3(x, z, 0.0)
	_streak_h[i] = Vector3(_ground_under(x, 6.0), _ground_under(x, 0.0), _ground_under(x, -7.0))


## The ground's height in the frame of the windbreak the streaks are at.
func _ground_under(x: float, z: float) -> float:
	var dir: Vector3 = (_breaks[_streak_break] * Vector3(x, 0, z)).normalized()
	return (_breaks_in[_streak_break] * run.work.terrain().ground(dir)).y


func _near_break(at: Vector3) -> int:
	var best: int = -1
	var best_m: float = STREAKS_M
	for i: int in _breaks.size():
		var m: float = _breaks[i].origin.distance_to(at)
		if m < best_m:
			best_m = m
			best = i
	return best


# --- For the card and the test player -------------------------------------------------------------

func _next() -> int:
	return _lit.find(false)


func _near_lamp(at: Vector3) -> int:
	var best: int = 0
	for k: int in _lamps.size():
		if _lamps[k].global_position.distance_to(at) < _lamps[best].global_position.distance_to(at):
			best = k
	return best


func focus() -> Dictionary:
	if not _ready_:
		return {"pos": _first}
	var k: int = _next()
	if k < 0:
		return {}
	var at: Vector3 = run.lumi().global_position
	if not _burns:
		var from: Vector3 = _source(at)
		return {"pos": from, "way": _round(at, from)}
	var goal: Vector3 = _lamps[k].global_position
	return {"pos": goal, "way": _round(at, _stop(at, goal))}


## The nearest fire to take a flame from.
func _source(at: Vector3) -> Vector3:
	var best: Vector3 = _hearth.global_position
	for i: int in _lamps.size():
		if _lit[i] and _lamps[i].global_position.distance_to(at) < best.distance_to(at):
			best = _lamps[i].global_position
	return best


## The lamp itself when he can be there before the next gust, else the shelter nearest to it that he can
## reach in time, else the nearest one of all.
func _stop(at: Vector3, goal: Vector3) -> Vector3:
	if _weak():
		return goal
	var left_s: float = 0.0 if float(run.sky.gust) > 0.1 else run.sky.gust_in() - 0.6
	if (at.distance_to(goal) - SAFE_M + 1.0) / PACE < left_s or at.distance_to(goal) < SAFE_M:
		return goal
	var here: bool = sheltered(at)
	var best: Vector3 = at
	var best_m: float = at.distance_to(goal) - 2.0
	var near: Vector3 = at
	var near_m: float = INF
	for f: Transform3D in _breaks:
		var spot: Vector3 = f * Vector3(0, 0, -STAND_M)
		var walk: float = at.distance_to(spot)
		if walk < near_m:
			near_m = walk
			near = spot
		if (walk + 1.0) / PACE < left_s and spot.distance_to(goal) < best_m:
			best_m = spot.distance_to(goal)
			best = spot
	return best if here or best != at else near


## Round the end of a windbreak that stands between him and where he is going.
func _round(at: Vector3, to: Vector3) -> Vector3:
	for i: int in _breaks.size():
		var a: Vector3 = _breaks_in[i] * at
		var b: Vector3 = _breaks_in[i] * to
		if not _crosses(a, b):
			continue
		var x: float = signf(a.x + b.x) * (Props.BREAK_W * 0.5 + 1.2)
		if x == 0.0:
			x = Props.BREAK_W * 0.5 + 1.2
		var past := Vector3(x, 0, 0.6 * signf(b.z))
		if _crosses(a, past):
			past.z = maxf(absf(a.z), 0.6) * signf(a.z)
		return run.work.terrain().ground((_breaks[i] * past).normalized())
	return to


static func _crosses(a: Vector3, b: Vector3) -> bool:
	if a.z * b.z >= 0.0:
		return false
	return absf(lerpf(a.x, b.x, a.z / (a.z - b.z))) < Props.BREAK_W * 0.5 + 0.4
