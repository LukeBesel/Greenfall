extends FunPart
## Ten of Anvil's woken landmarks: each has a show of its own as it wakes, and from then on a lever,
## chain or bell nearby that plays with it. A site's moving pieces stand beside or on the landmark
## (machines_a_props.gd); what they do is a list of steps in data/planets/anvil/fun/machines_a.json:
##   [at, op, node, value, secs, ease]     at: seconds from the start; value: from the rest pose
##      x y z metres · rx ry rz degrees · sx sy sz s times its size · glow light energy · fade alpha
##      ease: "" soft, lin, in, out, drop (bounces), back (overshoots)
##   [at, "sound", node, name, pitch, db]  [at, "puff", node]  [at, "on" / "off", node]
## "@Path" is a node of the landmark itself. Every act ends in the rest pose, so any can follow any.
## Saved: {"<site>": times pulled, "said": [sites whose first line was heard]}.

const Props := preload("res://planet/planets/anvil/fun/machines_a_props.gd")
const PART := "machines_a"
const USE_M: float = 2.4
const PAD_M: float = 11.0  # clear of the rocket
const DESK_M: float = 3.5  # and of the wake console
const NEAR_M: float = 4.0  # and of the base's own machines
const REBUILD_S: float = 40.0
const EASES: Dictionary = {
	"": [Tween.TRANS_SINE, Tween.EASE_IN_OUT], "lin": [Tween.TRANS_LINEAR, Tween.EASE_IN_OUT],
	"in": [Tween.TRANS_QUAD, Tween.EASE_IN], "out": [Tween.TRANS_QUAD, Tween.EASE_OUT],
	"drop": [Tween.TRANS_BOUNCE, Tween.EASE_OUT], "back": [Tween.TRANS_BACK, Tween.EASE_OUT],
}
const AXES: Dictionary = {"x": "position:x", "y": "position:y", "z": "position:z", "rx": "rotation:x", "ry": "rotation:y",
	"rz": "rotation:z", "sx": "scale:x", "sy": "scale:y", "sz": "scale:z"}

var busy: bool = false
var drift: Dictionary = {}  # tests: what was not back at rest when the last act ended, and how far off
var moved: Dictionary = {}  # tests: the nodes the last act used
var _site: int = -1
var _rig: Node3D
var _stand: Node3D
var _rest: Dictionary = {}  # node -> [transform, visible, light energy, alpha]
var _tween: Tween
var _line_due: bool = false
var _set_piece: Node3D


static func table(i: int) -> Dictionary:
	return (AnvilFun.data(PART).get("sites", {}) as Dictionary).get(str(i), {})


func on_arrive(i: int) -> void:
	if fun.awake(i) and not table(i).is_empty():
		_set_up(i)


func on_leave(_i: int) -> void:
	if _tween:
		_tween.kill()
	_site = -1
	_rig = null
	_stand = null
	_rest.clear()
	busy = false
	_line_due = false


## The base is dressed anew as it wakes: the show waits until it stands, and until Lumi is free to look.
func on_woke(i: int) -> void:
	if table(i).is_empty():
		return
	var left: float = REBUILD_S
	while left > 0.0 and fun.site == i and not (_standing(i) and fun.free_to_play()):
		left -= 0.25
		await get_tree().create_timer(0.25).timeout
	if fun.site != i or not _standing(i):
		return
	_set_up(i)
	if fun.free_to_play():
		play(table(i)["wake"])


func tick(_dt: float) -> void:
	if _line_due and not busy and fun.chat(table(_site)["first"]):
		_line_due = false
		(_kept_state().get_or_add("said", []) as Array).append(_site)


# --- Setting up ---------------------------------------------------------------------------------

func _standing(i: int) -> bool:
	return standing(i) and _ground(i) != null


func showing() -> bool:
	return busy


## The landmark's own node: its metres are those of anvil_hubs.gd.
func _ground(i: int) -> Node3D:
	if fun == null:
		return _set_piece  # a picture without the game (machines_a_look.gd)
	var town: SitePrefab = fun.purpose.sm.prefab(i)
	if town == null or town.content == null:
		return null
	for c: Node in town.content.get_children():
		if c.has_meta("landmark"):
			return c as Node3D
	return null


func _set_up(i: int) -> void:
	if _site == i or not _standing(i):
		return
	_site = i
	var at: Transform3D = _ground(i).global_transform
	_rig = keep(Props.rig(i), at)
	for drops: Node in _rig.find_children("*", "CPUParticles3D", true, false):
		(drops as CPUParticles3D).gravity = at.basis.y.normalized() * -float(drops.get_meta("fall", 0.0))
	var t: Dictionary = table(i)
	var spot: Vector3 = _open_spot(i, at * Vector3(t["stand"][0], 0, t["stand"][1]))
	_stand = keep(Props.stand(str(t["kind"]), str(t["paint"])), AnvilFun.stand(spot, spot * 2.0 - at * Vector3(t["faces"][0], 0, t["faces"][1])))
	on_use(_stand, USE_M, func() -> String: return tr(str(t["prompt"])), _pull, func() -> bool: return not busy)
	# The other parts lay their own spots out round it.
	AnvilFun.state("spots")["%d/%s" % [i, PART]] = [spot.x, spot.y, spot.z, -1]
	fun.make_room(spot, 2.5)


## The table's place, or the nearest open ground to it clear of what else stands there.
func _open_spot(i: int, want: Vector3) -> Vector3:
	var keep_off: Array = [[fun.pad(i), PAD_M], [fun.landmark(i)["pos"], DESK_M]]
	var yard: FarYard = fun.purpose.sites.get_node_or_null("FarYard") as FarYard
	for id: String in ["bench", "locker", "bot_bay", "bin"]:
		var at: Variant = yard.spot_point(i, id) if yard else null
		if at is Vector3:
			keep_off.append([at, NEAR_M])
	var kept: Dictionary = AnvilFun.state("spots")
	for id: String in kept:
		if id.begins_with("%d/" % i) and not id.ends_with("/" + PART):
			keep_off.append([Vector3(kept[id][0], kept[id][1], kept[id][2]), NEAR_M])
	return TargetReach.for_world(world, true).open_spot(want, func(p: Vector3) -> bool:
		return keep_off.any(func(o: Array) -> bool: return p.distance_to(o[0]) < float(o[1])))


# --- Playing ------------------------------------------------------------------------------------

func _kept_state() -> Dictionary:
	return AnvilFun.state(PART)


func _pull() -> void:
	if busy:
		return
	var kept: Dictionary = _kept_state()
	var times: int = int(kept.get(str(_site), 0))
	kept[str(_site)] = times + 1
	if times == 0:
		GameState.add_all(AnvilFun.data(PART)["first_gift"])
	_line_due = not (kept.get("said", []) as Array).any(func(s: float) -> bool: return int(s) == _site)
	_press()
	var acts: Array = table(_site)["acts"]
	play(acts[times % acts.size()])


## The handle answers at once, whatever the machine is about to do.
func _press() -> void:
	var handle: Node3D = _stand.find_child("Handle", true, false) as Node3D
	var how: Array = Props.PRESS[str(table(_site)["kind"])]
	Audio.play_at(str(how[3]), _stand.global_position, float(how[4]), -3.0)
	var home: float = handle.get_indexed(NodePath(str(how[0])))
	var t: Tween = handle.create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(handle, NodePath(str(how[0])), home + float(how[1]), float(how[2]))
	if bool(how[5]):  # a full turn is home already
		t.tween_property(handle, NodePath(str(how[0])), home, float(how[2]) * 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		t.tween_callback(func() -> void: handle.set_indexed(NodePath(str(how[0])), home))


func play(act: Array) -> void:
	if busy or _rig == null:
		return
	busy = true
	moved.clear()
	_rest.clear()
	_tween = _rig.create_tween().set_parallel(true)
	for step: Array in act:
		var node: Node3D = _node(str(step[2]))
		if node == null:
			continue
		if not _rest.has(node):
			_rest[node] = [node.transform, node.visible, node.light_energy if node is Light3D else 0.0, _alpha(node)]
		_add(step, node)
	_tween.tween_interval(0.05)  # an act of set poses alone still needs something to run
	_tween.chain().tween_callback(_end)


func _node(called: String) -> Node3D:
	if called.begins_with("@"):
		var ground: Node3D = _ground(_site)
		return ground.get_node_or_null(called.substr(1)) as Node3D if ground else null
	return _rig.find_child(called, true, false) as Node3D


func _add(step: Array, node: Node3D) -> void:
	var at: float = step[0]
	var op: String = step[1]
	moved[str(step[2])] = true
	var called: String = str(step[2])  # looked up when it is due: a base that grows a level builds its nodes anew
	match op:
		"sound":
			_at(at, func() -> void:
				var from: Node3D = _node(called)
				if from != null and from.is_inside_tree():
					Audio.play_at(_sound(str(step[3])), from.global_position, float(step[4]), float(step[5])))
		"puff":
			_at(at, func() -> void:
				var drops: CPUParticles3D = _node(called) as CPUParticles3D
				if drops != null:
					drops.restart())
		"on", "off":
			_at(at, func() -> void:
				var it: Node3D = _node(called)
				if it != null and (_rest.has(it) or op == "on"):  # what is new since the act began is at rest already
					_show(it, op == "on"))
		_:
			var secs: float = step[4]
			for m: Array in _moves(node, op, float(step[3])):
				var to: NodePath = NodePath(str(m[1]))
				if at + secs <= 0.0:
					(m[0] as Object).set_indexed(to, m[2])
					continue
				var ease_: Array = EASES[str(step[5]) if step.size() > 5 else ""]
				_tween.tween_property(m[0], to, m[2], maxf(secs, 0.01)).set_delay(at).set_trans(ease_[0]).set_ease(ease_[1])


func _at(at: float, what: Callable) -> void:
	if at <= 0.0:
		what.call()
	else:
		_tween.tween_callback(what).set_delay(at)


## A sound made for this when there is one, else the fitting one of the game's.
func _sound(called: String) -> String:
	var own: Array = (AnvilFun.data(PART)["sounds"] as Dictionary).get(called, [called])
	return str(own[0]) if own.size() < 2 or not Audio.has_sound(str(own[1])) else str(own[1])


static func _show(node: Node3D, on: bool) -> void:
	if node is CPUParticles3D:
		(node as CPUParticles3D).emitting = on
	else:
		node.visible = on


## [[object, property, value]] for one move, with whatever hangs on the node (a rope, a stay).
func _moves(node: Node3D, op: String, value: float) -> Array:
	if op == "glow":
		return [[node, "light_energy", value]]
	if op == "fade":
		return [[(node as MeshInstance3D).material_override, "albedo_color:a", value]]
	var home: Transform3D = _rest[node][0]
	if op == "s":
		return [[node, "scale", home.basis.get_scale() * value]]
	var axis: int = "xyz".find(op.right(1))
	if op.length() == 1:
		var out: Array = [[node, AXES[op], home.origin[axis] + value]]
		if op == "y" and node.has_meta("rope"):  # [rope node, its top, where on this node it ends]
			var rope: Array = node.get_meta("rope")
			_hold(rope[0])
			out.append([rope[0], "scale:y", float(rope[1]) - (home.origin.y + value + float(rope[2]))])
		return out
	if op.begins_with("s"):
		return [[node, AXES[op], home.basis.get_scale()[axis] * value]]
	var turned: Array = [[node, AXES[op], home.basis.orthonormalized().get_euler()[axis] + deg_to_rad(value)]]
	if op == "rz" and _rig.has_meta("boom") and str(node.name) == "Boom":
		for stay: Array in Props.stays_at(_rig, deg_to_rad(value)):
			_hold(stay[0])
			turned.append_array([[stay[0], "rotation:z", stay[1]], [stay[0], "scale:x", stay[2]]])
	return turned


func _hold(node: Node3D) -> void:
	if not _rest.has(node):
		_rest[node] = [node.transform, node.visible, 0.0, _alpha(node)]


static func _alpha(node: Node3D) -> float:
	var skin: StandardMaterial3D = (node as MeshInstance3D).material_override as StandardMaterial3D if node is MeshInstance3D else null
	return skin.albedo_color.a if skin else 1.0


func _end() -> void:
	drift.clear()
	for node: Variant in _rest:
		if not is_instance_valid(node):
			continue  # the base grew a level during the act: its new nodes are at rest
		var n: Node3D = node
		var home: Array = _rest[node]
		var off: float = n.transform.origin.distance_to((home[0] as Transform3D).origin)
		for k: int in 3:
			off = maxf(off, n.transform.basis[k].distance_to((home[0] as Transform3D).basis[k]))
		if off > 0.02 and n.visible and bool(home[1]):
			drift[str(n.name)] = off
		n.transform = home[0]
		if n is CPUParticles3D:
			(n as CPUParticles3D).emitting = false
			continue
		n.visible = home[1]
		if n is Light3D:
			(n as Light3D).light_energy = home[2]
		elif n is MeshInstance3D and (n as MeshInstance3D).material_override is StandardMaterial3D:
			((n as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = home[3]
	_rest.clear()
	busy = false


# --- Dev ----------------------------------------------------------------------------------------

static func looks() -> Dictionary:
	var out: Dictionary = {}
	for id: String in (AnvilFun.data(PART)["sites"] as Dictionary):
		var t: Dictionary = table(int(id))
		out["stand " + id] = Props.stand(str(t["kind"]), str(t["paint"]))
	for id: String in (AnvilFun.data(PART)["sites"] as Dictionary):
		out["rig " + id] = Props.look(int(id))
	return out


## Dev: act `which` (-1: the wake show) of a base built round `ground`, stopped after `secs`.
func pose(i: int, ground: Node3D, which: int, secs: float) -> void:
	_site = i
	_set_piece = ground
	_rig = Props.rig(i)
	ground.add_child(_rig)
	play(table(i)["wake"] if which < 0 else table(i)["acts"][which])
	_tween.pause()
	for k: int in int(secs / 0.05):
		_tween.custom_step(0.05)


## Asleep: wakes the base first, as the console does. Then the show, and every act once round.
func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var t: Dictionary = table(i)
	if t.is_empty():
		return ["not one of this part's sites"] as Array[String]
	var desk: Vector3 = fun.landmark(i)["pos"]
	fun.lumi().place_on_sphere(desk, _ground(i).global_transform * Vector3(t["view"][0], 0, t["view"][2]) - desk)
	if not fun.awake(i):
		if _stand != null:
			bad.append("stands there before the base is awake")
		fun.purpose.wake(i, true)
		if not await _until(func() -> bool: return busy, 60.0):
			return bad + (["no show after the wake"] as Array[String])
		await _watch("wake", t["wake"], bad, snap)
	else:
		on_arrive(i)  # the walk woke it behind its back
	if _stand == null:
		return bad + (["no stand"] as Array[String])
	var to_desk: float = _stand.global_position.distance_to(desk)
	var inv: Transform3D = _ground(i).global_transform.affine_inverse()
	print("[fun] %d stand at %s, %.1f m from the console, %.1f from the pad, %.1f from its place" % [i, (inv * _stand.global_position).snapped(Vector3.ONE * 0.1),
		to_desk, _stand.global_position.distance_to(fun.pad(i)), (inv * _stand.global_position).distance_to(Vector3(t["stand"][0], 0, t["stand"][1]))])
	if to_desk > 30.0:
		bad.append("the stand is %.0f m from the console" % to_desk)
	var front: Vector3 = _stand.global_transform * Vector3(0, 0, 1.4)
	fun.lumi().place_on_sphere(front, _stand.global_position - front)
	await get_tree().create_timer(1.0).timeout
	var things: Interactables = world.get("interactables") as Interactables
	var parts: float = GameState.currencies["parts"].to_float()
	var before: int = int(_kept_state().get(str(i), 0))
	for k: int in (t["acts"] as Array).size():
		if not things.nearest(fun.lumi().global_position).get("node") == _stand:
			bad.append("E goes to something else at the stand")
			break
		things.try_use(fun.lumi().global_position)
		if not busy:
			bad.append("act %d did not start" % k)
			break
		await _watch("act%d" % ((before + k) % (t["acts"] as Array).size()), t["acts"][(before + k) % (t["acts"] as Array).size()], bad, snap)
	var got: float = GameState.currencies["parts"].to_float() - parts
	await _until(func() -> bool: return not _line_due, 8.0)
	print("[fun] %d first line %s" % [i, "still to come" if _line_due else "said"])
	print("[fun] %d pulled %d times in all, %+.0f Parts" % [i, int(_kept_state().get(str(i), 0)), got])
	if before > 0 and got > 0.5 or before == 0 and got < 0.5:
		bad.append("%.0f Parts after %d earlier pulls" % [got, before])
	return bad


func _watch(called: String, act: Array, bad: Array[String], snap: Callable) -> void:
	var from: int = Time.get_ticks_msec()
	var cam: Camera3D
	if DevHooks.has("fun-shots"):
		var v: Dictionary = table(_site)
		var at: Transform3D = _ground(_site).global_transform
		cam = Camera3D.new()
		add_child(cam)
		cam.fov = 58.0
		cam.look_at_from_position(at * Vector3(v["from"][0], v["from"][1], v["from"][2]), at * Vector3(v["view"][0], v["view"][1], v["view"][2]), at.basis.y)
		cam.make_current()
		for k: int in 4:
			if busy:
				await snap.call("%s_%d" % [called, k])
				await get_tree().create_timer(0.8).timeout
	if not await _until(func() -> bool: return not busy, 30.0):
		bad.append(called + " never ended")
	print("[fun] %d %s: %.1f s, %d pieces" % [_site, called, (Time.get_ticks_msec() - from) / 1000.0, moved.size()])
	for step: Array in act:
		if _node(str(step[2])) == null:
			bad.append("%s: no %s" % [called, step[2]])
	if not drift.is_empty():
		bad.append("%s jumps home: %s" % [called, drift])
	if cam:
		cam.queue_free()


func _until(done: Callable, secs: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(secs * 1000.0)
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().create_timer(0.1).timeout
	return true
