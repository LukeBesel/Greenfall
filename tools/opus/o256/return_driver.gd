extends Node
## O256-O260 driver (see return_probe.gd). STAGED, not earned play: the crew write
## (SphereCrew.work_cell, else SphereWork.write_cell) cleans Verdance's counted cells, and a tool is
## put in the hold with Homeward.techs().append while Lumi stands on its planet (the real grant needs
## that planet at 25%, which a short run can't earn). Everything else is the real game: the flights
## (HomewardDirector.launch_planet), the survey (HomewardDirector.record_survey every 3 s), the cap
## (Homeward.cap_for), the restored beat, the cards and the beam.
##   NEVER  no tools, Verdance cleaned to 60 / 68 / 80 / 95 % and to one hex short, then 100 %
##   EACH   Verdance 100 % first, then one trip per tool (drill, pump, heat, beacon), back home each time
##   ONCE   Verdance 100 % first, one trip that brings all four tools, back home once
##   LATE   all four tools first, then Verdance cleaned to one hex short (last-hex guide), then 100 %
## Afterwards (every mode): the final payout is counted, then two more round trips must pay nothing.
## Lines: [o256] ...

const TOOLS := [["deep_drill", 1], ["tide_pump", 2], ["heat_core", 4], ["cryo_beacon", 3]]

var _mode := "NEVER"
var _fails := 0
var _toasts: Array[String] = []
var _restored_toasts := 0
var _tech_toasts := 0
var _left_cell := -1


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o256-mode="):
			_mode = a.trim_prefix("--o256-mode=")
	EventBus.toast.connect(_on_toast)
	_run.call_deferred()


func _on_toast(text: String, _kind: String = "") -> void:
	if text.contains("is restored") or text.contains("Relic:"):
		_restored_toasts += 1
		print("[o256]   toast: " + text.replace("\n", " / "))
	elif text.contains("New tech"):
		_tech_toasts += 1
		print("[o256]   toast: " + text.replace("\n", " / "))


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null and s.get("objectives") != null else null


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _settled() -> bool:
	var w := _world()
	return w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(get_tree().root.get_node("SaveManager").call("in_flight"))


func _fail(msg: String) -> void:
	_fails += 1
	print("[o256] FAIL " + msg)


func _fly(to: int) -> bool:
	if Homeward.current_planet() == to:
		return true
	var w := _world()
	var why := SystemMap.launch_blocker(w, to)
	if why != "":
		_fail("launch to %s blocked: %s" % [Homeward.planet_name(to), why])
		return false
	HomewardDirector.launch_planet(w, to)
	await _wait(3.0)
	var t := 0.0
	while not (_settled() and Homeward.current_planet() == to):
		await _wait(0.5)
		t += 0.5
		if t > 400.0:
			_fail("no landing on %s" % Homeward.planet_name(to))
			return false
	await _wait(5.0)
	var tut: Tutorial = _world().get("tutorial") as Tutorial
	if tut and not tut.done():
		tut.step = Tutorial.STEPS.size()
	return true


func _run() -> void:
	var t := 0.0
	while not _settled():
		await _wait(0.5)
		t += 0.5
		if t > 500.0:
			print("[o256] FAIL no world")
			get_tree().quit(1)
			return
	await _wait(4.0)
	if not await _fly(0):
		get_tree().quit(1)
		return
	var tut: Tutorial = _world().get("tutorial") as Tutorial
	if tut and not tut.done():
		tut.step = Tutorial.STEPS.size()
	_snap("save as loaded")
	# Staged start: no later-planet tool in the hold, Verdance's stored best no higher than that allows.
	Homeward.techs().clear()
	var pct: Dictionary = Homeward.state()["pct"]
	pct["verdance"] = minf(float(pct.get("verdance", 0.0)), Homeward.cap_for(0))
	Homeward.save()
	await _wait(4.0)
	_snap("staged start (no tools)")
	match _mode:
		"NEVER":
			for x: float in [0.60, 0.68, 0.80, 0.95]:
				await _clean_to(x, false)
				await _wait(4.0)
				_snap("never left, live %.0f%%" % (x * 100.0))
			await _clean_to(1.0, true)
			await _wait(4.0)
			_snap("never left, one hex short")
			await _guide("never left, one hex short")
			await _clean_to(1.0, false)
			await _wait(7.0)
			_snap("never left, live 100%")
			if Homeward.stored_pct(0) > Homeward.cap_for(0) + 0.0001:
				_fail("stored %.4f passes the cap %.2f with no tools" % [Homeward.stored_pct(0), Homeward.cap_for(0)])
		"EACH", "ONCE":
			await _clean_to(1.0, false)
			await _wait(7.0)
			_snap("live 100%, no tools")
			if _mode == "EACH":
				for tl: Array in TOOLS:
					if not await _fly(int(tl[1])):
						break
					_grant([str(tl[0])])
					await _wait(4.0)
					if not await _fly(0):
						break
					await _wait(7.0)
					_snap("back home with %s" % str(tl[0]))
			else:
				if await _fly(4):
					_grant(TOOLS.map(func(tl: Array) -> String: return str(tl[0])))
					await _wait(4.0)
					if await _fly(0):
						await _wait(7.0)
						_snap("back home once with all four tools")
		"LATE":
			if await _fly(4):
				_grant(TOOLS.map(func(tl: Array) -> String: return str(tl[0])))
				await _wait(4.0)
				if await _fly(0):
					await _wait(7.0)
					_snap("all tools, before cleaning")
					await _clean_to(0.80, false)
					await _wait(4.0)
					_snap("all tools, live 80%")
					await _clean_to(1.0, true)
					await _wait(4.0)
					_snap("all tools, one hex short")
					await _guide("all tools, one hex short")
					await _clean_to(1.0, false)
					await _wait(7.0)
					_snap("all tools, live 100%")
	await _payout()
	print("[o256] DONE mode=%s fails=%d" % [_mode, _fails])
	get_tree().quit(0 if _fails == 0 else 1)


func _grant(ids: Array) -> void:
	for id: Variant in ids:
		if not Homeward.has_tech(str(id)):
			Homeward.techs().append(str(id))
	Homeward.save()
	print("[o256] staged grant on %s: %s (techs now %s)" % [Homeward.planet_name(Homeward.current_planet()), str(ids), str(Homeward.techs())])


## Cleans counted cells (the survey's rule: SiteManager.counts_for_pct) nearest Lumi first until the
## live counts reach x of the counted cells; `one_short` leaves exactly the farthest dirty one.
func _clean_to(x: float, one_short: bool) -> void:
	var w := _world()
	var os_ := OrbitSites.of(w)
	var sm := os_.sm
	var g: OrbitPlanet = os_.so.globe
	var all_r := sm.all_regions_count()
	var lumi: Vector3 = (w.get("patch") as Node3D).global_position.normalized()
	var dirty: Array[int] = []
	var n := 0
	var ok := 0
	for c: int in sm._region_of.keys():
		if not sm.counts_for_pct(c, all_r):
			continue
		n += 1
		if g.cells.is_dirty(c):
			dirty.append(c)
		else:
			ok += 1
	dirty.sort_custom(func(a: int, b: int) -> bool: return g.grid.centers[a].distance_to(lumi) < g.grid.centers[b].distance_to(lumi))
	var want: int = n - 1 if one_short else mini(n, int(ceil(x * float(n) - 0.0001)))
	var k := 0
	while ok < want and k < dirty.size():
		var crew: SphereCrew = SphereCrew.active
		if crew != null:
			crew.work_cell(dirty[k], 0.0)
		else:
			SphereWork.write_cell(g.cells, g.field, dirty[k], 0.0)
		if not g.cells.is_dirty(dirty[k]):
			ok += 1
		k += 1
	_left_cell = dirty[dirty.size() - 1] if one_short and not dirty.is_empty() else -1
	await _wait(0.5)


func _snap(tag: String) -> void:
	var w := _world()
	var os_ := OrbitSites.of(w)
	var sm := os_.sm
	var pc: Vector2i = sm.planet_counts()
	var all_r := Vector2i.ZERO
	var woken := 0
	for i: int in sm.regions.size():
		var rc: Vector2i = sm.region_counts(i)
		all_r += rc
		if i < sm.built.size() and sm.built[i] != 0:
			woken += 1
	var ob := w.get("objectives") as Objectives
	var card: Dictionary = ob.current()
	var desc := tr(str(card.get("desc", card.get("text", "")))).replace("\n", " / ")
	print("[o256] %s | on %s | HUD %.4f (survey %d/%d over %s, %d of %d bases woken) | all regions %d/%d = %.4f | stored %.4f cap %.2f blocking '%s' | core %.3f | beats green_log %s green_shown %s | relics %d picks %d | cubes %s | card %s '%s' | toasts restored %d tech %d" % [
		tag, Homeward.planet_name(Homeward.current_planet()), Homeward.hud_fraction(false), pc.x, pc.y, "all regions" if sm.all_regions_count() else "woken bases' regions", woken, sm.regions.size(),
		all_r.x, all_r.y, float(all_r.x) / maxf(1.0, float(all_r.y)), Homeward.stored_pct(0), Homeward.cap_for(0), Homeward.blocking_tech(0),
		float(GameState.flags.get("core_charge", 0.0)), str(Homeward.beat_done(Homeward.GREEN_LOG)), str(Homeward.beat_done(Homeward.GREEN_SHOWN)),
		Homeward.relics().size(), Homeward.picks(), str(GameState.get_currency("cubes")), str(card.get("id", "")), desc, _restored_toasts, _tech_toasts])
	var hd: HomewardDirector = HomewardDirector.of(w)
	if hd and (Homeward.restored(0) or not hd._queue.is_empty()):
		var subs := Subtitles.current
		var title: Variant = os_.purpose.title_node() if os_.purpose else null
		print("[o256]   director queue %s busy %s quiet %s renewal_turn %s | title node %s | subtitles busy %s hushed %s film_holds %s" % [str(hd._queue), str(hd._busy), str(hd._quiet()), str(hd._renewal_turn()),
			(str((title as Node).name) + (" visible" if (title as CanvasItem).visible else " hidden")) if title is CanvasItem else str(title),
			str(is_instance_valid(subs) and subs.is_busy()), str(is_instance_valid(subs) and subs.hushed()), str(Subtitles.film_holds_toasts)])


## The last counted hex: what the card and the beam do for 12 s.
func _guide(tag: String) -> void:
	if _left_cell < 0:
		return
	var w := _world()
	var ob := w.get("objectives") as Objectives
	var f := w.get("field") as HexField
	var last := ""
	var tt := 0.0
	var pointed := false
	while tt <= 12.0:
		var lumi: Vector3 = (w.get("patch") as Node3D).global_position
		var hc: Vector3 = f.hex_center(_left_cell)
		var aim: Variant = ob.waypoint_target()
		var at_it: bool = aim is Vector3 and (aim as Vector3).distance_to(hc) < 12.0
		pointed = pointed or at_it
		var card: Dictionary = ob.current()
		var sig := "card %s '%s' | situation '%s' | beam %s | last hex %.0f m away, beam %s it, outlined %s" % [str(card.get("id", "")), tr(str(card.get("desc", ""))).replace("\n", " / "),
			ob.situation.replace("\n", " / "), ("%.0f m" % (aim as Vector3).distance_to(lumi)) if aim is Vector3 else "none", hc.distance_to(lumi), "at" if at_it else "not at", str(ob.target_hex == _left_cell)]
		if sig != last:
			print("[o256]   %s +%.2f s: %s" % [tag, tt, sig])
			last = sig
		await _wait(0.5)
		tt += 0.5
	print("[o256] %s: last hex %s by the beam within 12 s" % [tag, "reached" if pointed else "NEVER pointed at"])


func _payout() -> void:
	var w := _world()
	if Homeward.current_planet() != 0:
		await _fly(0)
	var restored := Homeward.restored(0)
	var r0 := _restored_toasts
	var relics0 := Homeward.relics().size()
	var picks0 := Homeward.picks()
	var cubes0 := GameState.get_currency("cubes").to_float()
	print("[o256] final: Verdance restored %s, stored %.4f, restored toasts %d" % [str(restored), Homeward.stored_pct(0), _restored_toasts])
	if _mode != "NEVER" and not restored:
		_fail("Verdance not restored after all four tools and 100%")
	if _mode == "NEVER" and restored:
		_fail("Verdance restored with no tools")
	if restored:
		for k: int in 6:
			await _wait(10.0)
			_snap("waiting on Verdance for the restored beat, +%d s" % ((k + 1) * 10))
			if Homeward.beat_done(Homeward.GREEN_SHOWN):
				break
	for trip: int in 2:
		if not await _fly(1):
			return
		await _wait(3.0)
		if not await _fly(0):
			return
		await _wait(7.0)
		_snap("payout check, round trip %d" % (trip + 1))
	var dc := GameState.get_currency("cubes").to_float() - cubes0
	print("[o256] after 2 round trips: restored toasts +%d, relics +%d, picks +%d, cubes %+.0f" % [_restored_toasts - r0, Homeward.relics().size() - relics0, Homeward.picks() - picks0, dc])
	if _restored_toasts - r0 > 0 or Homeward.relics().size() != relics0 or Homeward.picks() != picks0:
		_fail("final payout repeated on a later return")
	if w == null:
		return
