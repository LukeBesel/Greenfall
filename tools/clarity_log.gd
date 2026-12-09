class_name ClarityLog
extends Node
## [v3clear] Owner item 41: "one clear next thing at all times". A headless log of what the player
## is told: every change of the objective card (title, why line, progress), the interact prompt,
## the beam's target, every toast and every WREN line, with the game minute. Also flags any stretch
## longer than STUCK_S with an empty card, or a card that shows nothing to act on.
##   godot --headless --path . -- --fresh --autoplay --orbit --time-scale=8 --clarity-log
## Lines start with "[clarity]"; the summary line at exit starts with "[clarity] summary".

const POLL_S: float = 0.5
const STUCK_S: float = 60.0

var world: Node
var _t: float = 0.0
var _last_card: String = ""
var _last_prompt: String = ""
var _empty_since: float = -1.0
var _worst_empty: float = 0.0
var _cards: int = 0
var _toasts: int = 0
var _cut: int = 0  # [v4calm]
var _wren_n: int = 0  # [v4calm]
var _wren_hooked: bool = false
## [calm] Bursts: the game second of every message that reached the screen (toasts and WREN lines).
const BURST_WINDOW_S: float = 30.0
const BURST_AT: int = 4
var _msg_t: Array[float] = []
var _busiest: int = 0
var _bursts: int = 0
var _in_burst: bool = false
## [calm] What pops without words: camera shakes and bale sales (each sale flies cubes to the counter).
var _shakes: int = 0
var _shake_by: Dictionary = {}  # strength (2 decimals) -> count
var _sales: int = 0
var _fleet_t: float = 0.0
var _last_fleet: String = "-"
var _last_beam: String = "-"  # [v7play] the purple beam's target, as a place name
# [clarity] Stuck stretches (STUCK_S of game time): no card at all, or nothing that says where to
# go (no beam, no hint on the card, no prompt, no trash Lumi can lift in reach).
var _lost_since: float = -1.0
var _lost_flagged: bool = false
var _empty_flagged: bool = false
var _stuck_n: int = 0
var _nudge_n: int = 0
var _nudge_hooked: bool = false
var _bus_toasts: Array[String] = []  # texts that came over EventBus.toast (already logged)
var _last_bar: String = ""


func _init(w: Node = null) -> void:
	world = w
	name = "ClarityLog"


func _ready() -> void:
	if DevHooks.has("clarity-bench2"):  # dev: start with the Bot Bay (robot step checks)
		GameState.flags["bench_tier"] = 2
		Research.grant("salvage_logic")
		GameState.add_currency("parts", BigNum.from_float(500.0))
	EventBus.toast.connect(func(text: String, kind: String) -> void:
		if Subtitles.cut(text, kind):  # [v4calm] cut toasts never show; listed so the audit sees them
			_cut += 1
			_say("cut(%s): %s" % [kind, text])
			return
		_toasts += 1
		_bus_toasts.append(tr(text))
		if _bus_toasts.size() > 12:
			_bus_toasts.pop_front()
		_say("toast(%s): %s" % [kind, text])
		_message())
	EventBus.shake_requested.connect(func(s: float) -> void:
		_shakes += 1
		var k: String = "%.2f" % s
		_shake_by[k] = int(_shake_by.get(k, 0)) + 1)
	EventBus.cube_cashed.connect(func(_v: BigNum, _p: Vector3) -> void: _sales += 1)
	get_tree().root.tree_exiting.connect(_summary)
	get_tree().create_timer(3.0).timeout.connect(_bin_check)
	if DevHooks.has("clarity-bench"):  # dev: open the workbench after S s (workbench shots)
		get_tree().create_timer(DevHooks.get_f("clarity-bench", 20.0), true, false, true).timeout.connect(func() -> void:
			if Camp.of(world):
				Camp.of(world).repair_now()
			world.call("open_upgrades"))


## The trash bin's body against its "bin" anchor (the bay is drawn round it): should be ~0 m.
func _bin_check() -> void:
	var d: Variant = world.get("depot") if world else null
	var so: Variant = world.get("orbit") if world else null
	if d is Depot and so is SliceOrbit:
		var a: Vector3 = (so as SliceOrbit).yard_point("bin")
		_say("bin body %.2f m from its bay anchor" % OrbitUp.ground_dist((d as Depot).bin_world(), a))


## [calm] Counts a message that reached the screen; BURST_AT or more inside BURST_WINDOW_S is a burst
## (the bar shows them one after another for that long: nothing calm about it). One line per burst.
func _message() -> void:
	var now: float = _minutes() * 60.0
	_msg_t.append(now)
	while not _msg_t.is_empty() and now - _msg_t[0] > BURST_WINDOW_S:
		_msg_t.remove_at(0)
	_busiest = maxi(_busiest, _msg_t.size())
	if _msg_t.size() >= BURST_AT:
		if not _in_burst:
			_in_burst = true
			_bursts += 1
			_say("BURST: %d messages inside %d s" % [_msg_t.size(), int(BURST_WINDOW_S)])
	else:
		_in_burst = false


func _minutes() -> float:
	return float(GameState.stats.get("time_played", 0.0)) / 60.0


func _say(s: String) -> void:
	print("[clarity] %5.1f min  %s" % [_minutes(), s.replace("\n", " / ")])


func _process(delta: float) -> void:
	if world == null:
		return
	if not _wren_hooked:
		var wr: Variant = world.get("wren")
		if wr is Wren:
			_wren_hooked = true
			(wr as Wren).line_out.connect(func(text: String, _st: int) -> void:  # [v4calm] what reaches the screen
				_wren_n += 1
				_say("WREN: " + text)
				_message())
	if not _nudge_hooked and world.get("objectives") is Objectives:
		_nudge_hooked = true
		(world.get("objectives") as Objectives).nudged.connect(func() -> void:
			_nudge_n += 1
			_say("nudge (the card unfolds its why, the beam swells once)"))
	_bar_toast()
	_t -= delta / maxf(Engine.time_scale, 0.001)
	if _t > 0.0:
		return
	_t = POLL_S
	var card: String = card_text(world, false)
	if card != _last_card:
		_last_card = card
		_cards += 1
		_say("card: " + (card_text(world, true) if card != "" else "(none)"))
	var now: float = _minutes() * 60.0
	if card == "":
		if _empty_since < 0.0:
			_empty_since = now
		_worst_empty = maxf(_worst_empty, now - _empty_since)
		if now - _empty_since >= STUCK_S and not _empty_flagged:
			_empty_flagged = true
			_stuck_n += 1
			_say("STUCK: no card for %.0f s" % (now - _empty_since))
	else:
		_empty_since = -1.0
		_empty_flagged = false
	_fleet_t -= POLL_S
	if _fleet_t <= 0.0:
		_fleet_t = 30.0
		var fl: Variant = world.get("fleet")
		if fl is Fleet:
			var why: String = (fl as Fleet).build_block_reason("scoopie")
			if why != _last_fleet:
				_last_fleet = why
				_say("scoopie: %s (bench tier %d)" % [why if why != "" else "can be built", BenchTiers.tier()])
		elif fl == null and _last_fleet != "none":
			_last_fleet = "none"
			_say("no Fleet in this world")
	var beam: String = beam_text(world)  # [v7play] the header promised the beam's target: log it
	if beam != _last_beam:
		_last_beam = beam
		_say("beam: " + beam)
	var hud: Variant = world.get("hud")
	var pr: String = ""
	if hud is HUD:
		var pl: Variant = (hud as HUD).get("_prompt")
		pr = (pl as Label).text if pl is Label else ""
	if pr != _last_prompt:
		_last_prompt = pr
		if pr != "":
			_say("prompt: " + pr)
	_lost_check(now, card, beam, pr)


## [clarity] Toasts that reach the bar without EventBus.toast (hud.notify: a finished step or goal).
func _bar_toast() -> void:
	var s: Subtitles = Subtitles.current
	if s == null or not is_instance_valid(s):
		return
	var cur: Dictionary = s.get("_cur")
	var text: String = str(cur.get("text", "")) if str(cur.get("speaker", "")).begins_with("toast:") else ""
	if text == _last_bar:
		return
	_last_bar = text
	var key: String = str(cur.get("key", ""))  # Subtitles.merge_key: digits become "#"; a later chunk ends in "#<n>"
	if text == "" or (key.length() > 1 and key[key.length() - 1].is_valid_int()):  # a later chunk of a toast already logged
		return
	for t: String in _bus_toasts:
		if t.begins_with(text) or text.begins_with(t):
			return
	_toasts += 1
	_say("toast(%s): %s" % [str(cur.get("speaker", "")).substr(6), text])


## [clarity] True when nothing on screen says where to go: no beam, no hint line on the card, no
## interact prompt, and no piece Lumi can lift within Objectives.EMPTY_R.
static func nothing_points(w: Node, beam: String, prompt: String) -> bool:
	var ob: Objectives = w.get("objectives") as Objectives if w else null
	if ob == null or beam != "none" or prompt != "" or ob.situation != "":
		return false
	var tut: Tutorial = w.get("tutorial") as Tutorial
	if tut and not tut.done() and not tut.target().is_empty():
		return false
	var p: Patch = w.get("patch") as Patch
	var f: HexField = w.get("field") as HexField
	return p != null and f != null and not Pace.liftable_near(f, p.global_position, Objectives.EMPTY_R)


func _lost_check(now: float, card: String, beam: String, prompt: String) -> void:
	var modal: bool = world.has_method("any_modal_open") and bool(world.call("any_modal_open"))
	if card == "" or modal or not nothing_points(world, beam, prompt):
		_lost_since = -1.0
		_lost_flagged = false
		return
	if _lost_since < 0.0:
		_lost_since = now
	if now - _lost_since >= STUCK_S and not _lost_flagged:
		_lost_flagged = true
		_stuck_n += 1
		_say("STUCK: no beam, no hint and no trash in reach for %.0f s  (card: %s)" % [now - _lost_since, card])


## The card as the player reads it: "TITLE | why | progress", "" when no card shows.
static func card_text(w: Node, with_count: bool = true) -> String:
	var hud: Variant = w.get("hud") if w else null
	if not hud is HUD or (hud as HUD).goals == null:
		return ""
	var gp: GoalsPanel = (hud as HUD).goals
	var parts: PackedStringArray = []
	var oc: ObjectiveCard = gp.objective
	if oc and oc.visible:
		var rd: Array[String] = oc.read()  # [v9d] title, why, hint or cost chips, count
		var wl: Label = oc.get("_why")
		parts.append(rd[0])
		if wl and wl.visible and wl.text != "":
			parts.append(wl.text)
		if rd[2] != "":
			parts.append("> " + rd[2])
		if with_count and rd[3] != "":
			parts.append("[" + rd[3] + "]")
	var ck: ChecklistCard = gp.checklist
	if ck and ck.visible:
		var tx: Variant = ck.get("_text")
		if tx is RichTextLabel:
			parts.append("checklist: " + ChecklistCard._strip_bb((tx as RichTextLabel).text))
	return " | ".join(parts)


## [v7play] Where the purple beam stands, named by the nearest yard object (bin, bench, rocket,
## a hub's pad) within 6 m, else "site N (x, z)" in that site's metres; "none" when no beam shows.
static func beam_text(w: Node) -> String:
	var ob: Variant = w.get("objectives") if w else null
	if not ob is Objectives:
		return "none"
	var t: Variant = (ob as Objectives).waypoint_target()
	if not t is Vector3:
		return "none"
	var pos: Vector3 = t
	var named: Array = []
	var bp: Variant = Objectives.bin_point(w)
	if bp is Vector3:
		named.append(["bin", bp])
	var so: Variant = w.get("orbit")
	if so is SliceOrbit:
		named.append(["bench", (so as SliceOrbit).bench_position()])
	var os_: OrbitSites = OrbitSites.of(w)
	if os_ and os_.rocket_spot and os_.rocket_spot.visible:
		named.append(["rocket", os_.rocket_spot.global_position])
	if os_ and os_.purpose:
		var fb: Variant = os_.purpose.bench_point()
		if fb is Vector3:
			named.append(["field bench", fb])
	for n: Array in named:
		if (n[1] as Vector3).distance_to(pos) < 6.0:
			return str(n[0])
	if os_ and os_.sm:
		var best: int = -1
		var bd: float = INF
		for i: int in os_.sm.sites.size():
			var d: float = os_.sm.pad_xf(i).origin.distance_to(pos)
			if d < bd:
				bd = d
				best = i
		if best >= 0:
			var lp: Vector3 = os_.sm.pad_xf(best).affine_inverse() * pos
			return "site %d (%.0f, %.0f)" % [best, lp.x, lp.z]
	return "(%.0f, %.0f, %.0f)" % [pos.x, pos.y, pos.z]


func _summary() -> void:
	var mins: float = maxf(_minutes(), 0.1)
	_say("pops: %d camera shakes (%.1f a minute), %d sales with flying cubes (%.1f a minute)" % [_shakes, _shakes / mins, _sales, _sales / mins])
	var ks: Array = _shake_by.keys()
	ks.sort()
	var by: PackedStringArray = []
	for k: Variant in ks:
		by.append("%s x%d" % [str(k), int(_shake_by[k])])
	_say("shakes by strength: " + ", ".join(by))
	_say("summary: %d card changes, %d toasts (%d cut), %d WREN lines, longest empty card %.0f s, %d bursts, busiest %d s had %d messages" % [_cards, _toasts, _cut, _wren_n, _worst_empty, _bursts, int(BURST_WINDOW_S), _busiest])
	_say("guide: %d nudges, %d stuck stretches" % [_nudge_n, _stuck_n])
