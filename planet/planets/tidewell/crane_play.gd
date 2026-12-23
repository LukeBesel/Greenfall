extends "res://planet/planets/tidewell/outer_play.gd"
## Far Rig: the Far Light fell into the sea in five pieces. Lumi clears the shore round Corran's
## little crane, takes its lever (E), and then the walking keys move the hook. First two old girders go
## off the light's round foot, then the five pieces onto it, each hooked and set down with E. Its lens
## was washed further off: Lumi carries that one back himself, and the light shines.
## The crane stands in the middle of a hex; the foot and the pieces lie in the hexes round it.
## Loads 0 and 1 are the girders, 2 to 6 the pieces from the ground up, 7 is the lens.

const FLAG := "tw_far_light"  # set once it shines (other chapters may ask for it)
const GIRDERS: int = 2
const PIECES: int = 5
const LENS: int = GIRDERS + PIECES
const LENS_NEAR: Vector2 = Vector2(45.0, 105.0)  # the lens from the crane
const CAB_M: float = 2.6  # Lumi's stand by the lever, from the middle of the crane
const GRAB_M: float = 1.7
const SET_M: float = 1.3
const HOOK_MS: float = 5.0
const REACH: Vector2 = Vector2(3.6, 16.5)
const OUT: Array[float] = [0.6, 0.86, 0.7, 0.9, 0.62]  # each piece on the way to the middle of its hex
const FOOT_OUT: float = 0.62
const VIEW_M: float = 17.0
const BOT_S: float = 25.0  # the test player's time for one piece: about a person's

var _crane: Node3D  # its arm turns
var _arm: Node3D
var _hook: Node3D
var _rope: MeshInstance3D
var _foot: Node3D
var _tower: Array[Node3D] = []
var _lying: Array[Node3D] = []
var _aside: Array[Node3D] = []  # the girders where they are put
var _lens: Node3D
var _door: Node3D
var _carried: Node3D
var _cab: Node3D
var _beam: Node3D
var _shade: Node3D  # on the ground, right under the hook
var _eye: Node3D  # what the camera follows while he works the crane
var _at: Vector2 = Vector2(6.0, 0.0)  # the hook over the ground, in the crane's own x and z
var _speed: Vector2 = Vector2.ZERO
var _held: int = -1
var _busy: bool = false
var _aboard: bool = false
var _saved: Dictionary = {}
var _bot_t: float = -1.0
var _t: float = 0.0


# --- Where it stands -----------------------------------------------------------------------------

## The crane's hex and the six round it, on the shore: some of the pieces lie in the water. Saved as
## spots, one for each load; the foot and the crane beside them.
func plan() -> Array:
	var purpose: HubPurpose = jobs.get("_purpose")
	var site: int = jobs.get("_site")
	var pad: Vector3 = purpose.sm.pad_xf(site).origin
	var reach: TargetReach = TargetReach.for_field(field)
	var tries: Array[int] = jobs.call("_candidates", field, pad, _taken(site), true)
	for shore: bool in [true, false]:
		if not shore:
			tries = jobs.call("_candidates", field, pad, _taken(site), false)
		tries.sort_custom(func(a: int, b: int) -> bool: return field.hex_center(a).distance_to(pad) < field.hex_center(b).distance_to(pad))
		for c: int in tries:
			var ring: Array = _ring(purpose.sm.cells, c)
			if ring.size() < PIECES + 1:
				continue
			await get_tree().process_frame
			if not is_instance_valid(purpose) or purpose.site != site:
				return []
			if reach.reach(field.terrain.ground(field.hex_center(c).normalized())) == "":
				return _spots(c, ring) + [await _lens_spot(c, ring, reach)]
	return []


## A clean walk away, not in the crane's own hexes; beside the crane where the base has no such place.
func _lens_spot(c: int, ring: Array, reach: TargetReach) -> Array:
	var site: int = jobs.get("_site")
	var mid: Vector3 = field.hex_center(c)
	var tries: Array[int] = []
	for h: int in jobs.call("_candidates", field, jobs.get("_purpose").sm.pad_xf(site).origin, _taken(site), false):
		var away: float = field.hex_center(h).distance_to(mid)
		if h != c and not ring.has(h) and away > LENS_NEAR.x and away < LENS_NEAR.y:
			tries.append(h)
	tries.sort_custom(func(a: int, b: int) -> bool: return field.hex_center(a).distance_to(mid) > field.hex_center(b).distance_to(mid))
	for h: int in tries.slice(0, 30):
		await get_tree().process_frame
		if not is_instance_valid(field):
			break
		var at: Vector3 = field.terrain.ground(field.hex_center(h).normalized())
		if reach.reach(at) == "":
			return [at.x, at.y, at.z, h]
	var by: Vector3 = field.terrain.ground((mid + (mid - field.hex_center(ring[-1])) * 0.35).normalized())
	return [by.x, by.y, by.z, c]


func _taken(site: int) -> Dictionary:
	var out: Dictionary = {}
	var posts: Outposts = world.get("outposts") as Outposts
	if posts != null and posts.hub_index == site:
		for s: Dictionary in posts.spots:
			out[int(s["hex"])] = true
	return out


## The hexes round c with the foot's (level land) last; empty when one of them is a building's.
func _ring(cells: SphereCells, c: int) -> Array:
	var out: Array = []
	var foot: int = -1
	for n: int in field.grid.neighbors(c):
		if cells.state[n] == 5 or cells.has_flag(n, SphereCells.F_HUB) or field.hex_hub[n] != 0:
			return []
		if foot < 0 and not field.is_water(n) and _level(c, n):
			foot = n
		else:
			out.append(n)
	return out + [foot] if foot >= 0 else []


func _level(a: int, b: int) -> bool:
	return absf(field.terrain.ground(field.hex_center(a).normalized()).length() - field.terrain.ground(field.hex_center(b).normalized()).length()) < 0.7


func _spots(c: int, ring: Array) -> Array:
	var mid: Vector3 = field.terrain.ground(field.hex_center(c).normalized())
	var out: Array = []
	for i: int in PIECES:
		var n: int = ring[i]
		var way: Vector3 = field.hex_center(n) - mid
		var at: Vector3 = mid + way * OUT[i]
		if field.hex_at(at) != n:
			at = field.hex_center(n)
		at = top(at.normalized(), n)
		out.append([at.x, at.y, at.z, n])
	var to: Vector3 = mid + (field.hex_center(ring[-1]) - mid) * FOOT_OUT
	var foot: Vector3 = top(to.normalized(), ring[-1])
	for g: int in GIRDERS:
		out.push_front([foot.x, foot.y, foot.z, ring[-1]])
	state()["foot"] = [foot.x, foot.y, foot.z, ring[-1]]
	state()["crane"] = [mid.x, mid.y, mid.z, c]
	return out


func _saved_at(key: String) -> Vector3:
	var v: Array = state()[key]
	return Vector3(v[0], v[1], v[2])


# --- What stands there ---------------------------------------------------------------------------

func lay_out() -> void:
	if count() <= LENS or not state().has("crane"):
		return
	var mid: Vector3 = _saved_at("crane")
	_crane = Node3D.new()
	_crane.name = "Crane"
	add_child(_crane)
	_crane.global_transform = jobs.call("_stand", mid, _saved_at("foot"))
	jobs.call("_make_room", mid)
	_crane.add_child(Props.crane_post())
	_arm = Props.crane_arm(REACH.y)
	_crane.add_child(_arm)
	_hook = Node3D.new()
	_hook.name = "Hook"
	_crane.add_child(_hook)
	_hook.add_child(Props.hook())
	_rope = Props.rope()
	_crane.add_child(_rope)
	_shade = Props.hook_shade()
	_crane.add_child(_shade)
	_eye = Node3D.new()
	_crane.add_child(_eye)
	_cab = Node3D.new()
	_cab.name = "Lever"
	_crane.add_child(_cab)
	_cab.position = Vector3(0, 0, -CAB_M)
	_foot = Node3D.new()
	_foot.name = "Foot"
	add_child(_foot)
	_foot.global_transform = jobs.call("_stand", _saved_at("foot"), mid)
	jobs.call("_make_room", _foot.global_position)
	_foot.add_child(Props.light_foot())
	for g: int in GIRDERS:
		var beam: Node3D = Props.girder(g)
		_crane.add_child(beam)
		beam.position = _scrap(g)
		beam.rotation.y = 0.5 - 0.35 * g
		beam.visible = done(g)
		_aside.append(beam)
		var lies: Node3D = Props.girder(g)
		_foot.add_child(lies)
		lies.position.y = Props.FOOT_H + (GIRDERS - 1 - g) * Props.GIRDER_H
		lies.rotation.y = 0.4 + 1.2 * g
		lies.visible = not done(g)
		_lying.append(lies)
	for k: int in PIECES:
		var up: Node3D = Props.light_piece(k, true)
		_foot.add_child(up)
		up.position.y = Props.piece_y(k)
		up.visible = done(GIRDERS + k)
		_tower.append(up)
		var lies: Node3D = Props.light_piece(k, false)
		add_child(lies)
		lies.global_transform = jobs.call("_stand", spot_at(GIRDERS + k), mid)
		lies.basis = lies.basis * Basis.from_euler(Vector3(0.16 + 0.05 * k, k * 1.3, 0.2 - 0.09 * k))
		lies.position -= lies.position.normalized() * 0.18
		lies.visible = not done(GIRDERS + k)
		_lying.append(lies)
	_lens = Node3D.new()
	_lens.name = "Lens"
	add_child(_lens)
	_lens.global_transform = jobs.call("_stand", spot_at(LENS), mid)
	_lens.add_child(Props.lens(true))
	usable(_lens, 2.6, func() -> String: return "E   " + tr("pick up the lens"), _take_lens, _can_take)
	_door = Node3D.new()
	_door.name = "Door"
	_foot.add_child(_door)
	_door.position = Vector3(0, 0, 2.7)
	usable(_door, 2.6, func() -> String: return "E   " + tr("put the lens in"), _put_lens, _can_put)
	_dress_lens()
	_at = Vector2(0.0, 6.0)
	usable(_cab, 2.4, _words, _use, _can)
	_set_light()


func _set_light() -> void:
	if _next() >= 0 or _beam != null:
		return
	GameState.flags[FLAG] = true
	_beam = Props.light_beam()
	_beam.position.y = Props.lamp_y()
	_foot.add_child(_beam)


func _next() -> int:
	for k: int in LENS + 1:
		if not done(k):
			return k
	return -1


## Where load k is set down, in the crane's own space: the girders beside it, the pieces on the foot.
func _scrap(g: int) -> Vector3:
	return Vector3(5.6, 0.12 + g * Props.GIRDER_H, -2.4)


func _to(k: int) -> Vector3:
	return _crane.to_global(_scrap(k)) if k < GIRDERS else _foot.global_position


## Its height, and that of the ground it is set down on, over the crane's own.
func _load_h(k: int) -> float:
	return Props.GIRDER_H if k < GIRDERS else Props.piece_h(k - GIRDERS)


func _rest_y(k: int) -> float:
	return _scrap(k).y if k < GIRDERS else _crane.to_local(_foot.global_position).y + Props.piece_y(k - GIRDERS)


func _hangs(k: int) -> Node3D:
	return Props.girder(k) if k < GIRDERS else Props.light_piece(k - GIRDERS, false)


# --- The lens ------------------------------------------------------------------------------------

func _dress_lens() -> void:
	_lens.visible = not done(LENS) and not state().get("lens", false)
	if is_instance_valid(_carried):
		_carried.queue_free()
	_carried = null
	if state().get("lens", false) and not done(LENS):
		_carried = Props.lens(false)
		lumi.add_child(_carried)
		_carried.position = Vector3(0, 1.25, 0)


func _can_take() -> bool:
	return due() and _next() == LENS and not state().get("lens", false) and clean(spot_hex(LENS))


func _take_lens() -> void:
	if not _can_take():
		return
	state()["lens"] = true
	Audio.play("ding", 1.5, -8.0)
	_dress_lens()


func _can_put() -> bool:
	return due() and _next() == LENS and bool(state().get("lens", false))


func _put_lens() -> void:
	if not _can_put():
		return
	jobs.call("count_done", LENS)
	_dress_lens()
	_set_light()
	Audio.play("ding", 0.8, -3.0)
	Audio.play("tidewell_bell", 1.0, -8.0)


# --- The lever -----------------------------------------------------------------------------------

func _dirty() -> int:
	var best: int = -1
	var best_d: float = INF
	for v: Array in [state()["crane"], state()["foot"]] + (state()["spots"] as Array).slice(0, LENS):
		var hex: int = int(v[3])
		var d: float = field.hex_center(hex).distance_to(lumi.global_position)
		if not clean(hex) and d < best_d:
			best_d = d
			best = hex
	return best


func _can() -> bool:
	return _aboard or due() and _next() >= 0 and _next() < LENS and _dirty() < 0


func _words() -> String:
	if not _aboard:
		return "E   " + tr("take the crane's lever")
	if _busy:
		return ""
	if _held >= 0:
		return "E   " + tr("set it down") if _off(_to(_held)) < SET_M else ""
	var k: int = _under()
	if k < 0:
		return "E   " + tr("let go of the lever")
	return "E   " + tr("hook it") if k == _next() else tr("That one goes on later.")


func _use() -> void:
	if _busy:
		return
	if not _aboard:
		_board()
	elif _held >= 0:
		if _off(_to(_held)) < SET_M:
			_put_down()
	elif _under() < 0:
		_leave()
	elif _under() == _next():
		_pick_up(_under())


func _board() -> void:
	var m: SphereMotor = lumi.sphere_motor
	if m == null:
		return
	_saved = {"speed_mult": m.speed_mult, "can_jump": m.can_jump}
	m.speed_mult = 0.0
	m.can_jump = false
	m.hv = Vector3.ZERO
	lumi.set_meta("aboard", true)  # the parked sled leaves E alone (player/vehicle.gd)
	_aboard = true
	_speed = Vector2.ZERO
	var cam: SphereCam = _cam()
	for k: String in ["distance", "collide_mask", "prop_mask"]:
		_saved[k] = cam.get(k)
	cam.collide_mask = 0  # the crane's own tower doesn't pull the view in
	cam.prop_mask = 0
	_place()
	cam.target = _eye
	cam.distance = VIEW_M
	Audio.play("clank", 0.9, -8.0)


func _leave() -> void:
	if not _aboard:
		return
	_aboard = false
	_bot_t = -1.0
	if not is_instance_valid(lumi):
		return
	var m: SphereMotor = lumi.sphere_motor
	m.speed_mult = _saved["speed_mult"]
	m.can_jump = _saved["can_jump"]
	lumi.remove_meta("aboard")
	var cam: SphereCam = _cam()
	if is_instance_valid(cam):  # also when a flight or a film has taken the view meanwhile
		if cam.target == _eye:
			cam.target = lumi
		for k: String in ["distance", "collide_mask", "prop_mask"]:
			cam.set(k, _saved[k])


func _exit_tree() -> void:
	_leave()
	if is_instance_valid(_carried):
		_carried.queue_free()


func _cam() -> SphereCam:
	return (world.get("orbit") as SliceOrbit).cam


## How far the hook is from standing over a point.
func _off(at: Vector3) -> float:
	var p: Vector3 = _crane.to_local(at)
	return Vector2(p.x, p.z).distance_to(_at)


func _under() -> int:
	var next: int = _next()
	if next >= 0 and next < LENS and next != _held and _off(_lying[next].global_position) < GRAB_M:
		return next
	for k: int in LENS:
		if not done(k) and k != _held and _off(_lying[k].global_position) < GRAB_M:
			return k
	return -1


func _process(delta: float) -> void:
	_t += delta
	if _crane == null:
		return
	if _beam != null:
		_beam.rotation.y = _t * 0.5
	if _aboard:
		if bool(world.get("launching")) or lumi.global_position.distance_to(_crane.global_position) > 12.0:
			return _leave()
		if _bot_t >= 0.0:
			_bot_t += delta
		if not _busy:
			_steer(delta)
	_place()


## The walking keys, as the view stands, move the hook.
func _steer(delta: float) -> void:
	var want := Vector2.ZERO
	var keys: Vector3 = lumi.input.get_world_move(0.0)
	if keys.length() > 0.05 and lumi.input.get("world_space") != true:
		var view: Basis = _cam().frame
		var on: Vector3 = _crane.global_basis.inverse() * (view.x * keys.x + view.z * keys.z)
		want = Vector2(on.x, on.z).limit_length(1.0) * HOOK_MS
	_speed = _speed.move_toward(want, delta * 9.0)
	_at += _speed * delta
	var r: float = _at.length()
	if r < REACH.x or r > REACH.y:
		_at = (_at / maxf(r, 0.01) if r > 0.01 else Vector2.DOWN) * clampf(r, REACH.x, REACH.y)


var _down: float = 0.0  # how far the hook is let down, 0 to 1, and to what height
var _down_y: float = 0.0


## The arm over the hook, the rope down to it; what hangs on it swings a little behind.
func _place() -> void:
	var high: float = _travel_y()
	var y: float = lerpf(high, _down_y, _down)
	_arm.rotation.y = atan2(_at.x, _at.y)
	(_arm.get_node("Trolley") as Node3D).position.z = _at.length()
	var sway: Vector2 = -_speed * 0.02
	_hook.position = Vector3(_at.x, y, _at.y)
	_hook.rotation = Vector3(sway.y + sin(_t * 1.7) * 0.012, 0, -sway.x + sin(_t * 1.3) * 0.012)
	_rope.position = Vector3(_at.x, y, _at.y)
	_rope.scale.y = maxf(Props.CRANE_H - y, 0.1)
	_eye.position = Vector3(_at.x, 1.6, _at.y)
	_shade.visible = _aboard
	var under: Vector3 = _crane.to_global(Vector3(_at.x, 0, _at.y))
	_shade.position = Vector3(_at.x, _crane.to_local(top(under, field.hex_at(under))).y + 0.06, _at.y)


## The hook's height while it travels: what hangs on it clears the tower built so far.
func _travel_y() -> float:
	var k: int = _next()
	return 5.0 if k < GIRDERS or k >= LENS else maxf(5.0, _rest_y(k) + _load_h(k) + 1.2)


func _pick_up(k: int) -> void:
	_busy = true
	_speed = Vector2.ZERO
	var lies: Node3D = _lying[k]
	var over: Vector3 = _crane.to_local(lies.global_position)
	_down_y = over.y + _load_h(k)
	var go: Tween = create_tween()
	go.tween_property(self, "_at", Vector2(over.x, over.z), 0.3)
	go.parallel().tween_property(self, "_down", 1.0, 1.3).set_trans(Tween.TRANS_SINE)
	go.tween_callback(func() -> void:
		lies.visible = false
		var hangs: Node3D = _hangs(k)
		hangs.name = "Load"
		_hook.add_child(hangs)
		hangs.position.y = -_load_h(k)
		Audio.play("clank", 1.0, -5.0)
		Vfx.burst("puff", lies.global_position, Color(0.8, 0.95, 1.0, 0.7), 1.4))
	go.tween_property(self, "_down", 0.0, 1.8).set_trans(Tween.TRANS_SINE)
	go.tween_callback(func() -> void:
		_held = k
		_busy = false)


func _put_down() -> void:
	_busy = true
	_speed = Vector2.ZERO
	var k: int = _held
	var over: Vector3 = _crane.to_local(_to(k))
	_down_y = _rest_y(k) + _load_h(k)
	var go: Tween = create_tween()
	go.tween_property(self, "_at", Vector2(over.x, over.z), 0.5)
	go.parallel().tween_property(self, "_down", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	go.tween_callback(func() -> void:
		_hook.get_node("Load").queue_free()
		var stands: Node3D = _aside[k] if k < GIRDERS else _tower[k - GIRDERS]
		stands.visible = true
		_held = -1
		Audio.play("thud", 0.8, -2.0)
		Vfx.burst("dust", stands.global_position, FxPalette.dust(0.4), 1.2)
		jobs.call("count_done", k)
		_down_y = _hook.position.y)
	go.tween_property(self, "_down", 0.0, 1.2).set_trans(Tween.TRANS_SINE)
	go.tween_callback(func() -> void:
		_busy = false
		if _next() >= LENS or _next() < 0:
			_leave())


# --- The card ------------------------------------------------------------------------------------

func focus() -> Dictionary:
	if _crane == null or _next() < 0:
		return {}
	var dirty: int = _dirty() if _next() < LENS else -1
	if dirty >= 0 and not _aboard:
		return clear_first(dirty, str(step["clear_text"]))
	if _next() == LENS and not _aboard:
		if state().get("lens", false):
			return {"pos": _door.global_position, "text": tr(str(step["door_text"])), "dock": true}
		if not clean(spot_hex(LENS)):
			return clear_first(spot_hex(LENS), str(step["lens_clear"]))
		return {"pos": spot_at(LENS), "text": tr(str(step["lens_text"])), "spot": LENS}
	if not _aboard:
		return {"pos": _cab.global_position, "text": tr(str(step["lever_text"])), "dock": true}
	var k: int = _held if _held >= 0 else mini(_next(), LENS - 1)
	if _held >= 0 or _busy:
		return {"pos": _to(k), "text": tr(str(step["aside_text" if k < GIRDERS else "set_text"]))}
	return {"pos": _lying[k].global_position, "text": tr(str(step["girder_text"])) if k < GIRDERS else says(str(step["text"]))}


## The test player works the lever for as long as a person would; the hook goes there by itself.
func use_focus() -> void:
	if _next() == LENS:
		_take_lens() if _can_take() else _put_lens()
	elif not _aboard:
		if _can():
			_board()
			_bot_t = 0.0
	elif not _busy and _bot_t > BOT_S:
		_bot_t = 0.0
		if _held < 0:
			_pick_up(_next())
		else:
			_put_down()
