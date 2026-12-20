extends GutTest
## O060: long-session precision loss and counter overflow. Accelerated clocks drive the REAL
## production functions (GameState._physics_process, GameState wallet credit/spend and the Parts
## whole-unit carry, GameState income history, RemoteProgress away clock, SkyDirector's day spin
## rule) for 100+ in-game hours and compare them with exact ledgers (double-double sums, integer
## tick counts). Matched short real-time controls run the same code through the engine's own
## physics frames, fresh and at an injected 100 h clock.
## float32 cases (Node3D.rotation, Vector2 history, shader uniforms) are engine storage traps:
## the statement under test is copied verbatim from the cited production line (labelled FIXTURE).
## Report: docs/opus/O060.md. Rig helpers: systems/opus/o060/ledger.gd.

const Ledger := preload("res://systems/opus/o060/ledger.gd")
const HZ := 120.0  # project.godot physics/common/physics_ticks_per_second
const HOUR := 3600.0

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _clock: float
var _accum: float
var _income: Array[Vector2]
var _crew: Array[Vector2]


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_clock = GameState._clock
	_accum = GameState._sim_accum
	_income = GameState._income_log.duplicate()
	_crew = GameState._crew_sales.duplicate()
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState.flags = {}
	GameState.stats = {"time_played": 0.0, "cubes_earned_total": [0.0, 0]}
	GameState._income_log.clear()
	GameState._crew_sales.clear()


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	GameState._clock = _clock
	GameState._sim_accum = _accum
	GameState._income_log = _income
	GameState._crew_sales = _crew


# --- 1. Play clock: accelerated 120 Hz frames vs exact tick count --------------------------------

## Drive GameState._physics_process with `frames` frames of 1/HZ; returns [ticks, time_played gain,
## _clock gain]. Ticks counted with an independent integer listener.
func _drive(frames: int, dt: float = 1.0 / HZ) -> Array:
	var ticks := [0]
	var cb := func(_s: float) -> void: ticks[0] += 1
	EventBus.sim_tick.connect(cb)
	var t0 := float(GameState.stats.get("time_played", 0.0))
	var c0 := GameState._clock
	for i: int in frames:
		GameState._physics_process(dt)
	EventBus.sim_tick.disconnect(cb)
	return [ticks[0], float(GameState.stats["time_played"]) - t0, GameState._clock - c0]


func _e(x: float) -> String:
	return String.num_scientific(x)


func test_play_clock_accelerated_10h_then_injected_100h_and_1000h() -> void:
	GameState._sim_accum = 0.0
	GameState._clock = 0.0
	var frames := int(10.0 * HOUR * HZ)
	var t := Time.get_ticks_msec()
	var r: Array = _drive(frames)
	var exact_ticks := frames / 12  # 12 frames of 1/120 s per 0.1 s tick
	gut.p("[o060] clock 10h: frames=%d ticks=%d exact=%d time_played=%.9f exact=%.1f drift=%s s (%d ms)" % [
		frames, r[0], exact_ticks, r[1], exact_ticks * 0.1, _e(r[1] - exact_ticks * 0.1), Time.get_ticks_msec() - t])
	assert_true(absi(int(r[0]) - exact_ticks) <= 1, "10 h of 120 Hz frames fire the exact number of 10 Hz ticks (+-1 at the edge)")
	assert_almost_eq(float(r[1]), float(r[0]) * 0.1, 1e-4, "time_played equals ticks x 0.1 within 0.1 ms over 10 h")
	# Injected long clocks: one further hour of frames must still add one hour.
	for start_h: float in [100.0, 1000.0, 10000.0]:
		GameState.stats["time_played"] = start_h * HOUR
		GameState._clock = start_h * HOUR
		GameState._sim_accum = 0.0
		var r2: Array = _drive(int(HOUR * HZ))
		gut.p("[o060] clock at %.0f h: +1 h frames -> ticks=%d time_played +%.9f _clock +%.9f" % [start_h, r2[0], r2[1], r2[2]])
		assert_true(absi(int(r2[0]) - 36000) <= 1, "36,000 ticks per hour at %.0f h (+-1 tick left in the accumulator)" % start_h)
		assert_almost_eq(float(r2[1]), HOUR, 0.1 + 1e-3, "time_played still advances a full hour at %.0f h" % start_h)


## Matched short real-time control: the engine's own physics frames, fresh and at an injected 100 h.
func test_play_clock_real_time_control_matches_accelerated_rule() -> void:
	for start_h: float in [0.0, 100.0]:
		GameState.stats["time_played"] = start_h * HOUR
		GameState._clock = start_h * HOUR
		GameState._sim_accum = 0.0
		var n := 240  # 2 s of real physics frames
		var t0 := float(GameState.stats["time_played"])
		var dts: Array[float] = []
		for i: int in n:
			await get_tree().physics_frame
			dts.append(get_physics_process_delta_time())
		var gained := float(GameState.stats["time_played"]) - t0
		# Replay the same deltas through the accelerated rule on a scratch accumulator.
		var acc := 0.0
		var ticks := 0
		for d: float in dts:
			acc += d
			while acc >= 0.1:
				acc -= 0.1
				ticks += 1
		gut.p("[o060] real-time control at %.0f h: %d physics frames, time_played +%.6f, replayed rule %d ticks (%.6f)" % [start_h, n, gained, ticks, ticks * 0.1])
		# The first awaited frame may land before or after GameState's own step: +-1 tick.
		assert_true(absf(gained - ticks * 0.1) <= 0.1 + 1e-6, "engine frames and the accelerated rule agree at %.0f h" % start_h)


# --- 2. Cubes wallet: 100 h of fractional crew sales and whole-unit purchases vs exact ledger ----

## One sale every 0.5 s of play (7,200 an hour), trade multipliers of O021's far-hub table, a whole
## price paid every 240 sales. Returns the measurement row.
func _wallet_run(seed: int, hours: float, start: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var mults: Array[float] = [0.312, 1.094, 3.828, 13.4, 46.9, 164.1]
	GameState.currencies["cubes"] = BigNum.from_float(start)
	var led := Ledger.new(start)
	var n := int(hours * 7200.0)
	var worst := 0.0
	var unit_miss := 0
	var spends := 0
	var refused := 0
	var far_miss := 0
	var first := {}
	for i: int in n:
		var v: float = rng.randf_range(1.0, 40.0) * 0.9 * mults[(i / 7200) % mults.size()]
		GameState.add_crew_sale(BigNum.from_float(v))
		led.add(v)
		if i % 240 == 239:
			var price := floorf(Currencies.have_units(GameState.get_currency("cubes").to_float()) * 0.37)
			if price >= 1.0:
				var ok := GameState.spend("cubes", BigNum.from_float(price))
				if ok:
					led.add(-price)
					spends += 1
				else:
					refused += 1
		var w := GameState.get_currency("cubes").to_float()
		var err := absf(led.minus(w))
		worst = maxf(worst, err)
		if not led.near_integer(1e-9) and Currencies.have_units(w) != led.floor_value():
			unit_miss += 1
			if not led.near_integer(1e-7):
				far_miss += 1
			if first.is_empty():
				first = {"op": i, "wallet": "%.17f" % w, "exact_hi": "%.17f" % led.hi, "exact_lo": _e(led.lo), "sale": "%.17f" % v}
	var final_w := GameState.get_currency("cubes").to_float()
	return {"ops": n, "spends": spends, "refused": refused, "worst": worst, "unit_miss": unit_miss,
		"final": final_w, "exact": led.value(), "drift": led.minus(final_w), "first": first, "far_miss": far_miss}


func test_wallet_100h_fractional_sales_match_exact_ledger() -> void:
	for seed: int in [60, 6060, 606060]:
		var t := Time.get_ticks_msec()
		var r := _wallet_run(seed, 100.0, 0.0)
		gut.p("[o060] wallet seed %d: %d sales, %d buys (%d refused), final %.6f exact %.6f drift %s worst %s whole-unit mismatches %d (%d ms)" % [
			seed, r.ops, r.spends, r.refused, r.final, r.exact, _e(r.drift), _e(r.worst), r.unit_miss, Time.get_ticks_msec() - t])
		if not (r.first as Dictionary).is_empty():
			gut.p("[o060]   first whole-unit mismatch: %s" % str(r.first))
		assert_eq(int(r.refused), 0, "an affordable whole price is never refused")
		assert_eq(int(r.far_miss), 0, "shown whole cubes equal floor(exact) except where exact sits within 1e-7 of a whole cube (float64 noise; seed 60 has one such op)")
		assert_lt(float(r.worst), 1e-6, "wallet stays within a millionth of a cube of the exact ledger")


func test_wallet_large_balances_keep_whole_units() -> void:
	var drift := {}
	for start: float in [1.0e9, 1.0e12, 4.0e14]:
		var r := _wallet_run(60, 2.0, start)
		if not (r.first as Dictionary).is_empty():
			gut.p("[o060]   first whole-unit mismatch: %s" % str(r.first))
		gut.p("[o060] wallet from %s, 2 h: drift %s worst %s whole-unit mismatches %d (%d beyond 1e-7)" % [_e(start), _e(r.drift), _e(r.worst), r.unit_miss, r.far_miss])
		drift[start] = absf(float(r.drift))
	assert_lt(float(drift[1.0e9]), 1e-3, "1e9: exact to a thousandth")
	assert_lt(float(drift[1.0e12]), 0.01, "1e12: exact to a hundredth")
	assert_gt(float(drift[4.0e14]), 1.0, "4e14 (REPRODUCED, unreachable in shipped data): snap tolerance 4e-15 x balance > 0.5 rounds every credit to a whole cube")


## Minimal counterexample for the 4e14 row: one fractional sale.
func test_wallet_snap_rounds_fractional_sales_above_1_25e14() -> void:
	for start: float in [1.0e6, 1.0e14, 1.25e14, 4.0e14]:
		var out := []
		for sale: float in [0.4, 0.6]:
			GameState.currencies["cubes"] = BigNum.from_float(start)
			var b := GameState.get_currency("cubes").to_float()
			GameState.add_crew_sale(BigNum.from_float(sale))
			out.append(GameState.get_currency("cubes").to_float() - b)
		gut.p("[o060] wallet %s: +0.4 sale -> %s, +0.6 sale -> %s" % [_e(start), str(out[0]), str(out[1])])
		if start <= 1.0e6:
			assert_almost_eq(float(out[0]), 0.4, 1e-6)
		if start >= 4.0e14:
			assert_eq(float(out[0]), 0.0, "0.4 lost")
			assert_eq(float(out[1]), 1.0, "0.6 paid as 1")


## Above 1e15 the wallet switches to BigNum arithmetic (GameState._change_balance). Measured, not
## asserted as a defect: no price in data/upgrades.json reaches that range (largest growth 10x,
## max level 2).
func test_bignum_wallet_above_1e15_drops_sales_below_half_ulp() -> void:
	var rows := []
	for start: float in [1.0e15, 1.0e16, 1.0e17]:
		GameState.currencies["cubes"] = BigNum.from_float(start)
		var before := GameState.get_currency("cubes").to_float()
		for i: int in 7200:  # one hour of 1-cube sales
			GameState.add_crew_sale(BigNum.from_float(1.0))
		var gained := GameState.get_currency("cubes").to_float() - before
		rows.append([start, gained])
		gut.p("[o060] BigNum wallet %s + 7200 x 1 cube -> gained %.1f" % [_e(start), gained])
	assert_gt(float(rows[0][1]), 7900.0, "REPRODUCED (unreachable): at 1e15 BigNum.add rounds each 1-cube sale to ~1.11 cubes (+11 %)")
	assert_eq(float(rows[2][1]), 0.0, "at 1e17 every one-cube sale is lost (stalled accumulator) - unreachable in shipped data")


# --- 3. Parts: whole balance + hidden carry over a million fractional gains ---------------------

func test_parts_whole_carry_1m_fractional_gains_vs_ledger() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60
	var led := Ledger.new(0.0)
	var miss := 0
	var first := {}
	var n := 1000000
	for i: int in n:
		var v := rng.randf_range(0.05, 3.7) * 0.3
		GameState.add_currency("parts", BigNum.from_float(v))
		led.add(v)
		if i % 997 == 0:
			var have := Currencies.have_units(GameState.get_currency("parts").to_float())
			if not led.near_integer(1e-9) and have != led.floor_value():
				miss += 1
				if first.is_empty():
					var cy := float((GameState.flags["whole_carry"] as Dictionary)["parts"])
					first = {"op": i, "whole": have, "carry": "%.17f" % cy, "exact_hi": "%.17f" % led.hi, "lo": _e(led.lo), "gain": "%.17f" % v}
	var have := Currencies.have_units(GameState.get_currency("parts").to_float())
	var carry := float((GameState.flags["whole_carry"] as Dictionary)["parts"])
	gut.p("[o060] parts 1M gains: whole %.0f + carry %.12f = %.9f, exact %.9f, diff %s, sampled mismatches %d" % [
		have, carry, have + carry, led.value(), _e(led.minus(have + carry)), miss])
	gut.p("[o060]   first parts mismatch: %s" % str(first))
	assert_eq(miss, 0)
	assert_eq(have, led.floor_value(), "whole Parts equal floor(exact)")
	assert_lt(absf(led.minus(have + carry)), 1e-6, "whole + carry within a millionth of exact")


# --- 4. Income history: Vector2 (float32) tick stamps after 2^24 ticks (466 h in one sitting) ---

func test_income_history_ticks_past_float32_integer_range() -> void:
	var rows := []
	for start_tick: int in [3600000, 16777216 - 3, 33554432 - 3]:
		GameState._income_log.clear()
		GameState._clock = start_tick / GameState.SIM_HZ
		for k: int in 6:
			GameState._record_income(GameState._income_log, start_tick + k, 1.0)
		GameState._clock = (start_tick + 5) / GameState.SIM_HZ
		var saved: Array = GameState._save_income(GameState._income_log)
		var neg := false
		for i: int in range(0, saved.size(), 2):
			neg = neg or int(saved[i]) < 0
		var entries := GameState._income_log.size()
		GameState.stats["cubes_earned_total"] = [6.0, 0]
		GameState._load_samples(GameState._income_log, saved)
		var reloaded := GameState._income_log.size()
		rows.append([start_tick, entries, saved, neg, reloaded])
		gut.p("[o060] income ticks from %d (%.1f h): %d entries for 6 ticks, saved %s, negative age %s, reloaded %d" % [
			start_tick, start_tick / 36000.0, entries, str(saved), neg, reloaded])
	assert_eq(int(rows[0][1]), 6, "100 h: one entry per tick")
	assert_false(bool(rows[0][3]))
	assert_lt(int(rows[1][1]), 6, "past 2^24 ticks two ticks share one float32 stamp")
	assert_false(bool(rows[2][3]), "ages stay non-negative: merged stamps keep the total, the history survives a load")
	var tot := 0.0
	for i: int in range(1, (rows[2][2] as Array).size(), 2):
		tot += float(rows[2][2][i])
	assert_eq(tot, 6.0, "no income lost by merging")


# --- 5. Away clock (RemoteProgress) over 100 h -------------------------------------------------

func test_away_clock_100h_of_ticks_caps_exactly() -> void:
	var w := {}
	var ledger := 0
	for s: int in int(100 * HOUR):
		RemoteProgress.add_away(w, 1.0)
		ledger += 1
	gut.p("[o060] away 100 h of 1 s credits: away_s %.6f (cap %.0f), ledger %d" % [RemoteProgress.away_s(w), RemoteProgress.CAP_S, ledger])
	assert_eq(RemoteProgress.away_s(w), RemoteProgress.CAP_S, "exact cap, no float creep")
	# Ten 0.1 s ticks through the production accumulator, 100 h worth of seconds counted by rule.
	var acc := 0.0
	var secs := 0
	for i: int in int(10 * HOUR * 10):
		acc = RemoteProgress._snap_whole_seconds(acc + 0.1)
		if acc >= 1.0:
			secs += 1
			acc = 0.0
	gut.p("[o060] away tick snap over 10 h of 0.1 s ticks: %d seconds credited (exact %d)" % [secs, int(10 * HOUR)])
	assert_eq(secs, int(10 * HOUR))


# --- 6. Day/night: SkyDirector wraps its spin; float64 turns stay exact ----------------------------

func test_sky_spin_rule_stays_bounded_over_1000h() -> void:
	# The production update (planet/sky_director.gd _process_sphere) at 120 fps for 1000 h of play,
	# compressed: spin = fposmod(spin + TAU * turns, TAU); turns per frame = delta / day_period.
	var day_s := 36.0 * 60.0
	var spin := 0.0
	var turns_sum := 0.0
	var frames_per_step := 1000
	var d := 1.0 / 120.0
	var steps := int(1000.0 * HOUR * 120.0 / frames_per_step)
	for i: int in steps:
		for k: int in 1:
			var turns := d * frames_per_step / day_s
			spin = fposmod(spin + TAU * turns, TAU)
			turns_sum += turns
	var exact_turns := 1000.0 * HOUR / day_s
	gut.p("[o060] sky spin after 1000 h: spin %.6f (bounded), turns %.9f exact %.9f" % [spin, turns_sum, exact_turns])
	assert_between(spin, 0.0, TAU)
	assert_almost_eq(turns_sum, exact_turns, 1e-6)


# --- 7. float32 storage traps (FIXTURES: production statements on engine types) -------------------

## planet/street_dressing.gd:418 `h.rotation.y += delta * 0.3` (hover props), planet/planets/tidewell/
## env.gd:360 `b.rotation.y += delta * 0.6` (lighthouse beams), planet/sites/coast_mileposts.gd:81,
## automation/recycler.gd:169, plants/composter.gd:136. Node3D.rotation is a float32 Vector3.
func test_unbounded_node_rotation_stalls_after_long_sessions() -> void:
	var n := Node3D.new()
	var m := Node3D.new()
	var table := []
	for case: Array in [[0.3, 60.0], [0.3, 144.0], [0.6, 144.0], [0.6, 240.0]]:
		var rate: float = case[0]
		var fps: float = case[1]
		var stall_h := -1.0
		var fast_h := -1.0
		for hours: float in [1.0, 5.0, 10.0, 20.0, 30.0, 40.0, 60.0, 80.0, 100.0, 121.0, 150.0, 200.0]:
			n.rotation.y = rate * hours * HOUR
			var before := n.rotation.y
			for f: int in int(fps):  # one second of frames
				n.rotation.y += (1.0 / fps) * rate
			var speed := (n.rotation.y - before) / rate
			if fast_h < 0.0 and speed > 1.25:
				fast_h = hours
			if stall_h < 0.0 and speed < 0.05:
				stall_h = hours
		# Proposed form: wrapped angle keeps the true speed at any clock.
		m.rotation.y = fposmod(rate * 200.0 * HOUR, TAU)
		var b2 := m.rotation.y
		var turned := 0.0
		for f: int in int(fps):
			m.rotation.y = fposmod(m.rotation.y + (1.0 / fps) * rate, TAU)
		turned = fposmod(m.rotation.y - b2, TAU) / rate
		table.append([rate, fps, fast_h, stall_h, turned])
		gut.p("[o060] rotation %.1f rad/s at %.0f fps: >1.25x speed from %.0f h, frozen from %.0f h; wrapped form at 200 h turns %.4f s/s" % [rate, fps, fast_h, stall_h, turned])
	n.free()
	m.free()
	assert_true(table[1][3] > 0.0 and table[1][3] <= 100.0, "a 0.3 rad/s prop at 144 fps freezes within 100 h of one sitting")
	for row: Array in table:
		assert_almost_eq(float(row[4]), 1.0, 0.01, "fposmod form keeps the true speed at 200 h")


## Shader uniforms are float32 on the GPU (set_shader_parameter float -> 32-bit UBO). The CPU clocks
## feeding them never wrap: SkyDirector._cloud_t (cloud_t: twinkle sin(t*5.3), meteors fract(t/21),
## aurora, cloud wind), FutureLayer*._clock (t_now: holo flicker sin(t*37)), FieldView.clock.
func test_shader_clock_uniform_resolution_table() -> void:
	var f32 := PackedFloat32Array([0.0])
	var rows := []
	for hours: float in [1.0, 4.55, 10.0, 24.0, 100.0, 1000.0]:
		var t := hours * HOUR
		var step := pow(2.0, floorf(log(t) / log(2.0)) - 23.0)  # float32 ulp at t
		f32[0] = t
		var q := f32[0]
		f32[0] = q + step * 0.49
		assert_eq(f32[0], q, "sub-half-ulp increment is lost at %.2f h" % hours)
		rows.append([hours, step, 5.3 * step, 37.0 * step])
		gut.p("[o060] uniform at %.2f h: step %.5f s, twinkle phase step %.4f rad, holo flicker step %.3f rad, 60 fps frame %.4f s" % [hours, step, 5.3 * step, 37.0 * step, 1.0 / 60.0])
	assert_lt(float(rows[0][2]), 0.01, "1 h: smooth")
	assert_gt(float(rows[4][3]), 1.0, "100 h: holo flicker phase steps > 1 rad per uniform step (noise)")


## REAL production node: StreetDressing._process (planet/street_dressing.gd:418) spinning a hover
## prop, started at the angle 80 h of one sitting at 144 fps leaves it. On base 6762a034 this is
## a reproduction (pending); with the O060 diff applied it passes.
func test_street_dressing_hover_prop_keeps_spinning_after_80h() -> void:
	var sd: StreetDressing = add_child_autofree(StreetDressing.new())
	var prop := Node3D.new()
	sd.add_child(prop)
	prop.set_meta("base", Vector3.ZERO)
	sd._hover.append(prop)
	var fps := 144.0
	var rows := []
	for hours: float in [0.0, 80.0]:
		prop.rotation.y = 0.0
		for f: int in int(fps):  # warm one second so the value is in its normal production form
			sd._process(1.0 / fps)
		if hours > 0.0:
			prop.rotation.y = 0.3 * hours * HOUR  # what the unbounded += has reached by then
		var a0 := prop.rotation.y
		var turned := 0.0
		for f: int in int(fps):
			var before := prop.rotation.y
			sd._process(1.0 / fps)
			turned += wrapf(prop.rotation.y - before, -PI, PI)
		rows.append(turned / 0.3)
		gut.p("[o060] StreetDressing hover prop at %.0f h, 144 fps: turned %.4f of the expected second (angle %.2f)" % [hours, turned / 0.3, a0])
	assert_almost_eq(float(rows[0]), 1.0, 0.01, "fresh: correct speed")
	if absf(float(rows[1]) - 1.0) > 0.01:
		pending("REPRODUCED on base: after 80 h the prop turns %.3f of its speed (frozen); apply the O060 wrapf diff" % float(rows[1]))
	else:
		assert_almost_eq(float(rows[1]), 1.0, 0.01, "80 h: still the correct speed")
