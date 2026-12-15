extends RefCounted
## F207 candidate, not wired. Robot contacts on the heading tape grouped so that the groups do
## not depend on the order of the crew list and do not flicker when robots sit near the joining
## distance.
##
## The game (Navigator.groups) walks the crew list once: a robot joins the first group of its job
## whose running mean is within 5 degrees, so the same scene groups differently in a different
## list order, and a robot at 5 degrees from a mean joins and leaves on alternate scans.
## Here, per job: sort by bearing; neighbours join at JOIN degrees or less, and neighbours that
## shared a group on the last scan stay together up to HOLD degrees; a chain wider than SPAN is
## cut where it was cut on the last scan, else at its widest gap. A group keeps its id while most of its robots stay.

const JOIN := 4.0
const HOLD := 6.0
const SPAN := 7.0
const ARC := 75.0
const ARC_HOLD := 77.0

var _last := {}   # robot id -> group id of the last scan
var _next := 1


## contacts: [{id, role, angle (degrees from forward, -180..180), distance}].
## Returns groups nearest first: [{id, role, angle, distance, n, members: [robot ids]}].
func update(contacts: Array) -> Array[Dictionary]:
	var by_role := {}
	for c: Dictionary in contacts:
		var a := wrapf(float(c.angle), -180.0, 180.0)
		# A robot already on the tape stays until it is clearly past the end.
		if absf(a) > (ARC_HOLD if _last.has(c.id) else ARC):
			continue
		if not by_role.has(c.role):
			by_role[c.role] = []
		(by_role[c.role] as Array).append({"id": c.id, "angle": a, "distance": float(c.distance)})
	var out: Array[Dictionary] = []
	var roles: Array = by_role.keys()
	roles.sort()
	for role: String in roles:
		var list: Array = by_role[role]
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.angle < b.angle if a.angle != b.angle else str(a.id) < str(b.id))
		var chain: Array = []
		for i: int in list.size():
			if i > 0:
				var gap: float = list[i].angle - list[i - 1].angle
				var together: bool = _last.has(list[i].id) and _last.get(list[i].id) == _last.get(list[i - 1].id, -1)
				if gap > (HOLD if together else JOIN):
					_cut(chain, role, out)
					chain = []
			chain.append(list[i])
		_cut(chain, role, out)
	_name(out)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.distance < b.distance if a.distance != b.distance else int(a.id) < int(b.id))
	return out


func _cut(chain: Array, role: String, out: Array[Dictionary]) -> void:
	if chain.is_empty():
		return
	if chain.size() > 1 and float(chain[-1].angle) - float(chain[0].angle) > SPAN:
		var at := 1
		var widest := -1.0
		for i: int in range(1, chain.size()):
			var gap: float = chain[i].angle - chain[i - 1].angle
			# A cut that was there on the last scan stays where it was.
			if _last.has(chain[i].id) and _last.has(chain[i - 1].id) and _last[chain[i].id] != _last[chain[i - 1].id]:
				gap += 100.0
			if gap > widest:
				widest = gap
				at = i
		_cut(chain.slice(0, at), role, out)
		_cut(chain.slice(at), role, out)
		return
	var sum := 0.0
	var near := INF
	var members: Array = []
	for c: Dictionary in chain:
		sum += float(c.angle)
		near = minf(near, float(c.distance))
		members.append(c.id)
	out.append({"id": -1, "role": role, "angle": sum / chain.size(), "distance": near, "n": chain.size(), "members": members})


## A group inherits the id most of its robots had; larger groups choose first.
func _name(groups: Array[Dictionary]) -> void:
	var order: Array = range(groups.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return groups[a].n > groups[b].n if groups[a].n != groups[b].n else groups[a].angle < groups[b].angle)
	var taken := {}
	for gi: int in order:
		var votes := {}
		for m: Variant in groups[gi].members:
			if _last.has(m):
				votes[_last[m]] = int(votes.get(_last[m], 0)) + 1
		var best := -1
		for id: int in votes:
			if not taken.has(id) and (best < 0 or votes[id] > votes[best] or (votes[id] == votes[best] and id < best)):
				best = id
		if best < 0:
			best = _next
			_next += 1
		taken[best] = true
		groups[gi].id = best
	_last.clear()
	for g: Dictionary in groups:
		for m: Variant in g.members:
			_last[m] = g.id
