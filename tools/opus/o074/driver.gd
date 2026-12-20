extends Node
## O074 driver (see probe.gd). Worst case for first-use messages: Settings.subtitles_enabled off
## and, every frame, the bar's queue and line are wiped (Subtitles.show_now("") + _queue.clear()),
## so no toast or WREN line is ever read. Every EventBus.toast and every WREN line_started is
## logged as LOST. Then, from step 0 with no robot built (the window where Subtitles.cut drops
## hints), it fires the real first-use triggers (first upgrade -> WREN's parts hint; Baler bought
## out of order -> bale how-to) and walks the Verdance card chain with Objectives.complete(). At
## each step, once the card settles: the card's title, why and hint labels as drawn, collapsed
## and expanded (the goals key), plus the situation line. PASS when every step's card shows a
## non-empty title and a why (collapsed or expanded) without any bar message.

const TAG := "[o074]"

var _so: SliceOrbit
var _w: Node
var _ob: Objectives
var _card: Node
var _gp: Node
var _fails: Array[String] = []
var _lost: Array[String] = []
var _wipe := true


func _ready() -> void:
	_run.call_deferred()


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _process(_d: float) -> void:
	if _wipe and is_instance_valid(Subtitles.current):
		var bar: Subtitles = Subtitles.current
		if not bar._queue.is_empty() or bar.current_text() != "":
			for q: Dictionary in bar._queue:
				_note_lost("bar-queue", str(q.get("text", "")))
			bar._queue.clear()
			bar.show_now("")


func _note_lost(src: String, t: String) -> void:
	var line := "%s: %s" % [src, t.left(100)]
	if not (line in _lost):
		_lost.append(line)


func _run() -> void:
	for k: int in 2400:
		var s := get_tree().current_scene
		if s != null and s.get("orbit") is SliceOrbit and s.get("objectives") != null and not bool(s.get("building")):
			_w = s
			break
		await _secs(0.5)
	if _w == null:
		print("%s FAIL no world" % TAG)
		get_tree().quit(2)
		return
	_so = _w.get("orbit") as SliceOrbit
	WalkHome._bind(_so)
	await WalkHome._wait_world()
	_ob = _w.get("objectives") as Objectives
	Settings.subtitles_enabled = false
	EventBus.toast.connect(func(t: String, kind: String) -> void:
		_note_lost("toast(%s)%s" % [kind, " CUT" if Subtitles.cut(t, kind) else ""], t))
	var wren: Wren = _ob._wren()
	if wren:
		wren.line_started.connect(func(t: String, _s: int) -> void: _note_lost("wren", t))
	_card = _find("ui/objective_card.gd")
	_gp = _find("ui/goals_panel.gd")
	# The restart checklist is its own persistent card (Tutorial.current_text); end it so the story
	# card owns the HUD, but keep robots_built = 0 and no tower (the pre-robot, pre-WREN window).
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	print("%s checklist texts: %s" % [TAG, str(Tutorial.STEPS.map(func(s: Dictionary) -> String: return Tutorial.glyphs(str(s.text))))])
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	if tut:
		tut.step = Tutorial.STEPS.size()
		EventBus.tutorial_changed.emit(tut.current_text())
	YardBuilds.state()["bench"] = true
	if not _ob.revealed:
		_ob._reveal()  # the brief's last WREN line or the 30 s fallback timer does this in play
	else:
		_ob.changed.emit(_ob.step)
	await _secs(2.0)
	print("%s start: step=%s robots_built=%s tower=%d wren_awake=%s" % [TAG, _cid(), str(GameState.stats.get("robots_built", 0)), SignalTower.tier(), str(wren.awake() if wren else false)])
	# Real first-use triggers in this window.
	var in_order := "--o074-in-order" in OS.get_cmdline_user_args()
	GameState.flags.erase("wren_hint_robot")
	GameState.currencies["parts"] = BigNum.from_float(0.0)
	if not in_order:
		GameState.upgrades["compartment_size"] = maxi(1, GameState.level_of("compartment_size"))
	EventBus.upgrade_bought.emit("compartment_size", 1)
	await _secs(0.5)
	print("%s first upgrade: wren_hint_robot=%s wren queued=%d" % [TAG, str(GameState.flags.get("wren_hint_robot", false)), wren.queued() if wren else -1])
	_check(not bool(GameState.flags.get("wren_hint_robot", false)) or (wren and wren.awake()), "F2 WREN's first-robot parts hint flag spent while WREN cannot speak")
	# Baler bought before its card step (out of order): the how-to toast is the hint kind.
	# --o074-in-order skips this so the dump3 / compartment / baler / power cards are sampled.
	var at_bale := _cid()
	if in_order:
		at_bale = ""
	if not in_order:
		GameState.flags.erase("bale_howto")
		GameState.upgrades[Pace.UP_BALER] = 1
		EventBus.upgrade_bought.emit(Pace.UP_BALER, 1)
		await _secs(0.5)
	print("%s baler out of order at step %s: bale_howto=%s card_says_bale_key=%s" % [TAG, at_bale, str(GameState.flags.get("bale_howto", false)), str(_ob.card_says_bale_key())])
	# Walk the chain.
	var seen := {}
	var guard := 0
	while not _ob.done() and guard < 40:
		guard += 1
		var id := _cid()
		if seen.has(id):
			_ob.complete()
			await _secs(0.5)
			continue
		seen[id] = true
		await _settle(id)
		var row := await _sample(id)
		print("%s STEP %s" % [TAG, row])
		_ob.complete()
		await _secs(0.6)
	print("%s lost messages (%d):" % [TAG, _lost.size()])
	for l: String in _lost:
		print("%s    LOST %s" % [TAG, l])
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), " | ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _settle(id: String) -> void:
	for k: int in 40:
		if _card != null and str(_card.get("_displayed_step")) == id and not bool(_card.get("_busy")):
			break
		await _secs(0.25)
	await _secs(1.0)


func _sample(id: String) -> String:
	var title := str((_card.get("_title") as Label).text) if _card else "?"
	var why_l := _card.get("_why") as Label if _card else null
	var hint_l := _card.get("_hint") as Label if _card else null
	var why_c := why_l.text if why_l else ""
	var why_vis := why_l != null and why_l.is_visible_in_tree()
	var hint_c := hint_l.text if hint_l and hint_l.is_visible_in_tree() else ""
	# Expanded: the goals key (G / hold View) unfolds the why.
	var why_x := ""
	var why_x_vis := false
	if _gp:
		_gp.set("expanded", true)
		await _secs(0.4)
		why_x = why_l.text if why_l else ""
		why_x_vis = why_l != null and why_l.is_visible_in_tree()
		_gp.set("expanded", false)
		await _secs(0.3)
	var card_vis := _card != null and (_card as CanvasItem).is_visible_in_tree()
	var ok := card_vis and title.strip_edges() != "" and ((why_vis and why_c != "") or (why_x_vis and why_x != "") or hint_c != "")
	_check(ok, "step %s: card explains itself with every message lost (title='%s' why='%s' vis=%s exp='%s' vis=%s hint='%s')" % [id, title, why_c, str(why_vis), why_x, str(why_x_vis), hint_c])
	return "%s card=%s title='%s' | why='%s' shown=%s | expanded why shown=%s | hint='%s' | situation='%s' | robots=%s tower=%d" % [
		id, str(card_vis), title, why_c.replace("\n", " / "), str(why_vis), str(why_x_vis), hint_c, _ob.situation.left(70),
		str(GameState.stats.get("robots_built", 0)), SignalTower.tier()]


func _cid() -> String:
	return str(_ob.current().get("id", "")) if not _ob.done() else "<done>"


func _find(path: String) -> Node:
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with(path):
			return n
		for c: Node in n.get_children():
			stack.append(c)
	return null


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("%s FAIL %s" % [TAG, what])
		_fails.append(what)
