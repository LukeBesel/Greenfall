extends "res://tests/support/opening_pace.gd"
## F020: the event-driven predictor (systems/fable/f020/event_pace.gd) against the real-object
## opening simulation this file extends. At every goal transition that needs saving up, the
## predictor is given the wallet at that moment, the real bill and the earning rate seen so far,
## and must say how long the wait will be before the real simulation plays it.

const EventPace := preload("res://systems/fable/f020/event_pace.gd")

var _samples: Array = []
var _phase := ""
var _stretches: Array = []
var _predict_us := 0
## The last rates seen in an earlier phase, used until the new phase has its own loads.
var _stale: Dictionary = {}
## Whole-run tallies for the event model: goal rewards and block lumps seen so far.
var _loads_seen := 0
var _reward := {"cubes": 0.0, "parts": 0.0}
var _lumps := {"n": 0, "cubes": 0.0, "parts": 0.0}


func before_each() -> void:
	await super()
	_samples = []
	_stale = {}
	_loads_seen = 0
	_reward = {"cubes": 0.0, "parts": 0.0}
	_lumps = {"n": 0, "cubes": 0.0, "parts": 0.0}
	_stretches = []
	_phase = ""
	_predict_us = 0


func _now() -> float:
	return float(GameState.stats["time_played"])


func _have() -> Dictionary:
	return {"cubes": _balance("cubes"), "parts": _balance("parts"), "hexes": float(GameState.stats["hexes_cleaned"])}


## Earning changes when his tools or crew change. Rates are only pooled inside one phase.
func _phase_key() -> String:
	return "%s|%.2f|%.2f|%d|%d" % [Pace.baler_unlocked(), _player.capacity(), _player.stat("cube_value_mult"),
		int(_player.stat("scoop_rate") * 100.0), _fleet.robot_total()]


func _roll_phase() -> void:
	var key := _phase_key()
	if key == _phase:
		return
	if not _samples.is_empty():
		_stale = EventPace.rates(_samples)
	_phase = key
	_samples = []


func _sell_load(at_scale: bool = true) -> bool:
	_roll_phase()
	var t := _now()
	var have := _have()
	var step: int = _world.objectives.step
	var goals: int = _world.goals._done.size()
	var plain: Dictionary = EventPace.rates(_samples)
	if int(plain.n) == 0:
		plain = _stale
	var ok := super(at_scale)
	var now := _have()
	var x := {"s": _now() - t, "cubes": now.cubes - have.cubes, "parts": now.parts - have.parts, "hexes": now.hexes - have.hexes,
		"reward": _world.objectives.step != step or _world.goals._done.size() != goals}
	x["lump"] = x.hexes > 0.0
	_loads_seen += 1
	# What this load paid beyond an ordinary one goes to the goal stream or the block lump.
	var extra_c: float = maxf(0.0, x.cubes - float(plain.get("cubes", 0.0)))
	var extra_p: float = maxf(0.0, x.parts - float(plain.get("parts", 0.0)))
	if x.reward:
		_reward.cubes += extra_c
		_reward.parts += extra_p
	elif x.lump:
		_lumps.n += 1
		_lumps.cubes += extra_c
		_lumps.parts += extra_p
	_samples.append(x)
	return ok


func _earn(label: String, cost: Dictionary, min_hexes: int = 0) -> bool:
	_roll_phase()
	var bill := {"cubes": float(cost.get("cubes", 0.0)), "parts": float(cost.get("parts", 0.0)), "hexes": float(min_hexes)}
	var t0 := Time.get_ticks_usec()
	var rate: Dictionary = EventPace.rates(_samples)
	var source := "this phase"
	if int(rate.n) == 0 and not _stale.is_empty():
		rate = _stale
		source = "earlier phase"
	# With no block finished yet there is no measured hex rate. One load is this share of a block.
	var prior := {"hexes": _player.capacity() * Pace.PRESS_AT / SphereField.FLAT_HEX_VOL}
	var guess: Dictionary = EventPace.wait(_have(), bill, rate, prior)
	var lump := {"cubes": Economy.hex_bonus(SphereField.FLAT_HEX_VOL).to_float(), "parts": float(Economy.read_json("res://data/parts.json")["hex_salvage"]["parts"])}
	if int(_lumps.n) > 0:
		lump = {"cubes": _lumps.cubes / _lumps.n, "parts": _lumps.parts / _lumps.n}
	var stream := {"cubes": _reward.cubes / maxi(_loads_seen, 1), "parts": _reward.parts / maxi(_loads_seen, 1)}
	var crew: float = _fleet.count("scoopie") * CrewRate.unit_rate("scoopie", 0) / SphereWork.UNITS_PER_CELL
	var events: Dictionary = EventPace.walk(_have(), bill, EventPace.rates(_samples.filter(func(s: Dictionary) -> bool: return not s.lump)) if int(rate.n) > 0 and source == "this phase" else rate,
		{"hex_lump": lump, "reward": stream, "crew_hex_s": crew, "hex_prior": prior.hexes})
	_predict_us += Time.get_ticks_usec() - t0
	var start := _now()
	var loads := _loads
	var ok := super(label, cost, min_hexes)
	_stretches.append({"label": label, "actual_s": _now() - start, "actual_loads": _loads - loads,
		"predicted_s": float(guess.seconds), "predicted_loads": int(guess.loads), "binding": str(guess.binding), "samples": int(rate.n), "source": source,
		"events_s": float(events.seconds), "events_loads": int(events.loads), "events_binding": str(events.binding), "events": int(events.events)})
	return ok


func _report_route(real_us: int) -> Dictionary:
	var waits: Array = _stretches.filter(func(x: Dictionary) -> bool: return float(x.actual_s) > 0.0 or float(x.predicted_s) > 0.0 or float(x.events_s) > 0.0)
	for x: Dictionary in waits:
		print("[f020] %s | %s | actual %.0f s (%d loads) | steady %s s (%d loads, short of %s, %d loads of %s) | events %s s (%d loads, short of %s, %d block events)" % [
			_route, x.label, x.actual_s, x.actual_loads, ("%.0f" % x.predicted_s) if not is_inf(x.predicted_s) else "no estimate",
			x.predicted_loads, x.binding, x.samples, x.source,
			("%.0f" % x.events_s) if not is_inf(x.events_s) else "no estimate", x.events_loads, x.events_binding, x.events])
	var by_events: Array = waits.map(func(x: Dictionary) -> Dictionary: return {"label": x.label, "actual_s": x.actual_s, "predicted_s": x.events_s})
	var es: Dictionary = EventPace.score(by_events)
	var el: Dictionary = EventPace.longest(by_events, "predicted_s")
	print("[f020-events] %s | %d scored | actual %.0f s, predicted %.0f s (%+.1f%%) | mean abs error %.1f s, bias %+.1f s, %.0f%% within 30 s | worst %+.0f s at %s | longest idle: model %s %.0f s" % [
		_route, es.n, es.actual_s, es.predicted_s, 100.0 * (es.predicted_s - es.actual_s) / maxf(es.actual_s, 1.0), es.mae_s, es.bias_s,
		100.0 * es.within, es.worst_s, es.worst, el.get("label", ""), float(el.get("predicted_s", 0.0))])
	var score: Dictionary = EventPace.score(waits)
	var real_long: Dictionary = EventPace.longest(waits, "actual_s")
	var model_long: Dictionary = EventPace.longest(waits, "predicted_s")
	print("[f020-score] %s | %d waits of %d transitions, %d scored | actual %.0f s, predicted %.0f s (%+.1f%%) | mean abs error %.1f s, bias %+.1f s, %.0f%% within 30 s | worst %+.0f s at %s | longest idle: real %s %.0f s, model %s %.0f s | predictor %d us, real sim %d ms" % [
		_route, waits.size(), _stretches.size(), score.n, score.actual_s, score.predicted_s,
		100.0 * (score.predicted_s - score.actual_s) / maxf(score.actual_s, 1.0), score.mae_s, score.bias_s, 100.0 * score.within,
		score.worst_s, score.worst, real_long.get("label", ""), float(real_long.get("actual_s", 0.0)),
		model_long.get("label", ""), float(model_long.get("predicted_s", 0.0)), _predict_us, real_us / 1000])
	return {"score": score, "events": es, "waits": waits, "real_long": real_long, "model_long": model_long, "events_long": el}


func _run(generator: bool, perk: String = "") -> Dictionary:
	var t0 := Time.get_ticks_usec()
	_play_opening(generator, perk)
	return _report_route(Time.get_ticks_usec() - t0)


## Measured 15 Dec 2026: the event model's total is within 15% on every route (steady: 38 to 57%).
## The bounds leave headroom for small data changes, not for a broken model.
func _check(out: Dictionary) -> void:
	var es: Dictionary = out.events
	assert_eq(int(es.n), out.waits.size(), "every wait gets an estimate")
	assert_lt(absf(float(es.predicted_s) - float(es.actual_s)) / float(es.actual_s), 0.25, "event model total within 25% of the real simulation")
	assert_lt(float(es.mae_s), float(out.score.mae_s), "events beat the steady rate on mean error")
	assert_lt(float(es.mae_s), 45.0, "mean error per wait under 45 s")


func test_predictor_arithmetic() -> void:
	var rate := {"s": 10.0, "cubes": 5.0, "parts": 1.0, "hexes": 0.0}
	assert_eq(EventPace.wait({"cubes": 20.0, "parts": 3.0}, {"cubes": 20.0, "parts": 3.0}, rate).loads, 0)
	var w: Dictionary = EventPace.wait({"cubes": 0.0, "parts": 0.0}, {"cubes": 21.0, "parts": 3.0}, rate)
	assert_eq(w.loads, 5)
	assert_eq(w.binding, "cubes")
	assert_almost_eq(float(w.seconds), 50.0, 0.001)
	assert_eq(EventPace.wait({}, {"parts": 30.0, "cubes": 5.0}, rate).binding, "parts")
	assert_eq(EventPace.wait({}, {"hexes": 1.0}, rate).loads, -1, "no hex rate, no estimate")
	assert_eq(EventPace.wait({}, {"hexes": 1.0}, rate, {"hexes": 0.25}).loads, 4, "a prior fills a rate that is still zero")
	var r: Dictionary = EventPace.rates([{"s": 10.0, "cubes": 4.0, "parts": 1.0, "hexes": 0.0, "reward": false},
		{"s": 10.0, "cubes": 104.0, "parts": 1.0, "hexes": 0.0, "reward": true}])
	assert_almost_eq(float(r.cubes), 4.0, 0.001, "a goal reward is not part of the rate")
	var s: Dictionary = EventPace.score([{"actual_s": 100.0, "predicted_s": 90.0, "label": "a"}, {"actual_s": 10.0, "predicted_s": 50.0, "label": "b"}])
	assert_almost_eq(float(s.mae_s), 25.0, 0.001)
	assert_almost_eq(float(s.bias_s), 15.0, 0.001)
	assert_eq(s.worst, "b")
	# A block finished every 4 loads pays a lump that a steady rate does not see.
	var e: Dictionary = EventPace.walk({}, {"cubes": 100.0}, {"s": 10.0, "cubes": 5.0, "hexes": 0.25}, {"hex_lump": {"cubes": 30.0}})
	assert_eq(e.loads, 8, "5 a load plus 30 every fourth load reaches 100 in 8 loads, not 20")
	assert_eq(e.events, 2)
	assert_eq(EventPace.walk({}, {"hexes": 2.0}, {"s": 10.0}, {"crew_hex_s": 0.05}).loads, 4, "the crew alone finishes blocks on the clock")


func test_standard_opening() -> void:
	var out := _run(false)
	assert_gt(out.waits.size(), 3, "the opening has several waits to predict")
	_check(out)
	await get_tree().process_frame


func test_generator_detour() -> void:
	var out := _run(true)
	assert_gt(out.waits.size(), 3)
	_check(out)
	await get_tree().process_frame


func test_pressure_first() -> void:
	var out := _run(false, "compactor_pressure")
	assert_gt(out.waits.size(), 3)
	_check(out)
	await get_tree().process_frame


func test_carry_stack_first() -> void:
	var out := _run(false, "carry_stack")
	assert_gt(out.waits.size(), 3)
	_check(out)
	await get_tree().process_frame
