extends GutTest
## F118: does the part detector's target oscillate under rapid scanning, and a hysteresis that
## stops it (systems/fable/f118/sticky_target.gd). The game's own PartDetector node runs frame by
## frame on the real Verdance ground (tools/fable/f118/scan.gd). Full run: tools/fable/f118/scan.tscn.

const Scan := preload("res://tools/fable/f118/scan.gd")
const Sticky := preload("res://systems/fable/f118/sticky_target.gd")

var s: Scan
var _step: Variant


func before_all() -> void:
	_step = GameState.flags.get("tutorial_step")
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()  # the detector listens after the checklist
	s = Scan.new()
	s.build(self)


func after_all() -> void:
	s.free_all()
	s = null
	if _step == null:
		GameState.flags.erase("tutorial_step")
	else:
		GameState.flags["tutorial_step"] = _step


## Counterexample on the real ground: between any two parts, 5 cm of movement either way flips
## the game's target every frame; where rarities differ the reading and the 50% call-out flip too.
func test_the_games_target_flips_every_frame_on_a_midline_and_the_sticky_one_never() -> void:
	var r := s.jitter_sweep(0, 16)
	gut.p(str(r))
	assert_gt(int(r.pairs), 80)
	assert_eq(int(r.game_flip_every_frame), int(r.pairs), "every midline oscillates in the game")
	assert_gt(int(r.game_strong_flicker), 0, "and on some the HUD call-out flickers with it")
	assert_gt(float(r.game_jump_max), 0.15, "the reading jumps between a common and a rare part")
	assert_eq(int(r.sticky_switches), 0)
	assert_eq(int(r.sticky_strong_flips), 0)


func test_a_lumi_who_stands_still_never_switches() -> void:
	var p: Array = s.pairs(2, 40)[0]
	var st := Sticky.new(s.c.field)
	var first := int(st.update(p[2], s.c.range_at(2)).target)
	assert_true(first == int(p[0]) or first == int(p[1]))
	for _i: int in 120:
		assert_eq(int(st.update(p[2], s.c.range_at(2)).target), first)


## Measured bound on a run at Lumi's speed: the held part is never more than the margin farther
## than the nearest, no dig is lost, and holds are never shorter than margin / speed.
func test_on_a_run_the_hold_costs_at_most_the_margin_and_no_dig() -> void:
	var r := s.circle_sweep(2, 12)
	gut.p(str(r))
	assert_gt(int(r.game_switches), 50)
	assert_lte(int(r.sticky_switches), int(r.game_switches))
	assert_lte(float(r.stale_max_m), Sticky.MARGIN_MAX_M + 0.001)
	assert_eq(int(r.lost_dig_frames), 0, "a part in dig range is always the target")
	assert_lte(int(r.sticky_short_holds), int(r.game_short_holds))
	assert_gte(float(r.sticky_shortest_s), Sticky.MARGIN_MIN_M / Scan.SPEED - 1.0 / Scan.FPS, "the proved floor between two switches")
	assert_gt(float(r.sticky_shortest_s), float(r.game_shortest_s))
	assert_lte(int(r.sticky_strong_flips), int(r.game_strong_flips))


func test_standing_on_a_part_always_selects_it() -> void:
	var f := s.c.field
	var r := s.c.range_at(0)
	var checked := 0
	for p: Array in s.pairs(0, 12):
		if f.part_distance(int(p[0]), f.part_pos[int(p[1])]) < 2.0 * Sticky.MARGIN_MIN_M + 0.1:
			continue
		var st := Sticky.new(f)
		st.held = int(p[0])
		assert_eq(int(st.update(f.part_pos[int(p[1])], r).target), int(p[1]))
		checked += 1
	assert_gt(checked, 50)


func test_pickup_range_and_event_expiry_release_at_once() -> void:
	var f := s.c.field
	var r := s.c.range_at(2)
	var p: Array = s.pairs(2, 40)[0]
	var a := int(p[0])
	var b := int(p[1])
	var near_a: Vector3 = s._ground((p[2] as Vector3).normalized() - (p[3] as Vector3) * (0.5 / s.c.g.globe.grid.radius_m))
	var st := Sticky.new(f)
	assert_eq(int(st.update(near_a, r).target), a)
	# Pickup: the very next frame reads the other part.
	f.part_found[a] = 1
	var after := st.update(near_a, r)
	assert_eq(st.why, "found")
	assert_ne(int(after.target), a)
	assert_true(bool(after.switched))
	f.part_found[a] = 0
	# Range: one frame out of range and the hold is gone, with no reading left over.
	st = Sticky.new(f)
	st.held = a
	st.strong = true
	var away: Vector3 = s._ground(f.part_pos[a].normalized() + SphereGrid.frame(f.part_pos[a].normalized()).x * ((r + 0.5) / s.c.g.globe.grid.radius_m))
	var gone := st.update(away, r)
	assert_ne(int(gone.target), a)
	assert_true(st.why == "range" or st.why == "first")
	if int(gone.target) < 0:
		assert_false(bool(gone.strong))
	# A rare signal's part is held while its beam is up, even with the other part nearer.
	st = Sticky.new(f)
	var near_b: Vector3 = s._ground((p[2] as Vector3).normalized() + (p[3] as Vector3) * (1.0 / s.c.g.globe.grid.radius_m))
	assert_eq(f.nearest_part(near_b, r), b)
	assert_eq(int(st.update(near_b, r, a).target), a, "the detector and the beam name the same part")
	assert_eq(st.why, "event")
	assert_eq(int(st.update(near_b, r, a).target), a)
	# Expiry: the frame the event ends, the hold ends.
	var over := st.update(near_b, r, -1)
	assert_eq(st.why, "event_over")
	assert_eq(int(over.target), b)
	# Pickup of the event's part while it is held.
	st = Sticky.new(f)
	st.update(near_b, r, a)
	f.part_found[a] = 1
	assert_eq(int(st.update(near_b, r, a).target), b)
	assert_eq(st.why, "found")
	f.part_found[a] = 0


## With a rare signal up, the game's detector calls out other parts on the way to the beam.
## Also recorded here for the rare signal's owner: its pick measures on the flat x/z plane.
func test_on_the_way_to_a_rare_signal_the_game_names_other_parts() -> void:
	var r := s.event_sweep(2, 8)
	gut.p(str(r))
	assert_gt(int(r.runs), 10)
	assert_gt(int(r.game_runs_called_elsewhere), 0)
	assert_gt(int(r.game_frames_off_the_beam_in_range), 0, "in range of the beam's part the game still reads another")
	assert_eq(int(r.sticky_left_the_beam), 0, "once the beam's part is heard it is held to the end")
	assert_gt(float(r.pick_ground_max_m), 60.0, "a pick 'about 25 m away' by x/z can be far over the ground")
