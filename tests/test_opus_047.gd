extends GutTest
## O047: remove or disturb the nearest requested robot while it routes to a
## painted zone, through real SphereCrew calls. docs/opus/O047.md; probe in
## tools/opus/o047/despawn_probe.gd; prototype fix in systems/opus/o047/.
##   - transfer (rocket), transfer and back, save round trip, lowering the
##     count, transferring a sweeper: the request is reassigned within one
##     assignment period, never exceeded, no orphan claim, no ghost job;
##   - D1: erasing the tile the requested robot drives to leaves the zone one
##     robot short until that (now unpainted) job is done;
##   - D2: painting one more tile silently cancels a manual dispatch the
##     player gave a requested robot.

const Probe := preload("res://tools/opus/o047/despawn_probe.gd")
const Fixed := preload("res://systems/opus/o047/o047_crew.gd")
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]

var _g: SphereGrid


func before_all() -> void:
	_g = Probe.new_grid()


## A seeded case: [team, want, patch].
static func case_of(s: int, kind: String) -> Array[int]:
	var r := RandomNumberGenerator.new()
	r.seed = s * 7919
	var team := r.randi_range(3, 6)
	var want := r.randi_range(1, mini(3, team - 1))
	if kind == "lower":
		want = maxi(want, 2)
	return [team, want, r.randi_range(want, want + 3)]


func _run(s: int, kind: String, script: Script = null, after_s: float = 40.0) -> Probe:
	var c := case_of(s, kind)
	var p := Probe.new()
	add_child(p.build(_g, s, c[0], c[1], c[2], script))
	if not p.arm():
		p.faults.append("unarmed")
		return p
	p.act(kind)
	p.run_after(after_s)
	gut.p("[o047] %s%s seed %d team %d want %d patch %d: %s short_ticks %d last %.1f" % [kind, " (fixed)" if script else "", s, c[0], c[1], c[2], p.summary(), p.c4_ticks, p.c4_last])
	return p


static func _of(p: Probe, codes: Array) -> Array[String]:
	var out: Array[String] = []
	for f: String in p.faults:
		for code: String in codes:
			if f.contains(" %s " % code) or f == code:
				out.append(f)
	return out


## Production removal paths keep the request whole.
func test_removal_paths_keep_the_requested_count() -> void:
	for kind: String in ["transfer", "round_trip", "reload", "lower"]:
		for s: int in SEEDS:
			var p := _run(s, kind)
			assert_eq(p.faults, [] as Array[String], "%s seed %d" % [kind, s])
			if kind == "transfer":
				for c: int in p.crew._claimed:
					assert_false(p.zone_cells.has(c) and str(p.crew._claimed[c]) == p.victim_name, "no claim left behind")
			p.crew.free()


## A cleaner sweeping beside a finished patch leaves that yard when moved.
func test_transferred_sweeper_leaves_its_old_patch() -> void:
	for s: int in range(1, 7):
		var p := Probe.new()
		add_child(p.build(_g, s, 4, 0, 1))
		assert_true(p.arm_sweeper(), "seed %d has a sweeper" % s)
		p.act("transfer_sweeper")
		p.run_after(60.0)
		assert_eq(p.faults, [] as Array[String], "seed %d" % s)
		for k: String in ["sweep_near", "sweep_area", "stay_at"]:
			assert_false(p.victim.has(k), "seed %d drops %s" % [s, k])
		p.crew.free()


## D1 on the base: erasing the requested robot's target tile while it drives
## there leaves the zone short for the whole 40 s window on 5 of 8 seeds (the
## other three are one- or two-tile patches whose last open tile it was).
func test_d1_erasing_its_tile_leaves_the_zone_short() -> void:
	var short := 0
	for s: int in SEEDS:
		var p := _run(s, "erase_job")
		assert_eq(_of(p, ["C1", "C2", "C3", "C5", "C7", "C8"]), [] as Array[String], "seed %d" % s)
		if p.c4_ticks > 0:
			short += 1
		p.crew.free()
	assert_eq(short, 5, "seeds 1, 2, 3, 7, 8 run short")


func test_d1_fixed_the_zone_keeps_its_count() -> void:
	for s: int in SEEDS:
		var p := _run(s, "erase_job", Fixed)
		assert_eq(p.faults, [] as Array[String], "seed %d" % s)
		p.crew.free()


## D1, minimal: seed 8, three cleaners, one requested, a two-tile patch.
## Base: the zone has nobody on it for 65.5 s after the erase.
func test_d1_minimal_seed_8() -> void:
	for fixed: bool in [false, true]:
		var p := _run(8, "erase_job", Fixed if fixed else null, 120.0)
		if fixed:
			assert_eq(p.c4_ticks, 0, "fixed: the robot turns to the other tile")
		else:
			assert_gt(p.c4_last, 60.0, "base: still short a minute later")
		p.crew.free()


## D2 on the base: the player sends the requested robot to an unpainted block;
## painting one more tile on the zone cancels that order (8 of 8 seeds).
func test_d2_repaint_cancels_a_manual_dispatch() -> void:
	var dropped := 0
	for s: int in SEEDS:
		var p := _run(s, "order_away_repaint")
		assert_eq(_of(p, ["C1", "C2", "C3", "C5", "C7"]), [] as Array[String], "seed %d" % s)
		if not _of(p, ["C8"]).is_empty():
			dropped += 1
		p.crew.free()
	assert_eq(dropped, SEEDS.size())


func test_d2_fixed_manual_dispatch_survives_a_new_stroke() -> void:
	for s: int in SEEDS:
		var p := _run(s, "order_away_repaint", Fixed)
		assert_eq(_of(p, ["C1", "C2", "C3", "C5", "C7", "C8"]), [] as Array[String], "seed %d" % s)
		p.crew.free()


## Design note, not a defect: a manual dispatch outside the zone keeps the
## robot "called", so the zone runs one short until that job ends (base and
## fixed alike; "a pinned waypoint wins"). Never over the count.
func test_manual_dispatch_never_exceeds_the_count() -> void:
	for script: Script in [null, Fixed]:
		for s: int in SEEDS:
			var p := _run(s, "order_away", script)
			assert_eq(_of(p, ["C1", "C2", "C3", "C5", "C7", "C8"]), [] as Array[String], "seed %d" % s)
			p.crew.free()


## The prototype changes nothing on the clean paths.
func test_fixed_keeps_the_removal_paths_whole() -> void:
	for kind: String in ["transfer", "round_trip", "reload", "lower"]:
		for s: int in SEEDS:
			var p := _run(s, kind, Fixed)
			assert_eq(p.faults, [] as Array[String], "%s seed %d" % [kind, s])
			p.crew.free()
