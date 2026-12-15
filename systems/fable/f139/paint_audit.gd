extends RefCounted
## F139. Does every visible crew robot wear its own type's paint, and only that?
## Read-only check over a live SphereCrew, for tests and for a dev hook. Not wired.
##
## The game keeps one design per robot TYPE (RobotDesign, flags.robot_designs[type]) and
## one tier per type (flags.tier_<type>). A robot's paint ("livery" in code) is a child
## node named Liveries.NODE_NAME on its body, tagged with the paint's id. So paint can only
## bleed between units if a body is dressed as another unit's type, is not dressed again
## after its model is rebuilt, or keeps a second paint node.

## One line per fault, [] when all is well.
static func audit(crew: Object) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for u: Dictionary in crew.robots():
		var b: Node = u.get("bot")
		if b == null:
			continue
		if not is_instance_valid(b):
			out.append("%s: its body was freed" % u["name"])
			continue
		if seen.has(b.get_instance_id()):
			out.append("%s shares a body with %s" % [u["name"], seen[b.get_instance_id()]])
		seen[b.get_instance_id()] = u["name"]
		var want: String = RobotDesign.livery_for(str(u["type"]))
		var worn: Array[String] = []
		for child: Node in b.get_children():
			if child.is_queued_for_deletion():
				continue
			if child.has_meta("livery"):
				worn.append(str(child.get_meta("livery", "")))
		if worn.size() > 1:
			out.append("%s (%s) wears %d paints: %s" % [u["name"], u["type"], worn.size(), worn])
		var have: String = worn[0] if not worn.is_empty() else ""
		if have != want:
			out.append("%s (%s, Mk %d) wears '%s', its type's choice is '%s'" % [u["name"], u["type"], int(u["tier"]) + 1, have, want])
	return out


## What each visible robot wears: {unit name: paint id}.
static func worn(crew: Object) -> Dictionary:
	var out := {}
	for u: Dictionary in crew.robots():
		var b: Node = u.get("bot")
		if b == null or not is_instance_valid(b):
			continue
		var have := ""
		for child: Node in b.get_children():
			if child.has_meta("livery") and not child.is_queued_for_deletion():
				have = str(child.get_meta("livery", ""))
		out[str(u["name"])] = have
	return out
