extends "res://planet/planets/rime/jobs/rime_job.gd"
## Glasshouse Ridge: the keeper's five beds. Five seedlings lie in the keeper's coat, five wooden beds
## stand before the long glasshouse, each with something you can see (a dripping gutter, a draught, a
## lamp, deep soil, a warm pipe), and the diary on the bench only tells what each plant liked or could not
## stand. Lumi carries one at a time and works out who goes where. A plant in the wrong bed hangs its head
## and can be lifted out; the right one perks up and stays. With all five in, the beds grow full.
## State: read, hand (plant or -1), where [bed of plant k or -1], wrong (count), told [plants WREN helped with].
## Done is counted per plant. Rules: beds_rules.gd. Models: beds_build.gd, beds_plants.gd.

const Rules := preload("res://planet/planets/rime/jobs/beds_rules.gd")
const Build := preload("res://planet/planets/rime/jobs/beds_build.gd")
const Plants := preload("res://planet/planets/rime/jobs/beds_plants.gd")
const REACH_M: float = 1.7
const CARRY := Vector3(0, 1.12, 0)
const SEE_M: float = 60.0
const AWAY_M: float = 45.0  # farther off than this a plant in hand is back in the coat
const GROWN_SMALL: float = 1.3

var _root: Node3D
var _coat: Node3D
var _bench: Node3D
var _beds: Array[Node3D] = []
var _looks: Array[MeshInstance3D] = []
var _moves: Dictionary = {}
var _sign_snow: MeshInstance3D
var _right: Array = []
var _wait: float = 0.0
var _near: bool = false


func plan() -> Array:
	var out: Array = []
	for k: int in 5:
		var p: Vector3 = _front_of(k)
		out.append([p.x, p.y, p.z, -1])
	return out


func _front_of(bed: int) -> Vector3:
	return base_point(Build.BED_X[bed], Build.BED_Z + Build.SIZE.y * 0.5 + 0.4)


func lay_out() -> void:
	Rules.mend(state(), 5)
	_right = Rules.ways(step["plants"])[0]
	_root = Node3D.new()
	_root.name = "Beds"
	add_child(_root)
	_root.global_transform = base().global_transform.orthonormalized()
	for x: float in [-1.0, 2.4, 5.8, 9.2]:
		make_room(base_point(x, -13.8), 3.2)
	make_room(base_point(Build.COAT.x, Build.COAT.z), 2.6)
	make_room(base_point(Build.BENCH.x, Build.BENCH.z), 2.8)
	_moves = Build.row(base(), _root)
	Build.lamp_light(_root)
	if not await _base_frame():
		return
	_coat = _corner("CoatSpot", Build.COAT, deg_to_rad(-20.0))
	Build.coat(_coat)
	_bench = _corner("BenchSpot", Build.BENCH, deg_to_rad(-52.0))
	Build.bench(_bench)
	var sign_: Node3D = _corner("SignSpot", Build.SIGN, deg_to_rad(14.0))
	_sign_snow = Build.sign_board(sign_, PackedStringArray((step["sign"]["lines"] as Array).map(func(t: String) -> String: return tr(t))))
	if not await _base_frame():
		return
	usable(_bench, REACH_M, str(step["diary"]["prompt"]), _read, func() -> bool: return due() or all_done())
	usable(_coat, REACH_M, _coat_words, _use_coat, func() -> bool: return due() and not all_done() and _coat_words() != "")
	for b: int in 5:
		var at := Node3D.new()
		at.name = "Bed%d" % b
		_root.add_child(at)
		at.global_position = _front_of(b)
		_beds.append(at)
		usable(at, REACH_M, _bed_words.bind(b), _use_bed.bind(b), func() -> bool: return due() and _bed_words(b) != "")
	_dress()
	if DevHooks.has("beds-check"):
		var spots_: Dictionary = {"bench": _bench.global_position, "coat": _coat.global_position}
		for b: int in 5:
			spots_["bed %d" % b] = _beds[b].global_position
		await (load("res://planet/planets/rime/jobs/beds_check.gd") as GDScript).call("run", self, spots_)


## A place of the keeper's corner, on the snow, turned by yaw.
func _corner(called: String, at: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.name = called
	_root.add_child(n)
	n.position = Vector3(at.x, base().ground_y(at.x, at.z), at.z)
	n.rotation.y = yaw
	return n


func _exit_tree() -> void:
	for mi: MeshInstance3D in _looks:  # one of them may be on Lumi's head
		if is_instance_valid(mi):
			mi.queue_free()
	_looks.clear()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _beds.size() < 5 or lumi() == null:
		return
	_wait = 0.5
	var far: float = lumi().global_position.distance_to(_beds[2].global_position)
	if (far < SEE_M) != _near:
		_near = far < SEE_M
		for key: String in ["drops", "flakes", "steam"]:
			(_moves[key] as CPUParticles3D).emitting = _near
	if far > AWAY_M and int(state()["hand"]) >= 0:
		state()["hand"] = -1
		_dress()


# --- Looks -----------------------------------------------------------------------------------------------

func _bed_of(k: int) -> int:
	return int(_right[k]) if done(k) else int(state()["where"][k])


## Every plant where the state has it.
func _dress() -> void:
	for mi: MeshInstance3D in _looks:
		if is_instance_valid(mi):
			mi.queue_free()
	_looks.clear()
	for k: int in 5:
		_looks.append(null)
		_place(k)
	_sign_snow.visible = not all_done()


## Plant k stands (again) in the coat, on Lumi's head or in its bed. Returns it.
func _place(k: int) -> MeshInstance3D:
	if is_instance_valid(_looks[k]):
		_looks[k].queue_free()
	var bed: int = _bed_of(k)
	var held: bool = bed < 0 and int(state()["hand"]) == k
	var mi: MeshInstance3D = Plants.instance(k, "grown" if all_done() else "seedling" if bed >= 0 else "pot")
	_looks[k] = mi
	if held:
		lumi().add_child(mi)
		mi.position = CARRY
	elif bed < 0:
		_coat.add_child(mi)
		mi.position = Build.nest(k)
		mi.rotation = Vector3([0.12, -0.05, -0.1, 0.05, 0.1][k], k * 1.3 if k != 2 else 0.0, [0.1, 0.04, 0.08, -0.06, -0.12][k])
	else:
		_root.add_child(mi)
		mi.position = Build.top_of(bed)
		if not all_done():
			mi.scale = Vector3.ONE * (GROWN_SMALL if done(k) else 1.0)
			_bend(0.0 if done(k) else 1.0, mi)
	return mi


func _bend(amount: float, mi: MeshInstance3D) -> void:
	mi.set_instance_shader_parameter("droop", amount)


## After a moment the plant says what it thinks of its new bed.
func _answer(k: int, right: bool) -> void:
	var mi: MeshInstance3D = _place(k)
	_bend(0.0, mi)
	mi.scale = Vector3.ONE * 0.8
	var t: Tween = mi.create_tween()
	t.tween_property(mi, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.5)
	if right:
		t.tween_callback(sound.bind("ri_beds_perk", "sparkle", 0.9, -9.0))
		t.tween_property(mi, "scale", Vector3.ONE * GROWN_SMALL, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		t.tween_callback(sound.bind("ri_beds_droop", "squeak", 0.55, -14.0))
		t.tween_method(_bend.bind(mi), 0.0, 1.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The end: bed after bed fills up, in three pushes, then the snow slides off the keeper's sign.
func _fill() -> void:
	for k: int in 5:
		var small: MeshInstance3D = _looks[k]
		var bed: int = int(_right[k])
		var big: MeshInstance3D = Plants.instance(k, "grown")
		_root.add_child(big)
		big.position = Build.top_of(bed)
		big.visible = false
		_looks[k] = big
		var t: Tween = big.create_tween()
		t.tween_interval(1.8 + bed * 0.55)
		t.tween_property(small, "scale", Vector3.ONE * 1.6, 0.7).set_trans(Tween.TRANS_SINE)
		t.tween_callback(func() -> void:
			small.queue_free()
			big.scale = Vector3.ONE * 0.35
			big.visible = true
			sound("ri_beds_grow", "sweep", 0.8 + bed * 0.06, -12.0))
		t.tween_property(big, "scale", Vector3.ONE * 0.66, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.35)
		t.tween_property(big, "scale", Vector3.ONE, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var s: Tween = _sign_snow.create_tween()
	s.tween_interval(6.4)
	s.tween_callback(sound.bind("ri_beds_snow", "crunch", 0.8, -10.0))
	s.tween_property(_sign_snow, "position", Vector3(0, -1.15, 0.22), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	s.parallel().tween_property(_sign_snow, "scale", Vector3(1.0, 0.5, 1.5), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	s.tween_callback(_wren.bind(str(step["wren"]["lines"][1])))
	s.tween_property(_sign_snow, "scale", Vector3(1.0, 0.02, 1.5), 4.0)
	s.tween_callback(_sign_snow.hide)


func _wren(text: String) -> void:
	var radio: Wren = world.get("wren") as Wren
	if radio != null:
		radio.speak(tr(text), radio.stage())


# --- E ------------------------------------------------------------------------------------------------------

func _read() -> void:
	var d: Dictionary = step["diary"]
	read(tr(str(d["header"])), tr(str(d["title"])), tr(str(d["body"])))
	if not bool(state()["read"]) and not all_done():
		state()["read"] = true
		_wren(str(step["wren"]["lines"][0]))


func _coat_words() -> String:
	var s: Dictionary = state()
	var hand: int = int(s["hand"])
	var next: int = Rules.next_in_coat(s, hand)
	if next >= 0:
		return tr(str(step["plants"][next]["prompt" if hand < 0 else "label"]))
	return tr(str(step["coat"]["prompt"])) if hand >= 0 else ""


func _use_coat() -> void:
	var s: Dictionary = state()
	var hand: int = int(s["hand"])
	s["hand"] = Rules.next_in_coat(s, hand)
	sound("ri_beds_pot", "clink", 0.8, -9.0)
	for k: int in [hand, int(s["hand"])]:
		if k >= 0:
			_place(k)


func _bed_words(bed: int) -> String:
	var s: Dictionary = state()
	var here: int = Rules.in_bed(s, bed)
	if here >= 0 and done(here):
		return ""
	if int(s["hand"]) < 0:
		return tr(str(step["lift"]["prompt"])) if here >= 0 else ""
	return tr(str(step["swap"]["prompt"] if here >= 0 else step["beds"][bed]["prompt"]))


func _use_bed(bed: int) -> void:
	if _bed_words(bed) == "":
		return
	var s: Dictionary = state()
	var here: int = Rules.in_bed(s, bed)
	var k: int = int(s["hand"])
	if k < 0:
		s["where"][here] = -1
		s["hand"] = here
		sound("ri_beds_lift", "pop", 0.8, -9.0)
		_place(here)
		return
	var right: bool = Rules.plant(s, bed, _right)
	sound("ri_beds_plant", "dig", 1.1, -8.0)
	if here >= 0:
		_place(here)
	if right:
		_answer(k, true)
		EventBus.toast.emit(tr(str(step["plants"][k]["done"])), "info")
		finish(k)
		if all_done():
			_fill()
		return
	_answer(k, false)
	var both: Dictionary = step["shared"]
	var why: String = str(both["text"]) if k == int(both["plant"]) and bed == int(both["bed"]) else str(step["beds"][bed]["text"])
	EventBus.toast.emit(tr(why), "info")
	if Rules.hint_due(s, k):
		(s["told"] as Array).append(k)
		_wren(str(step["plants"][k]["hint"]))


# --- The card and the test player ------------------------------------------------------------------------------

func focus() -> Dictionary:
	if all_done() or _beds.size() < 5:
		return {}
	var s: Dictionary = state()
	if not bool(s["read"]):
		return {"pos": _bench.global_position, "text": tr(str(step["diary"]["text"]))}
	var hand: int = int(s["hand"])
	if hand >= 0:
		# Before the row, never at a bed, until WREN has helped with this plant.
		var told: bool = (s["told"] as Array).has(hand)
		if DevHooks.has("beds-keys"):
			return {"pos": _beds[_dev_bed(hand)].global_position, "text": says(str(step["plants"][hand]["text"]))}
		return {"pos": _beds[int(_right[hand])].global_position if told else base_point(Build.BED_X[2], -13.0), "text": says(str(step["plants"][hand]["text"]))}
	if Rules.next_in_coat(s, -1) >= 0:
		return {"pos": _coat.global_position, "text": says(str(step["coat"]["text"]))}
	for k: int in 5:
		if not done(k) and _bed_of(k) >= 0:
			return {"pos": _beds[_bed_of(k)].global_position, "text": says(str(step["lift"]["text"]))}
	return {}


## Dev, --beds-keys: the first three plants go into a wrong bed (drooping, hint, lifting out, swapping).
func _dev_bed(hand: int) -> int:
	var wrong: int = (int(_right[hand]) + 1) % 5
	var here: int = Rules.in_bed(state(), wrong)
	return wrong if int(state()["wrong"]) < 3 and (here < 0 or not done(here)) else int(_right[hand])


## Dev: with --beds-keys it presses the real E there instead of calling what E does.
func use_focus() -> void:
	if DevHooks.has("beds-keys") and not on_stage():
		for down: bool in [true, false]:
			var e := InputEventAction.new()
			e.action = "interact"
			e.pressed = down
			Input.parse_input_event(e)
			await get_tree().physics_frame
			await get_tree().physics_frame
		print("[beds] ", JSON.stringify(state()))
		return
	var s: Dictionary = state()
	if not bool(s["read"]):
		_read()
	elif int(s["hand"]) >= 0:
		_use_bed(int(_right[int(s["hand"])]))
	elif Rules.next_in_coat(s, -1) >= 0:
		_use_coat()
	else:
		for k: int in 5:
			if not done(k) and _bed_of(k) >= 0:
				_use_bed(_bed_of(k))
				return


# --- Pictures --------------------------------------------------------------------------------------------------------

func _shot(called: String, eye: Vector3, look: Vector3, set_: Callable = Callable(), night: bool = false, wait: float = 0.8) -> Dictionary:
	var out: Dictionary = {"name": called, "eye": base().to_global(eye), "look": base().to_global(look), "night": night, "wait": wait}
	if set_.is_valid():
		out["set"] = set_
	return out


func _pose(where: Array, hand: int, at: Vector3) -> void:
	state()["where"] = where
	state()["hand"] = hand
	lumi().global_transform = stand(base_point(at.x, at.z), pad())
	_near = false
	_dress()


func _all_in() -> void:
	(state()["done"] as Array).assign(range(5))
	_pose([-1, -1, -1, -1, -1], -1, Vector3(6.0, 0, -12.6))
	_sign_snow.hide()


func stage_shots() -> Array:
	return [
		_shot("start", Vector3(5.4, 4.4, -5.4), Vector3(5.2, 0.7, -15.2), _pose.bind([-1, -1, -1, -1, -1], -1, Vector3(5.6, 0, -12.4))),
		_shot("coat", Vector3(11.0, 2.2, -12.0), Vector3(11.4, 0.3, -14.8), _pose.bind([-1, -1, -1, -1, -1], -1, Vector3(9.4, 0, -13.2))),
		_shot("bench", Vector3(8.6, 1.9, -10.2), Vector3(10.1, 0.4, -12.2), Callable(), false, 3.0),
		_shot("play", Vector3(3.4, 4.2, -6.4), Vector3(3.8, 0.6, -14.6), _pose.bind([4, 2, -1, -1, 1], 2, Vector3(3.6, 0, -12.9))),
		_shot("west", Vector3(1.2, 2.3, -11.6), Vector3(1.4, 0.8, -15.6), _pose.bind([-1, 2, 0, 1, -1], 0, Vector3(3.3, 0, -13.2))),
		_shot("east", Vector3(7.6, 2.4, -11.4), Vector3(7.8, 0.7, -15.6), _pose.bind([3, -1, -1, 2, 4], 1, Vector3(5.6, 0, -13.2))),
		_shot("end", Vector3(4.6, 3.9, -6.6), Vector3(4.4, 0.9, -15.4), _all_in),
		_shot("end_near", Vector3(0.6, 2.1, -11.2), Vector3(2.0, 1.0, -15.4)),
		_shot("sign", Vector3(-0.9, 1.5, -12.2), Vector3(-1.75, 1.0, -14.8)),
		_shot("night", Vector3(5.6, 3.9, -6.6), Vector3(5.0, 0.9, -15.4), _all_in, true),
	]
