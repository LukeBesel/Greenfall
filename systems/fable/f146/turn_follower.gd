extends RefCounted
## [F146] Walk the game's own bearing, one metre at a time, as a player who trusts the arrow does.
##
## `heading` is any Callable(here: Vector3) -> Vector3 (the point the arrow aims at). The follower
## moves straight toward it over the real ground and deck and records how the walk ends:
##   "lane"   reached the service lane (or `arrive_m` from the pad)
##   "water"  the next metre is a water hex that is not the repaired deck
##   "cycle"  came back to a spot it left more than `CYCLE_GAP` steps ago
##   "stall"  the bearing stopped moving it
##   "long"   still walking after `max_m`

const STEP_M := 1.0
const CYCLE_GAP := 40
const CELL_M := 0.5

var globe: OrbitPlanet
var pad: Vector3
var arrive_m: float = 150.0


func _init(p_globe: OrbitPlanet, p_pad: Vector3) -> void:
	globe = p_globe
	pad = p_pad


func floor_at(p: Vector3) -> Variant:
	if Bellford.deck_at(p):
		var span := Bellford.inst.bridge
		var local := span.to_local(p)
		local.y = span.deck_h(local.x)
		return span.to_global(local)
	if globe.cells.state[globe.grid.cell_at_exact(p)] == 5:
		return null
	return globe.terrain.ground(p.normalized())


func walk(start: Vector3, heading: Callable, max_m: float) -> Dictionary:
	var pos := start
	var seen: Dictionary = {}
	var walked := 0.0
	var steps := 0
	var end := "long"
	var trail := PackedVector3Array([pos])
	var frame := SphereGrid.frame(start.normalized())
	while walked < max_m:
		if globe.terrain.on_service_road(pos) or pos.distance_to(pad) < arrive_m:
			end = "lane"
			break
		var aim: Vector3 = heading.call(pos)
		var flat := (aim - pos).slide(pos.normalized())
		if flat.length() < 0.05:
			end = "stall"
			break
		var to: Variant = floor_at(pos + flat.normalized() * minf(STEP_M, flat.length()))
		if to == null:
			end = "water"
			break
		var moved := pos.distance_to(to)
		if moved < 0.02:
			end = "stall"
			break
		pos = to
		walked += moved
		steps += 1
		if steps % 8 == 0:
			trail.append(pos)
		var local := (pos - start) * frame
		var key := Vector2i(roundi(local.x / CELL_M), roundi(local.z / CELL_M))
		if seen.has(key) and steps - int(seen[key]) > CYCLE_GAP:
			end = "cycle"
			break
		seen[key] = steps
	trail.append(pos)
	return {"end": end, "walked_m": walked, "at": pos, "trail": trail}
