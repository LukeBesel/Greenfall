extends RefCounted
## The work stays at the yard when Lumi leaves. No scene node, current planet,
## inventory item, clock or payment is needed to finish a favour.
##
## Save completed actions by name. The order of two independent errands and
## the order of the tables in the scene do not matter. Only an actual press
## may change the record. A finished record is also the receipt.

const FLAG := "verdance_favours"
const DATA := "res://data/verdance_favours.json"


static func for_site(site: int) -> Dictionary:
	var hub := HubPlan.entry("verdance", site)
	if hub.is_empty():
		return {}
	var all: Dictionary = Economy.read_json(DATA).get("favours", {})
	return all.get(str(hub["id"]), {})


static func record(flags: Dictionary, job: Dictionary) -> Dictionary:
	var jobs: Variant = flags.get(FLAG)
	if jobs is Dictionary and jobs.get(job["id"]) is Dictionary:
		return jobs[job["id"]]
	return {}


## Return only legal next actions. If two repairs can be done in either order
## both are shown. The data tests check there is at most one at a given place.
static func choices(job: Dictionary, saved: Dictionary) -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	if saved.get("done", false) == true:
		return open
	var made: Dictionary = _made(job, saved)
	for step: Dictionary in job["steps"]:
		if not made.has(step["id"]) and _ready_for(step, made):
			open.append(step)
	return open


static func _ready_for(step: Dictionary, made: Dictionary) -> bool:
	for id: String in step["needs"]:
		if not made.has(id):
			return false
	return true


## The authored order is topological. Ignore unknown ids and isolated actions
## from an interrupted or older save, without modifying that save on a read.
static func _made(job: Dictionary, saved: Dictionary) -> Dictionary:
	var made := {}
	var ids: Variant = saved.get("steps", [])
	if ids is Array:
		for step: Dictionary in job["steps"]:
			if step["id"] in ids and _ready_for(step, made):
				made[step["id"]] = true
	return made


static func next_at(job: Dictionary, saved: Dictionary, station: int) -> Dictionary:
	for step: Dictionary in choices(job, saved):
		if int(step["at"]) == station:
			return step
	return {}


## The caller supplies the action it actually displayed. A queued second press
## on an obsolete prompt cannot apply a different repair.
static func take(flags: Dictionary, job: Dictionary, station: int, shown: String) -> bool:
	var old := record(flags, job)
	var step := next_at(job, old, station)
	if step.is_empty() or step["id"] != shown:
		return false
	var made := _made(job, old)
	made[shown] = true
	var updated := old.duplicate()
	updated["steps"] = made.keys()
	updated["done"] = made.size() == job["steps"].size()
	if not flags.get(FLAG) is Dictionary:
		flags[FLAG] = {}
	flags[FLAG][job["id"]] = updated
	return true
