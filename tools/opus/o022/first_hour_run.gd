extends Node
## [O022] Samples the real workbench every 5 s of play: every row the game itself lists (Lumi and
## machine upgrades, base, Juno, rocket, builds, research when its tab is open, robots when the Bots
## tab is open) and its own state (ready / short / locked / busy / done). A row in state "ready" is
## an affordable action the player can take now. Writes a JSON trace and quits after N minutes.

var done: bool = false
var mode: String = "optimizer"
var minutes: float = 60.0
var out_path: String = ""
var w: Node
var _next: float = 0.0
var _idle_at: float = -1.0
var _trace: Array = []
var _events: Array = []
var _last_card: String = ""
var _bought: Dictionary = {}


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	mode = _arg("o022-mode", "optimizer")
	minutes = float(_arg("o022-minutes", "60"))
	out_path = _arg("o022-out", "user://o022.json")
	var sc: Node = get_tree().current_scene
	w = sc
	if w == null:
		push_error("[o022] no world")
		done = true
		return
	if mode == "novice":
		var nb: AutoplayBot = (load("res://tools/opus/o022/novice_bot.gd") as Script).new(w)
		nb.world_space = true
		(w.get("patch") as Patch).input = nb
		w.set("bot", nb)
	EventBus.upgrade_bought.connect(func(id: String, lv: int) -> void: _ev("upgrade", "%s %d" % [id, lv]))
	EventBus.robot_built.connect(func(n: String) -> void: _ev("robot", n))
	print("[o022] mode %s, %.0f min, t0 %.1f" % [mode, minutes, _now()])


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _ev(kind: String, what: String) -> void:
	_events.append({"t": snappedf(_now(), 0.1), "kind": kind, "what": what})


func _rows() -> Array:
	var rows: Array = []
	rows.append_array(BenchLists.upgrades(w).map(func(r: Dictionary) -> Dictionary: return {"id": "up:" + str(r.get("id", "")), "state": str(r.get("state", ""))}))
	rows.append_array(BenchLists.builds(w).map(func(r: Dictionary) -> Dictionary: return {"id": "build:" + str(r.get("id", "")), "state": str(r.get("state", ""))}))
	if BenchTiers.tab_open("research"):
		rows.append_array(BenchLists.research().map(func(r: Dictionary) -> Dictionary: return {"id": "res:" + str(r.get("id", "")), "state": str(r.get("state", ""))}))
	var fl: Fleet = w.get("fleet")
	if fl != null and BenchTiers.tab_open("bots"):
		var at: Callable = w.upgrades.build_at if w.get("upgrades") != null else Callable()
		rows.append_array(BenchBots.rows(fl, at).map(func(r: Dictionary) -> Dictionary: return {"id": "bot:" + str(r.get("id", "")), "state": str(r.get("state", ""))}))
	var bt: Dictionary = BenchTiers.next_def()
	if not bt.is_empty():
		rows.append({"id": "bench_tier", "state": "ready" if BenchTiers.can_buy(w) else "short"})
	return rows


func _process(_d: float) -> void:
	if done or w == null:
		return
	var t: float = _now()
	if mode == "idle" and _idle_at < 0.0 and int(GameState.stats.get("robots_built", 0)) >= 1:
		_idle_at = t
		var p: Patch = w.get("patch") as Patch
		p.input = SphereInput.new()  # no keys are pressed headless: the player stops
		w.set("bot", null)
		_ev("idle", "player stops after the first robot")
	if t < _next:
		return
	_next = t + 5.0
	var ready: Array = []
	var short: int = 0
	for r: Dictionary in _rows():
		if r.state == "ready":
			ready.append(r.id)
		elif r.state == "short":
			short += 1
	var ob: Objectives = w.get("objectives") as Objectives
	var card: Dictionary = ob.current() if ob else {}
	var cid: String = str(card.get("id", ""))
	if cid != _last_card:
		_ev("card", cid)
		_last_card = cid
	_trace.append({"t": snappedf(t, 0.1), "cubes": snappedf(GameState.get_currency("cubes").to_float(), 0.01),
		"parts": snappedf(GameState.get_currency("parts").to_float(), 0.01), "ready": ready, "short": short,
		"card": cid, "card_type": str(card.get("type", "")), "robots": int(GameState.stats.get("robots_built", 0)),
		"hexes": int(GameState.stats.get("hexes_cleaned", 0)), "earned": snappedf(BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float(), 0.01)})
	if t >= minutes * 60.0:
		_finish()


func _finish() -> void:
	done = true
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"mode": mode, "minutes": minutes, "idle_at": _idle_at, "trace": _trace, "events": _events}))
	f.close()
	print("[o022] wrote %s (%d samples, %d events)" % [out_path, _trace.size(), _events.size()])
	get_tree().quit()
