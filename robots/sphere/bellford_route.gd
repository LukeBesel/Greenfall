extends RefCounted
## The road between Bellford's two banks. The water hexes remain water for skimmers.
## The road joins two dry cells. Both live bots and distant records follow the same ramps.

var town: Bellford
var west: Dictionary = {}
var east: Dictionary = {}
var west_end: int
var east_end: int
var lanes: Dictionary = {}  # destination bank's end cell -> [entry, exit] unit directions
var ramps: Dictionary = {}
var _radius: float
var _deck_dir: Vector3
var _deck_range_sq: float
var _pad: PackedInt32Array


func _init(grid: SphereGrid, home: int, site: Bellford) -> void:
	town = site
	_radius = grid.radius_m
	for c: int in town.west_cells:
		west[c] = true
	for c: int in town.east_cells:
		east[c] = true
	west[home] = true
	# The landing pad and its buildings are excluded from bank percentages. The depot and
	# Bot Bay can sit in one of those neighbouring cells rather than the exact home cell.
	_pad = grid.cells_around(home, 2)
	var span := town.bridge
	var a := span.global_position
	var b := span.to_global(Vector3(span.length, span.deck_h(span.length), 0.0))
	west_end = grid.cell_at(a.normalized())
	east_end = grid.cell_at(b.normalized())
	west[west_end] = true
	east[east_end] = true
	_deck_dir = a.normalized()
	_deck_range_sq = pow((span.length + span.width) / _radius, 2.0)
	# Opposing traffic keeps to separate sides even when a Haul Bug becomes a record mid-span.
	var side := span.global_basis.z * minf(1.1, span.width * 0.17)
	lanes[east_end] = [(a + side).normalized(), (b + side).normalized()]
	lanes[west_end] = [(b - side).normalized(), (a - side).normalized()]
	for lane: Array in lanes.values():
		for point: Vector3 in lane:
			ramps[point] = true


func crosses(a: int, b: int) -> bool:
	return (east.has(a) and (west.has(b) or _pad.has(b))) or (east.has(b) and (west.has(a) or _pad.has(a)))


## [F036] A home robot standing on the east bank while the bridge is down. No job the home crew
## may take can be reached from there, so it must wait for the repair without claiming anything.
func cut_off(cell: int) -> bool:
	return east.has(cell) and not Bellford.bridge_fixed()


func includes(c: int) -> bool:
	return west.has(c) or east.has(c)


## Every job across the river has the same approach up to the far ramp.
## A block opposite the robot can be a long drive back along the other shore.
func search_from(cell: int, bank: Dictionary, over_water: bool) -> int:
	var exit := east_end if bank.has(east_end) else west_end
	# A save midspan records the water hex below the deck.
	return exit if over_water or crosses(cell, exit) else cell


## Estimate a haul along the actual lane. Avoid running A* for every loose bale.
func distance_m(a: int, start: Vector3, b: int, finish: Vector3) -> float:
	if not crosses(a, b):
		return start.angle_to(finish) * _radius
	var lane: Array = lanes[east_end if east.has(b) else west_end]
	var entry: Vector3 = lane[0]
	var exit: Vector3 = lane[1]
	return (start.angle_to(entry) + entry.angle_to(exit) + exit.angle_to(finish)) * _radius


func on_deck(d: Vector3) -> bool:
	return d.distance_squared_to(_deck_dir) < _deck_range_sq and Bellford.bridge_fixed() and town.bridge.on_deck(d * _radius)


func ground(d: Vector3) -> Vector3:
	var p := town.bridge.to_local(d * _radius)
	p.y = town.bridge.deck_h(p.x)
	return town.bridge.to_global(p)


## Once the bridge opens, the crew tackles the newly accessible town before wandering
## farther out on the starting bank. An explicit Command order always takes priority.
func preferred() -> Dictionary:
	if not Bellford.bridge_fixed():
		return west if float(town.shares["west"]) < town.west_needed() else {}
	var goal := town.bank_goal()
	if float(town.shares["east"]) < goal:
		return east
	if float(town.shares["west"]) < goal:
		return west
	return {}


## The saved regional estimate and play-time catch-up use identical reachable ground.
func region(ordinary: PackedInt32Array) -> PackedInt32Array:
	var repaired := Bellford.bridge_fixed()
	var accessible := preferred().duplicate()
	for c: int in ordinary:
		if repaired or not east.has(c):
			accessible[c] = true
	accessible.merge(west)
	if repaired:
		accessible.merge(east)
	return PackedInt32Array(accessible.keys())
