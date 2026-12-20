extends Node
## [O025] Follows every Parts payment and spend in a real game. Each change of the Parts balance is
## put down to the first script frame outside GameState (get_stack(), debug builds only), so the
## ledger says where Parts come from (Lumi's scoop finds, material salvage, the Finder, rewards...)
## and what they buy. Every 5 s of play it also samples the workbench rows the game lists and
## marks rows that are short ONLY of Parts (cubes in hand). Writes JSON and quits after N minutes.

var done: bool = false
var mode: String = "lumi"
var minutes: float = 90.0
var out_path: String = ""
var w: Node
var _next: float = 0.0
var _last_parts: float = 0.0
var _income: Dictionary = {}  # source -> Parts
var _spend: Dictionary = {}  # site -> Parts
var _trace: Array = []
var _events: Array = []
var _last_card: String = ""
var _parts_wait: Dictionary = {}  # row id -> seconds spent short only of Parts
var _cubes_wait: Dictionary = {}  # row id -> seconds spent short of cubes (Parts in hand)


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	mode = _arg("o025-mode", "lumi")
	minutes = float(_arg("o025-minutes", "90"))
	out_path = _arg("o025-out", "user://o025.json")
	w = get_tree().current_scene
	if w == null:
		push_error("[o025] no world")
		done = true
		return
	if mode != "lumi":
		# lumi = the shipped bot. finder / lumi_nodig / finder_nodig = finder_bot.gd switches.
		var fb: AutoplayBot = (load("res://tools/opus/o025/finder_bot.gd") as Script).new(w)
		fb.set("hire_finder", mode.begins_with("finder"))
		fb.set("no_dig", mode.ends_with("_nodig"))
		fb.world_space = true
		(w.get("patch") as Patch).input = fb
		w.set("bot", fb)
	_last_parts = GameState.get_currency("parts").to_float()
	EventBus.currency_changed.connect(_on_currency)
	EventBus.upgrade_bought.connect(func(id: String, lv: int) -> void: _ev("upgrade", "%s %d" % [id, lv]))
	EventBus.robot_built.connect(func(n: String) -> void: _ev("robot", n))
	print("[o025] mode %s, %.0f min, t0 %.1f, parts %.0f" % [mode, minutes, _now(), _last_parts])


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _ev(kind: String, what: String) -> void:
	_events.append({"t": snappedf(_now(), 0.1), "kind": kind, "what": what})


## The first two script frames outside the wallet and RobotParts ("caller < its caller").
const PASS := ["parts_run.gd", "GameState.gd", "big_num.gd", "currencies.gd", "robot_parts.gd"]


func _site() -> String:
	var out: Array[String] = []
	for f: Dictionary in get_stack():
		var src: String = str(f.get("source", "")).get_file()
		if src in PASS:
			continue
		out.append("%s:%s" % [src, str(f.get("function", ""))])
		if out.size() == 2:
			break
	return " < ".join(out) if not out.is_empty() else "?"


func _on_currency(id: String, _v: Variant) -> void:
	if id != "parts":
		return
	var now: float = GameState.get_currency("parts").to_float()
	var d: float = now - _last_parts
	_last_parts = now
	if absf(d) < 1e-9:
		return
	var site := _site()
	if d > 0.0:
		_income[site] = float(_income.get(site, 0.0)) + d
	else:
		_spend[site] = float(_spend.get(site, 0.0)) - d
	if absf(d) >= 10.0:
		_ev("parts", "%+.0f %s" % [d, site])


func _rows() -> Array:
	var rows: Array = []
	rows.append_array(BenchLists.upgrades(w).map(func(r: Dictionary) -> Dictionary: return {"id": "up:" + str(r.get("id", "")), "state": str(r.get("state", "")), "price": r.get("price", {})}))
	rows.append_array(BenchLists.builds(w).map(func(r: Dictionary) -> Dictionary: return {"id": "build:" + str(r.get("id", "")), "state": str(r.get("state", "")), "price": r.get("price", {})}))
	var fl: Fleet = w.get("fleet")
	if fl != null and BenchTiers.tab_open("bots"):
		var at: Callable = w.upgrades.build_at if w.get("upgrades") != null else Callable()
		rows.append_array(BenchBots.rows(fl, at).map(func(r: Dictionary) -> Dictionary: return {"id": "bot:" + str(r.get("id", "")), "state": str(r.get("state", "")), "price": r.get("price", {})}))
	var hub: Hub = w.get("hub")
	if hub != null:
		var nxt: Dictionary = hub.level_def(hub.level + 1)
		if not nxt.is_empty():
			rows.append({"id": "base_level_%d" % (hub.level + 1), "state": "ready" if Hub.can_pay(nxt.get("cost", {})) else "short", "price": nxt.get("cost", {})})
	return rows


## "parts": only Parts are missing; "cubes": Parts are in hand, money is not; "" otherwise.
static func _short_of(price: Variant) -> String:
	if not price is Dictionary or (price as Dictionary).is_empty():
		return ""
	var need_parts := false
	var need_other := false
	for k: String in price:
		var have := GameState.can_afford(k, BigNum.from_float(float(price[k])))
		if have:
			continue
		if k == "parts":
			need_parts = true
		else:
			need_other = true
	if need_parts and not need_other:
		return "parts"
	if need_other and not need_parts and float((price as Dictionary).get("parts", 0.0)) > 0.0:
		return "cubes"
	return ""


func _process(_d: float) -> void:
	if done or w == null:
		return
	var t: float = _now()
	if t < _next:
		return
	var step: float = 5.0
	_next = t + step
	var ready := 0
	var parts_only: Array = []
	for r: Dictionary in _rows():
		if r.state == "ready":
			ready += 1
		elif r.state == "short":
			match _short_of(r.price):
				"parts":
					parts_only.append(r.id)
					_parts_wait[r.id] = float(_parts_wait.get(r.id, 0.0)) + step
				"cubes":
					_cubes_wait[r.id] = float(_cubes_wait.get(r.id, 0.0)) + step
	var ob: Objectives = w.get("objectives") as Objectives
	var card: Dictionary = ob.current() if ob else {}
	var cid: String = str(card.get("id", ""))
	if cid != _last_card:
		_ev("card", cid)
		_last_card = cid
	var fl: Fleet = w.get("fleet")
	_trace.append({"t": snappedf(t, 0.1), "cubes": snappedf(GameState.get_currency("cubes").to_float(), 0.01),
		"parts": snappedf(_last_parts, 0.01), "ready": ready, "parts_only": parts_only, "card": cid,
		"finder": fl.count("finder") if fl != null else 0, "robots": int(GameState.stats.get("robots_built", 0)),
		"hexes": int(GameState.stats.get("hexes_cleaned", 0)), "far": Hub.far_restored(),
		"parts_found": int(GameState.stats.get("parts_found", 0))})
	if t >= minutes * 60.0:
		_finish()


func _finish() -> void:
	done = true
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"mode": mode, "minutes": minutes, "income": _income, "spend": _spend,
		"parts_wait": _parts_wait, "cubes_wait": _cubes_wait, "trace": _trace, "events": _events}))
	f.close()
	print("[o025] wrote %s (%d samples)" % [out_path, _trace.size()])
	get_tree().quit()
