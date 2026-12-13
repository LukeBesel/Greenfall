extends Node
## [VD39, issue #98] Planet 1 (Verdance) only. Probe, no production change.
## save mode: stages the home yard (bench, Bot Bays at home and at sites 1 and 2, those two hubs
## woken, Scoopie/Haul Bug research) and sets the wallet so that the Bay's Scoopie hire is short by
## exactly what the three sales pay. Then, inside ONE call (one frame, one 10 Hz income tick):
##   - a personal sale: GameState.add_currency("cubes", P) + stat cubes_cashed, the credit the
##     depot gives Lumi's own bale (SIMULATED: no bale body goes through the scale),
##   - two remote deliveries: SphereCrew.cash(C, hub) for site 1 and site 2 (the real crew sale
##     path a Haul Bug uses at a far yard; no Haul Bug drove there: SIMULATED call).
## It records the state ("live"), saves, records again ("saved"), writes vd39_expect.json and quits.
## load mode: Continue on that save; records at the first playable frame ("loaded") and 3 s later
## ("loaded+3s") and compares with vd39_expect.json. Methods are called by name so the same file
## runs on c11b84d9 and on 56b6e46e.

const TAG := "[vd39]"
const P := 23.0
const C1 := 41.0
const C2 := 17.0
var mode := "save"
var so: Node
var w: Node
var crew
var fleet
var gt := 0.0
var fails: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--vd39="):
			mode = a.get_slice("=", 1)
	_run.call_deferred()


func _process(delta: float) -> void:
	gt += delta


func say(s: String) -> void:
	print("%s %s t=%.2f %s" % [TAG, mode, gt, s])


func _find_so() -> Node:
	var sc: Node = get_tree().current_scene
	if sc == null:
		return null
	if sc is SliceOrbit:
		return sc
	for n: Node in sc.find_children("*", "SliceOrbit", true, false):
		return n
	return null


func _wait(cond: Callable, max_s: float) -> bool:
	var t0 := gt
	while gt - t0 < max_s:
		if cond.call():
			return true
		await get_tree().process_frame
	return bool(cond.call())


func _expect_path() -> String:
	return SaveManager.save_dir().path_join("vd39_expect.json")


func _run() -> void:
	var wall := Time.get_ticks_msec()
	while so == null and Time.get_ticks_msec() - wall < 300000:
		await get_tree().process_frame
		so = _find_so()
	if so == null:
		return _end("no SliceOrbit")
	await _wait(func() -> bool: return so.get("w") != null and not bool(so.get("w").get("building")) and not Loader.active, 600.0)
	w = so.get("w")
	crew = so.get("crews").get("crew") if so.get("crews") != null else null
	fleet = w.get("fleet")
	if crew == null or fleet == null:
		return _end("no crew / fleet")
	say("revision: crew-sale history %s, time scale %.1f" % ["present" if GameState.has_method("add_crew_sale") else "absent (snapshot)", Engine.time_scale])
	if mode == "save":
		await _save_mode()
	else:
		await _load_mode()


func _hubs() -> Array[int]:
	var sites: Array = so.get("globe").get("sites")
	return [int(crew.hub_cell), int(sites[1].cell), int(sites[2].cell)]


func _save_mode() -> void:
	await _wait(func() -> bool: return false, 2.0)
	YardBuilds.state()["bench"] = true
	BotBay.mark_built(BotBay.HOME)
	for s: int in [1, 2]:
		BotBay.mark_built(str(s))
		HubPlan.wake("verdance", s)
	Research.grant("salvage_logic")
	Research.unlock_story("haul_rig")
	var mult := Hub.trade_mult()
	var expect_gain := P + (C1 + C2) * mult
	var price: float = fleet.build_cost("scoopie").to_float()
	var parts_p: float = fleet.build_parts("scoopie").to_float()
	say("SIMULATED staging: bench, Bot Bays home+1+2, hubs 1,2 woken, haul research; trade_mult %.4f; Scoopie hire %.2f cubes + %.0f parts" % [mult, price, parts_p])
	# Let the hub-wake gifts land in an earlier income tick than the sales.
	await _wait(func() -> bool: return false, 1.5)
	_set_cur("cubes", price - expect_gain)
	_set_cur("parts", parts_p + 5.0)
	await get_tree().process_frame
	var before := _record("before")
	_print_rec(before)
	# ---- the tick ----
	var hubs := _hubs()
	var tick0: int = int(GameState.call("_income_tick")) if GameState.has_method("_income_tick") else -1
	GameState.add_currency("cubes", BigNum.from_float(P))
	GameState.inc_stat("cubes_cashed")
	crew.cash(C1, hubs[1])
	crew.cash(C2, hubs[2])
	var tick1: int = int(GameState.call("_income_tick")) if GameState.has_method("_income_tick") else -1
	say("TICK: personal %.2f + remote %.2f @hub %d + %.2f @hub %d (x%.4f) in one call, income tick %d..%d, frame %d" % [P, C1, hubs[1], C2, hubs[2], mult, tick0, tick1, Engine.get_process_frames()])
	var live := _record("live")
	_print_rec(live)
	var gain := float(live.cubes) - float(before.cubes)
	say("wallet gain %.6f, expected %.6f (diff %.9f); hire Scoopie can_afford %s, block '%s'" % [gain, expect_gain, gain - expect_gain, str(live.hire.scoopie.afford), str(live.hire.scoopie.why)])
	if absf(gain - expect_gain) > 1e-6:
		fails.append("wallet gain differs from the three sales")
	if not bool(live.hire.scoopie.afford):
		fails.append("live: hire not affordable after the sales that cover it exactly")
	_check_history(live, before)
	var ok: bool = SaveManager.save_game()
	SaveManager.finish_write()
	var saved := _record("saved")
	saved["disk"] = _disk()
	say("save_game -> %s; disk %s" % [str(ok), JSON.stringify(saved.disk)])
	var f := FileAccess.open(_expect_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"before": before, "live": live, "saved": saved}, "  "))
	f.close()
	_end("" if ok else "save failed")


func _load_mode() -> void:
	var f := FileAccess.open(_expect_path(), FileAccess.READ)
	if f == null:
		return _end("no %s (run --vd39=save first)" % _expect_path())
	var exp: Dictionary = JSON.parse_string(f.get_as_text())
	var saved: Dictionary = exp.saved
	var loaded := _record("loaded")
	_print_rec(loaded)
	_compare(saved, loaded, "loaded")
	await _wait(func() -> bool: return false, 3.0)
	var later := _record("loaded+3s")
	_print_rec(later)
	say("after 3 s: wallet %+.4f, earned %+.4f vs first playable frame (any change is new play income)" % [
		float(later.cubes) - float(loaded.cubes), float(later.earned) - float(loaded.earned)])
	_end("")


func _compare(a: Dictionary, b: Dictionary, label: String) -> void:
	for k: String in ["cubes", "parts", "earned", "produced", "cubes_cashed", "crew_cashed"]:
		var d := float(b.get(k, 0.0)) - float(a.get(k, 0.0))
		say("%s %s: saved %.6f, loaded %.6f (%+.9f) %s" % [label, k, float(a.get(k, 0.0)), float(b.get(k, 0.0)), d, "OK" if absf(d) < 1e-6 else "DIFF"])
		if absf(d) >= 1e-6:
			fails.append("%s %s differs after reload" % [label, k])
	for h: String in (a.hub_log as Dictionary):
		var sa: float = float(a.hub_log[h])
		var sb: float = float((b.hub_log as Dictionary).get(h, -1.0))
		say("%s yard log hub %s cubes: saved %.4f, loaded %.4f %s" % [label, h, sa, sb, "OK" if absf(sa - sb) < 1e-6 else "DIFF"])
		if absf(sa - sb) >= 1e-6:
			fails.append("%s yard log %s differs" % [label, h])
	for k: String in ["income_hist", "crew_hist"]:
		var sa := _hist_sum(a.get(k, []))
		var sb := _hist_sum(b.get(k, []))
		say("%s %s: saved %s (sum %.4f), loaded %s (sum %.4f) %s" % [label, k, str(a.get(k)), sa, str(b.get(k)), sb, "OK" if absf(sa - sb) < 1e-6 else "DIFF"])
		if absf(sa - sb) >= 1e-6:
			fails.append("%s %s lost on reload" % [label, k])
	for k: String in ["income_rate", "crew_rate"]:
		say("%s %s: saved %.4f/s, loaded %.4f/s" % [label, k, float(a.get(k, 0.0)), float(b.get(k, 0.0))])
	for t: String in ["scoopie", "haulbug"]:
		var ha: Dictionary = a.hire[t]
		var hb: Dictionary = b.hire[t]
		say("%s hire %s: saved afford %s '%s' row %s, loaded afford %s '%s' row %s" % [label, t, str(ha.afford), ha.why, str(ha.row), str(hb.afford), hb.why, str(hb.row)])
		if bool(ha.afford) != bool(hb.afford):
			fails.append("%s hire %s affordability changed on reload" % [label, t])


static func _hist_sum(h: Variant) -> float:
	var s := 0.0
	if h is Array:
		for i: int in range(1, (h as Array).size(), 2):
			s += float(h[i])
	return s


func _check_history(live: Dictionary, before: Dictionary) -> void:
	var di := _hist_sum(live.get("income_hist", [])) - _hist_sum(before.get("income_hist", []))
	var dc := _hist_sum(live.get("crew_hist", [])) - _hist_sum(before.get("crew_hist", []))
	var mult := Hub.trade_mult()
	say("history: income +%.4f (expect %.4f), crew +%.4f (expect %.4f); newest income sample %s, crew %s" % [
		di, P + (C1 + C2) * mult, dc, (C1 + C2) * mult if GameState.has_method("add_crew_sale") else 0.0,
		str((live.income_hist as Array).slice(0, 2)) if live.get("income_hist") is Array else "n/a",
		str((live.crew_hist as Array).slice(0, 2)) if live.get("crew_hist") is Array else "n/a"])
	var hubs := _hubs()
	for i: int in 3:
		var h := str(hubs[i])
		say("yard log hub %s: %.4f -> %.4f" % [h, float(before.hub_log.get(h, 0.0)), float(live.hub_log.get(h, 0.0))])


func _set_cur(id: String, v: float) -> void:
	var now := GameState.get_currency(id).to_float()
	if v > now:
		GameState.add_currency(id, BigNum.from_float(v - now))
	elif v < now:
		GameState.spend(id, BigNum.from_float(now - v))


func _record(label: String) -> Dictionary:
	var r := {"label": label, "t": gt}
	r["cubes"] = GameState.get_currency("cubes").to_float()
	r["cubes_raw"] = str(GameState.get_currency("cubes").serialize())
	r["parts"] = GameState.get_currency("parts").to_float()
	r["earned"] = BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float()
	r["produced"] = BigNum.from_serialized(GameState.stats.get("cubes_produced_total", GameState.stats.get("cubes_earned_total", [0.0, 0]))).to_float()
	r["cubes_cashed"] = float(GameState.stats.get("cubes_cashed", 0))
	r["crew_cashed"] = float(crew.cashed)
	if "_income_log" in GameState and GameState.has_method("_save_income"):
		r["income_hist"] = GameState.call("_save_income", GameState.get("_income_log"))
	if "_crew_sales" in GameState and GameState.has_method("_save_income"):
		r["crew_hist"] = GameState.call("_save_income", GameState.get("_crew_sales"))
	r["income_rate"] = GameState.income_rate()
	r["crew_rate"] = GameState.call("crew_sale_rate") if GameState.has_method("crew_sale_rate") else -1.0
	var hl := {}
	for h: int in _hubs():
		hl[str(h)] = float((crew.hub_log as Dictionary).get(h, {}).get("cubes", 0.0))
	r["hub_log"] = hl
	var hire := {}
	for t: String in ["scoopie", "haulbug"]:
		var c: float = fleet.build_cost(t).to_float()
		var p: float = fleet.build_parts(t).to_float()
		var why: String = fleet.build_block_reason(t)
		hire[t] = {"cubes": c, "parts": p, "why": why,
			"afford": GameState.can_afford("cubes", BigNum.from_float(c)) and GameState.can_afford("parts", BigNum.from_float(p)),
			"row": _bay_row("build_" + t)}
	r["hire"] = hire
	return r


## The Bay's own row for a hire: state and price as the list builds them (BenchBots rows).
func _bay_row(id: String) -> Dictionary:
	var bay = BotBay.of(w)
	if bay == null:
		return {}
	bay.open()
	var out := {}
	var menu = bay.screen._panel if bay.screen != null else null
	if menu != null and menu.has_method("select_id") and menu.select_id(id):
		var row: Dictionary = menu._find(id)
		out = {"state": str(row.get("state", "")), "price": row.get("price", {})}
		if menu._d_btn != null:
			out["button"] = menu._d_btn.text + (" (disabled)" if menu._d_btn.disabled else "")
		if menu.get("_d_cost") != null and menu._d_cost.is_visible_in_tree():
			out["cost_shown"] = str(menu._d_cost.accessibility_name)
	if bay.screen != null:
		bay.screen.close_screen()
	return out


func _print_rec(r: Dictionary) -> void:
	say("REC %s: cubes %.6f parts %.2f earned %.6f produced %.6f cashed_stat %d crew_cashed %.6f rate %.4f/s crew_rate %.4f/s yards %s" % [
		r.label, r.cubes, r.parts, r.earned, r.produced, int(r.cubes_cashed), r.crew_cashed, r.income_rate, r.crew_rate, str(r.hub_log)])
	say("REC %s: cubes serialized %s" % [r.label, r.get("cubes_raw", "")])
	say("REC %s: hire scoopie %s | haulbug %s" % [r.label, JSON.stringify(r.hire.scoopie), JSON.stringify(r.hire.haulbug)])
	if r.has("income_hist"):
		say("REC %s: income_hist %s crew_hist %s" % [r.label, str(r.get("income_hist")), str(r.get("crew_hist", "n/a"))])


func _disk() -> Dictionary:
	var d: Dictionary = SaveManager.read_save(SaveManager.slot_path())
	if d.is_empty():
		return {}
	var rd: Dictionary = (d.get("orbit", {}) as Dictionary).get("robots", {})
	var hl := {}
	for h: int in _hubs():
		hl[str(h)] = float(((rd.get("hub_log", {}) as Dictionary).get(str(h), {}) as Dictionary).get("cubes", 0.0))
	return {"cubes": BigNum.from_serialized((d.get("currencies", {}) as Dictionary).get("cubes", 0)).to_float(),
		"earned": BigNum.from_serialized((d.get("stats", {}) as Dictionary).get("cubes_earned_total", [0.0, 0])).to_float(),
		"crew_cashed": float(rd.get("cashed", 0.0)), "hub_log": hl,
		"income_ticks": d.get("income_ticks", "absent"), "crew_sale_ticks": d.get("crew_sale_ticks", "absent")}


func _end(why: String) -> void:
	if why != "":
		fails.append(why)
	for f: String in fails:
		say("FAIL " + f)
	say("RESULT %s (%d fault(s))" % ["PASS" if fails.is_empty() else "FAIL", fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)
