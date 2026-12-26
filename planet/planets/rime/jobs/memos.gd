extends "res://planet/planets/rime/jobs/rime_job.gd"
## Relay Ridge: every memo of the mine went through this relay, and the buoys it sent them to still have
## them. Lumi turns a small dish by hand until its needle stands high (the lamps on its cable burn all the
## way to the hut), then sits at the receiver and turns the dial until words come out of the noise. Two
## memos come in on the first dish. Then a note from the last night operator says how the other two stood,
## and the last two memos come in on those, the very last one split over two channels. When all are read,
## the relay's own dish behind the hut turns to the sky and its red lamp goes white.
## Rules without nodes: memos_radio.gd. Models: memos_props.gd. Numbers and texts: planet.json.
## state(): dishes [[x, y, z, hex]], aim [[turn, tilt]], heard [signal], channel.

const Radio := preload("res://planet/planets/rime/jobs/memos_radio.gd")
const Props := preload("res://planet/planets/rime/jobs/memos_props.gd")
const NOBODY: int = -1
const DIAL: int = 3  # what Lumi holds: a dish 0 to 2, the dial, or nothing while the big dish turns
const SKY: int = 4
const RECEIVER := Vector2(12.6, 7.55)  # in front of the hut's wall, in the base's own metres
const HUT_YAW: float = -1.3
const SKY_AT := Vector2(22.3, 6.0)  # behind the hut
const RING_M: float = 13.3  # the cables go round the yard at this distance, inside the buildings
const LAMP_EVERY_M: float = 2.8
const LET_GO_M: float = 6.0
const TICK_S: float = 0.16

var _dishes: Array[Dictionary] = []
var _grips: Array[Node3D] = []
var _norths: Array[float] = []  # where turn 0 is in each dish's own frame
var _lines: Array[ShaderMaterial] = []  # the lamps on each cable
var _desk: Dictionary = {}
var _seat: Node3D
var _sky: Dictionary = {}
var _eye: Node3D
var _static: AudioStreamPlayer

var _in: Array[int] = []  # the signals heard
var _air: Array[int] = []  # and those that can be heard now
var _held: int = NOBODY
var _was: Dictionary = {}  # Lumi's and the camera's own values while a machine is in his hands
var _speed: Vector2 = Vector2.ZERO
var _tenth: int = -1
var _clear_s: float = 0.0
var _best: float = 0.0
var _tick: int = 0
var _tick_s: float = 0.0
var _t: float = 0.0
var _tries: int = 0
var _say: String = ""  # for when the page is closed
var _sky_next: bool = false
var _page: int = 0


# --- Where things stand -------------------------------------------------------------------------------

func plan() -> Array:
	var home: RimeHubSite = base()
	var found: Array = []
	for k: int in 3:
		var spot: Array = []
		for apart: float in [40.0, 22.0, 6.0]:
			var keep: Array = found.map(func(s: Array) -> Array: return s + [apart])
			spot = await find_pitch(3.0, float(step["near"]), float(step["far"]), keep)
			if not _same_base(home):
				return []
			if not spot.is_empty():
				break
		if spot.is_empty():
			return []
		found.append(spot)
	state()["dishes"] = found
	var seat: Vector3 = base_point(RECEIVER.x, RECEIVER.y)
	var out: Array = []
	for k: int in int(step["count"]):
		out.append([seat.x, seat.y, seat.z, 0])
	return out


func lay_out() -> void:
	set_process(false)
	var home: RimeHubSite = base()
	if not state().get("dishes") is Array or home == null:
		return
	_count_signals()
	_eye = Node3D.new()
	add_child(_eye)
	_put_receiver()
	if not await _base_frame():
		return
	_put_sky_dish()
	for k: int in 3:
		if not await _base_frame():
			return
		_put_dish(k)
		await _put_cable(k)
		if not _same_base(home):
			return
	_dress()


func _put_receiver() -> void:
	_desk = Props.receiver()
	var root: Node3D = _desk["root"]
	add_child(root)
	root.global_transform = base().global_transform * Transform3D(Basis(Vector3.UP, HUT_YAW), base().to_local(base_point(RECEIVER.x, RECEIVER.y)))
	_seat = Node3D.new()
	_seat.name = "Seat"
	root.add_child(_seat)
	_seat.position = Vector3(0, 0, 1.55)
	make_room(_seat.global_position, 3.0)
	usable(_seat, 1.9, _seat_words, _use_seat, _can_sit)


func _put_sky_dish() -> void:
	_sky = Props.sky_dish(2.0)
	var root: Node3D = _sky["root"]
	add_child(root)
	root.global_transform = base().global_transform * Transform3D(Basis(Vector3.UP, HUT_YAW), base().to_local(base_point(SKY_AT.x, SKY_AT.y)))


func _put_dish(k: int) -> void:
	var v: Array = state()["dishes"][k]
	var at := Vector3(v[0], v[1], v[2])
	make_room(at, 4.5)
	var made: Dictionary = Props.dish(k)
	var root: Node3D = made["root"]
	add_child(root)
	root.global_transform = stand(floor_under(at))
	var north: Vector3 = root.global_basis.inverse() * -base().global_basis.z
	_norths.append(atan2(north.x, north.z))
	_dishes.append(made)
	var grip := Node3D.new()
	grip.name = "Grip"
	root.add_child(grip)
	grip.position = Vector3(0, 0, 1.75)
	_grips.append(grip)
	usable(grip, 2.0, _grip_words.bind(k), _use_grip.bind(k), _can_grip.bind(k))


## From the dish to the edge of the yard past the buildings, round the yard, to the receiver.
func _put_cable(k: int) -> void:
	var home: RimeHubSite = base()
	var from: Vector3 = home.to_local((_dishes[k]["root"] as Node3D).to_global(Vector3(1.05, 0, 0)))
	var to: Vector3 = home.to_local((_desk["root"] as Node3D).to_global(Vector3(1.3, 0, -0.3)))
	var way: PackedVector2Array = _way_in(Vector2(from.x, from.z), Vector2(to.x, to.z), RING_M - 0.3 * k)
	var path: PackedVector3Array = []
	var lamps: Array[Transform3D] = []
	var since: float = LAMP_EVERY_M * 0.6
	for i: int in way.size() - 1:
		var steps: int = maxi(1, ceili(way[i].distance_to(way[i + 1]) / 1.4))
		for j: int in steps:
			var p: Vector2 = way[i].lerp(way[i + 1], float(j) / steps)
			var on: Vector3 = home.to_local(floor_under(home.to_global(Vector3(p.x, _height(p), p.y))))
			if not path.is_empty():
				since += path[-1].distance_to(on)
			path.append(on + Vector3(0, 0.05, 0))
			if since >= LAMP_EVERY_M and home.to_global(on).distance_to(_seat.global_position) > 2.6:
				since = 0.0
				lamps.append(Transform3D(Basis(), on + Vector3(0, 0.72, 0)))
				make_room(home.to_global(on), 1.0)
		await get_tree().process_frame
		if not _same_base(home):
			return
	path.append(to + Vector3(0, 0.05, 0))
	var holder := Node3D.new()
	holder.name = "Line%d" % k
	add_child(holder)
	holder.global_transform = home.global_transform
	holder.add_child(Props.cable(path, lamps))
	var row: MultiMeshInstance3D = Props.lamp_row(lamps)
	holder.add_child(row)
	_lines.append(row.material_override as ShaderMaterial)


## About how high the ground is there: the base's own snow, the planet's outside it.
func _height(p: Vector2) -> float:
	if p.length() < base().radius - 1.0:
		return base().ground_y(p.x, p.y)
	return base().to_local(ground(base().to_global(Vector3(p.x, 0, p.y)))).y


func _way_in(from: Vector2, to: Vector2, ring: float) -> PackedVector2Array:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var best: float = INF
	var enter: float = from.angle()
	for i: int in 72:
		var a: float = TAU * i / 72.0
		var p: Vector2 = Vector2.from_angle(a) * ring
		var cost: float = from.distance_to(p) + ring * absf(angle_difference(a, to.angle()))
		if cost >= best:
			continue
		var clear: bool = true
		for up: float in [0.5, 1.5]:
			var line := PhysicsRayQueryParameters3D.create(base().to_global(Vector3(from.x, _height(from) + up, from.y)), base().to_global(Vector3(p.x, _height(p) + up, p.y)), PhysLayers.PROP)
			line.exclude = [(_find_body((_desk["root"] as Node3D)))]
			clear = clear and _own(space.intersect_ray(line))
		if clear:
			best = cost
			enter = a
	var out: PackedVector2Array = [from]
	var turn: float = angle_difference(enter, to.angle())
	var parts: int = maxi(1, ceili(absf(turn) / 0.14))
	for i: int in parts + 1:
		out.append(Vector2.from_angle(enter + turn * i / parts) * ring)
	out.append(to)
	return out


static func _find_body(root: Node3D) -> RID:
	for c: Node in root.get_children():
		if c is StaticBody3D:
			return (c as StaticBody3D).get_rid()
	return RID()


## Nothing in the way but a thing of this job.
func _own(hit: Dictionary) -> bool:
	return hit.is_empty() or is_ancestor_of(hit["collider"] as Node)


# --- What the state says ------------------------------------------------------------------------------

func _signals() -> Array:
	return step["signals"]


func _heard() -> Array[int]:
	return _in


func _on_air() -> Array[int]:
	return _air


## Asked many times a second, changed only by _hear().
func _count_signals() -> void:
	_in = Radio.heard_in(state().get("heard", []), _signals(), done)
	_air = Radio.on_air(_signals(), _in)


func _aim(k: int) -> Array:
	if not state().get("aim") is Array:
		state()["aim"] = (step["dishes"] as Array).map(func(d: Dictionary) -> Array: return (d["start"] as Array).duplicate())
	return state()["aim"][k]


func _want(k: int) -> Array:
	return step["dishes"][k]["want"]


func _is_good(k: int) -> bool:
	return Radio.off(_aim(k), _want(k)) <= float(step["good_deg"])


## The dishes that the next signal needs.
func _asked() -> Array[int]:
	var out: Array[int] = []
	var air: Array[int] = _on_air()
	if not air.is_empty():
		for k: Variant in _signals()[air[0]]["needs"]:
			out.append(int(k))
	return out


func _unset() -> int:
	for k: int in _asked():
		if not _is_good(k):
			return k
	return NOBODY


## A dish whose signals are all in: it has been set, whatever a save says.
func _is_over(k: int) -> bool:
	return all_done() or not _on_air().is_empty() and range(_on_air()[0], _signals().size()).all(
		func(i: int) -> bool: return not (_signals()[i]["needs"] as Array).any(func(v: Variant) -> bool: return int(v) == k))


func _dress() -> void:
	for k: int in _dishes.size():
		if _is_over(k):
			_aim(k)
			state()["aim"][k] = (_want(k) as Array).duplicate()
		_dress_dish(k, true)
	_dress_desk()
	_set_sky(1.0 if all_done() else 0.0)


func _hears(k: int) -> float:
	return Radio.strength(Radio.off(_aim(k), _want(k)), float(step["good_deg"]), float(step["dishes"][k]["wide_deg"]))


func _dress_dish(k: int, at_once: bool = false) -> void:
	var aim: Array = _aim(k)
	var d: Dictionary = _dishes[k]
	(d["head"] as Node3D).rotation.y = _norths[k] - deg_to_rad(float(aim[0]))
	(d["bowl"] as Node3D).rotation.x = deg_to_rad(90.0 - float(aim[1]))
	(d["plate"] as Label3D).text = tr("TURN %03d   TILT %02d") % [_shown(aim[0]) % 360, _shown(aim[1])]
	var used: bool = k in _asked() or _is_over(k)
	var hears: float = _hears(k) if used else 0.0
	var needle: Node3D = d["needle"]
	var to: float = lerpf(Props.GAUGE_SWING, -Props.GAUGE_SWING, hears)
	needle.rotation.z = to if at_once else lerpf(needle.rotation.z, to, 0.2)
	if k < _lines.size():
		_lines[k].set_shader_parameter("lit", hears)


static func _shown(degrees: Variant) -> int:
	return roundi(float(degrees))


func _channel() -> float:
	return float(state().get("channel", step["channel"]))


## The strip, the knob, the four lamps and the screen.
func _dress_desk() -> void:
	var at: float = _channel()
	(_desk["hand"] as Node3D).position = Props.strip_at(at)
	(_desk["knob"] as Node3D).rotation.z = -at * 0.12
	(_desk["lamps"] as ShaderMaterial).set_shader_parameter("lit", float(done_count()) / int(step["count"]))
	var top: Label3D = _desk["top"]
	var screen: Label3D = _desk["screen"]
	if all_done() and _held != DIAL:
		top.text = tr("RELAY RIDGE")
		screen.text = "\n".join(Radio.lines(tr(_text("rest"))))
		return
	top.text = tr("CHANNEL %d") % roundi(at)
	if _held != DIAL:
		screen.text = ""
		return
	var rows: PackedStringArray = []
	var air: Array[int] = _on_air()
	for i: int in _signals().size():
		var split: bool = _is_half(i)
		if not (i in air or split and i in _heard() and _is_half(air[0] if not air.is_empty() else i)):
			continue
		var clear: float = 1.0 if i in _heard() else _clarity(i)
		var part: PackedStringArray = Radio.lines(Radio.excerpt(tr(str(_signals()[i]["body"]))), Radio.ROWS / 2 if split else Radio.ROWS)
		for r: int in part.size():
			rows.append(Radio.garble(part[r], clear, _tick, i * 10 + r))
	screen.text = "\n".join(rows)


func _is_half(i: int) -> bool:
	return _signals().any(func(s: Dictionary) -> bool: return s != _signals()[i] and s.has("memo") and int(s["memo"]) == int(_signals()[i].get("memo", -1)))


func _clarity(i: int) -> float:
	return Radio.clarity(_channel() - float(_signals()[i]["channel"]), float(step["good_ch"]), float(step["wide_ch"]))


## share: 0 looking at the ground with a red lamp, 1 up at the sky with a white one.
func _set_sky(share: float) -> void:
	var from: Array = step["sky_from"]
	var to: Array = step["sky_to"]
	(_sky["head"] as Node3D).rotation.y = deg_to_rad(lerpf(from[0], to[0], share))
	(_sky["bowl"] as Node3D).rotation.x = deg_to_rad(90.0 - lerpf(from[1], to[1], share))
	var lamp: StandardMaterial3D = _sky["lamp"]
	var col: Color = Color(1.0, 0.16, 0.1).lerp(Color(1.0, 0.96, 0.88), smoothstep(0.85, 1.0, share))
	lamp.albedo_color = col
	lamp.emission = col


func _text(key: String) -> String:
	return str(step["says"][key]["text"])


# --- E ------------------------------------------------------------------------------------------------

func _can_grip(k: int) -> bool:
	return _held == k or _held == NOBODY and k in _asked() and due()


func _grip_words(k: int) -> String:
	if _held != k:
		return tr(str(step["says"]["grip"]["prompt"]))
	return tr(str(step["says"]["let_go_dish"]["prompt"])) % [_shown(_aim(k)[0]) % 360, _shown(_aim(k)[1])]


func _use_grip(k: int) -> void:
	if _held == k:
		_leave()
	elif _can_grip(k):
		var root: Node3D = _dishes[k]["root"]
		_take(k, root.to_global(Vector3(0, 1.1, 0)), root.global_position, 5.4)


func _can_sit() -> bool:
	return _held == DIAL or _held == NOBODY and (all_done() or due())


func _seat_words() -> String:
	var key: String = "let_go" if _held == DIAL else ("again" if all_done() else ("note" if _unset() != NOBODY else "dial"))
	if key == "note" and _note() < 0:
		return tr(str(step["says"]["silent"]["prompt"]))
	return tr(str(step["says"][key]["prompt"]))


func _use_seat() -> void:
	if _held == DIAL:
		_leave()
	elif all_done():
		_read_page(_page)
		_page = (_page + 1) % _pages()
	elif due() and _unset() != NOBODY:
		if _note() >= 0:
			_open(_note())
	elif due():
		var root: Node3D = _desk["root"]
		_take(DIAL, root.to_global(Vector3(0, 0.95, 0.42)), root.global_position, 3.5)


## The signal that is no memo, once it is heard.
func _note() -> int:
	for i: int in _heard():
		if not _signals()[i].has("memo"):
			return i
	return -1


## What Lumi takes hold of keeps him where he is; the walking keys go to it, and the camera looks a little over `eye`.
func _take(what: int, eye: Vector3, at: Vector3, away: float) -> void:
	_held = what
	_speed = Vector2.ZERO
	_tenth = -1
	_clear_s = 0.0
	_best = 0.0
	_eye.global_position = eye
	set_process(true)
	sound("ri_memos_take", "clunk", 1.1, -14.0)
	if what == DIAL:
		_play_static()
	if on_stage():
		return
	var body: Patch = lumi() as Patch
	var m: SphereMotor = body.sphere_motor
	_was = {"speed_mult": m.speed_mult, "can_jump": m.can_jump}
	m.speed_mult = 0.0
	m.can_jump = false
	m.hv = Vector3.ZERO
	var ahead: Vector3 = (at - body.global_position).slide(at.normalized()).normalized()
	m.fwd = ahead
	body.set_meta("aboard", true)  # the parked sled leaves E alone (player/vehicle.gd)
	var cam: SphereCam = _cam()
	for key: String in ["distance", "collide_mask", "prop_mask", "pitch"]:
		_was[key] = cam.get(key)
	cam.collide_mask = 0
	cam.prop_mask = 0
	cam.target = _eye
	cam.distance = away
	cam.pitch = -0.24
	var root: Node3D = _desk["root"] if what == DIAL else _dishes[what]["root"]
	cam.reset_frame(-root.global_basis.z)


func _leave() -> void:
	if _held == NOBODY:
		return
	var what: int = _held
	_held = NOBODY
	if is_instance_valid(_static):
		_static.queue_free()
	_static = null
	if what < DIAL:
		if _is_good(what):
			state()["aim"][what] = (_want(what) as Array).duplicate()
			_tries = 0
		else:
			_tries += 1
		if is_inside_tree():
			_dress_dish(what, true)
	elif is_inside_tree():
		_dress_desk()
	set_process(_say != "" or _sky_next)
	if on_stage() or _was.is_empty() or not is_instance_valid(lumi()):
		return
	var body: Patch = lumi() as Patch
	body.sphere_motor.speed_mult = _was["speed_mult"]
	body.sphere_motor.can_jump = _was["can_jump"]
	body.remove_meta("aboard")
	var cam: SphereCam = _cam()
	if is_instance_valid(cam) and cam.target == _eye:
		cam.target = body
		for key: String in ["distance", "collide_mask", "prop_mask", "pitch"]:
			cam.set(key, _was[key])
		if Settings.reduced_motion and body.is_inside_tree() and cam.is_inside_tree() and is_inside_tree():
			cam.snap()
	_was = {}


func _exit_tree() -> void:
	_leave()


func _cam() -> SphereCam:
	return (world.get("orbit") as SliceOrbit).cam


# --- While he holds something -------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if not reading():
		if _say != "":
			EventBus.toast.emit(tr(_say), "story")
			_say = ""
		if _sky_next:
			_sky_next = false
			_turn_to_sky()
	if _held == NOBODY:
		if _say == "" and not _sky_next:
			set_process(false)
		return
	if not on_stage():
		var at: Vector3 = _seat.global_position if _held >= DIAL else _grips[_held].global_position
		if world.get("launching") == true or lumi().global_position.distance_to(at) > LET_GO_M:
			return _leave()
	if _held < DIAL:
		_work_dish(_held, _keys(), delta)
	elif _held == DIAL:
		_work_dial(_keys().x, delta)


## The walking keys: x to the right, y up.
func _keys() -> Vector2:
	if on_stage():
		return Vector2.ZERO
	var input: Object = (lumi() as Patch).input
	if input.get("world_space") == true:
		return Vector2.ZERO  # the test player steers in the world
	var v: Vector3 = input.call("get_world_move", 0.0)
	return Vector2(v.x, -v.z)


func _work_dish(k: int, keys: Vector2, delta: float) -> void:
	var fast: Array = step["dish_speed"]
	_speed = _speed.move_toward(Vector2(keys.x * float(fast[0]), keys.y * float(fast[1])), delta * 90.0)
	var aim: Array = _aim(k)
	aim[0] = fposmod(float(aim[0]) + _speed.x * delta, 360.0)
	aim[1] = clampf(float(aim[1]) + _speed.y * delta, 0.0, 80.0)
	_dress_dish(k)
	var tenth: int = floori(_hears(k) * 10.0)
	if tenth != _tenth:
		if tenth == 10:
			sound("ri_memos_found", "ding", 0.8, -12.0)
		elif _tenth >= 0:
			sound("ri_memos_tone", "focus", 0.7 + tenth * 0.06, -20.0)
		_tenth = tenth


## The dial goes slower where words begin to show, so that nobody flies past a voice.
func _work_dial(key: float, delta: float) -> void:
	var near: float = 0.0
	var best: int = -1
	for i: int in _on_air():
		if _clarity(i) > near:
			near = _clarity(i)
			best = i
	var fast: Array = step["dial_speed"]
	_speed.y = minf(_speed.y + delta, 1.0) if absf(key) > 0.1 else 0.0  # how long the key is down
	var want: float = key * lerpf(float(fast[0]), float(fast[1]), _speed.y) * lerpf(1.0, 0.4, near)
	_speed.x = move_toward(_speed.x, want, delta * 70.0)
	if _speed.x != 0.0:
		state()["channel"] = clampf(_channel() + _speed.x * delta, 0.0, 100.0)
	if near > 0.3 and _best <= 0.3:
		sound("ri_memos_voice", "radio", 0.8, -18.0)
	_best = near
	if is_instance_valid(_static):
		_static.volume_db = lerpf(_static.volume_db, lerpf(-27.0, -44.0, near), minf(1.0, delta * 6.0))
	_tick_s -= delta
	if _tick_s <= 0.0:
		_tick_s = TICK_S
		_tick += 1
		_dress_desk()
	elif _speed.x != 0.0:
		(_desk["hand"] as Node3D).position = Props.strip_at(_channel())
		(_desk["knob"] as Node3D).rotation.z = -_channel() * 0.12
	_clear_s = _clear_s + delta if near >= 1.0 and not StoryScene.taken(world) else 0.0  # no memo on top of the map
	if _clear_s >= float(step["hold_s"]):
		_clear_s = 0.0
		_hear(best)


func _play_static() -> void:
	var from: Array = Audio.streams_of("ri_memos_static") if Audio.has_sound("ri_memos_static") else Audio.streams_of("tv_static")
	if from.is_empty():
		return
	var noise: AudioStream = (from[0] as AudioStream).duplicate()
	if noise is AudioStreamWAV:
		var wav: AudioStreamWAV = noise
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_static = AudioStreamPlayer.new()
	_static.stream = noise
	_static.bus = "SFX"
	_static.volume_db = -50.0
	add_child(_static)
	_static.play()


## A signal is clear: it is written down, and a whole one is read.
func _hear(i: int) -> void:
	var heard: Array = Array(_heard())
	heard.append(i)
	state()["heard"] = heard
	_count_signals()
	_speed = Vector2.ZERO
	sound("ri_memos_clear", "confirm", 0.8, -12.0)
	var air: Array[int] = _on_air()
	var half: bool = _is_half(i) and not air.is_empty()
	_say = str(_signals()[i]["line"]) if _signals()[i].has("line") else ""
	if half:
		_say = str(step["half"]["line"])
	else:
		if _signals()[i].has("memo"):
			finish(int(_signals()[i]["memo"]))
		_open(i)
	if air.is_empty():
		_sky_next = true
	elif _unset() != NOBODY:
		_leave()
		for k: int in _dishes.size():
			_dress_dish(k, true)
	if _held == DIAL:
		_dress_desk()


func _open(i: int) -> void:
	var s: Dictionary = _signals()[i]
	var body: String = tr(str(s["body"]))
	if _is_half(i):
		var parts: PackedStringArray = []
		for other: Dictionary in _signals():
			if other.get("memo", -1) == s["memo"]:
				parts.append(tr(str(other["body"])))
		body = "\n\n".join(parts)
	read(tr(str(s["header"])), tr(str(s["title"])), body)


func _pages() -> int:
	return _signals().size() - 1  # the two halves are one page


func _read_page(n: int) -> void:
	_open(n)


# --- The end ------------------------------------------------------------------------------------------

## The view goes up from the screen to the big dish behind the hut while it turns.
func _turn_to_sky() -> void:
	_held = SKY
	if is_instance_valid(_static):
		_static.queue_free()
	_static = null
	_dress_desk()
	sound("ri_memos_sky", "hydraulic", 0.6, -14.0)
	var secs: float = float(step["sky_s"])
	var go: Tween = create_tween()
	go.tween_method(_set_sky, 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.8)
	var up: Vector3 = (_desk["root"] as Node3D).to_global(Vector3(0, 3.4, -3.0))
	# Keep the dish, lamp and return on their own clock even when the view cuts.
	var cam: SphereCam = _cam() if not on_stage() and not _was.is_empty() else null
	if Settings.reduced_motion:
		_eye.global_position = up
		if cam:
			cam.distance = 11.0
			if cam.target == _eye:
				cam.snap()
	else:
		go.parallel().tween_property(_eye, "global_position", up, secs * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if cam:
			go.parallel().tween_property(cam, "distance", 11.0, secs * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.tween_callback(func() -> void: sound("ri_memos_lamp", "chime", 0.7, -14.0))
	go.tween_interval(1.2)
	go.tween_callback(_leave)


# --- The card -----------------------------------------------------------------------------------------

func focus() -> Dictionary:
	if _seat == null or _dishes.size() < 3 or all_done():
		return {}
	var k: int = _unset()
	if _held < DIAL and _held != NOBODY:
		k = _held
	if k == NOBODY:
		return {"pos": _seat.global_position, "text": tr(_text("tune" if _held == DIAL else "sit"))}
	var line: String = tr(_text("set") if _is_good(k) else _text("turn") if _held == k else str(step["dishes"][k]["text"]))
	if _tries >= int(step["hint_after"]) and not _is_good(k):
		line = tr(str(step["says"]["hint"]["hint"])) % [k + 1, _shown(_want(k)[0]), _shown(_want(k)[1])]
	return {"pos": _grips[k].global_position, "text": line}


func use_focus() -> void:
	if _dishes.size() < 3 or all_done() or reading():
		return
	if DevHooks.has("memos-keys"):  # real key presses instead (memos_keys.gd)
		if not has_node("Keys"):
			var keys: Node = (load("res://planet/planets/rime/jobs/memos_keys.gd") as GDScript).new()
			keys.name = "Keys"
			keys.set("job", self)
			add_child(keys)
		return
	var k: int = _held if _held != NOBODY and _held < DIAL else _unset()
	if k != NOBODY:
		if _held == NOBODY:
			_use_grip(k)
		elif not _is_good(k):
			state()["aim"][k] = (_want(k) as Array).duplicate()
			_dress_dish(k)
		else:
			_use_grip(k)
	elif _held == NOBODY:
		_use_seat()
	elif _held == DIAL:
		state()["channel"] = float(_signals()[_on_air()[0]]["channel"])  # and it is heard by itself


# --- Pictures -----------------------------------------------------------------------------------------

func stage_shots() -> Array:
	var d: Node3D = _dishes[0]["root"]
	var r: Node3D = _desk["root"]
	var at: Callable = func(n: Node3D, x: float, y: float, z: float) -> Vector3: return n.to_global(Vector3(x, y, z))
	var put: Callable = func(k: int, aim: Array) -> void:
		state()["aim"][k] = aim.duplicate()
		_dress_dish(k, true)
	return [
		{"name": "dish", "eye": at.call(d, 0, 3.5, 5.25), "look": at.call(d, 0, 2.2, 0), "set": func() -> void:
			lumi().global_transform = Transform3D(d.global_basis, at.call(d, 0, 0.35, 1.7))
			put.call(0, [110.0, 20.0])},
		{"name": "gauge", "eye": at.call(d, 1.6, 2.2, 3.6), "look": at.call(d, 0, 1.4, 0), "set": func() -> void:
			lumi().global_position = at.call(d, 6, 0.35, 5)},
		{"name": "line", "eye": at.call(d, -7, 5.0, -5.0), "look": at.call(d, 2, 0.5, 14), "night": true, "set": put.bind(0, _want(0))},
		{"name": "dial", "eye": at.call(r, 0, 2.8, 3.8), "look": at.call(r, 0, 1.9, 0.1), "set": func() -> void:
			lumi().global_transform = Transform3D(r.global_basis, at.call(r, 0, 0.35, 1.55))
			_held = DIAL
			state()["channel"] = float(_signals()[0]["channel"]) + 5.0
			_tick += 1
			_dress_desk()},
		{"name": "clear", "eye": at.call(r, 0, 2.8, 3.8), "look": at.call(r, 0, 1.9, 0.1), "night": true, "set": func() -> void:
			state()["channel"] = float(_signals()[0]["channel"])
			_dress_desk()},
		{"name": "yard", "eye": at.call(r, -5, 5.0, 14.0), "look": at.call(r, 0, 2.6, -2.0), "set": func() -> void:
			_held = NOBODY
			_dress_desk()},
		{"name": "sky", "eye": at.call(r, 0, 7.1, 7.7), "look": at.call(r, 0, 4.5, -3.0), "night": true, "set": func() -> void:
			state()["done"] = range(int(step["count"]))
			_dress()},
		{"name": "above", "eye": at.call(r, 10, 60.0, 45.0), "look": at.call(r, 0, 0, 10)},
	]
