extends RefCounted
## [F099] Synthetic frame-time profiles shaped like what a Mac display can hand a game: a 60 Hz
## panel, a 120 Hz ProMotion panel that falls back to 60 / 40 / 30 Hz, missed refreshes, and the
## long single frames of a shader compile or an asset arriving. These are made-up sequences from a
## seeded generator. They are NOT recordings of a Mac and prove nothing about a Mac's real speed.
## Frame times are whole multiples of the base step (1/120 s), as a display with vsync gives.

const STEP: float = 1.0 / 120.0
const PROFILES: Array[String] = ["steady60", "steady30", "promotion", "missed60", "hitchy", "cuts", "slow20"]

var profile: String
var rng := RandomNumberGenerator.new()
var _burst: int = 0
var _burst_n: int = 2
var _next_hitch: float = 2.0
var _cut_times: Array = []  # film seconds a "cuts" hitch must straddle


func _init(profile_: String, seed_: int) -> void:
	profile = profile_
	rng.seed = seed_


## Film seconds the "cuts" profile lays a long frame across (every shot's end and the crash).
func set_cuts(times: Array) -> void:
	_cut_times = times.duplicate()
	_cut_times.sort()


## Seconds of the next frame. `t` is the film's clock, `running` false once the film has ended.
func next(t: float, running: bool) -> float:
	match profile:
		"steady60":
			return 2 * STEP
		"steady30":
			return 4 * STEP
		"promotion":
			# 120 Hz, with stretches at 60, 40 and 30 Hz (the panel follows the frame rate).
			if _burst <= 0:
				_burst = rng.randi_range(20, 240)
				_burst_n = [1, 1, 1, 2, 2, 3, 4][rng.randi_range(0, 6)]
			_burst -= 1
			return _burst_n * STEP
		"missed60":
			# 60 Hz; one frame in ten misses a refresh, one in a hundred misses two.
			var r: float = rng.randf()
			return (6 if r < 0.01 else (4 if r < 0.11 else 2)) * STEP
		"hitchy":
			# 60 Hz with a 120-450 ms frame every 3-6 s.
			if running and t >= _next_hitch:
				_next_hitch = t + rng.randf_range(3.0, 6.0)
				return rng.randi_range(14, 54) * STEP
			return (4 if rng.randf() < 0.05 else 2) * STEP
		"cuts":
			# 60 Hz, and a 250 ms frame laid exactly across every listed moment.
			if running and not _cut_times.is_empty() and t + 2 * STEP >= float(_cut_times[0]) - 0.125:
				_cut_times.pop_front()
				return 30 * STEP
			return 2 * STEP
		"slow20":
			# Around 20 fps, uneven (a machine that cannot keep up).
			return rng.randi_range(5, 8) * STEP
	return 2 * STEP
