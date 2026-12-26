extends "res://planet/planets/tidewell/fun_favours_play.gd"
## Kelp Shallows: a cleaning robot that believes it is a crab. It walks sideways along its way home,
## and only while it sees Lumi in front of its face: near enough, not too near, not behind it. Now and
## then it turns round to go the other claw first, so he has to find its front again; twice it stops
## and waves, and wants to be waved at. Home is a pool the others made. It stays there.
## For each leg it looks to the side where Lumi has room to stand; where there is none on either side
## (a narrow spit), it is content when he is near.

const SMOOTH: int = 2
const LEG_M: float = 17.0        # after so many metres it turns round
const WAVES: Array = [0.36, 0.72]  # shares of the way where it stops to wave
const LOST_HINT_S: float = 25.0
const WAVE_HINT_S: float = 12.0
const STEP_M: float = 2.0        # of the way, for looking at the ground beside it

var _bot: Node3D
var _look: RobotVisual
var _pool: Node3D
var _pool_flag: Node3D
var _line := PackedVector3Array()
var _along := PackedFloat32Array()
var _sides: Array[float] = []       # per leg: 1 or -1, where its face looks
var _narrow := PackedByteArray()    # per STEP_M: 1 where nobody can stand before its face
var _face := Vector3.ZERO
var _sees: bool = false
var _low: float = 1.0            # 1: sat down, 0: up on its wheels
var _hop: float = 0.0
var _t: float = 0.0
var _lost: float = 0.0
var _hinted: bool = false
var _waits: float = 0.0          # so long it has been waving


func way_m() -> float:
	return _along[_along.size() - 1] if not _along.is_empty() else 0.0


func gone_m() -> float:
	return way_m() if is_done() else minf(float(st().get("m", 0.0)), way_m())


func place_keys() -> Array[String]:
	return ["way", "pool", "m", "waved"]


func has_room() -> bool:
	return _bot != null


func lay_out() -> void:
	if not st().get("way") is Array:
		await _find_way()
		if not st().get("way") is Array:
			return
	for c: Variant in st()["way"]:
		_line.append((fun.field as SphereField).hex_center(int(c)))
	_line[0] = at
	_line[_line.size() - 1] = _saved_pool()
	for turn: int in SMOOTH:
		_line = _rounded(_line)
	_along.append(0.0)
	for i: int in _line.size():
		_line[i] = ground(_line[i])
		if i > 0:
			_along.append(_along[i - 1] + _line[i - 1].distance_to(_line[i]))
	var end: Vector3 = _line[_line.size() - 1]
	if not is_done():
		await _look_beside()
		for i: int in range(0, _line.size(), 2):  # no heap where it walks
			fun.make_room(_line[i], 2.4)
			if i % 8 == 0:
				await StoryScene.frame(self)
	fun.make_room(end, 2.4)
	host.call("keep_bare", end, 2.4)
	_pool = put(Props.crab_pool(true), facing(end, fun.pad(site)))
	if not is_done():
		_pool_flag = put(Props.pennant(), beside(_pool.global_transform, 1.4, -2.0))
	var bot := Node3D.new()
	bot.name = "Crab"
	add_child(bot)
	_look = RobotVisual.new()
	bot.add_child(_look)
	_look.build("scoopie", "salvage")
	var floor_light: StandardMaterial3D = _look.get("_ground_mat")
	if floor_light != null:
		floor_light.disable_fog = true  # the haze showed the whole square of it by day
	var shells: Node3D = Props.crab_dress()
	_look.add_child(shells)
	shells.position = _look.hopper_point + Vector3(0, 0.05, 0.1)
	_bot = bot
	_face = _wants_face(gone_m())
	_stand(0.0)
	usable(_bot, 3.6, func() -> String: return tr("wave back") if not is_done() else tr("wave at the crab"), _wave, func() -> bool: return is_done() or _waving() >= 0)


## A pool a good walk away, and the hexes there: over land, round the base and what else stands there.
func _find_way() -> void:
	var tried: Array = [at]
	for turn: int in 4:
		var to: Vector3 = await host.call("spot", site, at, float(cfg["way_near_m"]) - turn * 8.0, float(cfg["way_far_m"]) + turn * 20.0, 2.4, tried)
		if to == Vector3.ZERO:
			continue
		var grid: SphereGrid = fun.field.grid
		var shut: Dictionary = {}
		for p: Vector3 in host.call("taken_on", site):
			for c: int in grid.cells_within(p.normalized(), 7.0):
				shut[c] = true
		var from: int = fun.field.hex_at(at)
		var goal: int = fun.field.hex_at(to)
		var way: Array[int] = _way(from, goal, shut)
		if way.is_empty():
			way = _way(from, goal, {})
		if way.size() > 3:
			st()["way"] = Array(way)
			st()["pool"] = [to.x, to.y, to.z]
			st()["m"] = 0.0
			return
		tried.append(to)
	print("[tw-favours] the crab has no way home from there")


func _saved_pool() -> Vector3:
	var v: Array = st()["pool"]
	return Vector3(v[0], v[1], v[2])


## Which side has room for Lumi, leg by leg; the claws change over where both have.
func _look_beside() -> void:
	_narrow.resize(ceili(way_m() / STEP_M) + 1)
	for leg: int in ceili(way_m() / LEG_M) + 1:
		var usual: float = 1.0 if leg % 2 == 0 else -1.0
		var best: float = usual
		var least: int = 9999
		var shut_at: Array[int] = []
		for side: float in [usual, -usual]:
			var shut: Array[int] = []
			for i: int in range(ceili(leg * LEG_M / STEP_M), mini(ceili((leg + 1) * LEG_M / STEP_M), _narrow.size())):
				if not _room_before(i * STEP_M, side):
					shut.append(i)
			if shut.size() < least:
				least = shut.size()
				best = side
				shut_at = shut
		_sides.append(best)
		for i: int in shut_at:
			_narrow[i] = 1
		await StoryScene.frame(self)


func _room_before(m: float, side: float) -> bool:
	var p: Vector3 = _on_way(m)
	var face: Vector3 = _across(m) * side
	for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8]:
		for far: float in [4.5, 6.5, 9.0]:
			if is_open(ground(p + face.rotated(p.normalized(), turn) * far)):
				return true
	return false


func _way(from: int, to: int, shut: Dictionary) -> Array[int]:
	var field: SphereField = fun.field
	var cells: SphereCells = fun.purpose.sm.cells
	var back: Dictionary = {from: from}
	var open: Array[int] = [from]
	var i: int = 0
	while i < open.size() and i < 4000 and not back.has(to):
		var c: int = open[i]
		i += 1
		for n: int in field.grid.neighbors(c):
			if back.has(n) or (n != to and shut.has(n)) or cells.state[n] == 5 or field.is_water(n) or cells.has_flag(n, SphereCells.F_HUB) or field.hex_hub[n] != 0:
				continue
			back[n] = c
			open.append(n)
	var out: Array[int] = []
	if not back.has(to):
		return out
	var c: int = to
	while c != from:
		out.push_front(c)
		c = back[c]
	out.push_front(from)
	return out


static func _rounded(pts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0]])
	for i: int in pts.size() - 1:
		out.append(pts[i].lerp(pts[i + 1], 0.25))
		out.append(pts[i].lerp(pts[i + 1], 0.75))
	out.append(pts[pts.size() - 1])
	return out


func _on_way(m: float) -> Vector3:
	var hi: int = clampi(_along.bsearch(m), 1, _along.size() - 1)
	return _line[hi - 1].lerp(_line[hi], clampf((m - _along[hi - 1]) / maxf(_along[hi] - _along[hi - 1], 0.001), 0.0, 1.0))


## It goes sideways: its face looks across the way, to the other side after each leg.
func _wants_face(m: float) -> Vector3:
	return _across(m) * (_sides[mini(int(m / LEG_M), _sides.size() - 1)] if not _sides.is_empty() else 1.0)


func _across(m: float) -> Vector3:
	var up: Vector3 = _on_way(m).normalized()
	var on: Vector3 = (_on_way(minf(m + 1.5, way_m())) - _on_way(maxf(m - 1.5, 0.0))).slide(up).normalized()
	return on.cross(up).normalized()


## Which of its two waves it waits for now, -1 for none.
func _waving() -> int:
	var n: int = int(st().get("waved", 0))
	return n if not is_done() and n < WAVES.size() and gone_m() >= way_m() * float(WAVES[n]) - 0.05 else -1


func sees(p: Vector3) -> bool:
	var to: Vector3 = (p - _bot.global_position).slide(_bot.global_position.normalized())
	var m: float = to.length()
	if m > float(cfg["sees_m"]) or m < float(cfg["shy_m"]):
		return false
	var i: int = roundi(gone_m() / STEP_M)
	return to.angle_to(_face) < deg_to_rad(float(cfg["sees_deg"])) or (i < _narrow.size() and _narrow[i] == 1)


func _wave() -> void:
	_hop = 1.0
	sound(["tw_fun_crab_chirp", "blip"], 1.3, -6.0)
	later(0.45, func() -> void: sound(["tw_fun_crab_chirp", "blip"], 1.6, -6.0))
	if lumi.model != null and lumi.is_visible_in_tree():
		Vfx.burst("puff", _bot.global_position + _bot.global_position.normalized() * 0.2, Color(0.9, 0.88, 0.8, 0.6), 0.5)
	if _waving() >= 0:
		st()["waved"] = int(st().get("waved", 0)) + 1


func _process(delta: float) -> void:
	if _bot == null:
		return
	_t += delta
	if fun.near_m(_bot.global_position) > 90.0:
		return
	var walks: bool = false
	if not is_done():
		var was: bool = _sees
		_sees = not bool(host.call("elsewhere")) and sees(lumi.global_position)
		if _sees and not was:
			_hop = maxf(_hop, 0.35)
			if _t - _lost > 2.0:
				sound(["tw_fun_crab_chirp", "blip"], 1.15, -9.0)
				host.call("touch", id)
		if _sees:
			_lost = _t
		elif was:
			sound(["tw_fun_crab_low", "blip"], 0.7, -11.0)
		var want: Vector3 = _wants_face(gone_m())
		var off: float = _face.angle_to(want)
		if off > 0.02:  # it turns round whoever looks: he has to find its front again
			var up: Vector3 = _bot.global_position.normalized()
			_face = _face.slide(up).normalized().rotated(up, clampf(_face.signed_angle_to(want, up), -PI / float(cfg["turn_s"]) * delta, PI / float(cfg["turn_s"]) * delta))
		walks = _sees and off < 0.4 and _waving() < 0
		if walks:
			st()["m"] = minf(gone_m() + float(cfg["walk_ms"]) * delta, way_m())
			if gone_m() >= way_m() - 0.05:
				_home()
	else:
		var to: Vector3 = (lumi.global_position - _bot.global_position).slide(_bot.global_position.normalized())
		if to.length() < 9.0 and to.length() > 0.5:
			_face = _face.slerp(to.normalized(), 1.0 - exp(-2.0 * delta)) if _face.angle_to(to) < 3.0 else to.normalized()
	_low = move_toward(_low, 0.0 if walks or _waving() >= 0 or is_done() else 1.0, delta * 2.2)
	_hop = move_toward(_hop, 0.0, delta * 1.4)
	_look.animate(0.0, false, delta)
	_stand(1.0 if walks else 0.0)


func _stand(busy: float) -> void:
	var p: Vector3 = _on_way(gone_m())
	var up: Vector3 = p.normalized()
	var sway: float = 0.0
	if is_done():  # to and fro in its pool, a step at a time
		sway = sin(_t * 0.5) * 0.35
	var ahead: Vector3 = _face.slide(up).normalized()
	_bot.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, ahead), p)
	_look.position = Vector3(sway, absf(sin(_t * 9.0)) * 0.045 * busy + sin(clampf(_hop, 0.0, 1.0) * PI) * 0.22 - 0.05 * _low, 0)
	_look.rotation.z = sin(_t * 9.0) * 0.085 * busy + (0.14 * sin(_t * 6.0) if _waving() >= 0 else 0.0)
	_look.rotation.x = -0.1 * _low


func _home() -> void:
	_hop = 1.0
	sound(["tw_fun_splash", "sweep"], 0.9, -5.0)
	Vfx.burst("puff", _pool.global_position + _pool.global_position.normalized() * 0.3, Color(0.75, 0.92, 1.0, 0.8), 1.2)
	host.call("finish", id, _pool.global_position)
	if is_instance_valid(_pool_flag):
		host.call("lower", _pool_flag)
	_pool_flag = null


func poll(dt: float) -> void:
	if _bot == null or is_done() or fun.near_m(_bot.global_position) > 20.0:
		return
	_waits = _waits + dt if _waving() >= 0 else 0.0
	if _waits > WAVE_HINT_S:
		_waits = -60.0
		hint("crab_wave", tr("It waves. I think it wants somebody to come close and wave back."))
	elif not _hinted and gone_m() > 0.0 and _waving() < 0 and _t - _lost > LOST_HINT_S:
		_hinted = true
		hint("crab", tr("It can't see you there. It only looks where its face is."))


func demo(p: Node) -> void:
	p.call("say", "crab: %.0f m to its pool, %d narrow places" % [way_m(), _narrow.count(1)], way_m() > 25.0)
	var was: float = gone_m()
	lumi.global_position = ground(_bot.global_position - _face * 5.0) + lumi.up()
	await p.call("seconds", 2.0)
	p.call("say", "crab: behind its back it stays where it is", gone_m() == was or _narrow[roundi(was / STEP_M)] == 1)
	var t0: float = p.call("now")
	var shots: int = 0
	var told: float = 0.0
	while not is_done() and float(p.call("now")) - t0 < 300.0:
		var to: Vector3 = ground(_bot.global_position + _wants_face(gone_m()) * 5.0)
		if flat_m(lumi.global_position, to) > 1.5:
			lumi.global_position = to + lumi.up() * 0.6
			lumi.sphere_motor.hv = Vector3.ZERO
		if gone_m() > told + 10.0:
			told = gone_m()
			print("[tw-favours] crab at %.0f m after %.0f s" % [told, float(p.call("now")) - t0])
		if _waving() >= 0:
			lumi.global_position = ground(_bot.global_position + _face * 3.0) + lumi.up() * 0.6
			await p.call("seconds", 0.6)
			await p.call("pic", "crab_waves")
			p.call("say", "crab: it waits to be waved at: '%s'" % p.call("prompt"), str(p.call("prompt")).contains(tr("wave back")))
			await p.call("press")
		if shots == 0 and gone_m() > 6.0:
			shots = 1
			p.call("look_at_", _bot.global_position)
			await p.call("pic", "crab_walks")
			await p.call("pic", "crab_close", _bot.global_position + _bot.global_basis.y * 0.4, _bot.global_position + _bot.global_basis.y * 1.3 + _face * 3.0 + _bot.global_basis.x)
		await get_tree().process_frame
	p.call("say", "crab: home after %.0f s" % (float(p.call("now")) - t0), is_done())
	await p.call("seconds", 3.0)
	await p.call("stand_at", _pool.global_position, 4.0)
	await p.call("pic", "crab_home")
	await p.call("pic", "crab_pool", _pool.global_position, _pool.global_transform * Vector3(1.2, 1.9, 4.0))


func half(p: Node) -> void:
	for k: int in 6:
		lumi.global_position = ground(_bot.global_position + _face * 5.0) + lumi.up() * 0.6
		await p.call("seconds", 1.0)


func half_ok() -> bool:
	return gone_m() > 2.5 and _bot.global_position.distance_to(_on_way(gone_m())) < 1.0
