extends GutTest
## F072: one long stretch of work against the same time cut into many resumes, for the
## crew at play (Continue) and for the crew away (landing claims). Income must not be
## paid twice, counters must not repeat, and what a resume costs is measured.

const Resume := preload("res://tools/fable/f072/resume_replay.gd")
const SECONDS := 600.0

var _saved: Array


func before_each() -> void:
	_saved = [GameState.currencies, GameState.stats, JunkCube.planet_radius, SphereCrew.active, GameState._income_log]
	GameState.stats = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.stats = _saved[1]
	JunkCube.planet_radius = _saved[2]
	SphereCrew.active = _saved[3]
	GameState._income_log = _saved[4]


## Continue every 60, 20 and 5 seconds against none, crew beside Lumi and far away.
## The ledger closes every time; a resume may cost work but never makes any.
func test_many_resumes_never_pay_twice_and_what_they_cost(beside: bool = use_parameters([false, true])) -> void:
	var rows: Array[String] = []
	var whole := 0.0
	for every: float in [0.0, 60.0, 20.0, 5.0]:
		GameState.stats = {}
		var world := Resume.new(self, 72)
		if beside:
			world.beside()
		world.run_resumed(SECONDS, every)
		var s := world.summary()
		if every == 0.0:
			whole = float(s["taken"])
		rows.append("%-8s resume every %3d s (%3d): taken %6.1f (%5.1f%% of unbroken) | sold %6.1f | lying %5.1f | forks %5.1f | hoppers %5.1f" % [
			"beside" if beside else "distant", int(every), world.reloads, s["taken"], 100.0 * float(s["taken"]) / whole, s["sold"], s["lying"], s["forks"], s["hopper"]])
		var what := "resume every %d s" % int(every)
		assert_lt(float(s["gap"]), float(s["written_off"]) + 0.01, what + ": nothing lost beyond the 5% write-off")
		assert_gt(float(s["gap"]), float(s["written_off"]) * 0.97 - 0.01, what + ": nothing created")
		assert_almost_eq(float(s["cubes"]), float(s["sold"]) * world.unit_value * Hub.trade_mult(), 0.01, what + ": the wallet is the sold units, once")
		assert_eq(float(GameState.stats.get("robot_bales", 0)), world.pressed_by_log(), what + ": each bale counted once")
		assert_lt(float(s["taken"]), whole * 1.02, what + ": a resume never speeds the crew up")
		assert_eq(world.claims(), "", what)
		world.close()
	gut.p("F072 Continue during %d s of work:\n%s" % [int(SECONDS), "\n".join(rows)])


## The away crew: one absence of T against twenty of T/20 on the same ground takes the
## same units from the same cells.
func test_one_long_absence_equals_many_short_ones_on_the_ground() -> void:
	var long := Resume.new(self, 72)
	var a := long.offline(SECONDS)
	var a_taken := long.taken()
	var a_cells := int(long.summary()["cells_clean"])
	long.close()
	var short := Resume.new(self, 72)
	var units := 0.0
	var cubes := 0.0
	for n: int in 20:
		var r := short.offline(SECONDS / 20.0)
		units += float(r["units"])
		cubes += float(r["cubes"])
	assert_almost_eq(units, float(a["units"]), 0.001, "same units")
	assert_almost_eq(cubes, float(a["cubes"]), 0.001, "same cubes")
	# Each landing that ends inside a cell near its 5% line can write that crumb off.
	gut.p("F072 offline ground: one absence took %.2f, twenty took %.2f, both reported %.2f" % [a_taken, short.taken(), units])
	assert_gt(short.taken(), a_taken - 0.01, "short absences never take less")
	assert_lt(short.taken() - a_taken, 20.0 * SphereCells.CLEAN_LEFT * SphereWork.UNITS_PER_CELL, "and at most one cell's last 5% more per landing")
	assert_eq(int(short.summary()["cells_clean"]), a_cells, "same cells finished")
	short.close()


## What the landing claim pays for short stays, and what an away unit is worth beside a
## unit sold at play. Measured for docs/fable/F072.md; only the facts the code promises
## are asserted.
func test_measure_short_stays_and_the_away_price() -> void:
	var fleet: Array = [{"type": "scoopie", "tier": 0, "role": "clean"}, {"type": "scoopie", "tier": 0, "role": "clean"},
		{"type": "scoopie", "tier": 0, "role": "clean"}, {"type": "haulbug", "tier": 0, "role": "haul"}]
	var snap := {"robots": fleet, "junk_hexes": 1000000}
	var floor_s := RemoteProgress.min_away_s()
	var one := RemoteProgress.pending(snap, {"away_s": 10.0 * (floor_s - 1.0)})
	var ten := 0.0
	for n: int in 10:
		ten += float(RemoteProgress.pending(snap, {"away_s": floor_s - 1.0})["cubes"])
	gut.p("F072 away: one stay of %d s pays %.1f; ten stays of %d s pay %.1f (stays under %d s pay nothing)" % [
		int(10.0 * (floor_s - 1.0)), one["cubes"], int(floor_s - 1.0), ten, int(floor_s)])
	assert_eq(ten, 0.0, "a stay under the minimum pays nothing")
	assert_gt(float(one["cubes"]), 0.0)
	var twice := RemoteProgress.pending(snap, {"away_s": 20.0 * (floor_s - 1.0)})
	assert_almost_eq(float(twice["cubes"]), 2.0 * float(one["cubes"]), 0.001, "above the minimum the pay is linear in time")
	# One unit of junk: away it pays its value x remote_factor in rate and no trade
	# multiplier; at play a crew sale pays value x Hub.trade_mult().
	var cfg := Hub.far_cfg()
	var growth := float(cfg.get("sell_growth", 1.0))
	var pace := maxf(0.05, float(cfg.get("pace", 1.0)))
	var rows: Array[String] = []
	for n: int in 7:
		var trade := pow(growth, n) / pace
		rows.append("%d far bases restored: play pays x%.3f a unit, away pays x1.000 a unit at %.0f%% speed | away income = %.1f%% of play income" % [
			n, trade, RemoteProgress.factor() * 100.0, 100.0 * RemoteProgress.factor() / trade])
	gut.p("F072 away price against play price (sell_growth %.2f, pace %.2f):\n%s" % [growth, pace, "\n".join(rows)])
	assert_almost_eq(Hub.trade_mult(), 1.0 / pace, 0.0001, "no far base restored in this test world")
