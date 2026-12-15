extends GutTest
## F102. The 60 second build across frame rates and across the game's clocks
## (tools/fable/f102/clock_replay.gd; docs/fable/F102.md).

const Rig := preload("res://tools/fable/f101/bay_rig.gd")
const Replay := preload("res://tools/fable/f102/clock_replay.gd")

var rig: RefCounted
var replay: RefCounted


class Stopwatch extends Node:
	var t := 0.0
	var frames := 0
	func _process(delta: float) -> void:
		t += delta
		frames += 1


func before_each() -> void:
	rig = Rig.new(self)
	rig.keep()
	replay = Replay.new(rig)


func after_each() -> void:
	get_tree().paused = false
	Loader.active = false
	rig.give_back()
	await get_tree().process_frame


func _check(name: String, r: Dictionary) -> void:
	print("[f102] %s: ready at %.6f s (frame %d), overshoot %.3f ms, longest frame %.1f ms; at 59.99 s left %.6f, sign '%s', row %s; clock drift %s s, save drift %s s" % [
		name, r.ready_at, r.ready_frame, r.overshoot * 1000.0, r.max_frame * 1000.0, r.at_5999.get("left", -1.0), r.at_5999.get("sign", "-"), r.at_5999.get("row", "-"), str(r.drift), str(r.save_drift)])
	assert_false(r.early, "%s: no release before the minute is up" % name)
	assert_eq(r.mismatch, 0, "%s: sign, bench row and Release agree at every frame" % name)
	assert_eq(r.toasts, 1, "%s: one ready notice" % name)
	assert_gt(r.overshoot, -1.0e-9, "%s: never early" % name)
	assert_lte(r.overshoot, r.max_frame + 1.0e-9, "%s: late by less than one frame" % name)
	assert_lt(r.drift, 1.0e-9, "%s: the clock matches the sum of frames" % name)
	assert_true(r.released, name)
	assert_false(r.again, name)
	assert_eq(r.robots, 2, name + ": the new Scoopie and the one at the other yard")


func test_30_60_144_and_irregular_frames() -> void:
	var ready := {}
	for kind: String in ["30", "60", "144"]:
		var r: Dictionary = replay.play(Replay.frames(kind, 61.0))
		_check(kind + " fps", r)
		ready[kind] = r
		if not r.at_5999.is_empty():
			assert_true(str(r.at_5999.sign).ends_with("00:01"), "%s fps at 59.99 s shows one second left" % kind)
			assert_eq(r.at_5999.row, "busy")
	# 30 fps passes from 59.967 s straight to 60.000 s: it has no frame at 59.99 s.
	assert_true(ready["30"].at_5999.is_empty() or float(ready["30"].at_5999.t) >= 59.99)
	# The same minute at three frame rates ends within one 30 fps frame of each other.
	assert_lt(absf(ready["30"].ready_at - ready["144"].ready_at), 1.0 / 30.0 + 1.0e-9)
	assert_lt(absf(ready["60"].ready_at - ready["144"].ready_at), 1.0 / 60.0 + 1.0e-9)
	var worst := 0.0
	for s: int in 60:
		var r: Dictionary = replay.play(Replay.frames("irregular", 61.5, 1000 + s))
		if s < 3:
			_check("irregular seed %d" % (1000 + s), r)
		else:
			assert_false(r.early)
			assert_eq(r.mismatch, 0)
			assert_eq(r.toasts, 1)
			assert_gt(r.overshoot, -1.0e-9)
			assert_lte(r.overshoot, r.max_frame + 1.0e-9)
			assert_true(r.released and not r.again)
		worst = maxf(worst, r.overshoot)
	print("[f102] 60 irregular sequences: latest ready %.1f ms after the minute" % (worst * 1000.0))


## A save and Continue on every frame of the minute changes the clock by nothing a frame could show.
func test_continue_on_every_frame() -> void:
	for kind: String in ["30", "60"]:
		var r: Dictionary = replay.play(Replay.frames(kind, 61.0), 1)
		_check(kind + " fps, saved every frame", r)
		assert_lt(r.save_drift, 1.0e-9)
	var r2: Dictionary = replay.play(Replay.frames("irregular", 61.5, 7), 3)
	_check("irregular, saved every third frame", r2)


## The frame that should land exactly on 60 s. Rounding leaves a sliver at some frame rates, so
## the robot is ready one frame later there.
func test_the_frame_that_lands_on_the_minute() -> void:
	for fps: int in [20, 24, 25, 30, 48, 50, 60, 72, 75, 90, 100, 120, 144, 165, 240]:
		var r: Dictionary = replay.play(Replay.frames(str(fps), 61.0))
		var extra: int = r.ready_frame - 60 * fps
		print("[f102] %d fps: ready on frame %d (%+d), %.3f ms late" % [fps, r.ready_frame, extra, r.overshoot * 1000.0])
		assert_between(extra, 0, 1, "%d fps" % fps)
		assert_eq(r.toasts, 1)


## The game's clocks, on the live scene tree. Pause menu and system map pause the tree
## (ui/pause_menu.gd, ui/system_map.gd): the build stops. The Bay and workshop screen, the local
## map and a flight between yards leave the tree running: the build goes on. The loading screen
## sets Loader.active and unpauses the tree for the warm-up: the build goes on there too, where
## the Bot Fabricator's line deliberately stands still.
func test_which_clocks_run_the_build() -> void:
	rig.give_back()
	var world := Node.new()  # pausable, as the game's world is (no node on the fleet's path sets a process mode)
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child_autofree(world)
	rig = Rig.new(world)
	rig.keep()
	rig.start(0)
	rig.fleet.set_process(true)
	var watch := Stopwatch.new()
	watch.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child_autofree(watch)
	assert_true(rig.fleet.start_order(rig.bay, "scoopie"))
	var left := func() -> float: return float(rig.fleet.bay_orders()[rig.bay.key].left)
	await get_tree().process_frame
	# Running.
	var l0: float = left.call()
	var t0 := watch.t
	for i: int in 20:
		await get_tree().process_frame
	var ran: float = l0 - left.call()
	assert_gt(ran, 0.0)
	assert_almost_eq(ran, watch.t - t0, 0.1, "the build clock is the frame clock")
	# Paused tree: pause menu, system map, photo mode, documents.
	get_tree().paused = true
	await get_tree().process_frame
	l0 = left.call()
	t0 = watch.t
	for i: int in 20:
		await get_tree().process_frame
	assert_gt(watch.t - t0, 0.0, "frames went by")
	assert_eq(left.call(), l0, "paused: the build stands still")
	assert_false(rig.fleet.can_process())
	get_tree().paused = false
	# Loading screen warm-up after Continue.
	Loader.active = true
	await get_tree().process_frame
	l0 = left.call()
	for i: int in 20:
		await get_tree().process_frame
	assert_lt(left.call(), l0, "Loader.active: the build clock still runs")
	Loader.active = false
	print("[f102] live tree: ran %.3f s in 20 frames; paused 0 s; ran under Loader.active" % ran)
