extends Node
## [O175] Objective downtime after the first hour on Verdance, by crew investment strategy.
## The shipped autoplay bot plays from a fresh game; the runner logs every card change (id, type,
## text) with stats.time_played, and every 30 s cubes, Parts, robots built and alive, hexes, far
## bases. Strategies (--o175-mode):
##   optim : tools/autoplay.gd as shipped (it hires robots and buys stations as it sees fit)
##   lean  : the card-only shopper (O022 novice_bot.gd): robots only when a card names one
##   crew  : optim until game minute 60, then Lumi stops (no input): the crew alone moves the card
## Downtime = time a card stays current; reported for cards current at or after minute 60.

var done: bool = false
var mode: String = "optim"
var minutes: float = 120.0
var out_path: String = ""
var w: Node
var _next: float = 0.0
var _trace: Array = []
var _cards: Array = []
var _last_card: String = ""
var _idle: bool = false
## --o175-bridge=S: the shipped autoplay bot never uses the Wend Bridge controls. While Lumi is
## active, S game seconds after "Repair the Wend Bridge" becomes the card (a walking allowance),
## press the real interaction (Bellford.inst.use(), the same call the E prompt makes). 0 = off.
var bridge_s: float = 0.0
var _bridge_seen: float = -1.0


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	mode = _arg("o175-mode", "optim")
	minutes = float(_arg("o175-minutes", "120"))
	bridge_s = float(_arg("o175-bridge", "0"))
	out_path = _arg("o175-out", "user://o175.json")
	w = get_tree().current_scene
	if mode == "lean":
		var nb: AutoplayBot = (load("res://tools/opus/o175/novice_bot.gd") as Script).new(w)
		nb.world_space = true
		(w.get("patch") as Patch).input = nb
		w.set("bot", nb)
	print("[o175] mode %s, %.0f min" % [mode, minutes])


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _process(_d: float) -> void:
	if done or w == null:
		return
	var t := _now()
	if mode == "crew" and not _idle and t >= 3600.0:
		_idle = true
		(w.get("patch") as Patch).input = SphereInput.new()
		w.set("bot", null)
		print("[o175] t=%.1f Lumi stops" % (t / 60.0))
	var ob: Objectives = w.get("objectives") as Objectives
	var card: Dictionary = ob.current() if ob else {}
	var cid := str(card.get("id", ""))
	if cid != _last_card:
		_cards.append({"t": snappedf(t / 60.0, 0.01), "id": cid, "type": str(card.get("type", "")), "text": str(card.get("text", ""))})
		print("[o175] t=%.2f card %s (%s) %s" % [t / 60.0, cid, str(card.get("type", "")), str(card.get("text", ""))])
		_last_card = cid
	if bridge_s > 0.0 and not _idle and cid == "wend_repair":
		if _bridge_seen < 0.0:
			_bridge_seen = t
		elif t - _bridge_seen >= bridge_s and Bellford.inst != null and not Bellford.bridge_fixed():
			var before := GameState.get_currency("parts").to_float()
			Bellford.inst.use()
			print("[o175] t=%.2f bridge use(): fixed=%s parts %.0f -> %.0f" % [t / 60.0, Bellford.bridge_fixed(), before, GameState.get_currency("parts").to_float()])
			_bridge_seen = t  # retry after another allowance if the press was refused
	if t < _next:
		return
	_next = t + 30.0
	var fl: Object = w.get("fleet")
	_trace.append({"t": snappedf(t / 60.0, 0.01), "cubes": snappedf(GameState.get_currency("cubes").to_float(), 1.0),
		"parts": snappedf(GameState.get_currency("parts").to_float(), 1.0), "card": cid,
		"built": int(GameState.stats.get("robots_built", 0)), "robots": int(fl.call("robot_total")) if fl and fl.has_method("robot_total") else -1,
		"hexes": int(GameState.stats.get("hexes_cleaned", 0)), "far": Hub.far_restored(), "hub_level": int(GameState.world.get("hub_level", 1))})
	if int(t) % 600 < 30:
		var r: Dictionary = _trace[-1]
		print("[o175] t=%.1f cubes=%.0f parts=%.0f robots=%d hexes=%d far=%d card=%s" % [r.t, r.cubes, r.parts, r.robots, r.hexes, r.far, cid])
	if t >= minutes * 60.0:
		_finish()


func _finish() -> void:
	done = true
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"mode": mode, "minutes": minutes, "trace": _trace, "cards": _cards}))
	f.close()
	print("[o175] RESULT mode=%s cards=%d last=%s" % [mode, _cards.size(), _last_card])
	get_tree().quit()
