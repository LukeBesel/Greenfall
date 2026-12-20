extends Object
## O181-O185 · Offline-capable stand-in for the GodotSteam singleton (no client, no network).
## Hand it to SteamService.attach(fake, false). Records every call in order so tests can compare
## the platform ledger with the save's achievement map.
##   stats_ready = false : Steamworks before the user's stats arrive: SetAchievement / SetStat fail,
##                         GetAchievement answers ret=false.
##   online = false      : StoreStats fails (offline, nothing reaches the backend).
##   increment_only      : stats Steamworks marks "increment only": a lower value is refused.

var stats_ready: bool = true
var online: bool = true
var increment_only: bool = false
var achieved: Dictionary = {}  # api name -> true (in the client's memory)
var stats: Dictionary = {}  # api name -> int / float
var sets: Dictionary = {}  # api name -> accepted setAchievement calls
var refused: Dictionary = {}  # api name -> refused setAchievement calls
var log: Array[String] = []  # every call, in order
var stored: int = 0
var stored_snapshots: Array[Dictionary] = []  # what each successful storeStats committed


func setAchievement(n: String) -> bool:
	log.append("set:" + n)
	if not stats_ready:
		refused[n] = int(refused.get(n, 0)) + 1
		return false
	sets[n] = int(sets.get(n, 0)) + 1
	achieved[n] = true
	return true


func getAchievement(n: String) -> Dictionary:
	log.append("get:" + n)
	return {"ret": stats_ready, "achieved": stats_ready and achieved.has(n)}


func setStatInt(n: String, v: int) -> bool:
	return _set_stat(n, v)


func setStatFloat(n: String, v: float) -> bool:
	return _set_stat(n, v)


func getStatInt(n: String) -> int:
	return int(stats.get(n, 0))


func getStatFloat(n: String) -> float:
	return float(stats.get(n, 0.0))


func _set_stat(n: String, v: Variant) -> bool:
	log.append("stat:%s=%s" % [n, str(v)])
	if not stats_ready:
		return false
	if increment_only and stats.has(n) and float(v) < float(stats[n]):
		return false
	stats[n] = v
	return true


func storeStats() -> bool:
	log.append("store")
	if not online or not stats_ready:
		return false
	stored += 1
	stored_snapshots.append({"achieved": achieved.duplicate(), "stats": stats.duplicate()})
	return true


func total_sets() -> int:
	var t: int = 0
	for k: String in sets:
		t += int(sets[k])
	return t


func set_order() -> Array[String]:
	var out: Array[String] = []
	for l: String in log:
		if l.begins_with("set:"):
			out.append(l.substr(4))
	return out
