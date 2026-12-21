extends GutTest
## [perf] The speed test's arithmetic and its one-line summary (systems/perf_bench.gd). The run
## itself is tools/check_bench.sh (in tools/check_exit.sh).


func test_rates_average_low_and_longest() -> void:
	var ms := PackedFloat32Array()
	for i: int in 99:
		ms.append(10.0)
	ms.append(110.0)  # one long frame in a hundred
	var r: Array = PerfBench.rates(ms)
	assert_almost_eq(float(r[0]), 100.0 * 1000.0 / 1100.0, 0.01, "average: frames over the time they took, not the mean of rates")
	assert_almost_eq(float(r[1]), 1000.0 / 110.0, 0.01, "the slowest 1% is the one long frame")
	assert_almost_eq(float(r[2]), 110.0, 0.001, "longest frame")


func test_rates_of_nothing() -> void:
	assert_eq(PerfBench.rates(PackedFloat32Array()), [0.0, 0.0, 0.0])


func test_low_is_the_mean_of_the_worst_hundredth() -> void:
	var ms := PackedFloat32Array()
	for i: int in 298:
		ms.append(5.0)
	ms.append(40.0)
	ms.append(20.0)
	ms.append(60.0)
	var r: Array = PerfBench.rates(ms)  # 301 frames: the worst 4 are 60, 40, 20, 5
	assert_almost_eq(float(r[1]), 1000.0 * 4.0 / 125.0, 0.01)


func test_summary_names_what_was_asked_for() -> void:
	var line: String = PerfBench.summary({"fps": 58.4, "low1_fps": 41.2, "longest_ms": 33.0, "quality": "High", "window": "3024x1964",
		"render_scale": 1.0, "renderer": "forward_plus", "gpu": "Apple M4 Pro", "os": "macOS 15.1", "draw_calls_avg": 1200, "draw_calls_max": 1900,
		"video_mem_mb": 900, "load": {"ready_ms": 9000, "build_ms": 6500, "warmup_longest_ms": 800}})
	for want: String in ["58 fps avg", "41 fps 1% low", "33 ms", "High", "3024x1964", "forward_plus", "Apple M4 Pro", "1200 avg", "900 MB", "load 9.0 s", "warm-up frame 0.8 s"]:
		assert_true(line.contains(want), "the summary says '%s': %s" % [want, line])
	assert_false(line.contains("mean nothing"), "a real card is not called software")
	assert_true(PerfBench.summary({"software_or_headless": true}).contains("mean nothing"), "software rendering says so")


func test_nothing_is_saved_while_it_runs() -> void:
	PerfBench.active = true
	assert_false(SaveManager.save_game(), "no save while the speed test holds the state")
	PerfBench.active = false
