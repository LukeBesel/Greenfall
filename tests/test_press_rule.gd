extends GutTest
## [orbC] Regression: a chest just under the press threshold with nothing near that fits must not
## leave Lumi (or the bot) stuck. The rule says "press" then, and the player may always press.


func test_press_at_threshold_or_when_nothing_fits() -> void:
	assert_true(Pace.press_rule(0.9, false), "full enough")
	assert_false(Pace.press_rule(0.85, false), "room left and junk to take: keep scooping")
	assert_true(Pace.press_rule(0.85, true), "the softlock case: just under 90%, nothing near fits -> press")
	assert_false(Pace.press_rule(0.2, true), "a near-empty chest on clean ground: just walk on")


func test_liftable_near_respects_lift_strength() -> void:
	var g := SphereGrid.new()
	g.generate(4)
	g.radius_m = SphereGrid.radius_for(4, 10.0)
	var t := SphereTerrain.new(g, 7)
	var cells := SphereCells.new(g.cell_count())
	var f := SphereField.new(g, t, cells, 7)
	var c: int = 50
	f.materialize(c)
	var at: Vector3 = t.ground(g.centers[c])
	var any_light: bool = false
	for pid: int in f.pieces_in(c):
		any_light = any_light or Pace.can_lift(f, pid)
	assert_eq(Pace.liftable_near(f, at, 9.0), any_light)
	for pid: int in f.pieces_in(c):
		if Pace.can_lift(f, pid):
			f.remove_piece(pid)
	assert_false(Pace.liftable_near(f, at, 9.0), "only pieces too heavy for Lift Strength left: nothing fits")


class PullRecorder extends RefCounted:
	var calls: Dictionary = {}
	func move_piece(pid: int, target: Vector3) -> void:
		calls[pid] = target


func test_powered_magnet_only_pulls_loose_liftable_junk_on_the_sphere() -> void:
	var g := SphereGrid.new()
	g.generate(4)
	g.radius_m = SphereGrid.radius_for(4,10.0)
	var t := SphereTerrain.new(g,7)
	var f := SphereField.new(g,t,SphereCells.new(g.cell_count()),7)
	var c := 50
	f.materialize(c)
	var center := t.ground(g.centers[c])
	var radial := center.normalized()
	var tangent := radial.cross(Vector3.UP).normalized()
	var pieces := f.pieces_in(c)
	assert_gt(pieces.size(),6)
	if pieces.size() < 7:
		return
	for i in pieces.size():
		var pid := pieces[i]
		f.piece_pos[pid] = (center + tangent * (0.7 + 0.3 * i)).normalized() * center.length()
		f.piece_size[pid] = Pace.SIZE_LARGE if i==0 else Pace.SIZE_SMALL
		f.piece_embed[pid] = 0.9 if i==1 else 0
	var recorder := PullRecorder.new()
	var arm := Pace.MagnetArm.new()
	arm.step(f,recorder,center,5,0.1,3,Pace.SIZE_SMALL)
	assert_eq(recorder.calls.size(),3)
	assert_false(recorder.calls.has(pieces[0]))
	assert_false(recorder.calls.has(pieces[1]))
	for i in [2,3,4]:
		assert_true(recorder.calls.has(pieces[i]))
		var to: Vector3 = recorder.calls[pieces[i]]
		assert_lt(to.distance_to(center),f.piece_pos[pieces[i]].distance_to(center))
		assert_almost_eq(to.length(),center.length(),0.001)
	recorder.calls.clear()
	f.piece_alive[pieces[2]]=0
	f.piece_size[pieces[3]]=Pace.SIZE_LARGE
	f.piece_embed[pieces[4]]=0.8
	arm.step(f,recorder,center,5,0.1,3,Pace.SIZE_SMALL)
	assert_true(recorder.calls.is_empty(),"A collected, buried or heavier piece drops out immediately")


func test_one_perfect_press_window_includes_an_incoming_bite() -> void:
	var chest := Compartment.new()
	chest.add("plastic",8.6)
	var start := chest.fill
	chest.reserve(0.7)
	var band := [0.9,1.0]
	assert_true(chest.entered_band(start,10,band))
	assert_false(chest.entered_band(9.2,10,band),"Holding the scoop still completes a full load")
	chest.reserve(0.8)
	assert_false(chest.entered_band(start,10,band),"An overfilled load never promises a perfect bale")
