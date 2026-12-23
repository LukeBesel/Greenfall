extends GutTest
## What is built a little at a time in play shares one allowance a frame on a slow computer
## (systems/frame_share.gd).


func before_each() -> void:
	FrameShare.forced = 1
	FrameShare._spent = 0
	FrameShare._served.clear()
	FrameShare._frame = Engine.get_process_frames()


func after_each() -> void:
	FrameShare.forced = -1
	FrameShare._spent = 0
	FrameShare._served.clear()


func _next() -> void:
	FrameShare.next_frame(FrameShare._frame + 1, 0)


func test_all_workers_together_stay_in_one_allowance() -> void:
	var got: int = 0
	for who: StringName in [&"a", &"b", &"c", &"d"]:
		var us: int = FrameShare.take(who, 2000)
		got += us
		FrameShare.used(who, us)
	assert_eq(got, FrameShare.SLOW_US)


func test_nobody_waits_for_long() -> void:
	# take() looks at the engine's frame number: keep it from starting a new frame by itself.
	var last: int = 0
	for i: int in 30:
		FrameShare._frame = Engine.get_process_frames()
		FrameShare._spent = FrameShare.SLOW_US  # somebody always takes all of it
		FrameShare._served[&"late"] = FrameShare._frame - (i - last)
		if FrameShare.take(&"late", 2000) > 0:
			assert_eq(i - last, FrameShare.WAIT_FRAMES)
			last = i
	assert_gt(last, 20)


func test_a_long_piece_of_work_is_paid_back() -> void:
	FrameShare.used(&"a", 3 * FrameShare.SLOW_US)
	_next()
	assert_eq(FrameShare._spent, 2 * FrameShare.SLOW_US)
	_next()
	_next()
	assert_eq(FrameShare._spent, 0)


func test_a_fast_computer_and_checks_without_a_screen_do_not_share() -> void:
	FrameShare.forced = -1
	FrameShare.used(&"b", 100000)
	assert_eq(FrameShare.take(&"a", 2000), 2000)