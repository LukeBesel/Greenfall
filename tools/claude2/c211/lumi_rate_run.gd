extends Node
## [C211/C212] Lumi's manual income in the real game at a FORCED upgrade set (scripted play, forced
## state; not earned play). tools/autoplay.gd moves, scoops, presses and sells on the real globe.
## Every time either currency rises the whole balance is booked to an independent ledger and the
## wallet is set back to 0 (method of opus/O028, aa9cde49), so autoplay can never buy anything and
## the upgrade levels stay exactly as forced by --c211-upgrades=id:level,... (GameState.upgrades).
## Samples every 30 s of play; writes JSON and quits after --c211-minutes.

var done: bool = false
var minutes: float = 20.0
var out_path: String = ""
var _t0: float = -1.0
var _next: float = 0.0
var _ledger: Dictionary = {"cubes": 0.0, "parts": 0.0}
var _events: Dictionary = {"cubes": 0, "parts": 0}
var _trace: Array = []
var _sweeping: bool = false
var _forced: Dictionary = {}


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _ready() -> void:
	minutes = float(_arg("c211-minutes", "20"))
	out_path = _arg("c211-out", "user://c211.json")
	for pair: String in _arg("c211-upgrades", "").split(",", false):
		var kv := pair.split(":")
		if kv.size() == 2 and Economy.upgrade_defs.has(kv[0]):
			_forced[kv[0]] = int(kv[1])
		else:
			push_error("[c211] bad upgrade spec " + pair)
	_force()
	EventBus.currency_changed.connect(_on_currency)
	_sweep("cubes")
	_sweep("parts")
	_ledger = {"cubes": 0.0, "parts": 0.0}  # the starting balance is spent, not earned
	_t0 = _now()
	print("[c211] start planet=%s t0=%.1f trade=x%.4f forced=%s cube_value_mult=%.2f capacity=%.0f carry=%.0f" % [
		Currencies.planet_id(), _t0, Hub.trade_mult(), str(_forced), Economy.stat("cube_value_mult"), Economy.stat("capacity"), Economy.stat("carry_stack")])


func _force() -> void:
	for id: String in _forced:
		GameState.upgrades[id] = int(_forced[id])
	Pace.sync_flags()


func _on_currency(id: String, _v: BigNum) -> void:
	if _sweeping or (id != "cubes" and id != "parts"):
		return
	_sweep(id)


func _sweep(id: String) -> void:
	var v := GameState.get_currency(id).to_float()
	if v <= 0.0:
		return
	_ledger[id] = float(_ledger[id]) + v
	_events[id] = int(_events[id]) + 1
	_sweeping = true
	GameState.currencies[id] = BigNum.zero()
	EventBus.currency_changed.emit(id, GameState.currencies[id])
	_sweeping = false


func _process(_d: float) -> void:
	if done:
		return
	var t := _now() - _t0
	if t >= _next:
		_next += 30.0
		var drift := false
		for id: String in _forced:
			drift = drift or GameState.level_of(id) != int(_forced[id])
		var row := {"t": snappedf(t, 0.1), "cubes": snappedf(float(_ledger.cubes), 0.01), "parts": snappedf(float(_ledger.parts), 0.01),
			"hexes": int(GameState.stats.get("hexes_cleaned", 0)), "bales": int(GameState.stats.get("cubes_made", 0)),
			"sold": int(GameState.stats.get("cubes_cashed", 0)), "dumps": int(GameState.stats.get("junk_dumps", 0)), "drift": drift}
		_trace.append(row)
		print("[c211] t=%.0fs earned %.1f money, %.1f Parts, hexes %d, bales %d, sold %d, dumps %d%s" % [t, row.cubes, row.parts, row.hexes, row.bales, row.sold, row.dumps, " LEVEL DRIFT" if drift else ""])
	if t >= minutes * 60.0:
		done = true
		var out := {"planet": Currencies.planet_id(), "minutes": minutes, "forced": _forced, "ledger": _ledger, "credit_events": _events,
			"trade": Hub.trade_mult(),
			"cubes_per_min": float(_ledger.cubes) / maxf(t / 60.0, 0.001), "parts_per_min": float(_ledger.parts) / maxf(t / 60.0, 0.001),
			"upgrades": GameState.upgrades.duplicate(), "stats": {"hexes": int(GameState.stats.get("hexes_cleaned", 0)),
				"cubes_made": int(GameState.stats.get("cubes_made", 0)), "cubes_cashed": int(GameState.stats.get("cubes_cashed", 0)),
				"junk_dumps": int(GameState.stats.get("junk_dumps", 0)), "robots_built": int(GameState.stats.get("robots_built", 0))},
			"trace": _trace}
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(out, "  "))
		print("[c211] DONE planet=%s %.1f min: %.1f money (%.1f/min), %.1f Parts (%.2f/min), upgrades %s" % [out.planet, t / 60.0, _ledger.cubes, out.cubes_per_min, _ledger.parts, out.parts_per_min, str(GameState.upgrades)])
		get_tree().quit()
