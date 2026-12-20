extends Node
## O061 driver, added to the tree after the game boots (see tide_probe.gd).

const TIDEWELL := 2

var _phase := "boot"
var _t := 0.0  # real seconds in phase
var _game_t := 0.0  # game seconds on Tidewell since settle
var _scale := 4.0
var _minutes := 20.0
var _hold := 0.0
var _lumi := 0  # 0 Lumi idle, 1 the no-shopping pacing bot (drops bales for Haul Bugs), 2 the same carrying every bale to the scale
var _sample_t := 0.0
var _last_cash := {}
var _ledger: Array[String] = []
var _cause := "income"
var _sums := {}  # cause -> {cubes, parts}
var _done := {}  # chain step -> game second
var _fails: Array[String] = []
var _in_order := false  # --o061-order=card: buy each step only once the card has reached it
var _salt_t := -1.0
var _baler := true  # --o061-baler=0: arrive without the Baler (not reachable in a campaign: Verdance's card buys it and it travels)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o061-scale="):
			_scale = float(a.get_slice("=", 1))
		elif a.begins_with("--o061-minutes="):
			_minutes = float(a.get_slice("=", 1))
		elif a.begins_with("--o061-hold="):
			_hold = float(a.get_slice("=", 1))
		elif a.begins_with("--o061-baler="):
			_baler = a.get_slice("=", 1) != "0"
		elif a.begins_with("--o061-order="):
			_in_order = a.get_slice("=", 1) == "card"
		elif a.begins_with("--o061-lumi="):
			_lumi = int(a.get_slice("=", 1))
	EventBus.currency_changed.connect(_on_currency)


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _ready_world(w: Node) -> bool:
	return w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying \
		and not bool(get_tree().root.get_node("SaveManager").call("in_flight")) and not Loader.active


func _on_currency(id: String, v: Variant) -> void:
	if _phase != "play" and _phase != "settle":
		return
	var now: float = (v as BigNum).to_float() if v is BigNum else float(v)
	var before: float = float(_last_cash.get(id, now))
	_last_cash[id] = now
	var d := now - before
	if absf(d) < 1e-9:
		return
	var s: Dictionary = _sums.get(_cause, {})
	s[id] = float(s.get(id, 0.0)) + d
	_sums[_cause] = s


func _cash(id: String) -> float:
	return GameState.get_currency(id).to_float()


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot":
			if _ready_world(w) and _t > 5.0 and Homeward.current_planet() == 0:
				print("[o061] Verdance up; wallet cubes=%.0f parts=%.0f; flying to Tidewell (production first arrival)" % [_cash("cubes"), _cash("parts")])
				_phase = "flying"
				_t = 0.0
				# Skip Verdance and Ochre: the route flag only gates the first Ochre launch and is not
				# carried (data/cradle.json carry_flags). Tidewell's state is production's new world.
				GameState.flags.erase("verdance_repair_route")
				if _baler:
					# The one Lumi tool Verdance's card makes every player buy (objectives.json "baler");
					# it travels (upgrades.json baler.travels) through CradleMode.restore_locker.
					var tu: Dictionary = CradleMode.profile.get("travel_upgrades", {})
					tu["baler"] = 1
					CradleMode.profile["travel_upgrades"] = tu
				if not Homeward.travel_to_planet(TIDEWELL, get_tree()):
					_fail("travel_to_planet refused")
					_finish()
			elif _t > 600.0:
				_fail("timed out booting")
				_finish()
		"flying":
			if _ready_world(w) and Homeward.current_planet() == TIDEWELL and _t > 3.0:
				_phase = "settle"
				_t = 0.0
				for id: String in ["cubes", "parts"]:
					_last_cash[id] = _cash(id)
				_cause = "landing"
			elif _t > 900.0:
				_fail("timed out flying")
				_finish()
		"settle":
			if _t > 10.0:
				_snapshot(w, "landed")
				if _lumi > 0:
					var bot: AutoplayBot = (load("res://tools/opus/o061/plain_lumi.gd") as GDScript).new(w)
					bot.world_space = true
					bot.set("drop_for_haulers", _lumi == 1)
					var p := w.get("patch") as Patch
					p.input = bot
					w.set("bot", bot)
					print("[o061] Lumi driven by the no-shopping pacing bot (%s)" % ("drops bales for Haul Bugs" if _lumi == 1 else "carries bales to the scale"))
				Engine.time_scale = _scale
				_phase = "play"
				_t = 0.0
				_cause = "income"
		"play":
			_game_t += delta
			_sample_t += delta
			_chain(w)
			if _sample_t >= 30.0:
				_sample_t = 0.0
				_snapshot(w, "t=%.0fs" % _game_t)
			if _game_t >= _minutes * 60.0 or (_done.has("release") and _game_t > float(_done.release) + 20.0):
				_snapshot(w, "end")
				_finish()


func _chain(w: Node) -> void:
	if _game_t < _hold:
		return
	var fleet := w.get("fleet") as SphereFleet
	if _salt_t < 0.0 and int(GameState.stats.get("cubes_cashed", 0)) >= 3:
		_salt_t = _game_t
		print("[o061] salt delivery: 3 bales cashed at game %.1fs, salt %.2f" % [_game_t, _cash("cubes")])
	if not _done.has("tower") and SignalTower.tier() >= 1:
		_done["tower"] = 0.0  # the radio already stands: no purchase
		print("[o061] tower already at tier %d on landing (no purchase)" % SignalTower.tier())
	if not _done.has("tower"):
		var e := HubBuilds.entry(w, "signal_tower")
		if HubBuilds.listed(w, "signal_tower") and str(e.reason) == "":
			_buy("tower", e.cost, func() -> bool: return HubBuilds.build(w, "signal_tower"))
		return
	if _in_order and _salt_t < 0.0:
		return  # the card asks for three bales before the Dredger
	if not _done.has("bay"):
		var e := HubBuilds.entry(w, "bot_bay")
		if HubBuilds.listed(w, "bot_bay") and str(e.reason) == "":
			_buy("bay", e.cost, func() -> bool: return HubBuilds.build(w, "bot_bay"))
		return
	var bay := BotBay.of(w)
	if not _done.has("order"):
		if bay and fleet and fleet.can_build("dredger"):
			var cost := {"cubes": fleet.build_cost("dredger").to_float(), "parts": fleet.build_parts("dredger").to_float()}
			_buy("order", cost, func() -> bool: return fleet.start_order(bay, "dredger"))
		return
	if not _done.has("release"):
		var o: Dictionary = fleet.bay_orders().get(bay.key, {})
		if not o.is_empty() and float(o.left) <= 0.0:
			var n0 := fleet.count("dredger")
			_buy("release", {}, func() -> bool: return fleet.release_order(bay, "dredger"))
			if fleet.count("dredger") != n0 + 1:
				_fail("release did not add a Dredger (count %d -> %d)" % [n0, fleet.count("dredger")])


func _buy(step: String, cost: Dictionary, f: Callable) -> void:
	var b := {"cubes": _cash("cubes"), "parts": _cash("parts")}
	_cause = step
	var ok: bool = f.call()
	_cause = "income"
	var a := {"cubes": _cash("cubes"), "parts": _cash("parts")}
	print("[o061] %s %s at game %.1fs: price %s, wallet salt %.2f -> %.2f (d %.2f), parts %.2f -> %.2f (d %.2f)" % [
		step, "OK" if ok else "REFUSED", _game_t, str(cost), b.cubes, a.cubes, a.cubes - b.cubes, b.parts, a.parts, a.parts - b.parts])
	if ok:
		_done[step] = _game_t
	else:
		_fail("%s refused though listed and unblocked" % step)


func _snapshot(w: Node, tag: String) -> void:
	var fleet := w.get("fleet") as SphereFleet
	var ob := w.get("objectives") as Objectives
	var cur: Dictionary = ob.current() if ob else {}
	var roles := {}
	if fleet and fleet.crew:
		for u: Dictionary in fleet.crew.robots():
			roles[str(u.type) if u.has("type") else "?"] = int(roles.get(str(u.type) if u.has("type") else "?", 0)) + 1
	var tower := HubBuilds.entry(w, "signal_tower")
	var bay := HubBuilds.entry(w, "bot_bay")
	print("[o061] %s | baler %d | salt %.2f parts %.2f | hexes_cleaned %d cubes_cashed %d | card '%s' (%s) | tower tier %d listed %s cost %s reason '%s' | bay listed %s cost %s grants %s reason '%s' | bench %d | dredger %s+%sp block '%s' | crew %s | bin lvl %d | hub lvl %d | crew_cap %d" % [
		tag, GameState.level_of("baler"), _cash("cubes"), _cash("parts"), int(GameState.stats.get("hexes_cleaned", 0)), int(GameState.stats.get("cubes_cashed", 0)),
		str(cur.get("id", "")), str(cur.get("text", "")), SignalTower.tier(), HubBuilds.listed(w, "signal_tower"), str(tower.cost), str(tower.reason),
		HubBuilds.listed(w, "bot_bay"), str(bay.cost), str(bay.get("grants", {})), str(bay.reason), BenchTiers.tier(),
		str(fleet.build_cost("dredger").to_float()) if fleet else "?", str(fleet.build_parts("dredger").to_float()) if fleet else "?",
		fleet.build_block_reason("dredger") if fleet else "?", str(roles), TrashBin.level(), (w.hub as Hub).level if w.get("hub") != null else -1,
		fleet.crew_cap() if fleet else -1])


func _fail(s: String) -> void:
	_fails.append(s)
	print("[o061] FAIL " + s)


func _finish() -> void:
	Engine.time_scale = 1.0
	print("[o061] chain times (game s): %s" % str(_done))
	print("[o061] ledger by cause: %s" % str(_sums))
	print("[o061] %s" % ("PASS" if _fails.is_empty() and _done.has("release") else "FAIL: " + "; ".join(_fails) + ("" if _done.has("release") else " (chain incomplete)")))
	get_tree().quit(0 if _fails.is_empty() and _done.has("release") else 1)
