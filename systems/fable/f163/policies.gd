extends RefCounted
## F163 prototype. Conflict policies for one save file that exists locally and in the cloud.
## Each answers "local" (upload mine), "cloud" (take theirs), "same", or "ask" (a conflict
## alarm: keep both copies and let the player choose; nothing is overwritten).
##
##   stamp      today's rule: SteamCloud.pick_newer on saved_unix (the real function).
##   window     conservative on time: ask whenever the two stamps are closer than `window_s`,
##              otherwise the newer stamp. Safe when window_s >= the largest clock error.
##   playtime   no clock: the copy with more stats.time_played wins, never asks.
##   choices    no clock: the F161 detector. If one copy has everything the other has, it wins;
##              if each has something the other lacks (a fork), ask.
##   lineage    no clock: each copy remembers which cloud revision it started from
##              (two new save fields, `rev` and `base`, under "cloud_sync"). If the cloud is
##              still the revision I started from, mine is its child: upload. If I have not
##              played since I synced, take theirs. Otherwise both moved: ask.
##
## Only `stamp` exists in the game. `lineage` needs the two fields written by the save code and
## by sync (docs/fable/F163.md); the others need nothing new in the save.

const Loss := preload("res://systems/fable/f161/loss_detector.gd")
const ALL: Array[String] = ["stamp", "window", "playtime", "choices", "lineage"]


static func decide(policy: String, local: Dictionary, cloud: Dictionary, window_s: float = 86400.0) -> String:
	if local.is_empty() and cloud.is_empty():
		return "same"
	if cloud.is_empty():
		return "local"
	if local.is_empty():
		return "cloud"
	var lt: float = float(local.get("saved_unix", 0.0))
	var ct: float = float(cloud.get("saved_unix", 0.0))
	match policy:
		"stamp":
			return SteamCloud.pick_newer(true, lt, true, ct)
		"window":
			if _rev(local) != "" and _rev(local) == _rev(cloud):
				return "same"
			if absf(lt - ct) < window_s and not _equal_choices(local, cloud):
				return "ask"
			return SteamCloud.pick_newer(true, lt, true, ct)
		"playtime":
			var lp: float = float(local.get("stats", {}).get("time_played", 0.0))
			var cp: float = float(cloud.get("stats", {}).get("time_played", 0.0))
			return "cloud" if cp > lp else "local"
		"choices":
			var dv: Dictionary = Loss.diverged(local, cloud)
			var mine: bool = not (dv["only_a"] as Dictionary).is_empty()
			var theirs: bool = not (dv["only_b"] as Dictionary).is_empty()
			if mine and theirs:
				return "ask"
			return "cloud" if theirs else "local"
		"lineage":
			if _rev(local) == _rev(cloud):
				return "same"
			if _rev(cloud) == _base(local):
				return "local"
			if _rev(local) == _base(local):
				return "cloud"
			return "ask"
	return "ask"


static func _equal_choices(a: Dictionary, b: Dictionary) -> bool:
	var dv: Dictionary = Loss.diverged(a, b)
	return (dv["only_a"] as Dictionary).is_empty() and (dv["only_b"] as Dictionary).is_empty()


static func _rev(d: Dictionary) -> String:
	return str(d.get("cloud_sync", {}).get("rev", ""))


static func _base(d: Dictionary) -> String:
	return str(d.get("cloud_sync", {}).get("base", ""))
