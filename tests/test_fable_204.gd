extends GutTest
## F204: story, discovery and crew messages arriving together on the real message bar
## (ui/subtitles.gd), against a waiting room that knows how long each message stays true.

const Gate := preload("res://systems/fable/f204/alert_gate.gd")
const DT := 0.1
const WORDS := ["amber", "birch", "cedar", "delta", "ember", "fjord", "grove", "haze", "iris", "jade", "kelp", "lark", "moss", "north", "opal", "pine"]

var _stats: Dictionary
var _results := {}


func before_all() -> void:
	_stats = GameState.stats.duplicate(true)
	GameState.stats["robots_built"] = 1  # hints are allowed (before the first robot they are all cut)


func after_all() -> void:
	GameState.stats = _stats


func _name(i: int) -> String:
	# no digits: the bar merges lines that differ only in their numbers
	return WORDS[i % 16] + " " + WORDS[(i / 16) % 16] + " " + WORDS[(i / 256) % 16]


## Ten minutes of play with a burst every 20 to 60 s: a story moment, crew reports and a
## discovery land in the same second.
func _trace(seed_n: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var out: Array[Dictionary] = []
	var t := 5.0
	var id := 0
	while t < 600.0:
		if rng.randf() < 0.6:
			out.append({"id": id, "kind": "speech", "text": "Juno says %s is the way to go, follow the road." % _name(id), "t": t, "valid_s": 90.0, "critical": false})
			id += 1
		for k: int in rng.randi_range(0, 2):
			out.append({"id": id, "kind": "story", "text": "Signal %s of you. Follow the beam." % _name(id), "t": t + 0.1 * k, "valid_s": rng.randf_range(40.0, 120.0), "critical": false})
			id += 1
		for k: int in rng.randi_range(1, 4):
			var crit := rng.randf() < 0.3
			out.append({"id": id, "kind": "info", "text": ("%s is stuck and needs you." if crit else "Crew %s sold a load.") % _name(id), "t": t + 0.2 + 0.1 * k,
				"valid_s": 45.0 if crit else 20.0, "critical": crit, "topic": "" if crit else "crew_sale"})
			id += 1
		if rng.randf() < 0.4:
			out.append({"id": id, "kind": "hint", "text": "Hold the scoop near %s to pick it up." % _name(id), "t": t + 0.6, "valid_s": 30.0, "critical": false})
			id += 1
		t += rng.randf_range(20.0, 60.0)
	return out


func _bar() -> Subtitles:
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	return bar


func _post(bar: Subtitles, a: Dictionary) -> void:
	if str(a.kind) == "speech":
		bar.queue_line(str(a.text), "glim")
	else:
		bar.queue_toast(str(a.text), str(a.kind))


## Runs one trace on the real bar. policy: "live" (everything posted when it happens) or a
## Gate policy. Returns counts.
func _play(trace: Array[Dictionary], policy: String) -> Dictionary:
	var bar := _bar()
	var gate := Gate.new()
	var by_text := {}
	for a: Dictionary in trace:
		by_text[str(a.text)] = a
	var shown := {}
	var next := 0
	var t := 0.0
	var last := ""
	while t < 780.0:
		while next < trace.size() and float(trace[next].t) <= t:
			if policy == "live":
				_post(bar, trace[next])
			else:
				gate.push(trace[next], policy)
			next += 1
		if policy != "live" and bar.story_toast_ready():
			var a: Dictionary = gate.pop(t, Subtitles.FADE_S + 1.0)
			if not a.is_empty():
				_post(bar, a)
		bar._process(DT)
		t += DT
		var cur: String = str(bar._cur.get("notice", bar._cur.get("text", ""))) if bar._phase in [1, 2] else ""
		if cur != "" and cur != last and by_text.has(cur) and not shown.has(cur):
			shown[cur] = t
		last = cur
	var out := {"sent": trace.size(), "shown": shown.size(), "stale": 0, "missed": 0, "critical": 0, "late_max": 0.0, "crit_wait": []}
	for a: Dictionary in trace:
		var at: float = float(shown.get(str(a.text), -1.0))
		var deadline: float = float(a.t) + float(a.valid_s)
		if bool(a.critical):
			out.critical += 1
			if at < 0.0 or at > deadline:
				out.missed += 1
			else:
				out.crit_wait.append(at - float(a.t))
		if at > deadline:
			out.stale += 1
			out.late_max = maxf(out.late_max, at - deadline)
	return out


func _sum(policy: String, seeds: int) -> Dictionary:
	var tot := {"sent": 0, "shown": 0, "stale": 0, "missed": 0, "critical": 0, "late_max": 0.0, "crit_wait": []}
	for s: int in seeds:
		var r: Dictionary = _play(_trace(2040 + s), policy)
		for k: String in ["sent", "shown", "stale", "missed", "critical"]:
			tot[k] += int(r[k])
		tot.late_max = maxf(tot.late_max, float(r.late_max))
		tot.crit_wait.append_array(r.crit_wait)
	var w: Array = tot.crit_wait
	w.sort()
	tot["crit_med"] = float(w[w.size() / 2]) if not w.is_empty() else 0.0
	tot["crit_max"] = float(w[-1]) if not w.is_empty() else 0.0
	tot.erase("crit_wait")
	gut.p("%-9s %s" % [policy, str(tot)])
	_results[policy] = tot
	return tot


func test_the_bar_alone_shows_stale_lines_and_misses_warnings() -> void:
	var live: Dictionary = _sum("live", 12)
	assert_gt(int(live.critical), 40)
	assert_gt(int(live.missed), 0, "warnings of kind info are dropped or shown too late")
	assert_gt(int(live.stale), 0, "story and speech lines are never dropped, so some are shown after they stopped being true")


func test_a_waiting_room_with_deadlines_shows_nothing_stale_and_misses_fewer_warnings() -> void:
	var live: Dictionary = _results.get("live", {})
	if live.is_empty():
		live = _sum("live", 12)
	var dl: Dictionary = _sum("deadline", 12)
	var tp: Dictionary = _sum("topic", 12)
	assert_eq(int(dl.stale), 0, "nothing is handed to the bar after it stopped being true")
	assert_eq(int(tp.stale), 0)
	assert_lt(int(dl.missed), int(live.missed), "fewer warnings missed")
	assert_lte(int(tp.missed), int(dl.missed))
	assert_lt(float(dl.crit_max), 45.0, "a warning that is shown is shown inside its window")


func test_gate_order_bounds_and_expiry() -> void:
	var g := Gate.new()
	g.push({"id": 1, "kind": "info", "text": "a", "t": 0.0, "valid_s": 20.0, "critical": false, "topic": "sale"}, "topic")
	g.push({"id": 2, "kind": "info", "text": "b", "t": 1.0, "valid_s": 20.0, "critical": false, "topic": "sale"}, "topic")
	assert_eq(g.waiting.size(), 1, "newer on the same topic replaces")
	assert_eq(g.replaced, 1)
	g.push({"id": 3, "kind": "speech", "text": "c", "t": 2.0, "valid_s": 90.0, "critical": false}, "topic")
	g.push({"id": 4, "kind": "info", "text": "d", "t": 3.0, "valid_s": 45.0, "critical": true}, "topic")
	g.push({"id": 5, "kind": "info", "text": "e", "t": 3.5, "valid_s": 10.0, "critical": true}, "topic")
	assert_eq(int(g.pop(4.0).id), 5, "the warning that runs out first")
	assert_eq(int(g.pop(4.0).id), 4)
	assert_eq(int(g.pop(4.0).id), 3, "then speech before a crew report")
	assert_eq(g.pop(30.0), {}, "the crew report ran out at 21 s and is dropped, not shown")
	assert_eq(g.dropped_expired, 1)
	for i: int in 60:
		g.push({"id": 100 + i, "kind": "info", "text": "x", "t": 40.0, "valid_s": 500.0, "critical": i >= 50}, "deadline")
	assert_eq(g.waiting.size(), Gate.MAX)
	var crit := 0
	for a: Dictionary in g.waiting:
		crit += int(bool(a.critical))
	assert_eq(crit, 10, "a full room makes space for every warning")
