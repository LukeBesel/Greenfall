extends GutTest
## O205 (Opus): no wall time in game progression. Real production calls with the same game
## deltas and different wall time (OS.delay_msec between frames) or a different time scale, plus a
## fence over every wall-clock read in the game's progression folders (classified in
## docs/opus/O203.md "O205"). The end-to-end trace (crew, Bay, rocket, event, research, cubes at
## equal game time; --fixed-fps 60, 1x / 4x / +12 ms wall per frame) is tools/opus/o203/run_o205.sh.

## Files in the progression folders that read a wall clock on 6762a034, and why that is not
## progression. A new file here must be classified (and must not decide a currency, a timer or a
## goal): add it with its reason, or use the play clock (GameState.stats.time_played / sim_tick).
const CLASSIFIED := {
	"autoload/Audio.gd": "sound pacing",
	"autoload/DevHooks.gd": "dev flags (--quit-after, wall waits)",
	"autoload/GameState.gd": "saved_unix / created_unix stamps (O110), never a timer",
	"autoload/SaveManager.gd": "import log line",
	"autoload/Settings.gd": "input device detection",
	"automation/junk_cube.gd": "_spawn_time, written, never read",
	"automation/outposts.gd": "build slice budget",
	"automation/rocket.gd": "--rocket-shots dev hold",
	"automation/stations.gd": "auto-baler frontier preview cache 250 ms; purchase re-reads it fresh",
	"core/beep_gate.gd": "sound throttle",
	"core/pace.gd": "hint throttles (heavy piece, press, bin)",
	"planet/orbit/orbit_crews.gd": "'Your robot cleaned a hex' toast throttle",
	"planet/orbit/orbit_dev.gd": "dev timing",
	"planet/orbit/orbit_planet.gd": "load timing and fill budget",
	"planet/orbit/sphere_field.gd": "materialize budget",
	"planet/orbit/sphere_junk_view.gd": "view rebuild budget",
	"planet/orbit/start_junk_tidy.gd": "tidy budget",
	"robots/sphere/command_overlay.gd": "pulse animation",
	"scenes/robot_lineup.gd": "preview animation",
	"scenes/slice.gd": "load timing print",
	"scenes/slice_orbit.gd": "load timing prints, build wait watchdog",
	"story/first_seed.gd": "light flicker",
	"story/intro.gd": "film set-up timing prints",
	"story/objective_hex.gd": "pulse",
	"story/objectives.gd": "card refresh caches (planet % 250 ms, target scans 2 s), chime quiet window, hint order",
	"story/survey_route.gd": "guide bale scan cache 300 ms",
	"story/tv_broadcast.gd": "TV frames",
	"story/waypoint.gd": "route cache 220 ms, title cache 450 ms",
	"systems/achievements.gd": "unlock date stamp",
	"systems/build_budget.gd": "build slice budget",
	"systems/cradle_mode.gd": "profile date stamps (O110)",
	"systems/designs.gd": "dev unlock timing",
	"systems/extras/album.gd": "photo dates, animation",
	"systems/extras/extras_director.gd": "dev wall jobs",
	"systems/extras/nursery.gd": "date stamp",
	"systems/glim/glim_guide.gd": "return invitation window (a line, no reward)",
	"systems/hitch.gd": "frame timing",
	"systems/homeward.gd": "HUD planet % cache 250 ms (guidance only; leave gate reads it uncached)",
	"systems/lumi_level.gd": "dev level-up timing",
	"systems/lumi_style.gd": "dev builder timing",
	"systems/perf_bench.gd": "speed test",
	"systems/profile_slots.gd": "saved_unix stamp",
	"systems/quality_probe.gd": "fps probe",
	"systems/remote_progress.gd": "dev sample snapshot only",
}
const DIRS := ["autoload", "systems", "robots", "automation", "story", "core", "scenes", "planet/orbit"]
const PAT := "Time\\.get_ticks_(msec|usec)|OS\\.get_ticks|Time\\.get_unix_time|Time\\.get_datetime|Time\\.get_date|Time\\.get_time"

var _flags: Dictionary
var _stats: Dictionary
var _ticks: int = 0


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {}
	GameState.stats = {"time_played": 0.0}
	_ticks = 0


func after_each() -> void:
	Engine.time_scale = 1.0
	GameState.flags = _flags
	GameState.stats = _stats


func _on_tick(_dt: float) -> void:
	_ticks += 1


func _files(dir: String, out: Array[String]) -> void:
	var d := DirAccess.open("res://" + dir)
	if d == null:
		return
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub: String in d.get_directories():
		_files(dir + "/" + sub, out)


func test_every_wall_clock_read_in_progression_code_is_classified() -> void:
	var re := RegEx.new()
	re.compile(PAT)
	var files: Array[String] = []
	for dir: String in DIRS:
		_files(dir, files)
	var found: Array[String] = []
	for f: String in files:
		if re.search(FileAccess.get_file_as_string("res://" + f)) != null:
			found.append(f)
			assert_true(CLASSIFIED.has(f), "%s reads a wall clock: classify it in O205 or use the play clock" % f)
	assert_gt(found.size(), 30, "the scan saw the game's files (%d)" % found.size())


## Same game deltas, different wall time between frames: the play clock and the clocks that hang
## off it (rocket recharge, research gates) end equal.
func _play(frames: int, dt: float, wall_ms: int) -> Dictionary:
	GameState.stats = {"time_played": 0.0}
	GameState.flags = {}
	GameState._sim_accum = 0.0
	RocketTiers.mark_launched()
	var r0: float = RocketTiers.recharge_left()
	_ticks = 0
	EventBus.sim_tick.connect(_on_tick)
	for i: int in frames:
		if wall_ms > 0:
			OS.delay_msec(wall_ms)
		GameState._physics_process(dt)
	EventBus.sim_tick.disconnect(_on_tick)
	return {"play": float(GameState.stats["time_played"]), "ticks": _ticks, "rocket": r0 - RocketTiers.recharge_left()}


func test_wall_time_between_frames_changes_nothing() -> void:
	var fast: Dictionary = _play(300, 1.0 / 60.0, 0)
	var slow: Dictionary = _play(300, 1.0 / 60.0, 3)  # +0.9 s of wall time
	assert_eq(slow, fast, "same deltas, more wall time: same play clock, sim ticks, rocket recharge")
	assert_almost_eq(float(fast["play"]), 5.0, 0.11)


func test_time_scale_four_matches_one_at_equal_game_time() -> void:
	var one: Dictionary = _play(600, 1.0 / 60.0, 0)  # 10 game s at 1x
	var four: Dictionary = _play(150, 4.0 / 60.0, 0)  # 10 game s at 4x (Godot scales delta)
	assert_eq(int(four["ticks"]), int(one["ticks"]), "same number of sim ticks")
	assert_almost_eq(float(four["play"]), float(one["play"]), 1e-9, "same play time")
	assert_almost_eq(float(four["rocket"]), float(one["rocket"]), 1e-9, "same rocket recharge")
