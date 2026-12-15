extends RefCounted
## [F083] A scanner-bot prototype: a robot that follows the cleaners over finished hexes
## and deals with the buried robot parts there. Isolated; not a robot type in the game,
## not in any table, not wired. It exists to be compared with unlocking the Skimmer next.
##
## What it does with a part is the design question, so it is a policy:
##   DIG_ALL     digs up every part (pays the Parts, nothing is left for Lumi)
##   DIG_COMMON  digs Rusty and Worn parts, marks Restored and better for Lumi
##   MARK_ONLY   digs nothing; every part it passes is marked for Lumi
## A dig goes through the F082 claim, so a part pays once whoever takes it.
##
## Timing uses the game's own numbers: the cleaners' pickup rate (CrewRate.unit_rate),
## SphereWork's units per land and lake hex, robot speeds from data/robots.json, the
## detector's dig time, and the hex spacing of the grid. The scanner's own speed is the
## Skimmer's (1.8 m/s) so the two are compared like for like.

const PartLedger := preload("res://systems/fable/f082/part_ledger.gd")

const DIG_ALL := "dig_all"
const DIG_COMMON := "dig_common"
const MARK_ONLY := "mark_only"
const COMMON_MAX_RARITY: int = 1


static func hex_step_m() -> float:
	return GlobeSpec.HEX_M * sqrt(3.0)


## Seconds one Scoopie needs for a land hex, and one Skimmer for a lake hex (work + the
## move to the next hex; trips to drop bales are left out for both, which flatters neither).
static func clean_hex_s(type_id: String = "scoopie") -> float:
	var units := SphereWork.UNITS_PER_WATER_CELL if type_id == "skimmer" else SphereWork.UNITS_PER_CELL
	return units / CrewRate.unit_rate(type_id, 0) + hex_step_m() / Economy.robot_stat(type_id, "speed", 0)


static func scan_speed() -> float:
	return Economy.robot_stat("skimmer", "speed", 0)


static func dig_s() -> float:
	return float(Economy.parts.get("detector", {}).get("dig_time", 1.3))


static func digs(policy: String, rarity: int) -> bool:
	return policy == DIG_ALL or (policy == DIG_COMMON and rarity <= COMMON_MAX_RARITY)


## One scanner following `cleaners` Scoopies over `order` (hexes in cleaning order) for
## `seconds`, on a real field. Claims are real (PartLedger.claim, announce off).
## Returns what happened:
##   hexes_cleaned, hexes_scanned
##   dug_parts (Parts paid by the scanner), dug_n
##   marked (Parts worth of parts marked for Lumi), marked_n
##   unseen (Parts buried in cleaned hexes the scanner has not reached), busy_s (scanner at work)
static func follow(field: SphereField, order: PackedInt32Array, cleaners: int, seconds: float, policy: String) -> Dictionary:
	var out := {"hexes_cleaned": 0, "hexes_scanned": 0, "dug_parts": 0.0, "dug_n": 0, "marked": 0.0, "marked_n": 0, "unseen": 0.0, "busy_s": 0.0,
		"marked_keys": []}
	var per_hex := clean_hex_s("scoopie") / maxf(float(cleaners), 1.0)
	var cleaned := mini(order.size(), int(floor(seconds / per_hex)))
	out["hexes_cleaned"] = cleaned
	var clock := 0.0
	for n: int in cleaned:
		# The hex is free for the scanner once the cleaners have finished it.
		clock = maxf(clock, (n + 1) * per_hex)
		var c := order[n]
		field.materialize(c)
		var cost := hex_step_m() / scan_speed()
		var here: Array = []
		for i: int in field.parts_in(c):
			if field.part_found[i] == 0:
				here.append(i)
				if digs(policy, field.part_rarity[i]):
					cost += dig_s()
		if clock + cost > seconds:
			for i: int in here:
				out["unseen"] += RobotParts.value(field.part_rarity[i])
			for m: int in range(n + 1, cleaned):
				field.materialize(order[m])
				for i: int in field.parts_in(order[m]):
					if field.part_found[i] == 0:
						out["unseen"] += RobotParts.value(field.part_rarity[i])
			break
		clock += cost
		out["busy_s"] += cost
		out["hexes_scanned"] += 1
		for i: int in here:
			var value := RobotParts.value(field.part_rarity[i])
			if digs(policy, field.part_rarity[i]):
				out["dug_parts"] += PartLedger.claim(field, PartLedger.key_of(field, i))
				out["dug_n"] += 1
			else:
				out["marked"] += value
				out["marked_n"] += 1
				(out["marked_keys"] as Array).append(PartLedger.key_of(field, i))
	return out


## What one Skimmer does in the same time on `lake_hexes` dirty lake hexes in its range:
## hexes cleaned, the salvage Parts they pay, and the junk units it nets (cube income).
static func skimmer(lake_hexes: int, seconds: float) -> Dictionary:
	var cleaned := mini(lake_hexes, int(floor(seconds / clean_hex_s("skimmer"))))
	return {"hexes": cleaned, "parts": cleaned * HexSalvage.per_hex(), "units": cleaned * SphereWork.UNITS_PER_WATER_CELL,
		"idle_s": maxf(0.0, seconds - cleaned * clean_hex_s("skimmer"))}


## The same for one more Scoopie on land (the plain alternative).
static func scoopie(seconds: float) -> Dictionary:
	var cleaned := int(floor(seconds / clean_hex_s("scoopie")))
	return {"hexes": cleaned, "parts": cleaned * HexSalvage.per_hex(), "units": cleaned * SphereWork.UNITS_PER_CELL}
