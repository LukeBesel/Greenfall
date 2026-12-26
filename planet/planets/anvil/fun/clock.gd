extends FunPart
## Clocking in. At Cinder Gate a big punch clock lights up when Lumi comes near; E stamps his works card and
## puts him on the payroll of a company that closed long ago. In the ten minutes after that the old works
## answers five times (data "surprises"): shift whistle, post tube, tannoy, locker, canteen board. Every other
## base Lumi wakes has a small clock with a stamp of its own; a full card earns the long-service award. Late, with half
## the planet clean, the gate clock prints overtime slips with what was really done.
## Saved (AnvilFun.state "clock"): card, stamps [site ..], t (seconds since clocking in), last (t of the last
## surprise), did {id: 1 happened / 2 looked at}, award, told, away [site ..], slip {..}, slips, slip_at, base
## {hexes, metres, bales} at the last slip, own, far, menu.
## Models: clock_props.gd. Stamp pictures: clock_emblems.gd. The card on screen: clock_card.gd.

const Props := preload("res://planet/planets/anvil/fun/clock_props.gd")
const CardView := preload("res://planet/planets/anvil/fun/clock_card.gd")
const PLANET: String = "anvil"
const OWN_M: float = 1.4  # hex sizes from its middle: a hex that comes clean with Lumi this near is his
const REBUILD_S: float = 40.0

var _clock: Node3D       # the clock of the base he is at
var _things: Dictionary = {}  # Cinder Gate: id -> its node
var _lamps: Array[Node3D] = []
var _busy: bool = false  # a stamp is falling
var _lit: bool = false
var _hall_t: float = 0.0  # seconds the hall's lights stay on
var _slip_news: bool = false  # a slip came out and nobody has said so
var _view: CanvasLayer


func _ready() -> void:
	EventBus.hex_cleaned.connect(_on_hex)


static func looks() -> Dictionary:
	var d: Dictionary = AnvilFun.data("clock")
	var gate_: Node3D = Props.gate(_sign("gate"), _sign("office"))
	for dial: Node3D in _dials(gate_):
		Props.light_face(dial, 1.0)
		Props.set_hands(dial, 7.9)
	(gate_.get_node("Slip") as Node3D).visible = true
	(gate_.get_node("Card") as Node3D).position = Props.CARD_OUT
	var out: Dictionary = {"gate": gate_, "award": Props.award(_sign("award")), "tannoy": Props.tannoy(), "lockers": Props.lockers(_names())}
	(out["lockers"].get_node("Door") as Node3D).rotation.y = -1.9
	var board: Node3D = Props.menu(_sign("menu"), str(d["menus"][0]["name"]))
	(board.get_node("Lit") as Node3D).visible = true
	(board.get_node("Today") as Node3D).visible = true
	out["menu"] = board
	var lamp: Node3D = Props.hall_lamp()
	lamp.position.y = 1.0
	(lamp.get_node("Bulb") as Node3D).visible = true
	var holder := Node3D.new()
	holder.add_child(lamp)
	out["lamp"] = holder
	var can: Node3D = Props.canister(true)
	can.position.y = 0.1
	holder = Node3D.new()
	holder.add_child(can)
	out["canister"] = holder
	for e: Dictionary in HubPlan.entries(PLANET):
		if int(e["site"]) > 0:
			out[str(e["id"])] = Props.post(str(e["id"]), str(e["name"]))
	return out


static func _data(key: String) -> Dictionary:
	return AnvilFun.data("clock").get(key, {})


static func _sign(key: String) -> String:
	return _t(_data("signs")[key]["name"])


static func _names() -> Array:
	return (AnvilFun.data("clock")["lockers"] as Array).map(func(e: Dictionary) -> String: return _t(e["name"]))


static func _t(text: Variant) -> String:
	return str(TranslationServer.translate(str(text)))


static func _dials(node: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node in node.get_children():
		if str(n.name).begins_with("Dial"):
			out.append(n as Node3D)
	return out


func _state() -> Dictionary:
	return AnvilFun.state("clock")


func _has_card() -> bool:
	return int(_state().get("card", 0)) > 0


## Loaded numbers are floats: never ask the array itself.
func _has_stamp(i: int) -> bool:
	for v: Variant in _state().get("stamps", []):
		if int(v) == i:
			return true
	return false


func _did(id: String) -> int:
	return int((_state().get("did", {}) as Dictionary).get(id, 0))


func _set_did(id: String, how: int) -> void:
	var s: Dictionary = _state()
	if not s.get("did") is Dictionary:
		s["did"] = {}
	s["did"][id] = how


# --- Setting it up ------------------------------------------------------------------------------

func on_arrive(i: int) -> void:
	if _has_card() and i > 0:
		_note_away(i)
	if i == 0:
		_build_home()
	elif fun.awake(i):
		_build_post(i)


## A base that sleeps has no clock yet. It comes with everything else, once the woken base stands.
func on_woke(i: int) -> void:
	var left: float = REBUILD_S
	while left > 0.0 and fun.site == i and not standing(i):
		left -= 0.25
		await get_tree().create_timer(0.25).timeout
	if i > 0 and fun.site == i and not is_instance_valid(_clock):
		_build_post(i)


func on_leave(_i: int) -> void:
	_clock = null
	_things.clear()
	_lamps.clear()
	_busy = false
	_lit = false
	_hall_t = 0.0
	_slip_news = false


## A place in Cinder Gate's yard, and nobody else's spot too near it.
func _place(key: String, where: Dictionary) -> Transform3D:
	var yard: Transform3D = fun.purpose.sm.prefab(0).global_transform
	var at: Vector3 = yard * Vector3(where["at"][0], 0, where["at"][1])
	AnvilFun.state("spots")["0/clock_" + key] = [at.x, at.y, at.z, -1]
	return AnvilFun.stand(at, yard * Vector3(where["to"][0], 0, where["to"][1]))


func _build_home() -> void:
	var where: Dictionary = _data("gate")
	_clock = keep(Props.gate(_sign("gate"), _sign("office")), _place("gate", where))
	_solid(_clock, Vector3(2.5, 1.7, 0.6))
	var spot := Node3D.new()  # E in front of the punch: from the wall's middle the canister beside it was nearer
	_clock.add_child(spot)
	spot.position = Vector3(0.3, 0, 0.9)
	on_use(spot, float(where["reach"]), _gate_prompt, _use_gate, func() -> bool: return not _busy)
	(_clock.get_node("Card") as Node3D).visible = not _has_card()
	Props.set_hands(_dials(_clock)[0], 10.2)
	Props.set_hands(_dials(_clock)[1], 10.2)
	if _has_card() and slip_due(fun.purpose.sm.planet_fraction()):
		make_slip()
		_slip_news = true
	(_clock.get_node("Slip") as Node3D).visible = _state().get("slip") is Dictionary
	_stand_award()
	for id: String in ["tannoy", "locker", "menu"]:
		await get_tree().process_frame
		if fun.site != 0 or not is_instance_valid(_clock):
			return
		_build_thing(id)
	if _did("tube") > 0:
		_lay_canister()


func _build_thing(id: String) -> void:
	var where: Dictionary = _data("yard")[id]
	var node: Node3D
	var size := Vector3(0.6, 2.0, 0.6)
	match id:
		"tannoy":
			node = Props.tannoy()
		"locker":
			node = Props.lockers(_names())
			size = Vector3(2.2, 1.9, 0.6)
			(node.get_node("Door") as Node3D).rotation.y = -1.9 if _did(id) > 0 else 0.0
			(node.get_node("Tin") as Node3D).visible = _did(id) < 2
		"menu":
			node = Props.menu(_sign("menu"), _t(_menu()["name"]))
			size = Vector3(1.6, 2.0, 0.3)
			for part: String in ["Lit", "Today"]:
				(node.get_node(part) as Node3D).visible = _did(id) > 0
	keep(node, _place(id, where))
	_solid(node, size)
	_things[id] = node
	on_use(node, float(where["reach"]), _prompt.bind(id), _use_thing.bind(id), _can_use.bind(id))


func _build_post(i: int) -> void:
	var want: Dictionary = _data("post")
	var spot: Dictionary = await _yard_spot(i)
	if spot.is_empty() and still_here(i):  # no room in the yard: out on the base's land
		spot = await fun.find_spot(i, "clock", {"near": 12.0, "far": 60.0})
	if spot.is_empty() or not still_here(i) or is_instance_valid(_clock):
		return
	fun.make_room(spot["pos"])
	var base: Dictionary = fun.base(i)
	_clock = keep(Props.post(str(base["id"]), _t(base["name"])), AnvilFun.stand(spot["pos"], fun.pad(i)))
	_solid(_clock, Vector3(0.5, 1.8, 0.4))
	on_use(_clock, float(want["reach"]), _post_prompt.bind(i), _use_post.bind(i), func() -> bool: return not _busy)
	Props.set_hands(_dials(_clock)[0], 10.2 + i * 0.37)


## Beside the pad, near where he steps out of the rocket (find_spot keeps off the yards): off the machines and
## their marked spots, the landmark and the rocket. The same place on every visit. {} when there is none.
func _yard_spot(i: int) -> Dictionary:
	var kept: Dictionary = AnvilFun.state("spots")
	var id: String = "%d/clock" % i
	if kept.get(id) is Array:
		return {"pos": Vector3(kept[id][0], kept[id][1], kept[id][2])}
	var yard: FarYard = FarYard.of(world)
	for k: int in 60:  # the yard is laid out a moment after the base stands
		if yard == null or yard.depot_spot(i) != null:
			break
		await get_tree().create_timer(0.5, false).timeout
		if fun.site != i:
			return {}
	var mark: Dictionary = await wait_for_landmark(i)
	if mark.is_empty():
		return {}
	var want: Dictionary = _data("post")
	var pad: Transform3D = fun.purpose.sm.pad_xf(i)
	var off: Array[Vector3] = [mark["pos"]]
	off.append_array(fun._taken(i))
	if yard:
		for key: String in ["bench", "locker", "bot_bay"]:
			var at: Variant = yard.spot_point(i, key)
			if at is Vector3:
				off.append(at)
		var scale_: Depot = yard.depot_spot(i)
		if scale_:
			off.append_array([scale_.global_position, scale_.bin_world()] as Array[Vector3])
	var from: Vector3 = pad * HubHop.STEP_OFF
	var open: Array[Vector3] = []
	for ring: int in 14:
		for k: int in 24:
			var at: Vector3 = pad * (Vector3(cos(TAU * k / 24.0), 0, sin(TAU * k / 24.0)) * (float(want["near"]) + ring * 1.4))
			if at.distance_to(from) > 4.0 and off.all(func(o: Vector3) -> bool: return o.distance_to(at) > float(want["clear"])):
				open.append(at)
	open.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
	var reach: TargetReach = TargetReach.for_world(world, true)
	for k: int in open.size():
		if k % 6 == 5:
			await get_tree().process_frame
			if fun.site != i or not is_instance_valid(yard):
				return {}
		if _is_open(reach, open[k], pad.origin):
			if fun._taken(i).any(func(o: Vector3) -> bool: return o.distance_to(open[k]) <= float(want["clear"])):
				continue  # the machine's stand went up meanwhile
			var ground: Vector3 = _floor_at(open[k])
			kept[id] = [ground.x, ground.y, ground.z, -1]
			return {"pos": ground}
	return {}


## Room for the clock, for Lumi in front of it, and a level floor under both.
static func _is_open(reach: TargetReach, at: Vector3, pad: Vector3) -> bool:
	var face: Transform3D = AnvilFun.stand(at, pad)
	for off: Vector3 in [Vector3.ZERO, Vector3(0.8, 0, 0), Vector3(-0.8, 0, 0), Vector3(0, 0, 1.0), Vector3(0, 0, 1.9)]:
		if not reach.is_free((face * off).normalized()):
			return false
	return reach.escapes((face * Vector3(0, 0, 1.9)).normalized())


## The yard's paving lies a little over the globe's ground.
func _floor_at(at: Vector3) -> Vector3:
	var up: Vector3 = at.normalized()
	var ground: Vector3 = fun.field().terrain.ground(up)
	var ray := PhysicsRayQueryParameters3D.create(ground + up * 1.2, ground - up * 0.5, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return ground if hit.is_empty() else hit["position"]


## Lumi and the robots go round it; the camera does not mind it.
static func _solid(node: Node3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = PropColliders.box_shape(size)
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	node.add_child(body)


# --- Every 0.4 s --------------------------------------------------------------------------------

func tick(dt: float) -> void:
	_measure()
	if fun.site < 0 or not is_instance_valid(_clock):
		return
	var away: float = fun.lumi().global_position.distance_to(_clock.global_position)
	if not _lit and away < float(_data("gate" if fun.site == 0 else "post").get("near" if fun.site == 0 else "light", 9.0)):
		_light_up()
	if _lit and away < 40.0 and (_has_card() or fun.site > 0):  # the gate clock stood still until somebody clocked in
		for dial: Node3D in _dials(_clock):
			Props.set_hands(dial, _world_hours())
	if fun.site != 0:
		return
	if _hall_t > 0.0:
		_hall_t -= dt
		if _hall_t <= 0.0:
			_hall(false)
	if not _has_card():
		return
	if int(_state().get("award", 0)) > 0 and int(_state().get("told", 0)) == 0 and away < 12.0 and fun.say(tr(_line("award")), true):
		_state()["told"] = 1
		Audio.play_at("ding", _clock.global_position, 0.8, -3.0)
	if _slip_news and away < 14.0 and fun.say(tr(_line("slip_line")), true):
		_slip_news = false
		Audio.play_at("tick", _clock.global_position, 0.7, 0.0)
	_surprise(dt)


## What the sun says where he stands.
func _world_hours() -> float:
	var orbit: SliceOrbit = world.get("orbit") as SliceOrbit
	return float(orbit.day.stats.get("local_time", 0.4)) * 24.0 if orbit and orbit.day else 10.2


static func _line(key: String) -> String:
	return str(_data(key)["line"])


## The face warms up and, before he has one, his card slides up out of the rack.
func _light_up() -> void:
	_lit = true
	var clock: Node3D = _clock
	var lamp: OmniLight3D = clock.get_node("Lamp") as OmniLight3D
	lamp.visible = true
	Audio.play_at("click", clock.global_position, 0.6, -4.0)
	var glow: Tween = clock.create_tween().set_parallel()
	glow.tween_property(lamp, "light_energy", 1.1, 1.2)
	glow.tween_method(func(k: float) -> void:
		for dial: Node3D in _dials(clock):
			Props.light_face(dial, k), 0.0, 1.0, 1.2)
	if fun.site == 0 and not _has_card():
		var card: Node3D = clock.get_node("Card") as Node3D
		glow.chain().tween_property(card, "position", Props.CARD_OUT, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		glow.tween_callback(func() -> void: Audio.play_at("tick", clock.global_position, 0.9, -4.0))


# --- The clocks ---------------------------------------------------------------------------------

static func _use_text(key: String) -> String:
	return _t(_data("use")[key]["prompt"])


func _gate_prompt() -> String:
	if not _has_card() or not _has_stamp(0):
		return _use_text("clock_in")
	return _use_text("slip" if _state().get("slip") is Dictionary else "card")


func _post_prompt(i: int) -> String:
	return _use_text("card" if _has_stamp(i) else "stamp")


func _use_gate() -> void:
	if _busy:
		return
	if not _has_stamp(0):
		_clock_in(0)
	elif _state().get("slip") is Dictionary:
		_read_slip()
	else:
		_show_card()


func _use_post(i: int) -> void:
	if _busy:
		return
	if _has_stamp(i):
		_show_card()
	else:
		_clock_in(i)


## Saved at once; the hammer, the card on screen and the remark follow.
func _clock_in(i: int) -> void:
	var s: Dictionary = _state()
	var first: bool = not _has_card()
	if first:
		s["card"] = 1
		s["t"] = 0.0
		s["last"] = -1000.0
		_start_count()
		if _is_past():
			_settle()
	if not s.get("stamps") is Array:
		s["stamps"] = []
	(s["stamps"] as Array).append(i)
	if i > 0:
		_note_away(i)
	if (s["stamps"] as Array).size() >= HubPlan.entries(PLANET).size():
		s["award"] = 1
	_busy = true
	var clock: Node3D = _clock
	await _hammer(clock, i == 0)
	if clock != _clock or not is_instance_valid(clock):
		return  # flown on under the hammer
	_busy = false
	if first or i == 0:
		if fun.free_to_play():
			_show_card(i)
			await _view.closed
		if _is_past():
			fun.chat(AnvilFun.data("clock")["clocked_in_late"])
		elif not fun.chat(AnvilFun.data("clock")["clocked_in"]):
			fun.say(tr(_stamp_line(0)))
	elif int(s.get("award", 0)) > 0:
		if fun.free_to_play():
			_show_card(i)
			await _view.closed
		fun.say(tr(_line("award_far")))
	else:
		fun.say(tr(_stamp_line(i)))
	if i == 0:
		_stand_award()


func _stamp_line(i: int) -> String:
	return str(_data("stamps")[str(fun.base(i)["id"])]["line"])


## The card goes under the head, the head goes up, and down it comes.
func _hammer(clock: Node3D, big: bool) -> void:
	var head: Node3D = clock.get_node("Head") as Node3D
	var card: Node3D = clock.get_node("Card") as Node3D
	var up: Vector3 = Props.HEAD_UP if big else Props.POST_HEAD_UP
	var down: Vector3 = Props.HEAD_DOWN if big else Props.POST_HEAD_DOWN
	var table: Vector3 = Props.CARD_DOWN if big else Props.POST_CARD
	var weight: float = 1.0 if big else 0.7
	if not big or not card.visible:
		card.position = table + Vector3(0, 0.12, 0.28)
		card.rotation.x = -PI * 0.5
		card.visible = true
	var lay: Tween = clock.create_tween().set_parallel()
	lay.tween_property(card, "position", table, 0.5).set_trans(Tween.TRANS_SINE)
	lay.tween_property(card, "rotation:x", -PI * 0.5, 0.45)
	Audio.play_at("tick", clock.global_position, 0.8, -3.0)
	var hit: Tween = clock.create_tween()
	hit.tween_interval(0.5)
	hit.tween_callback(func() -> void: Audio.play_at("hydraulic", clock.global_position, 1.2, -8.0))
	hit.tween_property(head, "position", up + Vector3(0, 0.09 * weight, 0), 0.45).set_trans(Tween.TRANS_SINE)
	hit.tween_interval(0.16)
	hit.tween_property(head, "position", down, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	hit.tween_callback(func() -> void:
		var sound: String = "an_fun_punch" if Audio.has_sound("an_fun_punch") else "thunk"
		Audio.play_at(sound, clock.global_position, 0.62 if big else 0.85, 2.0 if big else -1.0)
		if sound == "thunk" and big:
			Audio.play_at("impact", clock.global_position, 1.3, -9.0)
		Vfx.burst("dust", clock.to_global(table), FxPalette.dust(0.4), 0.9 * weight))
	var lever: Node3D = clock.get_node_or_null("Lever") as Node3D
	if lever:
		var pull: Tween = clock.create_tween()
		pull.tween_interval(0.95)
		pull.tween_property(lever, "rotation:x", 1.1, 0.14)
		pull.tween_interval(0.5)
		pull.tween_property(lever, "rotation:x", 0.0, 0.6)
	if not Settings.reduced_motion:  # the whole case takes the blow
		var rest: Vector3 = clock.position
		hit.tween_property(clock, "position", rest - clock.global_basis.y * 0.025 * weight, 0.04)
		hit.tween_property(clock, "position", rest, 0.12)
	hit.tween_interval(0.35)
	hit.tween_callback(func() -> void: Audio.play_at("ding", clock.global_position, 0.75 if big else 1.05, -5.0))
	hit.tween_property(head, "position", up, 0.4).set_trans(Tween.TRANS_SINE)
	hit.tween_property(card, "position", table + Vector3(0, 0.35, 0.5), 0.3).set_trans(Tween.TRANS_SINE)
	hit.tween_callback(card.hide)
	await get_tree().create_timer(2.75, false).timeout  # not the tween's own end: it dies with a clock that is left


func _show_card(newest: int = -1) -> void:
	if is_instance_valid(_view):
		return
	var boxes: Array[Dictionary] = []
	var fresh: int = -1
	var have: int = 0
	var bases: Array = HubPlan.entries(PLANET).duplicate()
	bases.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["order"]) < int(b["order"]))
	for e: Dictionary in bases:
		var on: bool = _has_stamp(int(e["site"]))
		have += int(on)
		if int(e["site"]) == newest:
			fresh = boxes.size()
		boxes.append({"id": e["id"], "name": _t(e["name"]), "on": on})
	var c: Dictionary = _data("card")
	var foot: String = tr(str(c["full"]["text"])) if have >= boxes.size() else tr(str(c["missing"]["text"])) % [str(have), str(boxes.size())]
	StoryScene.set_input(world, false)
	_view = CardView.new()
	add_child(_view)
	_view.closed.connect(_card_closed)
	_view.open(boxes, {"company": tr(str(c["title"])), "name": tr(str(c["name"])), "shift": tr(str(c["shift"]["text"])), "height": tr(str(c["height"]["text"])), "foot": foot}, fresh)
	Audio.play("sweep", 1.3, -4.0)


func _card_closed() -> void:
	var orbit: Node = world.get("orbit") as Node
	if orbit != null and orbit.has_method("on_modal_closed"):
		orbit.call("on_modal_closed")
	else:
		StoryScene.set_input(world, true)


func _stand_award() -> void:
	if int(_state().get("award", 0)) == 0 or _things.has("award") or fun.site != 0 or not is_instance_valid(_clock):
		return
	var node: Node3D = keep(Props.award(_sign("award")), _clock.global_transform * Transform3D(Basis(), Vector3(1.95, 0, 0.1)))
	_solid(node, Vector3(0.6, 1.3, 0.6))
	_things["award"] = node


# --- The first ten minutes ------------------------------------------------------------------------

## Too far on for a first shift: an old save, or a player who clocked in late.
func _is_past() -> bool:
	return HubPlan.woken_count(PLANET) > 0 or int(GameState.stats.get("hexes_cleaned", 0)) >= int(AnvilFun.data("clock")["past_hexes"])


## What makes no sense any more is left out, what can be found stands ready. Nothing is announced.
func _settle() -> void:
	for id: String in ["whistle", "tannoy"]:
		if _did(id) == 0:
			_set_did(id, 2)
	for id: String in ["tube", "locker", "menu"]:
		if _did(id) == 0:
			_set_did(id, 1)
			_show_done(id)


func _surprise(dt: float) -> void:
	var s: Dictionary = _state()
	s["t"] = float(s.get("t", 0.0)) + dt
	var next: Dictionary = {}
	for e: Dictionary in AnvilFun.data("clock")["surprises"]:
		if _did(str(e["id"])) == 0:
			next = e
			break
	if next.is_empty():
		return
	if HubPlan.woken_count(PLANET) > 0:  # not the hexes: the crew that landed with him clears dozens in ten minutes
		_settle()
		return
	var id: String = str(next["id"])
	if float(s["t"]) < float(next["at"]) or float(s["t"]) - float(s.get("last", -1000.0)) < float(AnvilFun.data("clock")["gap_s"]):
		return
	if id in ["tannoy", "locker", "menu"] and not _things.has(id):
		return
	if not fun.say(tr(_line(id)), true):
		return  # somebody is speaking: a little later
	s["last"] = s["t"]
	_set_did(id, 1)
	_play(id)


func _play(id: String) -> void:
	match id:
		"whistle":
			_blow()
		"tube":
			_cough()
		"tannoy":
			_call_out()
		"locker":
			Audio.play_at("groan", (_things[id] as Node3D).global_position, 1.5, -4.0)
			var door: Node3D = (_things[id] as Node3D).get_node("Door") as Node3D
			var swing: Tween = door.create_tween()
			swing.tween_property(door, "rotation:y", -2.05, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			swing.tween_callback(func() -> void: Audio.play_at("clunk", door.global_position, 1.1, -2.0))
			swing.tween_property(door, "rotation:y", -1.9, 0.5).set_trans(Tween.TRANS_SINE)
		"menu":
			Audio.play_at("clunk", (_things[id] as Node3D).global_position, 1.3, -2.0)
			_show_done(id)


## The thing as it is once its moment has come, without the moment.
func _show_done(id: String) -> void:
	if fun.site != 0 or not is_instance_valid(_clock):
		return
	if id == "tube":
		_lay_canister()
	if not _things.has(id):
		return
	var node: Node3D = _things[id]
	match id:
		"locker":
			(node.get_node("Door") as Node3D).rotation.y = -1.9
		"menu":
			for part: String in ["Lit", "Today"]:
				(node.get_node(part) as Node3D).visible = true


## Steam from the clock's whistle; then the casting hall's lamps come on, one after another.
func _blow() -> void:
	var at: Vector3 = _clock.to_global(Props.WHISTLE)
	if Audio.has_sound("an_fun_shift_whistle"):
		Audio.play_at("an_fun_shift_whistle", at, 1.0, 2.0)
	else:
		Audio.play_at("steam", at, 0.7, 2.0)
		Audio.play_at("siren", at, 0.8, -8.0)
	var puffs: Tween = _clock.create_tween()
	for k: int in 6:
		puffs.tween_callback(func() -> void: Vfx.burst("steam", at, Color(1, 1, 1, 0.7), 0.8))
		puffs.tween_interval(0.35)
	_hall(true)


func _hall(on: bool) -> void:
	if on and _lamps.is_empty():
		_hang_lamps()
	_hall_t = float(_data("hall")["lit_s"]) if on else 0.0
	var steps: Tween = _clock.create_tween()  # goes with the yard when he flies on
	steps.tween_interval(1.4 if on else 0.1)
	for lamp: Node3D in _lamps:
		steps.tween_callback(func() -> void:
			if is_instance_valid(lamp):
				(lamp.get_node("Bulb") as Node3D).visible = on
				var light: OmniLight3D = lamp.get_node_or_null("Lamp") as OmniLight3D
				if light:
					light.visible = on
					light.light_energy = 2.2
				Audio.play_at("clunk", lamp.global_position, 0.8, 0.0))
		steps.tween_interval(0.45)
	if not on:
		steps.tween_callback(func() -> void: fun.say(tr(_line("whistle_end")), true))


## On the front wall of the hall, wherever that is: found by looking for it.
func _hang_lamps() -> void:
	var h: Dictionary = _data("hall")
	var yard: Transform3D = fun.purpose.sm.prefab(0).global_transform
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for x: float in h["x"]:
		var from: Vector3 = yard * Vector3(x, h["y"], h["from_z"])
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - yard.basis.z * 26.0, PhysLayers.SOLID))
		if hit.is_empty():
			continue
		var lamp: Node3D = keep(Props.hall_lamp(), Transform3D(yard.basis, hit["position"]))
		_lamps.append(lamp)
		if _lamps.size() == 3:  # one light for them all
			var light: OmniLight3D = Props._lamp(lamp, Vector3(0, -0.6, 1.6), 16.0)
			light.distance_fade_begin = 90.0


## Out in front: beside the tube the rocket (reach 6.5 m) has E, close to the punch the clock has it.
const CAN_AT := Vector3(-0.45, 0.1, 3.0)

func _lay_canister() -> void:
	if _things.has("tube"):
		(_things["tube"] as Node3D).queue_free()
		_things.erase("tube")
	var can: Node3D = keep(Props.canister(_did("tube") > 1), _clock.global_transform * Transform3D(Basis(Vector3.UP, 0.5), CAN_AT))
	_things["tube"] = can
	on_use(can, 1.25, _prompt.bind("tube"), _use_thing.bind("tube"), _can_use.bind("tube"))


## Three coughs of steam, then the canister drops out of the tube and rolls.
func _cough() -> void:
	var clock: Node3D = _clock
	_lay_canister()
	var can: Node3D = _things["tube"]
	var rest: Transform3D = can.global_transform
	can.visible = false
	var mouth: Vector3 = clock.to_global(Props.TUBE_MOUTH)
	var show_: Tween = can.create_tween()
	for k: int in 3:
		show_.tween_callback(func() -> void:
			Audio.play_at("air_out", mouth, 0.8 + 0.15 * k, 0.0)
			Vfx.burst("steam", mouth, Color(0.9, 0.85, 0.8, 0.6), 0.5))
		show_.tween_interval(0.7)
	show_.tween_callback(func() -> void:
		can.global_position = mouth
		can.visible = true
		Audio.play_at("thunk", mouth, 1.3, 0.0))
	show_.tween_property(can, "global_position", clock.to_global(Vector3(-1.45, CAN_AT.y, 0.7)), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	show_.tween_callback(func() -> void:
		Audio.play_at("clunk", can.global_position, 1.4, -2.0)
		Vfx.burst("dust", can.global_position, FxPalette.dust(0.4), 0.6))
	show_.tween_property(can, "global_transform", rest, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _call_out() -> void:
	var node: Node3D = _things["tannoy"]
	var horns: Node3D = node.get_node("Horns") as Node3D
	(node.get_node("Bulb") as Node3D).visible = true
	Audio.play_at("an_fun_tannoy" if Audio.has_sound("an_fun_tannoy") else "radio", horns.global_position, 0.8, 3.0)
	var shake: Tween = horns.create_tween()
	for k: int in 12:
		shake.tween_property(horns, "rotation:z", 0.035 if k % 2 == 0 else -0.035, 0.09)
	shake.tween_property(horns, "rotation:z", 0.0, 0.1)


func _can_use(id: String) -> bool:
	match id:
		"tannoy":
			return _did(id) == 1
		"locker":
			return _did(id) == 1
	return _did(id) > 0


func _prompt(id: String) -> String:
	return _use_text("page" if id == "tube" and _did(id) > 1 else id)


func _use_thing(id: String) -> void:
	var first: bool = _did(id) == 1
	_set_did(id, 2)
	match id:
		"tube":
			if first:
				Audio.play_at("pop", (_things[id] as Node3D).global_position, 0.8, -2.0)
				_lay_canister()
			fun.read({"kind": "memo", "header": str(_data("card")["title"]), "title": str(_data("page")["title"]), "body": str(_data("page")["body"])})
		"tannoy":
			var node: Node3D = _things[id]
			(node.get_node("Bulb") as Node3D).visible = false
			Audio.play_at("radio", node.global_position, 0.65, 2.0)
			fun.say(tr(_line("tannoy_answer")))
		"locker":
			var tin: Node3D = (_things[id] as Node3D).get_node("Tin") as Node3D
			tin.visible = false
			var parts: float = float(AnvilFun.data("clock")["parts"])
			GameState.add_currency("parts", BigNum.from_float(parts))
			CoinFlight.fly_parts((_things[id] as Node3D).to_global(Vector3(0.26, 0.4, 0.2)), parts)
			Audio.play_at("coin", tin.global_position, 0.8, -3.0)
			fun.say(tr(_line("locker_look")))
		"menu":
			var m: Dictionary = _menu()
			_state()["menu_read"] = 1
			fun.read({"kind": "sign", "header": str(_data("signs")["menu"]["name"]), "title": str(m["title"]), "body": str(m["body"])})


## The board has a new one after every trip on which the last was read.
func _menu() -> Dictionary:
	var all: Array = AnvilFun.data("clock")["menus"]
	return all[int(_state().get("menu", 0)) % all.size()]


# --- Overtime -------------------------------------------------------------------------------------

func _note_away(i: int) -> void:
	var s: Dictionary = _state()
	if not s.get("away") is Array:
		s["away"] = []
	for v: Variant in s["away"]:
		if int(v) == i:
			return
	(s["away"] as Array).append(i)
	if int(s.get("menu_read", 0)) > 0:
		s["menu_read"] = 0
		s["menu"] = int(s.get("menu", 0)) + 1


static func _stat(key: String) -> int:
	return int(GameState.stats.get(key, 0))


## The next slip counts from here.
func _start_count() -> void:
	var s: Dictionary = _state()
	s["base"] = {"hexes": _stat("hexes_cleaned"), "metres": _stat("distance_m"), "bales": _stat("cubes_cashed")}
	s["own"] = 0
	s["far"] = 0
	s["away"] = []


func _on_hex(_hid: int, at: Vector3, _bonus: BigNum) -> void:
	if fun == null or fun.purpose == null or not _has_card() or fun.lumi() == null:
		return
	if fun.lumi().global_position.distance_to(at) < fun.field().hex_size * OWN_M:
		_state()["own"] = int(_state().get("own", 0)) + 1


## How far from his rocket he has walked (the pad of the base he is at).
func _measure() -> void:
	if not _has_card() or fun.site < 0:
		return
	var away: int = int(fun.lumi().global_position.distance_to(fun.pad(fun.site)))
	if away > int(_state().get("far", 0)):
		_state()["far"] = away


## Late in the game, and he has been about since the last one.
func slip_due(planet_share: float) -> bool:
	var s: Dictionary = _state()
	var rule: Dictionary = _data("slips")
	if s.get("slip") is Dictionary or not s.get("base") is Dictionary or planet_share < float(rule["share"]):
		return false
	if (s.get("away", []) as Array).size() < int(rule["bases"]):
		return false
	return not s.has("slip_at") or float(GameState.stats.get("time_played", 0.0)) - float(s["slip_at"]) >= float(rule["every_s"])


## Written down at once: what he does while it waits counts for the next one.
func make_slip() -> void:
	var s: Dictionary = _state()
	var all: int = maxi(0, _stat("hexes_cleaned") - int(s["base"]["hexes"]))
	var own: int = mini(int(s.get("own", 0)), all)
	s["slip"] = {"n": int(s.get("slips", 0)) + 1, "all": all, "own": own, "crews": all - own, "far": int(s.get("far", 0)),
		"walk": maxi(0, _stat("distance_m") - int(s["base"]["metres"])), "bales": maxi(0, _stat("cubes_cashed") - int(s["base"]["bales"])),
		"bases": (s["away"] as Array).size()}
	s["slips"] = int(s.get("slips", 0)) + 1
	s["slip_at"] = float(GameState.stats.get("time_played", 0.0))
	_start_count()


func slip_text(slip: Dictionary) -> String:
	var d: Dictionary = _data("slip")
	var n: int = int(slip["n"]) - 1
	var facts: Array = d["facts"]
	var fact: Dictionary = facts[n % facts.size()]
	var verdicts: Array = AnvilFun.data("clock")["verdicts"]
	var verdict: String = tr(str(verdicts[n % verdicts.size()]["text"]))
	var out: PackedStringArray = []
	for key: String in ["all", "own", "crews"]:
		out.append(tr(str(d[key]["text"])) % str(int(slip[key])))
	out.append(tr(str(fact["text"])) % str(int(slip[fact["id"]])))
	return "\n".join(out) + "\n\n" + tr(str(d["verdict"]["text"])) % verdict


func _read_slip() -> void:
	var slip: Dictionary = _state()["slip"]
	_state().erase("slip")
	(_clock.get_node("Slip") as Node3D).visible = false
	fun.read({"kind": "receipt", "header": str(_data("card")["title"]), "title": tr(str(_data("slip")["title"])) % str(int(slip["n"])), "body": slip_text(slip)})


# --- Dev ------------------------------------------------------------------------------------------

## Dev: --clock-poses=1 only takes pictures, everything set as it ends up (a drawn frame can take seconds here).
## --clock-real=1 lets the first ten minutes run by themselves (six times as fast) and prints when what came.
func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var check := func(ok: bool, what: String) -> void:
		print("[clock] %s  %s" % ["ok  " if ok else "FAIL", what])
		if not ok:
			bad.append(what)
	for k: int in 80:
		if is_instance_valid(_clock) and fun.free_to_play():
			break
		await _wait(0.5)
	check.call(is_instance_valid(_clock), "a clock stands")
	if not is_instance_valid(_clock):
		return bad
	var had: bool = _has_card()
	print("[clock] card %s stamps %s did %s, %.1f m from Lumi, %.1f m from the pad" % [had, _state().get("stamps", []), _state().get("did", {}),
		_clock.global_position.distance_to(fun.lumi().global_position), _clock.global_position.distance_to(fun.pad(i))])
	if DevHooks.has("clock-poses"):
		await _poses(i, snap)
		return bad
	if i == 0 and not had:
		await _wait(2.5)
		check.call(_lit, "the face is lit from where he lands")
		await snap.call("landing")
	var reach: String = TargetReach.for_world(world, false).reach(_clock.to_global(Vector3(0, 0, 1.6)))
	check.call(reach == "", "he can walk up to it " + reach)
	_stand_at(_clock, 1.7)
	await _wait(1.2)
	await _look(_clock, Vector3(1.9, 1.9, 4.2), Vector3(0, 1.3, 0), "clock", snap)
	if not _has_stamp(i):
		check.call(_press_e(), "E stamps")
		await _wait(1.12)
		await _look(_clock, Vector3(1.5, 1.4, 2.0), Vector3(0.2, 0.9, 0), "hammer", snap)
		for k: int in 20:
			if not _busy:
				break
			await _wait(0.3)
		check.call(_has_stamp(i), "the stamp is on the card")
	await _wait(0.5)
	if not is_instance_valid(_view):
		_press_e()
	check.call(is_instance_valid(_view) and get_tree().paused, "the card is up")
	await snap.call("card")
	if is_instance_valid(_view):
		_view.call("close")
	await _wait(0.5)
	check.call(not get_tree().paused and not is_instance_valid(_view), "and away again")
	if i == 0 and not had and not _is_past():
		if DevHooks.has("clock-real"):
			await _watch(check)
		else:
			await _all_five(check, snap)
	if i == 0:
		check.call(not slip_due(0.4), "no slip before half the planet is clean")
		var before: Dictionary = _state().duplicate(true)
		_state()["away"] = [1, 2]
		_state().erase("slip_at")
		check.call(slip_due(0.6), "a slip after two other bases")
		make_slip()
		(_clock.get_node("Slip") as Node3D).visible = true
		_state()["award"] = 1
		_stand_award()
		_stand_at(_clock, 1.7)
		await _wait(0.6)
		await _look(_clock, Vector3(1.6, 1.7, 4.4), Vector3(0.5, 1.2, 0), "slip_award", snap)
		check.call(_press_e() and (world.get("doc_view") as DocumentView).is_open, "the slip is read")
		await snap.call("slip")
		(world.get("doc_view") as DocumentView).close_doc()
		check.call(not slip_due(0.6), "the next one takes its time")
		GameState.flags[AnvilFun.FLAG]["clock"] = before
	return bad


func _poses(i: int, snap: Callable) -> void:
	_state().merge({"card": 1, "stamps": [0, 1, 2, 3, 13, 9], "award": 1, "told": 1, "away": []}, true)
	for id: String in ["whistle", "tube", "tannoy", "locker", "menu"]:
		_set_did(id, 1)
	for dial: Node3D in _dials(_clock):
		Props.light_face(dial, 1.0)
	_lit = true
	var card: Node3D = _clock.get_node("Card") as Node3D
	card.visible = true
	card.position = Props.CARD_DOWN if i == 0 else Props.POST_CARD
	card.rotation.x = -PI * 0.5
	_stand_at(_clock, 1.7)
	if i == 0:
		(_clock.get_node("Slip") as Node3D).visible = true
		_stand_award()
		_show_done("tube")
		await _look(_clock, Vector3(1.3, 2.0, 5.2), Vector3(0.2, 1.4, 0), "clock", snap)
	else:
		await _look(_clock, Vector3(1.0, 1.7, 3.6), Vector3(0, 1.1, 0), "clock", snap)
	_show_card(i)
	await snap.call("card")
	_view.call("close")
	if i > 0:
		await _look(_clock, Vector3(5.0, 3.6, 11.0), Vector3(0, 1.0, 0), "wide", snap)
		return
	for id: String in ["locker", "menu", "tannoy"]:
		_show_done(id)
		_stand_at(_things[id], 1.6)
		await _look(_things[id], Vector3(1.6, 1.9, 5.4), Vector3(0, 1.3 if id != "tannoy" else 1.9, 0), id, snap)
	_hang_lamps()
	for lamp: Node3D in _lamps:
		(lamp.get_node("Bulb") as Node3D).visible = true
	var light: OmniLight3D = _lamps[2].get_node("Lamp") as OmniLight3D
	light.visible = true
	light.light_energy = 2.2
	await _look(_lamps[1], Vector3(4.0, -2.8, 17.0), Vector3(1.0, 0.5, 0), "hall", snap)


func _wait(s: float) -> Signal:
	return get_tree().create_timer(s, true).timeout


func _press_e() -> bool:
	return (world.get("interactables") as Interactables).try_use(fun.lumi().global_position)


func _stand_at(node: Node3D, off: float) -> void:
	var to: Vector3 = node.to_global(Vector3(0, 0, off))
	fun.lumi().place_on_sphere(fun.field().terrain.ground(to.normalized()), (node.global_position - to).slide(to.normalized()).normalized())


func _look(node: Node3D, from: Vector3, at: Vector3, name_: String, snap: Callable) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var back: Camera3D = get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50.0
	cam.look_at_from_position(node.to_global(from), node.to_global(at), node.global_basis.y)
	cam.make_current()
	await snap.call(name_)
	if is_instance_valid(back):
		back.make_current()
	cam.queue_free()


func _all_five(check: Callable, snap: Callable) -> void:
	for e: Dictionary in AnvilFun.data("clock")["surprises"]:
		var id: String = str(e["id"])
		_state()["t"] = float(e["at"])
		_state()["last"] = -1000.0
		for k: int in 300:
			if _did(id) > 0:
				break
			fun._talk_t = 0.0  # the test does not wait for the pause between two remarks
			await _wait(0.2)
		check.call(_did(id) == 1, id + " came")
		if id == "whistle":
			await _wait(4.0)
			check.call(_lamps.size() >= 3, "%d lamps on the hall" % _lamps.size())
			if _lamps.size() > 1:
				await _look(_lamps[1], Vector3(5, -2.5, 15), Vector3(0, 0, 0), id, snap)
			continue
		await _wait(3.6)
		var node: Node3D = _things[id]
		if id == "tube":
			fun.lumi().place_on_sphere(fun.field().terrain.ground(node.to_global(Vector3(-0.6, 0, 0.6)).normalized()), fun.lumi().global_basis.z * -1.0)
		else:
			_stand_at(node, 1.5)
			var why: String = TargetReach.for_world(world, false).reach(node.to_global(Vector3(0, 0, 1.5)))
			check.call(why == "", "%s can be walked up to %s" % [id, why])
		await _wait(0.6)
		await _look(node, Vector3(1.2, 1.8, 4.6), Vector3(0, 0.9, 0), id, snap)
		var hit: Dictionary = (world.get("interactables") as Interactables).nearest(fun.lumi().global_position)
		var what: String = "nothing" if hit.is_empty() else "%s, low %s" % [(hit["node"] as Node).get_path(), hit.get("low", false)]
		if id == "tube":
			var off: Array = []
			for k: int in 8:
				var side: Vector3 = node.global_position + node.global_basis.orthonormalized() * Vector3(0, 0, 0.7).rotated(Vector3.UP, TAU * k / 8.0)
				if (world.get("interactables") as Interactables).nearest(fun.field().terrain.ground(side.normalized())).get("node") != node:
					off.append(k)
			check.call(off.is_empty(), "the canister has E from every side %s" % [off])
			check.call((world.get("interactables") as Interactables).nearest(_clock.to_global(Vector3(0, 0, 1.5))).get("node") != node, "the clock keeps E in front of it")
		check.call(_press_e() and _did(id) == 2, "%s answers E (%.2f m away; E goes to %s)" % [id, fun.lumi().global_position.distance_to(node.global_position), what])
		await _wait(0.3)
		var paper: DocumentView = world.get("doc_view") as DocumentView
		if paper.is_open:
			await snap.call(id + "_paper")
			paper.close_doc()


func _watch(check: Callable) -> void:
	Engine.time_scale = 6.0
	var seen: Dictionary = {}
	var from: float = float(GameState.stats.get("time_played", 0.0))
	while seen.size() < 5 and float(GameState.stats["time_played"]) - from < 900.0:
		await _wait(0.4)
		for e: Dictionary in AnvilFun.data("clock")["surprises"]:
			if _did(str(e["id"])) > 0 and not seen.has(e["id"]):
				seen[e["id"]] = float(GameState.stats["time_played"]) - from
				print("[clock] %s after %.0f s" % [e["id"], seen[e["id"]]])
	Engine.time_scale = 1.0
	check.call(seen.size() == 5 and float(seen["menu"]) < 600.0, "all five within ten minutes: %s" % seen)
