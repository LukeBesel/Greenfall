extends Node
## C261 block driver (see probe.gd). Production calls only, except the lines printed as
## "[c261] force": those are the fixture's forced state and are named in the report.

const TIDEWELL := 2
const TAG := "[c261]"

var _mode := "stage"
var _phase := "boot"
var _t := 0.0
var _pct := 0.14
var _spread := "bases"
var _hop_to := -1
var _fails: Array[String] = []
# watch mode
var _watch_t := 0.0
var _last_counts := Vector2i(-1, -1)
var _start_game := -1.0
var _clear_times: Array[float] = []
var _by_lumi := 0
var _quit_pct := 0.0
var _quit_after := 0.0
var _salt0 := 0.0
var _sales := 0
var _bales0 := 0
var _crossed := {}
# actions mode (C264)
var _gate := 0.0  # >0: fixture leave gate for Tidewell (in-memory data override, never saved)
var _steps: Array[float] = [0.15, 0.20, 0.25, 0.30, 0.35]
var _toasts: Array[String] = []
var _backlog := 0  # watch (C263, forced): crew bale records placed round Lumi's yard at the start
var _raw_n := 0  # watch (C263, forced): bale records of Lumi's (restore shape, "raw") placed one per 15 game s
var _raw_cells: Array[int] = []
var _raw_next := 0.0
var _raw_done := 0
var _wake := -1  # watch: pay the production wake of this site at the start (C262)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--c261-mode="):
			_mode = a.get_slice("=", 1)
		elif a.begins_with("--c261-pct="):
			_pct = float(a.get_slice("=", 1))
		elif a.begins_with("--c261-spread="):
			_spread = a.get_slice("=", 1)
		elif a.begins_with("--c261-hop="):
			_hop_to = int(a.get_slice("=", 1))
		elif a.begins_with("--c261-quit-pct="):
			_quit_pct = float(a.get_slice("=", 1))
		elif a.begins_with("--c261-gate="):
			_gate = float(a.get_slice("=", 1))
		elif a.begins_with("--c261-steps="):
			_steps = []
			for x: String in a.get_slice("=", 1).split(","):
				_steps.append(float(x))
		elif a.begins_with("--c261-backlog="):
			_backlog = int(a.get_slice("=", 1))
		elif a.begins_with("--c261-raw="):
			_raw_n = int(a.get_slice("=", 1))
		elif a.begins_with("--c261-wake="):
			_wake = int(a.get_slice("=", 1))
		elif a.begins_with("--c261-quit-after="):
			_quit_after = float(a.get_slice("=", 1))
	print("%s driver mode=%s pct=%.4f spread=%s" % [TAG, _mode, _pct, _spread])


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _ready_world(w: Node) -> bool:
	return w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying \
		and not bool(get_tree().root.get_node("SaveManager").call("in_flight")) and not Loader.active


func _gt() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("%s FAIL %s" % [TAG, msg])


func _finish() -> void:
	print("%s %s (%d fails)" % [TAG, "PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	set_process(false)
	Engine.time_scale = 1.0
	get_tree().quit(0 if _fails.is_empty() else 1)


func _process(delta: float) -> void:
	_t += delta
	if _mode == "watch":
		_watch(delta)
		return
	if _mode == "return":
		_return_tick()
		return
	if _mode == "near":
		if _phase == "boot" and _ready_world(_world()) and _t > 12.0:
			_phase = "done"
			_near(_world())
		return
	if _mode == "actions":
		if _phase == "boot" and _ready_world(_world()) and _t > 8.0:
			_phase = "tracing"
			_actions(_world())
		return
	var w := _world()
	match _phase:
		"boot":
			if _ready_world(w) and _t > 5.0 and Homeward.current_planet() == 0:
				print("%s Verdance up; flying to Tidewell (production first arrival)" % TAG)
				_phase = "flying"
				_t = 0.0
				# As O061: skip Verdance and Ochre. The route flag only gates the first Ochre launch and
				# is not carried; the Baler is the one Lumi tool every campaign buys on Verdance.
				print("%s force: erase verdance_repair_route, travel_upgrades.baler=1" % TAG)
				GameState.flags.erase("verdance_repair_route")
				var tu: Dictionary = CradleMode.profile.get("travel_upgrades", {})
				tu["baler"] = 1
				CradleMode.profile["travel_upgrades"] = tu
				if not Homeward.travel_to_planet(TIDEWELL, get_tree()):
					_fail("travel_to_planet refused")
					_finish()
			elif _t > 900.0:
				_fail("timed out booting")
				_finish()
		"flying":
			if _ready_world(w) and Homeward.current_planet() == TIDEWELL and _t > 3.0:
				_phase = "settle"
				_t = 0.0
			elif _t > 1200.0:
				_fail("timed out flying")
				_finish()
		"settle":
			if _t > 8.0:
				_phase = "staging"
				_stage(w)
		"staging", "hopping":
			pass


func _stage(w: Node) -> void:
	var sites := OrbitSites.of(w)
	var sm: SiteManager = sites.sm
	var hp: HubPurpose = sites.purpose
	var fleet := w.get("fleet") as SphereFleet
	var so: Node = w.get("orbit")
	var planet := sm.planet_id
	print("%s landed on %s, counts %s, crew %d" % [TAG, planet, str(sm.live_counts()), fleet.robot_total()])
	# 1. Money for the forced purchases (production purchase calls, wallet reset afterwards).
	print("%s force: wallet top-up for staged purchases" % TAG)
	GameState.add_currency("cubes", BigNum.from_float(5.0e7))
	GameState.add_currency("parts", BigNum.from_float(5.0e4))
	var hub := w.get("hub") as Hub
	while hub and hub.level < 3:
		if not hub.upgrade():
			_fail("hub.upgrade refused at level %d" % hub.level)
			break
	print("%s base level %d" % [TAG, hub.level if hub else -1])
	# Rocket tier for six bases (the earned route bought these; production upgrade, needs research for Mk+).
	while RocketTiers.hub_limit() < HubPlan.main_total(planet) and RocketTiers.tier() < RocketTiers.max_tier():
		if not RocketTiers.upgrade():
			print("%s force: RocketTiers.upgrade refused (%s); setting the tier flag" % [TAG, RocketTiers.blocker()])
			var nt := RocketTiers.tier() + 1
			GameState.flags["rocket_tier"] = nt
			GameState.stats["rocket_tier"] = nt
	print("%s rocket tier %d (keeps %d bases)" % [TAG, RocketTiers.tier(), RocketTiers.hub_limit()])
	# 2. Crew as tidewell_crew10 (handoff): kit 3 Scoopies + 2 Haul Bugs, a Dredger, 3 Scoopies, 1 Haul Bug.
	for t: String in ["dredger", "scoopie", "scoopie", "scoopie", "haulbug"]:
		var r: Variant = fleet.build(t, Vector3.ZERO)
		if r == null:
			var why := fleet.build_block_reason(t)
			print("%s force: fleet.build(%s) refused (%s); spawn_kit instead" % [TAG, t, why])
			if fleet.spawn_kit(t, "C261-%s" % t).is_empty():
				_fail("could not add %s" % t)
	print("%s crew %d (%s)" % [TAG, fleet.robot_total(), str({"scoopie": fleet.count("scoopie"), "haulbug": fleet.count("haulbug"), "dredger": fleet.count("dredger")})])
	# 3. Every main base woken (free wake = forced; the earned route paid each one).
	var mains: Array = []
	for e: Dictionary in HubPlan.entries(planet):
		var s: int = int(e["site"])
		if HubPlan.is_main(planet, s) and not HubPlan.is_home(planet, s):
			mains.append([int(e.get("order", 99)), s, str(e.get("name", ""))])
	mains.sort()
	print("%s force: free wake of main bases %s" % [TAG, str(mains)])
	for m: Array in mains:
		if not HubPlan.woken(int(m[1])):
			hp.wake(int(m[1]), true)
	print("%s bases %d/%d" % [TAG, HubPlan.restored_main(planet), HubPlan.main_total(planet)])
	if HubPlan.restored_main(planet) != HubPlan.main_total(planet):
		_fail("not every main base awake")
	# 4. Stats the card needs that cleaning does not write.
	GameState.stats["cubes_cashed"] = maxi(3, int(GameState.stats.get("cubes_cashed", 0)))
	for key: String in ["hubs_seen", "hubs_woken"]:
		GameState.stats[key] = maxi(mains.size(), int(GameState.stats.get(key, 0)))
	print("%s force: stats.cubes_cashed>=3, hubs_seen/hubs_woken>=%d (the earned route flew to and woke each)" % [TAG, mains.size()])
	# 5. Clean counted cells to the exact share.
	var counts := sm.live_counts()
	var need: int = ceili(_pct * float(counts.y) - 1e-6)
	var hubs: Array[int] = [0]
	if _spread == "bases":
		for m: Array in mains:
			hubs.append(int(m[1]))
	var queues: Array = []
	for h: int in hubs:
		queues.append(_ring_order(sm, h))
	var cleaned := 0
	var k := 0
	var guard := 0
	var lists := {}
	while sm.planet_counts().x < need and guard < 200000:
		guard += 1
		var q: Array = queues[k % queues.size()]
		k += 1
		if q.is_empty():
			if queues.all(func(x: Array) -> bool: return x.is_empty()):
				break
			continue
		var c: int = q.pop_front()
		if not sm.counts_for_pct(c, sm.all_regions_count()) or not sm.cells.is_dirty(c):
			continue
		cleaned += LifeDev.clean_cells(so, PackedInt32Array([c]), 1)
		lists[hubs[(k - 1) % hubs.size()]] = int(lists.get(hubs[(k - 1) % hubs.size()], 0)) + 1
	counts = sm.planet_counts()
	print("%s force: cleaned %d cells nearest-first round hubs %s (%s); survey %d/%d = %.4f (need %d)" % [
		TAG, cleaned, str(hubs), str(lists), counts.x, counts.y, float(counts.x) / maxf(1.0, counts.y), need])
	# 6. Hop to the last main yard (production hop), like the earned save at Bell Moorings.
	var dest: int = _hop_to if _hop_to >= 0 else (int(mains[-1][1]) if not mains.is_empty() else 0)
	_phase = "hopping"
	if dest != sites.rocket_site():
		print("%s hopping to site %d" % [TAG, dest])
		var ok: bool = await sites.hop_to(dest)
		if not ok:
			_fail("hop to %d refused" % dest)
	await get_tree().create_timer(6.0).timeout
	# 7. Wallet as the earned tidewell_6_restarted save (handoff): 43,386 Salt, 12,013 Parts.
	print("%s force: wallet set to 43386 Salt, 12013 Parts (handoff tidewell_6_restarted)" % TAG)
	_set_wallet("cubes", 43386.0)
	_set_wallet("parts", 12013.0)
	var ob: Variant = w.get("objectives")
	var cur: Dictionary = {}
	for i: int in 90:  # the card advances one step at a time (Objectives NEXT_DELAY_S)
		await get_tree().create_timer(1.0).timeout
		cur = ob.call("current") if ob else {}
		if str(cur.get("id", "")) == "tw_pct25" or not (_pct >= 0.14 and _pct < 0.15):
			break
	_set_wallet("cubes", 43386.0)
	counts = sm.planet_counts()
	print("%s checkpoint: site %d, rocket_site %d, card %s, survey %d/%d=%.4f, crew %d, Salt %.0f, Parts %.0f, game %.1f min" % [
		TAG, hp.site, sites.rocket_site(), str(cur.get("id", "")), counts.x, counts.y, float(counts.x) / maxf(1.0, counts.y),
		fleet.robot_total(), GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float(), _gt() / 60.0])
	if str(cur.get("id", "")) != "tw_pct25" and _pct >= 0.14 and _pct < 0.15:
		print("%s NOTE card is %s, not tw_pct25" % [TAG, str(cur.get("id", ""))])
	if not SaveManager.save_game():
		_fail("save refused")
	SaveManager.finish_write()
	await get_tree().create_timer(2.0).timeout
	_finish()


func _set_wallet(id: String, v: float) -> void:
	var have := GameState.get_currency(id).to_float()
	if have > v:
		GameState.spend(id, BigNum.from_float(have - v))
	elif have < v:
		GameState.add_currency(id, BigNum.from_float(v - have))


## Hub h's region cells, nearest the site centre first (ring order on the grid).
func _ring_order(sm: SiteManager, h: int) -> Array:
	if h >= sm.regions.size():
		return []
	var reg: PackedInt32Array = sm.regions[h]
	var centre: int = int(sm.sites[h]["cell"])
	var inreg := {}
	for c: int in reg:
		inreg[c] = true
	var out: Array = []
	var seen := {}
	for r: int in range(0, 80):
		var ring: PackedInt32Array = sm.grid.cells_around(centre, r)
		for c: int in ring:
			if inreg.has(c) and not seen.has(c):
				seen[c] = true
				out.append(c)
		if seen.size() >= inreg.size():
			break
	return out


# --- watch mode: an independent ledger beside any driver -------------------------------------------
func _watch(delta: float) -> void:
	var w := _world()
	if not _ready_world(w):
		return
	var sites := OrbitSites.of(w)
	var sm: SiteManager = sites.sm
	if _start_game < 0.0:
		if _t < 3.0:
			return
		_start_game = _gt()
		_salt0 = GameState.get_currency("cubes").to_float()
		_bales0 = int(GameState.stats.get("cubes_made", 0))
		_last_counts = sm.live_counts()
		var crew: SphereCrew = (w.get("fleet") as SphereFleet).crew
		if crew:
			crew.hub_bale_cashed.connect(func(_h: int, v: float) -> void:
				if v > 0.0:
					_sales += 1)
		EventBus.hex_cleaned.connect(_on_clean)
		EventBus.compartment_changed.connect(func(fill: float, cap: float) -> void:
			if cap > 0.0 and fill >= cap - 1e-6 and _full_at < 0.0:
				_full_at = _gt()
			elif fill < cap * 0.5:
				_full_at = -1.0)
		if _wake >= 0:
			var hp: HubPurpose = sites.purpose
			var cost: Dictionary = HubPlan.wake_cost(hp.planet)
			for i: int in sm.sites.size():
				if not HubPlan.woken(i) and i > 0:
					print("%s C262 site %d %s: can_wake %s, supply %s, step %s" % [TAG, i, str(HubPlan.entry(hp.planet, i).get("id", "")),
						str(hp.can_wake(i)), str(hp.needs_supply_upgrade(i)), str(hp.current_step(i))])
			print("%s C262 wake site %d: cost %s, can_wake %s, needs_supply_upgrade %s, afford %s, Salt %.0f Parts %.0f" % [TAG, _wake,
				str(cost), str(hp.can_wake(_wake)), str(hp.needs_supply_upgrade(_wake)), str(GameState.can_afford_all(cost)),
				_salt0, GameState.get_currency("parts").to_float()])
			var ok := hp.wake(_wake)
			print("%s C262 production paid wake(%d) -> %s, bases %d/%d, Salt %.0f" % [TAG, _wake, str(ok),
				HubPlan.restored_main(hp.planet), HubPlan.main_total(hp.planet), GameState.get_currency("cubes").to_float()])
			_salt0 = GameState.get_currency("cubes").to_float()
		if _backlog > 0 or _raw_n > 0:
			_inject_setup(w)
		print("%s watch start: survey %d/%d=%.4f, site %d, game %.1f min" % [TAG, _last_counts.x, _last_counts.y,
			float(_last_counts.x) / maxf(1.0, _last_counts.y), sites.purpose.site, _start_game / 60.0])
	_watch_t += delta
	if _raw_done < _raw_n and _gt() - _start_game >= _raw_next:
		_inject_raw(w)
	_bale_tick(w)
	var c := sm.live_counts()
	if c.x != _last_counts.x:
		for i: int in maxi(0, c.x - _last_counts.x):
			_clear_times.append(_gt() - _start_game)
		_last_counts = c
	var share := float(c.x) / maxf(1.0, float(c.y))
	for p: int in [14, 15, 16, 20, 25, 30, 35]:
		if share >= p / 100.0 - 1e-9 and not _crossed.has(p):
			_crossed[p] = _gt() - _start_game
			print("%s crossed %d%% at +%.1f game s (%d/%d), Salt %+.0f, bales %d, crew sales %d, Rime unlocked %s, leave_ready %s" % [
				TAG, p, _crossed[p], c.x, c.y, GameState.get_currency("cubes").to_float() - _salt0,
				int(GameState.stats.get("cubes_made", 0)) - _bales0, _sales, str(Homeward.unlocked(3)), str(Homeward.leave_ready(2))])
	if _watch_t >= 30.0:
		_watch_t = 0.0
		print("%s +%.0f game s survey %d/%d=%.4f clears %d, Salt %+.0f, bales %d, crew sales %d, site %d" % [
			TAG, _gt() - _start_game, c.x, c.y, share, _clear_times.size(), GameState.get_currency("cubes").to_float() - _salt0,
			int(GameState.stats.get("cubes_made", 0)) - _bales0, _sales, sites.purpose.site])
		var cr: SphereCrew = (w.get("fleet") as SphereFleet).crew
		print("%s backlog %d crew bale records, %d rows done; haulers: %s" % [TAG, cr.bales.size() if cr else -1, _bale_rows.size(), _haulers(w) if (_backlog > 0 or _raw_n > 0) else ""])
	if (_quit_pct > 0.0 and share >= _quit_pct) or (_quit_after > 0.0 and _gt() - _start_game >= _quit_after):
		_summary()
		_finish()


# C263 bale ledger: Lumi's pressed bale (stats.cubes_made) -> adopted record ("raw") -> picked up by
# a hauler (record gone, a unit's carry grows) -> sold (that unit's carry empties at a scale).
var _full_at := -1.0
var _made_seen := -1
var _press_q: Array[Vector2] = []  # press times not yet matched to an adopted record
var _rec := {}  # Lumi bale id -> {press, adopt, full}
var _carry := {}  # unit index -> carry size last tick
var _onboard := {}  # unit index -> Array of bale entries awaiting sale
var _bale_rows: Array = []  # finished: [full->press, press->adopt, adopt->pickup, pickup->sale, total]
var _lost := 0
var _peak_backlog := Vector2i.ZERO
var _bale_dt := 0.0


func _bale_tick(w: Node) -> void:
	_bale_dt += get_process_delta_time()
	if _bale_dt < 0.25:
		return
	_bale_dt = 0.0
	var crew: SphereCrew = (w.get("fleet") as SphereFleet).crew
	if crew == null:
		return
	var now := _gt()
	var made := int(GameState.stats.get("cubes_made", 0))
	if _made_seen < 0:
		_made_seen = made
	while _made_seen < made:
		_made_seen += 1
		_press_q.append(Vector2(now, _full_at))
		_full_at = -1.0
	var ids := {}
	var lumi := 0
	for b: Dictionary in crew.bales:
		var id := int(b["id"])
		ids[id] = true
		if b.has("raw"):
			lumi += 1
			if not _rec.has(id):
				while not _press_q.is_empty() and now - _press_q[0].x > 20.0:
					_press_q.pop_front()  # pressed but never left for the haulers (sold by hand)
				var pf: Vector2 = _press_q.pop_front() if not _press_q.is_empty() else Vector2(-1.0, -1.0)
				_rec[id] = {"press": pf.x, "adopt": now, "full": pf.y}
	_peak_backlog = Vector2i(maxi(_peak_backlog.x, crew.bales.size()), maxi(_peak_backlog.y, lumi))
	var grew := []
	for i: int in crew.units.size():
		var n := (crew.units[i]["carry"] as Array).size()
		var was := int(_carry.get(i, 0))
		if n > was:
			grew.append(i)
		if n == 0 and was > 0 and _onboard.has(i):
			for e: Dictionary in _onboard[i]:
				var full: float = e["full"]
				_bale_rows.append([full_gap(full, e["press"]), e["adopt"] - e["press"] if e["press"] >= 0.0 else -1.0,
					e["pick"] - e["adopt"], now - e["pick"], now - (e["press"] if e["press"] >= 0.0 else e["adopt"])])
			_onboard.erase(i)
		_carry[i] = n
	for id: int in _rec.keys():
		if not ids.has(id):
			var e: Dictionary = _rec[id]
			_rec.erase(id)
			e["pick"] = now
			if grew.is_empty():
				_lost += 1  # Lumi took it back, or a conveyor / scale claimed it
				continue
			var u: int = grew[0]
			if not _onboard.has(u):
				_onboard[u] = []
			_onboard[u].append(e)


func _haulers(w: Node) -> String:
	var crew: SphereCrew = (w.get("fleet") as SphereFleet).crew
	var out: Array[String] = []
	for u: Dictionary in crew.units:
		if str(u["role"]) in ["haul", "hauler"] or str(u["type"]) == "haulbug":
			out.append("%s/%s hub %s mode %s bale %s carry %d" % [u["type"], u["role"], str(u["hub"]), str(u["mode"]), str(u.get("bale", -1)), (u["carry"] as Array).size()])
	var roles := {}
	for u: Dictionary in crew.units:
		roles["%s@%s" % [u["type"], str(u["hub"])]] = int(roles.get("%s@%s" % [u["type"], str(u["hub"])], 0)) + 1
	return "%s | units %s" % [", ".join(out), JSON.stringify(roles)]


func _inject_setup(w: Node) -> void:
	var sites := OrbitSites.of(w)
	var sm: SiteManager = sites.sm
	var crew: SphereCrew = (w.get("fleet") as SphereFleet).crew
	var h: int = sites.purpose.site
	if "--c261-at-crew" in OS.get_cmdline_user_args():
		for i: int in sm.sites.size():
			for u: Dictionary in crew.units:
				if str(u["type"]) == "haulbug" and int(sm.sites[i]["cell"]) == int(u["hub"]):
					h = i
	var centre: Vector3 = sm.grid.centers[int(sm.sites[h]["cell"])]
	var land: Array = []
	for c: int in sm.regions[h]:
		if crew.cells.state[c] != 5:
			land.append([centre.distance_to(sm.grid.centers[c]), c])
	land.sort()
	var vals: Array[float] = []
	for b: Dictionary in crew.bales:
		if not b.has("raw"):
			vals.append(float(b["value"]))
	vals.sort()
	var v: float = vals[vals.size() / 2] if not vals.is_empty() else 1000.0
	var units: float = 12.0
	# Ring 8..(8+backlog) nearest land cells hold the crew backlog; the 8 nearest hold Lumi's bales.
	for i: int in mini(8, land.size()):
		_raw_cells.append(int(land[i][1]))
	var placed := 0
	for i: int in range(8, land.size()):
		if placed >= _backlog:
			break
		var c: int = int(land[i][1])
		crew._bale_seq += 1
		crew.bales.append({"id": crew._bale_seq, "cell": c, "dir": sm.grid.centers[c].normalized(), "value": v, "units": units,
			"claimed": "", "info": SphereBales.bale_info(units)})
		placed += 1
	print("%s C263 yard hub cell %d site %d; haulers: %s" % [TAG, int(sm.sites[h]["cell"]), h, _haulers(w)])
	print("%s force: C263 backlog %d crew bale records (value %.0f each) on the nearest land of site %d; bales now %d; %d Lumi bales to come" % [
		TAG, placed, v, h, crew.bales.size(), _raw_n])


func _inject_raw(w: Node) -> void:
	var crew: SphereCrew = (w.get("fleet") as SphereFleet).crew
	var c: int = _raw_cells[_raw_done % maxi(1, _raw_cells.size())]
	crew._bale_seq += 1
	crew.bales.append({"id": crew._bale_seq, "cell": c, "dir": crew.grid.centers[c].normalized(), "value": 1500.0, "units": 12.0,
		"claimed": "", "raw": 1500.0, "info": JunkCube.restored_info({"volume": 12.0, "fill": 1.0})})
	_raw_done += 1
	_raw_next += 15.0
	print("%s force: C263 Lumi bale record %d placed at +%.1f game s (bales %d)" % [TAG, crew._bale_seq, _gt() - _start_game, crew.bales.size()])


func full_gap(full: float, press: float) -> float:
	return press - full if full >= 0.0 and press >= 0.0 else -1.0


func _bale_summary() -> void:
	var cols := ["full->press", "press->adopt", "adopt->pickup", "pickup->sale", "press->sale"]
	for j: int in cols.size():
		var v: Array[float] = []
		for r: Array in _bale_rows:
			if float(r[j]) >= 0.0:
				v.append(float(r[j]))
		v.sort()
		if v.is_empty():
			print("%s bales %s: n=0" % [TAG, cols[j]])
			continue
		print("%s bales %s: n=%d median %.1f p95 %.1f max %.1f game s" % [TAG, cols[j], v.size(), v[v.size() / 2],
			v[mini(v.size() - 1, int(ceil(0.95 * v.size())) - 1)], v[-1]])
	print("%s bales: peak backlog %d crew records (%d of Lumi's), %d of Lumi's left unmatched/taken back, %d still waiting, %d aboard" % [
		TAG, _peak_backlog.x, _peak_backlog.y, _lost, _rec.size(), _onboard.values().reduce(func(a: int, x: Array) -> int: return a + x.size(), 0)])


func _on_clean(_c: int, _at: Vector3, _bonus: BigNum) -> void:
	_by_lumi += 1


var _summarised := false


func _exit_tree() -> void:
	if _mode == "watch" and not _summarised and _start_game >= 0.0:
		_summary()


func _summary() -> void:
	_summarised = true
	var gaps: Array[float] = []
	var prev := 0.0
	for t: float in _clear_times:
		gaps.append(t - prev)
		prev = t
	gaps.sort()
	var longest: float = gaps[-1] if not gaps.is_empty() else 0.0
	var med: float = gaps[gaps.size() / 2] if not gaps.is_empty() else 0.0
	print("%s summary: %d survey clears (%d hex_cleaned events) in %.1f game s, median gap %.1f s, longest %.1f s, crossings %s" % [
		TAG, _clear_times.size(), _by_lumi, _gt() - _start_game, med, longest, str(_crossed)])
	_bale_summary()


# --- actions mode (C264): force the survey up in steps, snapshot what the game offers ----------------
func _actions(w: Node) -> void:
	var sites := OrbitSites.of(w)
	var sm: SiteManager = sites.sm
	var so: Node = w.get("orbit")
	var ob: Variant = w.get("objectives")
	EventBus.toast.connect(func(t: String, k: String) -> void: _toasts.append("%s:%s" % [k, t]))
	if _gate > 0.0:
		print("%s force: fixture gate, Tidewell leave.pct %.2f -> %.2f (in memory only)" % [TAG, Homeward.leave_pct(TIDEWELL), _gate])
		((Homeward.cfg()["planets"] as Array)[TIDEWELL]["leave"] as Dictionary)["pct"] = _gate
	var hubs: Array[int] = []
	for e: Dictionary in HubPlan.entries(sm.planet_id):
		if HubPlan.woken(int(e["site"])) or HubPlan.is_home(sm.planet_id, int(e["site"])):
			hubs.append(int(e["site"]))
	var queues: Array = []
	for h: int in hubs:
		queues.append(_ring_order(sm, h))
	_census(w)
	var prev := _surface(w, ob)
	print("%s surface at %.4f: %s" % [TAG, float(sm.planet_counts().x) / maxf(1.0, sm.planet_counts().y), JSON.stringify(prev)])
	var k := 0
	for target: float in _steps:
		var need: int = ceili(target * float(sm.planet_counts().y) - 1e-6)
		var cleaned := 0
		var guard := 0
		while sm.planet_counts().x < need and guard < 400000:
			guard += 1
			var q: Array = queues[k % queues.size()]
			k += 1
			if q.is_empty():
				if queues.all(func(x: Array) -> bool: return x.is_empty()):
					break
				continue
			var c: int = q.pop_front()
			if not sm.counts_for_pct(c, sm.all_regions_count()) or not sm.cells.is_dirty(c):
				continue
			cleaned += LifeDev.clean_cells(so, PackedInt32Array([c]), 1)
		_toasts.clear()
		for i: int in 40:  # cards advance one step at a time; let goals and toasts settle
			await get_tree().create_timer(1.0).timeout
		var now := _surface(w, ob)
		var cnt := sm.planet_counts()
		print("%s force: cleaned %d cells to %d/%d=%.4f (target %.2f)" % [TAG, cleaned, cnt.x, cnt.y, float(cnt.x) / maxf(1.0, cnt.y), target])
		var diff := {}
		for key: String in now:
			if str(now[key]) != str(prev.get(key)):
				diff[key] = now[key]
		print("%s new at %d%%: %s" % [TAG, roundi(target * 100.0), JSON.stringify(diff)])
		print("%s toasts at %d%%: %s" % [TAG, roundi(target * 100.0), JSON.stringify(_toasts)])
		prev = now
	_finish()


func _surface(w: Node, ob: Variant) -> Dictionary:
	var cur: Dictionary = ob.call("current") if ob else {}
	var gl: Variant = ob.call("goals") if ob else null  # story/goals.gd
	var gdone: Array = []
	var gopen: Array = []
	if gl is Goals:
		for g: Dictionary in (gl as Goals).chain:
			var id := str(g.get("id", ""))
			if (gl as Goals)._done.has(id):
				gdone.append(id)
			else:
				gopen.append(id)
	var nd := Homeward.next_drive()
	return {
		"card": str(cur.get("id", "")), "card_text": str(cur.get("text", "")),
		"leave_ready": Homeward.leave_ready(TIDEWELL), "departure_blocker": Homeward.departure_blocker(TIDEWELL),
		"rime_discovered": Homeward.discovered(3), "rime_unlocked": Homeward.unlocked(3), "rime_flight_blocker": Homeward.flight_blocker(3),
		"anvil_unlocked": Homeward.unlocked(4),
		"next_drive": str(nd.get("name", "")), "drive_blocker": Homeward.drive_blocker(),
		"techs": Homeward.techs(), "cap_ochre": Homeward.cap_for(1), "cap_verdance": Homeward.cap_for(0),
		"stored_pct_tw": snappedf(Homeward.stored_pct(TIDEWELL), 0.0001), "goals_done": gdone, "goals_open": gopen,
		"salt": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
	}


# --- return mode (C265): on Rime, fly straight back to Tidewell, then to Rime again (production
# Homeward.travel_to_planet, the call the rocket makes after its ascent; the launch UI is not driven).
# The phase is kept in a file under user:// because each flight changes scene (the driver survives:
# it is a child of root). Ledger: robots, wallets, kit flags, world records, drive, stored shares.
var _legs: Array[int] = [3, 2, 3]  # from Tidewell: Rime (first), back to Tidewell, Rime again
var _snap: Array = []
var _leg := -1
var _arrive_t := 0.0


func _return_tick() -> void:
	var w := _world()
	if not _ready_world(w) or Loader.active:
		_arrive_t = 0.0
		return
	_arrive_t += get_process_delta_time()
	if _arrive_t < (8.0 if _leg < 0 else 4.0):
		return
	var fleet := w.get("fleet") as SphereFleet
	if fleet == null:
		return
	if _leg >= 0 and Homeward.current_planet() != _legs[_leg]:
		return
	var s := {
		"leg": _leg, "planet": Homeward.current_planet(), "robots": fleet.robot_total(),
		"kit_flag": GameState.flags.has("arrival_crew_levels"), "late_start": (GameState.flags.get("late_start_robots", []) as Array).size(),
		"wallet_cubes": GameState.get_currency("cubes").to_float(), "wallet_parts": GameState.get_currency("parts").to_float(),
		"worlds": CradleMode.worlds().size(), "drive": Homeward.drive(), "pct": (Homeward.state()["pct"] as Dictionary).duplicate(),
		"flights": int(GameState.stats.get("planet_flights", 0)), "survey": OrbitSites.of(w).sm.planet_counts(),
		"game_min": snappedf(_gt() / 60.0, 0.01), "slot": SaveManager.slot,
	}
	_snap.append(s)
	print("%s return snapshot %s" % [TAG, JSON.stringify(s)])
	_leg += 1
	_arrive_t = -1000.0
	if _leg >= _legs.size():
		_return_verdict()
		_finish()
		return
	print("%s flying to %s right after arrival (travel_to_planet)" % [TAG, Homeward.planet_name(_legs[_leg])])
	if not Homeward.travel_to_planet(_legs[_leg], get_tree()):
		_fail("travel_to_planet(%d) refused" % _legs[_leg])
		_finish()
		return
	_arrive_t = 0.0


func _return_verdict() -> void:
	# _snap[0] Tidewell (start), [1] Rime (first arrival), [2] Tidewell (back), [3] Rime (again)
	var t0: Dictionary = _snap[0]
	var r0: Dictionary = _snap[1]
	var t1: Dictionary = _snap[2]
	var r2: Dictionary = _snap[3]
	if int(r0["worlds"]) != int(t0["worlds"]) + 1:
		_fail("first Rime arrival did not add exactly one world record (%d -> %d)" % [t0["worlds"], r0["worlds"]])
	if int(r2["robots"]) != int(r0["robots"]):
		_fail("Rime robots %d -> %d after the round trip" % [r0["robots"], r2["robots"]])
	if int(t1["robots"]) != int(t0["robots"]):
		_fail("Tidewell robots %d -> %d after the round trip" % [t0["robots"], t1["robots"]])
	if int(r2["late_start"]) != int(r0["late_start"]):
		_fail("Rime kit crew list %d -> %d" % [r0["late_start"], r2["late_start"]])
	if int(r2["worlds"]) != int(r0["worlds"]) or int(t1["worlds"]) != int(r0["worlds"]):
		_fail("world records changed %d/%d/%d" % [r0["worlds"], t1["worlds"], r2["worlds"]])
	if int(r2["drive"]) != int(r0["drive"]):
		_fail("drive tier changed")
	if float(r2["wallet_cubes"]) >= float(r0["wallet_cubes"]) + 10000.0 - 1.0:
		_fail("Rime wallet rose by at least the kit (%.0f -> %.0f)" % [r0["wallet_cubes"], r2["wallet_cubes"]])
	if not bool(t1["kit_flag"]) or not bool(r2["kit_flag"]):
		print("%s NOTE kit receipt flag missing on a revisit (tidewell %s, rime %s)" % [TAG, t1["kit_flag"], r2["kit_flag"]])
	for pid: String in t0["pct"]:
		if float((t1["pct"] as Dictionary).get(pid, 0.0)) < float(t0["pct"][pid]) - 1e-9:
			_fail("stored share of %s dropped" % pid)
	if Vector2i(t1["survey"]).x < Vector2i(t0["survey"]).x:
		_fail("Tidewell survey dropped %s -> %s" % [str(t0["survey"]), str(t1["survey"])])
	print("%s round trip: Tidewell robots %d->%d wallet %.0f->%.0f survey %s->%s; Rime robots %d->%d wallet %.0f->%.0f (kit at first arrival %+.0f) survey %s->%s; flights %d" % [
		TAG, t0["robots"], t1["robots"], t0["wallet_cubes"], t1["wallet_cubes"], str(t0["survey"]), str(t1["survey"]),
		r0["robots"], r2["robots"], r0["wallet_cubes"], r2["wallet_cubes"], float(r0["wallet_cubes"]) - float(t0["wallet_cubes"]),
		str(r0["survey"]), str(r2["survey"]), r2["flights"]])


## Per base: counted cells, dirty, dirty land Lumi can reach on foot (not water, not locked, not
## under buildings), dirty water, and the nearest dirty counted land cell from the yard centre.
func _census(w: Node) -> void:
	var sm: SiteManager = OrbitSites.of(w).sm
	var f := w.get("field") as SphereField
	var all := sm.all_regions_count()
	var tot := Vector4i.ZERO
	for i: int in sm.regions.size():
		var counted := 0
		var dirty := 0
		var land := 0
		var water := 0
		var near := INF
		var centre: Vector3 = sm.grid.centers[int(sm.sites[i]["cell"])]
		for c: int in sm.regions[i]:
			if not sm.counts_for_pct(c, all):
				continue
			counted += 1
			if not sm.cells.is_dirty(c):
				continue
			dirty += 1
			if f.is_water(c):
				water += 1
			elif not f.locked.has(c) and f.hex_hub[c] == 0:
				land += 1
				near = minf(near, centre.distance_to(sm.grid.centers[c]))
		tot += Vector4i(counted, dirty, land, water)
		print("%s census site %d %s woken %s: counted %d, dirty %d (land %d, water %d), nearest dirty land %.0f" % [
			TAG, i, sm.site_name(i) if sm.has_method("site_name") else "", str(HubPlan.woken(i) or i == 0), counted, dirty, land, water, near])
	print("%s census total: counted %d, dirty %d, dirty land %d, dirty water %d" % [TAG, tot.x, tot.y, tot.z, tot.w])


## C261 reduction: what the card's hex picker (Objectives._pick_hex: 2 rings, then 6 rings round
## Lumi) can see, against the dirty counted cells of the yard farther out.
func _near(w: Node) -> void:
	var f := w.get("field") as SphereField
	var p: Node3D = w.get("patch")
	var ob: Variant = w.get("objectives")
	var sites := OrbitSites.of(w)
	var sm: SiteManager = sites.sm
	var at: Vector3 = p.global_position
	var all := sm.all_regions_count()
	var yard := {}
	for c: int in sm.regions[sites.purpose.site]:
		yard[c] = true
	var mz: Variant = f.get("materialized")
	for ring: int in [2, 6, 8, 10, 12, 16]:
		var n := 0
		var dirty := 0
		var ok := 0
		var unlaid := 0
		for hid: int in f.hexes_near(at, ring):
			n += 1
			if yard.has(hid) and sm.counts_for_pct(hid, all) and not f.is_clean(hid) and not f.is_water(hid) and f.hex_hub[hid] == 0 and not f.locked.has(hid):
				dirty += 1
				if mz is PackedByteArray and (mz as PackedByteArray)[hid] == 0:
					unlaid += 1
				if ob and bool(ob.call("_hex_ok", hid)):
					ok += 1
		print("%s near ring %d: %d hexes, %d dirty counted yard land (%d not laid), %d pass _hex_ok" % [TAG, ring, n, dirty, unlaid, ok])
	var cur: Dictionary = ob.call("current") if ob else {}
	print("%s near: hex_size %.2f, card %s, target_hex %d, _pick_hex -> %d, step_target %s" % [TAG, f.hex_size, str(cur.get("id", "")),
		int(ob.get("target_hex")), int(ob.call("_pick_hex")), JSON.stringify(ob.call("step_target", cur))])
	_finish()
