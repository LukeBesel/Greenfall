extends Node
## O070 probe driver, added to the tree after the game boots (see circuit_probe.gd).
## Phases per world: wait for the world (touchdown), settle 2 s, clean every counted land cell
## (the crews' finished work), wait for HomewardDirector's periodic survey to record it, report,
## launch to the next world on the route. Game seconds are summed from _process delta (time scale
## 1); wall milliseconds from Time.get_ticks_msec.

var _route: Array[int] = []
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _fails: Array[String] = []
var _launch_ms := 0
var _launch_t := 0.0
var _clock := 0.0
var _clean_t := 0.0
var _legs: Array = []
## --o070-follow: fly where the production route card (Objectives.home_route) says, not a fixed route.
var _follow := false
var _to := -1
var _retry_t := 0.0
var _retries := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o070-route="):
			for s: String in a.trim_prefix("--o070-route=").split(","):
				_route.append(int(s))
		if a == "--o070-follow":
			_follow = true


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _process(delta: float) -> void:
	_clock += delta
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not SaveManager.in_flight():
				if Homeward.current_planet() != _planet:
					_planet = Homeward.current_planet()
					if _phase == "landing":
						var leg := {"to": Homeward.planet_def(_planet).id, "flight_game_s": snappedf(_clock - _launch_t, 0.1),
							"flight_wall_ms": Time.get_ticks_msec() - _launch_ms}
						_legs.append(leg)
						print("[o070] touchdown %s: %s" % [Homeward.planet_name(_planet), leg])
					_state(w, "landed")
					_t = 0.0
					_phase = "settle"
			# [x029] OrbitSites.launch_planet can refuse silently (HomewardDirector._launch returns true
			# without awaiting it), e.g. while the arrival hop still settles: retry from the same world.
			if _phase == "landing" and _to >= 0 and _t > 15.0 and _t - _retry_t > 15.0 and _idle_here(w):
				_retry_t = _t
				_retries += 1
				print("[x029] launch to %s not taken after %.0f s (still on %s): retry %d" % [Homeward.planet_name(_to), _t, Homeward.planet_name(Homeward.current_planet()), _retries])
				HomewardDirector.launch_planet(w, _to)
			if _t > 900.0:
				_fail("timed out waiting for a world (%s)" % _phase)
				_end()
		"settle":
			if _t > 2.0:
				var c := _clean_all(w)
				print("[o070] %s: cleaned %d counted cells, survey now %s" % [Homeward.planet_name(_planet), c, OrbitSites.of(w).sm.live_counts()])
				_clean_t = _clock
				_t = 0.0
				_phase = "record"
		"record":
			if Homeward.restored(_planet) or _t > 30.0:
				var rec := snappedf(_clock - _clean_t, 0.1)
				if not Homeward.restored(_planet):
					_fail("%s not restored 30 s after its land was clean (stored %.4f, cap %.3f)" % [Homeward.planet_name(_planet), Homeward.stored_pct(_planet), Homeward.cap_for(_planet)])
				if not _legs.is_empty():
					(_legs[-1] as Dictionary)["record_after_clean_s"] = rec
				print("[o070] %s restored %s, %.1f s after the land was clean" % [Homeward.planet_name(_planet), Homeward.restored(_planet), rec])
				_state(w, "restored")
				_t = 0.0
				_phase = "card"
		"card":
			if _t > 3.0:
				_state(w, "card")
				var to := -1
				if _follow:
					var r := Objectives.home_route(false, true)
					for k: int in Homeward.planets().size():
						if str(r.get("text", "")) == TranslationServer.translate("Fly to %s") % Homeward.planet_name(k):
							to = k
					if to == _planet:
						to = -1
					if _legs.size() >= 10:
						_fail("more than 10 legs")
						to = -1
				elif _leg < _route.size():
					to = _route[_leg]
					_leg += 1
				if to < 0:
					print("[o070] Mk VII here (at home site %s): '%s' / at the yard: '%s'" % [Homeward.at_home_site(w), Homeward.drive_blocker(Homeward.at_home_site(w)), Homeward.drive_blocker(true)])
					print("[o070] legs %s" % [_legs])
					_end()
					return
				var why := SystemMap.launch_blocker(w, to)
				if why != "":
					_fail("%s -> %s blocked: %s" % [Homeward.planet_name(_planet), Homeward.planet_name(to), why])
					_end()
					return
				print("[o070] launch %s -> %s" % [Homeward.planet_name(_planet), Homeward.planet_name(to)])
				_launch_ms = Time.get_ticks_msec()
				_launch_t = _clock
				_to = to
				_retry_t = 0.0
				HomewardDirector.launch_planet(w, to)
				_phase = "landing"
				_t = 0.0


func _clean_all(w: Node) -> int:
	var sm := OrbitSites.of(w).sm
	var all := sm.all_regions_count()
	var n := 0
	for c: int in sm._region_of:
		if sm.counts_for_pct(c, all) and sm.cells.is_dirty(c):
			sm.cells.set_junk(c, 0.0)
			n += 1
	sm.cells.refresh_all()
	return n


func _state(w: Node, tag: String) -> void:
	var st: Array[String] = []
	for k: int in Homeward.planets().size():
		st.append("%s %.4f/cap %.2f" % [Homeward.planet_def(k).id, Homeward.stored_pct(k), Homeward.cap_for(k)])
	var ob := w.get("objectives") as Objectives
	var card := ""
	if ob and not ob.current().is_empty():
		card = " | ".join(Objectives.texts(ob.current()))
	print("[o070] %s on %s t=%.1f: %s; techs %s; meters %s; HUD %.4f; card '%s'; home_route '%s'; next_unfinished %d" % [tag, Homeward.planet_name(_planet), _clock, ", ".join(st),
		Homeward.techs(), StoryArc.meter_text(), Homeward.hud_fraction(false), card, Objectives.home_route(false, true).get("text", ""), StoryArc.next_unfinished()])


func _fail(s: String) -> void:
	_fails.append(s)
	print("[o070] FAIL " + s)


func _end() -> void:
	print("[o070] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
	get_tree().quit(0 if _fails.is_empty() else 1)


func _idle_here(w: Node) -> bool:
	return w != null and Homeward.current_planet() == _planet and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not SaveManager.in_flight()
