extends Node3D
## Tying things down before the big wind (wind_work.gd): a boat, an ore hopper or ferry freight with
## pegs round it. Lumi takes the rope at the first peg and loops it on from peg to peg, over the
## thing every time; a red rag flutters on the next peg. At the last one he pulls it tight, and what
## rocked in the wind stands still. One unit per thing. A rope carried too far slips back to its last
## peg and waits there. Finished things are kept in a save, a rope half laid is not. Looks and shapes: wind_rope_props.gd.

const Props := preload("res://planet/planets/tidewell/wind_rope_props.gd")
const REACH_M: float = 2.6
const FAR_M: float = 12.0        # the rope is no longer than this
const NEAR_M: float = 90.0       # from further off nothing moves
const SLIP_S: float = 1.3
const LOOP_S: float = 0.5
const PULL_S: float = 1.6
const POLL_S: float = 0.3
const HAND := Vector2(0.42, 0.5)  # out from his middle, up from the ground
const APART_M: float = 8.0       # between two things
const ROUND_M: Array[float] = [5.5, 3.9]  # open ground round a thing, on a crowded island
const OUT_M: float = 24.0
const LOOK_M: float = 70.0
const LOOK_USEC: int = 4000
const STANDS: String = "rope_at" # run.state: {"site:job:k": [x, y, z] unit direction}

class Thing:
	extends RefCounted
	var unit: String
	var frame: Transform3D
	var loose: Node3D
	var cloth: ShaderMaterial
	var pegs: Array[Node3D] = []
	var ties := PackedVector3Array()    # where the rope lies on each peg, in the thing's frame
	var ropes: Array[MeshInstance3D] = []
	var rag: MeshInstance3D
	var coil: MeshInstance3D
	var spot: Node3D
	var tied: int = 0                   # the last peg that has the rope
	var slack: float = 1.0
	var pulling: bool = false
	var done: bool = false

var run: Node3D
var site: int
var id: String
var what: String
var things: Array[Thing] = []
var _held: Thing                        # whose rope Lumi has in his hand
var _line: MeshInstance3D               # the piece from the last peg to his side
var _pts := PackedVector3Array()
var _ys := PackedFloat32Array()
var _tops := PackedFloat32Array()
var _stack := PackedInt32Array()
var _fresh: bool = true
var _slip: float = 0.0                  # 1..0 while a dropped end slips back
var _slip_from: Vector3
var _slip_of: Thing
var _t: float = 0.0
var _wait: float = 0.0
var _now: bool = false


func setup(p_run: Node3D, p_site: int, p_id: String, spec: Dictionary, at: Array[Transform3D]) -> void:
	run = p_run
	site = p_site
	id = p_id
	what = str(spec["what"])
	_pts.resize(Props.POINTS)
	_ys.resize(Props.POINTS)
	_tops.resize(Props.POINTS)
	_stack.resize(Props.POINTS)
	_line = Props.rope()
	_line.visible = false
	add_child(_line)
	set_process(false)
	_lay_out(int(spec["n"]), at)


## The search for open ground goes on over some frames, so nothing stands here for a moment.
func _lay_out(n: int, at: Array[Transform3D]) -> void:
	for k: int in n:
		var on: Transform3D = await _place(k, at[mini(k, at.size() - 1)])
		things.append(_put(k, on))
	set_process(things.any(func(t: Thing) -> bool: return not t.done))


func _exit_tree() -> void:
	for t: Thing in things:
		run.free_spot(t.spot)


func _ground(p: Vector3) -> Vector3:
	return run.work.terrain().ground(p.normalized())


## The ground laid out for a thing, or the nearest open ground when a deck, a wall or its neighbour
## is in the way there: Lumi has to walk all round it. Kept, so that it stands there ever after.
func _place(k: int, on: Transform3D) -> Transform3D:
	var stands: Dictionary = run.state.get(STANDS, {})
	run.state[STANDS] = stands
	var key: String = "%d:%s:%d" % [site, id, k]
	if stands.has(key):
		var v: Array = stands[key]
		return run.work.frame_at(Vector3(v[0], v[1], v[2]))
	var free: TargetReach = TargetReach.for_world(run.world(), true, run.lumi())
	var since: int = Time.get_ticks_usec()
	for round_m: float in ROUND_M:
		if _roomy(on, k, round_m, free):
			return _keep(key, on)
		var r: float = 2.0
		while r < LOOK_M:
			var n: int = int(TAU * r / 3.0)
			for q: int in n:
				if Time.get_ticks_usec() - since > LOOK_USEC:
					await get_tree().process_frame
					since = Time.get_ticks_usec()
				var there: Transform3D = run.work.frame_at((on * (Vector3(r, 0, 0).rotated(Vector3.UP, TAU * q / n))).normalized())
				if _roomy(there, k, round_m, free):
					return _keep(key, there)
			r += 2.0
	return _keep(key, on)


func _keep(key: String, on: Transform3D) -> Transform3D:
	var d: Vector3 = on.origin.normalized()
	run.state[STANDS][key] = [d.x, d.y, d.z]
	run.save()
	return on


func _roomy(on: Transform3D, k: int, round_m: float, free: TargetReach) -> bool:
	for t: Thing in things:
		if t.frame.origin.distance_to(on.origin) < APART_M:
			return false
	var jobs: Array = run.state["places"][str(site)]
	for j: int in jobs.size():
		for q: int in (jobs[j] as Array).size():
			var v: Array = jobs[j][q]
			if (str(j) != id or q > k) and Vector3(v[0], v[1], v[2]).angle_to(on.origin) * on.origin.length() < APART_M:
				return false
	var back: Transform3D = on.affine_inverse()
	for ring: Array in [[0.0, 1], [round_m * 0.35, 6], [round_m * 0.7, 10], [round_m, 16]]:
		for q: int in int(ring[1]):
			var p: Vector3 = _ground(on * Vector3(float(ring[0]), 0, 0).rotated(Vector3.UP, TAU * q / int(ring[1])))
			if absf((back * p).y) > 0.2 * round_m or not free.is_free(p.normalized()) or free._deck_h(p.normalized()) > 0.0:
				return false
	# Not in a yard between the base's decks either: from here he can walk far out.
	return not free.shut_in(on.origin, null, false, OUT_M, 1.0)


func _put(k: int, on: Transform3D) -> Thing:
	var t := Thing.new()
	t.unit = "%s:%d" % [id, k]
	t.done = run.unit_done(site, t.unit)
	# Broadside to the wind, on the highest ground under it: its feet reach down to the lower side.
	t.frame = on * Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.22 * (k * 2 - 1)), Vector3.ZERO)
	var half: Vector2 = Props.half_size(what)
	var rise: float = 0.0
	for x: float in [-half.x, half.x]:
		for z: float in [-half.y, 0.0, half.y]:
			rise = maxf(rise, (t.frame.affine_inverse() * _ground(t.frame * Vector3(x, 0, z))).y)
	t.frame.origin += t.frame.basis.y * minf(rise, 0.6)
	var made: Dictionary = Props.thing(what, k)
	var root: Node3D = made["root"]
	add_child(root)
	root.global_transform = t.frame
	t.loose = made["loose"]
	t.cloth = made["cloth"]
	var wind: Vector3 = -on.basis.z
	for p: Vector2 in Props.pegs(what):
		var peg: Node3D = Props.peg()
		add_child(peg)
		peg.global_transform = Transform3D(t.frame.basis, _ground(t.frame * Vector3(p.x, 0, p.y)))
		t.pegs.append(peg)
		t.ties.append(t.frame.affine_inverse() * (peg.global_position + t.frame.basis.y * Props.TIE_Y))
	t.rag = Props.rag()
	add_child(t.rag)
	(t.rag.material_override as ShaderMaterial).set_shader_parameter("down_wind", t.frame.basis.inverse() * wind)
	t.coil = Props.coil()
	add_child(t.coil)
	t.spot = Node3D.new()
	add_child(t.spot)
	run.use_spot(t.spot, REACH_M, _words.bind(t), _use.bind(t), _open_to.bind(t))
	t.pegs[0].add_child(Props.turns())
	if t.done:
		t.slack = 0.0
		t.tied = t.pegs.size() - 1
		for q: int in range(1, t.pegs.size()):
			_lash(t, q)
	_slacken(t, t.slack)
	_show(t)
	return t


# --- What Lumi does -------------------------------------------------------------------------------

func _open_to(t: Thing) -> bool:
	return not t.done and not t.pulling and (_held == null or _held == t) and _slip <= 0.0 and run.work.is_now(id)


func _words(t: Thing) -> String:
	if _held != t:
		return tr("%s   take the rope") % "E"
	return (tr("%s   pull it tight") if _due(t) == t.pegs.size() - 1 else tr("%s   loop the rope round the peg")) % "E"


## The peg where E is wanted next.
func _due(t: Thing) -> int:
	return mini(t.tied + 1, t.pegs.size() - 1) if _held == t else t.tied


func _use(t: Thing) -> void:
	if _held != t:
		_take(t)
		return
	t.tied += 1
	_lash(t, t.tied)
	Audio.play("clunk", 1.25, -10.0)
	if t.tied == t.pegs.size() - 1:
		_pull(t)
	else:
		var line: MeshInstance3D = t.ropes[-1]
		var k: int = t.tied
		var settle: Tween = create_tween()
		settle.tween_method(func(s: float) -> void: _lay(t, line, k, s), 2.2, 1.0, LOOP_S).set_trans(Tween.TRANS_SINE)
	_fresh = true
	_show(t)


func _take(t: Thing) -> void:
	if t.tied == 0 and not things.any(func(o: Thing) -> bool: return o.done):
		EventBus.toast.emit(tr("The rope goes from peg to peg, over the top. The red rag shows the next one."), "info")
	_held = t
	_fresh = true
	_line.reparent(t.loose.get_parent(), false)
	Audio.play("whoosh", 1.3, -16.0)
	_show(t)


func _pull(t: Thing) -> void:
	_held = null
	t.pulling = true
	Audio.play("hull_flex", 1.35, -9.0)
	var pull: Tween = create_tween()
	pull.tween_method(func(s: float) -> void: _slacken(t, s), 1.0, 0.0, PULL_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pull.tween_callback(_finish.bind(t))


func _finish(t: Thing) -> void:
	t.pulling = false
	t.done = true
	Audio.play("thud", 0.9, -8.0)
	_show(t)
	var all: bool = things.all(func(o: Thing) -> bool: return o.done)
	EventBus.toast.emit(_praise(all), "story")
	run.finish_unit(site, t.unit)
	if all:
		set_process(false)


func _praise(all: bool) -> String:
	match what:
		"boat": return tr("Both boats are tied down. They have waited 300 years. One more night is nothing.") if all else tr("The boat sits still now. The wind will have to look elsewhere.")
		"hopper": return tr("Both hoppers are covered. Nothing here will fly.") if all else tr("The tarpaulin lies flat. The ore stays where it is.")
	return tr("All the freight is tied down. The ferry people would have signed for it.") if all else tr("The crates stand still. Whatever is in them is safe.")


## The end slips from his hand and runs back to the last peg, where it waits.
func _drop() -> void:
	_slip_of = _held
	_slip_from = _hand_in(_held)
	_slip = 1.0
	_held = null
	Audio.play("whoosh", 0.8, -16.0)


# --- How it looks ---------------------------------------------------------------------------------

func _lash(t: Thing, k: int) -> void:
	t.pegs[k].add_child(Props.turns())
	var line: MeshInstance3D = Props.rope()
	t.loose.get_parent().add_child(line)
	t.ropes.append(line)
	_lay(t, line, k, t.slack)


func _lay(t: Thing, line: MeshInstance3D, k: int, slack: float) -> void:
	var a: Vector3 = t.ties[k - 1]
	var b: Vector3 = t.ties[k]
	Props.lay(line, Props.over(what, a, b, slack))


func _slacken(t: Thing, slack: float) -> void:
	t.slack = slack
	for k: int in t.ropes.size():
		_lay(t, t.ropes[k], k + 1, slack)
	if t.cloth != null:
		t.cloth.set_shader_parameter("loose", slack)


func _show(t: Thing) -> void:
	var due: Node3D = t.pegs[_due(t)]
	t.spot.global_position = due.global_position
	t.rag.visible = _now and not t.done and not t.pulling and (_held == null or _held == t)
	t.rag.global_transform = Transform3D(t.frame.basis, due.global_position + t.frame.basis.y * 0.68)
	t.coil.visible = _held != t and _slip_of != t
	t.coil.global_transform = t.pegs[t.tied].global_transform
	_line.visible = _held != null or _slip > 0.0


## At his side, on the side the rope comes from, so that it never runs through him.
func _hand_in(t: Thing) -> Vector3:
	var lumi: Patch = run.lumi()
	var up: Vector3 = lumi.up()
	var to_peg: Vector3 = SphereMath.tangent_dir(t.pegs[t.tied].global_position - lumi.global_position, up, lumi.forward())
	return t.frame.affine_inverse() * (lumi.global_position + to_peg * HAND.x + up * HAND.y)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = POLL_S
		var now: bool = run.work.is_now(id)
		if now != _now:
			_now = now
			for t: Thing in things:
				_show(t)
	var at: Vector3 = run.lumi().global_position
	if _held != null and (run.mail._hopping() or at.distance_to(_held.pegs[_held.tied].global_position) > FAR_M):
		_drop()
		for t: Thing in things:
			_show(t)
	if at.distance_to(things[0].frame.origin) > NEAR_M:
		return
	_t += delta
	var gust: float = 0.15 + 0.85 * float(run.sky.gust)
	for t: Thing in things:
		if t.done:
			continue
		if t.cloth != null:
			t.cloth.set_shader_parameter("gust", gust)
		else:
			var sway: float = 0.6 * sin(_t * 1.7) + 0.4 * sin(_t * 1.13 + 1.0)
			t.loose.rotation.z = deg_to_rad(2.4 if what == "boat" else 0.9) * t.slack * gust * sway
		if t.rag.visible:
			(t.rag.material_override as ShaderMaterial).set_shader_parameter("gust", gust)
	if _held != null:
		_hang(_held, _hand_in(_held), delta)
	elif _slip > 0.0:
		_slip = maxf(_slip - delta / SLIP_S, 0.0)
		_hang(_slip_of, _slip_of.ties[_slip_of.tied].lerp(_slip_from, smoothstep(0.0, 1.0, _slip)), delta)
		if _slip <= 0.0:
			_slip_of = null
			for t: Thing in things:
				_show(t)


## The piece in hand: held up by the thing where it crosses it, sagging where it hangs free, never
## under the ground.
func _hang(t: Thing, to: Vector3, delta: float) -> void:
	var from: Vector3 = t.ties[t.tied]
	var n: int = Props.POINTS
	for i: int in n:
		var f: float = float(i) / (n - 1)
		_tops[i] = Props.height(what, lerpf(from.x, to.x, f), lerpf(from.z, to.z, f), 0.1)
	_tops[0] = from.y
	_tops[n - 1] = to.y
	var held: int = 0
	for i: int in n:
		if _tops[i] == -INF:
			continue
		while held > 1 and (_tops[_stack[held - 1]] - _tops[_stack[held - 2]]) * (i - _stack[held - 2]) <= (_tops[i] - _tops[_stack[held - 2]]) * (_stack[held - 1] - _stack[held - 2]):
			held -= 1
		_stack[held] = i
		held += 1
	var far: float = from.distance_to(to)
	var near: float = 1.0 if _fresh else SphereMath.damp(10.0, delta)
	_fresh = false
	for q: int in held - 1:
		var a: int = _stack[q]
		var b: int = _stack[q + 1]
		var sag: float = minf(0.16 * far * (b - a) / (n - 1), 0.7)
		for i: int in range(a, b + 1):
			var u: float = float(i - a) / (b - a)
			var y: float = lerpf(_tops[a], _tops[b], u) - sag * 4.0 * u * (1.0 - u)
			var f: float = float(i) / (n - 1)
			var low: float = lerpf(from.y - Props.TIE_Y, to.y - HAND.y, f) + 0.04
			if i > 0 and i < n - 1:
				y = maxf(maxf(lerpf(_ys[i], y, near), low), _tops[i])
			_ys[i] = y
			_pts[i] = Vector3(lerpf(from.x, to.x, f), y, lerpf(from.z, to.z, f))
	Props.lay(_line, _pts)


# --- For the card ---------------------------------------------------------------------------------

func focus() -> Dictionary:
	var t: Thing = _held
	for o: Thing in things:
		if t == null and not o.done:
			t = o
	if t == null:
		return {}
	var peg: Vector3 = t.pegs[_due(t)].global_position
	return {"pos": peg, "way": _way(t, peg)}


## Where to walk first when the thing stands between Lumi and the peg: the corner that is on the
## shortest way round it, else the peg itself.
func _way(t: Thing, peg: Vector3) -> Vector3:
	var into: Transform3D = t.frame.affine_inverse()
	var me: Vector3 = into * run.lumi().global_position
	var to: Vector3 = into * peg
	var from := Vector2(me.x, me.z)
	var goal := Vector2(to.x, to.z)
	var half: Vector2 = Props.half_size(what)
	var block := Rect2(-half - Vector2.ONE * 0.45, half * 2.0 + Vector2.ONE * 0.9)
	if from.length() > FAR_M or _clear(from, goal, block):
		return peg
	var out: Vector2 = half + Vector2(1.3, 1.1)
	var best: float = INF
	var way: Vector3 = peg
	for k: int in 4:
		var c: Vector2 = out * Vector2(1.0 if k < 2 else -1.0, 1.0 if k == 0 or k == 3 else -1.0)
		if not _clear(from, c, block):
			continue
		var left: float = c.distance_to(goal)
		if not _clear(c, goal, block):
			left = INF
			for next: Vector2 in [c * Vector2(-1, 1), c * Vector2(1, -1)]:
				if _clear(c, next, block) and _clear(next, goal, block):
					left = minf(left, c.distance_to(next) + next.distance_to(goal))
		if from.distance_to(c) + left < best:
			best = from.distance_to(c) + left
			way = _ground(t.frame * Vector3(c.x, 0, c.y))
	return way


static func _clear(a: Vector2, b: Vector2, block: Rect2) -> bool:
	var from: float = 0.0
	var to: float = 1.0
	for i: int in 2:
		var d: float = b[i] - a[i]
		if absf(d) < 0.0001:
			if a[i] <= block.position[i] or a[i] >= block.end[i]:
				return true
			continue
		var t0: float = (block.position[i] - a[i]) / d
		var t1: float = (block.end[i] - a[i]) / d
		from = maxf(from, minf(t0, t1))
		to = minf(to, maxf(t0, t1))
	return from >= to
