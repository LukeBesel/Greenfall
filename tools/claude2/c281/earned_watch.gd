extends SceneTree
## C281 (docs/claude2/C281.md): earned backlog watcher. Boots the shipped game (scenes/boot.tscn)
## with the caller's flags (normally --fresh --orbit --no-intro --autoplay --time-scale=8), lets the
## production AutoplayBot earn and buy its own robots through the Bot Bay / Fabricator, and every
## --c281-every game seconds prints one "[c281] {json}" line with the live crew: robots per type
## and hub, loose bales (crew.bales) per hub, the oldest loose bale's age, the bales made / hauled
## so far (robot logs), crew cash, and the production "needs a Haul Bug" hint (CrewTalk thresholds).
## Nothing is spawned, granted or forced: every robot was bought by the bot with earned currency.
##
## godot --headless --path . -s res://tools/claude2/c281/earned_watch.gd -- --fresh --orbit --no-intro \
##     --autoplay --time-scale=8 --save-dir=c281e --c281-every=60 --c281-until=5400 [--c281-wall=2400]

var _so: Node = null
var _t0: int = 0
var _next: float = 0.0
var _born: Dictionary = {}  # bale id -> game time first seen
var _gs: Node = null
var _first: Dictionary = {}  # type -> game time first owned
var _peak := 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	_next = _arg_f("c281-every", 60.0)
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if _gs == null:
		_gs = root.get_node_or_null("GameState")
	if Time.get_ticks_msec() - _t0 > int(_arg_f("c281-wall", 2400.0) * 1000.0):
		print("[c281] WALL_LIMIT t=%.0f" % _now())
		quit(0)
		return true
	if _so == null:
		_so = _find_slice(root)
		return false
	var crews: Variant = _so.get("crews")
	if crews == null or crews.get("crew") == null:
		return false
	var crew: Node = crews.get("crew")
	var t := _now()
	var bales: Array = crew.get("bales")
	for b: Dictionary in bales:
		if not _born.has(int(b["id"])):
			_born[int(b["id"])] = t
	_peak = maxi(_peak, bales.size())
	if t >= _next:
		_next += _arg_f("c281-every", 60.0)
		_sample(crew, t)
	if t >= _arg_f("c281-until", 5400.0):
		print("[c281] DONE t=%.0f wall_s=%.0f peak=%d" % [t, (Time.get_ticks_msec() - _t0) / 1000.0, _peak])
		quit(0)
		return true
	return false


func _now() -> float:
	return float((_gs.get("stats") as Dictionary).get("time_played", 0.0)) if _gs else 0.0


func _sample(crew: Node, t: float) -> void:
	var by_type: Dictionary = {}
	var by_hub: Dictionary = {}
	var made := 0
	var hauled := 0
	var aboard := 0
	for u: Dictionary in crew.call("robots"):
		var ty := str(u["type"])
		by_type[ty] = int(by_type.get(ty, 0)) + 1
		var h := str(int(u["hub"]))
		if not by_hub.has(h):
			by_hub[h] = {}
		by_hub[h][ty] = int(by_hub[h].get(ty, 0)) + 1
		made += int(u["log"]["bales"])
		hauled += int(u["log"]["hauled"])
		aboard += (u.get("carry", []) as Array).size()
		if not _first.has(ty):
			_first[ty] = t
	var bales: Array = crew.get("bales")
	var oldest := 0.0
	var per_hub: Dictionary = {}
	var claimed := 0
	for b: Dictionary in bales:
		oldest = maxf(oldest, t - float(_born.get(int(b["id"]), t)))
		var hb := str(crew.call("nearest_hub", (crew.get("grid") as SphereGrid).centers[int(b["cell"])]))
		per_hub[hb] = int(per_hub.get(hb, 0)) + 1
		if str(b.get("claimed", "")) != "":
			claimed += 1
	var waiting: Dictionary = {}
	var hint: Dictionary = {}
	for h: int in crew.get("hubs"):
		var w: int = int(crew.call("bales_waiting", h))
		if w <= 0:
			continue
		waiting[str(h)] = w
		var H := 0
		for u: Dictionary in crew.call("hub_robots", h):
			if str(u["role"]) == "haul":
				H += 1
		hint[str(h)] = w >= 6 + 14 * H
	var cur: Dictionary = {}
	for c: String in ["cubes", "parts", "seeds"]:
		var gs_cur: Variant = _gs.call("get_currency", c)
		cur[c] = snappedf(float(gs_cur.call("to_float")), 0.01) if gs_cur != null else 0.0
	var row := {"t": t, "wall_s": snappedf((Time.get_ticks_msec() - _t0) / 1000.0, 0.1), "robots": by_type, "by_hub": by_hub,
		"bales": bales.size(), "claimed": claimed, "per_hub": per_hub, "waiting": waiting, "hint": hint, "oldest_s": snappedf(oldest, 1.0),
		"made": made, "hauled": hauled, "aboard": aboard, "cashed": snappedf(float(crew.get("cashed")), 0.01), "cur": cur,
		"cleaned": int(crew.call("cells_cleaned")), "first": _first, "lumi_hub": int(crew.get("hub_cell"))}
	print("[c281] " + JSON.stringify(row))


func _find_slice(n: Node) -> Node:
	var sc: Script = n.get_script()
	if sc and sc.get_global_name() == &"SliceOrbit":
		return n
	for c: Node in n.get_children():
		var r: Node = _find_slice(c)
		if r:
			return r
	return null


func _arg_f(key: String, def: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return float(a.split("=")[1])
	return def
