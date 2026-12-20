extends Node
## [O173] Books every rise of Parts and cubes to its source in the real game (first script frame
## outside the wallet, BigNum and RobotParts; get_stack needs a debug build). Every 60 s of play it
## records both balances, the fleet by type, the stations and the per-source totals.
## Optional (--o173-idle-after=M): from game minute M Lumi stops (no input), so only automation
## and passive income remain. Writes JSON and quits after --o173-minutes.

var done: bool = false
var minutes: float = 45.0
var idle_after: float = -1.0
var out_path: String = ""
var w: Node
var _next: float = 0.0
var _trace: Array = []
var _src: Dictionary = {"parts": {}, "cubes": {}}
var _last: Dictionary = {}
var _idle: bool = false


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	minutes = float(_arg("o173-minutes", "45"))
	idle_after = float(_arg("o173-idle-after", "-1"))
	out_path = _arg("o173-out", "user://o173.json")
	w = get_tree().current_scene
	if _arg("o173-arrival", "") == "1":
		_arrive()
	for id: String in ["parts", "cubes"]:
		_last[id] = GameState.get_currency(id).to_float()
	EventBus.currency_changed.connect(_on_cur)
	print("[o173] %.0f min, idle_after %.1f, t0 %.1f" % [minutes, idle_after, _now()])


## A direct --orbit-planet boot skips the rocket arrival: apply the real package and roll the
## kit robots out of the start depot as late_director._arrive_new_world does.
func _arrive() -> void:
	var k := Homeward.planet_index(BotFabricator.planet_of(w))
	var kit := Homeward.apply_arrival(k)
	var bots: Array = (GameState.flags.get("late_start_robots", []) as Array).duplicate()
	GameState.flags.erase("late_start_robots")
	var fl: Object = w.get("fleet")
	var n := 0
	for i: int in bots.size():
		if fl and fl.has_method("spawn_kit") and not (fl.call("spawn_kit", str(bots[i]), "Kit-%d" % i) as Dictionary).is_empty():
			n += 1
	print("[o173] arrival planet %d kit %s robots %d" % [k, kit.keys(), n])
	if idle_after == 0.0:
		pass


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _on_cur(id: String, _v: Variant) -> void:
	if not _src.has(id):
		return
	var now := GameState.get_currency(id).to_float()
	var d: float = now - float(_last[id])
	_last[id] = now
	if d <= 0.0:
		return
	var src := "?"
	for fr: Dictionary in get_stack():
		var f := str(fr.get("source", ""))
		if f.contains("GameState") or f.contains("o173") or f.contains("big_num") or f.contains("robot_parts") or f.contains("currencies") or f.contains("EventBus"):
			continue
		src = "%s:%s" % [f.get_file().get_basename(), str(fr.get("function", ""))]
		break
	var book: Dictionary = _src[id]
	book[src] = float(book.get(src, 0.0)) + d


func _fleet() -> Dictionary:
	var out: Dictionary = {}
	var fl: Object = w.get("fleet")
	var crew: Object = fl.get("crew") if fl else null
	if crew and crew.has_method("robots"):
		for u: Dictionary in crew.call("robots"):
			var t := str(u.get("type", "?"))
			out[t] = int(out.get(t, 0)) + 1
	return out


func _process(_d: float) -> void:
	if done or w == null:
		return
	var t: float = _now()
	if idle_after >= 0.0 and not _idle and t >= idle_after * 60.0:
		_idle = true
		var p: Patch = w.get("patch") as Patch
		p.input = SphereInput.new()
		w.set("bot", null)
		print("[o173] t=%.1f Lumi stops" % (t / 60.0))
	if t < _next:
		return
	_next = t + 60.0
	var row := {"t": snappedf(t / 60.0, 0.01), "parts": snappedf(GameState.get_currency("parts").to_float(), 0.1),
		"cubes": snappedf(GameState.get_currency("cubes").to_float(), 0.1), "fleet": _fleet(),
		"src": _src.duplicate(true), "hexes": int(GameState.stats.get("hexes_cleaned", 0)),
		"recycled": int(GameState.stats.get("bales_recycled", 0)), "far": Hub.far_restored(), "idle": _idle}
	_trace.append(row)
	print("[o173] t=%.1f parts=%.0f cubes=%.0f fleet=%s recycled=%d far=%d" % [row.t, row.parts, row.cubes, row.fleet, row.recycled, row.far])
	if t >= minutes * 60.0:
		_finish()


func _finish() -> void:
	done = true
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"minutes": minutes, "idle_after": idle_after, "trace": _trace, "src": _src}))
	f.close()
	print("[o173] SRC parts %s" % JSON.stringify(_src.parts))
	print("[o173] SRC cubes %s" % JSON.stringify(_src.cubes))
	print("[o173] RESULT wrote %s" % out_path)
	get_tree().quit()
