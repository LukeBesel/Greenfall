class_name ClarityLog
extends Node
## [v3clear] Owner item 41: "one clear next thing at all times". A headless log of what the player
## is told: every change of the objective card (title, why line, progress), the interact prompt,
## the beam's target, every toast and every WREN line, with the game minute. Also flags any stretch
## longer than STUCK_S with an empty card, or a card that shows nothing to act on.
##   godot --headless --path . -- --fresh --autoplay --orbit --time-scale=8 --clarity-log
## Lines start with "[clarity]"; the summary line at exit starts with "[clarity] summary".
## [guide] It also watches the guide itself, every frame, and writes a "[clarity] ... FAULT(kind)"
## line for each of these (game seconds):
##   empty      no card for STUCK_S
##   nothing    a card, and nothing in the world to act on for NOTHING_S (no beam, no outlined hex,
##              no checklist step, no prompt, no line on the card that says what to do)
##   two        two guides drawn at once for TWO_S (two beams, a beam and the amber marker, a beam
##              and a far base's landmark light, a beam and a world event's diamond or edge arrow)
##   cards      two cards saying what to do at once (the goal card and a far base's own card)
##   mismatch   the beam is not where the card's step sends Lumi for MISMATCH_S (missing, extra, elsewhere)
##   reach      the beam stands where Lumi cannot walk
##   late       after a load: the card and its guide took more than LOAD_S to show
##   burst      BURST_AT messages started on the message bar inside BURST_WINDOW_S
##   locked     the card asks to save up for an upgrade or robot that can't be bought yet (GF-182)
##   lines      two messages readable at once for TWO_S (GF-151: bar, notification rows, dock strip, nudge, floating reward text)
##   where      neither the hex % nor the base name on screen for WHERE_S (GF-166; not during a line)
## --clarity-quit-at-far: the run ends (with its verdict) when Lumi first lands at a far base.
## --clarity-strict: the run exits 1 when any fault was written (tools/check_guide.sh).
## --clarity-load-quit: a run that loaded a save ends 3 game seconds after the "late" verdict.

const POLL_S: float = 0.5
const STUCK_S: float = 60.0

var world: Node
var _t: float = 0.0
var _last_card: String = ""
var _last_prompt: String = ""
var _last_departure := ""
var _departure_s := -1.0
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
## [guide] The guide's own faults.
const NOTHING_S: float = 60.0
const TWO_S: float = 1.5
const MISMATCH_S: float = 4.0
const MISMATCH_M: float = 10.0  # the beam stands on open ground by its place (TargetReach.beacon_point)
const LOAD_S: float = 3.0
const REACH_EVERY_S: float = 5.0
# Each Continue or flight installs a fresh local log. Strict runs
# have a single process, so a landing must not erase earlier faults.
static var run_faults: int = 0
var _faults: Dictionary = {}  # kind -> count
var _bar_starts: int = 0
var _cradle_starts := 0
var _last_guides: String = "-"
var _two_t: float = 0.0
var _where_t: float = 0.0
var _lines_t: float = 0.0
var _lines_said: bool = false
var _where_said: bool = false
## [todo-hud] how long the HUD may go without the hex % or the base name (GF-166) before a "where" fault
const WHERE_S: float = 10.0
var _cards_t: float = 0.0
var _cards_said: bool = false
var _two_said: bool = false
var _mis_t: float = 0.0
var _mis_said: bool = false
var _mis_why: String = ""
var _nothing_t: float = 0.0
var _nothing_said: bool = false
var _worst_nothing: float = 0.0
var _reach_t: float = 0.0
var _reach_bad: Array[Vector3] = []
var _moves: int = 0          # how often the drawn beam went to another place
var _move_t: Array[float] = []
var _busiest_moves: int = 0
var _last_shown: Variant = null
var _loaded: bool = false    # this run started from a save
var _load_t: float = 0.0
var _load_done: bool = false
var _load_quit_t: float = 0.0
var _quit_at: float = -1.0
var _summed: bool = false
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
var _obj_hooked: bool = false  # [chapters]
var _last_chapter: String = ""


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
		_say("toast(%s): %s" % [kind, text]))
	EventBus.shake_requested.connect(func(s: float) -> void:
		_shakes += 1
		var k: String = "%.2f" % s
		_shake_by[k] = int(_shake_by.get(k, 0)) + 1)
	EventBus.cube_cashed.connect(func(_v: BigNum, _p: Vector3) -> void: _sales += 1)
	get_tree().root.tree_exiting.connect(_summary)
	_loaded = float(GameState.stats.get("time_played", 0.0)) > 5.0
	if DevHooks.has("quit-after"):  # the summary and the exit code come just before the run's own quit
		_quit_at = DevHooks.get_f("quit-after", 5.0) - 0.4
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
	# On the bar's own clock (frame time, as ui/subtitles.gd paces its holds and gaps), not the
	# play-time stat: on a slow runner the two drift apart and paced messages looked bunched
	# (a burst fault on CI only).
	var now: float = _bar_clock
	_msg_t.append(now)
	while not _msg_t.is_empty() and now - _msg_t[0] > BURST_WINDOW_S:
		_msg_t.remove_at(0)
	_busiest = maxi(_busiest, _msg_t.size())
	if _msg_t.size() >= BURST_AT:
		if not _in_burst:
			_in_burst = true
			_bursts += 1
			_say("BURST: %d messages inside %d s" % [_msg_t.size(), int(BURST_WINDOW_S)])
			_fault("burst", "%d messages started on the bar inside %d s" % [_msg_t.size(), int(BURST_WINDOW_S)])
	else:
		_in_burst = false


func _minutes() -> float:
	return float(GameState.stats.get("time_played", 0.0)) / 60.0


func _say(s: String) -> void:
	print("[clarity] %5.1f min  %s" % [_minutes(), s.replace("\n", " / ")])


## Opt-in playtest splits. Keep the card ID stable while numbers change.
## Compare Lumi's own pickups with crew production. Sales at the depot
## can include robot deliveries. A long interval is for review, never a fault.
func departure_sample() -> String:
	if Homeward.current_planet() != 0 or Homeward.world_of(1) >= 0 or OnePlanet.on():
		return ""
	var ob := world.get("objectives") as Objectives if world else null
	var task := str(ob.current().get("id", "-")) if ob else "-"
	var installed := Homeward.drive() >= 5
	var funded := not installed and Homeward.cost_ok(Homeward.drive_def(5).cost)
	var phase := "saving"
	if installed:
		if world and world.get("launching") == true:
			phase = "boarding"
		else:
			phase = "installed" if not SystemMap.launch_blocker(world, 1).is_empty() else "launchable"
	elif funded:
		phase = "funded" if not Homeward.drive_blocker(Homeward.at_home_site(world)).is_empty() else "buyable"
	var split := "task=%s bases=%d repairs=%d survey=%d drive=%s" % [task,
		HubPlan.restored_main("verdance"), int(Homeward.repair_blocker().is_empty()),
		int(Homeward.leave_ready(0)), phase]
	var now := float(GameState.stats.get("time_played", 0.0))
	if split == _last_departure and now >= _departure_s and now - _departure_s < 60.0:
		return ""
	_departure_s = now
	_last_departure = split
	var sites := OrbitSites.of(world)
	var blocks := sites.sm.live_counts() if sites and sites.sm else Vector2i.ZERO
	var activity := "walked=%.0f sales=%d robots=%d scoops=%d crew_bales=%d" % [
		float(GameState.stats.get("distance_m", 0.0)), int(GameState.stats.get("cubes_cashed", 0)),
		int(GameState.stats.get("robots_built", 0)), int(GameState.stats.get("junk_scooped", 0)),
		int(GameState.stats.get("robot_bales", 0))]
	return "departure t=%.1f %s %s blocks=%d/%d cubes=%.0f parts=%.0f" % [now, split, activity, blocks.x, blocks.y,
		GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]
var _bar_clock: float = 0.0


func _process(delta: float) -> void:
	_bar_clock += delta
	if world == null:
		return
	if not _wren_hooked:
		var wr: Variant = world.get("wren")
		if wr is Wren:
			_wren_hooked = true
			(wr as Wren).line_out.connect(func(text: String, _st: int) -> void:  # [v4calm] what reaches the screen
				_wren_n += 1
				_say("WREN: " + text))
	_watch_guide(delta)
	# [guide] Bursts are counted when a message STARTS ON THE BAR (ui/subtitles.gd starts_total), not
	# when the game asks for it: the bar paces them, and what the player sees is what counts.
	var sb: Subtitles = Subtitles.current
	if sb != null and is_instance_valid(sb):
		if _cradle_starts < sb.cradle_starts:
			_cradle_starts = sb.cradle_starts
			_say("Cradle %d (%s): %s" % [_cradle_starts, sb._cur.get("speaker", ""), sb.current_text()])
		while _bar_starts < sb.starts_total:
			_bar_starts += 1
			if _bar_starts == sb.starts_total:
				_say("bar %d (%s): %s" % [_bar_starts, sb._cur.get("speaker", ""), sb.current_text()])
			_message()
	if DevHooks.has("clarity-quit-at-far") and not _summed:  # New Game to the first far base, then the verdict
		var os_: OrbitSites = OrbitSites.of(world)
		if os_ and os_.purpose and os_.purpose.site > 0:
			_say("arrived at a far base (site %d): the run ends here" % os_.purpose.site)
			_summary()
			get_tree().quit(1 if DevHooks.has("clarity-strict") and run_faults > 0 else 0)
			return
	if _load_done and DevHooks.has("clarity-load-quit") and not _summed:
		_load_quit_t += delta
		if _load_quit_t >= 3.0:
			_summary()
			get_tree().quit(1 if DevHooks.has("clarity-strict") and run_faults > 0 else 0)
			return
	if _quit_at > 0.0 and float(DevHooks.get("_elapsed")) >= _quit_at and not _summed:
		_summary()
		if DevHooks.has("clarity-strict") and run_faults > 0:
			get_tree().quit(1)
			return
	if not _nudge_hooked and world.get("objectives") is Objectives:
		_nudge_hooked = true
		(world.get("objectives") as Objectives).nudged.connect(func() -> void:
			_nudge_n += 1
			_say("nudge (the card unfolds its why, the beam swells once)"))
	_bar_toast()
	if not _obj_hooked:  # [chapters] the completion notice goes to the HUD, not EventBus.toast: log it here
		var ob: Variant = world.get("objectives")
		if ob is Objectives:
			_obj_hooked = true
			# Wait for the card to confirm whether it took the survey receipt.
			(ob as Objectives).completed.connect(func(_i: int) -> void:
				if (ob as Objectives).last_notice != "":
					_toasts += 1
					_say("toast(goal): " + (ob as Objectives).last_notice), CONNECT_DEFERRED)
	_t -= delta / maxf(Engine.time_scale, 0.001)
	if _t > 0.0:
		return
	_t = POLL_S
	var entry := departure_sample()
	if not entry.is_empty():
		_say(entry)
	var card: String = card_text(world, false)
	_cadence(card)
	if card != _last_card:
		_last_card = card
		_cards += 1
		_say("card: " + (card_text(world, true) if card != "" else "(none)"))
	var ch: String = chapter_text(world)  # [chapters] the card's chapter label
	if ch != "" and ch != _last_chapter:  # (between two steps the card is hidden: not a change)
		_last_chapter = ch
		_say("chapter: " + ch)
	var now: float = _minutes() * 60.0
	if card == "":
		if _empty_since < 0.0:
			_empty_since = now
		_worst_empty = maxf(_worst_empty, now - _empty_since)
		if now - _empty_since >= STUCK_S and not _empty_flagged:
			_empty_flagged = true
			_stuck_n += 1
			_say("STUCK: no card for %.0f s" % (now - _empty_since))
			_fault("empty", "no card for %d s" % int(STUCK_S))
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
	var text: String = str(cur.get("notice", cur.get("text", ""))) if str(cur.get("speaker", "")).begins_with("toast:") else ""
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
		_fault("stuck", "no beam, no hint and no trash in reach for %d s (card: %s)" % [int(STUCK_S), card])


func _fault(kind: String, text: String) -> void:
	run_faults += 1
	_faults[kind] = int(_faults.get(kind, 0)) + 1
	_say("FAULT(%s): %s" % [kind, text])


func fault_count() -> int:
	var n: int = 0
	for k: Variant in _faults:
		n += int(_faults[k])
	return n


## [guide] The guides drawn in the world now, by name: "beam" per Waypoint, "marker" per amber
## TutorialMarker. (The outlined hex is the ground the card's step is about, not a pointer.)
static func guides(tree: SceneTree, w: Node = null) -> PackedStringArray:
	var out: PackedStringArray = []
	for _wp: Waypoint in Waypoint.showing():
		out.append("beam")
	for n: Node in tree.get_nodes_in_group("guide_3d"):
		if n is TutorialMarker and (n as TutorialMarker).shown_alpha() > 0.2:
			out.append("marker")
	# [todo-hud] a world event's diamond or edge arrow (ui/event_hud.gd) is a destination too
	var ev: WorldEvents = w.get("events") as WorldEvents if w else null
	if ev and is_instance_valid(ev.hud) and ev.hud.marker_kind != "" and ev.hud.marker_alpha > 0.2:
		out.append("event " + ev.hud.marker_kind)
	# a far base's gold light over its woken landmark is a beam to the eye (planet/sites/hub_purpose.gd)
	var os_: OrbitSites = OrbitSites.of(w) if w else null
	for nm: String in ["_beacon", "_mark"]:  # woken: a gold light; not yet: a mark over the landmark
		var lb: Variant = os_.purpose.get(nm) if os_ and os_.purpose else null
		if lb is Node3D and (lb as Node3D).is_visible_in_tree():
			out.append("landmark light" if nm == "_beacon" else "landmark mark")
	return out


## [guide] The cards on screen that tell the player what to do: the goal card (or the checklist), and
## a far base's own card (planet/sites/hub_purpose.gd) when it shows too.
static func cards(w: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	if card_text(w, false) != "":
		out.append("goal card")
	var os_: OrbitSites = OrbitSites.of(w) if w else null
	var hc: Variant = os_.purpose.get("_card") if os_ and os_.purpose else null
	if hc is Control and (hc as Control).is_visible_in_tree():
		out.append("base card (%s)" % os_.purpose.card_text)
	return out


## [guide] True while the guide cannot be judged: no HUD (a film, a title card), a screen open, the
## Command view (the beam is hidden there on purpose).
func _guide_off() -> bool:
	var hud: Variant = world.get("hud")
	# A landing title hides both the job card and Waypoint while the
	# wallet's layer remains visible. Judge the target once they return.
	if hud is HUD and (hud as HUD).all_held():
		return true
	if hud is CanvasLayer and not (hud as CanvasLayer).visible:
		return true
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return true
	var orb: Variant = world.get("orbit")
	return orb is SliceOrbit and (orb as SliceOrbit).cam != null and (orb as SliceOrbit).cam.view == "command"


## [guide] Every frame: how many guides draw, whether the beam is where the card's step sends
## Lumi, whether anything at all says what to do, and whether the beam's spot can be walked to.
func _watch_guide(delta: float) -> void:
	var ob: Objectives = world.get("objectives") as Objectives
	var p: Patch = world.get("patch") as Patch
	if ob == null or p == null or ob.waypoint == null:
		return
	var off: bool = _guide_off()
	# two guides at once
	var gs: PackedStringArray = guides(get_tree(), world)
	var gtxt: String = ", ".join(gs) if not gs.is_empty() else "none"
	if gtxt != _last_guides:  # what is drawn (the "beam:" line is what the step asks for)
		_last_guides = gtxt
		_say("drawn: " + gtxt)
	_two_t = _two_t + delta if gs.size() > 1 else 0.0
	if gs.size() <= 1:
		_two_said = false
	elif _two_t >= TWO_S and not _two_said:
		_two_said = true
		_fault("two", "%d guides at once for %.1f s: %s (card: %s)" % [gs.size(), TWO_S, ", ".join(gs), card_text(world, false)])
	_locked_check(ob, delta)
	# [todo-hud] GF-166: the hex % or the base name on screen (not during a radio line, a title or a screen)
	var hud: HUD = world.get("hud") as HUD
	var where: String = hud.where_shown() if hud else "?"
	var quiet: bool = off or Hotbar.radio_active() or (Subtitles.current != null and is_instance_valid(Subtitles.current) and Subtitles.current.current_text() != "")
	_where_t = _where_t + delta if where == "" and not quiet else 0.0
	if _where_t < WHERE_S:
		_where_said = false
	elif not _where_said:
		_where_said = true
		_fault("where", "neither the hex %% nor the base name on screen for %d s (card: %s) [%s]" % [int(WHERE_S), card_text(world, false), hud.where_debug() if hud else ""])
	# [todo-hud] GF-151: one message line at a time
	var ms: PackedStringArray = hud.messages_shown() if hud and not off else PackedStringArray()
	_lines_t = _lines_t + delta if ms.size() > 1 else 0.0
	if ms.size() <= 1:
		_lines_said = false
	elif _lines_t >= TWO_S and not _lines_said:
		_lines_said = true
		_fault("lines", "%d messages at once for %.1f s: %s" % [ms.size(), TWO_S, " | ".join(ms)])
	# two cards at once
	var cs: PackedStringArray = PackedStringArray() if off else cards(world)
	_cards_t = _cards_t + delta if cs.size() > 1 else 0.0
	if cs.size() <= 1:
		_cards_said = false
	elif _cards_t >= TWO_S and not _cards_said:
		_cards_said = true
		_fault("cards", "%d cards at once: %s; %s" % [cs.size(), card_text(world, false), cs[1]])
	# the drawn beam against the card's step
	var want: Variant = ob.waypoint_target()
	var shown: Variant = ob.waypoint.shown_pos()
	var why: String = ""
	if not off:
		if want is Vector3 and shown == null:
			if OrbitUp.ground_dist(p.global_position, want as Vector3) > Waypoint.NEAR_M + MISMATCH_M:
				why = "the card's step has a place (%s) and no beam is drawn" % beam_text(world)
		elif want == null and shown is Vector3:
			why = "a beam is drawn and the card's step has no place"
		elif want is Vector3 and shown is Vector3 and (want as Vector3).distance_to(shown) > MISMATCH_M:
			why = "the beam is drawn %.0f m from the card's place (%s)" % [(want as Vector3).distance_to(shown), beam_text(world)]
	if why == "":
		_mis_t = 0.0
		_mis_said = false
	else:
		_mis_t += delta
		_mis_why = why
		if _mis_t >= MISMATCH_S and not _mis_said:
			_mis_said = true
			_fault("mismatch", "%s for %.0f s (card: %s) [beam: %s]" % [_mis_why, MISMATCH_S, card_text(world, false), ob.waypoint.state_text()])
	# how often the drawn beam goes somewhere else
	if shown is Vector3 and (not (_last_shown is Vector3) or (shown as Vector3).distance_to(_last_shown) > MISMATCH_M):
		if _last_shown is Vector3:
			_moves += 1
			var now: float = _minutes() * 60.0
			_move_t.append(now)
			while not _move_t.is_empty() and now - _move_t[0] > 60.0:
				_move_t.remove_at(0)
			_busiest_moves = maxi(_busiest_moves, _move_t.size())
		_last_shown = shown
	# anything to act on
	var card: String = card_text(world, false)
	var tut: Tutorial = world.get("tutorial") as Tutorial
	var acts: bool = card == "" or off or want is Vector3 or ob.target_hex >= 0 or (tut != null and not tut.done()) \
		or ob.situation != "" or _last_prompt != "" or _names_key(ob)
	if acts:
		_nothing_t = 0.0
		_nothing_said = false
	else:
		_nothing_t += delta
		_worst_nothing = maxf(_worst_nothing, _nothing_t)
		if _nothing_t >= NOTHING_S and not _nothing_said:
			_nothing_said = true
			_fault("nothing", "a card and nothing to act on for %d s (card: %s)" % [int(NOTHING_S), card])
	# the beam's spot can be walked to
	_reach_t -= delta
	if _reach_t <= 0.0 and shown is Vector3:
		_reach_t = REACH_EVERY_S
		var f: HexField = world.get("field") as HexField
		var known: bool = false
		for b: Vector3 in _reach_bad:
			known = known or b.distance_to(shown) < 2.0
		if f is SphereField and not known:
			var verdict: String = TargetReach.for_field(f).reach(shown)
			if verdict != "":
				_reach_bad.append(shown)
				_fault("reach", "the beam stands where Lumi cannot walk: %s (%s; card: %s)" % [verdict, beam_text(world), card])
	# after a load: the card and its guide at once
	if _loaded and not _load_done and not off:
		_load_t += delta
		var up: bool = card != "" and (want == null or shown is Vector3 or OrbitUp.ground_dist(p.global_position, want as Vector3) <= Waypoint.NEAR_M + MISMATCH_M)
		if up:
			_load_done = true
			_say("after the load: card and guide up after %.1f s" % _load_t)
		elif _load_t > LOAD_S:
			_load_done = true
			_fault("late", "after the load: %s after %.0f s" % ["no card" if card == "" else "the card shows and its beam does not", LOAD_S])


## [guide] A step done with a key where Lumi stands (its card names the key): nothing to walk to.
static func _names_key(ob: Objectives) -> bool:
	var d: Dictionary = ob.current()
	var txt: String = str(d.get("text", "")) + str(d.get("desc", ""))
	return "[" in txt or "{" in txt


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
		elif oc._reward_row.visible and rd[1] != "":
			# A compact price or payment can outlive the directions above it.
			parts.append(rd[1].rsplit("\n", true, 1)[-1])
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


## [chapters] The objective card's chapter label ("" when none shows).
static func chapter_text(w: Node) -> String:
	var hud: Variant = w.get("hud") if w else null
	if not hud is HUD or (hud as HUD).goals == null:
		return ""
	var oc: ObjectiveCard = (hud as HUD).goals.objective
	return oc.chapter_text() if oc and oc.visible else ""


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
	# [guide] a cleaning step's beam stands on a dirty hex: one near the bench read "beam: bench"
	var hex_step: bool = (ob as Objectives).situation_target().is_empty() and str((ob as Objectives).step_target((ob as Objectives).current()).get("to", "")) == "hex"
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
		if not hex_step and (n[1] as Vector3).distance_to(pos) < 6.0:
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
			return "%ssite %d (%.0f, %.0f)" % ["hex, " if hex_step else "", best, lp.x, lp.z]
	return "(%.0f, %.0f, %.0f)" % [pos.x, pos.y, pos.z]


## [todo-guide] GF-168: "something new every 5-20 minutes, never a stretch over 10-15 minutes with
## no goal". A new goal is a new card title (progress on the same card is not). The summary names the
## longest stretch on one title; a stretch over QUIET_S writes a "QUIET" line (a warning, not a fault:
## the autoplayer is no first-time player, read it with the run's time scale in mind).
const QUIET_S: float = 15.0 * 60.0
var _title: String = ""
var _title_since: float = 0.0
var _longest_title: float = 0.0
var _longest_what: String = ""
var _quiet_said: bool = false
var _titles: int = 0


## [todo-guide] GF-182: "Nothing asks you to save up for, or use, something that isn't unlocked
## yet." A card that shows a price (the chips, Objectives.step_price) for an upgrade the workbench
## does not sell yet, or for a robot whose plans are not in, writes FAULT(locked) after LOCKED_S.
const LOCKED_S: float = 4.0
var _locked_t: float = 0.0
var _locked_said: bool = false


static func locked_buy(ob: Objectives) -> String:
	var def: Dictionary = ob.current()
	if def.is_empty() or ob.step_price().is_empty():
		return ""
	var key: String = str(def.get("key", ""))
	var wf: String = str(def.get("wait_flag", ""))
	if wf != "" and not GameState.flags.get(wf, false):
		return ""  # the card says it waits for the plans (its hint), not a price to save for
	if def.has("_haul_price") and not Research.robot_unlocked("haulbug"):
		return "Haul Bug (plans not in)"
	match str(def.get("type", "")):
		"upgrade":
			if Economy.upgrade_defs.has(key) and not Economy.is_unlocked(key):
				return "upgrade %s (not sold yet)" % key
		"robot":
			if key != "any" and not Research.robot_unlocked(key):
				return "robot %s (plans not in)" % key
	return ""


func _locked_check(ob: Objectives, delta: float) -> void:
	var what: String = locked_buy(ob)
	_locked_t = _locked_t + delta if what != "" else 0.0
	if what == "":
		_locked_said = false
	elif _locked_t >= LOCKED_S and not _locked_said:
		_locked_said = true
		_fault("locked", "the card asks to save for %s (card: %s)" % [what, card_text(world, false)])


func _cadence(card: String) -> void:
	var now: float = _minutes() * 60.0
	var title: String = card.get_slice(" | ", 0)
	if title.is_empty():
		return  # between two steps the card hides for a moment: not a new goal
	if title != _title:
		_title = title
		_title_since = now
		_titles += 1
		_quiet_said = false
		return
	var held: float = now - _title_since
	if held > _longest_title:
		_longest_title = held
		_longest_what = title
	if held >= QUIET_S and not _quiet_said:
		_quiet_said = true
		_say("QUIET: the card has said \"%s\" for %.0f min" % [title, held / 60.0])


func _summary() -> void:
	if _summed:
		return
	_summed = true
	_say("cadence: %d goals in %.1f min (one every %.1f min), longest on one goal %.1f min (%s)" % [
		_titles, _minutes(), _minutes() / maxf(float(_titles), 1.0), _longest_title / 60.0, _longest_what])
	if run_faults > fault_count():
		_say("route: %d total guide faults across scenes" % run_faults)
	var fk: Array = _faults.keys()
	fk.sort()
	var fl: PackedStringArray = []
	for k2: Variant in fk:
		fl.append("%s x%d" % [str(k2), int(_faults[k2])])
	_say("guide: %d faults (%s), the beam went to another place %d times (%.1f a minute, busiest minute %d), longest with nothing to act on %.0f s" % [
		fault_count(), ", ".join(fl) if not fl.is_empty() else "none", _moves, _moves / maxf(_minutes(), 0.1), _busiest_moves, _worst_nothing])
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
