extends RefCounted
## [F057] One answer to "which region is this hex in, does it count, is there work left, is the
## region done". Domain code only: no drawing, no input, no save keys. Not wired into the game yet
## (docs/fable/F057.md "Integration").
##
## The game measures ground in two ways that overlap round the start city:
## - a base's survey: the hexes within SiteManager.REGION_RINGS rings of its pad, the first base
##   winning a shared hex (SiteManager.regions, the planet %);
## - Bellford's banks: the land within the city radius, split by the river (Bellford.west_cells,
##   east_cells, the bank shares that open the bridge and the first rocket).
## Both are "regions" here, each with the cells its owner measured. Nothing is re-derived from a
## distance: a hex is in a region only if the owner's own list has it.
##
## Two views, kept apart on purpose:
## - region(id): the owner's own number. A hex in the home survey and in the West Bank counts in
##   both, exactly as the planet % and the bank share count it today.
## - area(id): every measured hex has one owner, so areas never overlap and add up. A bank takes a
##   hex before a base does (the bank is the finer survey); bases keep first-base-wins.
##
## Per hex, one rule for all of it (the rule SiteManager.planet_counts and Bellford._measure_bank
## both already use): water does not count, base ground does not count, the rest counts and is
## clean unless SphereCells.is_dirty.

const WATER := "water"
const HUB_GROUND := "hub_ground"
const ELSEWHERE := "elsewhere"  # measured here, owned by another area (area view only)

var grid: SphereGrid
var cells: SphereCells
var _order: Array[String] = []           # regions in the order they were added
var _lists: Dictionary = {}              # id -> PackedInt32Array, the owner's measured cells
var _kind: Dictionary = {}               # id -> "bank" | "base"
var _no_guide: Dictionary = {}           # id -> {cell: true}: counted and workable, never a guide target
var _blocked: Dictionary = {}            # id -> reason the work there cannot be reached now
var _owner: Dictionary = {}              # cell -> area id
var _owner_built: bool = false


func _init(p_grid: SphereGrid, p_cells: SphereCells) -> void:
	grid = p_grid
	cells = p_cells


## A base's survey as its owner measured it (SiteManager.regions[i], or cells_around the pad).
func add_base(id: String, measured: PackedInt32Array) -> void:
	_add(id, "base", measured, {})


## A bank as Bellford measured it. no_guide: hexes that count and can be cleaned but must not be
## pointed at (the blocks that straddle the bridge deck).
func add_bank(id: String, measured: PackedInt32Array, no_guide: Dictionary = {}) -> void:
	_add(id, "bank", measured, no_guide)


func _add(id: String, kind: String, measured: PackedInt32Array, no_guide: Dictionary) -> void:
	if _lists.has(id):
		_order.erase(id)
	var seen: Dictionary = {}
	var list := PackedInt32Array()
	for c: int in measured:  # a cell listed twice, or off the grid, is measured once or not at all
		if c >= 0 and c < grid.cell_count() and not seen.has(c):
			seen[c] = true
			list.append(c)
	_order.append(id)
	_lists[id] = list
	_kind[id] = kind
	_no_guide[id] = no_guide.duplicate()
	_owner_built = false


## Work in a region that cannot be reached now (the East Bank before the bridge is repaired).
## "" clears it. The hexes stay measured and dirty; they are just not actionable.
func set_blocked(id: String, reason: String) -> void:
	if reason == "":
		_blocked.erase(id)
	else:
		_blocked[id] = reason


func ids() -> Array[String]:
	return _order.duplicate()


func has(id: String) -> bool:
	return _lists.has(id)


## Why a hex does not count, or "" when it does.
func exclusion(c: int) -> String:
	if cells.state[c] == 5:
		return WATER
	if (cells.flags[c] & SphereCells.F_HUB) != 0:
		return HUB_GROUND
	return ""


func _build_owner() -> void:
	if _owner_built:
		return
	_owner_built = true
	_owner = {}
	for kind: String in ["bank", "base"]:  # banks first, then bases in the order added
		for id: String in _order:
			if _kind[id] != kind:
				continue
			for c: int in _lists[id]:
				if not _owner.has(c):
					_owner[c] = id


## The one area that owns a hex, or "" when no region measured it.
func area_of(c: int) -> String:
	_build_owner()
	return str(_owner.get(c, ""))


## Every region whose owner measured this hex, in the order the regions were added.
func regions_of(c: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in _order:
		if (_lists[id] as PackedInt32Array).has(c):
			out.append(id)
	return out


## Everything about one hex. "counts" is false for water, base ground and unmeasured hexes.
func cell(c: int) -> Dictionary:
	if c < 0 or c >= grid.cell_count():
		return {"cell": c, "area": "", "regions": [], "counts": false, "exclusion": "off_grid", "dirty": false, "actionable": false, "guide": false}
	var area: String = area_of(c)
	var why: String = exclusion(c) if area != "" else "unmeasured"
	var dirty: bool = why == "" and cells.is_dirty(c)
	var open: bool = dirty and not _blocked.has(area)
	return {"cell": c, "area": area, "regions": regions_of(c), "counts": why == "", "exclusion": why, "dirty": dirty,
		"actionable": open, "guide": open and not (_no_guide[area] as Dictionary).has(c)}


func _measure(id: String, list: PackedInt32Array, own_only: bool) -> Dictionary:
	var dirty := PackedInt32Array()
	var guide := PackedInt32Array()
	var excluded := {WATER: 0, HUB_GROUND: 0, ELSEWHERE: 0}
	var total: int = 0
	var clean: int = 0
	var skip: Dictionary = _no_guide[id]
	for c: int in list:
		if own_only and _owner[c] != id:
			excluded[ELSEWHERE] += 1
			continue
		var why: String = exclusion(c)
		if why != "":
			excluded[why] += 1
			continue
		total += 1
		if cells.is_dirty(c):
			dirty.append(c)
			if not skip.has(c):
				guide.append(c)
		else:
			clean += 1
	var reason: String = str(_blocked.get(id, ""))
	return {"id": id, "kind": _kind[id], "measured": list.size(), "total": total, "clean": clean, "dirty": dirty,
		"actionable": dirty if reason == "" else PackedInt32Array(), "guide": guide if reason == "" else PackedInt32Array(),
		"blocked_by": reason, "excluded": excluded,
		# A region with no hex that counts is empty, not finished: it shows 0% like the game does.
		"empty": total == 0, "complete": total > 0 and clean == total, "progress": float(clean) / maxf(1.0, float(total))}


## The owner's own view of a region: every hex it measured, overlap and all. {} for an unknown id.
func region(id: String) -> Dictionary:
	if not _lists.has(id):
		return {}
	return _measure(id, _lists[id], false)


## The no-overlap view: only the hexes this area owns. Areas add up to the measured world.
func area(id: String) -> Dictionary:
	if not _lists.has(id):
		return {}
	_build_owner()
	return _measure(id, _lists[id], true)


## (clean, total) over a set of regions with every hex counted once: the planet % when given the
## base regions that count for it.
func counts(region_ids: Array) -> Vector2i:
	var seen: Dictionary = {}
	var total: int = 0
	var clean: int = 0
	for id: Variant in region_ids:
		if not _lists.has(str(id)):
			continue
		for c: int in _lists[str(id)]:
			if seen.has(c):
				continue
			seen[c] = true
			if exclusion(c) != "":
				continue
			total += 1
			if not cells.is_dirty(c):
				clean += 1
	return Vector2i(clean, total)


## Reads the game's own surveys. Read-only. Bases are "base:<site>", banks "bank:west" and
## "bank:east". The East Bank is blocked by "bridge" until Bellford's bridge is repaired.
static func from_game(sm: SiteManager, town: Bellford = null) -> RefCounted:
	var q: RefCounted = (load("res://systems/fable/f057/region_query.gd") as GDScript).new(sm.grid, sm.cells)
	if town != null:
		q.add_bank("bank:west", town.west_cells, town._ramp_cells)
		q.add_bank("bank:east", town.east_cells, town._ramp_cells)
		if not Bellford.bridge_fixed():
			q.set_blocked("bank:east", "bridge")
	for i: int in sm.regions.size():
		q.add_base("base:%d" % i, sm.regions[i])
	return q


## The base regions the planet % counts now (SiteManager.all_regions_count / built).
static func planet_ids(sm: SiteManager) -> Array[String]:
	var out: Array[String] = []
	var all: bool = sm.all_regions_count()
	for i: int in sm.regions.size():
		if all or sm.built[i] != 0:
			out.append("base:%d" % i)
	return out
