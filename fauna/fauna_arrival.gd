class_name FaunaArrival
extends RefCounted
## [wildlife] Animals arrive instead of fading in on the spot. When the plan adds a ground animal
## (kind quad, deer, hopper or cat: foxes, mossbacks, deer, rabbits, stray cats) whose spot is in
## view or near Lumi, it starts 10-20 m away toward the edge of the clean ground and walks (or
## hops) calmly to its spot, pausing once on the way to look around; then its own behaviour takes
## over. The first of a species to come back near Lumi in a game walks in even out of view, so the
## player can catch it (the first-sighting toast, Fauna.mark_seen, stays as it is). No rings, glow,
## sounds or messages: a quiet reward. When no clear start and path are found it fades in on its
## spot as before.
##
## Every sample of the path is checked like a spawn spot: clean land (no water, no junk hex, off
## the region's edge), FaunaRules.spot_ok (junk pieces, mounds, building footprints), outposts,
## fences, the prop grid (FaunaSpace.blocked) and colliders (Fauna._props_blocked); the start must
## also be free of other animals (Fauna.spot_free).
##
## Hooks in fauna/fauna.gd, tagged [wildlife]: begin() at the end of _spawn, step() in _update, and
## landing_speed() in _update_bird (birds slow down before they touch down).
## The pure parts (wants, starts, landing_speed) are tested in tests/test_fauna_arrival.gd.
##
## Dev: --fauna-arrival-check[=S] (headless, e.g. `-- --fresh --orbit --no-intro --life-clean=6,4
## --life-clean-at=20 --fauna-arrival-check`) logs every walk-in and the birds' landings
## (`[arrival]` lines) and quits after S seconds of Fauna time (default 90): exit 1 if an arriving
## animal stood in junk or a prop, stopped short, never arrived, or nothing arrived at all.

const KINDS: Array[String] = ["quad", "deer", "hopper", "cat"]
const MIN_D: float = 10.0  # metres from the spot to the start, at least
const MAX_D: float = 20.0  # and at most
const STEP_M: float = 0.4  # spacing of the fully checked path samples
const RAY_M: float = 1.6  # spacing of the ray samples (the ground alone)
const DIRS: int = 16  # directions tried round the spot
const NEAR_M: float = 22.0  # a spot this close to Lumi gets a walk-in even out of view
const FIRST_NEAR_M: float = 40.0  # the first of a species near Lumi in a game
const SETTLE_S: float = 6.0  # animals planned as the hub loads are simply there
const LUMI_CLEAR: float = 3.0  # the path keeps this far from Lumi
const STAGGER_S: float = 1.6  # each animal already on its way holds the next one back this long
const MAX_WAIT_S: float = 8.0
const TRIES: int = 4  # best candidates checked in full (colliders) before giving up

enum Probe { OK, EDGE, BLOCKED }


## One animal's walk in (kept on the Animal as meta "arrive").
class Walk:
	extends RefCounted
	var sp: String = ""
	var start := Vector3.ZERO
	var spot := Vector3.ZERO
	var dist: float = 0.0
	var samples: int = 0
	var edge: bool = false  # the start is where the clean ground ends
	var first: bool = false  # the first of its species near Lumi
	var in_view: bool = false  # the spot was in view when it was planned
	var pause_at: float = 0.0  # metres still to go when it stops to look around
	var pause_len: float = 2.0
	var pause_t: float = 0.0
	var paused: bool = false
	var wait: float = 0.0  # seconds before it sets off (several at once trickle in)
	var t: float = 0.0  # seconds since it was planned
	var outcome: String = ""  # "" on the way; arrived, short (stopped by a prop), scared, left
	var cost_us: int = 0
	var rays_us: int = 0
	var speed: float = 0.8


# --- Pure parts ---------------------------------------------------------------------------------

## Should a new animal walk in? kind: its behaviour kind; age: seconds since the hub's animals were
## set up; lumi_d: metres from its spot to Lumi; first: none of its species seen or about yet.
static func wants(kind: String, named: bool, age: float, in_view: bool, lumi_d: float, first: bool) -> bool:
	if not (kind in KINDS) or named or age < SETTLE_S:
		return false
	return in_view or lumi_d < NEAR_M or (first and lumi_d < FIRST_NEAR_M)


## Candidate starts for a walk in to spot, best first: Array of {start, dir, dist, samples, edge,
## score}. probe(p: Vector3) -> Probe: OK ground the animal may cross, EDGE where the clean ground
## ends (junk, water, off the region), BLOCKED (a junk piece, prop, building, outpost). A ray goes
## out from the spot in each of `dirs` directions (turned by `turn`), sampled every `step` metres;
## its start is the last clear sample before max_d (on open ground, pref_d), kept when it is at
## least min_d out. Rays that
## end at the edge of the clean ground score highest (the animal comes in from the wild side), then
## those pointing away from Lumi (it walks toward him); the path keeps lumi_clear from Lumi.
static func starts(spot: Vector3, lumi: Vector3, probe: Callable, turn: float = 0.0, min_d: float = MIN_D,
		max_d: float = MAX_D, step: float = RAY_M, dirs: int = DIRS, lumi_clear: float = LUMI_CLEAR, pref_d: float = 14.0) -> Array:
	var away := Vector3(spot.x - lumi.x, 0.0, spot.z - lumi.z)
	var spot_lumi: float = away.length()
	away = away / spot_lumi if spot_lumi > 0.05 else Vector3.ZERO
	var clear: float = minf(lumi_clear, spot_lumi * 0.8)
	var out: Array = []
	for k: int in dirs:
		var ang: float = turn + TAU * float(k) / float(dirs)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var reach: float = 0.0
		var n: int = 0
		var ended: int = -1  # -1: ran out to max_d
		var d: float = step
		while d <= max_d + 0.001:
			var c: int = int(probe.call(spot + dir * d))
			if c != Probe.OK:
				ended = c
				break
			reach = d
			n += 1
			d += step
		if reach < min_d - 0.001:
			continue
		var edge: bool = ended == Probe.EDGE
		if not edge and reach > pref_d:  # open ground all round: a calm stroll, not the whole 20 m
			n = maxi(int(floor(pref_d / step + 0.001)), int(ceil(min_d / step - 0.001)))
			reach = step * float(n)
		var s: Vector3 = spot + dir * reach
		if seg_dist_xz(lumi, s, spot) < clear:
			continue
		out.append({"start": s, "dir": dir, "dist": reach, "samples": n, "edge": edge,
			"score": (1.0 if edge else 0.0) + 0.8 * dir.dot(away)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["score"]) > float(y["score"]))
	return out


## The points a walk from start to spot crosses (every step metres, start included, spot not).
static func path_points(start: Vector3, spot: Vector3, step: float = STEP_M) -> PackedVector3Array:
	var out := PackedVector3Array()
	var to: Vector3 = spot - start
	to.y = 0.0
	var n: int = int(floor(to.length() / step + 0.001))
	for i: int in n:
		out.append(start + to.normalized() * step * float(i))
	return out


## How far out from spot along dir (up to max_d) every sample, step metres apart, is clear.
static func clear_length(spot: Vector3, dir: Vector3, max_d: float, probe_fn: Callable, step: float = STEP_M) -> float:
	var good: float = 0.0
	var d: float = step
	while d <= max_d + 0.001:
		if int(probe_fn.call(spot + dir * d)) != Probe.OK:
			break
		good = d
		d += step
	return good


## Distance (xz) from p to the segment a-b.
static func seg_dist_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var l2: float = ab.length_squared()
	var t: float = clampf(ap.dot(ab) / l2, 0.0, 1.0) if l2 > 0.000001 else 0.0
	return (ap - ab * t).length()


## [wildlife] Birds land softly. Far out a bird flies at its cruise speed as before; over the last
## 4 m its speed falls in proportion to the distance left, its velocity follows that a little
## quicker (landing_turn), so speed and descent ease off together (critically damped: no overshoot),
## and it touches down once within TOUCH_M of its spot (it snapped from 0.4 m, at full speed).
const TOUCH_M: float = 0.12


static func landing_speed(hd: float, base: float) -> float:
	return base * clampf(hd / 4.0, 0.0, 1.0)


## How quickly a flying bird's velocity follows where it wants to go (per second).
static func landing_turn(hd: float) -> float:
	return 2.0 + 3.0 * clampf((2.5 - hd) / 2.0, 0.0, 1.0)


## Down on its spot (hd: metres left across, dy: metres above it).
static func touched_down(hd: float, dy: float) -> bool:
	return hd < TOUCH_M and absf(dy) < TOUCH_M


# --- In the world (Fauna) -----------------------------------------------------------------------

## The ground at p for an animal of radius r. level 0: the ground alone (clean land, not water,
## not off the region: cheap, for the rays); 1: also junk pieces, mounds, outposts, fences and the
## prop grid; 2: also colliders (Fauna._props_blocked).
static func probe(fa: Fauna, a: Fauna.Animal, p: Vector3, r: float, level: int) -> int:
	var f: HexField = fa.world.field
	var h: int = fa._hex_at(p)
	if h < 0 or f.is_water(h) or (not f.is_clean(h) and f.hex_hub[h] == 0):
		return Probe.EDGE
	if Vector2(p.x - fa._lumi_pos.x, p.z - fa._lumi_pos.z).length() > float(fa._cfg.get("despawn_radius", 70.0)) - 6.0:
		return Probe.EDGE  # it would be gone before it set off
	if level < 1:
		return Probe.OK
	if not FaunaRules.spot_ok(f, fa._w(p), maxf(0.45, r + 0.1), false) or fa.near_outpost(p):
		return Probe.BLOCKED
	if f.layout and not FaunaSpace.layout_ok(f.layout, p, 0.6, a.kind == "cat"):
		return Probe.BLOCKED
	fa._ensure_space()
	if fa.space.blocked(p, r + 0.15):
		return Probe.BLOCKED
	if level >= 2:
		var g := Vector3(p.x, fa._ground_y(p), p.z)
		if fa._props_blocked(g, r + 0.05):
			return Probe.BLOCKED
	return Probe.OK


## Hook at the end of Fauna._spawn: a new ground animal in view or near Lumi walks in to its spot.
static func begin(fa: Fauna, a: Fauna.Animal) -> void:
	if fa.world == null or fa.world.get("field") == null:
		return
	if DevHooks.has("fauna-arrival-check"):
		Check.ensure(fa)
	if not (a.kind in KINDS) or a.hex < 0 or a.hold or fa.dense or DevHooks.has("fauna-look") or DevHooks.has("fauna-tour") or DevHooks.has("fauna-clip"):
		return
	var spot: Vector3 = a.pos
	var lumi_d: float = Vector2(spot.x - fa._lumi_pos.x, spot.z - fa._lumi_pos.z).length()
	var in_view: bool = fa._in_view(spot)
	var first: bool = is_first(fa, a)
	if not wants(a.kind, a.named, fa.age, in_view, lumi_d, first):
		return
	var t0: int = Time.get_ticks_usec()
	var rng := RandomNumberGenerator.new()  # its own dice: Fauna's draws stay as they were
	rng.seed = hash([a.key, fa.district_seed, int(fa.age * 10.0)])
	var r: float = FaunaSpace.radius_of(a.sp, a.kind) * a.size
	var ground := func(p: Vector3) -> int: return probe(fa, a, p, r, 0)
	var clear: float = LUMI_CLEAR if a.kind == "cat" else scare_r(a.kind) + 0.8
	# Coarse rays over the ground alone find the clean ground's edge; the best few are then walked
	# in fine steps with every check, and the start comes back to the last clear one.
	var cands: Array = starts(spot, fa._lumi_pos, ground, rng.randf() * TAU, MIN_D, MAX_D, RAY_M, DIRS, clear, rng.randf_range(11.0, 15.0))
	var t1: int = Time.get_ticks_usec()
	var pick: Dictionary = {}
	var tries: int = 0
	for c: Dictionary in cands:
		if tries >= TRIES:
			break
		tries += 1
		var good: float = _clear_length(fa, a, c, spot, r)
		if good >= MIN_D - 0.001:
			pick = c
			pick["edge"] = bool(c["edge"]) and good > float(c["dist"]) - 2.0
			pick["dist"] = good
			pick["start"] = spot + (c["dir"] as Vector3) * good
			pick["samples"] = int(round(good / STEP_M))
			break
	var w := Walk.new()
	w.sp = a.sp
	w.spot = spot
	w.first = first
	w.in_view = in_view
	w.cost_us = Time.get_ticks_usec() - t0
	w.rays_us = t1 - t0
	if pick.is_empty():
		Check.note_fallback(fa, a, w)  # no clear way in: it fades in on its spot as before
		return
	var s: Vector3 = pick["start"]
	s.y = fa._ground_y(s)
	w.start = s
	w.dist = float(pick["dist"])
	w.samples = int(pick["samples"])
	w.edge = bool(pick["edge"])
	w.pause_at = w.dist * rng.randf_range(0.35, 0.6)
	w.pause_len = rng.randf_range(1.4, 2.6)
	w.wait = minf(STAGGER_S * float(arriving(fa)), MAX_WAIT_S)
	w.speed = _speed(a)
	a.pos = s
	a.target = spot
	a.home = spot
	a.state = Fauna.St.WALK
	a.t = 0.0
	var to: Vector3 = spot - s
	a.yaw = atan2(-to.x, -to.z)
	a.fade = 0.0 if w.wait > 0.0 or fa._in_view(s) else 1.0
	a.rig_prev = Vector3.INF
	if a.anchor:
		a.anchor.position = s
	a.set_meta("arrive", w)
	Check.note_begin(fa, a, w)
	if DevHooks.has("fauna-arrival-cam"):
		_dev_cam(fa, w)


## No other of its species is about and none has been seen yet: its first return in this game.
static func is_first(fa: Fauna, a: Fauna.Animal) -> bool:
	if a.sp in fa.seen_list():
		return false
	for o: Fauna.Animal in fa.animals:
		if o != a and o.sp == a.sp and o.state != Fauna.St.LEAVE:
			return false
	return true


## How many animals are walking in right now.
static func arriving(fa: Fauna) -> int:
	var n: int = 0
	for o: Fauna.Animal in fa.animals:
		if o.has_meta("arrive"):
			n += 1
	return n


## How far out from the spot along a candidate's ray the way is clear with every check (junk,
## props, colliders), up to the candidate's start; the start must also be free of other animals.
## 0 when that is less than MIN_D.
static func _clear_length(fa: Fauna, a: Fauna.Animal, c: Dictionary, spot: Vector3, r: float) -> float:
	var dir: Vector3 = c["dir"]
	var good: float = clear_length(spot, dir, float(c["dist"]), func(p: Vector3) -> int: return probe(fa, a, p, r, 2))
	while good >= MIN_D - 0.001:
		var s: Vector3 = spot + dir * good
		s.y = fa._ground_y(s)
		if fa.spot_free(s, a.sp, a.kind, a, a.size):
			return good
		good -= STEP_M
	return 0.0


## How close Lumi may come before it bolts (the walker's and hopper's own numbers in fauna.gd).
static func scare_r(kind: String) -> float:
	match kind:
		"deer":
			return 5.5
		"hopper":
			return 3.5
	return 4.0


## Calm walking speeds (m/s), within the rigs' walk cycles (art/models/fauna/gaits.json) so feet
## do not slide.
static func _speed(a: Fauna.Animal) -> float:
	var own: Variant = FaunaRules.def(a.sp).get("pace")  # a slow one says so in its data
	if own != null:
		return float(own)
	match a.kind:
		"deer":
			return 0.75
		"cat":
			return 0.55
		"hopper":
			return 1.1
	return 0.8 if a.sp == "fennec" else 0.9


## Hook in Fauna._update: moves an arriving animal on. True while it is still on its way (the
## update is used up); false once its own behaviour takes over.
static func step(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	var w: Walk = a.get_meta("arrive") as Walk
	if w == null or a.state == Fauna.St.LEAVE:
		_end(a, w, "left")
		return false
	w.t += dt
	if w.wait > 0.0:  # waiting its turn, unseen
		w.wait -= dt
		a.fade = 0.0
		if w.wait <= 0.0 and not fa._in_view(a.pos):
			a.fade = 1.0
		return true
	# Lumi came close: its own behaviour takes over (a fox bolts, a cat comes to see him).
	var dl: float = fa._lumi_dist(a)
	if dl < 2.5 or (a.kind != "cat" and fa._scared(a, scare_r(a.kind))):
		_end(a, w, "scared")
		return false
	var left: float = Vector2(w.spot.x - a.pos.x, w.spot.z - a.pos.z).length()
	if not w.paused and left <= w.pause_at:
		w.paused = true
		w.pause_t = w.pause_len
	if w.pause_t > 0.0:  # stops once and looks about
		w.pause_t -= dt
		var k: float = w.pause_len - w.pause_t
		a.gait = lerpf(a.gait, 0.0, minf(dt * 6.0, 1.0))
		a.bob = lerpf(a.bob, 0.0, minf(dt * 10.0, 1.0))
		a.head_yaw = sin(k * 2.3) * 0.8 * clampf(k * 1.5, 0.0, 1.0) * clampf(w.pause_t * 1.5, 0.0, 1.0)
		a.head_pitch = lerpf(a.head_pitch, -0.2 if a.kind != "hopper" else -0.3, minf(dt * 3.0, 1.0))
		a.tail = lerpf(a.tail, 0.3, minf(dt * 3.0, 1.0))
		return true
	var arrived: bool = false
	match a.kind:
		"hopper":
			a.phase += dt * 7.0
			var air: float = maxf(sin(a.phase), 0.0)
			a.bob = air * 0.12
			a.gait = 0.7 * air
			arrived = fa._step(a, w.speed * (0.4 + air), dt, 0.2)
		"cat":
			arrived = fa._step(a, w.speed, dt, 0.1)
			a.phase += dt * 8.0
			a.gait = 0.42
			a.tail = 0.15
			fa._relax_head(a, dt)
		_:
			arrived = fa._step(a, w.speed, dt, 0.15)
			a.phase += dt * w.speed * (5.0 if a.kind == "deer" else 7.0)
			a.gait = lerpf(a.gait, 0.45, minf(dt * 5.0, 1.0))
			a.head_pitch = lerpf(a.head_pitch, 0.05, minf(dt * 2.0, 1.0))
			a.tail = 0.25 if a.kind == "quad" else 0.1
			fa._relax_head(a, dt)
	if arrived:
		left = Vector2(w.spot.x - a.pos.x, w.spot.z - a.pos.z).length()
		_end(a, w, "arrived" if left < 0.5 else "short")
		return true
	return true


## Hands the animal back to its own behaviour where it stands.
static func _end(a: Fauna.Animal, w: Walk, outcome: String) -> void:
	if a.has_meta("arrive"):
		a.remove_meta("arrive")
	if w == null:
		return
	w.outcome = outcome
	if outcome == "left":
		return
	a.home = a.pos
	a.target = a.pos
	a.bob = 0.0
	match a.kind:
		"cat":
			a.state = Fauna.St.SIT
			a.t = randf_range(3.0, 7.0)
		"deer":
			a.state = Fauna.St.GRAZE if outcome == "arrived" else Fauna.St.IDLE
			a.t = randf_range(3.0, 6.0)
		_:
			a.state = Fauna.St.IDLE
			a.t = randf_range(2.0, 5.0) if outcome == "arrived" else 0.3


# --- Dev ----------------------------------------------------------------------------------------

static var _cam_done: bool = false


## --fauna-arrival-cam[=SPECIES] (rendered clips): holds a camera side-on to the first walk in (of
## that species), far enough back to see the whole way: of a few spots either side, the one with
## the clearest view of the start, the middle and the spot, with nothing solid round the lens and
## Lumi not in its face.
static func _dev_cam(fa: Fauna, w: Walk) -> void:
	var want: String = DevHooks.get_s("fauna-arrival-cam", "1")
	if _cam_done or (want != "1" and want != w.sp):
		return
	_cam_done = true
	var to: Vector3 = w.spot - w.start
	to.y = 0.0
	var side: Vector3 = Vector3(-to.z, 0.0, to.x).normalized()
	var looks: Array[Vector3] = []
	for k: float in [0.1, 0.5, 0.9]:
		var q: Vector3 = w.start.lerp(w.spot, k)
		q.y = fa._ground_y(q) + 0.3
		looks.append(q)
	var mid: Vector3 = looks[1]
	var best := Vector3.INF
	var best_c: float = -1.0
	for sgn: float in [1.0, -1.0]:
		for dist: float in [maxf(7.5, to.length() * 0.55), maxf(9.5, to.length() * 0.7)]:
			for along: float in [0.0, -2.0, 2.0]:
				var e: Vector3 = mid + side * dist * sgn + to.normalized() * along
				e.y = fa._ground_y(e) + 2.6
				if Vector2(e.x - fa._lumi_pos.x, e.z - fa._lumi_pos.z).length() < 4.0:
					continue
				var c: float = 1.0
				for q2: Vector3 in looks:
					c = minf(c, fa._view_clear(fa._w(q2), fa._w(e)))
				if not _lens_clear(fa, fa._w(e), 2.5):
					c -= 0.5
				c -= dist * 0.005  # closer is a little better
				if c > best_c:
					best_c = c
					best = e
	if best == Vector3.INF:
		return
	var rc: Camera3D = fa.get_viewport().get_camera_3d()
	var c3 := Camera3D.new()
	c3.name = "ArrivalCam"
	c3.top_level = true
	if rc:
		c3.attributes = rc.attributes
		c3.environment = rc.environment
		c3.far = rc.far
	c3.near = 0.05
	c3.fov = 50.0
	fa.add_child(c3)
	var up: Vector3 = fa.global_basis.y.normalized()
	c3.global_transform = Transform3D(Basis.looking_at(fa._w(mid) - fa._w(best), up), fa._w(best))
	c3.current = true
	print("[arrival] camera on the %s walking in (%.1f m from its path, view score %.2f)" % [w.sp, Vector2(best.x - mid.x, best.z - mid.z).length(), best_c])


## Nothing with a collider within r of a world point (a wall beside the lens fills the frame).
static func _lens_clear(fa: Fauna, p: Vector3, r: float) -> bool:
	var w3: World3D = fa.get_world_3d()
	if w3 == null or w3.direct_space_state == null:
		return true
	var sph := SphereShape3D.new()
	sph.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.collision_mask = 1 | PhysLayers.PROP
	return w3.direct_space_state.intersect_shape(q, 1).is_empty()


# --- Dev check ----------------------------------------------------------------------------------

## --fauna-arrival-check[=S]: watches every walk-in and every bird landing, prints `[arrival]`
## lines, and quits after S seconds of Fauna time (exit 1 on a failure).
class Check:
	extends Node
	static var _on: Check = null
	var fa: Fauna
	var walks: Array = []  # [Animal, Walk, blocked steps, updates]
	var begun: int = 0
	var fallbacks: int = 0
	var fails: Array[String] = []
	var landings: int = 0
	var land_max: float = 0.0
	var land_sum: float = 0.0
	var land_step: float = 0.0  # the longest last-frame move of a landing bird
	var stayed: int = 0
	var _bird: Dictionary = {}  # animal id -> state last frame
	var _bird_pos: Dictionary = {}  # animal id -> where it was last frame
	var _bird_up: Dictionary = {}  # animal id -> when it took off
	var _end_s: float = 90.0
	var _done: bool = false

	static func ensure(p_fa: Fauna) -> void:
		if _on != null and is_instance_valid(_on):
			return
		var c := Check.new()
		c.name = "ArrivalCheck"
		c.fa = p_fa
		var s: float = DevHooks.get_f("fauna-arrival-check", 90.0)
		c._end_s = s if s > 1.0 else 90.0
		p_fa.add_child(c)
		_on = c
		print("[arrival] check on: quits after %.0f s of fauna time" % c._end_s)

	static func note_begin(p_fa: Fauna, a: Fauna.Animal, w: Walk) -> void:
		if _on == null or not is_instance_valid(_on) or _on.fa != p_fa:
			return
		_on.begun += 1
		_on.walks.append([a, w, 0, 0])
		print("[arrival] t=%.1f begin %s: start %.1f m out (%s), %d steps, path checked in %.1f ms (rays %.1f), %s%s%s, wait %.1f s, Lumi %.1f m from the spot" % [
			p_fa.age, w.sp, w.dist, "edge of the clean ground" if w.edge else "clear ground", w.samples, w.cost_us / 1000.0, w.rays_us / 1000.0,
			"in view" if w.in_view else "out of view", ", first of its kind" if w.first else "",
			"" if not p_fa._in_view(w.start) else ", start in view", w.wait,
			Vector2(w.spot.x - p_fa._lumi_pos.x, w.spot.z - p_fa._lumi_pos.z).length()])

	static func note_fallback(p_fa: Fauna, a: Fauna.Animal, w: Walk) -> void:
		if _on == null or not is_instance_valid(_on) or _on.fa != p_fa:
			return
		_on.fallbacks += 1
		print("[arrival] fade-in %s: no clear way in (%.1f ms), it fades in on its spot%s" % [a.sp, w.cost_us / 1000.0, " (first of its kind)" if w.first else ""])

	func _process(_delta: float) -> void:
		if _done or fa == null or not is_instance_valid(fa):
			return
		var live: Dictionary = {}
		for a: Fauna.Animal in fa.animals:
			live[a.get_instance_id()] = true
			if a.kind in ["bird", "heron"]:
				var was: int = int(_bird.get(a.get_instance_id(), -1))
				var prev: Vector3 = _bird_pos.get(a.get_instance_id(), a.pos)
				_bird_pos[a.get_instance_id()] = a.pos
				var up_s: float = fa.age - float(_bird_up.get(a.get_instance_id(), fa.age))
				if was == Fauna.St.FLY and a.state in [Fauna.St.PECK, Fauna.St.PERCH] and up_s < 0.3:
					stayed += 1  # took off with nowhere to go and settled back at once (not a landing)
				elif was == Fauna.St.FLY and a.state in [Fauna.St.PECK, Fauna.St.PERCH]:
					var v: float = a.vel.length()
					print("[arrival] bird %s lands after %.1f s in the air: %.2f m/s across, %.2f m/s down, last frame %.2f m" % [a.sp, up_s, Vector2(a.vel.x, a.vel.z).length(), -a.vel.y, prev.distance_to(a.pos)])
					landings += 1
					land_sum += v
					land_max = maxf(land_max, v)
					land_step = maxf(land_step, prev.distance_to(a.pos))
				if a.state == Fauna.St.FLY and was != Fauna.St.FLY:
					_bird_up[a.get_instance_id()] = fa.age
				_bird[a.get_instance_id()] = a.state
		var f: HexField = fa.world.field
		for e: Array in walks:
			var a2: Fauna.Animal = e[0]
			var w: Walk = e[1]
			if w.outcome == "" and not live.has(a2.get_instance_id()):
				w.outcome = "gone"
			if e.size() > 4:
				continue  # reported
			if w.outcome == "" and w.wait <= 0.0:
				e[3] = int(e[3]) + 1
				var r: float = FaunaSpace.radius_of(a2.sp, a2.kind) * a2.size * 0.8
				if not FaunaRules.spot_ok(f, fa._w(a2.pos), 0.2, false) or fa._props_blocked(a2.pos, r):
					e[2] = int(e[2]) + 1
					if int(e[2]) == 1:
						print("[arrival] BLOCKED %s stands in junk or a prop at %s (%.1f s in)" % [w.sp, str(a2.pos), w.t])
			if w.outcome != "":
				e.append(true)
				var line: String = "[arrival] t=%.1f %s %s: %.1f m in %.1f s (%d steps, %d updates, %d blocked)" % [fa.age, w.sp, w.outcome, w.dist, w.t, w.samples, int(e[3]), int(e[2])]
				print(line)
				if w.outcome == "short" or int(e[2]) > 0:
					fails.append(line)
		if fa.age >= _end_s:
			_finish()

	func _finish() -> void:
		_done = true
		var n: Dictionary = {}
		for e: Array in walks:
			var w: Walk = e[1]
			var oc: String = w.outcome if w.outcome != "" else "on its way"
			n[oc] = int(n.get(oc, 0)) + 1
			if w.outcome == "" and w.t > 60.0:
				fails.append("%s never arrived (%.1f s on its way)" % [w.sp, w.t])
		if int(n.get("arrived", 0)) == 0:
			fails.append("nothing walked in")
		print("[arrival] summary: %d walked in %s, %d faded in (no clear way); birds landed %d (touchdown %.2f m/s mean, %.2f max, last step %.2f m at most), %d stayed put" % [
			begun, str(n), fallbacks, landings, land_sum / maxf(1.0, float(landings)), land_max, land_step, stayed])
		if land_max > 1.0:
			fails.append("a bird came down hard (%.2f m/s)" % land_max)
		for s: String in fails:
			print("[arrival] FAIL ", s)
		print("[arrival] %s" % ("PASS" if fails.is_empty() else "FAIL"))
		get_tree().quit(0 if fails.is_empty() else 1)
