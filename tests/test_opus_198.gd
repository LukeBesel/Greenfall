extends GutTest
## O198: can optional discoveries (CDs, keepsakes, curiosities, relics, finds) keep a required action
## prompt or instruction from showing?
## Production pieces exercised: ui/subtitles.gd Subtitles (real node, real _process/_next/queue_toast/
## queue_line/guide_ready/story_toast_ready), ui/hud.gd HUD.show_toast (connected to EventBus.toast the
## way HUD._ready does), and the real discovery strings: Treasures.list (data/treasures.json), Tunes.
## discovery_text, Eggs data toasts, field relic lines, and the Bot Bay "ready" line (sphere_fleet.gd).
## Juno's acceptance rule is mirrored from systems/glim/glim_guide.gd tick(): a check every CHECK_S
## (0.35 s) that passes only while bar.guide_ready(), and SETTLE_S (1.0 s) of passing checks before
## the cue is queued. Results are printed as "O198 ..." lines and copied into docs/opus/O198.md.
## FINDING assertions lock base behaviour. O198_PATCHED=1 runs the patched expectations.

const GG = preload("res://systems/glim/glim_guide.gd")
const DT := 0.05

var _old_flags: Dictionary
var _old_stats: Dictionary
var _old_pid: String
var _hud: HUD
var _patched := OS.get_environment("O198_PATCHED") == "1"


func before_each() -> void:
	_old_flags = GameState.flags
	_old_stats = GameState.stats
	_old_pid = PlanetCfg.current
	GameState.flags = {}
	GameState.stats = {"robots_built": 1}  # past the first robot: hints are not cut (Subtitles.hints_wait)
	Subtitles.film_holds_toasts = false
	Loader.active = false
	Settings.subtitles_enabled = true
	_hud = HUD.new()  # not in the tree: only its show_toast routing is used
	EventBus.toast.connect(_hud.show_toast)


func after_each() -> void:
	if EventBus.toast.is_connected(_hud.show_toast):
		EventBus.toast.disconnect(_hud.show_toast)
	_hud.free()
	GameState.flags = _old_flags
	GameState.stats = _old_stats
	PlanetCfg.current = _old_pid
	Subtitles.film_holds_toasts = false
	Loader.active = false


func _bar() -> Subtitles:
	var s := Subtitles.new()
	add_child_autofree(s)
	return s


## Every optional discovery line that reaches the bar as kind "story", from production data and
## formats (distinct texts: the bar merges lines that differ only in numbers).
func _discoveries() -> Array[String]:
	var out: Array[String] = []
	for pid: String in Treasures.planets():
		for d: Dictionary in Treasures.list(pid):
			if d.has("cd"):
				continue
			out.append(tr("New for your Collection: %s. See it in the Codex ({open_codex}).") % tr(str(d.get("name", d["id"]))))
	for s: Dictionary in Tunes.songs():
		out.append(Tunes.discovery_text(str(s["id"])))
	var eggs: Dictionary = Economy.read_json("res://data/eggs.json")
	for e: Variant in eggs.get("eggs", []):
		if e is Dictionary and str((e as Dictionary).get("toast", "")) != "":
			out.append(tr(str(e["toast"])))
	out.append(tr("Juno fitted the lenses! +40 m of signal. Find the fare box 285 m from home."))
	out.append(tr("Ferry blue paint found! Try it on Lumi at the Locker."))
	out.append(tr("A memory shard lay under the trash."))
	# Keep only lines whose merge keys differ (what the bar would actually show separately).
	var seen := {}
	var uniq: Array[String] = []
	for t: String in out:
		var k := Subtitles.merge_key(t)
		if not seen.has(k) and t.strip_edges() != "":
			seen[k] = true
			uniq.append(t)
	return uniq


## Juno acceptance as in GlimGuide.tick: checks every 0.35 s; passing checks accumulate (the
## candidate topic is constant here) until SETTLE_S. Returns the bar clock when Juno would queue.
class JunoModel:
	var wait := 0.0
	var stable := 0.0
	var accepted_at := -1.0
	func step(bar: Subtitles, dt: float) -> void:
		if accepted_at >= 0.0:
			return
		wait -= dt
		if wait > 0.0:
			return
		wait = GG.CHECK_S
		if not bar.guide_ready():
			return
		stable += GG.CHECK_S
		if stable >= GG.SETTLE_S:
			accepted_at = bar._clock


## Runs `seconds` of bar time. `stream` = [period, texts, start index] emits one discovery every period
## (period <= 0: none). Returns a trace dictionary.
func _run(bar: Subtitles, seconds: float, juno: JunoModel = null, period: float = 0.0, texts: Array[String] = [], watch: String = "") -> Dictionary:
	var t := 0.0
	var next_emit := 0.0
	var k := 0
	var last := ""
	var shown: Array = []
	var ready_runs: Array[float] = []  # lengths of intervals with guide_ready() false
	var not_ready := 0.0
	var max_q := 0
	var empty_s := 0.0
	var watch_at := -1.0
	while t < seconds:
		if period > 0.0 and t >= next_emit and k < texts.size():
			EventBus.toast.emit(texts[k], "story")
			k += 1
			next_emit += period
		bar._process(DT)
		t += DT
		if juno:
			juno.step(bar, DT)
		var cur := bar.current_text()
		if cur == "":
			empty_s += DT
		if cur != "" and cur != last:
			shown.append([cur, bar._clock])
			if watch != "" and watch_at < 0.0 and watch.begins_with(cur.strip_edges().left(12)):
				watch_at = bar._clock
		last = cur
		if bar.guide_ready():
			if not_ready > 0.0:
				ready_runs.append(not_ready)
			not_ready = 0.0
		else:
			not_ready += DT
		max_q = maxi(max_q, bar._queue.size())
	ready_runs.append(not_ready)
	var worst := 0.0
	for r: float in ready_runs:
		worst = maxf(worst, r)
	return {"shown": shown, "worst_not_ready": worst, "tail_not_ready": not_ready, "max_q": max_q,
		"q_end": bar._queue.size(), "empty_frac": empty_s / seconds, "watch_at": watch_at, "emitted": k}


func test_discovery_catalogue_is_finite_and_reaches_the_bar_as_story() -> void:
	var d := _discoveries()
	print("O198 catalogue: %d distinct optional discovery story lines (treasures + CDs + eggs + relic/shard samples)" % d.size())
	assert_gt(d.size(), 20)
	for t: String in d:
		assert_eq(Subtitles.toast_kind(t, "story"), "story", "story kind: " + t.left(40))
		assert_false(Subtitles.cut(t, "story"))


## Burst law: N discoveries in one frame (a dense cluster, or a reload that announces several).
## Juno's next-action cue waits until the bar is idle AND the 32 s pace window has a free start.
func test_burst_delays_juno_by_about_eleven_seconds_per_discovery() -> void:
	var d := _discoveries()
	var rows: Array[String] = []
	var prev := -1.0
	for n: int in [0, 1, 2, 3, 4, 6, 9, 12, 24]:
		var bar := _bar()
		for i: int in n:
			EventBus.toast.emit(d[i], "story")
		var j := JunoModel.new()
		var tr_ := _run(bar, 600.0, j)
		rows.append("N=%d juno_at=%.2f starts=%d" % [n, j.accepted_at, bar.starts_total])
		assert_eq(bar.starts_total, n, "every discovery shows once (story is never dropped)")
		assert_gt(j.accepted_at, -0.5, "Juno speaks eventually after a finite burst (N=%d)" % n)
		assert_true(j.accepted_at >= prev, "delay is monotone in N")
		# Bound: ceil-ish 32 s per three lines plus one line and the toast gap.
		assert_lt(j.accepted_at, 12.0 * float(n) + 12.0, "bounded by ~12 s per discovery (N=%d)" % n)
		if _patched:
			assert_lt(j.accepted_at, 30.0 + 1.5, "patched: the guide waits at most GUIDE_WAIT_S on toasts")
		prev = j.accepted_at
		bar.queue_free()
	print("O198 burst: " + " | ".join(rows))


## Stream: one distinct discovery every P seconds. Juno's cue settles after the third discovery (t = 3P)
## and is watched for 600 s while the stream keeps going. The bar starts at most PACE_MAX (3) messages per
## 32 s, and a real discovery line (about 100 characters, often two pages) holds it for ~9-13 s.
func test_stream_threshold_starves_juno_while_it_lasts() -> void:
	var d := _discoveries()
	var texts: Array[String] = []
	while texts.size() < 400:
		for t: String in d:
			texts.append(t + " " + "|".repeat(texts.size() / d.size()))  # still distinct after the catalogue wraps
	var rows: Array[String] = []
	for p: float in [4.0, 8.0, 10.0, 10.7, 12.0, 14.0, 16.0, 20.0, 32.0]:
		var bar := _bar()
		var j := JunoModel.new()
		var t := 0.0
		var k := 0
		var start := 3.0 * p
		var cue := "Press E at the Bot Bay to build a robot."
		var cue_shown := -1.0
		var queued := false
		while t < start + 600.0:
			if t >= float(k) * p and k < texts.size():
				EventBus.toast.emit(texts[k], "story")
				k += 1
			bar._process(DT)
			t += DT
			if t >= start:
				j.step(bar, DT)
				if j.accepted_at >= 0.0 and not queued:
					queued = true
					bar.queue_line(cue, "glim", "robot")  # what GlimGuide.tick does on acceptance
				if queued and cue_shown < 0.0 and str(bar._cur.get("speaker", "")) == "glim" and bar.current_text() != "":
					cue_shown = bar._clock - start
		var wait := j.accepted_at - start if j.accepted_at >= 0.0 else -1.0
		var rate := float(bar.starts_total) / (start + 600.0) * 60.0
		rows.append("P=%.1f juno_wait=%.1f cue_on_bar=%.1f emitted=%d shown=%d (%.1f/min) backlog=%d" % [p, wait, cue_shown, k, bar.starts_total, rate, bar._queue.size()])
		if p <= 10.0 and not _patched:
			assert_eq(j.accepted_at, -1.0, "FINDING: Juno's next-action cue never starts while discoveries arrive every %.1f s" % p)
		if _patched:
			assert_between(wait, 0.0, 30.0 + 1.5, "patched: Juno queues within GUIDE_WAIT_S of settling (P=%.1f)" % p)
			assert_between(cue_shown, 0.0, 30.0 + 1.5 + Subtitles.PACE_WINDOW_S + 15.0, "patched: the cue reaches the bar (P=%.1f)" % p)
		if p >= 20.0:
			assert_gt(j.accepted_at, -0.5, "Juno speaks within a sparse stream (P=%.1f)" % p)
			assert_lt(wait, 2.0 * p, "bounded by two periods")
		bar.queue_free()
	print("O198 stream: " + " | ".join(rows))


## Once Juno (or WREN) has queued a line, discoveries can no longer hold it back: speech outranks
## every toast; its wait is the line on screen plus at most one pace window.
func test_queued_instruction_speech_is_bounded_under_a_stream() -> void:
	var d := _discoveries()
	var worst := 0.0
	for offset: float in [0.0, 1.3, 3.7, 5.2, 9.9]:
		var bar := _bar()
		var t := 0.0
		var k := 0
		var queued_at := -1.0
		var shown_at := -1.0
		var line := "Walk to the Bot Bay and press E to build your first robot."
		while t < 200.0:
			if k < d.size() and t >= float(k) * 4.0:
				EventBus.toast.emit(d[k], "story")
				k += 1
			if queued_at < 0.0 and t >= 30.0 + offset:
				bar.queue_line(line, "glim", "robot")
				queued_at = bar._clock
			bar._process(DT)
			t += DT
			if shown_at < 0.0 and bar.current_text() != "" and line.begins_with(bar.current_text().strip_edges().left(10)) and str(bar._cur.get("speaker")) == "glim":
				shown_at = bar._clock
		assert_gt(shown_at, 0.0, "the queued instruction shows")
		worst = maxf(worst, shown_at - queued_at)
		bar.queue_free()
	print("O198 queued speech: worst wait %.2f s under a 4 s discovery stream" % worst)
	assert_lt(worst, Subtitles.PACE_WINDOW_S + 8.0)


## A required instruction that is itself a "story" toast (the Bot Bay "ready" line, sphere_fleet.gd:107)
## is FIFO among story toasts: never dropped, delayed by the discoveries queued before it.
func test_story_instruction_waits_behind_discoveries_but_is_never_dropped() -> void:
	var d := _discoveries()
	var ready := tr("%s ready! Return to the Bot Bay to release it.") % "Widget"
	var rows: Array[String] = []
	for n: int in [0, 3, 6, 12]:
		var bar := _bar()
		for i: int in n:
			EventBus.toast.emit(d[i], "story")
		EventBus.toast.emit(ready, "story")
		var tr_ := _run(bar, 400.0, null, 0.0, [], ready)
		rows.append("N=%d ready_at=%.1f" % [n, tr_["watch_at"]])
		assert_gt(float(tr_["watch_at"]), -0.5, "shown")
		bar.queue_free()
	print("O198 story instruction: " + " | ".join(rows))


## Required instructions sent as lower kinds lose to discoveries: "info" goes stale after 20 s and a
## "hint" after 45 s while story lines (and the 3-per-32 s pace) keep the bar. Minimal counts.
func test_info_and_hint_instructions_dropped_behind_discoveries() -> void:
	var d := _discoveries()
	var cases := [
		[tr("%s is stuck in sand! Open Juno’s map and walk to Help.") % "Widget", "info"],  # robots/sphere/sphere_crew.gd:2025
		[tr("Workbench fixed! Press %s at it to buy upgrades.") % Settings.glyph("interact"), "info"],  # systems/camp/camp.gd:256
		[tr("Frost is building on your robots. Fit a Heater at the workbench."), "hint"],  # climate warning shape (O079 B)
	]
	var rows: Array[String] = []
	for c: Array in cases:
		var min_n := -1
		for n: int in 7:
			var bar := _bar()
			for i: int in n:
				EventBus.toast.emit(d[i], "story")
			EventBus.toast.emit(str(c[0]), str(c[1]))
			var tr_ := _run(bar, 200.0, null, 0.0, [], str(c[0]))
			bar.queue_free()
			if float(tr_["watch_at"]) < 0.0:
				min_n = n
				break
		rows.append("%s(%s): dropped after %d discoveries in the same frame" % [str(c[0]).left(24), c[1], min_n])
		assert_gt(min_n, 0, "a lone instruction shows")
		if str(c[1]) == "info":
			assert_eq(min_n, 3, "FINDING: three discoveries drop an info instruction")
		else:
			assert_eq(min_n, 5, "FINDING: five discoveries drop a hint (O079 head-aging diff addresses this; not changed by the O198 diff)")
	print("O198 dropped: " + " | ".join(rows))
