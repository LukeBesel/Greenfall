extends RefCounted
## [F201] A ledger of event invitations over active play time. Domain code only: it is told when
## an event starts and ends and answers how often, how close together and how repetitive the
## invitations were. Nothing uses it in the game; the F201 probe and test feed it.
##
## An invitation is an event that starts new (toast and banner). An event put back after a load
## or a flight is a "return": the banner is back but nothing new is offered, so it is counted
## apart and never as an invitation.

const CLOSE_S := 300.0  # two invitations starting less than this apart count as "close"

var starts: Array[Dictionary] = []  # {t, id, what}
var ends: Array[float] = []
var returns := 0
var ops: Array[Dictionary] = []
var shown_s := 0.0  # active seconds with an event banner up


## `what` names the thing offered ("rare_part_signal:12"): the same string twice running is the
## same offer made again. `returned` marks an event put back by a load or a flight.
func start(t: float, id: String, what: String, returned: bool = false) -> void:
	if returned:
		returns += 1
		return
	starts.append({"t": t, "id": id, "what": what})


func end(t: float, _id: String) -> void:
	ends.append(t)


## Call once per step of active play while an event is running.
func shown(dt: float) -> void:
	shown_s += dt


func op(t: float, kind: String) -> void:
	ops.append({"t": t, "kind": kind})


static func _median(v: Array) -> float:
	if v.is_empty():
		return 0.0
	var s: Array = v.duplicate()
	s.sort()
	return float(s[s.size() / 2]) if s.size() % 2 == 1 else (float(s[s.size() / 2 - 1]) + float(s[s.size() / 2])) * 0.5


## total_s: active seconds covered. Gaps are start to start; rest is the end of one event to the
## start of the next.
func summary(total_s: float) -> Dictionary:
	var gaps: Array = []
	var by_id := {}
	var repeats := 0
	var run := 1 if not starts.is_empty() else 0
	var longest := run
	var close := 0
	var things := {}
	for i: int in starts.size():
		var s: Dictionary = starts[i]
		by_id[s.id] = int(by_id.get(s.id, 0)) + 1
		things[s.what] = true
		if i == 0:
			continue
		var g: float = float(s.t) - float(starts[i - 1].t)
		gaps.append(g)
		if g < CLOSE_S:
			close += 1
		if str(s.what) == str(starts[i - 1].what):
			repeats += 1
			run += 1
		else:
			run = 1
		longest = maxi(longest, run)
	var rest_min := INF
	var e := 0
	for s: Dictionary in starts:
		while e < ends.size() and ends[e] <= float(s.t):
			e += 1
		if e > 0:
			rest_min = minf(rest_min, float(s.t) - ends[e - 1])
	return {"invites": starts.size(), "per_hour": starts.size() / maxf(total_s / 3600.0, 1e-9), "by_id": by_id,
		"repeats": repeats, "repeat_share": float(repeats) / maxi(1, starts.size() - 1), "longest_run": longest,
		"distinct": things.size(), "gap_min": gaps.min() if not gaps.is_empty() else 0.0, "gap_med": _median(gaps),
		"gap_max": gaps.max() if not gaps.is_empty() else 0.0, "rest_min": rest_min if rest_min < INF else 0.0,
		"close": close, "returns": returns, "shown_share": shown_s / maxf(total_s, 1e-9)}


## The director's pick rule replayed without a world: `pick` is Callable(eligible: Dictionary,
## recent: Array, r: float) -> String (WorldEvents.pick_event bound to the real definitions),
## `order` the definition order used as the fallback, `can_start` the ids that really start.
## Mirrors WorldEvents.start_random and _finish (recent keeps the last 4). Returns the ids started.
static func pick_sequence(pick: Callable, order: Array, eligible: Dictionary, can_start: Dictionary, n: int, seed_n: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var recent: Array = []
	var out: Array[String] = []
	for i: int in n:
		var first: String = pick.call(eligible, recent, rng.randf())
		var got := ""
		if first != "" and can_start.get(first, false):
			got = first
		else:
			for id: String in order:
				if id != first and eligible.get(id, false) and can_start.get(id, false):
					got = id
					break
		if got == "":
			continue
		out.append(got)
		recent.append(got)
		recent = recent.slice(maxi(0, recent.size() - 4))
	return out
