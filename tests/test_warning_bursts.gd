extends GutTest
## Warnings the player must act on, sent in a burst with story lines, reports and Juno's hints
## through the live path: EventBus.toast, HUD.show_toast, then the message bar (ui/subtitles.gd).
## A warning counts as read only when every page of it was up for its full reading time and it
## came up while it was still true.

const DT := 0.05
const SEEDS := 12
const TRACE_S := 600.0

## The game's own warnings: text and kind as sent, how long each stays true, and its sender.
const STUCK := "%s is stuck in sand! Press {open_juno}, choose Robots and walk to Help."
const MUD := "%s is stuck in mud! Press {open_juno}, choose Robots and walk to Help."
const HOT := "Hot casing. Ease off boost or cross clean ground. Fit an Air Conditioner at the workbench."
const FROST := "Frost building. Boost to warm up or cross clean ground. Fit a Heater at the workbench."
const HICCUP := "%s has the hiccups. Walk over and press {interact}."
const WARNINGS: Array[Dictionary] = [
	{"id": "stuck", "text": STUCK, "kind": "info", "true_s": 240.0, "from": "res://robots/sphere/sphere_crew.gd"},
	{"id": "stuck", "text": MUD, "kind": "info", "true_s": 240.0, "from": "res://robots/sphere/sphere_crew.gd"},
	{"id": "climate", "text": HOT, "kind": "hint", "true_s": 25.0, "from": "res://systems/thermal_control.gd"},
	{"id": "climate", "text": FROST, "kind": "hint", "true_s": 25.0, "from": "res://systems/thermal_control.gd"},
	{"id": "hiccup", "text": HICCUP, "kind": "story", "true_s": 300.0, "from": "res://data/events.json"},
]
## What else the game sends in the same seconds, with its real kinds.
const STORY: Array[String] = [
	"Hex clean. Green can grow here now.",
	"Area clean! Mark a new spot in Robot Command or let your crew keep going.",
	"A hex is fully restored. Something small is already living in it.",
	"Outpost 2 repaired: a new scale for your bales.",
	"A memory shard lay under the trash.",
	"Air Scrubber built. The sky clears faster now.",
]
const INFO: Array[String] = [
	"Your robot cleaned a hex.",
	"Request complete: Press 3 Perfect bales. Claim it at the workbench.",
	"Something metal lay under the trash.",
	"Wend Bridge open. Your crew can cross now.",
	"Scrap beetle cleared!",
]
const HINTS: Array[String] = ["An old CD lay under the trash.", "A Settler Fragment was tucked inside it: +15 parts."]
const REWARDS: Array[String] = ["Milestone: 50 hexes clean!", "Hex Lv 2  Meadow.   +25 cubes"]
const SPEECH: Array[String] = [
	"That block looks better already. Keep going, I can see it from up here.",
	"The next yard is across the bridge. Follow the beam.",
]
const NAMES := ["Dibs", "Cog", "Widget", "Moss", "Pip", "Bolt"]

var _stats: Dictionary
var _hud: HUD


## The parts of the live world a warning can be checked against.
class Crew extends Node:
	var rescue: Dictionary = {}

class Crews extends Node:
	var crew: Crew

class Orbit extends Node:
	var crews: Crews

class Thermal extends RefCounted:
	var hot := false
	func needs_gauge() -> bool:
		return hot

class Lumi extends Node3D:
	var thermal := Thermal.new()

class Events extends Node:
	var active: Dictionary = {}
	var hud: Node

class World extends Node:
	var orbit: Orbit
	var patch: Lumi
	var events: Events
	func _init() -> void:
		orbit = Orbit.new()
		orbit.crews = Crews.new()
		orbit.crews.crew = Crew.new()
		patch = Lumi.new()
		events = Events.new()
		add_child(orbit)
		orbit.add_child(orbit.crews)
		orbit.crews.add_child(orbit.crews.crew)
		add_child(patch)
		add_child(events)
	func start(id: String, who: String) -> void:
		match id:
			"stuck": orbit.crews.crew.rescue = {"name": who}
			"climate": patch.thermal.hot = true
			"hiccup": events.active = {"id": "robot_hiccup", "robot_name": who}
	func stop(id: String) -> void:
		match id:
			"stuck": orbit.crews.crew.rescue = {}
			"climate": patch.thermal.hot = false
			"hiccup": events.active = {}


func before_each() -> void:
	_stats = GameState.stats.duplicate(true)
	GameState.stats["robots_built"] = 1  # hints are allowed
	_hud = autofree(HUD.new())
	EventBus.toast.connect(_hud.show_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_hud.show_toast)
	GameState.stats = _stats


func _bar(world: Node = null) -> Subtitles:
	var bar := Subtitles.new()
	bar.world = world if world else autofree(World.new())
	add_child_autofree(bar)
	bar.set_process(false)
	return bar


## Ten minutes, a burst every 35 to 70 s: story, reports, hints and rewards in about three seconds,
## with one warning somewhere among them.
func _trace(seed_n: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var out: Array[Dictionary] = []
	var t := 5.0
	while t < TRACE_S:
		if rng.randf() < 0.5:
			out.append({"t": t, "text": SPEECH[rng.randi() % SPEECH.size()], "kind": "speech"})
		for k: int in rng.randi_range(1, 3):
			out.append({"t": t + rng.randf() * 3.0, "text": STORY[rng.randi() % STORY.size()], "kind": "story"})
		for k: int in rng.randi_range(1, 3):
			out.append({"t": t + rng.randf() * 3.0, "text": INFO[rng.randi() % INFO.size()], "kind": "info"})
		if rng.randf() < 0.4:
			out.append({"t": t + rng.randf() * 3.0, "text": HINTS[rng.randi() % HINTS.size()], "kind": "hint"})
		for k: int in 2:
			out.append({"t": t + rng.randf() * 3.0, "text": REWARDS[k], "kind": "reward"})
		var w: Dictionary = WARNINGS[rng.randi() % WARNINGS.size()].duplicate()
		w["t"] = t + rng.randf() * 3.0
		w["who"] = NAMES[rng.randi() % NAMES.size()]
		w["warning"] = true
		out.append(w)
		t += rng.randf_range(35.0, 70.0)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	return out


func _shown_text(raw: Dictionary) -> String:
	var line: String = Tutorial.glyphs(tr(str(raw["text"])))
	return line % str(raw["who"]) if "%s" in line else line


## Plays one trace on the real bar and scores its warnings.
func _play(trace: Array[Dictionary]) -> Dictionary:
	var w: World = autofree(World.new())
	var bar := _bar(w)
	var out := {"sent": 0, "missed": 0, "never": 0, "stale": 0, "by": {}, "waits": [], "starts": 0, "short": 0}
	var live: Array[Dictionary] = []  # warnings sent and not yet settled
	var next := 0
	var t := 0.0
	var turn := ""
	var began := 0.0
	var up := 0.0
	var need := 0.0
	var page := ""
	while t < TRACE_S + 60.0:
		while next < trace.size() and float(trace[next]["t"]) <= t:
			var m: Dictionary = trace[next]
			next += 1
			if m["kind"] == "speech":
				bar.queue_line(str(m["text"]), "wren")
			elif m.get("warning", false):
				for old: Dictionary in live:
					if old["id"] == m["id"]:
						old["until"] = minf(float(old["until"]), t)  # the next one of its sort takes over
				w.start(str(m["id"]), str(m["who"]))
				live.append({"id": m["id"], "line": _shown_text(m), "t": t, "until": t + float(m["true_s"]), "read": false})
				out["sent"] += 1
				EventBus.toast.emit(_shown_text(m), str(m["kind"]))
			else:
				EventBus.toast.emit(str(m["text"]), str(m["kind"]))
		for a: Dictionary in live:
			if t >= float(a["until"]) and not a.has("over"):
				a["over"] = true
				if not live.any(func(b: Dictionary) -> bool: return b["id"] == a["id"] and not b.has("over")):
					w.stop(str(a["id"]))
		bar._process(DT)
		t += DT
		var now: String = str(bar._cur.get("notice", "")) if bar._phase in [1, 2, 3] or (bar._phase == 4 and not bar._cur.get("last", true)) else ""
		if now != turn:
			if turn != "":
				_settle(live, turn, began, up + DT * 4.0 >= need, out)
			turn = now
			began = t
			up = 0.0
			need = 0.0
			page = ""
		if turn != "":
			if bar.current_text() not in ["", page]:  # the gap between two pages is no page
				page = bar.current_text()
				need += Subtitles.duration_for(page)
			if bar._phase == 2 and bar.pill().visible and bar.pill().modulate.a >= 0.99:
				up += DT
	for a: Dictionary in live:
		var by: Dictionary = out["by"]
		var row: Array = by.get_or_add(a["id"], [0, 0])
		row[1] += 1
		if not a["read"]:
			row[0] += 1
			out["missed"] += 1
			out["never"] += 0 if a.has("seen") else 1
	out["starts"] = bar.starts_total
	return out


func _settle(live: Array[Dictionary], line: String, began: float, whole: bool, out: Dictionary) -> void:
	var match_: Dictionary = {}
	for a: Dictionary in live:
		if a["line"] == line and not a["read"] and float(a["t"]) <= began:
			match_ = a
			if began <= float(a["until"]):
				break
	if match_.is_empty():
		return
	if began > float(match_["until"]) + DT * 2.0:
		out["stale"] += 1
		match_["seen"] = true
	elif not whole:
		out["short"] += 1
		match_["seen"] = true
	else:
		match_["read"] = true
		out["waits"].append(began - float(match_["t"]))


func test_no_warning_is_lost_in_a_burst() -> void:
	var tot := {"sent": 0, "missed": 0, "never": 0, "stale": 0, "short": 0, "starts": 0}
	var by := {}
	var waits: Array = []
	for s: int in SEEDS:
		var r := _play(_trace(7000 + s))
		for k: String in tot:
			tot[k] += int(r[k])
		waits.append_array(r["waits"])
		for id: String in r["by"]:
			var row: Array = by.get_or_add(id, [0, 0])
			row[0] += int(r["by"][id][0])
			row[1] += int(r["by"][id][1])
	waits.sort()
	gut.p("[warnings] missed %d of %d: never shown %d, came up too late %d, broken off by another line %d; messages started %d, by type [missed, sent] %s, wait median %.1f s, longest %.1f s" % [
		tot["missed"], tot["sent"], tot["never"], tot["stale"], tot["short"], tot["starts"], str(by),
		waits[waits.size() / 2] if not waits.is_empty() else -1.0, waits[-1] if not waits.is_empty() else -1.0])
	assert_gt(int(tot["sent"]), 100)
	assert_eq(int(tot["missed"]), 0, "every warning is read while it is still true")
	assert_eq(int(tot["stale"]), 0, "none comes up after it stopped being true")
	assert_eq(int(tot["short"]), 0, "each stays up for its reading time")


## The bar knows its warnings by their text, so a reworded one must not slip out of the list.
func test_the_senders_still_use_these_words() -> void:
	for w: Dictionary in WARNINGS:
		assert_string_contains(FileAccess.get_file_as_string(str(w["from"])), str(w["text"]))
		assert_eq(Subtitles.toast_kind(_shown_text(w.merged({"who": "Pip"})), str(w["kind"])), "warn", str(w["text"]))


func test_warnings_are_known_in_every_language() -> void:
	var before := TranslationServer.get_locale()
	for lang: String in TranslationServer.get_loaded_locales():
		TranslationServer.set_locale(lang)
		for w: Dictionary in WARNINGS:
			assert_eq(Subtitles.toast_kind(_shown_text(w.merged({"who": "Pip"})), str(w["kind"])), "warn", "%s: %s" % [lang, w["text"]])
	TranslationServer.set_locale(before)


func _order(bar: Subtitles, seconds: float) -> Array[String]:
	var seen: Array[String] = []
	var t := 0.0
	while t < seconds:
		bar._process(DT)
		t += DT
		var now: String = str(bar._cur.get("notice", bar._cur.get("text", ""))) if bar._phase in [1, 2, 3] else ""
		if now != "" and (seen.is_empty() or seen[-1] != now):
			seen.append(now)
	return seen


func test_a_warning_goes_next_and_never_cuts_a_line_in_two() -> void:
	var w: World = autofree(World.new())
	var bar := _bar(w)
	bar.queue_line("This first sentence is long enough to fill one page of the radio by itself. This second sentence has to wait for the next page of the same call.", "wren")
	bar.queue_line("Another call.", "wren")
	EventBus.toast.emit(STORY[0], "story")
	w.start("stuck", "Pip")
	EventBus.toast.emit(Tutorial.glyphs(STUCK % "Pip"), "info")
	EventBus.toast.emit(Tutorial.glyphs(STUCK % "Pip"), "info")
	var seen := _order(bar, 90.0)
	assert_eq(seen.find(Tutorial.glyphs(STUCK % "Pip")), 2, "after both pages of the call on screen, before the rest: %s" % str(seen))
	assert_eq(seen.count(Tutorial.glyphs(STUCK % "Pip")), 1, "the same warning twice shows once")


func test_a_warning_that_is_over_never_shows() -> void:
	var w: World = autofree(World.new())
	for id: String in ["stuck", "climate", "hiccup"]:
		var raw: Dictionary = WARNINGS.filter(func(x: Dictionary) -> bool: return x["id"] == id)[0].merged({"who": "Pip"})
		var bar := _bar(w)
		EventBus.toast.emit(STORY[0], "story")
		w.start(id, "Pip")
		EventBus.toast.emit(_shown_text(raw), str(raw["kind"]))
		w.stop(id)
		assert_does_not_have(_order(bar, 40.0), _shown_text(raw), id)
		bar.queue_free()


func test_one_warning_may_pass_the_pace_and_no_more() -> void:
	var w: World = autofree(World.new())
	var bar := _bar(w)
	for i: int in 3:
		EventBus.toast.emit(STORY[i], "story")
	_order(bar, 24.0)
	assert_eq(bar.starts_total, 3)
	w.start("stuck", "Pip")
	w.start("climate", "")
	EventBus.toast.emit(Tutorial.glyphs(STUCK % "Pip"), "info")
	EventBus.toast.emit(HOT, "hint")
	_order(bar, 4.0)
	assert_eq(bar.starts_total, 4, "one warning does not wait for the pace, the second does")
	assert_true(bar._queue.any(func(q: Dictionary) -> bool: return q["text"] == HOT), "and it is still waiting")
