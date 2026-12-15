extends RefCounted
## [F121] An independent count of recovery, to hold the game's three numbers against:
## - a yard: the hexes within SiteManager.REGION_RINGS rings of a pad (SiteManager.region_counts);
## - a section: a Bellford bank (Bellford.totals);
## - the planet: every yard's hexes, each counted once (SiteManager.planet_counts).
## Domain code only. Nothing in the game calls it.
##
## Independent means: a yard's hexes are walked here ring by ring over SphereGrid.nbr, not read from
## SiteManager.regions or SphereGrid.cells_around, and the planet is the union of those walks kept
## in one Dictionary, not SiteManager._region_of. A section has no rule but its owner's list
## (the river decides it), so its membership is taken from the list and only the counting is redone.
##
## One rule per hex, the one all three owners state: water does not count, base ground does not
## count, the rest counts and is clean unless (state == 0 and junk > CLEAN_LEFT).
##
## A seam hex is a counted hex measured by more than one owner. `seams()` lists them by the exact
## set of owners, so "yard:0+yard:9" (two yards) and "section:west+yard:0" (a bank and the home
## yard) are told apart.

const WATER := 5
const HUB_BIT := 8  # SphereCells.F_HUB
const CLEAN_LEFT := 0.05000000074505806  # SphereCells.CLEAN_LEFT

var grid: SphereGrid
var cells: SphereCells
var _ids: Array[String] = []
var _kind: Dictionary = {}    # id -> "yard" | "section"
var _lists: Dictionary = {}   # id -> PackedInt32Array (every hex measured, counted or not)
var _owners: Dictionary = {}  # cell -> Array[String], in the order the owners were added


func _init(p_grid: SphereGrid, p_cells: SphereCells) -> void:
	grid = p_grid
	cells = p_cells


## Walks `rings` rings out from `pad_cell` over the grid's neighbour table.
func add_yard(index: int, pad_cell: int, rings: int) -> void:
	var seen: Dictionary = {pad_cell: true}
	var out := PackedInt32Array([pad_cell])
	var front := PackedInt32Array([pad_cell])
	for _r: int in rings:
		var next := PackedInt32Array()
		for c: int in front:
			for k: int in 6:
				var nb: int = grid.nbr[c * 6 + k]
				if nb >= 0 and not seen.has(nb):
					seen[nb] = true
					next.append(nb)
					out.append(nb)
		front = next
	_add("yard:%d" % index, "yard", out)


func add_section(name: String, measured: PackedInt32Array) -> void:
	var seen: Dictionary = {}
	var out := PackedInt32Array()
	for c: int in measured:
		if c >= 0 and c < cells.n and not seen.has(c):
			seen[c] = true
			out.append(c)
	_add("section:" + name, "section", out)


func _add(id: String, kind: String, list: PackedInt32Array) -> void:
	_ids.append(id)
	_kind[id] = kind
	_lists[id] = list
	for c: int in list:
		if not _owners.has(c):
			_owners[c] = []
		(_owners[c] as Array).append(id)


func ids(kind: String = "") -> Array[String]:
	var out: Array[String] = []
	for id: String in _ids:
		if kind == "" or _kind[id] == kind:
			out.append(id)
	return out


func counts_cell(c: int) -> bool:
	return cells.state[c] != WATER and (cells.flags[c] & HUB_BIT) == 0


func clean_cell(c: int) -> bool:
	return not (cells.state[c] == 0 and cells.junk[c] > CLEAN_LEFT)


func owners(c: int) -> Array:
	return _owners.get(c, [])


func _tally(list: Variant) -> Vector2i:
	var ok := 0
	var n := 0
	for c: int in list:
		if counts_cell(c):
			n += 1
			if clean_cell(c):
				ok += 1
	return Vector2i(ok, n)


## (clean, counted) over one owner's own hexes: a yard's or a section's number.
func counts(id: String) -> Vector2i:
	return _tally(_lists.get(id, PackedInt32Array()))


## (clean, counted) over every hex of the given kind of owner, each hex once. "yard": the planet.
func union_counts(kind: String = "yard") -> Vector2i:
	var cellset: Array[int] = []
	for c: int in _owners:
		for id: String in _owners[c]:
			if kind == "" or _kind[id] == kind:
				cellset.append(c)
				break
	return _tally(cellset)


## Counted hexes with more than one owner, grouped by the exact owners: "a+b" -> PackedInt32Array.
## kinds: restrict to owners of these kinds (["yard"] = hexes shared by two yards).
func seams(kinds: Array = []) -> Dictionary:
	var out: Dictionary = {}
	for c: int in _owners:
		if not counts_cell(c):
			continue
		var who: Array = []
		for id: String in _owners[c]:
			if kinds.is_empty() or _kind[id] in kinds:
				who.append(id)
		if who.size() < 2:
			continue
		var key := "+".join(PackedStringArray(who))
		var list: PackedInt32Array = out.get(key, PackedInt32Array())
		list.append(c)  # a packed array in a Dictionary is a copy: write it back
		out[key] = list
	return out


## Counted hexes of owner `id` that no owner of kind `other_kind` measures.
func outside(id: String, other_kind: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in _lists.get(id, PackedInt32Array()):
		if not counts_cell(c):
			continue
		var found := false
		for o: String in _owners[c]:
			if o != id and _kind[o] == other_kind:
				found = true
				break
		if not found:
			out.append(c)
	return out


## Sum over owners of a kind minus the union: how many counted hexes that kind counts twice or more.
func double_counted(kind: String = "yard") -> Vector2i:
	var total := Vector2i.ZERO
	for id: String in ids(kind):
		total += counts(id)
	return total - union_counts(kind)


## Holds the game's numbers against this ledger. Returns the list of differences (empty = agree).
## sm: the game's SiteManager. town: its Bellford, or null.
func reconcile(sm: SiteManager, town: Bellford = null) -> Array[String]:
	var diff: Array[String] = []
	for id: String in ids("yard"):
		var i := int(id.get_slice(":", 1))
		var theirs: Vector2i = sm.region_counts(i)
		if theirs != counts(id):
			diff.append("%s: game %s, ledger %s" % [id, theirs, counts(id)])
	var planet: Vector2i = sm.planet_counts()
	if planet != union_counts("yard"):
		diff.append("planet: game %s, ledger %s" % [planet, union_counts("yard")])
	if town != null:
		for bank: String in ["west", "east"]:
			var list: PackedInt32Array = town.west_cells if bank == "west" else town.east_cells
			town._measure_bank(bank, list)
			if town.totals[bank] != counts("section:" + bank):
				diff.append("section:%s: game %s, ledger %s" % [bank, town.totals[bank], counts("section:" + bank)])
	return diff


## The ledger for a real game: every yard of `sm` and, with a river, both banks.
static func of_game(sm: SiteManager, town: Bellford = null) -> RefCounted:
	var led: RefCounted = (load("res://systems/fable/f121/recovery_ledger.gd") as GDScript).new(sm.grid, sm.cells)
	for i: int in sm.sites.size():
		led.add_yard(i, int(sm.sites[i]["cell"]), SiteManager.REGION_RINGS)
	if town != null:
		led.add_section("west", town.west_cells)
		led.add_section("east", town.east_cells)
	return led
