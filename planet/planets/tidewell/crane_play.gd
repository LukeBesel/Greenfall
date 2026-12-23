extends "res://planet/planets/tidewell/outer_play.gd"
## Far Rig: the Far Light fell into the sea in five pieces. Lumi clears the shore round Corran's
## little crane, takes its lever (E), and then the walking keys move the hook: over the next piece, E
## hooks it, over the foot, E sets it down. Five pieces stand again as a lighthouse, and it lights.
## The crane stands in the middle of a hex; the foot and the pieces lie in the hexes round it.

const PIECES: int = 5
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
var _cab: Node3D
var _beam: Node3D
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
## spots: 0 to 4 the pieces, 5 the foot, 6 the crane.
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
				return _spots(c, ring)
	return []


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
	state()["foot"] = [foot.x, foot.y, foot.z, ring[-1]]
	state()["crane"] = [mid.x, mid.y, mid.z, c]
	return out


func _saved_at(key: String) -> Vector3:
	var v: Array = state()[key]
	return Vector3(v[0], v[1], v[2])


# --- What stands there ---------------------------------------------------------------------------

func lay_out() -> void:
	if count() < PIECES or not state().has("crane"):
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
	for k: int in PIECES:
		var up: Node3D = Props.light_piece(k, true)
		_foot.add_child(up)
		up.position.y = Props.piece_y(k)
		up.visible = done(k)
		_tower.append(up)
		var lies: Node3D = Props.light_piece(k, false)
		add_child(lies)
		lies.global_transform = jobs.call("_stand", spot_at(k), mid)
		lies.basis = lies.basis * Basis.from_euler(Vector3(0.16 + 0.05 * k, k * 1.3, 0.2 - 0.09 * k))
		lies.position -= lies.position.normalized() * 0.18
		lies.visible = not done(k)
		_lying.append(lies)
	_at = Vector2(0.0, 6.0)
	usable(_cab, 2.4, _words, _use, _can)
	_set_light()


func _set_light() -> void:
	if _next() >= 0 or _beam != null:
		return
	_beam = Props.light_beam()
	_beam.position.y = Props.lamp_y()
	_foot.add_child(_beam)


func _next() -> int:
	for k: int in PIECES:
		if not done(k):
			return k
	return -1


# --- The lever -----------------------------------------------------------------------------------

func _dirty() -> int:
	var best: int = -1
	var best_d: float = INF
	for v: Array in [state()["crane"], state()["foot"]] + (state()["spots"] as Array):
		var hex: int = int(v[3])
		var d: float = field.hex_center(hex).distance_to(lumi.global_position)
		if not clean(hex) and d < best_d:
			best_d = d
			best = hex
	return best


func _can() -> bool:
	return _aboard or due() and _next() >= 0 and _dirty() < 0


func _words() -> String:
	if not _aboard:
		return "E   " + tr("take the crane's lever")
	if _busy:
		return ""
	if _held >= 0:
		return "E   " + tr("set it down") if _off(_foot.global_position) < SET_M else ""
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
		if _off(_foot.global_position) < SET_M:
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
	_saved["distance"] = cam.distance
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
	if is_instance_valid(cam) and cam.target == _eye:
		cam.target = lumi
		cam.distance = _saved["distance"]


func _exit_tree() -> void:
	_leave()


func _cam() -> SphereCam:
	return (world.get("orbit") as SliceOrbit).cam


## How far the hook is from standing over a point.
func _off(at: Vector3) -> float:
	var p: Vector3 = _crane.to_local(at)
	return Vector2(p.x, p.z).distance_to(_at)


func _under() -> int:
	for k: int in PIECES:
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
	_eye.position = Vector3(_at.x, 0.5, _at.y)


## The hook's height while it travels: what hangs on it clears the tower built so far.
func _travel_y() -> float:
	var k: int = _next()
	return (Props.piece_y(k) if k >= 0 else 3.0) + 1.2 + (Props.piece_h(k) if k >= 0 else 0.0)


func _pick_up(k: int) -> void:
	_busy = true
	_speed = Vector2.ZERO
	var lies: Node3D = _lying[k]
	var over: Vector3 = _crane.to_local(lies.global_position)
	_down_y = over.y + Props.piece_h(k)
	var go: Tween = create_tween()
	go.tween_property(self, "_at", Vector2(over.x, over.z), 0.3)
	go.parallel().tween_property(self, "_down", 1.0, 1.3).set_trans(Tween.TRANS_SINE)
	go.tween_callback(func() -> void:
		lies.visible = false
		var hangs: Node3D = Props.light_piece(k, false)
		hangs.name = "Load"
		_hook.add_child(hangs)
		hangs.position.y = -Props.piece_h(k)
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
	var over: Vector3 = _crane.to_local(_foot.global_position)
	_down_y = over.y + Props.piece_y(k) + Props.piece_h(k)
	var go: Tween = create_tween()
	go.tween_property(self, "_at", Vector2(over.x, over.z), 0.5)
	go.parallel().tween_property(self, "_down", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	go.tween_callback(func() -> void:
		_hook.get_node("Load").queue_free()
		_tower[k].visible = true
		_held = -1
		Audio.play("thud", 0.8, -2.0)
		Vfx.burst("dust", _tower[k].global_position, FxPalette.dust(0.4), 1.2)
		jobs.call("count_done", k)
		_down_y = _hook.position.y)
	go.tween_property(self, "_down", 0.0, 1.2).set_trans(Tween.TRANS_SINE)
	go.tween_callback(func() -> void:
		_busy = false
		if _next() < 0:
			_set_light()
			Audio.play("ding", 0.8, -3.0)
			_leave())


# --- The card ------------------------------------------------------------------------------------

func focus() -> Dictionary:
	if _crane == null or _next() < 0:
		return {}
	var dirty: int = _dirty()
	if dirty >= 0 and not _aboard:
		return clear_first(dirty, str(step["clear_text"]))
	if not _aboard:
		return {"pos": _cab.global_position, "text": tr(str(step["lever_text"])), "dock": true}
	if _held >= 0 or _busy:
		return {"pos": _foot.global_position, "text": tr(str(step["set_text"]))}
	return {"pos": _lying[_next()].global_position, "text": says(str(step["text"]))}


## The test player works the lever for as long as a person would; the hook goes there by itself.
func use_focus() -> void:
	if not _aboard:
		if _can():
			_board()
			_bot_t = 0.0
	elif not _busy and _bot_t > BOT_S:
		_bot_t = 0.0
		if _held < 0:
			_pick_up(_next())
		else:
			_put_down()
