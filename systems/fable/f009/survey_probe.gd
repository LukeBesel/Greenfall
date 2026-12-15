extends RefCounted
## F009 probe: how long the Fabricator's shared work survey disagrees with the crew.
##
## The Bot Bay panel and the HUD ask the line every frame whether a robot type has a
## job (priority_options, the status line). The line answers from a survey it keeps
## for two seconds. This steps a real crew and a real line together, asks as a panel
## would, and compares every cached answer with a fresh one from the crew.
## Nothing here is wired into the game.

var types: Array[String] = ["scoopie", "haulbug"]
var clock := 0.0
var stale_s := {}          # type -> seconds the cached answer was wrong
var longest_s := {}        # type -> longest wrong streak
var flips := {}            # type -> times the true answer changed
var wrong_offers := 0      # frames a type with no job was offered as a priority
var missed_offers := 0     # frames a type with a job was not offered
var fresh_calls := 0       # surveys the line actually asked the crew for
var worst_ask_usec := 0    # slowest panel ask (cached path, includes any refresh)
var worst_fresh_usec := 0  # slowest fresh crew survey
var _streak := {}
var _truth := {}


## Wraps the line's work_fn to count and time real surveys. Call once after the adapters are set.
func attach(fab: BotFabricator) -> void:
	var inner := fab.work_fn
	fab.work_fn = func(type_id: String) -> bool:
		var t0 := Time.get_ticks_usec()
		var has: bool = inner.call(type_id)
		fresh_calls += 1
		worst_fresh_usec = maxi(worst_fresh_usec, Time.get_ticks_usec() - t0)
		return has


## One frame: `advance` moves the world (crew, events), then the line ticks and a panel asks.
## truth.call(type) -> bool is the crew's answer right now, bypassing the line.
func frame(fab: BotFabricator, delta: float, advance: Callable, truth: Callable) -> void:
	clock += delta
	advance.call(clock, delta)
	fab.tick(delta)
	var t0 := Time.get_ticks_usec()
	var offered := fab.priority_options()
	worst_ask_usec = maxi(worst_ask_usec, Time.get_ticks_usec() - t0)
	for t: String in types:
		var real: bool = truth.call(t)
		if _truth.has(t) and _truth[t] != real:
			flips[t] = int(flips.get(t, 0)) + 1
		_truth[t] = real
		var shown := offered.has(t)
		if shown == real:
			_streak[t] = 0.0
			continue
		if shown:
			wrong_offers += 1
		else:
			missed_offers += 1
		stale_s[t] = float(stale_s.get(t, 0.0)) + delta
		_streak[t] = float(_streak.get(t, 0.0)) + delta
		longest_s[t] = maxf(float(longest_s.get(t, 0.0)), float(_streak[t]))


func worst_stale_s() -> float:
	var w := 0.0
	for t: String in longest_s:
		w = maxf(w, float(longest_s[t]))
	return w


func line() -> String:
	return "worst stale %.2f s, wrong offers %d frames, missed offers %d frames, surveys %d, worst ask %d us, worst survey %d us" % [
		worst_stale_s(), wrong_offers, missed_offers, fresh_calls, worst_ask_usec, worst_fresh_usec]
