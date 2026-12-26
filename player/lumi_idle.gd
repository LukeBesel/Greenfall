class_name LumiIdle
extends RefCounted
## [idle] Lumi's idle life: what he does while he stands still, layered over time. Patch owns one
## and ticks it from _update_hints (tick_patch); the hero studio (tools/hero/anim.gd) ticks one too.
##   0-3 s    settle: a small breath in and a longer breath out (the body sinks about a centimetre
##            and stays a little lower), the arms relax toward his sides. Nothing else.
##   3 s on   attention: every few seconds he looks at something real nearby (an animal, a robot,
##            junk within 8 m, a bale, the guide beam's target): eyes first, then the head, then the
##            body turns part of the way after it. With nothing about he looks off to one side.
##   7-12 s   the first of the rare fidgets, then one every 8-20 s, never the same twice running: a
##            dust-off shake, a look down at his chest hopper, a flex of the claws, a fin flick, a
##            shift on his hover.
##   30-45 s  drowsy: slow heavy blinks, lids a little lower, the head droops and nods, the ring and
##            his glow dim. At 45 s Patch puts him to sleep (PatchModel.sleeping); he breathes slowly.
##   waking   when a stretch he was drowsy in ends: a small startle (the body spring pops, the head
##            comes up, the fin flicks, the arms twitch out) that settles in about half a second.
## Everything fades out in about 0.2 s the moment he is busy: moving, in a hop, scooping, carrying,
## petting, holding the map, or a film or menu has the controls. The clock is Patch._idle_time
## (tick_patch resets it while busy); the choices come from one seedable RandomNumberGenerator, so a
## test can replay a stretch exactly. The poses are PatchModel's idle_* calls (end of patch_model.gd).
## Dev: add --idle-watch to a run (headless is fine) for [idle] lines: each look with what was on
## offer, each fidget, the doze and the wake. Studio: res://tools/hero/anim.tscn --clip=idle_long.

const SETTLE_END: float = 3.0
const ATTEND_FROM: float = 3.2
const FIRST_FIDGET := Vector2(7.0, 12.0)
const FIDGET_GAP := Vector2(8.0, 20.0)
const DROWSY_FROM: float = 30.0
## Patch's own threshold for PatchModel.sleeping (player/patch.gd).
const SLEEP_AT: float = 45.0
## The body starts to follow a look this long after the head (s).
const BODY_DELAY: float = 0.3
## Eye height in the model's frame (m): where looks are aimed from.
const EYE_H: float = 0.9
## Fidgets: [seconds, ease in, ease out].
const FIDGETS: Dictionary = {
	"shake": [1.15, 0.12, 0.4],
	"hopper": [2.6, 0.5, 0.65],
	"claws": [2.1, 0.4, 0.5],
	"fin": [1.0, 0.15, 0.4],
	"shift": [1.6, 0.35, 0.45],
}
## What is worth a look: [interest, range m, dwell s (min, max)].
const LOOKS: Dictionary = {
	"animal": [3.0, 10.0, Vector2(2.8, 5.0)],
	"robot": [2.0, 12.0, Vector2(2.4, 4.2)],
	"beam": [1.2, 60.0, Vector2(2.0, 3.4)],
	"junk": [1.0, 8.0, Vector2(1.8, 3.2)],
	"bale": [0.8, 6.0, Vector2(1.6, 2.8)],
	"glance": [0.5, 0.0, Vector2(1.2, 2.2)],
}

var rng := RandomNumberGenerator.new()
## () -> Array of {"kind": LOOKS key, "id": anything comparable, "pos": Callable () -> world Vector3 or null}.
var scan: Callable
## Fidgets this model can play (PatchModel.idle_kinds()).
var kinds: Array[String] = ["shake", "hopper", "claws", "fin", "shift"]
## Studio only: [[idle second, kind], ...] replaces the random fidget schedule while it lasts.
var script_fidgets: Array = []

# --- What the model is asked for (apply) ---
var active: float = 0.0       # the whole layer: 1 standing free, eases to 0 while busy
var relax: float = 0.0
var sink: float = 0.0         # m, body height offset
var head := Vector3.ZERO      # pitch, yaw (relative to the body), roll
var body_yaw: float = 0.0
var look_w: float = 0.0       # how much the idle look owns the head (vs Patch's look_toward)
var eyes := Vector2.ZERO
var fidget: String = ""
var fidget_t: float = 0.0
var fidget_amt: float = 0.0
var drowsy: float = 0.0
var lid: float = 0.0
var nod: float = 0.0
## Lids held a little lower against sand or ash in the air (planet/weather/weather_reactions.gd).
var squint: float = 0.0
## Startle strength fired this tick (0 = none); the kind of fidget that started this tick ("" = none).
var woke: float = 0.0
var started: String = ""
var fidget_count: int = 0  # in this stretch
## What he is looking at ({} = nothing): a scan entry, or {"kind": "glance", "at": Vector3}.
var target: Dictionary = {}

var idle_time: float = 0.0
var busy: bool = true
var _next_look_at: float = 0.0
var _look_until: float = 0.0
var _gaze := Vector2.ZERO      # wanted gaze: yaw, pitch in the model's frame
var _body_goal: float = 0.0
var _body_hold: float = 0.0
var _hv := Vector2.ZERO        # head yaw / pitch speeds
var _bv: float = 0.0
var _recent: Array = []
var _fidget_at: float = 0.0
var _last_kinds: Array[String] = []
var _blink_at: float = 0.0
var _blink_t: float = -1.0
var _nod_at: float = 0.0
var _nod_t: float = -1.0
var _kinds_t: float = 0.0
var _watch: int = -1          # --idle-watch: [idle] lines in a running game (-1 = not read yet)
var _watch_key: String = ""


func _init(seed_: int = -1) -> void:
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	_restart()


## A new stretch: only the schedule starts over; the pose eases from wherever it is.
func _restart() -> void:
	target = {}
	_next_look_at = ATTEND_FROM + rng.randf_range(0.0, 1.2)
	_fidget_at = rng.randf_range(FIRST_FIDGET.x, FIRST_FIDGET.y)
	_blink_at = DROWSY_FROM + rng.randf_range(2.0, 4.0)
	_blink_t = -1.0
	_nod_at = DROWSY_FROM + rng.randf_range(8.0, 10.0)
	_nod_t = -1.0
	_body_hold = 0.0
	fidget_count = 0  # a fidget under way plays out (or fades with `active` while he is busy)


## How deep in the drowse he is at idle second t (0 awake .. 1 asleep).
static func drowse_at(t: float) -> float:
	return smoothstep(DROWSY_FROM, SLEEP_AT, t)


## One step. idle_time: seconds standing still and free (resets to 0 for a new stretch); busy: the
## layer must not show (it fades out); xf: the model's global transform (looks are aimed from it).
func tick(delta: float, p_idle_time: float, p_busy: bool, xf: Transform3D) -> void:
	started = ""
	woke = 0.0
	var dt: float = clampf(delta, 0.0, 0.1)
	if p_idle_time + 0.0001 < idle_time or (p_busy and not busy):
		var depth: float = drowse_at(idle_time)
		if not busy and depth > 0.3:
			woke = depth
		_restart()
	idle_time = p_idle_time
	busy = p_busy
	active = move_toward(active, 0.0 if busy else 1.0, dt * (6.0 if busy else 2.5))
	var t: float = idle_time
	var free: bool = not busy
	# Settle, drowse and breath: eased so a new stretch never snaps a channel.
	relax = move_toward(relax, smoothstep(0.5, 2.8, t) if free else relax, dt * 1.5)
	drowsy = move_toward(drowsy, drowse_at(t) if free else 0.0, dt * (0.5 if free else 3.0))
	var breath: float = sin(t * TAU / lerpf(4.4, 5.2, smoothstep(SLEEP_AT - 1.0, SLEEP_AT + 1.0, t))) * (0.004 + 0.002 * float(t > SLEEP_AT)) * drowsy
	sink = lerpf(sink, (sigh(t) + breath) if free else sink, 1.0 - exp(-dt * 8.0))
	look_w = move_toward(look_w, smoothstep(1.5, 3.0, t) if free else look_w, dt * 2.0)
	if free:
		_attend(dt, t, xf)
		_fidget_step(dt, t)
		_drowse_step(dt, t)
	elif active <= 0.0:
		target = {}
		fidget = ""
		fidget_amt = 0.0
		lid = 0.0
		nod = 0.0
	if target.is_empty():
		_gaze = Vector2.ZERO
	_springs(dt)


## The breath out after he stops (m): a small rise, a longer sink, then a little lower than before.
static func sigh(t: float) -> float:
	var v: float = 0.003 * smoothstep(0.4, 1.0, t)
	v = lerpf(v, -0.012, smoothstep(1.0, 1.9, t))
	return lerpf(v, -0.005, smoothstep(2.0, 3.4, t))


func _attend(dt: float, t: float, xf: Transform3D) -> void:
	var can: bool = t >= ATTEND_FROM and fidget == "" and not _fidget_due(t) and drowsy < 0.5
	if not target.is_empty():
		var p: Variant = target["at"] if target.has("at") else (target["pos"] as Callable).call()
		var g: Variant = gaze_to(p, xf) if p is Vector3 else null
		if g == null or t >= _look_until or not can:
			_end_look(t)
		else:
			_gaze = g
	elif can and t >= _next_look_at and not _fidget_due(t, 1.2):
		_pick(t, xf)
	_body_hold = maxf(0.0, _body_hold - dt)
	if _body_hold <= 0.0:
		var a: float = absf(_gaze.x)
		_body_goal = signf(_gaze.x) * minf((a - 0.2) * 0.55, 0.45) if a > 0.35 else 0.0


## Yaw and pitch (rad) from the model's eyes to a world point, or null when it is behind him or
## right under him.
static func gaze_to(p: Vector3, xf: Transform3D) -> Variant:
	var l: Vector3 = xf.affine_inverse() * p
	var yaw: float = atan2(-l.x, -l.z)
	var hd: float = Vector2(l.x, l.z).length()
	if absf(yaw) > 1.9 or hd < 0.6:
		return null
	var pitch: float = atan2(l.y - EYE_H, hd)
	return Vector2(clampf(yaw, -1.2, 1.2), clampf(pitch * 0.8, -0.38, 0.2))


func _pick(t: float, xf: Transform3D) -> void:
	var opts: Array = []
	var cands: Array = scan.call() if scan.is_valid() else []
	var inv: Transform3D = xf.affine_inverse()
	for c: Dictionary in cands:
		var spec: Array = LOOKS.get(str(c.get("kind", "")), [])
		if spec.is_empty() or not c.get("pos") is Callable:
			continue
		var p: Variant = (c["pos"] as Callable).call()
		if not p is Vector3:
			continue
		var d: float = (inv * (p as Vector3)).length()
		var g: Variant = gaze_to(p, xf)
		if d > float(spec[1]) or d < 0.8 or g == null:
			continue
		var w: float = float(spec[0]) / (1.0 + d / 6.0)
		if absf((g as Vector2).x) > 1.2:
			w *= 0.4
		if _recent.has(c.get("id")):
			w *= 0.2
		opts.append([w, c])
	if _watch == 1:
		var n: Dictionary = {}
		for o: Array in opts:
			n[o[1]["kind"]] = int(n.get(o[1]["kind"], 0)) + 1
		print("[idle] options: %s of %d found" % [str(n), cands.size()])
	# Looking off to one side (or a little up): always possible, the only choice with nothing about.
	var side: float = (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.45, 1.0)
	var at: Vector3 = xf * Vector3(-sin(side) * 5.0, EYE_H + rng.randf_range(-0.4, 0.9), -cos(side) * 5.0)
	opts.append([float(LOOKS["glance"][0]) * (0.5 if _recent.has("glance") else 1.0), {"kind": "glance", "id": "glance", "at": at}])
	var sum: float = 0.0
	for o: Array in opts:
		sum += float(o[0])
	var r: float = rng.randf() * sum
	var pick: Dictionary = opts[-1][1]
	for o: Array in opts:
		r -= float(o[0])
		if r <= 0.0:
			pick = o[1]
			break
	target = pick
	var dwell: Vector2 = LOOKS[str(pick["kind"])][2]
	_look_until = t + rng.randf_range(dwell.x, dwell.y)
	_body_hold = BODY_DELAY
	_recent.push_front(pick.get("id"))
	_recent.resize(mini(_recent.size(), 2))


## Something worth a look now, for this many seconds. False if he can't just now (settling, in a
## fidget, dozing off, busy).
func glance_at(at: Vector3, seconds: float) -> bool:
	if busy or idle_time < ATTEND_FROM or fidget != "" or _fidget_due(idle_time, seconds) or drowsy >= 0.5:
		return false
	target = {"kind": "glance", "id": "weather", "at": at}
	_look_until = idle_time + seconds
	_body_hold = BODY_DELAY
	return true


func _end_look(t: float) -> void:
	target = {}
	_next_look_at = t + rng.randf_range(1.0, 3.2) * (1.0 + drowsy * 2.0)
	_body_hold = BODY_DELAY * 0.7


## A fidget is due (lead > 0: due within that many seconds, so no new look starts just before it).
func _fidget_due(t: float, lead: float = 0.0) -> bool:
	return fidget == "" and t >= _fidget_at - lead and drowsy < 0.3 and not kinds.is_empty()


func _fidget_step(dt: float, t: float) -> void:
	if not script_fidgets.is_empty() and fidget == "":
		_fidget_at = float(script_fidgets[0][0])
	if fidget == "":
		fidget_amt = 0.0
		if _fidget_due(t):
			# Finish a look first: the fidget starts once the head is about home (or soon anyway).
			if absf(head.y) + absf(body_yaw) < 0.12 or t >= _fidget_at + 0.8:
				_start_fidget()
		return
	fidget_t += dt
	var spec: Array = FIDGETS[fidget]
	fidget_amt = smoothstep(0.0, float(spec[1]), fidget_t) * (1.0 - smoothstep(float(spec[0]) - float(spec[2]), float(spec[0]), fidget_t))
	if fidget_t >= float(spec[0]):
		fidget = ""
		fidget_amt = 0.0
		var gap: float = rng.randf_range(FIDGET_GAP.x, FIDGET_GAP.y)
		# One carried over from the last stretch keeps this stretch's own first time (_restart).
		_fidget_at = t + gap if fidget_count > 0 else maxf(_fidget_at, t + 2.0)
		_next_look_at = maxf(_next_look_at, t + rng.randf_range(0.6, 1.6))


func _start_fidget() -> void:
	var pool: Array[String] = []
	for k: String in kinds:
		if FIDGETS.has(k) and not _last_kinds.slice(0, 1 if kinds.size() < 3 else 2).has(k):
			pool.append(k)
	if pool.is_empty():
		for k: String in kinds:
			if FIDGETS.has(k):
				pool.append(k)
	if pool.is_empty():
		return
	var k: String = pool[rng.randi_range(0, pool.size() - 1)]
	if not script_fidgets.is_empty():
		k = str(script_fidgets.pop_front()[1])
	fidget = k
	fidget_t = 0.0
	fidget_count += 1
	started = k
	_last_kinds.push_front(k)
	_last_kinds.resize(mini(_last_kinds.size(), 2))


func _drowse_step(dt: float, t: float) -> void:
	# Slow heavy blinks (the model's crisp ones pause meanwhile): close 0.35 s, hold, open 0.55 s.
	var hold: float = 0.15 + 0.35 * drowsy
	if drowsy > 0.2 and t < SLEEP_AT:
		if _blink_t < 0.0 and t >= _blink_at:
			_blink_t = 0.0
		if _blink_t >= 0.0:
			_blink_t += dt
			if _blink_t > 0.9 + hold:
				_blink_t = -1.0
				_blink_at = t + rng.randf_range(2.2, 4.2)
	else:
		_blink_t = -1.0
	lid = maxf(drowsy * 0.28, slow_blink(_blink_t, hold))
	# Nodding off: the head sinks slowly, then catches itself (a little past level) and settles.
	var n_to: float = 0.0
	if t >= SLEEP_AT:
		n_to = -0.06
		_nod_t = -1.0
	elif drowsy > 0.55:
		if _nod_t < 0.0 and t >= _nod_at:
			_nod_t = 0.0
		if _nod_t >= 0.0:
			_nod_t += dt
			n_to = nod_curve(_nod_t) * drowsy
			if _nod_t > 2.0:
				_nod_t = -1.0
				_nod_at = t + rng.randf_range(3.5, 6.5)
	nod = lerpf(nod, n_to, 1.0 - exp(-dt * 14.0))


static func slow_blink(t: float, hold: float) -> float:
	if t < 0.0:
		return 0.0
	if t < 0.35:
		return smoothstep(0.0, 0.35, t)
	if t < 0.35 + hold:
		return 1.0
	return 1.0 - smoothstep(0.35 + hold, 0.9 + hold, t)


## Head pitch offset of one nod (rad) at s seconds: down over 1.1 s, caught in 0.3 s, settled by 2 s.
static func nod_curve(s: float) -> float:
	if s < 1.1:
		return -0.15 * smoothstep(0.0, 1.1, s)
	if s < 1.4:
		return lerpf(-0.15, 0.025, smoothstep(1.1, 1.4, s))
	return 0.025 * (1.0 - smoothstep(1.4, 2.0, s))


func _springs(dt: float) -> void:
	var hy_to: float = clampf(_gaze.x - body_yaw, -0.75, 0.75)
	var steps: int = maxi(1, ceili(dt * 60.0))
	var h: float = dt / float(steps)
	for i: int in steps:
		_hv.x += ((hy_to - head.y) * 100.0 - _hv.x * 16.0) * h     # head yaw: w 10, a touch under critical
		head.y += _hv.x * h
		_hv.y += ((_gaze.y - head.x) * 81.0 - _hv.y * 15.3) * h    # head pitch: w 9
		head.x += _hv.y * h
		_bv += ((_body_goal - body_yaw) * 17.6 - _bv * 8.4) * h     # body: w 4.2, critical (slower)
		body_yaw += _bv * h
		hy_to = clampf(_gaze.x - body_yaw, -0.75, 0.75)
	# The eyes lead: they take the part of the gaze the head has not turned yet.
	var e_to := Vector2(clampf(-(_gaze.x - head.y - body_yaw) * 0.9, -0.25, 0.25), clampf((_gaze.y - head.x) * 0.8, -0.18, 0.18))
	eyes = eyes.lerp(e_to, 1.0 - exp(-dt * 16.0))


## Hand the pose to the model (PatchModel.idle_*).
func apply(m: PatchModel) -> void:
	m.idle_weight(active)
	m.idle_settle(relax, sink)
	m.idle_look(Vector3(head.x, head.y, 0.0), body_yaw, look_w, eyes)
	m.idle_pose(fidget, fidget_amt, fidget_t)
	m.idle_drowse(drowsy, maxf(lid, squint), nod)
	if woke > 0.0:
		m.idle_wake(woke)


# --- In play ------------------------------------------------------------------------------------

## Patch's tick: works out busy, steps, poses the model. Returns Patch's idle clock (reset while busy).
func tick_patch(p: Patch, delta: float, p_idle_time: float) -> float:
	var b: bool = patch_busy(p)
	if b:
		p_idle_time = 0.0
	if not scan.is_valid():
		var wr: WeakRef = weakref(p)
		scan = func() -> Array:
			var pp: Patch = wr.get_ref() as Patch
			return LumiIdle.scan_around(pp.get_tree(), pp.world, pp.global_position, pp.up()) if pp and pp.is_inside_tree() else []
	_kinds_t -= delta
	if _kinds_t <= 0.0:  # the Locker can swap the fin or a held prop: look again now and then
		_kinds_t = 1.0
		kinds = p.model.idle_kinds()
	tick(delta, p_idle_time, b, p.model.global_transform)
	apply(p.model)
	if _watch < 0:
		_watch = 1 if DevHooks.has("idle-watch") else 0
	if _watch == 1:
		_print_watch(p)
	return p_idle_time


## Dev: --idle-watch prints each look (with what was on offer), fidget, doze and wake.
func _print_watch(p: Patch) -> void:
	var key: String = "%s|%s|%s|%s" % [str(busy), fidget, str(target.get("kind", "")), str(target.get("id", ""))]
	if key == _watch_key and woke <= 0.0 and not (idle_time > SLEEP_AT and idle_time - SLEEP_AT < 0.01):
		return
	_watch_key = key
	var at: String = ""
	if not target.is_empty():
		var tp: Variant = target["at"] if target.has("at") else (target["pos"] as Callable).call()
		at = " %.1f m" % (tp as Vector3).distance_to(p.global_position) if tp is Vector3 else ""
	print("[idle] t=%.1f busy=%s fidget=%s look=%s%s drowsy=%.2f woke=%.2f" % [idle_time, str(busy), fidget, str(target.get("kind", "-")), at, drowsy, woke])


## Lumi is doing something (or someone else has him): no idle life.
static func patch_busy(p: Patch) -> bool:
	if p.cine_hold or p.input == null or p.input.get("enabled") == false:
		return true
	if not p.carried.is_empty() or p._cubing > 0.0 or p.input.scoop_held():
		return true
	var m: PatchModel = p.model
	if m.holding or m.air or m.is_petting() or m._beam_target != null:
		return true
	if p.sphere_motor and not p.sphere_motor.grounded:
		return true
	var sled: Node = p.get_node_or_null("HoverSled")
	if sled and sled.get("mounted") == true:
		return true
	var v: Vector3 = p.velocity
	var u: Vector3 = p.up()
	return (v - u * v.dot(u)).length() > 0.3


## Things near `at` worth a look (see LOOKS): animals, robots, junk pieces, bales, the guide beam.
## Positions are read live through each entry's "pos" Callable, so a walking cat is followed.
static func scan_around(tree: SceneTree, world: Node, at: Vector3, up: Vector3 = Vector3.UP) -> Array:
	var out: Array = []
	if tree == null:
		return out
	for f: Node in tree.get_nodes_in_group("fauna"):
		var fa: Fauna = f as Fauna
		if fa == null:
			continue
		for a: Fauna.Animal in fa.animals:
			if a.fade < 0.5 or a.kind == "school" or a.state == Fauna.St.LEAVE:
				continue
			var wp: Vector3 = fa._w(a.pos)
			if wp.distance_to(at) < float(LOOKS["animal"][1]):
				out.append({"kind": "animal", "id": a, "pos": _animal_pos(fa, a, up)})
	for n: Node in tree.get_nodes_in_group("robot"):
		var r: Node3D = n as Node3D
		if r and r.is_visible_in_tree() and r.global_position.distance_to(at) < float(LOOKS["robot"][1]):
			out.append({"kind": "robot", "id": r.get_instance_id(), "pos": _node_pos(r, 0.5)})
	for n: Node in tree.get_nodes_in_group("junk_cube"):
		var c: Node3D = n as Node3D
		if c and c.get("carried") != true and c.global_position.distance_to(at) < float(LOOKS["bale"][1]):
			out.append({"kind": "bale", "id": c.get_instance_id(), "pos": _node_pos(c, 0.0)})
	if world:
		var field: Variant = world.get("field")
		if field is HexField:
			var hf: HexField = field
			var near: Array = []
			for pid: int in hf.pieces_within(at, float(LOOKS["junk"][1])):
				near.append([hf.piece_pos[pid].distance_squared_to(at), pid])
			near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
			for i: int in mini(near.size(), 3):
				var pid: int = near[i][1]
				out.append({"kind": "junk", "id": "piece%d" % pid, "pos": _piece_pos(hf, pid)})
		var ob: Variant = world.get("objectives")
		if ob is Objectives:
			var wt: Variant = (ob as Objectives).waypoint_target()
			if wt is Vector3:
				var bp: Vector3 = wt
				out.append({"kind": "beam", "id": "beam", "pos": func() -> Variant: return bp + up * 1.2})
	return out


## The site can unload during a look. Capturing a freed node in a lambda
## would raise an error before even entering the callable.
static func _animal_pos(fa: Fauna, a: Fauna.Animal, up: Vector3) -> Callable:
	var wr: WeakRef = weakref(fa)
	return func() -> Variant:
		var local := wr.get_ref() as Fauna
		if local == null or not local.is_inside_tree() or a.fade < 0.5 or a.state == Fauna.St.LEAVE:
			return null
		return local._w(a.pos) + up * 0.15


static func _piece_pos(field: HexField, pid: int) -> Callable:
	var wr: WeakRef = weakref(field)
	return func() -> Variant:
		var local := wr.get_ref() as HexField
		if local == null or pid >= local.piece_alive.size() or local.piece_alive[pid] != 1:
			return null
		return local.piece_pos[pid]


static func _node_pos(n: Node3D, lift: float) -> Callable:
	var wr: WeakRef = weakref(n)
	return func() -> Variant:
		var o: Node3D = wr.get_ref() as Node3D
		if o == null or not o.is_inside_tree():
			return null
		return o.global_position + o.global_basis.y.normalized() * lift
