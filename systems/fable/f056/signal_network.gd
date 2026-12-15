extends RefCounted
## [F056] Where Juno's signal comes from once bases relay it. Domain code only: no camera, no
## drawing, no input, no save keys. Not wired into the game yet (docs/fable/F056.md "Integration").
##
## Two kinds of source feed the F051 mask:
## - Lumi, always, with the small reach of his earned signal level (F051's ladder).
## - A restored base, with a reach that grows with the base's level, but only while it is linked.
##
## A base is a Dictionary: "id" (stable), "dir" (where it stands), "restored" (bool), "level"
## (1..5), optional "cell" (lookup hint) and "home" (the base with the Signal Tower).
##
## The rules, in the order they are applied:
## 1. A base that is not restored is not read past that flag. Its level, its place and how close
##    it is to anything cannot change any answer. This is what stops a chain through a base the
##    player has not restored: it is never a hop, whatever the data says about it.
## 2. Two restored bases are linked when the distance between them is at most the sum of their
##    link ranges (mast to mast, much longer than what a base shows on the ground).
## 3. A restored base is live when a chain of links joins it to an anchor. Anchors are the home
##    base and any restored base whose ground reach touches Lumi's own reach (Lumi carries the
##    signal with him, so the base he stands at is never dark).
## 4. A restored base with no chain is dark: it adds nothing until a link or Lumi reaches it.
##
## Everything is monotone: restoring a base, raising a level or raising Lumi's level can only add
## live bases and ground, never take any away (the ladders are cleaned so they never step down).
##
## The ladders are proposals for review, derived from the real Verdance layout
## (tools/fable/f056/reach_report.gd prints where each number comes from).

const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")

## Ground reach in metres by base level 1..5. The top step is the layout's covering radius (the
## farthest any land or water lies from its nearest base: 1,854 m in a new game, 1,810 m on the
## older layout some saves keep) rounded up.
const PROPOSED_RELAY_M: Array[float] = [150.0, 450.0, 800.0, 1250.0, 1900.0]
## Link range in metres by base level 1..5. Two just-restored bases link at up to 3,100 m.
const PROPOSED_LINK_M: Array[float] = [1550.0, 1550.0, 1700.0, 1850.0, 2000.0]

const LIVE := "live"
const DARK := "dark"  # restored, no chain to an anchor
const OFF := "off"    # not restored: never a source, never a hop

var grid: SphereGrid
var relay_m: Array[float] = []
var link_m: Array[float] = []
var lumi_m: Array[float] = []


func _init(p_grid: SphereGrid, p_relay_m: Array[float] = PROPOSED_RELAY_M, p_link_m: Array[float] = PROPOSED_LINK_M,
		p_lumi_m: Array[float] = SignalMask.PROPOSED_LADDER_M) -> void:
	grid = p_grid
	relay_m = SignalMask.clean_ladder(p_relay_m)
	link_m = SignalMask.clean_ladder(p_link_m)
	lumi_m = SignalMask.clean_ladder(p_lumi_m)


static func _step(ladder: Array[float], level: int) -> float:
	return ladder[clampi(level - 1, 0, ladder.size() - 1)]


## Ground reach of a base at a level (1..5; out of range reads as the nearest end).
func relay_reach_m(level: int) -> float:
	return _step(relay_m, level)


func link_range_m(level: int) -> float:
	return _step(link_m, level)


func lumi_reach_m(level: int) -> float:
	return lumi_m[clampi(level, 0, lumi_m.size() - 1)]


static func _restored(b: Dictionary) -> bool:
	return b.get("restored") is bool and bool(b["restored"])


static func _usable(b: Dictionary) -> bool:
	var d: Variant = b.get("dir")
	return d is Vector3 and (d as Vector3).length_squared() > 1e-12 and (d as Vector3).is_finite()


## Which bases are live, dark or off, and the links between restored bases.
## lumi_dir may be Vector3.ZERO (no Lumi on this planet): then only the home base anchors.
## Returns {"state": {id: LIVE|DARK|OFF}, "live": [index in `bases`...], "links": [[id, id]...],
## "anchors": [id...]}. Ids in "links" and "anchors" are sorted, so list order cannot show.
func solve(bases: Array, lumi_dir: Vector3 = Vector3.ZERO, lumi_level: int = 0) -> Dictionary:
	var state: Dictionary = {}
	var idx: Array[int] = []  # positions of the restored bases; nothing else is read below
	for i: int in bases.size():
		var b: Variant = bases[i]
		if not (b is Dictionary) or not (b as Dictionary).has("id"):
			continue
		if _restored(b) and _usable(b):
			idx.append(i)
			state[b["id"]] = DARK
		else:
			state[b["id"]] = OFF
	var n: int = idx.size()
	var dirs: Array[Vector3] = []
	var lvl: Array[int] = []
	for i: int in idx:
		dirs.append((bases[i]["dir"] as Vector3).normalized())
		lvl.append(int(bases[i].get("level", 1)))
	var seen := PackedByteArray()
	seen.resize(n)
	var queue: Array[int] = []
	var anchors: Array = []
	var has_lumi: bool = lumi_dir.length_squared() > 1e-12 and lumi_dir.is_finite()
	var lumi: Vector3 = lumi_dir.normalized() if has_lumi else Vector3.ZERO
	for k: int in n:
		var anchor: bool = bool(bases[idx[k]].get("home", false))
		if not anchor and has_lumi:
			anchor = grid.great_circle_m(lumi, dirs[k]) <= lumi_reach_m(lumi_level) + relay_reach_m(lvl[k])
		if anchor:
			seen[k] = 1
			queue.append(k)
			anchors.append(bases[idx[k]]["id"])
	var links: Array = []
	var adj: Array = []
	for k: int in n:
		adj.append([])
	for a: int in n:
		for b: int in range(a + 1, n):
			if grid.great_circle_m(dirs[a], dirs[b]) <= link_range_m(lvl[a]) + link_range_m(lvl[b]):
				(adj[a] as Array).append(b)
				(adj[b] as Array).append(a)
				var pair: Array = [bases[idx[a]]["id"], bases[idx[b]]["id"]]
				pair.sort_custom(func(x: Variant, y: Variant) -> bool: return str(x) < str(y))
				links.append(pair)
	while not queue.is_empty():
		var k: int = queue.pop_back()
		for m: int in adj[k]:
			if seen[m] == 0:
				seen[m] = 1
				queue.append(m)
	var live: Array[int] = []
	for k: int in n:
		if seen[k] == 1:
			state[bases[idx[k]]["id"]] = LIVE
			live.append(idx[k])
	links.sort_custom(func(x: Array, y: Array) -> bool: return str(x) < str(y))
	anchors.sort_custom(func(x: Variant, y: Variant) -> bool: return str(x) < str(y))
	return {"state": state, "live": live, "links": links, "anchors": anchors}


## The F051 mask for this moment: Lumi's own reach plus every live base's ground reach.
func mask(bases: Array, lumi_dir: Vector3 = Vector3.ZERO, lumi_level: int = 0) -> SignalMask:
	var m := SignalMask.new(grid, lumi_m)
	if lumi_dir.length_squared() > 1e-12 and lumi_dir.is_finite():
		m.add_level_source(lumi_dir, lumi_level)
	for i: int in solve(bases, lumi_dir, lumi_level)["live"]:
		var b: Dictionary = bases[i]
		m.add_source(b["dir"], relay_reach_m(int(b.get("level", 1))), int(b.get("cell", -1)))
	return m


## Lumi alone: what F051 had before bases relay.
func lumi_mask(lumi_dir: Vector3, lumi_level: int) -> SignalMask:
	return mask([], lumi_dir, lumi_level)


## Reads the game's own base state (planet/sites/site_manager.gd). Read-only. "restored" is the
## manager's `built` flag: the one the wake sets and the save keeps. No other flag is consulted.
static func bases_from_sites(sm: SiteManager) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in sm.sites.size():
		var c: int = int(sm.sites[i].get("cell", -1))
		if c < 0 or c >= sm.grid.cell_count():
			continue
		out.append({"id": "base:%d" % i, "dir": sm.grid.centers[c], "cell": c, "restored": i < sm.built.size() and sm.built[i] != 0,
			"level": sm.levels[i] if i < sm.levels.size() else 1, "home": i == 0})
	return out
