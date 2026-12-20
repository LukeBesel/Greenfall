extends GutTest
## O110 (docs/opus/O110.md): clock rollback, daylight / time-zone shifts and long absences against
## the real time readers. Real production calls: RemoteProgress.add_away / tick / landing_claim /
## arrive, SphereWork.catch_up on a real SphereGrid, SaveManager.migrate / write_dict / read_dict,
## Research.remaining / update, RocketTiers.recharge_left, GameState.to_dict / from_dict,
## SteamCloud.sync_dir / push / pick_newer, TelescopeView.ago_text and Godot's Time.
## Stand-ins: the OrbitCrews node (no loaded globe; its catch_up forwards to SphereWork.catch_up,
## as in O021) and the Steam API object (same shape as tests/test_steam.gd's FakeSteam).
## "Disk" in the reload ledger is a deep copy of the profile and of the slot's flags / wallet taken
## where the game writes them (CradleMode.save_profile in arrive / flush, the slot in save_game).
##
## test_now_*: behaviour on base 6762a034, measured and pinned (a reproduced defect is pinned as it
## is and named repro_). test_rule_*: the proposed stamp rule (docs/opus/O110.md diff), mirrored
## by _next_stamp below, on the same timeline and seed.

const HUB: int = 300
const RINGS: int = 10
const FLEET: Array = [
	{"type": "scoopie", "tier": 1, "role": "clean", "hub": HUB},
	{"type": "scoopie", "tier": 0, "role": "clean", "hub": HUB},
	{"type": "haulbug", "tier": 0, "role": "haul", "hub": HUB},
]
const TMP_DIR: String = "user://opus_o110"
const DAY: float = 86400.0


class StubCrews extends OrbitCrews:
	var grid: SphereGrid
	var cells_: SphereCells
	var hubs_: Array = []
	var calls: Array[float] = []

	func catch_up(play_s: float, pace: float = 1.0) -> Dictionary:
		calls.append(play_s)
		return SphereWork.catch_up(grid, cells_, null, hubs_, play_s, "verdance", pace)


class FakeSteam:
	extends Object
	var files: Dictionary = {}

	func isCloudEnabledForAccount() -> bool: return true
	func isCloudEnabledForApp() -> bool: return true
	func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
		files[n] = data
		return true
	func fileRead(n: String, _size: int) -> Dictionary:
		return {"ret": files.has(n), "buf": files.get(n, PackedByteArray())}
	func fileExists(n: String) -> bool: return files.has(n)
	func getFileSize(n: String) -> int: return (files.get(n, PackedByteArray()) as PackedByteArray).size()
	func fileDelete(n: String) -> bool: return files.erase(n)
	func getFileCount() -> int: return files.size()
	func getFileNameAndSize(i: int) -> Dictionary: return {"name": files.keys()[i], "size": 0}


var _before: Dictionary
var _keep_cubes: BigNum
var _keep_persist: bool
var _keep_profile: Dictionary
var _keep_flags: Dictionary
var _keep_stats: Dictionary
var _keep_saved_unix: float
var _r_now: float
var _k_now: float
var _made: Array[Object] = []


func before_each() -> void:
	_keep_cubes = GameState.get_currency("cubes")
	_keep_persist = CradleMode.persist
	_keep_profile = CradleMode.profile.duplicate(true)
	_keep_flags = GameState.flags.duplicate(true)
	_keep_stats = GameState.stats.duplicate(true)
	_keep_saved_unix = GameState.saved_unix
	_r_now = Research.now_override
	_k_now = RocketTiers.now_override
	Research.now_override = -1.0
	RocketTiers.now_override = -1.0
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	RemoteProgress._acc = 0.0
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	GameState.flags.erase("landing_claim_id")


func after_each() -> void:
	GameState.currencies["cubes"] = _keep_cubes
	CradleMode.persist = _keep_persist
	CradleMode.profile = _keep_profile
	GameState.flags = _keep_flags
	GameState.stats = _keep_stats
	GameState.saved_unix = _keep_saved_unix
	Research.now_override = _r_now
	RocketTiers.now_override = _k_now
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	for o: Object in _made:
		if is_instance_valid(o):
			o.free()
	_made.clear()
	if DirAccess.dir_exists_absolute(TMP_DIR):
		for d: String in DirAccess.get_directories_at(TMP_DIR):
			for f: String in DirAccess.get_files_at(TMP_DIR.path_join(d)):
				DirAccess.remove_absolute(TMP_DIR.path_join(d).path_join(f))
			DirAccess.remove_absolute(TMP_DIR.path_join(d))
		DirAccess.remove_absolute(TMP_DIR)


## The proposed rule (docs/opus/O110.md diff to GameState.to_dict and CradleMode.save_profile).
static func _next_stamp(prev: float, now: float) -> float:
	if is_nan(prev) or is_inf(prev):
		return now
	return maxf(now, prev + 1.0)


## True in a copy with the docs/opus/O110.md diff applied: the repro_ pins then assert the fix.
func _patched() -> bool:
	return FileAccess.get_file_as_string("res://systems/remote_progress.gd").contains("[O110]")


func _patched_stamp() -> bool:
	return FileAccess.get_file_as_string("res://autoload/GameState.gd").contains("[O110]")


func _crews() -> StubCrews:
	var g := SphereGrid.new()
	g.generate(5)
	g.radius_m = SphereGrid.radius_for(5, 10.0)
	var c := StubCrews.new()
	c.grid = g
	c.cells_ = SphereCells.new(g.cell_count())
	c.hubs_ = [{"cell": HUB, "robots": FLEET.duplicate(true), "rings": RINGS}]
	c.crew = SphereCrew.new()
	for u: Dictionary in FLEET:
		c.crew.units.append(u.duplicate())
	_made.append(c.crew)
	_made.append(c)
	return c


# --- 1. Who reads the wall clock ---------------------------------------------------------------

## Every pay, timer and cooldown module runs on the play clock (stats.time_played, advanced only by
## GameState._physics_process in fixed 1/SIM_HZ steps). Re-checks test_offline_gone's list from
## the pay side: none of these files mentions the system clock or a saved stamp.
func test_now_pay_and_timer_modules_never_read_the_wall_clock() -> void:
	var bad: Array[String] = []
	for p: String in ["res://systems/remote_progress.gd", "res://systems/research.gd", "res://automation/rocket_tiers.gd",
			"res://planet/orbit/orbit_crews.gd", "res://core/crew_rate.gd", "res://core/sphere_work.gd",
			"res://robots/sphere/sphere_crew.gd", "res://systems/contracts.gd", "res://systems/events.gd",
			"res://planet/sky_director.gd", "res://automation/telescope.gd"]:
		if not FileAccess.file_exists(p):
			continue
		var text: String = FileAccess.get_file_as_string(p)
		for needle: String in ["_from_system(", "OS.get_unix_time", "get_ticks_msec() /", "saved_unix\") -", "saved_unix -"]:
			if text.contains(needle):
				bad.append("%s: %s" % [p, needle])
	# remote_progress.gd copies saved_unix into the telescope snapshot (display) and stamps its
	# dev sample: allowed. Everything else must be empty.
	var allowed: Array[String] = ["res://systems/remote_progress.gd: _from_system("]
	for a: String in allowed:
		bad.erase(a)
	assert_eq(bad, [] as Array[String], "a pay or timer module reads the wall clock")
	# The autosave is a delta-driven counter, not a wall-clock comparison.
	var sm: String = FileAccess.get_file_as_string("res://autoload/SaveManager.gd")
	assert_true(sm.contains("_timer >= AUTOSAVE_INTERVAL"))


# --- 2. Away seconds: injected step sizes (the only "time source" of away pay) -----------------

## add_away is fed by tick(dt) with dt = 1/SIM_HZ in play. Inject every hostile step: negative
## (a clock rolled back), zero, 2^31 s, 1e18 s, +inf, NaN. The record must stay in [0, CAP_S].
func test_now_add_away_bounds_for_injected_steps() -> void:
	var cases: Array = [-1.0, -DAY * 365.0, -INF, 0.0, 1e-9, 0.1, 2147483647.0, 2147483648.0, 4294967296.0, 1e18, INF]
	for dt: float in cases:
		var w: Dictionary = {"away_s": 600.0}
		RemoteProgress.add_away(w, dt)
		var a: float = float(w["away_s"])
		assert_true(is_finite(a) and a >= 0.0 and a <= RemoteProgress.CAP_S, "dt %s -> away_s %s" % [str(dt), str(a)])
		if dt <= 0.0:
			assert_eq(a, 600.0, "a negative or zero step pays nothing and takes nothing (dt %s)" % str(dt))
	# NaN: pinned as measured. minf(NaN, CAP_S) returns CAP_S in Godot, so one NaN step would be a
	# full day of pay. Not reachable in play (the step is the constant 1/SIM_HZ); a guard is in
	# the report's diff.
	var wn: Dictionary = {"away_s": 600.0}
	RemoteProgress.add_away(wn, NAN)
	gut.p("[O110] add_away(NaN) -> away_s %s" % str(wn["away_s"]))
	if _patched():
		assert_eq(float(wn["away_s"]), 600.0, "patched: a NaN step adds nothing")
	else:
		assert_eq(float(wn["away_s"]), RemoteProgress.CAP_S, "repro_nan_step: NaN step becomes CAP_S (fixture only)")


## A stored away_s in the profile that is negative, astronomically large or infinite (a profile
## written by a broken clock, or edited) never claims less than 0 or more than CAP_S.
func test_now_stored_away_values_are_bounded() -> void:
	for v: Variant in [-5.0, -1e18, 119.99, 120.0, 2147483648.0, 1e18, INF, -INF, "abc", "1e9"]:
		var w: Dictionary = {"away_s": v}
		var c: Dictionary = RemoteProgress.landing_claim(w, 0)
		var s: float = float(c.get("seconds", 0.0))
		assert_true(s >= 0.0 and s <= RemoteProgress.CAP_S, "away_s %s -> claim %s" % [str(v), str(c)])
	# NaN in a stored record: clampf(NaN) stays NaN and the minimum check lets it through; arrive then
	# calls minf(NaN, CAP_S) = CAP_S. Pinned as measured (fixture only: JSON-free var saves can hold NaN).
	var cn: Dictionary = RemoteProgress.landing_claim({"away_s": NAN}, 0)
	gut.p("[O110] landing_claim(away_s NaN) -> %s" % str(cn))
	if _patched():
		assert_true(cn.is_empty(), "patched: a NaN record claims nothing")
		assert_true(RemoteProgress.landing_claim({"away_s": null}, 0).is_empty(), "patched: a null record claims nothing")
	else:
		assert_false(cn.is_empty(), "repro_nan_record: a NaN record is a claim")
		assert_eq(minf(float(cn["seconds"]), RemoteProgress.CAP_S), RemoteProgress.CAP_S, "...that arrive() caps to a full day")


## One step of play time is the most tick() can add per call; a long suspend of the computer cannot
## arrive as one huge step because Godot runs at most max_physics_steps_per_frame fixed steps per
## frame and GameState advances time_played only in 1/SIM_HZ steps.
func test_now_one_frame_cannot_carry_a_long_absence() -> void:
	var steps: int = int(ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame", 8))
	var per_frame: float = float(steps) / float(Engine.physics_ticks_per_second)
	gut.p("[O110] most play time per rendered frame: %d steps = %.3f s" % [steps, per_frame])
	assert_lt(per_frame, 1.0, "a frame after a suspend adds under a second of play")
	var w: Dictionary = {}
	RemoteProgress._acc = 0.0
	for i: int in 10:
		RemoteProgress.add_away(w, per_frame)
	assert_almost_eq(RemoteProgress.away_s(w), per_frame * 10.0, 1e-6)


# --- 3. Long absences and far stamps through the real migration ---------------------------------

func _old_save(saved: float, start: float, rocket_unix: float, played: float = 900.0) -> Dictionary:
	return {"version": 5, "saved_unix": saved, "created_unix": 100.0,
		"currencies": {"cubes": BigNum.from_float(250).serialize(), "parts": BigNum.from_float(7).serialize()},
		"stats": {"hexes_cleaned": 12, "time_played": played},
		"flags": {"tutorial_step": 9, "rocket_ready_unix": rocket_unix, "rocket_tier": 1,
			"research": {"done": ["scoop_beam"], "queue": ["soil_survey"], "active": {"id": "wide_beam", "start": start, "dur": 300.0}}},
		"world": {"hub_level": 2}, "orbit": {"schema": 1}}


## Old (v5) saves were the only ones whose timers ran on the wall clock. Migrate them with every
## hostile stamp: clock rolled back before the timer started, years later, 2^31 / 2^32, 1e15, a
## rocket stamp a million days ahead. Research left must stay in [0, dur], the rocket in [0, full],
## and nothing finishes during the migration itself.
func test_now_migration_bounds_every_hostile_stamp() -> void:
	_before = GameState.to_dict()
	var full: float = float(RocketTiers.def(1).get("recharge_s", 0.0))
	var rows: Array[String] = []
	var stamps: Array = [0.0, -1.0, 1.0, 5000.0, 2147483647.0, 2147483648.0, 4294967296.0, 1e15]
	for saved: float in stamps:
		for start_off: float in [-100.0, -1e9, 50.0, 1e9]:  # research started 100 s before, years before, after the save, years after
			for rocket_off: float in [120.0, -10.0, 1e11]:
				GameState.from_dict(SaveManager.migrate(_old_save(saved, saved + start_off, saved + rocket_off)))
				var rl: float = Research.remaining()
				var kl: float = RocketTiers.recharge_left()
				var ok: bool = is_finite(rl) and rl >= 0.0 and rl <= 300.0 + 1e-6 and is_finite(kl) and kl >= 0.0 and kl <= full + 1e-6
				if not ok:
					rows.append("saved %.0f start %+.0f rocket %+.0f -> research %s rocket %s" % [saved, start_off, rocket_off, str(rl), str(kl)])
	GameState.from_dict(_before)
	assert_eq(rows, [] as Array[String], "migrated timers out of bounds")


## v6+ saves: the play clock read back from disk is the only clock. A save whose time_played is
## behind its own timers (hand-edited or mixed generations) cannot wait longer than one full timer
## for the rocket (RocketTiers caps it). Research has no such cap: pinned as measured.
func test_now_timers_against_a_play_clock_behind_them() -> void:
	GameState.stats["time_played"] = 100.0
	GameState.flags["rocket_ready_at"] = 1e12
	var full: float = float(RocketTiers.def().get("recharge_s", 0.0))
	assert_almost_eq(RocketTiers.recharge_left(), full, 1e-6, "rocket: never more than one full recharge")
	GameState.flags["research"] = {"done": [], "queue": [], "active": {"id": "scoop_beam", "start": 1e9, "dur": 60.0}}
	var rl: float = Research.remaining()
	gut.p("[O110] research start 1e9 with time_played 100 -> remaining %.0f s" % rl)
	assert_gt(rl, 60.0, "repro_research_uncapped: research can wait longer than its own duration (fixture only)")
	assert_eq(Research.update().size(), 0)


# --- 4. Repeated reloads: away pay is claimed once ------------------------------------------------

## Disk model: `prof` is the profile file, `slot` the world slot (wallet + flags). Each cycle: Lumi is
## away x s (real add_away) and the profile is flushed, or the game dies first; she lands (real
## arrive on the stub crews; arrive writes the profile at once); the slot is saved, or the game dies
## and the same world is loaded again (arrive runs again). Ledger: seconds persisted in the profile
## vs seconds of pay persisted in the slot. `profile_fails`: the profile write after arrive and the
## retry before the next slot write both fail while the slot write succeeds.
func _reload_run(seed_: int, cycles: int, profile_fails: bool = false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var c := _crews()
	var prof: Dictionary = CradleMode.profile.duplicate(true)
	var slot: Dictionary = {"flags": GameState.flags.duplicate(true), "paid_s": 0.0, "cubes": 0.0}
	var paid_mem: float = 0.0
	var accrued: float = 0.0
	var worst_over: float = 0.0
	var arrivals: int = 0
	var reloads: int = 0
	for i: int in cycles:
		# Away.
		var x: float = float(rng.randi_range(120, 900))
		RemoteProgress.add_away(CradleMode.current_world(), x)
		if rng.randf() < 0.8:
			prof = CradleMode.profile.duplicate(true)  # flush with a save on the other world
			accrued += x
		else:
			CradleMode.profile = prof.duplicate(true)  # died before the flush: those seconds are gone
		# Land, maybe die and reload the same world several times before a slot save.
		while true:
			var r: Dictionary = RemoteProgress.arrive(c)
			arrivals += 1
			paid_mem += float(r.get("elapsed", 0.0))
			if not profile_fails:
				prof = CradleMode.profile.duplicate(true)
			if rng.randf() < 0.55:
				slot = {"flags": GameState.flags.duplicate(true), "paid_s": paid_mem, "cubes": GameState.get_currency("cubes").to_float()}
				worst_over = maxf(worst_over, float(slot["paid_s"]) - accrued)
				break
			reloads += 1
			GameState.flags = (slot["flags"] as Dictionary).duplicate(true)
			GameState.currencies["cubes"] = BigNum.from_float(float(slot["cubes"]))
			paid_mem = float(slot["paid_s"])
			CradleMode.profile = prof.duplicate(true)
		# Next trip starts from what is on disk (a reload between trips is harmless either way).
		CradleMode.profile = prof.duplicate(true)
		GameState.flags = (slot["flags"] as Dictionary).duplicate(true)
		paid_mem = float(slot["paid_s"])
	return {"accrued": accrued, "paid": float(slot["paid_s"]), "over": worst_over, "arrivals": arrivals, "reloads": reloads,
		"left": RemoteProgress.away_s(CradleMode.current_world())}


func test_now_repeated_reloads_never_pay_a_stay_twice() -> void:
	for seed_: int in [110, 1101, 11001]:
		CradleMode.profile = CradleMode.default_profile()
		GameState.flags.erase("landing_claim_id")
		GameState.currencies["cubes"] = BigNum.from_float(0.0)
		var r: Dictionary = _reload_run(seed_, 120)
		gut.p("[O110] seed %d: %d arrivals, %d reloads, accrued %.0f s, paid %.0f s, worst over %.0f s" % [
			seed_, r.arrivals, r.reloads, r.accrued, r.paid, r.over])
		assert_eq(r.over, 0.0, "seed %d: never more pay on disk than seconds on disk" % seed_)
		assert_eq(r.paid, r.accrued, "seed %d: every persisted second paid exactly once" % seed_)
		assert_gt(r.reloads, 30, "seed %d exercised reloads" % seed_)


## Minimized counterexample (conditional): profile writes fail, slot writes succeed. One stay of
## 600 s, flushed; land; slot saved; die; land again -> 600 s paid twice.
func test_now_repro_profile_write_failure_pays_a_stay_twice() -> void:
	var c := _crews()
	var w: Dictionary = CradleMode.current_world()
	RemoteProgress.add_away(w, 600.0)
	var prof: Dictionary = CradleMode.profile.duplicate(true)  # flushed before landing
	var r1: Dictionary = RemoteProgress.arrive(c)  # its save_profile fails: disk keeps `prof`
	var slot_flags: Dictionary = GameState.flags.duplicate(true)  # slot save succeeds
	CradleMode.profile = prof.duplicate(true)  # reload
	GameState.flags = slot_flags.duplicate(true)
	var r2: Dictionary = RemoteProgress.arrive(c)
	assert_eq(float(r1.get("elapsed", 0.0)), 600.0)
	assert_eq(float(r2.get("elapsed", 0.0)), 600.0, "repro_dup: the same 600 s paid on the second load")
	assert_eq(c.calls, [600.0, 600.0] as Array[float])


# --- 5. Steam Cloud "newest wall clock wins" under a clock set back / skewed --------------------

## Production fact behind section 5: GameState.to_dict stamps the system clock whatever stamp the
## game was loaded with, so a save written after loading a "future" save is "older" than it.
func test_now_to_dict_stamp_goes_backwards_after_a_future_load() -> void:
	GameState.saved_unix = Time.get_unix_time_from_system() + DAY  # loaded a save from a clock one day ahead
	var loaded: float = GameState.saved_unix
	var d: Dictionary = GameState.to_dict()
	if _patched_stamp():
		assert_eq(float(d["saved_unix"]), loaded + 1.0, "patched: one second past the loaded stamp")
		GameState.saved_unix = NAN
		assert_true(is_finite(float(GameState.to_dict()["saved_unix"])), "patched: a NaN stamp falls back to the clock")
		return
	assert_lt(float(d["saved_unix"]), loaded, "repro_stamp_backwards: the newer save carries the older stamp")
	assert_gt(_next_stamp(loaded, float(d["saved_unix"])), loaded, "proposed rule: never behind the loaded stamp")


func _write(path: String, stamp: float, marker: String, played: float) -> void:
	assert_true(SaveManager.write_dict(path, {"version": GameState.SAVE_VERSION, "saved_unix": stamp, "stats": {"time_played": played},
		"flags": {"m": marker}}))


func _read(path: String) -> Dictionary:
	return SaveManager.read_dict(path)


## Two computers, one cloud. A's clock runs `skew` ahead. Real SteamCloud.sync_dir at every start
## and push after every save (SteamService.on_saved). `rule` false: stamp = that computer's clock
## (base). true: the proposed monotonic stamp. Returns the progress marker each computer and the
## cloud end with.
func _two_pc(skew: float, rule: bool) -> Dictionary:
	var fake := FakeSteam.new()
	_made.append(fake)
	var cloud := SteamCloud.new(fake)
	var a: String = TMP_DIR.path_join("pc_a")
	var b: String = TMP_DIR.path_join("pc_b")
	DirAccess.make_dir_recursive_absolute(a)
	DirAccess.make_dir_recursive_absolute(b)
	var t0: float = 1.8e9  # true time
	var name: String = "slot_0.save"
	# A plays first: progress 1 (60 min played), stamped by A's clock.
	cloud.sync_dir(a)
	_write(a.path_join(name), t0 + skew, "P1", 3600.0)
	cloud.push(a.path_join(name), name)
	# Two hours later B starts, syncs down P1, plays, saves P2 (120 min played).
	cloud.sync_dir(b)
	var b_loaded: Dictionary = _read(b.path_join(name))
	var b_now: float = t0 + 7200.0
	var b_stamp: float = _next_stamp(float(b_loaded.get("saved_unix", 0.0)), b_now) if rule else b_now
	_write(b.path_join(name), b_stamp, "P2", 7200.0)
	cloud.push(b.path_join(name), name)
	# A starts again, then B starts again.
	var ra: Dictionary = cloud.sync_dir(a)
	var rb: Dictionary = cloud.sync_dir(b)
	return {"a": str(_read(a.path_join(name)).get("flags", {}).get("m", "")), "b": str(_read(b.path_join(name)).get("flags", {}).get("m", "")),
		"cloud": str(_cloud_marker(fake, name)), "pick_a": str(ra.get(name, "")), "pick_b": str(rb.get(name, "")),
		"b_bak": FileAccess.file_exists(b.path_join(name + ".local_bak"))}


func _cloud_marker(fake: FakeSteam, name: String) -> String:
	var tmp: String = TMP_DIR.path_join("probe.save")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_buffer(fake.files.get(name, PackedByteArray()))
	f.close()
	var m: String = str(SaveManager.read_dict(tmp).get("flags", {}).get("m", ""))
	DirAccess.remove_absolute(tmp)
	return m


func test_now_repro_skewed_clock_rolls_back_cloud_progress() -> void:
	# Minimized: the smallest skew that loses progress is just over the real gap (7200 s) + 0.5 s.
	var lost: Dictionary = _two_pc(7201.0, false)
	gut.p("[O110] base, A +7201 s: %s" % str(lost))
	assert_eq(lost["pick_a"], "local", "A keeps its older P1 and pushes it")
	assert_eq(lost["cloud"], "P1", "repro_rollback: the cloud now holds the older progress")
	assert_eq(lost["b"], "P1", "repro_rollback: B's newer P2 is replaced on its next start")
	assert_true(lost["b_bak"], "P2 survives only as slot_0.save.local_bak until the next replacement")
	var fine: Dictionary = _two_pc(7199.0, false)
	assert_eq(fine["b"], "P2", "below the gap the base rule keeps P2")
	assert_eq(fine["cloud"], "P2")


func test_rule_monotonic_stamp_keeps_the_newest_progress() -> void:
	for skew: float in [7201.0, DAY, 365.0 * DAY, 2147483648.0 - 1.8e9 + 1.0]:
		var r: Dictionary = _two_pc(skew, true)
		assert_eq(r["cloud"], "P2", "skew %.0f: cloud keeps P2" % skew)
		assert_eq(r["a"], "P2", "skew %.0f: A takes P2" % skew)
		assert_eq(r["b"], "P2", "skew %.0f: B keeps P2" % skew)
	# No skew and clock behind (A slow): still the newest.
	for skew: float in [0.0, -DAY]:
		assert_eq(_two_pc(skew, true)["cloud"], "P2")
		assert_eq(_two_pc(skew, false)["cloud"], "P2", "the base rule is right when A is not ahead")


# --- 6. Displays of far / backwards stamps (title, telescope) ----------------------------------

func test_now_ago_text_never_negative_or_broken() -> void:
	var now: float = Time.get_unix_time_from_system()
	var cases: Dictionary = {}
	for u: float in [0.0, -5.0, 1.0, now + DAY, now + 400.0 * DAY, now - 59.0, now - 3600.0, now - 3.0 * DAY, 2147483648.0, 1e18]:
		var s: String = TelescopeView.ago_text(u)
		cases[str(u)] = s
		assert_false(s.contains("-"), "no negative age for %s: %s" % [str(u), s])
		assert_ne(s, "", "a label for %s" % str(u))
	gut.p("[O110] ago_text: %s" % str(cases))


## main_menu._save_summary reads Time.get_datetime_dict_from_unix_time(int(saved + bias*60)) and
## indexes ["day"], ["month"] - 1, ["hour"], ["minute"]. Same expression on far stamps.
func test_now_title_date_expression_on_far_stamps() -> void:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0))
	var out: Array[String] = []
	for saved: float in [1.0, 2147483647.0, 2147483648.0, 4294967296.0, 253402300799.0, 1e15]:
		var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(saved + bias * 60))
		var ok: bool = dt.has("day") and dt.has("month") and int(dt["month"]) >= 1 and int(dt["month"]) <= 12
		out.append("%s -> %s" % [str(saved), str(dt) if ok else "BROKEN %s" % str(dt)])
		assert_true(ok, "title date for saved_unix %s: %s" % [str(saved), str(dt)])
	gut.p("[O110] title dates: %s" % "\n".join(out))
