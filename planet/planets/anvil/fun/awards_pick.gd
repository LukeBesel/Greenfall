extends RefCounted
## Who becomes robot of the shift, and why (awards.gd). Everything said about a robot is counted:
## the crew's own log of each robot (SphereCrew, u["log"]), and what awards.gd saw him do since the
## shift began (metres, a wall in front of him, time by Lumi, ..). No reason is ever made up.
##
## A record is one robot in numbers: {slot, name, role, <what>: number}. What each reason needs is
## in data/planets/anvil/fun/awards.json: "reasons" (of, who, min, max, jobs, first) and "also".

## What the shift's sheet keeps of each robot, in this order: the log as it was when the shift
## began, then what was seen since.
const LOGGED: Array[String] = ["bales", "hauled", "cells", "junk", "idle_s", "stall_s", "unstuck", "dumps"]
const SEEN: Array[String] = ["dist", "wall", "lumi", "far", "mates"]
const EVER: Array[String] = ["bales", "hauled", "cells", "junk", "idle_s", "unstuck", "planted", "watered", "refills"]


static func blank_row() -> Array:
	var row: Array = []
	row.resize(LOGGED.size() + SEEN.size())
	row.fill(0.0)
	return row


static func row_of(u: Dictionary) -> Array:
	var row: Array = blank_row()
	for k: int in LOGGED.size():
		row[k] = snappedf(float((u["log"] as Dictionary).get(LOGGED[k], 0.0)), 0.1)
	return row


## One robot in numbers. fresh: he joined during this shift.
static func record(u: Dictionary, row: Array, fresh: bool, fill: float) -> Dictionary:
	var out: Dictionary = {"slot": int(u["slot"]), "name": str(u["name"]), "role": str(u["role"]), "tier": float(u["tier"]),
		"fill": fill, "new": 1.0 if fresh else 0.0, "order": float(u["slot"])}
	var logged: Dictionary = u["log"]
	for k: int in LOGGED.size():
		out[LOGGED[k]] = maxf(0.0, float(logged.get(LOGGED[k], 0.0)) - float(row[k]))
	for k: int in SEEN.size():
		out[SEEN[k]] = float(row[LOGGED.size() + k])
	for what: String in EVER:
		out[what + "_ever"] = float(logged.get(what, 0.0))
	return out


## Every reason that is true of somebody: [{id, slot, value}]. A tie names nobody.
static func true_of(reasons: Array, records: Array, first: bool) -> Array:
	var out: Array = []
	for r: Dictionary in reasons:
		if first and not bool(r.get("first", false)):
			continue
		var of: String = r["of"]
		var row: Array = records
		if r.has("jobs"):
			row = records.filter(func(e: Dictionary) -> bool: return e["role"] in (r["jobs"] as Array))
		if str(r.get("who", "most")) == "least":  # whoever came halfway has the least of everything
			row = row.filter(func(e: Dictionary) -> bool: return float(e["new"]) < 1.0)
		if row.size() < int(r.get("among", 2)):
			continue
		row = row.duplicate()
		row.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a[of]) > float(b[of]))
		var at: int = 0
		match str(r.get("who", "most")):
			"least":
				at = row.size() - 1
			"middle":
				if row.size() % 2 == 0:
					continue
				at = row.size() >> 1
		var value: float = row[at][of]
		if value < float(r.get("min", -INF)) or value > float(r.get("max", INF)):
			continue
		if r.get("needs_new", false) and float(row[at]["new"]) < 1.0:
			continue
		var tied: bool = false
		for near: int in [at - 1, at + 1]:
			if near >= 0 and near < row.size() and absf(float(row[near][of]) - value) < float(r.get("clear", 0.5)):
				tied = true
		if not tied:
			out.append({"id": r["id"], "slot": int(row[at]["slot"]), "value": value})
	return out


## The next winner: {id, slot, value, line, also, pick}. last: the slot that just had it (never
## twice in a row). lately: ids of the last reasons, wanted: the slot Lumi put up himself (-1: none).
static func choose(cfg: Dictionary, records: Array, last: int, lately: Array, wanted: int, first: bool, rng: RandomNumberGenerator) -> Dictionary:
	var open: Array = records.filter(func(e: Dictionary) -> bool: return int(e["slot"]) != last)
	if open.is_empty():
		return {}
	var found: Array = true_of(cfg["reasons"], records, first).filter(func(f: Dictionary) -> bool: return int(f["slot"]) != last)
	var won: Dictionary = {}
	if wanted >= 0 and wanted != last and records.any(func(e: Dictionary) -> bool: return int(e["slot"]) == wanted):
		found = found.filter(func(f: Dictionary) -> bool: return int(f["slot"]) == wanted)
		won = {"id": "pick", "slot": wanted, "value": 0.0}
	var fresh: Array = found.filter(func(f: Dictionary) -> bool: return not f["id"] in lately)
	if not fresh.is_empty():
		found = fresh
	if not found.is_empty():
		won = found[rng.randi() % found.size()]
	elif won.is_empty():
		won = {"id": "here", "slot": int(open[rng.randi() % open.size()]["slot"]), "value": 0.0}
	won["pick"] = int(won["slot"]) == wanted
	won["line"] = rng.randi() % maxi(1, (reason(cfg, won["id"]).get("lines", []) as Array).size())
	for e: Dictionary in records:
		if int(e["slot"]) == int(won["slot"]):
			won["also"] = also(cfg, e, str(reason(cfg, won["id"]).get("kin", "")), first, rng)
	return won


static func reason(cfg: Dictionary, id: String) -> Dictionary:
	for r: Dictionary in (cfg["reasons"] as Array) + (cfg["plain"] as Array):
		if r["id"] == id:
			return r
	return (cfg["plain"] as Array)[0]


## A second true thing about him, of another kind than the reason itself ("" when there is none).
static func also(cfg: Dictionary, of: Dictionary, kin: String, first: bool, rng: RandomNumberGenerator) -> String:
	var fits: Array = (cfg["also"] as Array).filter(func(a: Dictionary) -> bool:
		if str(a["kin"]) == kin or (first and not bool(a.get("first", false))) or (a.has("jobs") and not of["role"] in (a["jobs"] as Array)):
			return false
		var v: float = of[a["of"]]
		return v >= float(a.get("min", -INF)) and v <= float(a.get("max", INF)))
	return "" if fits.is_empty() else str(fits[rng.randi() % fits.size()]["id"])


## The number behind a reason as the board prints it ("" for none).
static func note(r: Dictionary, value: float) -> String:
	if not r.has("note"):
		return ""
	var shown: float = value / 60.0 if str(r.get("unit", "")) == "min" else value
	return TranslationServer.translate(str(r["note"])) % str(maxi(1, roundi(shown)))
