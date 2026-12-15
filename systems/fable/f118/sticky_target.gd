extends RefCounted
## F118 prototype: target hysteresis for the part detector.
##
## The game (player/detector.gd) re-picks the nearest unfound part every frame and reads
## 1 - d / (range x rarity signal). Where two parts are equally far the target flips with any
## movement at all, and if their rarities differ the reading jumps with it (10 m from a Rusty and
## a Legendary part at Coil 0: 42% and 64%, either side of the HUD's 50% call-out).
##
## Here the detector keeps its part until another is nearer by a margin. The margin shrinks close
## in so that standing on a part always selects it. The hold is dropped at once, with no margin
## and no timer, when the held part is dug up (by anyone), leaves the detector's range, or was
## held for a rare signal event that has ended.
##
## Bound: to go from A to B and back, the difference between the two distances must change by
## twice the margin, and it changes by at most 2 m per metre Lumi moves. So Lumi travels at least
## MARGIN_MIN_M between two switches (MARGIN_MAX_M when both parts are 3 m or more away), and a
## Lumi who stands still never switches.
##
## Nothing here is called by the game. docs/fable/F118.md lists the wiring.

const MARGIN_MAX_M := 1.5
const MARGIN_MIN_M := 0.3
const MARGIN_SHARE := 0.5  # of the challenger's distance
const STRONG_ON := 0.5  # PartDetector.strong_signal's threshold
const STRONG_OFF := 0.44

var field: HexField
var held: int = -1
var by_event: bool = false
var strong: bool = false
## Why the target changed on the last update: "" | "first" | "nearer" | "found" | "range" | "event" | "event_over"
var why: String = ""


func _init(p_field: HexField) -> void:
	field = p_field


static func margin(challenger_m: float) -> float:
	return clampf(challenger_m * MARGIN_SHARE, MARGIN_MIN_M, MARGIN_MAX_M)


func release() -> void:
	held = -1
	by_event = false
	strong = false


## One detector frame. `event_part`: the part under an active rare signal's beam, else -1.
## Returns {target, d, strength, strong, switched}.
func update(pos: Vector3, range_m: float, event_part: int = -1) -> Dictionary:
	var before := held
	why = ""
	# Immediate releases: pickup, range, expiry of the event that held it.
	if held >= 0:
		if held >= field.part_found.size() or field.part_found[held] == 1:
			release()
			why = "found"
		elif field.part_distance(held, pos) >= range_m:
			release()
			why = "range"
		elif by_event and event_part != held:
			release()
			why = "event_over"
	var near := field.nearest_part(pos, range_m)
	if _hearable(event_part, pos, range_m):
		if held != event_part:
			why = "event"
			strong = false
		held = event_part
		by_event = true
	elif held < 0:
		held = near
		if near >= 0 and why == "":
			why = "first"
	elif near >= 0 and near != held:
		var dn := field.part_distance(near, pos)
		if dn < field.part_distance(held, pos) - margin(dn):
			held = near
			strong = false
			why = "nearer"
	if held < 0:
		strong = false
		return {"target": -1, "d": INF, "strength": 0.0, "strong": false, "switched": before != -1}
	var d := field.part_distance(held, pos)
	var sig := float(Economy.rarity(field.part_rarity[held]).get("signal", 1.0))
	var s := clampf(1.0 - d / (range_m * sig), 0.0, 1.0)
	# The call-out latches: on at STRONG_ON, off under STRONG_OFF. A new target starts unlatched.
	strong = s >= STRONG_ON or (strong and s >= STRONG_OFF)
	return {"target": held, "d": d, "strength": s, "strong": strong, "switched": before != held}


func _hearable(part: int, pos: Vector3, range_m: float) -> bool:
	return part >= 0 and part < field.part_found.size() and field.part_found[part] == 0 \
		and field.part_distance(part, pos) < range_m
