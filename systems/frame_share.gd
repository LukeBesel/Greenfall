class_name FrameShare
extends RefCounted
## One allowance a frame for everything that is built a little at a time while you play: roads and
## houses decided ahead, plants in the streets, the start area's junk moved off benches, the swept
## trail. Each had a budget of its own (1 to 4 ms), and near the start all of them had work, so a slow
## computer spent 12 ms and more of every frame on them together.
##
## A worker asks before it works, `var us := FrameShare.take(&"name", BUDGET_US)`, does nothing when
## it gets 0, and says afterwards what it used, `FrameShare.used(&"name", us_spent)`. What a frame spent over
## its allowance (one piece of work can be longer than a slice) is taken off the next frames.
## Above FAST_FPS, behind the loading screen, headless and in a replay everybody gets all they ask for.

const SLOW_US: int = 3000    # for all of them together in one frame, while the game is slow
const FAST_FPS: float = 50.0 # no sharing above this
const MIN_US: int = 300      # less than this is not worth starting for
const WAIT_FRAMES: int = 5   # nobody is passed over for longer than this
const MAX_DEBT_US: int = 4 * SLOW_US

static var forced: int = -1  # tests: 1 = share, 0 = never
static var _frame: int = -1
static var _spent: int = 0
static var _frame_us: float = 0.0  # smoothed length of a frame
static var _last_us: int = 0
static var _served: Dictionary = {}  # worker -> the frame it last got something
static var _sums: Dictionary = {}    # worker -> [us in all, when it last worked]


## How long `who` may work now, of the `want_us` it would like: 0 = not in this frame.
static func take(who: StringName, want_us: int) -> int:
	var now: int = Engine.get_process_frames()
	if now != _frame:
		next_frame(now, Time.get_ticks_usec())
	if not sharing():
		return want_us
	var left: int = SLOW_US - _spent
	if left < MIN_US:
		if _frame - int(_served.get_or_add(who, _frame)) < WAIT_FRAMES:
			return 0
		left = SLOW_US / 2
	_served[who] = _frame
	return mini(want_us, left)


static func used(who: StringName, us: int) -> void:
	_spent += maxi(us, 0)
	if us > 0:
		var sum: Array = _sums.get_or_add(who, [0, 0])
		sum[0] += us
		sum[1] = Time.get_ticks_msec()


## Each worker's time so far and when it last had work (`--bench` prints it).
static func report() -> String:
	var out: PackedStringArray = []
	for who: StringName in _sums:
		out.append("%s %d ms, last at %.0f s" % [who, _sums[who][0] / 1000, _sums[who][1] / 1000.0])
	return ", ".join(out)


static func sharing() -> bool:
	if forced >= 0:
		return forced == 1
	if DevHooks.has("frame-share"):  # --frame-share=0: everybody all of their own budget
		return DevHooks.get_f("frame-share", 1.0) > 0.0
	return _frame_us > 1e6 / FAST_FPS and not BuildBudget.active() and not BuildBudget.deterministic \
		and DisplayServer.get_name() != "headless"


static func next_frame(frame: int, now_us: int) -> void:
	if _last_us > 0 and frame == _frame + 1:
		_frame_us = lerpf(_frame_us, minf(now_us - _last_us, 200000.0), 0.1)
	_last_us = now_us
	_frame = frame
	_spent = clampi(_spent - SLOW_US, 0, MAX_DEBT_US)
