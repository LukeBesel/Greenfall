extends RefCounted
## F163. Two computers editing one save offline, with wrong clocks, then syncing.
##
## A scenario (all seeded):
##   kind "turns"   A plays offline and syncs; B syncs, plays, syncs; A syncs. No fork: every
##                  alarm here is a false alarm and any loss is the clock's fault.
##   kind "fork"    A and B both play offline from the same save, then come online in a random
##                  order (first, second, first again). A true conflict: some loss or an alarm
##                  is unavoidable.
##   kind "one"     only A plays; A syncs, B syncs.
## Each computer's clock is wrong by a fixed error drawn from +-max_skew. A session plays 5 to
## 120 minutes, sets its own marker flag plus 0 to 2 other flags and sometimes raises an upgrade.
## With `prune` > 0 a session sometimes also REMOVES an old flag (what a newer build's migration
## does to retired flags: SaveManager.drop_ledger, drop_planting), so choices are not purely growing.
##
## Sync is one file, as SteamCloud.sync_dir treats it: the policy picks; "cloud" replaces the
## local copy, "local" replaces the cloud copy, "ask" keeps both and raises the alarm (the
## scenario stops there for that computer: the player has both branches in front of him).
## Lost progress = sessions whose marker flag is in neither computer's live save nor the cloud
## at the end, in minutes of play. Sessions kept by an alarm are not lost.

const Policies := preload("res://systems/fable/f163/policies.gd")
const HOUR := 3600.0


static func scenario(rng: RandomNumberGenerator, max_skew_s: float, prune: float = 0.0) -> Dictionary:
	var roll: float = rng.randf()
	var kind: String = "turns" if roll < 0.4 else ("fork" if roll < 0.8 else "one")
	var sc := {"kind": kind, "skew": {"A": rng.randf_range(-max_skew_s, max_skew_s), "B": rng.randf_range(-max_skew_s, max_skew_s)}, "steps": []}
	var st := {"t": 1796000000.0, "sid": 0}  # in a dictionary: a lambda copies plain locals
	var plays := func(dev: String, n: int) -> void:
		for i: int in n:
			st["t"] += exp(rng.randf_range(log(600.0), log(48.0 * HOUR)))  # 10 minutes to 2 days later
			sc["steps"].append({"do": "play", "dev": dev, "t": st["t"], "id": st["sid"], "minutes": rng.randi_range(5, 120),
				"flags": rng.randi_range(0, 2), "upgrade": rng.randf() < 0.4, "prune": rng.randf() < prune})
			st["sid"] += 1
	match kind:
		"turns":
			plays.call("A", rng.randi_range(1, 3))
			sc["steps"].append({"do": "sync", "dev": "A"})
			sc["steps"].append({"do": "sync", "dev": "B"})
			plays.call("B", rng.randi_range(1, 3))
			sc["steps"].append({"do": "sync", "dev": "B"})
			sc["steps"].append({"do": "sync", "dev": "A"})
		"fork":
			# Interleave the two computers' sessions in real time.
			var na: int = rng.randi_range(1, 3)
			var nb: int = rng.randi_range(1, 3)
			var order: Array = []
			for i: int in na:
				order.append("A")
			for i: int in nb:
				order.append("B")
			for i: int in range(order.size() - 1, 0, -1):
				var j: int = rng.randi_range(0, i)
				var tmp: String = order[i]
				order[i] = order[j]
				order[j] = tmp
			for dev: String in order:
				plays.call(dev, 1)
			var first: String = "A" if rng.randf() < 0.5 else "B"
			var second: String = "B" if first == "A" else "A"
			for dev: String in [first, second, first]:
				sc["steps"].append({"do": "sync", "dev": dev})
		"one":
			plays.call("A", rng.randi_range(1, 3))
			sc["steps"].append({"do": "sync", "dev": "A"})
			sc["steps"].append({"do": "sync", "dev": "B"})
	return sc


static func start_save() -> Dictionary:
	return {"flags": {"start": true}, "upgrades": {}, "stats": {"time_played": 600.0}, "saved_unix": 1796000000.0,
		"cloud_sync": {"rev": "r0", "base": "r0"}}


static func play(save: Dictionary, step: Dictionary, skew: float) -> void:
	save["flags"]["s_%d" % int(step["id"])] = true
	for i: int in int(step["flags"]):
		save["flags"]["f_%d_%d" % [int(step["id"]), i]] = true
	if bool(step["upgrade"]):
		save["upgrades"]["scoop"] = float(save["upgrades"].get("scoop", 0.0)) + 1.0
	if bool(step["prune"]):
		for k: String in save["flags"]:
			if k.begins_with("f_"):
				save["flags"].erase(k)
				break
	save["stats"]["time_played"] = float(save["stats"]["time_played"]) + float(step["minutes"]) * 60.0
	save["saved_unix"] = float(step["t"]) + skew
	save["cloud_sync"]["rev"] = "s%d" % int(step["id"])


## Runs one scenario under one policy. Returns {alarm, false_alarm, lost_minutes, lost_sessions,
## fork, picks}.
static func run(sc: Dictionary, policy: String, window_s: float = 86400.0) -> Dictionary:
	var dev := {"A": start_save(), "B": start_save()}
	var cloud: Dictionary = start_save()
	var asked := {"A": false, "B": false}
	var kept: Array = []  # copies preserved by an alarm
	var minutes: Dictionary = {}
	var picks: Array = []
	for step: Dictionary in sc["steps"]:
		var d: String = step["dev"]
		if str(step["do"]) == "play":
			minutes[int(step["id"])] = int(step["minutes"])
			play(dev[d], step, float(sc["skew"][d]))
			continue
		if asked[d]:
			continue  # waiting for the player's choice
		var pick: String = Policies.decide(policy, dev[d], cloud, window_s)
		picks.append(d + ":" + pick)
		match pick:
			"cloud":
				dev[d] = cloud.duplicate(true)
				dev[d]["cloud_sync"]["base"] = str(cloud["cloud_sync"]["rev"])
			"local":
				cloud = (dev[d] as Dictionary).duplicate(true)
				dev[d]["cloud_sync"]["base"] = str(dev[d]["cloud_sync"]["rev"])
				cloud["cloud_sync"]["base"] = str(cloud["cloud_sync"]["rev"])
			"ask":
				asked[d] = true
				kept.append((dev[d] as Dictionary).duplicate(true))
				kept.append(cloud.duplicate(true))
	var alarm: bool = asked["A"] or asked["B"]
	var lost_minutes: int = 0
	var lost_sessions: int = 0
	for id: int in minutes:
		var key: String = "s_%d" % id
		var found: bool = dev["A"]["flags"].has(key) or dev["B"]["flags"].has(key) or cloud["flags"].has(key)
		for k: Dictionary in kept:
			found = found or k["flags"].has(key)
		# A session that only one computer still holds live, with the cloud and the other on a
		# different branch, is not lost yet but is not safe either; count only what is in no copy.
		if not found:
			lost_minutes += int(minutes[id])
			lost_sessions += 1
	var fork: bool = str(sc["kind"]) == "fork"
	return {"alarm": alarm, "false_alarm": alarm and not fork, "lost_minutes": lost_minutes, "lost_sessions": lost_sessions, "fork": fork, "picks": picks,
		"played_minutes": _sum(minutes), "A": dev["A"], "B": dev["B"], "cloud": cloud}


static func _sum(m: Dictionary) -> int:
	var t: int = 0
	for k: int in m:
		t += int(m[k])
	return t


## Totals for `n` scenarios from one seed.
static func sweep(policy: String, seed: int, n: int, max_skew_s: float, prune: float = 0.0, window_s: float = 86400.0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := {"n": n, "forks": 0, "alarms": 0, "false_alarms": 0, "silent_fork_losses": 0, "lost_minutes": 0, "lost_minutes_no_fork": 0, "played_minutes": 0, "scenarios_with_loss": 0}
	for i: int in n:
		var sc: Dictionary = scenario(rng, max_skew_s, prune)
		var r: Dictionary = run(sc, policy, window_s)
		out["forks"] += 1 if r["fork"] else 0
		out["alarms"] += 1 if r["alarm"] else 0
		out["false_alarms"] += 1 if r["false_alarm"] else 0
		out["lost_minutes"] += int(r["lost_minutes"])
		out["played_minutes"] += int(r["played_minutes"])
		out["scenarios_with_loss"] += 1 if int(r["lost_minutes"]) > 0 else 0
		if not r["fork"]:
			out["lost_minutes_no_fork"] += int(r["lost_minutes"])
		elif not r["alarm"] and int(r["lost_minutes"]) > 0:
			out["silent_fork_losses"] += 1
	return out
