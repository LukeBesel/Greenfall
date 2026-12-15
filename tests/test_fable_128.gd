extends GutTest
## [F128] Safe landing offsets (systems/fable/f128/landing_offsets.gd) against
## the game's own ship solids (HubHop.solid_shape of every ShipModel look),
## the far yard's machine spots (FarYard.SPOTS) and bale-sized discs.

const LandingOffsets := preload("res://systems/fable/f128/landing_offsets.gd")
const PAD := Vector2(0.0, -6.5)  # the Verdance pad in the site frame (measured in the game, docs/fable/F128.md)
const CASES: int = 400

var _outlines: Dictionary = {}  # look -> PackedVector2Array


func before_all() -> void:
	for look: int in range(1, ShipTiers.MAX_LOOK + 1):
		var ship := ShipModel.new()
		add_child(ship)
		ship.refit(look)
		_outlines[look] = LandingOffsets.outline_of(HubHop.solid_shape(ship).get_faces())
		ship.free()


func _solver(look: int) -> RefCounted:
	var lo := LandingOffsets.new()
	lo.outline = _outlines[look]
	return lo


func _far_yard() -> Array:
	var out: Array = []
	for id: String in FarYard.ORDER:
		var sp: Array = FarYard.SPOTS[id]
		out.append(LandingOffsets.box(Vector2((sp[0] as Vector3).x, (sp[0] as Vector3).z), sp[2], float(sp[1])))
	out.append(LandingOffsets.disc(Vector2(FarYard.DEPOT_AT.x, FarYard.DEPOT_AT.z), SiteReach.foot("depot")))
	out.append(LandingOffsets.disc(Vector2(FarYard.BIN_AT.x, FarYard.BIN_AT.z), SiteReach.foot("bin")))
	return out


## A second opinion that shares no code with the solver's overlap test:
## dense points on every obstacle's rim and inside it, tested against the
## ship's outline, and the ship's own points against each obstacle.
func _ship_hits(lo: RefCounted, pos: Vector2, obstacles: Array) -> bool:
	var hull: PackedVector2Array = lo.ship_at(pos, 0.0)
	for o: Dictionary in obstacles:
		var shape: PackedVector2Array = LandingOffsets.shape_of(o)
		var centre := Vector2.ZERO
		for q: Vector2 in shape:
			centre += q / float(shape.size())
		for k: int in shape.size():
			var a := shape[k]
			var b := shape[(k + 1) % shape.size()]
			for t: int in 12:
				var rim := a.lerp(b, float(t) / 12.0)
				for inward: float in [0.0, 0.5, 1.0]:
					if Geometry2D.is_point_in_polygon(rim.lerp(centre, inward), hull):
						return true
		for k: int in hull.size():
			for t: int in 12:
				if Geometry2D.is_point_in_polygon(hull[k].lerp(hull[(k + 1) % hull.size()], float(t) / 12.0), shape):
					return true
	return false


func test_the_real_ship_outlines_and_the_room_the_yard_keeps_for_them() -> void:
	var over: Array[int] = []
	for look: int in _outlines:
		var reach := 0.0
		var half_span := 0.0
		for p: Vector2 in _outlines[look]:
			reach = maxf(reach, p.length())
			half_span = maxf(half_span, absf(p.x))
		gut.p("[f128] look %d: solid reach %.2f m, half span %.2f m, %d outline points" % [look, reach, half_span, (_outlines[look] as PackedVector2Array).size()])
		assert_gt(reach, 2.0)
		assert_lte(reach, HubHop.SOLID_REACH_M + 0.01, "the solid is cut at SOLID_REACH_M")
		if reach > FarYard.ROCKET_R:
			over.append(look)
	# FarYard keeps ROCKET_R (3.5 m) round the pad when it places machines on
	# prefab planets. Every look's solid reaches further than that.
	gut.p("[f128] looks whose solid reaches past FarYard.ROCKET_R %.1f m: %s" % [FarYard.ROCKET_R, str(over)])
	assert_eq(over.size(), _outlines.size(), "measured: the yard's rocket room is smaller than every ship")


func test_the_verdance_far_yard_is_safe_for_every_look() -> void:
	for look: int in _outlines:
		var lo := _solver(look)
		assert_eq(lo.fault(PAD, 0.0, _far_yard()), "", "look %d lands clear of the machine spots" % look)
		assert_eq(lo.fault(PAD, 0.0, _far_yard(), true), "", "look %d, carrying a bale" % look)
		assert_false(_ship_hits(lo, PAD, _far_yard()))


## Seeded cases: the far yard plus one new machine (a Bot Bay sized box at a
## random place and turn within 6 m of the pad) and one to three bales. Every
## answer is checked by the second opinion; the longest move is the bound.
func test_generated_overlaps_get_a_safe_offset() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 128
	var blocked := 0
	var solved := 0
	var unsolved := 0
	var worst := 0.0
	var sum := 0.0
	var by_fault := {}
	for n: int in CASES:
		var look := 1 + n % _outlines.size()
		var lo := _solver(look)
		var things := _far_yard()
		var at := PAD + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 6.0)
		things.append(LandingOffsets.box(at, (FarYard.SPOTS["bot_bay"] as Array)[2], rng.randf() * TAU))
		for b: int in rng.randi_range(1, 3):
			things.append(LandingOffsets.disc(PAD + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 7.0), lo.bale_r))
		var carrying := n % 2 == 0
		var res: Dictionary = lo.plan(PAD, 0.0, things, carrying)
		if res.fault == "":
			assert_false(_ship_hits(lo, PAD, things), "case %d: a pad called safe is clear" % n)
			continue
		blocked += 1
		var kind := str(res.fault).get_slice(":", 0)
		by_fault[kind] = int(by_fault.get(kind, 0)) + 1
		if not res.found:
			unsolved += 1
			continue
		solved += 1
		worst = maxf(worst, float(res.moved_m))
		sum += float(res.moved_m)
		assert_eq(lo.fault(res.pos, 0.0, things, carrying), "", "case %d: the offered pad passes every rule" % n)
		assert_false(_ship_hits(lo, res.pos, things), "case %d: the offered pad is clear by the second opinion" % n)
		var step: Vector2 = LandingOffsets.to_site(res.pos, 0.0, lo.step_off)
		for o: Dictionary in things:
			assert_false(Geometry2D.is_point_in_polygon(step, LandingOffsets.shape_of(o)), "case %d: Lumi does not step into a thing" % n)
	gut.p("[f128] %d cases: %d blocked (%s), %d solved, %d without a safe pad within %.1f m; moved %.2f m on average, %.1f m at most" % [
		CASES, blocked, str(by_fault), solved, unsolved, LandingOffsets.new().max_offset_m, sum / maxf(1.0, float(solved)), worst])
	assert_gt(blocked, CASES / 4, "the cases do block the usual pad")
	assert_eq(unsolved, 0, "every blocked case has a safe pad nearby")


func test_same_input_gives_the_same_offset() -> void:
	var lo := _solver(1)
	var things := _far_yard()
	things.append(LandingOffsets.box(LandingOffsets.to_site(PAD, 0.0, lo.step_off), (FarYard.SPOTS["bot_bay"] as Array)[2]))
	var a: Dictionary = lo.plan(PAD, 0.0, things, true)
	var b: Dictionary = lo.plan(PAD, 0.0, things, true)
	assert_true(a.found)
	assert_eq(str(a.fault).get_slice(":", 0), "step")
	assert_eq(a.offset, b.offset)
	assert_eq(a.tried, b.tried)


func test_a_walled_in_pad_is_reported_not_forced() -> void:
	var lo := _solver(1)
	lo.max_offset_m = 3.0
	lo.allowed = func(p: Vector2) -> bool: return p.distance_to(PAD) < 1.0  # no ground to move to
	var things: Array = [LandingOffsets.disc(PAD + Vector2(1.0, 0.0), 0.5)]
	var res: Dictionary = lo.plan(PAD, 0.0, things)
	assert_false(res.found, "no safe pad is offered when none exists")
	assert_eq(res.offset, Vector2.ZERO)


func test_exit_space_and_bale_room_are_their_own_rules() -> void:
	var lo := _solver(1)
	var step: Vector2 = LandingOffsets.to_site(PAD, 0.0, lo.step_off)
	# A ring of posts round the step-off spot: free to stand, nowhere to go.
	var ring: Array = []
	for k: int in 12:
		ring.append(LandingOffsets.disc(step + Vector2.from_angle(TAU * k / 12.0) * 1.5, 0.35))
	var f: String = lo.fault(PAD, 0.0, ring)
	assert_true(f == "exit" or f.begins_with("ship"), "a fenced step-off spot is not safe (%s)" % f)
	# Bales all round at arm's length: he can walk out but cannot put one down.
	lo.lane_m = 0.4
	lo.exit_m = 1.0
	var bales: Array = []
	for k: int in 16:
		bales.append(LandingOffsets.disc(step + Vector2.from_angle(TAU * k / 16.0) * lo.drop_reach_m, 0.2))
	var bare: String = lo.fault(PAD, 0.0, bales)
	var loaded: String = lo.fault(PAD, 0.0, bales, true)
	gut.p("[f128] ring of posts: %s; bales at arm's length: empty-handed '%s', carrying '%s'" % [f, bare, loaded])
	assert_ne(loaded, "", "carrying a bale needs a free spot to put it down")
