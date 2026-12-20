extends Node
## [O028] The "spent everything" floor in the real game: every time either currency rises, the
## whole balance is booked to an independent ledger and the wallet is set back to 0 (the player
## spends it at once on a cosmetic), so autoplay can never buy an upgrade and Lumi's income stays
## at its un-upgraded floor. Samples every 30 s of play; writes JSON and quits after N minutes.
## What runs: tools/autoplay.gd moving, scooping and selling on the real globe (no shopping can
## happen with an always-empty wallet), plus whatever crew the world has.

var done: bool = false
var minutes: float = 20.0
var out_path: String = ""
var _t0: float = -1.0
var _next: float = 0.0
var _ledger: Dictionary = {"cubes": 0.0, "parts": 0.0}
var _events: Dictionary = {"cubes": 0, "parts": 0}
var _trace: Array = []
var _sweeping: bool = false


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _ready() -> void:
	minutes = float(_arg("o028-minutes", "20"))
	out_path = _arg("o028-out", "user://o028.json")
	EventBus.currency_changed.connect(_on_currency)
	_sweep("cubes")
	_sweep("parts")
	_ledger = {"cubes": 0.0, "parts": 0.0}  # the starting balance is spent, not earned
	_t0 = _now()
	print("[o028] start planet=%s t0=%.1f trade=x%.4f hubs_woken=%d" % [Currencies.planet_id(), _t0, Hub.trade_mult(), int(GameState.stats.get("hubs_woken", 0))])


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
		var row := {"t": snappedf(t, 0.1), "cubes": snappedf(float(_ledger.cubes), 0.01), "parts": snappedf(float(_ledger.parts), 0.01),
			"hexes": int(GameState.stats.get("hexes_cleaned", 0)), "trade": Hub.trade_mult(),
			"robots": int(GameState.stats.get("robots_built", 0)), "upgrades": GameState.upgrades.size()}
		_trace.append(row)
		print("[o028] t=%.0fs earned %.1f cubes, %.1f Parts, hexes %d, trade x%.4f, upgrades %d" % [t, row.cubes, row.parts, row.hexes, row.trade, row.upgrades])
	if t >= minutes * 60.0:
		done = true
		var out := {"planet": Currencies.planet_id(), "minutes": minutes, "ledger": _ledger, "credit_events": _events,
			"cubes_per_min": float(_ledger.cubes) / maxf(t / 60.0, 0.001), "parts_per_min": float(_ledger.parts) / maxf(t / 60.0, 0.001),
			"upgrades": GameState.upgrades.duplicate(), "trace": _trace}
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(out, "  "))
		print("[o028] DONE planet=%s %.1f min: %.1f cubes (%.1f/min), %.1f Parts (%.2f/min), upgrades %s" % [out.planet, t / 60.0, _ledger.cubes, out.cubes_per_min, _ledger.parts, out.parts_per_min, str(GameState.upgrades)])
		get_tree().quit()
