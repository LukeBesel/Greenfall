extends FunPart
## Nine of Anvil's landmarks, woken: sites 17, 16, 18, 14, 15, 9, 19, 7 and 8. When Lumi wakes one it does
## something only that machine could do (5 to 10 s, he keeps his keys and his camera), and from then on a
## small stand beside it lets him play with it for ever: a different trick on every use, three in all.
## This file puts the machine's rig up (machines_b_rig.gd: the shows; machines_b_props.gd: the models),
## gives its stand E, says the first words and keeps count. Where and what: data/planets/anvil/fun/machines_b.json.
## Saved: {"<site>": {"n": uses, "said": 1, "turn": rad (the turntable)}}. The ten other landmarks: machines_a.gd.

const NAME := "machines_b"
const Rig := preload("res://planet/planets/anvil/fun/machines_b_rig.gd")
const Props := preload("res://planet/planets/anvil/fun/machines_b_props.gd")
## No stand within this of the pad (the rocket), the wake console, and anything else that has E.
const PAD_M: float = 11.0
const CONSOLE_M: float = 4.0
const OTHER_M: float = 3.5
const REBUILD_S: float = 40.0

var rig: Rig
var _prefab: SitePrefab
var _hush: int = -1  # a base whose first words are still to be said


static func table() -> Dictionary:
	return AnvilFun.data(NAME).get("sites", {})


static func row(i: int) -> Dictionary:
	return table().get(str(i), {})


static func kept(i: int) -> Dictionary:
	var all: Dictionary = AnvilFun.state(NAME)
	if not all.get(str(i)) is Dictionary:
		all[str(i)] = {}
	return all[str(i)]


func on_arrive(i: int) -> void:
	if not row(i).is_empty() and fun.awake(i):
		_put_up(i, false)


func on_leave(_i: int) -> void:
	if is_instance_valid(_prefab) and _prefab.rebuilt.is_connected(_on_rebuilt):
		_prefab.rebuilt.disconnect(_on_rebuilt)
	_prefab = null
	_hush = -1
	if is_instance_valid(rig):
		_note_turn()
	rig = null


## The base goes up anew when it wakes (restored now), and may take some seconds over it. The show plays
## only this once: it also waits until no film, screen or flight has the player. After REBUILD_S the stand
## goes up without it.
func on_woke(i: int) -> void:
	if row(i).is_empty():
		return
	var left: float = REBUILD_S
	while left > 0.0 and fun.site == i and not (_standing(i) and fun.free_to_play()):
		left -= 0.25
		await get_tree().create_timer(0.25).timeout
	if fun.site != i or not _standing(i):
		return
	var show_it: bool = fun.free_to_play()
	if not is_instance_valid(rig):
		_put_up(i, show_it)
	if show_it and is_instance_valid(rig):
		rig.wake()


func _standing(i: int) -> bool:
	return standing(i) and not _frame(fun.purpose.sm.prefab(i)).is_empty()


func showing() -> bool:
	return is_instance_valid(rig) and rig.busy


## Puts the machine's rig in the base's own frame. fresh: before its wake show (what stays is not there yet).
func _put_up(i: int, fresh: bool) -> void:
	_prefab = fun.purpose.sm.prefab(i)
	var frame: Array = _frame(_prefab)
	if frame.is_empty():
		return
	var base: Transform3D = frame[0]
	var it: Dictionary = row(i)
	rig = Rig.new()
	rig.name = "Machine%d" % i
	rig.fun = fun
	rig.turned = float(kept(i).get("turn", 0.0))
	keep(rig, base)
	var at: Transform3D = _place(i, base, it)
	rig.setup(i, str(it["kind"]), base.affine_inverse() * at, fresh)
	fun.make_room(at.origin, 6.0 if it.has("fixed") else ROOM_M)
	var hex: int = fun.field().hex_at(at.origin)
	AnvilFun.state("spots")["%d/%s" % [i, NAME]] = [at.origin.x, at.origin.y, at.origin.z, hex]
	if i != 16:  # there each piece of glass has its own
		on_use(rig.stand, float(AnvilFun.data(NAME)["reach_m"]), func() -> String: return tr(str(it["prompt"])), _use, _can_use)
	for h: Dictionary in rig.handles:
		var words: String = str((it.get(h["prompt"], it) as Dictionary)["prompt"])
		var also: Callable = h["enabled"]
		var act: Callable = h["use"]
		on_use(h["node"], float(h["reach"]), func() -> String: return tr(words), func() -> void:
			act.call()
			_after_handle(i), func() -> bool: return _can_use() and (not also.is_valid() or bool(also.call())))
	if not _prefab.rebuilt.is_connected(_on_rebuilt):
		_prefab.rebuilt.connect(_on_rebuilt)


const ROOM_M: float = 3.0


## [the base's own frame] once its builder has finished, [] before.
static func _frame(p: SitePrefab) -> Array:
	if p == null or p.content == null or not p.content.is_inside_tree():
		return []
	for c: Node in p.content.get_children():
		if c is Node3D and c.has_meta("landmark"):
			return [(c as Node3D).global_transform]
	return []


func _place(i: int, base: Transform3D, it: Dictionary) -> Transform3D:
	var at: Vector3 = base * Vector3(it["at"][0], 0, it["at"][1])
	var toward: Vector3 = base * Vector3(it["toward"][0], 0, it["toward"][1])
	var ground: SphereTerrain = fun.field().terrain
	if it.has("fixed"):
		return AnvilFun.stand(ground.ground(at.normalized()), toward)
	var pad: Vector3 = fun.pad(i)
	var console: Vector3 = fun.landmark(i)["pos"]
	var others: Array[Vector3] = []
	for e: Dictionary in (world.get("interactables") as Interactables)._items:
		var n: Variant = e["node"]
		if is_instance_valid(n) and (n as Node3D).is_inside_tree() and (n as Node3D).global_position.distance_to(at) < 30.0:
			others.append((n as Node3D).global_position)
	var spot: Vector3 = TargetReach.for_world(world, true).open_spot(at, func(p: Vector3) -> bool:
		return p.distance_to(pad) < PAD_M or p.distance_to(console) < CONSOLE_M or others.any(func(o: Vector3) -> bool: return o.distance_to(p) < OTHER_M))
	return AnvilFun.stand(spot, toward + (spot - at))


## The base was built anew (its level rose): what is cut from its own mesh has to be cut again.
func _on_rebuilt() -> void:
	if is_instance_valid(rig):
		rig.refit()


func _can_use() -> bool:
	return is_instance_valid(rig) and not rig.busy


func _use() -> void:
	var i: int = rig.site
	var it: Dictionary = kept(i)
	var n: int = int(it.get("n", 0))
	it["n"] = n + 1
	rig.play(n)
	_first(i)
	_note_turn()


## After something else than the stand was used: the deck's bell turns it once round, five notes on the
## glass and the wall answers.
func _after_handle(i: int) -> void:
	var it: Dictionary = kept(i)
	var n: int = int(it.get("n", 0))
	if i == 17:
		it["n"] = n + 1
		rig.play(1)
		_note_turn()
	elif rig.tune_full():
		it["n"] = n + 1
		rig.play(n)
	_first(i)


## Saved where the turn will end: a game left half way round finds it there.
func _note_turn() -> void:
	if rig.site == 17:
		kept(17)["turn"] = fposmod(rig._goal, TAU)


## The first use: a few Parts, and a word about it as soon as they are free to talk.
func _first(i: int) -> void:
	var it: Dictionary = kept(i)
	if not it.has("said"):
		_hush = i
	if it.has("paid"):
		return
	it["paid"] = 1
	GameState.add_currency("parts", BigNum.from_float(float(AnvilFun.data(NAME)["parts"])))
	Audio.play("coin", 1.1, -8.0)


func tick(_dt: float) -> void:
	if _hush < 0 or _hush != fun.site:
		return
	if kept(_hush).has("said") or fun.chat(row(_hush)["first"]):
		kept(_hush)["said"] = 1
		_hush = -1


# --- Dev ------------------------------------------------------------------------------------------

## Also a whole base with its machine at work, a quick picture without the game:
##   --fun-look=machines_b --fun-only=base --mb-base=SITE [--mb-show=wake|0|1|2] [--mb-t=SECONDS in]
static func looks() -> Dictionary:
	var out: Dictionary = {}
	if DevHooks.has("mb-base"):
		return {"base": _base_look(int(DevHooks.get_f("mb-base", 16.0)))}
	for kind: String in ["lever", "wheel", "chain", "crank", "tube", "lantern_box", "bellows", "pump"]:
		out[kind] = Props.stand(kind)
	(out["pump"] as Node3D).add_child(Props.flower())
	(out["pump"].get_child(2) as Node3D).position = Vector3(1.55, 0, 0.1)
	var glow: Node3D = Props.coals()
	out["bellows"].add_child(glow)
	glow.position = Vector3(0.55, 0.68, 0)
	var row_: Node3D = Props.stand("mallet")
	for k: int in 8:
		var piece: Node3D = Props.shard(k)
		row_.add_child(piece)
		piece.position = Vector3(-4.2 + k * 1.2, 0.45, 0)
		piece.rotation.y = k * 1.3
	out["glass"] = row_
	for k: int in 3:
		var l: Node3D = Node3D.new()
		var paper: Node3D = Props.paper_lantern(k)
		l.add_child(paper)
		paper.position.y = 0.8
		out["lantern%d" % k] = l
	out["can"] = Props.can(0, true)
	out["deck_gear"] = Props.deck_gear()
	out["tins"] = Props.tins([Vector3(-1.5, 0, 0), Vector3(-0.4, 0, 0), Vector3(0.6, 0, 0), Vector3(1.5, 0, 0)])
	for s: String in ["ribbon", "bow"]:
		var strip: MeshInstance3D = Props.ribbon(19.0)
		(strip.material_override as ShaderMaterial).set_shader_parameter("bow", 1.0 if s == "bow" else 0.0)
		var up := Node3D.new()
		up.add_child(strip)
		strip.position.y = 20.0
		out[s] = up
	return out


static func _base_look(i: int) -> Node3D:
	var root := Node3D.new()
	var entry: Dictionary = HubPlan.entry("anvil", i)
	AnvilSites.build(root, str(entry["prefab"]), int(DevHooks.get_f("mb-stage", 2.0)), 0.35, {"hub": entry})
	var show_: String = DevHooks.get_s("mb-show", "wake")
	var machine: Rig = Rig.new()
	root.add_child(machine)
	var it: Dictionary = row(i)
	var at := Vector3(it["at"][0], 0, it["at"][1])
	var toward := Vector3(it["toward"][0], 0, it["toward"][1])
	var mark: Dictionary = {}
	for c: Node in root.get_children():
		if c.has_meta("landmark"):
			mark = c.get_meta("landmark")
	var from: Vector3 = mark["pos"] if show_ == "wake" else at + (toward - at).normalized() * 1.4
	var him := MeshInstance3D.new()  # as tall as Lumi
	him.mesh = CapsuleMesh.new()
	(him.mesh as CapsuleMesh).height = 1.1
	(him.mesh as CapsuleMesh).radius = 0.35
	him.position = from + Vector3(0, 0.55, 0)
	root.add_child(him)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	root.add_child(cam)
	root.ready.connect(func() -> void:
		machine.setup(i, str(it["kind"]), Transform3D(Basis.looking_at(at - toward, Vector3.UP), at), show_ == "wake")
		var aim: Vector3 = AIM[i]
		var back: Vector3 = ((from - aim) * Vector3(1, 0, 1)).normalized()
		cam.look_at_from_position(from + back * 7.0 + Vector3(0, 4.2, 0), aim, Vector3.UP)
		var eye: PackedFloat64Array = DevHooks.get_s("mb-eye", "").split_floats(",", false)
		if eye.size() == 6:  # --mb-eye=X,Y,Z,TO_X,TO_Y,TO_Z
			cam.look_at_from_position(Vector3(eye[0], eye[1], eye[2]), Vector3(eye[3], eye[4], eye[5]), Vector3.UP)
		root.get_tree().process_frame.connect(cam.make_current)
		# The preview waits 20 pictures: they last as long as asked.
		var t0: Array[float] = [0.0]
		var want: float = DevHooks.get_f("mb-t", 4.0)
		root.get_tree().process_frame.connect(func() -> void:
			if t0[0] == 0.0:
				if show_ == "wake":
					machine.wake()
				elif i == 16:
					machine._tune.assign([0, 2, 4, 3, 7])
					machine._strike(4)
					machine.play(int(show_))
				else:
					machine.play(int(show_))
			t0[0] += root.get_process_delta_time()
			Engine.time_scale = clampf((want - t0[0]) * 1.2, 0.02, 12.0)))
	return root


## What the pictures look at, in the base's own metres.
const AIM: Dictionary = {17: Vector3(0, 2, -22.5), 16: Vector3(0, 7, -31), 18: Vector3(0, 9, -24), 14: Vector3(0, 19, -30), 15: Vector3(13, 17, -26),
	9: Vector3(0, 16, 0), 19: Vector3(15.5, 10, -15), 7: Vector3(-15, 14, -24), 8: Vector3(0, 6, -16)}


func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	if row(i).is_empty():
		return ["not one of mine"]
	var things: Interactables = world.get("interactables") as Interactables
	var him: Patch = fun.lumi()
	var pay: float = GameState.get_currency("parts").to_float()
	# The wake, seen from the console.
	var console: Vector3 = fun.landmark(i)["pos"]
	him.place_on_sphere(console, (fun.landmark(i)["top"] as Vector3) - console)
	var first: bool = not fun.awake(i)
	if first:
		if is_instance_valid(rig):
			bad.append("a stand before it is awake")
		fun.purpose.wake(i, true)
	else:
		if not is_instance_valid(rig):
			return ["no stand at a base that is awake"]
		on_woke(i)
	var t0: int = Time.get_ticks_msec()
	while not is_instance_valid(rig) or not rig.busy:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 60000:
			return ["the wake show did not start"]
	var cam: Camera3D = _dev_camera(i, console)
	for k: int in 4:
		await get_tree().create_timer(1.7).timeout
		await snap.call("wake%d" % k)
	if him.cine_hold or him.global_position.distance_to(console) > 1.5:
		bad.append("the show moved or held Lumi")
	await _rest(bad, "wake")
	if cam:
		cam.free()
	# The stand: in the open, not in the way, and all three tricks.
	var at: Vector3 = rig.stand.global_position
	print("[fun] site %d stand at %s of the base, %.1f m from the pad, %.1f m from the console" % [i, rig.stand.position.snapped(Vector3.ONE * 0.1), at.distance_to(fun.pad(i)), at.distance_to(console)])
	if at.distance_to(fun.pad(i)) < PAD_M - 0.5 or at.distance_to(console) < CONSOLE_M - 0.5:
		bad.append("the stand is in the way")
	var why: String = TargetReach.for_world(world, true, rig).reach(at + rig.stand.global_basis.z * 1.3)
	if why != "":
		bad.append("can't walk up to it (%s)" % why)
	for n: int in 3:
		var before: int = int(kept(i).get("n", 0))
		if i == 16:
			for k: int in [0, 2, 4, 3, 7]:
				await _stand_by(rig.stand.get_node("Shard%d" % k) as Node3D, 1.0)
				if not things.prompt(him.global_position).contains(tr(str(row(i)["prompt"]))):
					bad.append("no prompt at glass %d: '%s'" % [k, things.prompt(him.global_position)])
				things.try_use(him.global_position)
				await get_tree().create_timer(0.3).timeout
		else:
			await _stand_by(rig.stand, 1.3)
			if not things.prompt(him.global_position).contains(tr(str(row(i)["prompt"]))):
				bad.append("no prompt: '%s'" % things.prompt(him.global_position))
			things.try_use(him.global_position)
		if int(kept(i).get("n", 0)) != before + 1:
			bad.append("use %d did not count" % n)
		if not rig.busy or things.prompt(him.global_position).contains(tr(str(row(i)["prompt"]))):
			bad.append("E while it is still at it")
		cam = _dev_camera(i, him.global_position)
		for k: int in 3:
			await get_tree().create_timer(1.6).timeout
			await snap.call("play%d_%d" % [n, k])
		if cam:
			cam.free()
		await _rest(bad, "play %d" % n)
	# The base grows to its last level: built anew, and the stand is still free.
	fun.purpose.sm.set_level(i, 5)
	for k: int in 200:
		await get_tree().process_frame
		if _prefab.is_built:
			break
	await get_tree().create_timer(1.0).timeout
	why = TargetReach.for_world(world, true, rig).reach(at + rig.stand.global_basis.z * 1.3)
	if why != "":
		bad.append("can't walk up to it at level 5 (%s)" % why)
	if i == 17:
		var house: Node = _prefab.content.find_child("Roundhouse", true, false)
		if not house.has_meta("deck_cut") or rig._deck.get_node_or_null("DeckShape") == null:
			bad.append("the deck was not cut out of the new roundhouse")
		await _ride(bad, snap)
	if pay >= 0.0 and GameState.get_currency("parts").to_float() < pay + 2.9 and first:
		bad.append("no parts for the first use")
	if not kept(i).has("paid"):
		bad.append("the first use was not paid")
	print("[fun] site %d kept %s" % [i, str(kept(i))])
	return bad


func _rest(bad: Array[String], what: String) -> void:
	var t0: int = Time.get_ticks_msec()
	while rig.busy:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 60000:
			bad.append(what + " never ends")
			return


func _stand_by(n: Node3D, m: float) -> void:
	var at: Vector3 = n.global_position + rig.stand.global_basis.z * m
	fun.lumi().place_on_sphere(at, n.global_position - at)
	await get_tree().create_timer(0.4).timeout


## Lumi on the deck: rings its bell, goes once round and is where he was, still aboard.
func _ride(bad: Array[String], snap: Callable) -> void:
	var things: Interactables = world.get("interactables") as Interactables
	var him: Patch = fun.lumi()
	var bell: Node3D = rig._deck.get_node("Gear/Arm") as Node3D
	him.place_on_sphere(_by_deck(8.4, 5.4), bell.global_position - _by_deck(8.4, 5.4))
	await get_tree().create_timer(0.5).timeout
	for to: Vector2 in [Vector2(6.4, 4.3), Vector2(6.4, 0.0), Vector2(7.3, 0.0)]:  # on foot: over the kerb, up the plank
		await _walk_to(to)
	print("[fun] on the deck at %s, aboard %s" % [rig._on_deck(), rig._aboard()])
	var from: Vector3 = him.global_position
	if not rig._aboard():
		bad.append("he does not stand on the deck")
		return
	if not things.prompt(him.global_position).contains(tr(str(row(17)["bell"]["prompt"]))):
		bad.append("no bell: '%s'" % things.prompt(him.global_position))
	things.try_use(him.global_position)
	var far: float = 0.0
	var cam: Camera3D = _dev_camera(17, rig._deck.global_position)
	var shot: int = 0
	var t0: int = Time.get_ticks_msec()
	while rig.busy:
		await get_tree().physics_frame
		far = maxf(far, him.global_position.distance_to(from))
		if not rig._aboard():
			bad.append("he fell off the deck at %s" % rig._on_deck())
			break
		if shot < 2 and Time.get_ticks_msec() - t0 > 3000 * (shot + 1):
			await snap.call("ride%d" % shot)
			shot += 1
	if cam:
		cam.free()
	print("[fun] rode %.1f m across, back within %.2f m" % [far, him.global_position.distance_to(from)])
	if far < 12.0 or him.global_position.distance_to(from) > 1.0:
		bad.append("the ride did not go round")
	for to: Vector2 in [Vector2(6.4, 0.0), Vector2(6.4, 4.3), Vector2(8.4, 5.4)]:
		await _walk_to(to)
	if rig._aboard() or rig._on_deck().y > 0.7 or him.global_position.distance_to(_by_deck(8.4, 5.4)) > 1.2:
		bad.append("he can't get off again: %s" % rig._on_deck())


## A point by the deck, in the deck's own metres.
func _by_deck(x: float, z: float) -> Vector3:
	return rig._deck.to_global(Basis(Vector3.UP, Rig.DECK_YAW) * Vector3(x, 0, z))


## A stick held toward a point.
class Walk:
	extends InputSource
	var world_space := true
	var way := Vector3.ZERO
	func get_world_move(_yaw: float) -> Vector3:
		return way


func _walk_to(to: Vector2) -> void:
	var him: Patch = fun.lumi()
	var own: InputSource = him.input
	var walk := Walk.new()
	him.input = walk
	for k: int in 300:
		var left: Vector3 = (_by_deck(to.x, to.y) - him.global_position).slide(him.up())
		if left.length() < 0.25:
			break
		walk.way = left.normalized() * minf(1.0, left.length() + 0.2)
		await get_tree().physics_frame
	him.input = own
	await get_tree().create_timer(0.4).timeout


## For pictures: over Lumi's shoulder towards the machine. None in a run without a window.
func _dev_camera(i: int, from: Vector3) -> Camera3D:
	if DisplayServer.get_name() == "headless":
		return null
	var up: Vector3 = from.normalized()
	var aim: Vector3 = rig.to_global(AIM[i])
	var back: Vector3 = (from - aim).slide(up).normalized()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 70.0
	cam.look_at_from_position(from + back * 7.0 + up * 4.2, aim, up)
	cam.far = 900.0
	cam.make_current()
	return cam
