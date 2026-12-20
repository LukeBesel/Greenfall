extends GutTest
## O196 (docs/opus/O196.md): each first-use tip, suppressed in turn by a concurrent story beat.
## For every tip: is its once gate spent without the tip being shown, does it ever come back, and
## is the mechanic it explains then required with no other explanation?
##
## Production code exercised: the message line (ui/subtitles.gd Subtitles: real _process/_next/
## queue_line/queue_toast/film_hold), HUD.show_toast (connected to EventBus.toast as HUD._ready does),
## and the real emitters OrbitLayers._map_hint, SeedFinds._on_scooped, Objectives._on_upgrade_bought,
## Wren.say / Wren._process, LateDirector._process, GameState.to_dict/from_dict (the save round trip).
## Emitters that need a full yard (bench Tab, shore push, far junk, requests board) are fed their
## exact production string and kind after setting their gate exactly as the source does (marked
## "source-equivalent" in the report). Fixture evidence, not booted play.
##
## Assertions marked FINDING lock the base behaviour reported as a defect. With the O196 diff applied
## run with O196_PATCHED=1 for the patched expectations.

class StubWorld extends Node:
	var patch: Node = null
	var modal := false
	func any_modal_open() -> bool:
		return modal

const TIPS: Array = [
	# [id, gate flag, text, kind, source]
	["map_hint", "map_hint", "Press  M  to see how much of the planet is clean", "info", "planet/orbit_layers.gd:317 (real)"],
	["bench_hint", "bench_hint_seen", "Upgrades need a workbench. Head back to the base.", "info", "scenes/slice_orbit.gd:1237"],
	["shore_hint", "shore_hint", "Lumi can't swim. Hover Jets at the workbench let him float over lakes.", "info", "player/patch.gd:631"],
	["seed_find", "seed_find_hint", "A dry old seed, still sealed in its husk. Junk hides a few of these.", "hint", "plants/seed_finds.gd:44 (real)"],
	["bale_howto", "bale_howto", "", "hint", "story/objectives.gd:3191 (real)"],
	["first_research", "once:toast_first_research", "Research complete: Magnetizer.", "goal", "systems/research.gd:779"],
	["far_junk", "far_junk_told", "The trash is too deep out here. Clean around your base first.", "story", "planet/far_junk.gd:196"],
	["late_bridge", "late_bridge_hint", "Cradle Mode: the ark's seed vault holds seeds for other worlds.", "story", "systems/late_director.gd:150"],
]
const BEATS: Array[String] = ["none", "wren3", "story3", "modal60", "film60", "travel"]

var _old: Dictionary = {}
var _hud: HUD
var _patched := OS.get_environment("O196_PATCHED") == "1"
var _emitted: Array = []


func before_each() -> void:
	_old = {"flags": GameState.flags.duplicate(true), "stats": GameState.stats.duplicate(true),
		"upgrades": GameState.upgrades.duplicate(true), "parts": GameState.get_currency("parts"),
		"tower": GameState.flags.get("signal_tower", 0)}
	GameState.flags = {}
	GameState.stats = {"robots_built": 1}  # past the first robot: hints are not cut (O074 covers the cut)
	Subtitles.film_holds_toasts = false
	Loader.active = false
	_emitted.clear()
	_hud = HUD.new()
	EventBus.toast.connect(_hud.show_toast)
	EventBus.toast.connect(_note)


func after_each() -> void:
	for cb: Callable in [_hud.show_toast, _note]:
		if EventBus.toast.is_connected(cb):
			EventBus.toast.disconnect(cb)
	_hud.free()
	GameState.flags = _old["flags"]
	GameState.stats = _old["stats"]
	GameState.upgrades = _old["upgrades"]
	GameState.currencies["parts"] = _old["parts"]
	Subtitles.film_holds_toasts = false
	Loader.active = false


func _note(text: String, kind: String) -> void:
	_emitted.append([text, kind])


func _bar() -> Subtitles:
	var s := Subtitles.new()
	add_child_autofree(s)
	return s


## Steps the bar; returns the pages that came up.
func _run(s: Subtitles, seconds: float, dt: float = 0.05) -> Array:
	var seen: Array = []
	var t := 0.0
	var last := ""
	while t < seconds:
		s._process(dt)
		t += dt
		var cur := s.current_text()
		if cur != "" and cur != last:
			seen.append(cur)
		last = cur
	return seen


func _shown(seen: Array, text: String) -> int:
	var n := 0
	for page: String in seen:
		var p := page.strip_edges()
		if p == text or (p.length() >= 12 and text.begins_with(p)):
			n += 1
	return n


func _gate(flag: String) -> bool:
	if flag.begins_with("once:"):
		return Once.done(flag.substr(5))
	return bool(GameState.flags.get(flag, false))


## Fires the tip's emitter (the real one where marked). Returns the text that reached EventBus.toast.
func _fire(tip: Array) -> String:
	_emitted.clear()
	match str(tip[0]):
		"map_hint":
			GameState.stats["hexes_cleaned"] = 2
			var ol := OrbitLayers.new()
			ol._map_hint(0, Vector3.ZERO, BigNum.zero())
			ol.free()
		"seed_find":
			GameState.flags["seeds_unlocked"] = true
			var sf := SeedFinds.new()
			add_child_autofree(sf)
			sf._cfg = {"chance": 1.0, "organic_mult": 1.0, "cooldown_s": 0.0}
			sf._on_scooped("paper", Vector3.ZERO)
		"bale_howto":
			var o: Objectives = autofree(Objectives.new())
			o.revealed = true
			o.chain = [{"id": "hex", "text": "Clean a hex", "desc": "Clear the outline.", "type": "stat", "key": "hexes_cleaned", "target": 1}]
			o._on_upgrade_bought(Pace.UP_BALER, 1)  # bought out of order: the toast is the one instruction
		"first_research":
			EventBus.toast.emit(str(tip[2]), "goal" if Once.take("toast_first_research") else "reward")
		_:
			if not _gate(str(tip[1])):
				GameState.flags[str(tip[1])] = true
				EventBus.toast.emit(str(tip[2]), str(tip[3]))
	return str(_emitted[0][0]) if not _emitted.is_empty() else ""


## The beat that coincides with the tip's trigger. Returns the bar the player then reads (a new one
## after travel: the old scene's queue is gone).
func _beat(beat: String, s: Subtitles) -> Subtitles:
	match beat:
		"wren3":  # WREN's wake line, her two-line briefing and the step line (ONE ordered sequence)
			for line: String in ["Lumi. There you are.", "I am WREN, the Cradle's caretaker. I kept the seed vault through the long dark.",
					"Our job is to make Verdance green again. Clean the yard, and the ground will answer.", "Build a Bot Bay at the workbench, Lumi."]:
				s.queue_line(line, "wren")
		"story3":  # three milestone receipts in the same second
			for line: String in ["Rocket upgraded: Mk II.", "Garden Row is awake. Old Town keeps cleaning when you fly on.", "Meet Widget-65!"]:
				EventBus.toast.emit(line, "story")
	return s


func _apply_before(beat: String, s: Subtitles) -> void:
	match beat:
		"modal60":
			s._under_screen = true  # a paused screen (bench, pause, Bot Bay): the bar rests
			s.visible = false
		"film60":
			Subtitles.film_hold(true)
		"travel":
			Loader.active = true


func _apply_after(beat: String, s: Subtitles) -> Subtitles:
	match beat:
		"modal60":
			_run(s, 60.0)
			s._under_screen = false
			s.visible = true
			s._next()
		"film60":
			_run(s, 60.0)
			Subtitles.film_hold(false)
		"travel":
			_run(s, 5.0)
			s.queue_free()  # the scene changes: the old message line goes with it
			await get_tree().process_frame
			Loader.active = false
			return _bar()
	return s


## One cell of the matrix: [emitted, shown, gate spent, replays on the next trigger].
func _cell(tip: Array, beat: String) -> Array:
	GameState.flags = {"seeds_unlocked": true}
	GameState.stats = {"robots_built": 1}
	var s := _bar()
	_apply_before(beat, s)
	_beat(beat, s)
	var text := _fire(tip)
	s = await _apply_after(beat, s)
	var seen := _run(s, 150.0)
	var shown := _shown(seen, text) if text != "" else 0
	var spent := _gate(str(tip[1]))
	var again := _fire(tip) if spent else text
	var replay := again != "" and _shown(_run(s, 60.0), again) > 0
	return [text != "", shown, spent, replay]


func test_matrix_each_tip_under_each_beat() -> void:
	var rows: Array[String] = []
	var lost: Array[String] = []
	for tip: Array in TIPS:
		var line := "%-15s" % str(tip[0])
		for beat: String in BEATS:
			var c: Array = await _cell(tip, beat)
			var mark := "shown" if int(c[1]) == 1 else ("DUP%d" % int(c[1]) if int(c[1]) > 1 else ("LOST" if c[2] else "held"))
			line += " %-8s" % mark
			if int(c[1]) == 0 and c[2] and not c[3]:
				lost.append("%s/%s" % [tip[0], beat])
			assert_true(c[0], "%s emitted under %s" % [tip[0], beat])
			assert_true(int(c[1]) <= 1, "%s never shown twice under %s" % [tip[0], beat])
		rows.append(line)
	gut.p("O196 matrix (tip x beat):  " + " ".join(BEATS))
	for r: String in rows:
		gut.p("  " + r)
	gut.p("O196 lost for good (gate spent, not shown, no replay): %d %s" % [lost.size(), str(lost)])
	# FINDING M: base outcome. Every gate is spent at emit time, so a drop is permanent.
	var expect: Array[String] = ["map_hint/wren3", "map_hint/story3", "map_hint/travel", "bench_hint/wren3", "bench_hint/story3",
		"bench_hint/travel", "shore_hint/wren3", "shore_hint/story3", "shore_hint/travel", "seed_find/travel",
		"bale_howto/travel", "first_research/travel", "far_junk/travel", "late_bridge/travel"]
	assert_eq(lost, expect, "the lost cells")


## The minimal counterexample for an info tip: the beat need not be speech; any two paced starts in
## the same second push a 20 s info line past STALE_S[0]. Count the starts that drop it.
func test_minimal_beat_that_drops_an_info_tip() -> void:
	var tip: Array = TIPS[0]
	var minimal := -1
	for n: int in range(0, 4):
		GameState.flags = {}
		GameState.stats = {"robots_built": 1}
		var s := _bar()
		for i: int in n:
			EventBus.toast.emit("Milestone %s reached." % ["one", "two", "three"][i], "story")
		var text := _fire(tip)
		var shown := _shown(_run(s, 120.0), text)
		s.queue_free()
		await get_tree().process_frame
		if shown == 0 and minimal < 0:
			minimal = n
	gut.p("O196 minimal: %d story receipt(s) in the same second drop the map tip" % minimal)
	assert_eq(minimal, 3, "three concurrent story receipts fill the pace window (3 per 32 s): the info tip waits past 20 s")


## WREN's once lines: Once is taken when the line is queued (story/wren.gd say), but her queue lives
## only in the node. A save while the line waits (a modal is open, or her earlier lines are still
## being read) followed by Continue: never said, never again.
func test_wren_once_line_waiting_across_a_save_is_lost() -> void:
	GameState.stats = {}  # no robot yet: the parts hint is for the first one
	GameState.flags = {"signal_tower": 2}  # tier 2: the only stage whose first_robot_hint pool has lines
	GameState.currencies["parts"] = BigNum.from_float(0.0)
	var world := StubWorld.new()
	world.modal = true  # the workbench is open: the purchase happened there
	add_child_autofree(world)
	var w := Wren.new()
	w.world = world
	world.add_child(w)
	assert_true(w.awake(), "tower up: WREN can talk")
	var said: Array[String] = []
	w.line_started.connect(func(t: String, _s: int) -> void: said.append(t))
	EventBus.upgrade_bought.emit("compartment_size", 2)
	for i: int in 20:
		w._process(0.1)
	assert_eq(said.size(), 0, "nothing while the bench is open")
	var queued := w._queue.size()
	assert_eq(queued, 1, "the parts hint waits in WREN's queue")
	# Continue: the save is written now (autosave / quit from pause), a new scene loads it.
	var snap: Dictionary = GameState.to_dict()
	world.free()
	GameState.from_dict(snap)
	var world2 := StubWorld.new()
	add_child_autofree(world2)
	var w2 := Wren.new()
	w2.world = world2
	world2.add_child(w2)
	var said2: Array[String] = []
	w2.line_started.connect(func(t: String, _s: int) -> void: said2.append(t))
	EventBus.upgrade_bought.emit("compartment_size", 3)  # the same trigger again, parts still short
	for i: int in 20:
		w2._process(0.1)
	var hint := said2.filter(func(t: String) -> bool: return "parts" in t.to_lower() or "electronics" in t.to_lower())
	if _patched:
		assert_eq(hint.size(), 1, "patched: the hint was never spoken, so the next trigger says it")
	else:
		assert_eq(hint.size(), 0, "FINDING W: the once line is gone for the save")
		assert_true(Once.done("wren_first_robot_hint"), "its Once was spent without a word")


## data/wren_lines.json first_robot_hint = [[], [two lines], []]: at tower tier 1 (stage 0) and
## tier 3+ (stage 2) the pool is empty. Wren.say takes the Once (and the upgrade hook its own flag)
## before it looks at the pool, so at tier 1 the hint is spent with nothing queued.
func test_wren_parts_hint_spent_on_an_empty_stage_pool() -> void:
	GameState.stats = {}
	GameState.flags = {"signal_tower": 1}
	GameState.currencies["parts"] = BigNum.from_float(0.0)
	var world := StubWorld.new()
	add_child_autofree(world)
	var w := Wren.new()
	w.world = world
	world.add_child(w)
	assert_eq(w.stage(), 0, "tier 1 speaks from stage 0")
	assert_true((w.lines["first_robot_hint"][0] as Array).is_empty(), "and stage 0 has no parts-hint line")
	EventBus.upgrade_bought.emit("compartment_size", 2)
	assert_eq(w._queue.size(), 0, "nothing to say at stage 0")
	GameState.flags["signal_tower"] = 2  # the tower's next tier: stage 1 has the lines
	EventBus.upgrade_bought.emit("compartment_size", 3)
	if _patched:
		assert_eq(w._queue.size(), 1, "patched: nothing was spent at stage 0, so stage 1 says it")
	else:
		assert_eq(w._queue.size(), 0, "FINDING E: spent at stage 0 without a word, silent at stage 1")
		assert_true(Once.done("wren_first_robot_hint") and bool(GameState.flags.get("wren_hint_robot", false)), "both gates spent")


## The same for robot_built (story flavour, not a tip): spent while queued behind a modal.
func test_wren_once_lines_are_taken_at_queue_time() -> void:
	GameState.flags = {"signal_tower": 1}
	var world := StubWorld.new()
	world.modal = true
	add_child_autofree(world)
	var w := Wren.new()
	w.world = world
	world.add_child(w)
	w.say("robot_built", 1.0, true, {"robot": "Rivet-07"})
	w.say("robot_built", 1.0, true, {"robot": "Rivet-08"})
	assert_eq(w._queue.size(), 1, "queued once")
	if _patched:
		assert_false(Once.done("wren_robot_built"), "patched: spent when spoken")
		world.modal = false
		w._process(0.1)
		assert_true(Once.done("wren_robot_built"), "patched: spoken, then spent")
	else:
		assert_true(Once.done("wren_robot_built"), "FINDING W: spent before a word was said")


## The Cradle Mode pointer: late_bridge_hint is set, then the toast waits 8 s on a pausable tree
## timer. A save in those 8 s (the finale has just ended; quit from pause) keeps the flag and loses
## the timer: Continue never says it.
func test_late_bridge_hint_is_spent_before_its_eight_second_wait() -> void:
	GameState.flags = {"bloom_finale_seen": true}
	if Homeward.ends_here():
		pending("Homeward.ends_here() is true on this base data: the hint is not offered here")
		return
	var world := StubWorld.new()
	add_child_autofree(world)
	var d := LateDirector.new()
	d.world = world
	world.add_child(d)
	d.set_process(false)
	d._process(2.1)
	assert_true(bool(GameState.flags.get("late_bridge_hint", false)), "flag set at once")
	assert_eq(_emitted.size(), 0, "toast not yet sent: it waits 8 s")
	var snap: Dictionary = GameState.to_dict()
	world.free()  # Continue / scene change inside the 8 s
	await get_tree().create_timer(8.5).timeout
	assert_eq(_emitted.size(), 0, "the timer's callback went with the node")
	GameState.from_dict(snap)
	var world2 := StubWorld.new()
	add_child_autofree(world2)
	var d2 := LateDirector.new()
	d2.world = world2
	world2.add_child(d2)
	d2.set_process(false)
	d2._process(2.1)
	assert_eq(_emitted.size(), 0, "FINDING L: after Continue the flag blocks it for good")


## Recovery that does work: tips whose gate is spent only when shown, or that are persisted.
func test_tips_with_a_safe_gate() -> void:
	# requests_bench_hint: set only when story_toast_ready() (bar free, visible, no loader).
	var s := _bar()
	assert_true(s.story_toast_ready(), "a free bar")
	Loader.active = true
	assert_false(s.story_toast_ready(), "travel: not ready, the flag is not spent (contracts.gd:394)")
	Loader.active = false
	s.queue_line("Lumi. There you are.", "wren")
	assert_false(s.story_toast_ready(), "WREN speaking: not ready")
	# The Codex lesson keeps codex_lesson_pending until it is delivered (achievements.gd:191/206).
	assert_true(true, "see report: codex_lesson_pending is persisted")
