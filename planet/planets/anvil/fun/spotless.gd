extends FunPart
## A base whose land is all clean closes properly, once: the works' whistle blows, what still turns
## runs down for a moment, the near crew downs tools and gathers, a row of lamps comes on along the
## pad, and a cast-iron plaque with the base's name is unveiled. About 20 s, and Lumi can walk about
## all the while. Lamps, whistle and plaque stay.
##
## A base finished while Lumi was elsewhere closes on his next visit. The planet's own moment at 100%
## (finish_scene.gd) goes first: after that the last plaques simply stand there.
## Saved: {done: {"<site>": 1}, places: {"<site>": [x, y, z]}}. A quit in the middle plays it again. Texts: data/.../fun/spotless.json.

const Props := preload("res://planet/planets/anvil/fun/events_props.gd")
const POST_M: float = 2.4  # the whistle, beside the plaque

var _site: int = -1
var _due_s: float = 0.0     # how long it has been calm since it fell due
var _closing: bool = false
var _set: Node3D            # plaque, whistle and lamps of this base
var _lamps: Array[ShaderMaterial] = []
var _light: OmniLight3D
var _building: bool = false
var _crew: Array[Dictionary] = []


static func looks() -> Dictionary:
	var hidden := Node3D.new()
	hidden.add_child(Props.plaque("Coilworks", _line_of(1)))
	hidden.add_child(Props.sheet())
	(hidden.get_child(1) as Node3D).position = Vector3(0, 0.8, 0)
	var lamp: Node3D = Props.bollard(0)
	Props.lit(lamp.get_child(0) as MeshInstance3D).set_shader_parameter("energy", 1.3)
	return {"plaque": Props.plaque("Coilworks", _line_of(1)), "covered": hidden, "whistle": Props.whistle_post(), "lamp": lamp}


static func _cfg() -> Dictionary:
	return AnvilFun.data("spotless")


static func _line_of(i: int) -> String:
	return str(((_cfg()["plaques"] as Dictionary).get(str(i), {}) as Dictionary).get("line", ""))


func _done() -> Dictionary:
	var s: Dictionary = AnvilFun.state("spotless")
	if not s.get("done") is Dictionary:
		s["done"] = {}
	return s["done"]


func is_done(i: int) -> bool:
	return _done().has(str(i))


## The base is closing, or is about to: no small event starts now (events.gd).
func busy() -> bool:
	return _closing or _due()


func _due() -> bool:
	return _site >= 0 and not is_done(_site) and fun.awake(_site) and fun.share(_site) >= 1.0


func on_arrive(i: int) -> void:
	_site = i
	_due_s = 0.0
	if is_done(i):
		_stand_there(i)


func on_leave(_i: int) -> void:
	_send_crew_back()
	_site = -1
	_closing = false
	_set = null
	_lamps.clear()
	_light = null


func tick(dt: float) -> void:
	if _closing or _building or not _due():
		_due_s = 0.0
		return
	if fun.purpose.sm.planet_fraction() >= 1.0:
		if _planet_moment_over():
			_done()[str(_site)] = 1
			_stand_there(_site)
		return
	var events: Node = fun.parts.get("events")
	if not fun.may_talk() or (events != null and events.get("unit") != null) or fun.landmark(_site).is_empty():
		_due_s = 0.0
		return
	_due_s += dt
	if _due_s >= float(_cfg()["calm_s"]):
		_close(_site)


## The film at 100% and the words after it have been given. An old save that saw them long ago too.
func _planet_moment_over() -> bool:
	var director: HomewardDirector = HomewardDirector.of(world)
	if director == null or Homeward.ends_here():
		return true
	return Homeward.beat_done("anvil_restored") and not bool(director.get("_busy")) and int(director.get("_finishing")) < 0


# --- What stands there ---------------------------------------------------------------------------

func _stand_there(i: int) -> void:
	if await _build(i, false):
		_light_up(1.0)


## Plaque, whistle and lamps. covered: before the unveiling. False when there was no room.
func _build(i: int, covered: bool) -> bool:
	if _set != null or _building:
		return _set != null
	_building = true
	var at: Vector3 = await _place(i)
	_building = false
	if _site != i or at == Vector3.ZERO:
		return false
	var events: Node = fun.parts["events"]
	fun.make_room(at)
	_set = Node3D.new()
	_set.name = "Plaque"
	keep(_set, AnvilFun.stand(at, fun.pad(i)))
	var stone: Node3D = Props.plaque(tr(HubPlan.hub_name("anvil", i)), tr(_line_of(i)))
	stone.name = "Stone"
	_set.add_child(stone)
	var body: StaticBody3D = PropColliders.body(_set)
	PropColliders.add_box(body, _set.global_transform * Transform3D(Basis(), Vector3(0, 0.7, 0)), Vector3(1.4, 1.4, 0.7))
	var post: Node3D = Props.whistle_post()
	post.name = "Whistle"
	_set.add_child(post)
	post.global_position = events.call("ground_at", _set.global_transform * Vector3(POST_M, 0, -0.4))
	PropColliders.add_cyl_at(body, Transform3D(_set.global_basis, post.global_position + _set.global_basis.y), 0.2, 2.0)
	if covered:
		var sheet: MeshInstance3D = Props.sheet()
		_set.add_child(sheet)
		sheet.position = Vector3(0, 0.8, 0)
	await get_tree().process_frame
	if _site != i:
		return false
	_lamp_row(i, body)
	on_use(stone, 2.0, func() -> String: return tr(str(_cfg()["prompt"])), func() -> void:
		fun.read({"kind": "sign", "header": str(_cfg()["header"]), "title": HubPlan.hub_name("anvil", i), "body": _line_of(i)}),
		func() -> bool: return _set.get_node_or_null("Sheet") == null)
	return true


## Where the plaque stands: open ground at the pad's edge, kept for every later visit. Only a base
## with no room there gets it further out on its land.
func _place(i: int) -> Vector3:
	var kept: Dictionary = AnvilFun.state("spotless")
	if not kept.get("places") is Dictionary:
		kept["places"] = {}
	var events: Node = fun.parts["events"]
	var was: Variant = (kept["places"] as Dictionary).get(str(i))
	if was is Array:
		return events.call("ground_at", Vector3(was[0], was[1], was[2]))
	var pad: Vector3 = fun.pad(i)
	var u: Vector3 = pad.normalized()
	var reach: TargetReach = TargetReach.for_world(world, true)
	var anchors: PackedVector3Array = events.call("_anchor_points")
	var at := Vector3.ZERO
	var r: float = float(_cfg()["near_m"])
	while r <= float(_cfg()["far_m"]) and at == Vector3.ZERO:
		for k: int in 24:
			var p: Vector3 = events.call("ground_at", pad + SphereGrid.frame(u).z.rotated(u, k * TAU / 24.0) * r)
			var clear: bool = events.call("is_open", p, 1.5, reach)
			for other: Vector3 in anchors:
				clear = clear and other.distance_to(p) > 5.0
			if not clear:
				continue
			await get_tree().process_frame  # a reach test a frame
			if _site != i:
				return Vector3.ZERO
			if reach.reach(p) == "":
				at = p
				break
		r += 2.0
	if at == Vector3.ZERO:
		var spot: Dictionary = await fun.find_spot(i, "spotless", {"near": float(_cfg()["near_m"]), "far": 60.0})
		if _site != i or spot.is_empty():
			return Vector3.ZERO
		at = events.call("ground_at", spot["pos"])
	kept["places"][str(i)] = [at.x, at.y, at.z]
	return at


## Low lamps along the pad's edge, from the plaque's side outward; where something stands, the row
## leaves a gap and goes on behind it.
func _lamp_row(i: int, body: StaticBody3D) -> void:
	_lamps.clear()
	var pad: Vector3 = fun.pad(i)
	var u: Vector3 = pad.normalized()
	var way: Vector3 = (_set.global_position - pad).slide(u).normalized()
	var events: Node = fun.parts["events"]
	var reach: TargetReach = TargetReach.for_world(world, true)
	var anchors: PackedVector3Array = events.call("_anchor_points")
	var found: Array = []  # [angle, point]
	for r: float in _cfg()["lamp_m"]:
		var turn: float = float(_cfg()["lamp_gap_m"]) / r
		for k: int in int(TAU / turn):
			if found.size() >= int(_cfg()["lamps"]):
				break
			@warning_ignore("integer_division")
			var a: float = ((k + 1) / 2) * turn * (1.0 if k % 2 else -1.0)
			var p: Vector3 = events.call("ground_at", pad + way.rotated(u, a) * r)
			var clear: bool = p.distance_to(_set.global_position) > 1.6 and events.call("is_open", p, 0.3, reach)
			for other: Vector3 in anchors:
				clear = clear and other.distance_to(p) > 1.7
			for other: Array in found:
				clear = clear and p.distance_to(other[1]) > float(_cfg()["lamp_gap_m"]) * 0.8
			if clear:
				found.append([a, p])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k: int in found.size():
		var p: Vector3 = found[k][1]
		var lamp: Node3D = Props.bollard(k)
		_set.add_child(lamp)
		lamp.global_transform = AnvilFun.stand(p, pad)
		PropColliders.add_cyl_at(body, Transform3D(lamp.global_basis, p + p.normalized() * 0.5), 0.12, 1.0)
		_lamps.append(Props.lit(lamp.get_child(0) as MeshInstance3D))
	_light = Props.lamp(Vector3(0, 2.1, 1.6), Color(1.0, 0.76, 0.44), 0.0, 7.0)
	_set.add_child(_light)


func _light_up(k: float) -> void:
	for m: ShaderMaterial in _lamps:
		m.set_shader_parameter("energy", 1.3 * k)
	if _light != null:
		_light.light_energy = 1.2 * k


# --- The closing ---------------------------------------------------------------------------------

func _close(i: int) -> void:
	_closing = true
	if not await _build(i, true):
		_closing = false
		if _site == i:  # nowhere to put it: nothing to wait for
			_done()[str(i)] = 1
		return
	print("[fun] %s closes" % HubPlan.hub_name("anvil", i))
	var t: Tween = _set.create_tween()  # goes with the base when he flies off
	t.tween_callback(_blow.bind(0.0))
	t.tween_callback(func() -> void: fun.say(tr(str(_cfg()["say"])) % tr(HubPlan.hub_name("anvil", i))))
	t.tween_interval(1.7)
	t.tween_callback(_blow.bind(-2.0))
	t.tween_callback(_gather)
	t.tween_callback(_run_down.bind(i))
	t.tween_interval(2.2)
	for k: int in _lamps.size():
		t.tween_callback(_lamp_on.bind(k))
		t.tween_interval(0.65)
	t.tween_interval(maxf(0.3, float(_cfg()["crew_s"]) - 2.4 - 0.65 * _lamps.size()))
	t.tween_callback(_unveil)
	t.tween_interval(3.4)
	t.tween_callback(_blow.bind(3.0))
	t.tween_interval(3.0)
	t.tween_callback(func() -> void:
		_done()[str(i)] = 1
		_closing = false
		_crew.clear())
	t.tween_interval(2.0)
	t.tween_callback(_word_after)


func _word_after() -> void:
	for k: int in 20:
		fun.set("_talk_t", 0.0)  # it belongs to the closing: no pause between remarks
		if _set == null or fun.chat(_cfg()["after"]):
			return
		await get_tree().create_timer(0.5, false).timeout


func _blow(steps: float) -> void:
	if _set == null:
		return
	var from: Vector3 = (_set.get_node("Whistle") as Node3D).global_position + _set.global_basis.y * 2.3
	var own: bool = Audio.has_sound("an_fun_works_whistle")
	Audio.play_at("an_fun_works_whistle" if own else "steam", from, pow(2.0, steps / 12.0) * (1.0 if own else 0.6), -1.0, 0.0, "", 40.0)
	Vfx.burst("steam", from, Color(1, 1, 1, 0.6), 1.1)


## What turns runs down, stands a moment and picks up again; the landmark lets off its last steam.
func _run_down(i: int) -> void:
	if not still_here(i):
		return
	var mark: Dictionary = fun.landmark(i)
	if mark.is_empty():
		return  # the closing continues without steam from a missing landmark
	Vfx.burst("steam", mark["top"], Color(1, 1, 1, 0.5), 2.0)
	for n: Node in fun.purpose.sm.prefab(i).find_children("*", "Node3D", true, false):
		var rotor: AnvilRotor = n as AnvilRotor
		if rotor == null:
			continue
		var full: float = rotor.speed
		var t: Tween = rotor.create_tween()
		t.tween_property(rotor, "speed", 0.0, 4.0).set_trans(Tween.TRANS_SINE)
		t.tween_interval(6.0)
		t.tween_property(rotor, "speed", full, 4.0).set_trans(Tween.TRANS_SINE)


## The near robots roll up in a half circle before the plaque and lift their tools: the crew's own
## "hello" (sphere_crew.gd _hello), begun early so that the drive fits in. Then they work on.
func _gather() -> void:
	var crew: SphereCrew = fun.crew()
	if crew == null or _set == null:
		return
	var near: Array[Dictionary] = []
	for u: Dictionary in crew.near_units():
		var bot: SphereBot = u["bot"]
		if bot != null and str(u["role"]) != "skim" and (u["carry"] as Array).is_empty() and str(u["mode"]) in ["idle", "go", "work"] \
				and bot.global_position.distance_to(_set.global_position) < float(_cfg()["crew_m"]):
			near.append(u)
	if DevHooks.get_s("fun-play", "") == "spotless":
		print("[fun]       crew: ", crew.near_units().map(func(u: Dictionary) -> String: return "%s %s %.0f m" % [u["type"], u["mode"],
			(u["bot"] as Node3D).global_position.distance_to(_set.global_position) if u["bot"] != null else -1.0]))
	var to_it: Callable = func(u: Dictionary) -> float: return (u["bot"] as Node3D).global_position.distance_squared_to(_set.global_position)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return to_it.call(a) < to_it.call(b))
	_crew = near.slice(0, int(_cfg()["crew_most"]))
	for k: int in _crew.size():
		var a: float = (k - (_crew.size() - 1) * 0.5) * 0.42
		var to: Vector3 = _set.global_transform * (Vector3(sin(a), 0, cos(a)) * 5.0)
		crew.greet(_crew[k])
		_crew[k]["work_t"] = 3.4 - float(_cfg()["crew_s"])
		(_crew[k]["bot"] as SphereBot).go_to_point(crew.surface.ground(crew._free_spot(to.normalized())))


func _send_crew_back() -> void:
	for u: Dictionary in _crew:
		if str(u["mode"]) == "hello":
			u["work_t"] = SphereCrew.HELLO_S
	_crew.clear()


func _lamp_on(k: int) -> void:
	var m: ShaderMaterial = _lamps[k]
	create_tween().tween_method(func(e: float) -> void: m.set_shader_parameter("energy", e), 0.0, 1.3, 0.5)
	Audio.play_at("an_fun_lamp" if Audio.has_sound("an_fun_lamp") else "tick", _set.global_position, 0.9 + 0.05 * k, -8.0)


func _unveil() -> void:
	var sheet: Node3D = _set.get_node("Sheet")
	Audio.play_at("an_fun_sheet" if Audio.has_sound("an_fun_sheet") else "whoosh", sheet.global_position, 0.8, -8.0)
	var t: Tween = sheet.create_tween()
	t.tween_property(sheet, "position", Vector3(0, 0.95, -0.5), 0.5).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(sheet, "rotation:x", -0.5, 0.5)
	t.tween_property(sheet, "position", Vector3(0, 0.02, -0.95), 0.55).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(sheet, "scale", Vector3(1.0, 0.18, 1.1), 0.55)
	t.parallel().tween_property(sheet, "rotation:x", 0.0, 0.5)
	t.tween_interval(6.0)
	t.tween_property(sheet, "scale", Vector3(0.9, 0.01, 0.9), 1.5)
	t.tween_callback(sheet.queue_free)
	_set.create_tween().tween_property(_light, "light_energy", 1.2, 1.0)


# --- Dev -----------------------------------------------------------------------------------------

func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	if fun.share(i) < 1.0:
		return ["the land is not clean (%.4f): run with --fun-clean=1.0" % fun.share(i)] as Array[String]
	var back: bool = is_done(i)
	if DisplayServer.get_name() != "headless":  # drawn without a graphics card: a frame takes seconds
		Engine.max_physics_steps_per_frame = 24
		if not back:
			_close(i)  # without the calm before it, which would take a quarter of an hour
	var began: int = Time.get_ticks_msec()
	var most_crew: int = 0
	for k: int in 480:
		if _closing or back:
			break
		await get_tree().create_timer(0.25).timeout
	if back:
		await get_tree().create_timer(2.0).timeout
	elif not _closing:
		return ["it never closed: due %s, calm %.1f, talk gap %.0f, free %s, bar %s, event %s, planet %.3f, landmark %s, done %s" % [_due(), _due_s,
			fun.get("_talk_t"), fun.free_to_play(), Subtitles.current != null and Subtitles.current.story_toast_ready() and not Subtitles.chat_up,
			fun.parts["events"].get("unit"), fun.purpose.sm.planet_fraction(), not fun.landmark(i).is_empty(), is_done(i)]] as Array[String]
	if not back:
		fun.parts["events"].call("dev_crew")  # now: robots with nothing left to clean roll off to other land
	var start_ms: int = Time.get_ticks_msec()
	var first_tick: int = Engine.get_physics_frames()
	var shots: Array[float] = [8.8, 12.6]  # crew and lamps; then the plaque bare
	for k: int in 200:
		if not _closing:
			break
		var now_s: float = (Engine.get_physics_frames() - first_tick) / float(Engine.physics_ticks_per_second)
		if _set != null and k == 5:
			fun.lumi().place_on_sphere(_set.global_transform * Vector3(-1.2, 0, 2.6), -_set.global_basis.z)
		most_crew = maxi(most_crew, _crew.filter(func(u: Dictionary) -> bool:
			return u["bot"] != null and (u["bot"] as Node3D).global_position.distance_to(_set.global_position) < 8.0).size())
		if _set != null and not shots.is_empty() and now_s > shots[0]:
			await _shoot(snap, "closing_%d" % int(shots.pop_front()), Vector3(6.5, 3.4, 9.5), Vector3(0.2, 0.7, 1.0))
		await get_tree().create_timer(0.25).timeout
	print("[fun]       the plaque is %.0f m from the pad" % _set.global_position.distance_to(fun.pad(i)) if _set != null else "[fun]       no plaque")
	print("[fun]       closing took %.0f s after a wait of %.0f s; %d robots near at best; %d lamps; back after a load: %s" % [
		(Time.get_ticks_msec() - start_ms) / 1000.0, (start_ms - began) / 1000.0, most_crew, _lamps.size(), back])
	if not is_done(i) or _set == null:
		return ["no plaque stands"] as Array[String]
	if _lamps.size() < 3:
		bad.append("only %d lamps found room" % _lamps.size())
	fun.lumi().place_on_sphere(_set.global_transform * Vector3(-0.3, 0, 1.5), -_set.global_basis.z)
	await get_tree().create_timer(9.0).timeout
	await _shoot(snap, "plaque", Vector3(0.7, 1.7, 2.6), Vector3(0, 1.1, 0))
	await _shoot(snap, "plaque_far", Vector3(5.0, 3.0, 8.0), Vector3(0, 0.6, 0))
	(world.get("interactables") as Interactables).try_use(fun.lumi().global_position)
	var paper: DocumentView = world.get("doc_view") as DocumentView
	if not paper.is_open:
		bad.append("the plaque can't be read")
	else:
		paper.close_doc()
		(world.get("orbit") as Node).call("on_modal_closed")
	return bad


func _shoot(snap: Callable, nm: String, eye: Vector3, look: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	cam.fov = 48.0
	add_child(cam)
	var before: Camera3D = get_viewport().get_camera_3d()
	cam.look_at_from_position(_set.global_transform * eye, _set.global_transform * look, _set.global_basis.y)
	cam.make_current()
	await snap.call(nm)
	if is_instance_valid(before):
		before.make_current()
	cam.queue_free()
