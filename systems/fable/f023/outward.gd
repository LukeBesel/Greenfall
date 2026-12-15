extends RefCounted
## F023 candidate. Unpainted cleaning grows outward from the hub in a bounded
## band instead of following each cleaner wherever its nearest tile leads.
##
## Plug in with `picker = Outward.new(band)` then `crew.idle_picker = picker.pick`
## and keep `picker` referenced (a Callable does not). Per call: find the
## innermost hub ring that still holds free work, then let the crew's own
## search claim the nearest such tile to the robot within `band` rings of it.
## Eligibility (claims, skips, water, the closed bridge, roads to the scale)
## stays SphereCrew's. When the band has nothing the robot can take, -1 hands
## the choice back to the ordinary search, so no robot idles that would work.

## Rings beyond the innermost free work a cleaner may take. AUTO widens the
## band until it holds PER_CLEANER free tiles for each cleaner of the hub, so a
## large crew is not sent across a thin ring for the last few tiles.
const AUTO := -1
const PER_CLEANER := 3
var band: int
## What the last picks did, for reports: {banded, fallback}.
var stats := {"banded": 0, "fallback": 0}
var _rings := {}  # hub -> {cell: ring}
var _bands := {}  # "hub|ring" -> {cell: true}


func _init(p_band: int = 1) -> void:
	band = maxi(p_band, AUTO)


func pick(crew: SphereCrew, from: int, hub: int, lim: float, role: String, who: String) -> int:
	if role != "clean":
		return -1
	var survey: Dictionary = crew._survey_for(hub) if lim == crew.region_m() else {}
	var ring_of := _ring_map(crew, hub, lim, survey)
	var closed: bool = crew.crossing != null and hub == crew.hub_cell and not Bellford.bridge_fixed()
	var inner := -1
	var free := {}  # ring -> free tiles
	for c: int in ring_of:
		var r := int(ring_of[c])
		if crew.wants(role, c) and not crew.is_claimed(c) \
				and float(crew._skip.get(c, -1.0)) < crew._t and not crew.blocked.has(c) \
				and not (closed and crew.crossing.east.has(c)):
			free[r] = int(free.get(r, 0)) + 1
			if inner < 0 or r < inner:
				inner = r
	if inner < 0:
		return -1
	var width := band
	if band == AUTO:
		var crew_n := 0
		for u: Dictionary in crew.units:
			if int(u["hub"]) == hub and str(u["role"]) == role:
				crew_n += 1
		var have := int(free[inner])
		width = 0
		while have < PER_CLEANER * crew_n and width < 64:
			width += 1
			have += int(free.get(inner + width, 0))
	var cells := _band(hub, ring_of, inner + width)
	# A named survey is the counted ground: take it first inside the band.
	if not survey.is_empty():
		var counted := {}
		for c: int in cells:
			if survey.has(c) and not crew.cells.has_flag(c, SphereCells.F_HUB):
				counted[c] = true
		if not counted.is_empty():
			var first := crew._claim_in(from, hub, lim, role, who, counted)
			if first >= 0:
				stats["banded"] += 1
				return first
	var target := crew._claim_in(from, hub, lim, role, who, cells)
	stats["banded" if target >= 0 else "fallback"] += 1
	return target


func _ring_map(crew: SphereCrew, hub: int, lim: float, survey: Dictionary) -> Dictionary:
	var key := "%d|%d|%d" % [hub, int(lim), survey.size()]
	if not _rings.has(key):
		var grid := crew.grid
		var home: bool = crew.crossing != null and hub == crew.hub_cell
		var out := {hub: 0}
		var front := PackedInt32Array([hub])
		var depth := 0
		while not front.is_empty():
			depth += 1
			var nxt := PackedInt32Array()
			for c: int in front:
				for nb: int in grid.neighbors(c):
					if out.has(nb):
						continue
					if grid.distance_m(nb, hub) < lim or survey.has(nb) or (home and crew.crossing.includes(nb)):
						out[nb] = depth
						nxt.append(nb)
			front = nxt
		_rings[key] = out
		_bands.clear()
	return _rings[key]


func _band(hub: int, ring_of: Dictionary, upto: int) -> Dictionary:
	var key := "%d|%d|%d" % [hub, upto, ring_of.size()]
	if not _bands.has(key):
		var out := {}
		for c: int in ring_of:
			if int(ring_of[c]) <= upto:
				out[c] = true
		_bands[key] = out
	return _bands[key]
