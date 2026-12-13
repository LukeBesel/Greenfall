extends Node
## [VD35, issue #98] Planet 1 (Verdance) only. Probe, no production change.
## Scenario: the Bot Fabricator is built at the home yard; a Scoopie is paid and in assembly
## (ordered with Build next); a Haul Bug is queued behind it; the wallet then holds one Part less
## than the queued Haul Bug needs (its price + the protected reserve); the Crew shuttle is switched
## on. The probe reads what the Bot Bay shows (the Crew shuttle row's text, the Build next panel's
## labels, the Fabricator status) and logs every debit and every delivery slip, then:
##   A  plays on with the shuttle on (Scoopie finishes, two or more shuttle checks),
##   B  switches the shuttle off ("Resume hiring") and plays 40 s, still one Part short,
##   C  tops the wallet up by exactly the shortfall the Bay showed -> debit 1 (the Haul Bug),
##   D  after it is delivered, tops up by the next order's shown shortfall -> debit 2.
## Each debit is compared with the charge shown just before it; each delivery's name / type / yard
## with the robot that really joined the crew and the "Likely yard" the panel showed.
##
## SIMULATED (labelled in the log): workbench, Bot Bays at every Verdance site, the haul research,
## every Verdance hub woken (the shuttle is only offered once every town is open), the wallet set
## directly, the Fabricator bought with BotFabricator.build(). Methods are called by name so the
## same file runs on c11b84d9 (no shuttle / reserve there: reported as "not in snapshot").
## --vd35-short=reserve: the wallet is one Part below the reserve itself (not reserve + price).

const TAG := "[vd35]"
var short_mode := "order"
var so: Node
var w: Node
var fab  # BotFabricator, untyped: the API differs between revisions
var crew  # SphereCrew
var gt := 0.0
var fails: Array[String] = []
var debits: Array = []  # {gt, cubes, parts}
var _pend := {}  # currency -> delta accumulated in this frame
var _last := {}
var _shown := {}  # last displayed charge before a debit
var _deliv_seen := 0
var _slips: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--vd35-short="):
			short_mode = a.get_slice("=", 1)
	_run.call_deferred()


func _process(delta: float) -> void:
	gt += delta


func say(s: String) -> void:
	print("%s t=%.1f %s" % [TAG, gt, s])


func _cur(id: String) -> float:
	return GameState.get_currency(id).to_float()


func _set_cur(id: String, v: float) -> void:
	var now := _cur(id)
	if v > now:
		GameState.add_currency(id, BigNum.from_float(v - now))
	elif v < now:
		GameState.spend(id, BigNum.from_float(now - v))
	_pend.erase(id)  # a simulated wallet change is not a debit
	_last[id] = _cur(id)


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


func _sleep(s: float) -> void:
	await _wait(func() -> bool: return false, s)


func _run() -> void:
	var wall := Time.get_ticks_msec()
	while so == null and Time.get_ticks_msec() - wall < 300000:
		await get_tree().process_frame
		so = _find_so()
	if so == null:
		return _end("no SliceOrbit")
	await _wait(func() -> bool: return so.get("w") != null and not bool(so.get("w").get("building")) and not Loader.active, 600.0)
	await _sleep(2.0)
	w = so.get("w")
	crew = so.get("crews").get("crew") if so.get("crews") != null else null
	if crew == null:
		return _end("no crew")
	say("revision: %s, time scale %.1f, short mode %s" % [
		"shuttle API present" if BotFabricator.new().has_method("toggle_shuttle") else "no shuttle API (snapshot)", Engine.time_scale, short_mode])
	_stage()
	fab = BotFabricator.of(w)
	if fab == null:
		return _end("Fabricator did not attach")
	var has_shuttle: bool = fab.has_method("toggle_shuttle")
	var has_reserve: bool = fab.has_method("reserve")
	EventBus.currency_changed.connect(_on_currency)
	if EventBus.has_signal("fabricator_order_paid"):
		EventBus.connect("fabricator_order_paid", func(m: String, p: Dictionary) -> void: say("SIGNAL order_paid %s %s" % [m, str(p)]))
	if EventBus.has_signal("fabricator_order_refunded"):
		EventBus.connect("fabricator_order_refunded", func(m: String, p: Dictionary) -> void: say("SIGNAL order_refunded %s %s" % [m, str(p)]))
	fab.robot_made.connect(func(t: String) -> void: say("SIGNAL robot_made %s, crew now %d: newest %s" % [t, crew.units.size(), _unit_str(crew.units.back())]))
	if fab.has_signal("worker_moved"):
		fab.connect("worker_moved", func() -> void: say("SIGNAL worker_moved"))
	var sc: Dictionary = _cost("scoopie")
	var hb: Dictionary = _cost("haulbug")
	var keep: Dictionary = fab.reserve() if has_reserve else {}
	say("prices: scoopie %s, haulbug %s, reserve %s (protected %s, drive reserve %s), cap %d, build_s %.0f" % [
		str(sc), str(hb), str(keep), str(fab.call("protected_funds")) if has_reserve else "n/a",
		str(fab.call("drive_reserve_active")) if has_reserve else "n/a", fab.cap_now(),
		float(fab.call("build_seconds")) if fab.has_method("build_seconds") else float(BotFabricator.cfg().get("build_s", 45.0))])
	# Wallet: enough for the Scoopie with the reserve kept, then after its debit exactly one Part
	# short of the Haul Bug + reserve (or of the reserve alone, --vd35-short=reserve). Cubes are
	# ample, so Parts are the only thing that holds the Haul Bug.
	var need_parts := float(keep.get("parts", 0.0)) + (0.0 if short_mode == "reserve" else float(hb.parts)) - 1.0
	_set_cur("parts", float(sc.parts) + need_parts)
	_set_cur("cubes", float(sc.cubes) + float(keep.get("cubes", 0.0)) + float(hb.cubes) * 3.0 + 50.0)
	say("SIMULATED wallet set: cubes %.0f, parts %.0f" % [_cur("cubes"), _cur("parts")])
	_snap_wallet()
	# The paid Scoopie.
	if fab.has_method("prioritize"):
		var ok: bool = fab.prioritize("scoopie")
		say("Build next: Scoopie -> %s, queue %s" % [str(ok), str(fab.queue())])
	else:
		fab.enqueue("scoopie")
		say("enqueue scoopie (no Build next in this revision), queue %s" % str(fab.queue()))
	fab.set_paused(false)
	await _wait(func() -> bool: return str(BotFabricator.state(fab.planet_id).get("cur", "")) == "scoopie", 10.0)
	var st: Dictionary = BotFabricator.state(fab.planet_id)
	say("Scoopie in assembly: cur %s, paid %s, t %.2f; wallet cubes %.0f parts %.0f" % [str(st.get("cur")), str(st.get("paid", "n/a")), float(st.t), _cur("cubes"), _cur("parts")])
	if str(st.get("cur", "")) != "scoopie":
		return _end("the Scoopie was not paid")
	# The Haul Bug behind it.
	if fab.has_method("prioritize"):
		var ok2: bool = fab.prioritize("haulbug")
		say("Build next: Haul Bug -> %s, queue %s, requested %s, priority_options %s, has_work(haulbug) %s" % [str(ok2), str(fab.queue()),
			str(st.get("requested", "")), str(fab.priority_options()), str(fab.work_fn.call("haulbug")) if fab.work_fn.is_valid() else "n/a"])
		if not ok2:
			fab.enqueue("haulbug")
			say("SIMULATED: Build next refused the Haul Bug (no haul job yet), queued with enqueue() instead: queue %s" % str(fab.queue()))
	else:
		fab.enqueue("haulbug")
		say("enqueue haulbug, queue %s" % str(fab.queue()))
	await _sleep(1.0)
	_look("queued, shuttle off")
	if not has_shuttle:
		say("NOT IN SNAPSHOT: Crew shuttle (toggle_shuttle), protected reserve (reserve/_required), paid receipts and the delivery log do not exist in this revision")
	else:
		say("shuttle_available %s (HubPlan.next_site %d)" % [str(fab.shuttle_available()), HubPlan.next_site("verdance")])
		var on: bool = fab.toggle_shuttle()
		say("toggle_shuttle -> %s, shuttle_on %s, cur %s, paid %s, queue %s" % [str(on), str(fab.shuttle_on()), str(st.cur), str(st.get("paid", "")), str(fab.queue())])
		if not on:
			fails.append("Crew shuttle could not be switched on")
		_look("shuttle on")
		# A: shuttle on. The Scoopie finishes; queued Haul Bug must not be charged.
		var build_s: float = fab.build_seconds()
		var a_debits := debits.size()
		var a_end := gt + build_s + 2.5 * float(_bf().call("settings", fab.planet_id).shuttle_s) + 10.0
		var looked := false
		while gt < a_end:
			await get_tree().process_frame
			_flush()
			_watch_slips()
			if not looked and str(st.get("cur", "")) == "":
				looked = true
				await _sleep(1.0)
				_look("shuttle on, Scoopie delivered")
		_look("shuttle on, end of phase A")
		say("phase A: %d debit(s) with the shuttle on, deliveries %s" % [debits.size() - a_debits, _slips_str()])
		if debits.size() != a_debits:
			fails.append("debit while the shuttle was on")
		# B: Resume hiring, still one Part short. The crew's salvage may have added Parts in A.
		var o_b := _next_order()
		var req_b: Dictionary = fab._required(o_b)
		say("before Resume hiring: next order %s, required %s, wallet parts %.0f; SIMULATED parts reset to %.0f (one short)" % [
			o_b, str(req_b), _cur("parts"), float(req_b.parts) - 1.0])
		_set_cur("parts", float(req_b.parts) - 1.0)
		_snap_wallet()
		_look("shuttle on, one Part short again")
		fab.toggle_shuttle()
		say("Resume hiring: shuttle_on %s" % str(fab.shuttle_on()))
		_look("shuttle off, one Part short")
		var b_debits := debits.size()
		var b_end := gt + 40.0
		while gt < b_end:
			await get_tree().process_frame
			_flush()
			_watch_slips()
		say("phase B: %d debit(s) while one Part short" % (debits.size() - b_debits))
	# C and D: top up by exactly the shown shortfall, twice.
	for leg: int in 2:
		await _wait(func() -> bool:
			_flush()
			_watch_slips()
			return str(BotFabricator.state(fab.planet_id).get("cur", "")) == "", 200.0)
		await _sleep(1.0)
		var order := _next_order()
		var price: Dictionary = _cost(order)
		var req: Dictionary = fab.call("_required", order) if has_reserve else price
		_look("before debit %d" % (leg + 1))
		var shown_charge: Dictionary = _shown.duplicate()
		var gap := {}
		for id: String in ["cubes", "parts"]:
			gap[id] = maxf(0.0, float(req.get(id, 0.0)) - _cur(id))
		say("leg %d: next order %s, price %s, required %s, wallet cubes %.0f parts %.0f, SIMULATED top-up %s" % [
			leg + 1, order, str(price), str(req), _cur("cubes"), _cur("parts"), str(gap)])
		_snap_wallet()
		for id: String in gap:
			if float(gap[id]) > 0.0:
				GameState.add_currency(id, BigNum.from_float(float(gap[id])))
		_snap_wallet()
		var n0 := debits.size()
		var crew0: int = crew.units.size()
		await _wait(func() -> bool:
			_flush()
			_watch_slips()
			return debits.size() > n0, 30.0)
		if debits.size() <= n0:
			fails.append("leg %d: no debit after the top-up" % (leg + 1))
			say("leg %d: NO DEBIT; status: %s" % [leg + 1, str(fab.status_line())])
			continue
		var d: Dictionary = debits[n0]
		var match_price: bool = is_equal_approx(-float(d.get("cubes", 0.0)), float(price.cubes)) and is_equal_approx(-float(d.get("parts", 0.0)), float(price.parts))
		say("DEBIT %d: cubes %.0f parts %.0f | shown charge %s | robot_cost %s | receipt %s -> %s" % [
			leg + 1, -float(d.get("cubes", 0.0)), -float(d.get("parts", 0.0)), str(shown_charge), str(price),
			str(BotFabricator.state(fab.planet_id).get("paid", "n/a")), "MATCH" if match_price else "MISMATCH"])
		if not match_price:
			fails.append("debit %d differs from robot_cost" % (leg + 1))
		var predicted: int = int(fab.call("projected_site", order)) if fab.has_method("projected_site") else -1
		say("leg %d: likely yard shown %s (%d), wallet after cubes %.0f parts %.0f (reserve kept: %s)" % [
			leg + 1, HubPlan.hub_name("verdance", predicted) if predicted >= 0 else "-", predicted, _cur("cubes"), _cur("parts"),
			str(_cur("parts") >= float(fab.reserve().get("parts", 0.0)) - 0.01) if has_reserve else "n/a"])
		var done := await _wait(func() -> bool:
			_flush()
			_watch_slips()
			return crew.units.size() > crew0, fab.call("build_seconds") + 20.0 if fab.has_method("build_seconds") else 80.0)
		if not done:
			fails.append("leg %d: no delivery" % (leg + 1))
			continue
		var u: Dictionary = crew.units.back()
		say("leg %d: delivered %s; slip %s" % [leg + 1, _unit_str(u), str(_slips.back()) if not _slips.is_empty() else "none"])
		if not _slips.is_empty():
			var s: Dictionary = _slips.back()
			var same: bool = str(s.name) == str(u.name) and str(s.type) == str(u.type) and int(s.get("hub", -1)) == int(u.hub)
			say("leg %d: slip vs crew %s; slip yard %s, likely yard shown %s" % [leg + 1, "MATCH" if same else "MISMATCH",
				HubPlan.hub_name("verdance", int(s.site)), HubPlan.hub_name("verdance", predicted) if predicted >= 0 else "-"])
			if not same:
				fails.append("leg %d: delivery slip names another worker" % (leg + 1))
			if str(s.type) != order:
				fails.append("leg %d: delivered %s, charged for %s" % [leg + 1, s.type, order])
	say("all debits: %s" % str(debits))
	say("deliveries log: %s" % _slips_str())
	_end("")


func _bf() -> GDScript:
	return load("res://robots/fabricator/bot_fabricator.gd")


func _cost(t: String) -> Dictionary:
	var m: Dictionary = _bf().call("robot_cost", t, fab.planet_id) if fab.has_method("reserve") else _bf().call("robot_cost", t)
	return m


func _unit_str(u: Dictionary) -> String:
	return "%s (%s) hub %d %s" % [str(u.get("name", "?")), str(u.get("type", "?")), int(u.get("hub", -1)), HubPlan.hub_name("verdance", _site_of(int(u.get("hub", -1))))]


func _site_of(cell: int) -> int:
	var sites: Array = so.get("globe").get("sites") if so.get("globe") != null else []
	for i: int in sites.size():
		if int(sites[i].cell) == cell:
			return i
	return -1


func _next_order() -> String:
	var q: Array = fab.queue()
	if not q.is_empty():
		return str(q[0])
	var up: Array = fab.upcoming(1)
	return str(up[0]) if not up.is_empty() else "scoopie"


func _stage() -> void:
	YardBuilds.state()["bench"] = true
	Research.grant("salvage_logic")
	Research.unlock_story("haul_rig")
	var woke := 0
	for e: Dictionary in HubPlan.entries("verdance"):
		var s := int(e["site"])
		BotBay.mark_built(str(s))
		if not HubPlan.woken(s):
			HubPlan.wake("verdance", s)
			woke += 1
	BotBay.mark_built(BotBay.HOME)
	GameState.add_all({"cubes": 1e6, "parts": 1e5})
	if not BotFabricator.unlocked(w):
		GameState.flags["fabricator_unlocked"] = true
		say("SIMULATED: Fabricator not unlocked by the woken hubs in this revision; fabricator_unlocked flag set")
	var built := BotFabricator.build(w) if not BotFabricator.built(w) else true
	say("SIMULATED staging: bench, Bot Bays at all sites, haul research, %d hubs woken (next_site %d), Fabricator built %s, rocket_piece_fuel %s" % [
		woke, HubPlan.next_site("verdance"), str(built), str(GameState.flags.get("rocket_piece_fuel", false))])


func _snap_wallet() -> void:
	_last = {"cubes": _cur("cubes"), "parts": _cur("parts")}


func _on_currency(id: String, amount: BigNum) -> void:
	if id != "cubes" and id != "parts":
		return
	var v := amount.to_float()
	var d := v - float(_last.get(id, v))
	_last[id] = v
	if absf(d) > 1e-6:
		_pend[id] = float(_pend.get(id, 0.0)) + d
		var st: Dictionary = BotFabricator.state(fab.planet_id)
		say("currency %s %+.0f -> %.0f (cur %s, t %.2f, shuttle %s)" % [id, d, v, str(st.get("cur", "")), float(st.get("t", 0.0)), str(st.get("shuttle", false))])
	_flush.call_deferred()


func _flush() -> void:
	if _pend.is_empty():
		return
	var neg := {}
	for id: String in _pend:
		if float(_pend[id]) < 0.0:
			neg[id] = _pend[id]
	_pend.clear()
	if not neg.is_empty():
		neg["gt"] = snappedf(gt, 0.1)
		debits.append(neg)


func _watch_slips() -> void:
	var logbook: Array = BotFabricator.state(fab.planet_id).get("deliveries", [])
	if logbook.is_empty():
		return
	var top: Dictionary = logbook[0]
	if _slips.is_empty() or str(_slips.back()) != str(top):
		_slips.append(top.duplicate())
		say("SLIP %s: %s (%s) -> %s%s" % ["transfer" if top.has("from") else "delivery", str(top.name), str(top.type),
			HubPlan.hub_name("verdance", int(top.site)), (" from " + HubPlan.hub_name("verdance", int(top.from))) if top.has("from") else ""])


func _slips_str() -> String:
	var out := PackedStringArray()
	for s: Dictionary in _slips:
		out.append("%s/%s->%s%s" % [s.name, s.type, HubPlan.hub_name("verdance", int(s.site)), "(transfer)" if s.has("from") else ""])
	return ", ".join(out)


## What the player would read: the live Bot Bay, Fabricator category; the Crew shuttle row's detail,
## the Build next panel's labels and the Fabricator status line.
func _look(label: String) -> void:
	var st: Dictionary = BotFabricator.state(fab.planet_id)
	say("LOOK [%s] wallet cubes %.0f parts %.0f | cur %s t %.2f paid %s | queue %s | status '%s'" % [label, _cur("cubes"), _cur("parts"),
		str(st.get("cur", "")), float(st.get("t", 0.0)), str(st.get("paid", "n/a")), str(fab.queue()), str(fab.status_line())])
	_shown = {}
	if fab.has_method("order_shortfall"):
		var o := _next_order()
		say("LOOK [%s] order_shortfall(%s) '%s'" % [label, o, fab.order_shortfall(o)])
	var bay = BotBay.of(w)
	if bay == null:
		say("LOOK [%s] no Bot Bay node" % label)
		return
	bay.open()
	var menu = bay.screen._panel if bay.screen != null else null
	if menu == null or not menu.has_method("select_id"):
		say("LOOK [%s] no Bay menu" % label)
		bay.screen.close_screen()
		return
	if menu._cat_btns.has("fabricator"):
		menu._cat_btns["fabricator"].pressed.emit()
	for id: String in ["crew_shuttle", "priority", "fabricator"]:
		if not menu.select_id(id):
			say("LOOK [%s] row %s: not shown" % [label, id])
			continue
		var row: Dictionary = menu._find(id)
		var texts := PackedStringArray()
		texts.append("tag=" + str(row.get("tag", "")))
		if menu._d_btn != null and menu._d_btn.is_visible_in_tree():
			texts.append("button=" + menu._d_btn.text)
		if menu._d_desc != null and menu._d_desc.is_visible_in_tree() and menu._d_desc.text != "":
			texts.append("desc=" + menu._d_desc.text.replace("\n", " / "))
		if menu._d_custom != null:
			texts.append("panel=" + " | ".join(_labels(menu._d_custom)))
		say("LOOK [%s] row %s: %s" % [label, id, "; ".join(texts)])
		if id == "crew_shuttle" and menu._d_desc != null:
			_shown["shuttle_row"] = menu._d_desc.text.get_slice("\n", 0)
		if id == "priority" and menu._d_custom != null and menu._d_custom.get("_prices") is Dictionary:
			for t: String in menu._d_custom._prices:
				_shown["priority_" + t] = str(menu._d_custom._prices[t].accessibility_name if menu._d_custom._prices[t].accessibility_name != "" else _labels(menu._d_custom._prices[t]))
	bay.screen.close_screen()


func _labels(n: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if n is Label and (n as Label).is_visible_in_tree() and (n as Label).text.strip_edges() != "":
		out.append((n as Label).text.replace("\n", " / "))
	elif n is Button and (n as Button).is_visible_in_tree() and (n as Button).text != "":
		out.append("[" + (n as Button).text + ("(disabled)" if (n as Button).disabled else "") + "]")
	for c: Node in n.get_children():
		out.append_array(_labels(c))
	return out


func _end(why: String) -> void:
	if why != "":
		fails.append(why)
	for f: String in fails:
		say("FAIL " + f)
	say("RESULT %s (%d fault(s))" % ["PASS" if fails.is_empty() else "FAIL", fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)
