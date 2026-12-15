extends GutTest
## F150: a named area that lies partly inside Juno's signal. The real crew, command view and
## signal mask on a small planet; the real town runs in the game (tools/fable/f150/straddle.tscn).

const Scope := preload("res://systems/fable/f150/section_scope.gd")
const SignalNetwork := preload("res://systems/fable/f056/signal_network.gd")
const HOME := 100

var _g: SphereGrid
var _t: SphereTerrain
var _flags: Dictionary


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME])
	crew.rings = 14
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[HOME])
	crew.focus = lumi
	return crew


## The live command view with the live mask: Lumi alone at HOME with tower tier `tier`.
func _cmd(crew: SphereCrew, tier: int) -> SphereCommand:
	var cmd := SphereCommand.new()
	cmd.crew = crew
	cmd.grid = _g
	cmd.surface = crew.surface
	add_child_autofree(cmd)
	cmd.set_process(false)
	cmd.coverage = SignalNetwork.new(_g).mask([], _g.centers[HOME], tier)
	return cmd


func _where(crew: SphereCrew) -> Callable:
	return func(u: Dictionary) -> int: return _g.cell_at(crew.unit_dir(u))


func test_counts_split_an_area_at_the_edge() -> void:
	var crew := _crew()
	var cmd := _cmd(crew, 0)
	var area := PackedInt32Array(_g.cells_around(HOME, 12))
	var rng := RandomNumberGenerator.new()
	rng.seed = 150
	for c: int in area:
		if rng.randf() < 0.3:
			crew.cells.set_state(c, 1)
	crew.cells.state[area[5]] = Scope.WATER
	var s: Dictionary = Scope.count(area, crew.cells, cmd.in_signal)
	var n := 0
	var ok := 0
	var n_in := 0
	var ok_in := 0
	for c: int in area:
		if crew.cells.state[c] == 5:
			continue
		n += 1
		ok += int(not crew.cells.is_dirty(c))
		if cmd.coverage.covers(c):
			n_in += 1
			ok_in += int(not crew.cells.is_dirty(c))
	assert_eq([s.n, s.ok, s.n_in, s.ok_in, s.n_out], [n, ok, n_in, ok_in, n - n_in])
	assert_true(Scope.straddles(s), "12 rings of 10 m tiles reach past a 60 m signal")
	assert_gt(ok, ok_in, "some cleaned tiles lie past the edge")
	assert_eq(Scope.line(s), {"ok": ok_in, "n": n_in, "partial": true}, "the line counts only what is in signal and says it is partial")
	# cleaning a hidden tile changes the whole-area count and not the line
	var hidden := -1
	for c: int in area:
		if not cmd.in_signal(c) and crew.cells.is_dirty(c):
			hidden = c
			break
	crew.cells.set_state(hidden, 1)
	var after: Dictionary = Scope.count(area, crew.cells, cmd.in_signal)
	assert_eq(after.ok, s.ok + 1)
	assert_eq(Scope.line(after), Scope.line(s), "work past the edge does not move the line")
	# all in signal: the plain whole count; none in signal: nothing
	var whole: Dictionary = Scope.line(Scope.count(area, crew.cells, func(_c: int) -> bool: return true))
	assert_eq(whole, {"ok": after.ok, "n": after.n, "partial": false})
	assert_eq(Scope.line(Scope.count(area, crew.cells, func(_c: int) -> bool: return false)), {})


func test_an_order_never_takes_a_hidden_robot_even_when_it_is_nearer() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1500
	var sent := 0
	var hidden_nearer := 0
	for round: int in 30:
		var crew := _crew()
		var cmd := _cmd(crew, 0)
		var area: Array = _g.cells_around(HOME, 12)
		var inside: Array = area.filter(func(c: int) -> bool: return cmd.in_signal(c) and c != HOME)
		var outside: Array = area.filter(func(c: int) -> bool: return not cmd.in_signal(c))
		var seen: Dictionary = crew.spawn("scoopie", 0, inside[rng.randi() % inside.size()], HOME, "Seen")
		var hid: Dictionary = crew.spawn("scoopie", 0, outside[rng.randi() % outside.size()], HOME, "Hidden")
		assert_true(cmd.worker_visible(seen) and not cmd.worker_visible(hid))
		var dest: int = inside[rng.randi() % inside.size()]
		var d_seen: float = crew.zone_dist_m(seen, {dest: true})
		var d_hid: float = crew.zone_dist_m(hid, {dest: true})
		var mine: Dictionary = Scope.pick(crew.hub_robots(HOME), dest, _where(crew), cmd.in_signal,
			func(u: Dictionary) -> float: return crew.zone_dist_m(u, {dest: true}), SphereCrew.NO_ZONE_ROUTE_M)
		var got: Dictionary = cmd.order_nearest(dest)
		if got.is_empty():
			continue
		sent += 1
		hidden_nearer += int(d_hid < d_seen)
		assert_true(is_same(got, seen), "round %d: the robot sent is the one on the map" % round)
		assert_true(is_same(mine, got), "round %d: the isolated matcher agrees with the live one" % round)
		assert_eq(int(hid["job"]), -1)
		# a tile past the edge is no destination, for either matcher
		var far: int = outside[rng.randi() % outside.size()]
		assert_true(cmd.order_nearest(far).is_empty())
		assert_true(Scope.pick(crew.hub_robots(HOME), far, _where(crew), cmd.in_signal, func(_u: Dictionary) -> float: return 1.0).is_empty())
		# by hand: the hidden robot refuses with the signal line and keeps no job
		cmd._dispatch(inside[0], hid)
		assert_eq(cmd.dispatch_hint, cmd.signal_hint())
		assert_eq(int(hid["job"]), -1)
	assert_gt(sent, 20, "most rounds send a robot")
	assert_gt(hidden_nearer, 3, "and in several the hidden robot was the closer one")


func test_numbers_and_names_for_a_crew_split_by_the_edge() -> void:
	var crew := _crew()
	var cmd := _cmd(crew, 0)
	var area: Array = _g.cells_around(HOME, 12)
	var inside: Array = area.filter(func(c: int) -> bool: return cmd.in_signal(c) and c != HOME)
	var outside: Array = area.filter(func(c: int) -> bool: return not cmd.in_signal(c))
	var seen: Dictionary = crew.spawn("scoopie", 0, inside[0], HOME, "Seen")
	var hid_a: Dictionary = crew.spawn("scoopie", 0, outside[0], HOME, "Hidden A")
	crew.spawn("scoopie", 0, outside[outside.size() - 1], HOME, "Hidden B")
	var split: Dictionary = Scope.crew(crew.hub_robots(HOME), _where(crew), cmd.in_signal)
	assert_eq(split.shown.size(), 1)
	assert_true(is_same(split.shown[0], seen))
	assert_eq(split.hidden, 2, "hidden robots are a number, not a list")
	# What the live card says today, read and printed, not asserted: Codex owns the card.
	var live: int = int(CrewTalk.hub_summary(crew, HOME)["robots"])
	gut.p("live card counts %d robots at the base; %d are on the map" % [live, split.shown.size()])
	# a hidden robot holds a tile in signal: the live refusal names it, the scoped name is empty
	var goal: int = inside[3]
	crew.order(hid_a, goal)
	assert_eq(int(hid_a["job"]), goal, "a hidden robot can hold a tile in signal")
	assert_eq(str(crew._claimed[goal]), "Hidden A")
	assert_eq(Scope.holder_name(crew.robots(), "Hidden A", _where(crew), cmd.in_signal), "")
	crew._drop_job(hid_a)
	crew.order(seen, goal)
	assert_eq(Scope.holder_name(crew.robots(), "Seen", _where(crew), cmd.in_signal), "Seen")
	assert_eq(Scope.holder_name(crew.robots(), "Nobody", _where(crew), cmd.in_signal), "")


func test_the_objective_keeps_a_pin_and_never_the_exact_spot_past_the_edge() -> void:
	var frame := Rect2(Vector2.ZERO, Vector2(1920, 1080)).grow(-48)
	var spots: Array = [frame.get_center(), frame.position + Vector2(3, 3), frame.end - Vector2(3, 3), Vector2(-400, 200), null]
	var n := 0
	for spot: Variant in spots:
		for step: int in 360:
			var direction := Vector2.from_angle(deg_to_rad(float(step)))
			for reach: float in [60.0, 300.0, 5000.0]:
				var exact: Vector2 = (spot if spot is Vector2 else frame.get_center()) + direction * reach
				var hidden: Vector2 = CommandOverlay.route_pin(frame, spot, null, direction, false)
				n += 1
				assert_true(hidden.is_finite() and frame.grow(0.5).has_point(hidden), "a hidden objective still has a pin on screen")
				# the live caller passes no projected point when the tile is hidden; even if one
				# is passed, covered == false must not use it
				var forced: Vector2 = CommandOverlay.route_pin(frame, spot, exact, direction, false)
				assert_eq(forced, hidden, "the exact spot is not read past the edge")
				if frame.has_point(exact):
					assert_eq(CommandOverlay.route_pin(frame, spot, exact, direction, true), exact, "in signal the pin is on the spot")
	assert_eq(n, 5 * 360 * 3)
