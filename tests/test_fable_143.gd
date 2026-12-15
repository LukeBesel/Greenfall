extends GutTest
## F143: bales that bounce and ricochet across the incinerator's intake, judged from the path
## they sweep between frames (systems/fable/f143/swept_intake.gd) and by today's rule (the real
## Depot.pad_contains on each frame's position). Paths are exact (tools/fable/f143/ricochet.gd)
## and shown to both rules at 30, 60 and 120 frames a second and four phases. Not played throws.

const Swept := preload("res://systems/fable/f143/swept_intake.gd")
const Ricochet := preload("res://tools/fable/f143/ricochet.gd")
const RATES := [30.0, 60.0, 120.0]
const PHASES := [0.0, 0.25, 0.5, 0.75]

var _radius: float
var _depot: Depot


func before_each() -> void:
	_radius = JunkCube.planet_radius
	JunkCube.planet_radius = 6400.0  # on the globe, as in the game: the plate's reach is 3 m up and down
	_depot = Depot.new()
	_depot.bare = true
	add_child_autofree(_depot)
	_depot.set_physics_process(false)
	_depot.position = Vector3(40, 2, -15)
	_depot.rotation = Vector3(0.2, 1.1, -0.15)  # a tilted pad: both rules work in the depot's own frame


func after_each() -> void:
	JunkCube.planet_radius = _radius


## Today's rule, as Depot._physics_process applies it: the first frame whose position is inside.
func _today(points: PackedVector3Array) -> int:
	for i: int in points.size():
		if _depot.pad_contains(_depot.global_transform.orthonormalized() * points[i]):
			return i
	return -1


func _throws(count: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	for k: int in count:
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(3.0, 9.0)
		var from := Vector3(cos(ang) * dist, rng.randf_range(0.8, 1.6), sin(ang) * dist)
		var flat := Vector3(rng.randf_range(-2.4, 2.4), 0.0, rng.randf_range(-2.4, 2.4)) - from
		flat.y = 0.0
		var o := {"from": from, "vel": flat.normalized() * rng.randf_range(3.0, 14.0) + Vector3(0, rng.randf_range(0.5, 8.0), 0),
			"bounce": rng.randf_range(0.3, 0.6)}
		if k % 3 == 0:
			o["wall_x"] = 2.6  # a wall just past the plate to come back off
		out.append(o)
	return out


## Runs every throw at every rate and phase through `rule` (a Callable on the frame positions).
## Returns per throw the set of answers it got.
func _answers(flights: Array, rule: Callable) -> Array:
	var out: Array = []
	for f: Dictionary in flights:
		var seen: Dictionary = {}
		for hz: float in RATES:
			for phase: float in PHASES:
				seen[int(rule.call(Ricochet.frames(f, hz, phase, 5.0))) >= 0] = true
		out.append(seen)
	return out


func test_swept_rule_separates_throws_and_does_not_depend_on_the_frame_rate() -> void:
	var sw := Swept.new()
	assert_eq(sw.radius, Depot.PAD_RADIUS, "the prototype uses the plate's real radius")
	var flights: Array = []
	var kinds: Array = []
	var tally: Dictionary = {}
	for o: Dictionary in _throws(400, 143):
		var f: Dictionary = Ricochet.flight(o)
		flights.append(f)
		kinds.append(Ricochet.verdict(f, sw.radius, sw.rim, sw.catch_y))
		tally[kinds.back()] = int(tally.get(kinds.back(), 0)) + 1
	var today: Array = _answers(flights, _today)
	var swept: Array = _answers(flights, sw.first_accept)
	var stat := {"today_flips": 0, "swept_flips": 0, "today_over": 0, "swept_over": 0, "today_in_missed": 0, "swept_in_missed": 0,
		"today_away": 0, "swept_away": 0, "swept_skim": 0}
	for i: int in flights.size():
		stat.today_flips += 1 if (today[i] as Dictionary).size() > 1 else 0
		stat.swept_flips += 1 if (swept[i] as Dictionary).size() > 1 else 0
		match str(kinds[i]):
			"over":
				stat.today_over += 1 if today[i].has(true) else 0
				stat.swept_over += 1 if swept[i].has(true) else 0
			"in":
				stat.today_in_missed += 1 if today[i].has(false) else 0
				stat.swept_in_missed += 1 if swept[i].has(false) else 0
			"away":
				stat.today_away += 1 if today[i].has(true) else 0
				stat.swept_away += 1 if swept[i].has(true) else 0
			"skim":
				stat.swept_skim += 1 if swept[i].has(true) and not swept[i].has(false) else 0
	gut.p("[f143] 400 throws x 3 rates x 4 phases: %s" % str(tally))
	gut.p("[f143] answer changes with rate or phase: today %d throws, swept %d" % [stat.today_flips, stat.swept_flips])
	gut.p("[f143] flew over the plate above catch height and landed elsewhere (%d): taken today %d, swept %d" % [tally.get("over", 0), stat.today_over, stat.swept_over])
	gut.p("[f143] landed on the inner plate (%d): missed today %d, swept %d" % [tally.get("in", 0), stat.today_in_missed, stat.swept_in_missed])
	for kind: String in ["in", "rim", "skim", "over", "away"]:
		assert_gt(int(tally.get(kind, 0)), 15, "the throws cover: %s" % kind)
	assert_eq(int(stat.swept_flips), 0, "swept: one answer per throw at every rate and phase")
	assert_gt(int(stat.today_flips), 0, "today: some answers change with the frame rate or phase")
	assert_eq(int(stat.swept_in_missed), 0, "swept: every bale that lands on the inner plate is taken")
	assert_eq(int(stat.today_in_missed), 0, "today's rule misses none of those either")
	assert_eq(int(stat.swept_over), 0, "swept: nothing is taken out of the air above catch height")
	assert_gt(int(stat.today_over), int(tally.over) / 2, "today: most bales flying over within 3 m are taken in mid air")
	assert_eq(int(stat.swept_away), 0)
	assert_eq(int(stat.today_away), 0)
	assert_eq(int(stat.swept_skim), int(tally.skim), "swept: a low pass over the inner plate is always taken")


## With the catch height at today's 3 m and no rim, the swept rule keeps today's generosity and
## only removes the dependence on where the frames fall.
func test_swept_rule_can_keep_today_s_reach_without_the_frame_dependence() -> void:
	var sw := Swept.new()
	sw.rim = 0.0
	sw.catch_y = Depot.INTAKE_HEIGHT
	sw.floor_y = -Depot.INTAKE_HEIGHT
	var flights: Array = []
	for o: Dictionary in _throws(400, 143):
		flights.append(Ricochet.flight(o))
	var today: Array = _answers(flights, _today)
	var swept: Array = _answers(flights, sw.first_accept)
	var flips := 0
	var disagree := 0
	var extra := 0
	for i: int in flights.size():
		flips += 1 if (swept[i] as Dictionary).size() > 1 else 0
		if (today[i] as Dictionary).size() == 1 and today[i] != swept[i]:
			disagree += 1
		if (today[i] as Dictionary).size() > 1 and swept[i].has(true):
			extra += 1
	gut.p("[f143] same reach as today (3 m, no rim): swept changes answer on %d throws, differs from a stable answer of today's on %d, settles %d of today's unstable ones as taken" % [flips, disagree, extra])
	assert_lt(flips, 3, "almost no dependence left (a chord between two frames can cut a corner of the cylinder)")
	assert_eq(disagree, 0, "wherever today's answer is stable, the swept rule gives the same")


## One ricochet that enters the space over the plate more than once: across it in the air, back
## off the wall, then down onto it. Today's rule takes it on the first crossing, in mid air, before it ever lands.
func test_a_ricochet_that_crosses_twice_is_taken_once_where_it_lands() -> void:
	var o := {"from": Vector3(-6.0, 1.2, 0.2), "vel": Vector3(9.0, 5.5, 0.0), "wall_x": 2.6, "wall_bounce": 0.5, "bounce": 0.4}
	var f: Dictionary = Ricochet.flight(o)
	var sw := Swept.new()
	assert_eq(Ricochet.verdict(f, sw.radius, sw.rim, sw.catch_y), "in")
	var first_touch: Dictionary = (f.contacts as Array)[0]
	assert_lt(Vector2(first_touch.at.x, first_touch.at.z).length(), sw.radius - sw.rim, "it lands on the inner plate")
	for hz: float in RATES:
		for phase: float in PHASES:
			var pts: PackedVector3Array = Ricochet.frames(f, hz, phase, 5.0)
			var crossings: int = 0
			var inside := false
			for p: Vector3 in pts:
				var now: bool = Vector2(p.x, p.z).length() <= sw.radius
				crossings += 1 if now and not inside else 0
				inside = now
			assert_gt(crossings, 1, "it comes over the plate more than once")
			var i_today: int = _today(pts)
			var i_swept: int = sw.first_accept(pts)
			assert_gt(i_swept, 0)
			var t_today: float = (i_today + phase) / hz
			var t_swept: float = (i_swept + phase) / hz
			assert_lt(t_today, 0.6, "today: taken %0.2f s after the throw, still rising over the plate" % t_today)
			assert_gt(pts[i_today].y, sw.catch_y, "at %.1f m above the pad" % pts[i_today].y)
			# Swept: taken on its way down onto the plate, in the last tenth of a second before it lands.
			assert_between(t_swept, float(first_touch.t) - 0.1, float(first_touch.t) + 1.5 / hz, "swept: taken as it comes down (%.2f s, lands %.2f s)" % [t_swept, first_touch.t])
			assert_lt(pts[i_swept].y, sw.catch_y, "below the catch height")
			assert_gt(t_swept, t_today + 0.5, "well after today's rule")
			# Later crossings of the same bale do not take it again.
			var again: int = 0
			for i: int in range(1, pts.size()):
				again += 1 if sw.crosses(pts[i - 1], pts[i]) else 0
			assert_gt(again, 0)
			assert_eq(sw.first_accept(pts), i_swept, "one acceptance, the first")


func test_span_geometry() -> void:
	var sw := Swept.new()
	var r: float = sw.radius - sw.rim
	assert_true(sw.crosses(Vector3(-3, 0.3, 0), Vector3(3, 0.3, 0)), "a roll straight across")
	assert_false(sw.crosses(Vector3(-3, 0.3, r + 0.01), Vector3(3, 0.3, r + 0.01)), "past the rim")
	assert_true(sw.crosses(Vector3(-3, 0.3, r - 0.01), Vector3(3, 0.3, r - 0.01)), "just inside it")
	assert_false(sw.crosses(Vector3(-3, sw.catch_y + 0.01, 0), Vector3(3, sw.catch_y + 0.01, 0)), "over the catch height")
	assert_true(sw.crosses(Vector3(0, 5, 0), Vector3(0, 0.25, 0)), "dropped straight in")
	assert_true(sw.crosses(Vector3(0.2, 0.25, 0.1), Vector3(0.2, 0.25, 0.1)), "at rest on the plate")
	assert_false(sw.crosses(Vector3(5, 0.25, 0), Vector3(5, 0.25, 0)), "at rest beside it")
	# A fast pass whose two frames are both outside still counts: the chord is what is tested.
	assert_true(sw.crosses(Vector3(-2.5, 0.4, 0.5), Vector3(2.5, 0.4, 0.5)))
	assert_false(_depot.pad_contains(_depot.global_transform.orthonormalized() * Vector3(-2.5, 0.4, 0.5)))
	assert_false(_depot.pad_contains(_depot.global_transform.orthonormalized() * Vector3(2.5, 0.4, 0.5)), "today's rule sees neither frame")
	var s: Array = sw.span(Vector3(-3, 0.3, 0), Vector3(3, 0.3, 0))
	assert_almost_eq(float(s[0]), (3.0 - r) / 6.0, 1e-6)
	assert_almost_eq(float(s[1]), (3.0 + r) / 6.0, 1e-6)
