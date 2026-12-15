extends RefCounted
## F104. One accepted Bot Bay activation per burst of presses.
##
## A burst is a run of presses on one Bay with less than QUIET_MS between
## neighbours. The game's own guard (ListDetail.REACT_MS, 450 ms) lives in the
## panel and only spaces presses out: a longer mash, or a rebuilt panel, lands
## the next press on the row's NEW action. On a Bot Bay that turns "Release"
## into a paid 60 second order. This gate lives beside the orders (one per
## fleet), so a rebuilt panel changes nothing, and it never re-arms while the
## finger keeps going.
##
## Usage: wrap the row's own action.
##   act = func() -> bool: return gate.run(bay.key, now_ms, real_act)
## Nothing here knows about robots or money. The real action still decides.

const QUIET_MS := 700

var quiet_ms: int = QUIET_MS
var _last := {}  # key -> ms of the latest press
var _used := {}  # key -> true once this burst had its accepted action
## Presses the gate swallowed (for the report and for a silent refusal).
var swallowed: int = 0


## Call for EVERY press on the Bay's row, also the ones the panel drops (its
## own 450 ms guard, a busy row with no action). A press the gate never hears
## about looks like a rest: wrapping only the action lets a mash through again
## (6 of 120 random bursts in test_fable_104).
func touch(key: String, now_ms: int) -> void:
	if now_ms - int(_last.get(key, -1000000000)) >= quiet_ms:
		_used.erase(key)
	_last[key] = now_ms


## True when this press may try the action. Every press keeps the burst alive.
func press(key: String, now_ms: int) -> bool:
	touch(key, now_ms)
	if _used.has(key):
		swallowed += 1
		return false
	return true


func accepted(key: String) -> void:
	_used[key] = true


func run(key: String, now_ms: int, act: Callable) -> bool:
	if not press(key, now_ms):
		return false
	var ok := bool(act.call())
	if ok:
		accepted(key)
	return ok


## The game's Bot Bay rows with the build row's action behind the gate.
## `now` is Callable() -> int (ms), so a test can own the clock.
static func rows(fleet: Fleet, build_at: Callable, gate: RefCounted, now: Callable) -> Array:
	var out: Array = BenchBots.rows(fleet, build_at)
	if not (build_at.is_valid() and build_at.get_object() is BotBay):
		return out
	var key: String = (build_at.get_object() as BotBay).key
	for item: Dictionary in out:
		if not str(item.get("id", "")).begins_with("build_") or not (item.get("act") is Callable):
			continue
		var real: Callable = item.act
		item.act = func() -> bool: return gate.run(key, int(now.call()), real)
	return out
