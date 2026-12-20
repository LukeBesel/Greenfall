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
	var pressed := false
	while w == null:
		await get_tree().create_timer(0.5, true, false, true).timeout
		t += 0.5
		# C270 title path: boot to the real title (no --orbit) and press Continue as a player does.
		var sc := get_tree().current_scene
		if DevHooks.has("c270-title") and not pressed and sc != null and sc.has_method("_on_continue") and t > 3.0:
			pressed = true
			var sv: Dictionary = sc.get("_save")
			print("%s C270 title: continue save empty=%s current world=%d planet=%d slot=%d has_save=%s" % [TAG, str(sv.is_empty()),
				CradleMode.current_index(), Homeward.current_planet(), SaveManager.slot, SaveManager.has_save()])
			sc.call("_on_continue")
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
		and (Homeward.current_planet() != 3 or str(WO._p.get("thermal").get("module")) != "") and not bool(w.get("launching")), 180.0)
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
	elif mode == "cold":
		await _cold_case(w)
	elif mode == "depart":
		await _depart_case(w)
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
	var old: Node = WO._w if WO._w != null and is_instance_valid(WO._w) else null
	while Time.get_ticks_msec() - t0 < 900000:
		await get_tree().create_timer(0.5, true, false, true).timeout
		var s := _world()
		if s != null and s != old and is_instance_valid(s) and Homeward.current_planet() == k and s.get("orbit") != null and not bool(s.get("launching")):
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


# --- C269: worst cold route with every optional yard asleep ------------------------------------

## BFS over the walkable hex graph (O064's rule: downhill always, uphill up to 42 deg at hex-centre
## heights, no water). Forward from `src` cells (reverse=false) or backward to them (reverse=true).
## Returns metres along the BFS tree (hop-shortest path length; -1 unreachable).
func _bfs(grid: SphereGrid, h: PackedFloat32Array, water: PackedByteArray, src: PackedInt32Array, reverse: bool) -> PackedFloat32Array:
	var n := grid.cell_count()
	var d := PackedFloat32Array()
	d.resize(n)
	d.fill(-1.0)
	var q := PackedInt32Array()
	q.resize(n)
	var head := 0
	var tail := 0
	for c: int in src:
		if d[c] < 0.0:
			d[c] = 0.0
			q[tail] = c
			tail += 1
	var tmax := tan(deg_to_rad(42.0))
	while head < tail:
		var i := q[head]
		head += 1
		for j: int in grid.neighbors(i):
			if j < 0 or d[j] >= 0.0 or water[j] == 1:
				continue
			var a := j if reverse else i  # the step goes a -> b
			var b := i if reverse else j
			var dm := grid.distance_m(a, b)
			if (h[b] - h[a]) / maxf(dm, 0.01) > tmax:
				continue
			d[j] = d[i] + dm
			q[tail] = j
			tail += 1
	return d


func _pcts(v: Array, label: String) -> String:
	if v.is_empty():
		return "%s n=0" % label
	v.sort()
	return "%s n=%d median %.0f m p95 %.0f m max %.0f m" % [label, v.size(), v[v.size() / 2], v[mini(v.size() - 1, int(v.size() * 0.95))], v[v.size() - 1]]


func _cold_case(w: Node) -> void:
	var so := w.get("orbit") as SliceOrbit
	var sm: SiteManager = OrbitSites.of(w).sm
	var grid: SphereGrid = so.globe.grid
	var terrain: SphereTerrain = so.globe.terrain
	var field: Variant = w.get("field")
	var t0 := Time.get_ticks_msec()
	var n := grid.cell_count()
	var h := PackedFloat32Array()
	h.resize(n)
	var water := PackedByteArray()
	water.resize(n)
	for i: int in n:
		h[i] = terrain.height(grid.centers[i])
		water[i] = 1 if field.is_water(i) else 0
	var woke := 0
	for s: int in sm.sites.size():
		woke += 1 if s < sm.built.size() and sm.built[s] != 0 else 0
	print("%s C269 cells=%d sites=%d built(awake)=%d pct_over=%s leave_pct=%.2f planet%%=%.4f (%s)" % [TAG, n, sm.sites.size(), woke,
		"all_regions" if sm.all_regions_count() else "built_regions", Homeward.leave_pct(3), sm.planet_fraction(), str(sm.live_counts())])
	# Shelter cells: centre within SHELTER_M of a site origin (home only = every optional yard asleep).
	var home := PackedInt32Array()
	var every := PackedInt32Array()
	var shelter_m: float = ThermalControl.SHELTER_M
	for s: int in sm.sites.size():
		var o: Vector3 = (sm.sites[s]["transform"] as Transform3D).origin
		for c: int in grid.cells_within(o.normalized(), shelter_m + 20.0):
			if terrain.ground(grid.centers[c]).distance_to(o) <= shelter_m:
				every.append(c)
				if s == 0:
					home.append(c)
	var out_home := _bfs(grid, h, water, home, false)  # walk from the home shelter
	var back_home := _bfs(grid, h, water, home, true)  # walk back to it
	var back_any := _bfs(grid, h, water, every, true)  # back to the nearest yard if all were awake
	print("%s C269 graph built in %d ms wall (home shelter %d cells, all shelters %d cells)" % [TAG, Time.get_ticks_msec() - t0, home.size(), every.size()])
	# Counted cells (planet %): which are dirty, and how far.
	var st: PackedByteArray = sm.cells.state
	var jk: PackedFloat32Array = sm.cells.junk
	var dirty: Array = []  # [round trip m, cell, region]
	var counted := 0
	var clean_now := 0
	var per_region := {}
	var unreach := 0
	var all_r := sm.all_regions_count()
	var back_h: Array = []
	var back_a: Array = []
	for c: Variant in sm._region_of:
		var ci := int(c)
		if not sm.counts_for_pct(ci, all_r):
			continue
		counted += 1
		var r := int(sm._region_of[c])
		var e: Dictionary = per_region.get(r, {"n": 0, "dirty": 0, "unreach": 0, "far": 0.0})
		e["n"] = int(e["n"]) + 1
		if not (st[ci] == 0 and jk[ci] > SphereCells.CLEAN_LEFT):
			clean_now += 1
		else:
			e["dirty"] = int(e["dirty"]) + 1
			if out_home[ci] < 0.0 or back_home[ci] < 0.0:
				unreach += 1
				e["unreach"] = int(e["unreach"]) + 1
			else:
				var rt := out_home[ci] + back_home[ci]
				dirty.append([rt, ci, r])
				e["far"] = maxf(float(e["far"]), out_home[ci])
				back_h.append(back_home[ci])
				back_a.append(back_any[ci] if back_any[ci] >= 0.0 else back_home[ci])
		per_region[r] = e
	print("%s C269 counted cells %d, clean now %d (%.2f %%), dirty reachable on foot %d, dirty cut off %d" % [TAG, counted, clean_now, 100.0 * clean_now / maxf(1, counted), dirty.size(), unreach])
	var keys := per_region.keys()
	keys.sort()
	for r: Variant in keys:
		var e: Dictionary = per_region[r]
		print("%s C269 region %d: counted %d dirty %d cut-off %d farthest dirty %.0f m from home" % [TAG, int(r), int(e["n"]), int(e["dirty"]), int(e["unreach"]), float(e["far"])])
	print("%s C269 %s" % [TAG, _pcts(back_h, "walk back to shelter, yards asleep (home only):")])
	print("%s C269 %s" % [TAG, _pcts(back_a, "walk back to shelter, all yards awake:")])
	dirty.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var worst_cell := -1
	for gate: float in [0.15, 0.25, 0.35, 0.45]:
		var need := ceili(gate * counted) - clean_now
		if need <= 0:
			print("%s C269 gate %d%%: already met" % [TAG, roundi(gate * 100)])
			continue
		if need > dirty.size():
			print("%s C269 gate %d%%: NOT reachable on foot from home (need %d more, %d reachable dirty)" % [TAG, roundi(gate * 100), need, dirty.size()])
			continue
		var last: Array = dirty[need - 1]
		var regions := {}
		for k: int in need:
			regions[int(dirty[k][2])] = true
		var c := int(last[1])
		print("%s C269 gate %d%%: %d more cells nearest-first; the last is cell %d (region %d), %.0f m out + %.0f m back to the home shelter (%.0f m if every yard were awake); cells from %d regions" % [
			TAG, roundi(gate * 100), need, c, int(last[2]), out_home[c], back_home[c], back_any[c], regions.size()])
		if gate == 0.15:
			worst_cell = c
	if worst_cell < 0 and not dirty.is_empty():
		worst_cell = int(dirty[dirty.size() / 4][1])
	# Live: walk toward the 15 % frontier cell with the real motor; real weather; count thermostat resets.
	if worst_cell < 0 or DevHooks.has("c269-nowalk"):
		return
	var target := terrain.ground(grid.centers[worst_cell])
	var th: Variant = WO._p.get("thermal")
	var g0 := WO._gt()
	var m0 := _walked
	var resets := 0
	var was := false
	var maxload := 0.0
	var exposed_s := 0.0
	var watch := func() -> void:
		pass
	var max_s := float(DevHooks.get_f("c269-walk", 240.0))
	var done := false
	var mon := func() -> void:
		while not done:
			await WO._secs(0.25)
			var r := float(th.get("reset_left")) > 0.0
			if r and not was:
				resets += 1
			was = r
			maxload = maxf(maxload, float(th.get("load_fraction")))
			if not ThermalControl.near_station(sm, WO._p.global_position):
				exposed_s += 0.25
	mon.call()
	var start_d := WO._flat(target - WO._p.global_position).length()
	await WO._walk_to(func() -> Vector3: return target, func() -> bool: return WO._flat(target - WO._p.global_position).length() < 6.0, "the 15% frontier", 3.0, max_s)
	done = true
	var left := WO._flat(target - WO._p.global_position).length()
	print("%s C269 live walk toward cell %d: %.1f gs, %.0f m walked, straight-line %.0f -> %.0f m, %.2f m/s, exposed %.0f s, thermostat resets %d, max load %.2f, heater %d" % [TAG,
		worst_cell, WO._gt() - g0, _walked - m0, start_d, left, (_walked - m0) / maxf(0.1, WO._gt() - g0), exposed_s, resets, maxload, GameState.level_of("heater")])
	WO._fails.clear()  # a long walk may end on max_s: that is a measurement, not a failure


# --- C270: departure at the 45 % fixture, launch interrupted by reload -------------------------
## Process 1 (--fresh, Rime): fixture leave.pct 0.45 in memory, gate probed at 0.4499 / 0.45, then
## a real launch (HomewardDirector.launch_planet -> OrbitSites.launch_planet) cut by a window
## close + quit at --c270-cut=ascent (hop climbing, before travel_to_planet) or arrival (Anvil world
## made, arrival hop flying) or none. Process 2/3 (no --fresh, same save dir): --c270-phase=resume
## prints the ledger, relaunches if still on Rime, and lands on Anvil.

const RIME_K := 3
const ANVIL_K := 4
const LEDGER := "user://c270_ledger.json"


static func _fixture45() -> void:
	var lv: Dictionary = (Homeward.planet_def(RIME_K)["leave"] as Dictionary)
	lv["pct"] = 0.45  # in memory only: the isolated 45 % fixture (pinned default 0.15)


func _ledger270(w: Node) -> Dictionary:
	var fl: Fleet = w.get("fleet") as Fleet if w else null
	var ws: Array = []
	for x: Dictionary in CradleMode.worlds():
		ws.append("%s/slot%d" % [str(x.get("planet", x.get("index", "?"))), int(x.get("slot", -1))])
	return {"planet": Homeward.current_planet(), "money": snappedf(_money(), 0.01), "parts": snappedf(_parts(), 0.01),
		"pct": (Homeward.state()["pct"] as Dictionary).duplicate(), "drive": Homeward.drive(), "worlds": ws,
		"crew": fl.robot_total() if fl else -1, "flights": int(GameState.stats.get("planet_flights", 0)),
		"kit_receipt": GameState.flags.has("arrival_crew_levels"), "late_robots": str(GameState.flags.get("late_start_robots", [])),
		"campaign_parts": str(CradleMode.profile.get(CradleMode.CampaignParts.KEY, {}))}


func _gate_probe(w: Node) -> void:
	var st: Dictionary = Homeward.state()["pct"]
	for v: float in [0.15, 0.4499, 0.45]:
		st["rime"] = v
		print("%s C270 fixture pct %.4f: leave_ready=%s departure_blocker='%s' discovered(Anvil)=%s launch_blocker='%s'" % [TAG, v,
			Homeward.leave_ready(RIME_K), Homeward.departure_blocker(RIME_K), Homeward.discovered(ANVIL_K), SystemMap.launch_blocker(w, ANVIL_K)])


func _depart_case(w: Node) -> void:
	var phase := DevHooks.get_s("c270-phase", "start")
	var cut := DevHooks.get_s("c270-cut", "none")
	_fixture45()
	print("%s C270 phase=%s cut=%s fixture leave_pct(Rime)=%.2f" % [TAG, phase, cut, Homeward.leave_pct(RIME_K)])
	var led := _ledger270(w)
	print("%s C270 ledger %s: %s" % [TAG, phase, JSON.stringify(led)])
	if phase == "start":
		_check(Homeward.current_planet() == RIME_K, "C270 starts on Rime")
		# Forced state: the drive a real Rime arrival already has (Rime's nav is 6).
		Homeward.state()["drive"] = maxi(Homeward.drive(), 6)
		# and the pinned 15 % the earlier planets needed for Rime to be found and reached at all
		# (a --planet-start profile has never seen them).
		for k: int in 3:
			var st0: Dictionary = Homeward.state()["pct"]
			st0[str(Homeward.planet_def(k)["id"])] = maxf(float(st0.get(str(Homeward.planet_def(k)["id"]), 0.0)), 0.15)
		_gate_probe(w)
		_check(SystemMap.launch_blocker(w, ANVIL_K) == "", "C270 at 45.00 %% Anvil is open (%s)" % SystemMap.launch_blocker(w, ANVIL_K))
		var f := FileAccess.open(LEDGER, FileAccess.WRITE)
		led = _ledger270(w)
		f.store_string(JSON.stringify(led))
		f.close()
		print("%s C270 ledger A (before launch): %s" % [TAG, JSON.stringify(led)])
		WO._release_all()
		var t0 := WO._gt()
		HomewardDirector.launch_planet(w, ANVIL_K)
		if cut == "ascent":
			await WO._wait(func() -> bool: return bool(w.get("launching")), 10.0)
			await WO._secs(1.5)
			print("%s C270 cut during ascent %.1f gs after launch: launching=%s planet=%d" % [TAG, WO._gt() - t0, str(w.get("launching")), Homeward.current_planet()])
		elif cut == "arrival":
			while Homeward.current_planet() != ANVIL_K and WO._gt() - t0 < 120.0:
				await WO._secs(0.1)
			var s := get_tree().current_scene
			var t1 := WO._gt()
			while WO._gt() - t1 < 60.0:
				await WO._secs(0.1)
				s = get_tree().current_scene
				if s != null and s.get_node_or_null("HubHop") != null and bool(s.get_node("HubHop").get("flying")):
					break
			await WO._secs(0.5)
			print("%s C270 cut during the Anvil arrival hop %.1f gs after launch: planet=%d slot=%d has_save=%s" % [TAG, WO._gt() - t0, Homeward.current_planet(),
				SaveManager.slot, SaveManager.has_save()])
		else:
			var nw: Node = await _land(ANVIL_K, "C270 uncut")
			print("%s C270 ledger C (Anvil, uncut): %s" % [TAG, JSON.stringify(_ledger270(nw))])
			return
		print("%s C270 window close + quit now" % TAG)
		SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		_finish()
		return
	# resume
	var a: Dictionary = {}
	if FileAccess.file_exists(LEDGER):
		a = JSON.parse_string(FileAccess.get_file_as_string(LEDGER))
	print("%s C270 ledger B (after reload) vs A: planet %s -> %d, money %s -> %.2f, parts %s -> %.2f, pct %s -> %s" % [TAG, str(a.get("planet")), Homeward.current_planet(),
		str(a.get("money")), _money(), str(a.get("parts")), _parts(), str(a.get("pct")), str(Homeward.state()["pct"])])
	if Homeward.current_planet() == RIME_K:
		_check(absf(float(a.get("money", 0)) - _money()) < 1.0, "C270 Rime money kept across the cut launch")
		_check(float((Homeward.state()["pct"] as Dictionary).get("rime", 0.0)) >= 0.45 - 1e-9, "C270 the stored 45 %% kept")
		_check(SystemMap.launch_blocker(w, ANVIL_K) == "", "C270 the launch is offered again (%s)" % SystemMap.launch_blocker(w, ANVIL_K))
		WO._release_all()
		HomewardDirector.launch_planet(w, ANVIL_K)
		var nw: Node = await _land(ANVIL_K, "C270 relaunch")
		if nw:
			print("%s C270 ledger C (Anvil after relaunch): %s" % [TAG, JSON.stringify(_ledger270(nw))])
	else:
		print("%s C270 resumed on planet %d: %s" % [TAG, Homeward.current_planet(), JSON.stringify(_ledger270(w))])
		var r := _ledger270(w)
		_check(bool(r["kit_receipt"]), "C270 resumed new planet has its arrival kit receipt")
		_check(float(r["money"]) >= 15000.0 - 1.0, "C270 resumed new planet keeps the kit money (%.0f)" % float(r["money"]))
		_check(float(r["parts"]) >= float(a.get("parts", 0)) - 1.0, "C270 carried parts kept (%.0f -> %.0f)" % [float(a.get("parts", 0)), float(r["parts"])])
		_check(int(r["crew"]) > 0, "C270 resumed new planet has a crew (%d)" % int(r["crew"]))
