extends Node
## X023 probe driver, added after boot (see kit_probe.gd).
## --x023-phase=play: fly to Rime (real launch), check the over-cap arrival kit at the home Bay
##   (rows, buy buttons, orders), upgrade the base, a paid Bay order going one over, Fabricator
##   deliveries, save; fly to Anvil, stay S s, fly back (away pay), save, write the ledger, quit.
## --x023-phase=continue: Continue on the same save; compare the crew with the ledger.

const RIME := 3
const ANVIL := 4
const OUT := "/tmp/x023/"
var _phase := "boot"
var _mode := "play"
var _stay := 130.0
var _t := 0.0
var _planet := -2
var _fails: Array[String] = []
var _ledger_a: Dictionary = {}
var _fab_seen := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--x023-stay="):
			_stay = float(a.trim_prefix("--x023-stay="))
		if a.begins_with("--x023-phase="):
			_mode = a.trim_prefix("--x023-phase=")


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _ready_world(w: Node) -> bool:
	return w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying \
		and not bool(get_tree().root.get_node("SaveManager").call("in_flight"))


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if _ready_world(w) and _t > 1.0 and Homeward.current_planet() != _planet:
				_planet = Homeward.current_planet()
				_t = 0.0
				_phase = "settle"
				print("[x023] ready on %s (phase %s)" % [Homeward.planet_name(_planet), _mode])
			elif _t > 900.0:
				_fail("timed out waiting for a world")
				_end()
		"settle":
			if _t < (_stay if _planet == ANVIL else 8.0):
				return
			_t = 0.0
			if _mode == "continue":
				_continue_check(w)
				_end()
				return
			if _planet == RIME and _ledger_a.is_empty():
				_play_rime(w)
				_ledger_a = _ledger(w)
				_save_json("ledger_leave.json", _ledger_a)
				print("[x023] RIME before leaving: %s" % JSON.stringify(_ledger_a))
				_launch(w, ANVIL)
			elif _planet == RIME:
				var b := _ledger(w)
				print("[x023] RIME after return: %s" % JSON.stringify(b))
				_compare(_ledger_a, b, "return")
				SaveManager.save_game()
				_save_json("ledger_return.json", b)
				_end()
			elif _planet == ANVIL:
				var wi := Homeward.world_of(RIME)
				print("[x023] Rime away_s as Lumi leaves Anvil: %.1f" % (float(CradleMode.worlds()[wi].get("away_s", 0.0)) if wi >= 0 else -1.0))
				_launch(w, RIME)
			else:
				_launch(w, RIME)


func _launch(w: Node, to: int) -> void:
	var why := SystemMap.launch_blocker(w, to)
	if why != "":
		_fail("launch to %s blocked: %s" % [Homeward.planet_name(to), why])
		_end()
		return
	print("[x023] launch %s -> %s" % [Homeward.planet_name(_planet), Homeward.planet_name(to)])
	HomewardDirector.launch_planet(w, to)
	_phase = "landing"
	_t = 0.0


func _fleet(w: Node) -> SphereFleet:
	return w.get("fleet") as SphereFleet


func _planet_cap(fl: SphereFleet) -> int:  # X006's rule: the planet's fleet cap from its globe spec
	var freq := int(GlobeSpec.of(PlanetSteps.planet()).frequency)
	return BotFabricator.cap_for_cells(GlobeSpec.cells_for(freq))


func _bay_state(w: Node, tag: String) -> Dictionary:
	var fl := _fleet(w)
	var out := {"tag": tag, "level": fl.base_level(), "cap": fl.crew_cap(), "here_hub": fl.here_hub(), "hub_cell": fl.crew.hub_cell,
		"clean": fl.crew_size("clean"), "haul": fl.crew_size("haul"), "total": fl.robot_total(), "planet_cap_x006": _planet_cap(fl),
		"counter": BenchBots.counter(fl).replace("\n", " / "), "rows": {}}
	for row: Dictionary in BenchBots.rows(fl, Callable()):
		var id := str(row.get("id", ""))
		if not id.begins_with("build_"):
			continue
		var rid := id.trim_prefix("build_")
		out.rows[rid] = {"state": row.get("state"), "tag": row.get("tag", ""), "why": fl.build_block_reason(rid), "join": fl.join_crew(rid),
			"lv": row.get("lv"), "max": row.get("max"), "action": row.get("action", ""), "slots": str((row.get("table", []) as Array).slice(1, 2))}
	print("[x023] BAY %s: %s" % [tag, JSON.stringify(out)])
	return out


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func _play_rime(w: Node) -> void:
	var fl := _fleet(w)
	var lv := fl.base_level()
	print("[x023] Rime hub level %d, bench tier %d, home Bay built %s, cap %d, money %s" % [lv, BenchTiers.tier(), str(BotBay.built()), fl.crew_cap(), str(_money())])
	var l1 := _bay_state(w, "arrival")
	if l1.clean > l1.cap:
		print("[x023] kit over the crew cap: clean %d > cap %d" % [l1.clean, l1.cap])
	if not BotBay.built():
		BotBay.mark_built(BotBay.HOME)  # the player's first Drill Camp build; marked, not paid
		print("[x023] home Bay marked built (bench tier %d)" % BenchTiers.tier())
	var bay := BotBay.of(w)
	if bay == null:
		_fail("no home BotBay node")
		return
	var m0 := _money()
	for rid: String in ["scoopie", "frost_plow", "haulbug", "multibot"]:
		if Economy.robots.has(rid):
			var ok := fl.start_order(bay, rid)
			print("[x023] L%d order %s: %s" % [lv, rid, str(ok)])
			if ok:
				_fail("an order was taken at the over-cap arrival state: %s" % rid)
				fl.bay_orders().erase(bay.key)
	if _money() != m0:
		_fail("money moved on refused orders: %s -> %s" % [str(m0), str(_money())])
	# Workshop upgrade (real Hub.upgrade, paid from the kit money).
	var mu := _money()
	var hub: Node = w.get("hub")
	var up: bool = hub.call("upgrade") if hub != null else false
	print("[x023] hub upgrade -> %s, level %d, paid %s" % [str(up), fl.base_level(), str(mu - _money())])
	_bay_state(w, "after upgrade")
	# A paid order fills the last slot during assembly, then goes one over (the shipped rule).
	GameState.add_currency("cubes", BigNum.from_float(200000))
	GameState.add_currency("parts", BigNum.from_float(20000))
	var ok_o := fl.start_order(bay, "frost_plow")
	print("[x023] order frost_plow at clean %d/%d: %s" % [fl.crew_size("clean"), fl.crew_cap(), str(ok_o)])
	while fl.join_crew("scoopie") != "":
		var r := fl.build("scoopie", Vector3.ZERO)
		print("[x023] bench hire scoopie -> %s, clean %d/%d" % [r.robot_name if r else "null", fl.crew_size("clean"), fl.crew_cap()])
		if r == null:
			break
	fl.advance_orders(61.0)
	var role := fl.release_role(bay, "frost_plow")
	var mr := _money()
	var rel := fl.release_order(bay, "frost_plow")
	print("[x023] release frost_plow: role '%s', ok %s, clean now %d/%d, refund %s" % [role, str(rel), fl.crew_size("clean"), fl.crew_cap(), str(_money() - mr)])
	_bay_state(w, "after paid one-over")
	# A second paid order at the same Bay, other job: haul fills during assembly; the Bay is one over in clean.
	var ok_h := fl.start_order(bay, "haulbug")
	print("[x023] order haulbug at haul %d/%d: %s" % [fl.crew_size("haul"), fl.crew_cap(), str(ok_h)])
	while fl.join_crew("haulbug") != "":
		if fl.build("haulbug", Vector3.ZERO) == null:
			break
	fl.advance_orders(61.0)
	var role_h := fl.release_role(bay, "haulbug")
	var mh := _money()
	var rel_h := fl.release_order(bay, "haulbug")
	print("[x023] release haulbug with clean over: role '%s', ok %s, haul %d/%d, refund %s" % [role_h, str(rel_h), fl.crew_size("haul"), fl.crew_cap(), str(_money() - mh)])
	# Fabricator on Rime (campaign unlock from Tidewell on): build, run the production tick.
	print("[x023] Fabricator unlocked %s, built %s, block '%s'" % [str(BotFabricator.unlocked(w)), str(BotFabricator.built(w)), BotFabricator.block_reason(w)])
	if not BotFabricator.built(w):
		print("[x023] Fabricator build -> %s" % str(BotFabricator.build(w)))
	var fab := BotFabricator.of(w)
	if fab != null:
		fab.set_paused(false)
		var n0 := fl.robot_total()
		for i: int in 12:
			fab.tick(31.0)
		var per := {}
		for u: Dictionary in fl.crew.robots():
			var k := "%d/%s" % [int(u["hub"]), str(u["role"])]
			per[k] = int(per.get(k, 0)) + 1
		print("[x023] Fabricator cap %d, delivered %d (robots %d -> %d), made %s, status '%s', per hub/role %s" % [fab.cap_now(), fl.robot_total() - n0, n0, fl.robot_total(),
			str(BotFabricator.state(fab.planet_id).get("made", {})), fab.status, JSON.stringify(per)])
		fab.set_paused(true)
	_bay_state(w, "after Fabricator")
	SaveManager.save_game()
	print("[x023] saved on Rime")


func _ledger(w: Node) -> Dictionary:
	var fl := _fleet(w)
	var units: Array = []
	for u: Dictionary in fl.crew.robots():
		units.append("%s/%s/t%d/h%d/%s" % [u["name"], u["type"], int(u["tier"]), int(u["hub"]), u["role"]])
	units.sort()
	var dupes := 0
	for i: int in range(1, units.size()):
		if units[i] == units[i - 1]:
			dupes += 1
	return {"ice": _money().x, "parts": _money().y, "robots": units.size(), "dupes": dupes, "units": units,
		"level": fl.base_level(), "cap": fl.crew_cap(), "clean": fl.crew_size("clean"), "haul": fl.crew_size("haul"),
		"remote_cubes": float(GameState.stats.get("remote_cubes", 0.0)), "bay_orders": GameState.flags.get("bay_orders_rime", {})}


func _compare(a: Dictionary, b: Dictionary, tag: String) -> void:
	if a.get("units") != b.get("units"):
		var gone: Array = (a.units as Array).filter(func(x: String) -> bool: return not (b.units as Array).has(x))
		var new_: Array = (b.units as Array).filter(func(x: String) -> bool: return not (a.units as Array).has(x))
		_fail("%s crew changed: %d -> %d; gone %s; new %s" % [tag, a.robots, b.robots, str(gone), str(new_)])
	if int(b.get("dupes", 0)) > 0:
		_fail("%s duplicate crew entries: %d" % [tag, b.dupes])
	print("[x023] %s robots %d -> %d, ice %.2f -> %.2f (%+.2f), remote_cubes %+.2f" % [tag, a.robots, b.robots, a.ice, b.ice, b.ice - a.ice, b.remote_cubes - a.remote_cubes])


func _continue_check(w: Node) -> void:
	if Homeward.current_planet() != RIME:
		_fail("Continue landed on %s, not Rime" % Homeward.planet_name(Homeward.current_planet()))
		return
	var f := FileAccess.open(OUT + "ledger_return.json", FileAccess.READ)
	var a: Dictionary = JSON.parse_string(f.get_as_text()) if f else {}
	var b := _ledger(w)
	print("[x023] RIME after Continue: %s" % JSON.stringify(b))
	_compare(a, b, "continue")
	_bay_state(w, "after Continue")


func _save_json(n: String, d: Dictionary) -> void:
	var f := FileAccess.open(OUT + n, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))


func _fail(s: String) -> void:
	_fails.append(s)
	print("[x023] FAIL " + s)


func _end() -> void:
	print("[x023] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
	get_tree().quit(0 if _fails.is_empty() else 1)
