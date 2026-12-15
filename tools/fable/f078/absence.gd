extends "res://tools/fable/f076/slot_swap.gd"
## F078 harness: a long absence on a staged Verdance, in the real game.
##
## Three staffed bases (two Scoopies and a Haul Bug each, plus Skimmers):
##   home    the start yard; the bridge is not repaired; its lakes are emptied first
##   busy    a distant base that is not built or woken, with junk and lakes round it
##   full    a distant unbuilt base whose whole region is cleaned first
## The absence is run both ways the game has: Lumi elsewhere on the planet (every robot
## a record stepped by SphereCrew.run_far and SphereCrewSim.advance) and Lumi on
## another planet (OrbitCrews.catch_up, what RemoteProgress.arrive calls on landing).

var home := -1
var busy := -1
var full := -1
var far_focus: Node3D


func stage() -> void:
	var c := crew()
	var g := orbit().globe
	home = c.hub_cell
	busy = int(g.sites[3]["cell"])
	full = int(g.sites[4]["cell"])
	for cell: int in g.grid.cells_around(full, c.rings * 2 + 8):
		if SphereWork._dirty(g.cells, cell):
			c.work_cell(cell, 0.0)
	for cell: int in disc(home):
		if g.cells.state[cell] == 5 and SphereWork._dirty(g.cells, cell):
			c.work_cell(cell, 0.0)
	for hub: int in [home, busy, full]:
		var tag := tag_of(hub)
		for i: int in 2:
			c.spawn("scoopie", 0, hub, hub, "%s-scoop-%d" % [tag, i])
		c.spawn("haulbug", 0, hub, hub, "%s-haul" % tag)
		c.spawn("skimmer", 0, hub, hub, "%s-skim" % tag)


func tag_of(hub: int) -> String:
	return "home" if hub == home else ("busy" if hub == busy else "full")


## Lumi leaves: the crew's focus moves to the far side of the planet and every robot
## becomes a record.
func leave() -> void:
	var c := crew()
	far_focus = Node3D.new()
	world.add_child(far_focus)
	far_focus.global_position = c.surface.ground(-c.grid.centers[home])
	c.focus = far_focus
	await play(0.3)


## Every dirty cell of the planet right now: {cell: true}.
func dirty_set() -> Dictionary:
	var out := {}
	var cells := orbit().globe.cells
	for cell: int in cells.state.size():
		if SphereWork._dirty(cells, cell):
			out[cell] = true
	return out


## Which staged base a cell belongs to by distance ("" beyond every region), and how far.
func owner_of(cell: int) -> Array:
	var g := orbit().globe.grid
	var best := ""
	var best_m := INF
	for hub: int in [home, busy, full]:
		var m := g.centers[cell].angle_to(g.centers[hub]) * g.radius_m
		if m < best_m:
			best_m = m
			best = tag_of(hub)
	return [best, best_m]


func units_round(hub: int) -> Array:
	var lists: Array = orbit().crews._region_lists(hub)
	var cells := orbit().globe.cells
	return [SphereWork.units_left(cells, lists[0]), SphereWork.units_left(cells, lists[1])]


func robots_of(hub: int) -> Array:
	var out: Array = []
	for u: Dictionary in crew().units:
		if int(u["hub"]) == hub:
			out.append(u)
	return out


## The cells a live crew of `hub` can be sent to: within SphereCrew.region_m of the hub.
func disc(hub: int) -> PackedInt32Array:
	var c := crew()
	var out := PackedInt32Array()
	var lim := c.region_m()
	for cell: int in c.grid.cells_around(hub, c.rings * 2 + 6):
		if c.grid.centers[cell].angle_to(c.grid.centers[hub]) * c.grid.radius_m <= lim:
			out.append(cell)
	return out


## Junk units in the hub's disc right now: [land, water].
func disc_units(hub: int) -> Array:
	var cells := orbit().globe.cells
	var land := 0.0
	var water := 0.0
	for cell: int in disc(hub):
		if SphereWork._dirty(cells, cell):
			if cells.state[cell] == 5:
				water += cells.junk[cell] * SphereWork.UNITS_PER_WATER_CELL
			else:
				land += cells.junk[cell] * SphereWork.UNITS_PER_CELL
	return [land, water]


## Cells that turned clean between two dirty_set() calls, as {"base/land|water": n},
## plus "east" (beyond the unrepaired bridge) and "outside" (beyond every disc).
func cleaned_between(before: Dictionary, after: Dictionary) -> Dictionary:
	var out := {"east": 0, "outside": 0}
	var c := crew()
	var cells := orbit().globe.cells
	for cell: int in before:
		if after.has(cell):
			continue
		var o: Array = owner_of(cell)
		var k := "%s/%s" % [o[0], "water" if cells.state[cell] == 5 else "land"]
		out[k] = int(out.get(k, 0)) + 1
		if float(o[1]) > c.region_m() and str(o[0]) != "home":  # home's crew also has the west bank (Bellford)
			out["outside"] += 1
		if c.crossing != null and c.crossing.east.has(cell):
			out["east"] += 1
	return out


func log_sum(hub: int, type_id: String, key: String) -> float:
	var n := 0.0
	for u: Dictionary in robots_of(hub):
		if str(u["type"]) == type_id:
			n += float(u["log"][key])
	return n
