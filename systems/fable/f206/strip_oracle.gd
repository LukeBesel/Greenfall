extends RefCounted
## F206. An oracle for the heading tape: what a correct layout must satisfy, and the best layout
## the tape's own rules allow, to compare the game's against. Pure functions, no nodes.
##
## Rule from Lucas (docs/FABLE_QUEUE.md, wave three): an explicitly selected path wins a
## collision, otherwise the closer contact does. Here: the player's own flag ("pin") is the
## explicit selection; goal and house follow by distance; robot dots by distance.

const SHIFTS: Array[float] = [0.0, 17.0, -17.0, 34.0, -34.0]
const PIN_CLEAR := 19.0
const DOT_CLEAR := 16.0
const DOT_CAP := 10


## Rank of a label: lower wins. `metres` is the ground distance the label shows.
static func pin_rank(kind: String, metres: float) -> float:
	return -1.0 if kind == "pin" else metres


## Faults of a label layout. pins: [{kind, label, box: Rect2, x, joined, row, metres}].
static func label_faults(pins: Array, size: Vector2) -> Array[String]:
	var out: Array[String] = []
	for i: int in pins.size():
		var p: Dictionary = pins[i]
		var box: Rect2 = p.box
		if box.position.x < -0.01 or box.end.x > size.x + 0.01:
			out.append("label off the strip sideways")
		if box.end.y > size.y + 0.01:
			out.append("label below the strip")
		if float(p.x) < box.position.x - 0.01 or float(p.x) > box.end.x + 0.01:
			out.append("label not under its own mark")
		for j: int in range(i + 1, pins.size()):
			var q: Dictionary = pins[j]
			if box.intersects(q.box):
				out.append("labels overlap")
			# Two labels that compete for the same place: the better rank must sit nearer the tape
			# and keep its mark on the tape.
			var hi: Dictionary = p if pin_rank(p.kind, p.metres) <= pin_rank(q.kind, q.metres) else q
			var lo: Dictionary = q if hi == p else p
			var hb: Rect2 = hi.box
			var lb: Rect2 = lo.box
			var compete: bool = Rect2(hb.position.x, 0, hb.size.x, 20).grow(1).intersects(Rect2(lb.position.x, 0, lb.size.x, 20))
			if compete and int(hi.row) > int(lo.row):
				out.append("%s label pushed below the %s label" % [_who(hi), _who(lo)])
			if hi.joined and not lo.joined and absf(float(hi.x) - float(lo.x)) < 21.0:
				out.append("%s mark gives way to the %s mark" % [_who(hi), _who(lo)])
	return out


static func _who(p: Dictionary) -> String:
	return "selected flag" if p.kind == "pin" else "nearer " + str(p.kind)


## Places where a dot may stand: its bearing and the four sidesteps, minus the strip's ends and
## the labels' marks.
static func options(true_x: float, pin_xs: Array, width: float) -> Array[float]:
	var out: Array[float] = []
	for s: float in SHIFTS:
		var x := true_x + s
		if x < 10.0 or x > width - 10.0:
			continue
		var ok := true
		for px: float in pin_xs:
			if absf(x - px) < PIN_CLEAR:
				ok = false
				break
		if ok:
			out.append(x)
	return out


## Can all of these option lists be given places at least DOT_CLEAR apart? Returns the places
## with the least total sidestep, or [] when impossible.
static func place(lists: Array) -> Array:
	var best := {"cost": INF, "xs": []}
	_place(lists, 0, [], 0.0, best)
	return best.xs


static func _place(lists: Array, i: int, xs: Array, cost: float, best: Dictionary) -> void:
	if cost >= float(best.cost):
		return
	if i == lists.size():
		best.cost = cost
		best.xs = xs.duplicate()
		return
	var opts: Array = lists[i][1]
	for x: float in opts:
		var ok := true
		for o: float in xs:
			if absf(o - x) < DOT_CLEAR:
				ok = false
				break
		if ok:
			xs.append(x)
			_place(lists, i + 1, xs, cost + absf(x - float(lists[i][0])), best)
			xs.pop_back()


## The best dot layout under the tape's own spacing rules: groups (nearest first) are kept
## whenever some arrangement keeps them together with every nearer kept group; among those
## arrangements the one with the least total sidestep. groups: [{angle, distance, n, role}],
## true_xs: their places on the tape. Returns {shown: [{index, x, true_x}], dropped: [index]}.
static func best_dots(true_xs: Array, pin_xs: Array, width: float) -> Dictionary:
	var kept: Array = []  # [true_x, options, index]
	var dropped: Array[int] = []
	for i: int in true_xs.size():
		var opts := options(float(true_xs[i]), pin_xs, width)
		if kept.size() < DOT_CAP and not opts.is_empty():
			var trial := kept.duplicate()
			trial.append([float(true_xs[i]), opts, i])
			if not place(trial).is_empty():
				kept = trial
				continue
		dropped.append(i)
	var xs := place(kept)
	var shown: Array[Dictionary] = []
	for k: int in kept.size():
		shown.append({"index": kept[k][2], "x": xs[k], "true_x": kept[k][0]})
	return {"shown": shown, "dropped": dropped}


## Pairs of dots drawn in the opposite left-right order to their bearings.
static func crossings(shown: Array) -> int:
	var n := 0
	for i: int in shown.size():
		for j: int in range(i + 1, shown.size()):
			var a := float(shown[i].true_x) - float(shown[j].true_x)
			var b := float(shown[i].x) - float(shown[j].x)
			if absf(a) > 0.5 and a * b < 0.0:
				n += 1
	return n
