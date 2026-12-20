extends GutTest
## [X030] Far robots step on a fixed far_every beat at any frame rate. Base restarted the far clock
## at zero, so a step was far_every rounded up to whole frames (0.267 s at 60 fps, 0.26 at 50 and
## 120, 0.25 at 72 and 144) and the haul/cash chain moved about 1% with the frame rate (X005).
## A far robot parked in "refill" with a huge negative work_t adds each step's dt to work_t and
## never finishes, so its work_t increments are the far step sizes.

var crew: SphereCrew
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.upgrades, GameState.stats, SphereCrew.active, JunkCube.planet_radius]
	GameState.flags = {}
	GameState.upgrades = {}
	GameState.stats = {}
	var grid := SphereGrid.for_freq(8, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var surface := SphereSurface.new(grid.radius_m)
	JunkCube.planet_radius = grid.radius_m
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.set_process(false)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = 0
	var u := crew.spawn("scoopie", 0, 0, 0)
	u["mode"] = "refill"
	u["work_t"] = -1.0e6


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.upgrades = _old[1]
	GameState.stats = _old[2]
	SphereCrew.active = _old[3]
	JunkCube.planet_radius = _old[4]


func _steps(frames: Array) -> Array[float]:
	var u: Dictionary = crew.units[0]
	var out: Array[float] = []
	for dt: float in frames:
		var w: float = float(u["work_t"])
		crew.tick(dt)
		var inc: float = float(u["work_t"]) - w
		if inc > 0.0:
			out.append(inc)
	return out


func test_far_step_is_far_every_at_every_frame_rate() -> void:
	assert_null(crew.units[0]["bot"], "the robot is far")
	for fps: int in [30, 50, 60, 72, 120, 144]:
		before_each_reset()
		var frames: Array = []
		for i: int in fps * 10:
			frames.append(1.0 / float(fps))
		var steps := _steps(frames)
		var total := 0.0
		for s: float in steps:
			assert_almost_eq(s, crew.far_every, 1e-6, "%d fps: one beat per step" % fps)
			total += s
		assert_eq(steps.size(), 40, "%d fps: 40 beats in 10 s" % fps)
		assert_almost_eq(total, 10.0, 1e-6, "%d fps: all the time handed out" % fps)


func test_jittery_frames_hand_out_whole_beats() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 30
	var frames: Array = []
	var t := 0.0
	while t < 30.0:
		var dt := (1.0 / 60.0) * (0.5 + rng.randf())
		frames.append(dt)
		t += dt
	var steps := _steps(frames)
	for s: float in steps:
		assert_almost_eq(s, crew.far_every, 1e-6)
	assert_eq(steps.size(), int(floor((t + 1e-6) / crew.far_every)))


func test_long_frame_steps_each_beat_and_keeps_the_rest() -> void:
	var u: Dictionary = crew.units[0]
	var w: float = float(u["work_t"])
	crew.tick(0.6)
	assert_almost_eq(float(u["work_t"]) - w, 0.5, 1e-6, "0.6 s: two beats (0.5 s) stepped")
	assert_almost_eq(crew._far_acc, 0.1, 1e-6, "0.1 s carried to the next frame")
	var steps := _steps([0.15])
	assert_eq(steps.size(), 1, "carried 0.1 + 0.15 = one beat")


func test_hitch_merges_into_one_step() -> void:
	var u: Dictionary = crew.units[0]
	var w: float = float(u["work_t"])
	crew.tick(5.0)
	assert_almost_eq(float(u["work_t"]) - w, 5.0, 1e-6, "a 5 s hitch hands out all 5 s")
	assert_almost_eq(crew._far_acc, 0.0, 1e-6)


func before_each_reset() -> void:
	crew.units[0]["work_t"] = -1.0e6
	crew._far_acc = 0.0
