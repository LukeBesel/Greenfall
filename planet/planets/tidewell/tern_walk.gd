extends "res://planet/planets/tidewell/outer_play.gd"
## Tern Rocks: six broods of tern chicks have wandered off into the trash. Lumi calls a brood (E) and
## it runs behind him in single file to the nest boxes under the Tern Light. Chicks don't walk over
## trash: the card marks the next hex to clear on the way. Too far ahead and they sit down and wait.
## A brood that is home sits in its box, and its parent comes down from circling over the light.

const CHICKS: int = 3
const CALL_M: float = 3.4
const LOST_M: float = 22.0  # further than this from Lumi they sit down
const HOME_M: float = 5.0
const GAP_M: float = 0.95  # between chicks, along their track
const STEP_M: float = 0.4  # a crumb of Lumi's track
const RUN_MS: Vector2 = Vector2(2.4, 6.5)  # right behind him; when he gets ahead
const DIRTY_COST: float = 3.0  # a hex to clear counts as this many clean ones
const WET_COST: float = 1.5  # they paddle, but would rather walk
const FLY_M: float = 11.0
const ASK_S: float = 0.5  # held up by trash, they look for a way round it this often
const ROW_EVEN_M: float = 0.4  # the ground under the nest boxes differs by no more than this

var _nest: Node3D
var _broods: Array[Node3D] = []
var _terns: Array[Node3D] = []
var _led: int = -1
var _birds: Array[Node3D] = []
var _track: Array[Vector3] = []  # Lumi's steps, oldest first; the first chick stands at _track[0]
var _tail: Array[Vector3] = []  # where the first chick has been, newest first
var _waits: bool = false
var _safe: int = 0  # so many of the next steps are a way round that was looked for: not asked again
var _asked: float = -ASK_S  # when a way round was last looked for
var _way: Array[int] = []
var _look: float = 0.0
var _peep: float = 0.0
var _t: float = 0.0


func lay_out() -> void:
	var foot: Vector3 = jobs.get("_purpose").landmark(jobs.get("_site"))["pos"]
	_nest = Node3D.new()
	_nest.name = "Nests"
	add_child(_nest)
	_nest.global_transform = _nest_place(foot)
	jobs.call("_make_room", _nest.global_position)
	for k: int in count():
		var brood := Node3D.new()
		brood.name = "Brood%d" % k
		add_child(brood)
		brood.global_transform = jobs.call("_stand", spot_at(k), _nest.global_position)
		_broods.append(brood)
		usable(brood, CALL_M, func() -> String: return "E   " + tr(str(step["prompt"])), _call.bind(k), _can_call.bind(k))
		_dress(k)
		var tern: Node3D = Props.tern()
		tern.name = "Tern%d" % k
		add_child(tern)
		_terns.append(tern)
	_dress_nest()


## Where the row of boxes stands: even open ground by the landmark, wide enough for all of them, the
## boxes open toward the pad (where he comes from). The dock's usual spot when there is none.
func _nest_place(foot: Vector3) -> Transform3D:
	var pad: Vector3 = (jobs.get("_purpose").sm.pad_xf(jobs.get("_site")) as Transform3D).origin
	var dock: Vector3 = jobs.call("_dock_point", foot)
	var reach: TargetReach = TargetReach.for_world(jobs.get_parent(), true)
	var uneven: Callable = func(at: Vector3) -> bool: return not _row_fits(jobs.call("_stand", at, pad), reach)
	var at: Vector3 = reach.open_spot(dock, uneven)
	return jobs.call("_stand", dock if uneven.call(at) else at, pad)


func _row_fits(place: Transform3D, reach: TargetReach) -> bool:
	var half: float = count() * Props.BOX_M * 0.5
	for x: float in [-half, -half * 0.5, 0.0, half * 0.5, half]:
		for z: float in [-0.6, 2.4]:
			var at: Vector3 = place * Vector3(x, 0.0, z)
			var ground: Vector3 = reach.terrain.ground(at.normalized())
			if not reach.is_free(at.normalized()) or _covered(ground) or absf(ground.length() - place.origin.length()) > ROW_EVEN_M:
				return false
	return true


## Anything built over this ground (the deck, its ramp, a wall)?
func _covered(ground: Vector3) -> bool:
	var up: Vector3 = ground.normalized()
	var ray := PhysicsRayQueryParameters3D.create(ground + up * 4.0, ground + up * 0.08, PhysLayers.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _dress(k: int) -> void:
	for old: Node in _broods[k].get_children():
		old.queue_free()
	if done(k) or k == _led:
		return
	for j: int in CHICKS:
		var chick: Node3D = Props.chick()
		_broods[k].add_child(chick)
		chick.position = Vector3((j - 1) * 0.5, 0, 0.25 * absf(j - 1))
		chick.rotation.y = (j - 1) * 0.6


func _dress_nest() -> void:
	for old: Node in _nest.get_children():
		old.queue_free()
	_nest.add_child(Props.nests(count(), range(count()).map(func(k: int) -> bool: return done(k)), CHICKS))


func _can_call(k: int) -> bool:
	return due() and _led < 0 and not done(k) and clean(spot_hex(k))


func _call(k: int) -> void:
	if not _can_call(k):
		return
	_led = k
	_dress(k)
	_birds.clear()
	for j: int in CHICKS:
		var chick: Node3D = Props.chick()
		add_child(chick)
		chick.global_transform = _broods[k].global_transform
		chick.global_position += _broods[k].global_basis.x * (j - 1) * 0.5
		_birds.append(chick)
	_track.assign([_broods[k].global_position])
	_tail.assign([_broods[k].global_position])
	_waits = false
	_safe = 0
	_way.clear()
	_look = 0.0
	Audio.play("tw_mail_chicks")


# --- The walk ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_fly()
	if _led < 0 or _birds.is_empty() or lumi == null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 1.0
		_way = way_home(field, field.hex_at(_birds[0].global_position), field.hex_at(_nest.global_position))
	var head: Vector3 = _track[0]
	var away: float = head.distance_to(lumi.global_position)
	if _waits:
		if away < LOST_M * 0.5:
			_waits = false
			_track.assign([head])
			_safe = 0
	elif away > LOST_M:
		_waits = true
	if not _waits:
		_leave_crumb()
		_run(delta, away)
	_stand_chicks(delta)
	if _track[0].distance_to(_nest.global_position) < HOME_M:
		_come_home()


func _leave_crumb() -> void:
	var foot: Vector3 = _foot(lumi.global_position)
	var last: Vector3 = _track[-1]
	var gap: float = last.distance_to(foot)
	for m: int in range(1, floori(gap / STEP_M) + 1):  # also where he came back to them by another way
		_track.append(_foot(last.lerp(foot, m * STEP_M / gap)))


func _foot(p: Vector3) -> Vector3:
	return top(p, field.hex_at(p))


func _run(delta: float, away: float) -> void:
	var left: float = lerpf(RUN_MS.x, RUN_MS.y, clampf((away - 2.0) / 6.0, 0.0, 1.0)) * delta
	var round: bool = false
	while left > 0.0 and _track.size() > 1 and _track[0].distance_to(lumi.global_position) > 1.6:
		if _safe <= 0 and not clean(field.hex_at(_track[1])) and field.hex_at(_track[1]) != field.hex_at(_track[0]):
			_peeps()
			var ask: bool = not round and _t - _asked >= ASK_S
			_track.assign(_round_it() if ask else [_track[0]] as Array[Vector3])
			_asked = _t if ask else _asked
			round = true
			_safe = _track.size() - 1
			if _track.size() < 2:
				return
			continue
		var on: float = _track[0].distance_to(_track[1])
		if on > left:
			_track[0] = _track[0].move_toward(_track[1], left)
			break
		left -= on
		_track.pop_front()
		_safe -= 1
	if _tail[0].distance_to(_track[0]) > 0.15:
		_tail.push_front(_track[0])
		if _tail.size() > 40:
			_tail.pop_back()


## Not over that trash. With a clean way home they take that one; else toward him as far as it is
## clean.
func _round_it() -> Array[Vector3]:
	var out: Array[Vector3] = [_track[0]]
	var here: int = field.hex_at(_track[0])
	var way: Array[int] = way_home(field, here, field.hex_at(_nest.global_position))
	if not way.all(clean):
		way = way_home(field, here, field.hex_at(lumi.global_position))
	for c: int in way:
		if not clean(c):
			break
		var leg: Array[Vector3] = _leg(out[-1], c)
		if out.size() == 1 and not _all_clean(leg):  # from a corner of the hex that line cuts through a third one
			out.append_array(_leg(out[0], here))
			leg = _leg(out[-1], c)
		out.append_array(leg)
	return out


## Crumbs from a point to the middle of a hex.
func _leg(from: Vector3, c: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var to: Vector3 = _foot(field.hex_center(c))
	var parts: int = maxi(1, ceili(from.distance_to(to) / STEP_M))
	for m: int in range(1, parts + 1):
		out.append(_foot(from.lerp(to, float(m) / parts)))
	return out


func _all_clean(leg: Array[Vector3]) -> bool:
	return leg.all(func(p: Vector3) -> bool: return clean(field.hex_at(p)))


func _peeps() -> void:
	if _t > _peep:  # now and then, never a beat
		_peep = _t + randf_range(8.0, 14.0)
		Audio.play("tw_mail_chicks")


## Each chick stands on the first one's track, a little behind the one before it, and waddles.
func _stand_chicks(delta: float) -> void:
	for j: int in _birds.size():
		var to: Vector3 = _behind(j * GAP_M)
		var chick: Node3D = _birds[j]
		var go: Vector3 = to - chick.global_position
		var up: Vector3 = to.normalized()
		var fast: float = go.length() / maxf(delta, 0.001)
		if go.slide(up).length() > 0.01:
			var ahead: Vector3 = go.slide(up).normalized()
			chick.global_basis = Basis(up.cross(ahead).normalized(), up, ahead).slerp(chick.global_basis.orthonormalized(), exp(-10.0 * delta))
		chick.global_position = chick.global_position.lerp(to, 1.0 - exp(-12.0 * delta))
		var look: Node3D = chick.get_child(0) as Node3D
		var busy: float = clampf(fast, 0.0, 1.0)
		look.rotation.z = sin(_t * 16.0 + j) * 0.16 * busy
		look.position.y = absf(sin(_t * 16.0 + j)) * 0.05 * busy
		look.scale.y = lerpf(look.scale.y, 0.78 if _waits else 1.0, 1.0 - exp(-6.0 * delta))


func _behind(m: float) -> Vector3:
	var from: Vector3 = _track[0]
	for p: Vector3 in _tail:
		var on: float = from.distance_to(p)
		if on >= m and on > 0.001:
			return from.lerp(p, m / on)
		m -= on
		from = p
	return from


func _come_home() -> void:
	var k: int = _led
	_led = -1
	for chick: Node3D in _birds:
		chick.queue_free()
	_birds.clear()
	jobs.call("count_done", k)
	_dress_nest()
	Audio.play("tw_mail_chicks_home")
	Vfx.burst("dust", _nest.global_position + _nest.global_basis.y * 0.7, FxPalette.dust(0.3), 0.7)


## The parents circle over the light; the ones whose brood is home sit on its box.
func _fly() -> void:
	if _nest == null:
		return
	var up: Vector3 = _nest.global_basis.y
	for k: int in _terns.size():
		var tern: Node3D = _terns[k]
		var wings: Array[Node] = tern.get_child(0).find_children("Wing*", "", true, false)
		if done(k):
			tern.global_transform = _nest.global_transform * Props.box_top(k, count())
			for w: Node in wings:
				(w as Node3D).visible = false
			continue
		var a: float = _t * (0.42 + 0.05 * k) + TAU * k / maxf(1.0, _terns.size())
		var out: float = 9.0 + 2.5 * k
		var flat: Vector3 = _nest.global_basis.x * cos(a) + _nest.global_basis.z * sin(a)
		var ahead: Vector3 = _nest.global_basis.z * cos(a) - _nest.global_basis.x * sin(a)
		tern.global_position = _nest.global_position + flat * out + up * (FLY_M + 1.5 * k + sin(_t * 0.7 + k))
		tern.global_basis = Basis(up.cross(ahead).normalized(), up, ahead) * Basis(Vector3.BACK, 0.3)
		for w: Node in wings:
			(w as Node3D).rotation.z = sin(_t * 9.0 + k) * 0.5 * (1.0 if (w as Node3D).name.ends_with("L") else -1.0)


# --- The card ------------------------------------------------------------------------------------

func focus() -> Dictionary:
	if _nest == null:
		return {}
	if _led < 0:
		var k: int = _next()
		if k < 0:
			return {}
		if not clean(spot_hex(k)):
			return clear_first(spot_hex(k), str(step["clear_text"]))
		return {"pos": spot_at(k), "text": says(str(step["text"])), "spot": k}
	for c: int in _way:
		if not clean(c):
			return clear_first(c, str(step["way_text"]))
	if _waits:
		return {"pos": _birds[0].global_position, "text": tr(str(step["lost_text"])), "spot": _led}
	return {"pos": _nest.global_position, "text": says(str(step["home_text"])), "dock": true}


func _next() -> int:
	var best: int = -1
	var best_d: float = INF
	for k: int in count():
		var d: float = spot_at(k).distance_to(lumi.global_position)
		if not done(k) and d < best_d:
			best_d = d
			best = k
	return best


func use_focus() -> void:
	var at: Dictionary = focus()
	if _led < 0 and at.has("spot"):
		_call(int(at["spot"]))


## The hexes from one to the other clean ones first, land before water.
static func way_home(field: SphereField, from: int, to: int) -> Array[int]:
	var grid: SphereGrid = field.grid
	var cost: Dictionary = {from: 0.0}
	var back: Dictionary = {}
	var open: Array[int] = [from]
	for guard: int in 1500:
		if open.is_empty():
			break
		var at: int = 0
		for i: int in open.size():
			if cost[open[i]] < cost[open[at]]:
				at = i
		var c: int = open[at]
		open.remove_at(at)
		if c == to:
			break
		for n: int in grid.neighbors(c):
			var m: float = float(cost[c]) + (1.0 if (field as HexField).is_clean(n) else DIRTY_COST) + (WET_COST if field.is_water(n) else 0.0)
			if not cost.has(n) or m < float(cost[n]) - 0.001:
				cost[n] = m
				back[n] = c
				if not open.has(n):
					open.append(n)
	var out: Array[int] = []
	if not back.has(to):
		return out
	var c: int = to
	while c != from:
		out.push_front(c)
		c = back[c]
	return out
