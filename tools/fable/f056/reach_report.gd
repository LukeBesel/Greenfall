extends RefCounted
## [F056] Measurements over a base layout: the numbers the proposed ladders come from and the
## comparison of Lumi alone with linked bases. Used by tests/test_fable_056.gd, which prints the
## tables (lines starting "[f056]").

const SignalNetwork := preload("res://systems/fable/f056/signal_network.gd")

## Verdance's ten bases as the game places them (seed 4471, 163,842 cells), base 0 first, and the
## order the story visits them (data/planets.json "order"). Two layouts are in players' hands:
## a new game (JourneyGround moves Garden Row, base 9, to the shore) and saves from before that.
## The test rebuilds the real globe both ways and fails if the cells differ.
const VERDANCE_CELLS: Array[int] = [99758, 143620, 77699, 90439, 116386, 58372, 41563, 61247, 105111, 160941]
const VERDANCE_CELLS_OLD: Array[int] = [99758, 143620, 77699, 90439, 116386, 58372, 41563, 61247, 105111, 154443]
const VERDANCE_STORY: Array[int] = [0, 9, 7, 8, 2, 4, 5, 1, 3, 6]


static func dirs_of(grid: SphereGrid, cells: Array[int]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c: int in cells:
		out.append(grid.centers[c])
	return out


static func bases_at(grid: SphereGrid, dirs: Array[Vector3], restored: Array[int], levels: Dictionary = {}, base_level: int = 2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in dirs.size():
		out.append({"id": "base:%d" % i, "dir": dirs[i], "cell": grid.cell_at(dirs[i]), "restored": restored.has(i),
			"level": int(levels.get(i, base_level if i > 0 else 1)), "home": i == 0})
	return out


## The farthest any cell centre lies from its nearest base, in metres.
static func covering_radius_m(grid: SphereGrid, dirs: Array[Vector3]) -> float:
	var worst: float = 1.0
	for c: int in grid.cell_count():
		var best: float = -1.0
		var p: Vector3 = grid.centers[c]
		for d: Vector3 in dirs:
			best = maxf(best, p.dot(d))
		worst = minf(worst, best)
	return acos(clampf(worst, -1.0, 1.0)) * grid.radius_m


## The longest hop of the shortest set of hops that joins every base (metres): two bases whose
## link ranges add up to less than this can never all be linked.
static func longest_needed_hop_m(grid: SphereGrid, dirs: Array[Vector3]) -> float:
	var n: int = dirs.size()
	var in_tree := PackedByteArray()
	in_tree.resize(n)
	var best := PackedFloat64Array()
	best.resize(n)
	best.fill(INF)
	best[0] = 0.0
	var worst: float = 0.0
	for _k: int in n:
		var pick: int = -1
		for i: int in n:
			if in_tree[i] == 0 and (pick < 0 or best[i] < best[pick]):
				pick = i
		in_tree[pick] = 1
		worst = maxf(worst, best[pick])
		for i: int in n:
			if in_tree[i] == 0:
				best[i] = minf(best[i], grid.great_circle_m(dirs[pick], dirs[i]))
	return worst


## How many of the sets of restored bases (home always in) leave at least one restored base dark
## with Lumi away, and the largest number dark at once. Every set is tried.
static func dark_sets(net: SignalNetwork, dirs: Array[Vector3], base_level: int = 2) -> Dictionary:
	var n: int = dirs.size()
	var sets: int = 0
	var with_dark: int = 0
	var most: int = 0
	for bits: int in 1 << (n - 1):
		var restored: Array[int] = [0]
		for i: int in range(1, n):
			if bits & (1 << (i - 1)):
				restored.append(i)
		var st: Dictionary = net.solve(bases_at(net.grid, dirs, restored, {}, base_level))["state"]
		var dark: int = 0
		for id: Variant in st:
			if st[id] == SignalNetwork.DARK:
				dark += 1
		sets += 1
		if dark > 0:
			with_dark += 1
		most = maxi(most, dark)
	return {"sets": sets, "with_dark": with_dark, "most_dark": most}
