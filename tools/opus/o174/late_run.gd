extends Node
## [O174] Late-world progression with no discretionary purchases versus every available tool.
## Boot a later planet directly (--orbit-planet=P --autoplay), apply the real arrival package
## (Homeward.apply_arrival + SphereFleet.spawn_kit, as late_director does), then one of:
##   novice : the card-only shopper (novice_bot.gd from O022): buys only what the card names
##   optim  : tools/autoplay.gd as shipped (its own purchases)
##   tools  : as optim, plus every unlocked Lumi tool (workbench "patch" tab) set to its max level
##            at landing (fixture: tools travel between worlds and were bought earlier, O026)
## Records each game minute: stored planet %, hexes, card id, cubes, Parts, fleet size, tools.

var done: bool = false
var mode: String = "optim"
var minutes: float = 40.0
var out_path: String = ""
var w: Node
var _next: float = 0.0
var _trace: Array = []
var _cards: Array = []
var _last_card: String = ""
var _k: int = 0
var _tools: Dictionary = {}


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	mode = _arg("o174-mode", "optim")
	minutes = float(_arg("o174-minutes", "40"))
	out_path = _arg("o174-out", "user://o174.json")
	w = get_tree().current_scene
	_k = Homeward.planet_index(BotFabricator.planet_of(w))
	var kit := Homeward.apply_arrival(_k)
	var bots: Array = (GameState.flags.get("late_start_robots", []) as Array).duplicate()
	GameState.flags.erase("late_start_robots")
	var fl: Object = w.get("fleet")
	var n := 0
	for i: int in bots.size():
		if fl and fl.has_method("spawn_kit") and not (fl.call("spawn_kit", str(bots[i]), "Kit-%d" % i) as Dictionary).is_empty():
			n += 1
	if mode == "tools":
		for id: String in Economy.upgrade_order:
			var u: Dictionary = Economy.upgrade_defs[id]
			if str(u.get("tab", "")) != "patch" or not Economy.is_unlocked(id):
				continue
			GameState.upgrades[id] = int(u.get("max_level", 1))
			_tools[id] = GameState.upgrades[id]
	if mode == "novice":
		var nb: AutoplayBot = (load("res://tools/opus/o174/novice_bot.gd") as Script).new(w)
		nb.world_space = true
		(w.get("patch") as Patch).input = nb
		w.set("bot", nb)
	print("[o174] mode %s planet %d robots %d kit %s tools %s" % [mode, _k, n, kit.keys(), _tools])


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _process(_d: float) -> void:
	if done or w == null:
		return
	var t := _now()
	var ob: Objectives = w.get("objectives") as Objectives
	var card: Dictionary = ob.current() if ob else {}
	var cid := str(card.get("id", ""))
	if cid != _last_card:
		_cards.append({"t": snappedf(t / 60.0, 0.01), "id": cid, "text": str(card.get("text", ""))})
		print("[o174] t=%.2f card %s %s" % [t / 60.0, cid, str(card.get("text", ""))])
		_last_card = cid
	if t < _next:
		return
	_next = t + 60.0
	var fl: Object = w.get("fleet")
	var row := {"t": snappedf(t / 60.0, 0.01), "pct": snappedf(Homeward.stored_pct(_k) * 100.0, 0.01),
		"hexes": int(GameState.stats.get("hexes_cleaned", 0)), "cubes": snappedf(GameState.get_currency("cubes").to_float(), 1.0),
		"parts": snappedf(GameState.get_currency("parts").to_float(), 1.0), "card": cid,
		"robots": int(fl.call("robot_total")) if fl and fl.has_method("robot_total") else -1, "far": Hub.far_restored(),
		"upgrades": GameState.upgrades.duplicate()}
	_trace.append(row)
	print("[o174] t=%.1f pct=%.2f hexes=%d cubes=%.0f parts=%.0f robots=%d far=%d card=%s" % [row.t, row.pct, row.hexes, row.cubes, row.parts, row.robots, row.far, cid])
	if t >= minutes * 60.0:
		_finish()


func _finish() -> void:
	done = true
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"mode": mode, "planet": _k, "minutes": minutes, "tools": _tools, "trace": _trace, "cards": _cards}))
	f.close()
	var last: Dictionary = _trace[-1] if not _trace.is_empty() else {}
	print("[o174] RESULT mode=%s planet=%d pct=%s hexes=%s robots=%s far=%s cards=%d" % [mode, _k, last.get("pct"), last.get("hexes"), last.get("robots"), last.get("far"), _cards.size()])
	get_tree().quit()
