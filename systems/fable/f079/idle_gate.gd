extends RefCounted
## F079: lets a distant robot with provably nothing to do sleep until something changes.
##
## Today every distant robot (a record) is stepped every SphereCrew.far_every seconds,
## and an idle one searches its base's whole reach for work again every 0.6 to 1.0 s.
## At a base with nothing dirty left that search can never succeed, so a finished,
## fully staffed planet pays for a full round of searches about once a second for ever.
##
## The gate replaces that polling with events. It keeps, per base, the set of dirty
## hexes in the crew's reach, kept current by SphereCells.cell_changed (every write to
## a hex emits it: Lumi, robots, the catch-up, world events). A robot sleeps only while
##   - it is a record, idle, with a failed search behind it (rescan > 0), not called,
##   - no Command paint exists (painted work has its own rules),
##   - its base is not the Bellford home yard (its reach follows the bridge),
##   - its base has no dirty land (cleaners), no dirty lake (Skimmers), or neither and
##     no bale waiting anywhere near it (Haul Bugs).
## The moment a hex in reach turns dirty, a bale appears, paint is added or the robot
## is given anything to do, it is stepped again on the very next far step. Slept time
## is added to the robot's idle log, exactly what the skipped steps would have added.
##
## step_far() is SphereCrew.tick's own far loop with the gate in it; the proposed diff
## for that loop is in docs/fable/F079.md.

const MARGIN_M := 20.0

var crew: SphereCrew
var thinks := 0
var skips := 0
var _dirty_land: Dictionary = {}   # hub -> {cell: true}
var _dirty_water: Dictionary = {}  # hub -> {cell: true}
var _hubs_of: Dictionary = {}      # cell -> PackedInt32Array of tracked hubs that reach it
var _slept: Dictionary = {}        # robot slot -> seconds not yet logged
var _bales_n := -1
var _bale_hubs: Dictionary = {}    # hub -> bales waiting near it


func _init(p_crew: SphereCrew) -> void:
	crew = p_crew
	crew.cells.cell_changed.connect(_on_cell)


## Reads every base's reach once (about 4 ms a base): do it behind the loading screen.
func warm() -> void:
	for u: Dictionary in crew.units:
		if not (int(u["hub"]) == crew.hub_cell and crew.crossing != null):
			_track(int(u["hub"]))


func close() -> void:
	flush()
	if crew != null and crew.cells != null and crew.cells.cell_changed.is_connected(_on_cell):
		crew.cells.cell_changed.disconnect(_on_cell)


func _dirty_now(cell: int) -> bool:
	return crew.cells.is_dirty(cell) or crew.water_dirty(cell)


func _track(hub: int) -> void:
	if _dirty_land.has(hub):
		return
	var land := {}
	var water := {}
	var g := crew.grid
	var lim := crew.region_m() + MARGIN_M
	for cell: int in g.cells_around(hub, crew.rings * 2 + 8):
		if g.centers[cell].angle_to(g.centers[hub]) * g.radius_m > lim:
			continue
		var hubs: PackedInt32Array = _hubs_of.get(cell, PackedInt32Array())
		hubs.append(hub)
		_hubs_of[cell] = hubs
		if crew.water_dirty(cell):
			water[cell] = true
		elif crew.cells.is_dirty(cell):
			land[cell] = true
	_dirty_land[hub] = land
	_dirty_water[hub] = water


func _on_cell(cell: int) -> void:
	if not _hubs_of.has(cell):
		return
	var is_water: bool = crew.cells.state[cell] == 5
	var dirty := _dirty_now(cell)
	for hub: int in _hubs_of[cell]:
		var land: Dictionary = _dirty_land[hub]
		var water: Dictionary = _dirty_water[hub]
		land.erase(cell)
		water.erase(cell)
		if dirty:
			(water if is_water else land)[cell] = true


func _count_bales() -> void:
	if crew.bales.size() == _bales_n:
		return
	_bales_n = crew.bales.size()
	_bale_hubs.clear()
	for b: Dictionary in crew.bales:
		var hub := crew.nearest_hub(b.get("dir", crew.grid.centers[int(b["cell"])]))
		_bale_hubs[hub] = int(_bale_hubs.get(hub, 0)) + 1


func _painted() -> bool:
	for role: Variant in crew.zones:
		if not (crew.zones[role] as Dictionary).is_empty():
			return true
	return false


## May this record skip its far step?
func asleep(u: Dictionary, painted: bool) -> bool:
	if painted or str(u["mode"]) != "idle" or float(u["rescan"]) <= 0.0 or bool(u.get("called", false)):
		return false
	var hub := int(u["hub"])
	if hub == crew.hub_cell and crew.crossing != null:
		return false
	if not (u["carry"] as Array).is_empty() or float(u["hopper"]) > 0.0 or u.has("manual_raw"):
		return false
	_track(hub)
	match str(u["role"]):
		"clean":
			return (_dirty_land[hub] as Dictionary).is_empty()
		"skim":
			return (_dirty_water[hub] as Dictionary).is_empty()
		"haul":
			return (_dirty_land[hub] as Dictionary).is_empty() and (_dirty_water[hub] as Dictionary).is_empty() \
				and int(_bale_hubs.get(hub, 0)) == 0
	return false


## SphereCrew.tick's far loop for one far step of `dt` seconds, with the gate.
func step_far(dt: float) -> void:
	_count_bales()
	var painted := _painted()
	for u: Dictionary in crew.units:
		if u["bot"] != null:
			continue
		if asleep(u, painted):
			_slept[u["slot"]] = float(_slept.get(u["slot"], 0.0)) + dt
			skips += 1
			continue
		_wake(u)
		SphereCrewSim.advance(u["rec"], dt, crew.surface.radius)
		crew._think(u, dt)
		thinks += 1
		if crew._focus_dist(crew.unit_dir(u)) < SphereCrew.PROMOTE_M and crew.near_count() < crew.max_near:
			crew._promote(u)


func _wake(u: Dictionary) -> void:
	var t := float(_slept.get(u["slot"], 0.0))
	if t > 0.0:
		u["log"]["idle_s"] = float(u["log"]["idle_s"]) + t
		_slept.erase(u["slot"])
		u["rescan"] = 0.0  # look at once: something changed


## Writes every sleeper's time into its log (before a save or a report reads the logs).
func flush() -> void:
	for u: Dictionary in crew.units:
		var t := float(_slept.get(u["slot"], 0.0))
		if t > 0.0:
			u["log"]["idle_s"] = float(u["log"]["idle_s"]) + t
	_slept.clear()
