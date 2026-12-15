extends RefCounted
## F042: where a net load goes once SphereCrew._shore_slot's three waterfront rows
## are full. Today that function then returns the shore anchor itself, so every
## further bale lands on one point.
##
## slot() walks outward from the anchor, ring by ring, over land a Haul Bug of this
## base can drive to, and returns the first free point of a staggered grid that is:
##   dry        inside a land cell, no nearer the water than the first row stands
##   spaced     SHORE_GAP_M from every bale already lying there
##   reachable  crew.can_haul(), not blocked, not walled in, outside buildings
##   clear      RAMP_CLEAR_M from both bridge ramps and off the deck
## Pure: it reads the crew and changes nothing. The caller appends the bale.
##
## PENDING integration (group 3 owns robots/sphere/sphere_crew.gd), see docs/fable/F042.md:
##   _shore_slot(), last line:  return anchor
##   becomes:                   return ShoreOverflow.slot(self, anchor, hub)

const MAX_RINGS := 8
const RAMP_CLEAR_M := 4.0
const ROW_M := SphereCrew.SHORE_GAP_M * 0.8660254  # staggered rows keep the full gap


## `avoid`: extra unit directions to keep RAMP_CLEAR_M from (tests; the crew's own
## crossing ramps are always included).
static func slot(crew: SphereCrew, anchor: Vector3, hub: int, avoid: Array[Vector3] = []) -> Vector3:
	var grid := crew.grid
	var radius := crew.surface.radius
	var gap := SphereCrew.SHORE_GAP_M
	var start := grid.cell_at(anchor)
	var keep_off := avoid.duplicate()
	if crew.crossing != null:
		for ramp: Variant in crew.crossing.ramps:
			if ramp is Vector3:
				keep_off.append(ramp)
		for end: Variant in crew.crossing.lanes:
			for lane: Variant in crew.crossing.lanes[end]:
				if lane is Vector3:
					keep_off.append(lane)
	var reach := (float(MAX_RINGS) + 1.5) * grid.distance_m(start, grid.neighbors(start)[0]) / radius
	var occupied: Array[Vector3] = []
	for bale: Dictionary in crew.bales:
		var at: Vector3 = bale.get("dir", grid.centers[int(bale["cell"])])
		if at.angle_to(anchor) < reach:
			occupied.append(at)
	var walls: SphereSwarm = crew._walls_at(hub) if not crew._site_obs.is_empty() else crew.swarm
	for c: int in grid.cells_around(start, MAX_RINGS):
		if crew.cells.state[c] == 5 or crew.blocked.has(c) or crew._no_land_way(c) or not crew.can_haul(hub, c):
			continue
		if crew.crossing and (c == crew.crossing.west_end or c == crew.crossing.east_end):
			continue
		var land := grid.centers[c]
		var toward := Vector3.ZERO
		var width := INF
		for nb: int in grid.neighbors(c):
			if crew.cells.state[nb] == 5:
				toward += grid.centers[nb].slide(land)
				width = minf(width, grid.distance_m(c, nb))
		var on_shore := width != INF
		if not on_shore:
			width = grid.distance_m(c, grid.neighbors(c)[0])
			toward = anchor.slide(land)
		if toward.length_squared() < 1e-12:
			toward = SphereMath.any_perpendicular(land)
		toward = toward.normalized()
		var along := land.cross(toward).normalized()
		var wet_edge := width * 0.16 if on_shore else width * 0.42
		var rows := ceili(width * 0.42 / ROW_M)
		for row: int in range(-rows, rows + 1):
			var out := -float(row) * ROW_M  # row 0 first, then alternately inland and outward
			if out > wet_edge:
				continue
			for i: int in [0, 1, -1, 2, -2, 3, -3]:
				var offset := toward * out + along * ((float(i) + (0.5 if absi(row) % 2 == 1 else 0.0)) * gap)
				if offset.length() > width * 0.42:
					continue
				var p: Vector3 = land if offset.length() < 0.001 else SphereMath.advance(land, offset.normalized(), offset.length() / radius)[0]
				if grid.cell_at(p) != c:
					continue
				if walls != null and crew._inside_building(p, SphereCrew.HAUL_CLEAR_M, walls):
					continue
				if crew.crossing and crew.crossing.on_deck(p):
					continue
				if _near(p, keep_off, RAMP_CLEAR_M / radius) or _near(p, occupied, (gap - 0.01) / radius):
					continue
				return p
	return anchor  # eight rings of bank are full: nothing better is known here


static func _near(p: Vector3, points: Array[Vector3], angle: float) -> bool:
	for q: Vector3 in points:
		if p.angle_to(q) < angle:
			return true
	return false
