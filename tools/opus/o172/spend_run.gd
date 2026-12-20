extends Node
## [O172] A novice who spends every Part before the first mandatory Bay.
## The shipped autoplay bot plays (tools/autoplay.gd). The moment the card first names the Bot Bay
## (objective "bench2"), the runner spends:
##   spend   : every Parts-priced yard build the workbench lists as buyable, through the real
##             YardBuilds.build (generator 300c+15P, lamps 450c+25P, Glim 80c+25P when flagged),
##             in the cheapest-Parts-first order, repeated until none is buyable (earned play)
##   zero    : as spend, then any Parts still left are removed (fixture: the floor a novice
##             can reach only with sinks this SHA does not offer before the Bay)
##   control : nothing
## Every 5 s of play it records cubes, Parts, the card, robots built and hexes. It records the
## time from the spend to: Parts >= Scoopie's Parts, cubes+Parts >= the Scoopie bill, first robot.

var done: bool = false
var mode: String = "control"
var minutes: float = 25.0
var out_path: String = ""
var w: Node
var _next: float = 0.0
var _trace: Array = []
var _events: Array = []
var _spent_at: float = -1.0
var _spent: Dictionary = {}
var _marks: Dictionary = {}
var _last_card: String = ""


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	mode = _arg("o172-mode", "control")
	minutes = float(_arg("o172-minutes", "25"))
	out_path = _arg("o172-out", "user://o172.json")
	w = get_tree().current_scene
	EventBus.robot_built.connect(func(n: String) -> void: _ev("robot", n))
	print("[o172] mode %s, %.0f min, t0 %.1f" % [mode, minutes, _now()])


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _ev(kind: String, what: String) -> void:
	_events.append({"t": snappedf(_now(), 0.1), "kind": kind, "what": what})
	print("[o172] t=%.1f %s %s" % [_now() / 60.0, kind, what])


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _hub_level() -> int:
	return int(GameState.world.get("hub_level", 1))


func _can_spend() -> bool:
	for id: String in (YardBuilds.cfg().get("builds", {}) as Dictionary).keys():
		var cost: Dictionary = YardBuilds.def(id).get("cost", {})
		if float(cost.get("parts", 0.0)) > 0.0 and not YardBuilds.built(id) and YardBuilds.block_reason(id, _hub_level()) == "":
			return true
	return false


func _spend_all() -> void:
	var p0 := _parts()
	var c0 := _cubes()
	var bought: Array = []
	var again := true
	while again:
		again = false
		var ids: Array = []
		for id: String in (YardBuilds.cfg().get("builds", {}) as Dictionary).keys():
			var cost: Dictionary = YardBuilds.def(id).get("cost", {})
			if float(cost.get("parts", 0.0)) <= 0.0 or YardBuilds.built(id):
				continue
			if YardBuilds.block_reason(id, _hub_level()) == "":
				ids.append(id)
		ids.sort_custom(func(a: String, b: String) -> bool:
			return float(YardBuilds.def(a).cost.parts) < float(YardBuilds.def(b).cost.parts))
		for id: String in ids:
			if YardBuilds.build(id, _hub_level()):
				bought.append(id)
				again = true
				break
	var left := _parts()
	if mode == "zero" and left > 0.0 and _spent_at < 0.0:
		GameState.currencies["parts"] = BigNum.from_float(0.0)
	if bought.is_empty() and _parts() == p0:
		return
	_spent = {"bought": bought, "parts_before": p0, "parts_after_builds": left, "parts_after": _parts(),
		"cubes_before": c0, "cubes_after": _cubes()}
	if _spent_at < 0.0:
		_spent_at = _now()
	_ev("spend", JSON.stringify(_spent))


func _process(_d: float) -> void:
	if done or w == null:
		return
	var t: float = _now()
	var ob: Objectives = w.get("objectives") as Objectives
	var card: Dictionary = ob.current() if ob else {}
	var cid: String = str(card.get("id", ""))
	if cid != _last_card:
		_ev("card", cid)
		_last_card = cid
	# The novice spends every Part a yard build can take from the moment one is buyable
	# until the Bot Bay stands (greedy, re-checked every frame).
	if mode != "control" and BenchTiers.tier() < 2:
		if _can_spend():
			_spend_all()
	if not _marks.has("bench2") and cid == "bench2":
		_marks["bench2"] = snappedf(t / 60.0, 0.01)
		_marks["parts_at_bench2"] = _parts()
		_marks["cubes_at_bench2"] = snappedf(_cubes(), 0.1)
	var bay: Dictionary = _bay_cost()
	if _marks.has("bench2") and not _marks.has("bay_parts_ok") and _parts() >= float(bay.get("parts", 35.0)):
		_marks["bay_parts_ok"] = snappedf(t / 60.0, 0.01)
	if BenchTiers.tier() >= 2 and not _marks.has("bay_built"):
		_marks["bay_built"] = snappedf(t / 60.0, 0.01)
		_marks["parts_after_bay"] = _parts()
	if not _marks.has("robot1") and int(GameState.stats.get("robots_built", 0)) >= 1:
		_marks["robot1"] = snappedf(t / 60.0, 0.01)
	if not _marks.has("robot2") and int(GameState.stats.get("robots_built", 0)) >= 2:
		_marks["robot2"] = snappedf(t / 60.0, 0.01)
	if not _marks.has("hex10") and cid == "hex10":
		_marks["hex10"] = snappedf(t / 60.0, 0.01)
	if t < _next:
		return
	_next = t + 5.0
	_trace.append({"t": snappedf(t, 0.1), "cubes": snappedf(_cubes(), 0.01), "parts": snappedf(_parts(), 0.01), "card": cid,
		"robots": int(GameState.stats.get("robots_built", 0)), "hexes": int(GameState.stats.get("hexes_cleaned", 0))})
	if t >= minutes * 60.0 or _marks.has("hex10"):
		_finish()


func _bill() -> Dictionary:
	var fl: Fleet = w.get("fleet") as Fleet
	if fl:
		return {"cubes": fl.build_cost("scoopie").to_float(), "parts": fl.build_parts("scoopie").to_float()}
	return {"cubes": float(Economy.robots.scoopie.cost), "parts": float(Economy.robots.scoopie.parts)}


var _bay_def: Dictionary = {}


func _bay_cost() -> Dictionary:
	if _bay_def.is_empty():
		var tiers: Array = Economy.read_json("res://data/workbench.json").get("tiers", [])
		_bay_def = (tiers[1] as Dictionary).get("cost", {}) if tiers.size() > 1 else {"cubes": 180, "parts": 35}
	return _bay_def


func _finish() -> void:
	done = true
	var res := {"mode": mode, "minutes": minutes, "spent_at_min": snappedf(_spent_at / 60.0, 0.01), "spent": _spent, "marks": _marks,
		"bill": _bill(), "bay": _bay_cost(), "trace": _trace, "events": _events}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(res))
	f.close()
	print("[o172] RESULT mode=%s spent_at=%.2f min spent=%s marks=%s bill=%s" % [mode, _spent_at / 60.0, JSON.stringify(_spent), JSON.stringify(_marks), _bill()])
	get_tree().quit()
