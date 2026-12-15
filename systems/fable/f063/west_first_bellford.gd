extends "res://planet/bellford/bellford.gd"
## F063 proposal, tried here as an override so planet/bellford/bellford.gd stays as it is.
##
## Today, once the bridge is repaired, crossing_task() asks for the east bank first and for the
## west bank after it. A profile that repaired at the older 1% threshold still owes west blocks
## for the 2% goal, so it is sent west > east > west, and then east again for Garden Row.
## Rule: after the repair, finish what the home bank still owes before sending Lumi over.
## New landings (100 west blocks before the repair) never owe any, so nothing changes for them.


func crossing_task() -> Dictionary:
	var task := super()
	if task.is_empty() or not Bellford.bridge_fixed() or str(task.get("bank", "")) != "east":
		return task
	if float(shares.west) >= bank_goal():
		return task
	var counts: Vector2i = totals["west"]
	var out := {"id": "wend_west", "type": "river", "bank": "west", "need": _blocks_needed(counts.y, bank_goal()), "have": counts.x,
		"text": tr("Clean the west bank"), "desc": tr("Clear blocks with your crew to recover rocket parts.")}
	if local_route():
		out["stage"] = maxi(1, int(cfgv("starter", {}).get("west_stage", 1)))
	return out
