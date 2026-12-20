extends Node
## C266-C270 driver (Claude 2, block "Rime recovery"). Loaded by probe.gd after boot.
## Drives Lumi with real input-map events through WalkOpening's walker (W/A/S/D in the camera
## frame, E, Tab, pointer clicks on the bench rows). Prints [c266] lines; exits 0 on PASS.
##
## --c266=walk     C266: from the first Rime landing, walk to the workbench, open it, buy one thing
##                 the starter kit pays for, walk to the home Bot Bay and open it, scoop a load and
##                 empty it at the bin. Game seconds, walked metres and wall ms per leg.
## --c266=explore  print arrival state only (positions, wallet, crew, card) and quit.

const TAG := "[c266]"
const WO := preload("res://tools/walk_opening.gd")
const ThermalControl := preload("res://systems/thermal_control.gd")

var _fails: Array[String] = []
var _walked := 0.0
var _last := Vector3.INF
var _p: Node3D
var _t0_wall := 0
var _legs: Array[String] = []


func _ready() -> void:
	_t0_wall = Time.get_ticks_msec()
	_run()


func _physics_process(_d: float) -> void:
	if _p == null or not is_instance_valid(_p):
		return
	var at := _p.global_position
	if _last != Vector3.INF:
		var step := at.distance_to(_last)
		if step < 5.0:  # a teleport (load, flight) is not walking
			_walked += step
	_last = at


func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null or s.get("building") != false:
		return null
	if s.get("orbit") == null or s.get("patch") == null or s.get("objectives") == null:
		return null
	return s


func _run() -> void:
	var t := 0.0
	var w: Node = null
	while w == null:
		await get_tree().create_timer(0.5, true, false, true).timeout
		t += 0.5
		w = _world()
		if t > 900.0:
			_check(false, "no world after 900 s")
			_finish()
			return
	WO._tree = get_tree()
	WO._full = true
	WO._ts = maxf(Engine.time_scale, 1.0)
	EventBus.toast.connect(func(s: String, _k: String) -> void: WO._toasts.append(s))
	var bound: bool = await WO._bind(w.get("orbit"))
	_check(bound, "bound the walker to the live world")
	if not bound:
		_finish()
		return
	await WO._wait(func() -> bool: return WO._input_on() and WO._ob.revealed, 180.0)
	_p = WO._p
	# A rocket arrival (--orbit-arrive or a real flight) keeps Lumi in the inbound ship until the
	# hop lands: count the landing from the first frame with input on, the hop down and the
	# thermostat configured (the first controllable moment on the ground).
	var hop: Variant = w.get_node_or_null("HubHop")
	var g_in := WO._gt()
	await WO._wait(func() -> bool: return (hop == null or not bool(hop.get("flying"))) and WO._input_on() \
		and str(WO._p.get("thermal").get("module")) != "" and not bool(w.get("launching")), 180.0)
	print("%s inbound hop: %.1f gs after input came on (hop %s)" % [TAG, WO._gt() - g_in, "present" if hop else "none"])
	await WO._secs(1.0)
	_last = Vector3.INF
	_walked = 0.0
	var ready_wall := Time.get_ticks_msec() - _t0_wall
	_check(WO._input_on() and WO._ob.revealed, "controls on and the card revealed (%d ms wall after boot)" % ready_wall)
	_arrival_report(w)
	var mode := DevHooks.get_s("c266", "explore")
	if mode == "walk":
		await _walk_case(w)
	elif mode == "auto":
		await _auto_case(w)
	elif mode == "tide":
		await _tide_case(w)
	_finish()


func _finish() -> void:
	if WO._p != null:
		WO._release_all()
	print("%s legs: %s" % [TAG, " | ".join(_legs)])
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() and WO._fails.is_empty() else "FAIL: " + "; ".join(_fails + WO._fails)])
	get_tree().quit(0 if _fails.is_empty() and WO._fails.is_empty() else 1)


func _money() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _arrival_report(w: Node) -> void:
	var so: Node = w.get("orbit")
	var sm: SiteManager = OrbitSites.of(w).sm
	var p := WO._p
	var ob := WO._ob
	print("%s planet=%s current=%d engine=%s ts=%.1f physics_tps=%d" % [TAG, sm.planet_id, Homeward.current_planet(),
		Engine.get_version_info().string, Engine.time_scale, Engine.physics_ticks_per_second])
	print("%s wallet money=%.0f parts=%.0f heater=%d kit=%s" % [TAG, _money(), _parts(), GameState.level_of("heater"),
		str(Homeward.arrival_kit(Homeward.current_planet()))])
	var fleet: Node = w.get("fleet")
	print("%s crew total=%s bench_ok=%s hub_level=%s" % [TAG, str(fleet.call("robot_total")) if fleet else "-", Camp.bench_ok(),
		str((w.get("hub") as Hub).level) if w.get("hub") else "-"])
	print("%s card id=%s text=%s" % [TAG, str(ob.current().get("id")), WO._card()])
	var at: Vector3 = p.global_position
	var bench: Vector3 = w.call("bench_pos")
	var bay := BotBay.of(w)
	var binp: Variant = Objectives.bin_point(w)
	var home: Vector3 = (so.globe.sites[0]["transform"] as Transform3D).origin
	print("%s lumi->home %.1f m, ->bench %.1f m, ->bay %s, ->bin %s" % [TAG, WO._flat(home - at).length(), WO._flat(bench - at).length(),
		"%.1f m" % WO._flat(bay.stand_point() - at).length() if bay else "none",
		"%.1f m" % WO._flat((binp as Vector3) - at).length() if binp is Vector3 else "none"])
	var th: Variant = p.get("thermal")
	if th != null:
		print("%s thermal module=%s load=%.3f sheltered=%s" % [TAG, str(th.get("module")), float(th.get("load_fraction")),
			str(ThermalControl.near_station(sm, at))])


## One leg: game seconds, metres walked, wall ms.
func _leg(name: String, g0: float, m0: float, w0: int) -> void:
	var s := "%s %.1f gs %.1f m %d ms" % [name, WO._gt() - g0, _walked - m0, Time.get_ticks_msec() - w0]
	_legs.append(s)
	print("%s leg %s" % [TAG, s])


func _walk_case(w: Node) -> void:
	var g_start := WO._gt()
	# 1. Workbench.
	var g0 := WO._gt()
	var m0 := _walked
	var w0 := Time.get_ticks_msec()
	await WO._open_bench()
	var scr: UpgradesScreen = w.get("upgrades") as UpgradesScreen
	_leg("landing->bench open", g0, m0, w0)
	_check(scr.is_open, "C266 the workbench opens with the starter kit")
	if not scr.is_open:
		return
	var ld := WO._ld()
	var rows: Array = (ld.get("_rows") as Dictionary).keys() if ld else []
	print("%s bench rows on the first tab: %s" % [TAG, str(rows)])
	# 2. Buy the Heater with arrival money (the first purchase the cold world asks for).
	var m_before := _money()
	var p_before := _parts()
	var cost := Economy.cost_for_n("heater", 1).to_float()
	await WO._click_tag("heater")
	await WO._secs(0.5)
	_check(GameState.level_of("heater") == 1, "C266 one click buys Heater I (level %d)" % GameState.level_of("heater"))
	_check(absf((m_before - _money()) - cost) < 0.5 and _parts() == p_before,
		"C266 Heater I charged exactly %.0f money (%.0f -> %.0f) and no Parts" % [cost, m_before, _money()])
	await WO._close_bench()
	# 3. Home Bot Bay: not standing on a first Rime landing (bench tier 1); say why.
	var bay := BotBay.of(w)
	_check(bay != null, "C266 the home Bot Bay spot exists")
	print("%s home bay built=%s visible=%s bench_tier=%d next=%s block='%s' can_buy=%s" % [TAG, BotBay.built(), bay.visible if bay else false,
		BenchTiers.tier(), str(BenchTiers.next_cost()), BenchTiers.block_reason(w), BenchTiers.can_buy(w)])
	# 4. Scoop a load and empty it at the bin (the selling station).
	g0 = WO._gt()
	m0 = _walked
	w0 = Time.get_ticks_msec()
	var dumps0 := int(GameState.stats.get("junk_dumps", 0))
	await WO._scoop_load(0.5, 120.0)
	_leg("bay->half chest", g0, m0, w0)
	g0 = WO._gt()
	m0 = _walked
	w0 = Time.get_ticks_msec()
	await WO._to_bin()
	_leg("chest->bin emptied", g0, m0, w0)
	_check(int(GameState.stats.get("junk_dumps", 0)) > dumps0, "C266 the bin takes the load (dumps %d -> %d)" % [dumps0, int(GameState.stats.get("junk_dumps", 0))])
	print("%s total %.1f gs %.1f m; wallet money=%.0f parts=%.0f" % [TAG, WO._gt() - g_start, _walked, _money(), _parts()])


# --- C267: first meaningful automation without optional purchases ------------------------------

const BOT_TYPES: Array[String] = ["scoopie", "haulbug", "finder", "skimmer", "multibot", "frost_plow"]


func _options(w: Node) -> String:
	var fleet: Fleet = w.get("fleet") as Fleet
	var parts := PackedStringArray()
	parts.append("tier=%d bay_block='%s' bay_buy=%s" % [BenchTiers.tier(), BenchTiers.block_reason(w), BenchTiers.can_buy(w)])
	for t: String in BOT_TYPES:
		parts.append("%s='%s'" % [t, fleet.build_block_reason(t)])
	return " ".join(parts)


func _crew_cashed() -> int:
	var so: Variant = WO._so
	return int(so.crews.crew.cashed) if so and so.crews and so.crews.crew else -1


## Follow the card's marked hex as _depot does in walk_opening_drive.gd (scoop with the real
## input, press a bale when the chest is full), until done() or max game seconds.
func _clean_marked(done: Callable, max_s: float, label: String) -> bool:
	var field := w_field()
	var start := WO._gt()
	var retry := 0
	var last_log := start
	WO._skip.clear()
	while WO._gt() - start < max_s and WO._fails.is_empty():
		if done.call():
			return true
		if WO._gt() - last_log > 30.0:
			last_log = WO._gt()
			print("%s %s %.0f gs: hexes=%d by_lumi=%d money=%.0f crew_cashed=%d" % [TAG, label, WO._gt() - start,
				int(GameState.stats.get("hexes_cleaned", 0)), int(WO._so.cleaned_by_lumi()), _money(), _crew_cashed()])
		if WO._answered or WO._p.compartment.fill >= WO._p.capacity() * 0.9:
			await WO._tap("cube")
			await WO._secs(2.0)
			continue
		var piece := WO._liftable(field, WO._ob.target_hex)
		if piece < 0:
			retry += 1
			WO._skip.clear()
			if retry > 20:
				print("%s %s: no liftable piece at the marker (target %d)" % [TAG, label, WO._ob.target_hex])
				return bool(done.call())
			await WO._secs(1.0)
			continue
		await WO._scoop_piece(field, piece)
	return bool(done.call())


func w_field() -> HexField:
	return WO._w.get("field") as HexField


func _auto_case(w: Node) -> void:
	var idle := DevHooks.has("c266-idle")
	var g0 := WO._gt()
	var w0 := Time.get_ticks_msec()
	var m0 := _money()
	var fleet: Fleet = w.get("fleet") as Fleet
	print("%s C267 %s at landing: %s" % [TAG, "idle" if idle else "active", _options(w)])
	var ready := func() -> bool: return BenchTiers.block_reason(w) == "" and BenchTiers.tier() < 2
	var got := false
	if idle:
		var t := 0.0
		while not ready.call() and WO._gt() - g0 < float(DevHooks.get_f("c266-max", 900.0)):
			await WO._secs(10.0)
			if int(WO._gt() - g0) % 60 < 10:
				print("%s idle %.0f gs: hexes=%d money=%.0f crew_cashed=%d" % [TAG, WO._gt() - g0, int(GameState.stats.get("hexes_cleaned", 0)), _money(), _crew_cashed()])
		got = ready.call()
	else:
		got = await _clean_marked(ready, float(DevHooks.get_f("c266-max", 900.0)), "C267 clean")
	_leg("landing->Bot Bay offered", g0, 0.0, w0)
	_check(got, "C267 the Bot Bay becomes buildable without other purchases (%.1f gs, hexes %d, by Lumi %d, money %.0f -> %.0f, crew sales %d)" % [
		WO._gt() - g0, int(GameState.stats.get("hexes_cleaned", 0)), int(WO._so.cleaned_by_lumi()), m0, _money(), _crew_cashed()])
	print("%s C267 offered: %s" % [TAG, _options(w)])
	if not got:
		return
	# Buy the Bay at the bench (Build tab row "bench_tier"), then open it and read every row.
	var g1 := WO._gt()
	var mm := _walked
	var w1 := Time.get_ticks_msec()
	await WO._open_bench()
	var before := {"cubes": _money(), "parts": _parts()}
	var price := BenchTiers.next_cost()
	await _to_tab(w, "build")
	print("%s C267 bench tab=%s sel=%s" % [TAG, str((w.get("upgrades") as UpgradesScreen).get("_tab")), WO._sel(WO._ld())])
	await WO._click_tag("bot_bay")
	await WO._secs(1.0)
	_check(BenchTiers.tier() == 2 and BotBay.built(), "C267 one click builds the home Bot Bay (tier %d)" % BenchTiers.tier())
	print("%s C267 bay price %s grants %s; wallet %s -> money %.0f parts %.0f" % [TAG, str(price), str(BenchTiers.def(2).get("grants", {})), str(before), _money(), _parts()])
	await WO._close_bench()
	await WO._open_bay()
	var bay := BotBay.of(w)
	_leg("Bay offered->Bay open", g1, mm, w1)
	_check(bay != null and bay.is_open(), "C267 the new home Bot Bay opens")
	var ld := WO._ld()
	if ld:
		print("%s C267 bay rows %s" % [TAG, str((ld.get("_rows") as Dictionary).keys())])
	var hireable: Array[String] = []
	for t: String in BOT_TYPES:
		if fleet.build_block_reason(t) == "":
			hireable.append(t)
	print("%s C267 after the Bay: crew=%d cap=%d level=%d hireable=%s | %s" % [TAG, fleet.robot_total(), fleet.crew_cap(), fleet.base_level(), str(hireable), _options(w)])
	for r: Dictionary in BenchBots.rows(fleet, Callable()):
		if str(r.get("cat")) == "build":
			print("%s C267 bay build row %s state=%s requires='%s'" % [TAG, str(r.get("id")), str(r.get("state")), str(r.get("requires", ""))])
	var hub: Hub = w.get("hub") as Hub
	if hub:
		print("%s C267 next base level %d costs %s, crew cap %d -> %d" % [TAG, hub.level + 1, str(hub.level_def(hub.level + 1).get("cost", {})),
			Fleet.crew_cap_at(hub.level), Fleet.crew_cap_at(hub.level + 1)])
	await WO._close_bay()
	print("%s C267 total %.1f gs, money %.0f -> %.0f, crew sales %d" % [TAG, WO._gt() - g0, m0, _money(), _crew_cashed()])


## Clicks the workbench's tab button `id` with the pointer, as a player does (no-op if already on it).
func _to_tab(w: Node, id: String) -> void:
	var scr: UpgradesScreen = w.get("upgrades") as UpgradesScreen
	if str(scr.get("_tab")) == id:
		return
	var btns: Array = scr.get("_tab_buttons")
	for i: int in mini(UpgradesScreen.TABS.size(), btns.size()):
		if str(UpgradesScreen.TABS[i]["id"]) == id:
			_check((btns[i] as Button).visible, "the %s tab button is shown" % id)
			await WO._click(btns[i] as Control)
			await WO._secs(0.4)
	_check(str(scr.get("_tab")) == id, "the bench is on the %s tab (%s)" % [id, str(scr.get("_tab"))])


# --- C268: Tidewell task, then Rime for one new upgrade, then the same Tidewell task ----------

## Waits for a ready world on planet k (input on, the arrival hop down), binds the walker to it.
func _land(k: int, label: String) -> Node:
	var t0 := Time.get_ticks_msec()
	var w: Node = null
	while Time.get_ticks_msec() - t0 < 900000:
		await get_tree().create_timer(0.5, true, false, true).timeout
		var s := _world()
		if s != null and Homeward.current_planet() == k and s.get("orbit") != null and not bool(s.get("launching")):
			w = s
			break
	if w == null:
		_check(false, "%s: no world on planet %d after 900 s" % [label, k])
		return null
	var bound: bool = await WO._bind(w.get("orbit"))
	_check(bound, "%s: bound the walker" % label)
	await WO._wait(func() -> bool: return WO._input_on() and WO._ob.revealed, 180.0)
	var hop: Variant = w.get_node_or_null("HubHop")
	await WO._wait(func() -> bool: return (hop == null or not bool(hop.get("flying"))) and WO._input_on() and not bool(w.get("launching")), 180.0)
	await WO._secs(1.0)
	_p = WO._p
	_last = Vector3.INF
	print("%s %s landed on %s after %d ms wall; wallet money=%.0f parts=%.0f tread=%d heater=%d" % [TAG, label, Homeward.planet_name(k),
		Time.get_ticks_msec() - t0, _money(), _parts(), GameState.level_of("tread_speed"), GameState.level_of("heater")])
	_arrival_report(w)
	return w


## The C266 task without a purchase: landing -> bench open -> close -> half chest -> bin emptied.
func _task(w: Node, label: String) -> Dictionary:
	var out := {}
	var g0 := WO._gt()
	var m0 := _walked
	var w0 := Time.get_ticks_msec()
	await WO._open_bench()
	out["bench_gs"] = WO._gt() - g0
	out["bench_m"] = _walked - m0
	_leg("%s landing->bench open" % label, g0, m0, w0)
	await WO._close_bench()
	g0 = WO._gt()
	m0 = _walked
	w0 = Time.get_ticks_msec()
	await WO._scoop_load(0.5, 120.0)
	out["scoop_gs"] = WO._gt() - g0
	out["scoop_m"] = _walked - m0
	_leg("%s bench->half chest" % label, g0, m0, w0)
	var dumps0 := int(GameState.stats.get("junk_dumps", 0))
	g0 = WO._gt()
	m0 = _walked
	w0 = Time.get_ticks_msec()
	await WO._to_bin()
	out["bin_gs"] = WO._gt() - g0
	out["bin_m"] = _walked - m0
	_leg("%s chest->bin emptied" % label, g0, m0, w0)
	_check(int(GameState.stats.get("junk_dumps", 0)) > dumps0, "%s the bin takes the load" % label)
	out["move_speed"] = float(WO._p.call("stat", "move_speed"))
	print("%s %s task %s" % [TAG, label, JSON.stringify(out)])
	return out


func _tide_case(w: Node) -> void:
	const TIDE := 2
	const RIME := 3
	var up := DevHooks.get_s("c268-up", "tread_speed")
	_check(Homeward.current_planet() == TIDE, "C268 starts on Tidewell (%d)" % Homeward.current_planet())
	var a: Dictionary = await _task(w, "C268 A Tidewell")
	var tide_money := _money()
	var lv_a := GameState.level_of(up)
	# Forced flight (no Tidewell leave gate on a fresh start): Homeward.travel_to_planet as the rocket calls it.
	print("%s C268 forced flight Tidewell -> Rime (Homeward.travel_to_planet)" % TAG)
	WO._release_all()
	var ok := Homeward.travel_to_planet(RIME, get_tree())
	_check(ok, "C268 travel_to_planet(Rime) accepted")
	w = await _land(RIME, "C268 Rime")
	if w == null:
		return
	await WO._open_bench()
	var m_before := _money()
	var cost := Economy.cost_for_n(up, 1).to_float()
	await WO._click_tag(up)
	await WO._secs(0.5)
	_check(GameState.level_of(up) == lv_a + 1, "C268 one click buys %s %d on Rime (now %d)" % [up, lv_a + 1, GameState.level_of(up)])
	_check(absf((m_before - _money()) - cost) < 0.5, "C268 charged %.0f Ice (%.0f -> %.0f)" % [cost, m_before, _money()])
	await WO._close_bench()
	var rime_money := _money()
	print("%s C268 forced flight Rime -> Tidewell (Homeward.travel_to_planet, the saved Tidewell world)" % TAG)
	WO._release_all()
	ok = Homeward.travel_to_planet(TIDE, get_tree())
	_check(ok, "C268 travel_to_planet(Tidewell) accepted")
	w = await _land(TIDE, "C268 Tidewell return")
	if w == null:
		return
	_check(GameState.level_of(up) == lv_a + 1, "C268 %s %d came back to Tidewell (level %d)" % [up, lv_a + 1, GameState.level_of(up)])
	_check(absf(_money() - tide_money) < 1.0, "C268 Tidewell money unchanged by the Rime purchase (%.0f -> %.0f)" % [tide_money, _money()])
	var b: Dictionary = await _task(w, "C268 B Tidewell")
	var rw := Homeward.world_of(RIME)
	print("%s C268 Rime world record money after return: %s (left with %.0f)" % [TAG, str(CradleMode.worlds()[rw].get("cubes", "?")) if rw >= 0 else "-", rime_money])
	for k: String in a:
		print("%s C268 compare %s: A %.2f B %.2f delta %.2f" % [TAG, k, float(a[k]), float(b[k]), float(b[k]) - float(a[k])])
