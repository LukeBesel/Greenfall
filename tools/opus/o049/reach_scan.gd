extends RefCounted
## [O049] Every call the live rule can make, checked by geometry instead of by chance.
##
## For each hub, every shore cell (sand or mud, SphereCrew._shore_ground) inside its crew region
## can hold a working cleaner that calls. Lumi can be standing on any land cell 25-55 m from it when
## the call is made. For every such pair this scan walks Lumi's shortest land way (water stops her,
## Bellford's deck is an edge only once repaired) and sorts the pair:
##   ok          she can get there inside the 240 s window, never more than 180 m from the robot;
##   slow        a land way exists, but at `speed` (plus `react` seconds) it takes longer than 240 s;
##   leaves_180  the way passes over 180 m from the robot, so the call ends while she walks it;
##   no_way      no land way within `cap_m`.
## Lumi stands on and walks between cell centres, so ways are hex steps (a little long).

var crew: SphereCrew
var speed := 4.6
var react := 10.0
var cap_m := 2500.0
var deck := false


func scan_hub(hub: int, lim: float) -> Dictionary:
	var g := crew.grid
	var out := {"hub": hub, "robots": 0, "pairs": 0, "ok": 0, "slow": 0, "leaves_180": 0, "no_way": 0, "worst_walk": 0.0, "examples": []}
	for c: int in g.cells_around(hub, int(lim / 16.0) + 2):
		if crew.cells.state[c] == 5 or g.distance_m(c, hub) >= lim or crew._shore_ground(c).is_empty():
			continue
		out.robots += 1
		var lumi_cells: Array[int] = []
		for l: int in g.cells_around(c, 4):
			var s := g.distance_m(c, l)
			if crew.cells.state[l] != 5 and s >= 25.0 and s <= 55.0:
				lumi_cells.append(l)
		if lumi_cells.is_empty():
			continue
		var res := _flood(c)
		var dist: Dictionary = res[0]
		var far: Dictionary = res[1]
		for l: int in lumi_cells:
			out.pairs += 1
			var kind := "ok"
			if not dist.has(l):
				kind = "no_way"
			elif float(far[l]) > 180.0:
				kind = "leaves_180"
			elif react + float(dist[l]) / speed > 240.0:
				kind = "slow"
			out[kind] = int(out[kind]) + 1
			if dist.has(l):
				out.worst_walk = maxf(out.worst_walk, float(dist[l]))
			if kind != "ok" and (out.examples as Array).size() < 6:
				(out.examples as Array).append({"robot": c, "lumi": l, "kind": kind, "straight": snappedf(g.distance_m(c, l), 0.1),
					"walk": snappedf(float(dist.get(l, -1.0)), 0.1), "far": snappedf(float(far.get(l, -1.0)), 0.1),
					"robot_east": crew.crossing != null and crew.crossing.east.has(c), "lumi_east": crew.crossing != null and crew.crossing.east.has(l)})
	return out


## Shortest land way from the robot's cell to every land cell within cap_m, and for each the
## farthest straight distance from the robot along that way (ways are the same both directions).
func _flood(src: int) -> Array:
	var g := crew.grid
	var dist := {src: 0.0}
	var far := {src: 0.0}
	var heap: Array = [[0.0, src]]
	var we := -1
	var ee := -1
	if deck and crew.crossing != null:
		we = crew.crossing.west_end
		ee = crew.crossing.east_end
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var c: int = top[1]
		if float(top[0]) > float(dist[c]):
			continue
		var nbs: Array = Array(g.neighbors(c))
		if c == we:
			nbs.append(ee)
		elif c == ee:
			nbs.append(we)
		for n: int in nbs:
			if crew.cells.state[n] == 5:
				continue
			var nd := float(dist[c]) + g.distance_m(c, n)
			if nd > cap_m:
				continue
			if nd < float(dist.get(n, INF)):
				dist[n] = nd
				far[n] = maxf(float(far[c]), g.distance_m(src, n))
				_push(heap, [nd, n])
	return [dist, far]


static func _push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if float(h[p][0]) <= float(h[i][0]):
			break
		var tmp: Array = h[p]
		h[p] = h[i]
		h[i] = tmp
		i = p


static func _pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty():
		return top
	h[0] = last
	var i := 0
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < h.size() and float(h[l][0]) < float(h[m][0]):
			m = l
		if r < h.size() and float(h[r][0]) < float(h[m][0]):
			m = r
		if m == i:
			break
		var tmp: Array = h[m]
		h[m] = h[i]
		h[i] = tmp
		i = m
	return top
