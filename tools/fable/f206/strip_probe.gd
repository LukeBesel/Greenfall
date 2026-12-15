extends "res://story/waypoint_badge.gd".Navigator
## F206. The game's own heading tape (Waypoint.Badge.Navigator) with its layout written down.
## Labels: the real _pin runs inside the real _draw; this subclass only reads back the box it
## appended. Contact dots: _draw_contacts keeps its choices in locals, so dots() repeats its
## arithmetic on the real groups() and bearing_x(); SOURCE_HASH below pins the text of that
## function, so a change in the game makes the test say the copy is stale.

const BADGE_PATH := "res://story/waypoint_badge.gd"
## hash() of the game's _draw_contacts source at codex/planet-one 4f5366d.
const CONTACTS_HASH := 3900197251

var pins: Array[Dictionary] = []
var draws := 0


func _draw() -> void:
	pins.clear()
	draws += 1
	super()


func _pin(font: Font, a: float, label: String, kind: String, used: Array[Rect2], icons: Array[float]) -> void:
	var n := icons.size()
	super(font, a, label, kind, used, icons)
	pins.append({"kind": kind, "angle": a, "label": label, "box": used[-1], "x": bearing_x(a), "joined": icons.size() == n,
		"row": roundi((used[-1].position.y - 41.0) / 22.0)})


## The dots _draw_contacts would draw now: [{role, n, angle, distance, x, true_x, shift}], and
## the groups it leaves out: [{role, n, angle, distance, why: "no room" | "cap"}].
func dots() -> Dictionary:
	var shown: Array[Dictionary] = []
	var dropped: Array[Dictionary] = []
	var occupied: Array[float] = []
	var all := groups()
	for gi: int in all.size():
		var group: Dictionary = all[gi]
		if occupied.size() == 10:
			group["why"] = "cap"
			dropped.append(group)
			continue
		var placed := false
		for shift: float in [0.0, 17.0, -17.0, 34.0, -34.0]:
			var x := bearing_x(group.angle) + shift
			if x < 10 or x > size.x - 10:
				continue
			if destination != "" and absf(x - bearing_x(route_angle)) < 19:
				continue
			if home != "" and absf(x - bearing_x(home_angle)) < 19:
				continue
			if personal != "" and absf(x - bearing_x(personal_angle)) < 19:
				continue
			var clear := true
			for other: float in occupied:
				if absf(other - x) < 16:
					clear = false
					break
			if not clear:
				continue
			var d := group.duplicate()
			d["x"] = x
			d["true_x"] = bearing_x(group.angle)
			d["shift"] = shift
			shown.append(d)
			occupied.append(x)
			placed = true
			break
		if not placed:
			group["why"] = "no room"
			dropped.append(group)
	return {"shown": shown, "dropped": dropped}


## The text of one function of the game's badge script.
static func source_of(func_name: String) -> String:
	var src: String = (load(BADGE_PATH) as GDScript).source_code
	var a := src.find("\tfunc %s(" % func_name)
	if a < 0:
		return ""
	var b := src.find("\n\tfunc ", a + 1)
	return src.substr(a, (b - a) if b > 0 else -1).strip_edges()
