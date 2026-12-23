class_name Bellford
extends Node
## Bellford, the start city on Verdance, and its river the Wend (data/bellford.json,
## docs/BELLFORD.md). Made by OrbitSites when the globe has a river (OrbitPlanet.bellford_v >= 1).
## - Banks: the land hexes within city_r_m of the start pad, split by the river into the west bank
##   (the pad's side) and the east bank (across the bridge). share(bank) = the cleaned part of it
##   (water and hub ground left out, as the HUD's planet %).
## - The bridge (BellfordBridge): broken until Lumi repairs it at the repair spot on its west end
##   (data cost, once the west bank is west_share clean). Repaired, its deck is land for Lumi
##   (Patch._water_at asks deck_at) and its colliders carry him over.
## - Flags for the story and missions (GameState.flags, saved with the game):
##     bellford_bridge_fixed  the bridge is repaired (also what rebuilds it fixed on a load)
##     bellford_banks_clean   both banks reached banks_goal (the short rocket's parts are found)
## - Static API for goals and other threads: Bellford.active(), share("west"|"east"),
##   bridge_fixed(), repair_spot() (world point), on_east(world point), deck_at(world point).
## Dev: --bellford-report prints [bellford] lines; --bellford-fix repairs the bridge at once;
## --bellford-at=bridge|east|west puts Lumi there once the world is up.

const POLL_S: float = 2.0
const EXIT_RADIUS: float = GlobeSpec.HEX_M
const FLAG_FIXED: String = "bellford_bridge_fixed"
const FLAG_BANKS: String = "bellford_banks_clean"

static var inst: Bellford = null

var so: SliceOrbit
var geo: Dictionary = {}
var bridge: BellfordBridge
var west_cells := PackedInt32Array()
var east_cells := PackedInt32Array()
var _ramp_cells: Dictionary = {}
var shares: Dictionary = {"west": 0.0, "east": 0.0}
var totals := {"west": Vector2i.ZERO, "east": Vector2i.ZERO}
var _t: float = 0.0
var _survey_revision := -1
var _registered: bool = false
var _bank_from := Vector3.ZERO
var _bank_goal := Vector3.ZERO
var _bank_aim := Vector3.ZERO
var _bank_path := PackedInt32Array()


static func attach(p_so: SliceOrbit) -> Bellford:
	var g: OrbitPlanet = p_so.globe
	if g == null or g.bellford_v < 1 or g.bellford.is_empty():
		return null
	var b := Bellford.new()
	b.name = "Bellford"
	b.so = p_so
	b.geo = g.bellford
	p_so.w.add_child(b)
	return b


func _ready() -> void:
	inst = self
	_split_banks()
	_build_bridge()
	_measure()
	StreetWakes.attach(self)
	if DevHooks.has("bellford-fix"):
		_fix(true)
	if DevHooks.has("bellford-at"):
		_dev_place.call_deferred()
	if DevHooks.has("bellford-report"):
		report.call_deferred()
	if DevHooks.has("bellford-view"):
		_dev_view.call_deferred()
	if DevHooks.has("bellford-clip"):
		_dev_clip.call_deferred()


func _exit_tree() -> void:
	if inst == self:
		inst = null


# --- Static API --------------------------------------------------------------------------------------

static func active() -> bool:
	return inst != null and is_instance_valid(inst)


static func share(bank: String) -> float:
	return float(inst.shares.get(bank, 0.0)) if active() else 0.0


static func bridge_fixed() -> bool:
	return bool(GameState.flags.get(FLAG_FIXED, false))


static func repair_spot() -> Vector3:
	if not active() or inst.bridge == null:
		return Vector3.ZERO
	return inst.bridge.repair_anchor.global_position


static func on_east(p: Vector3) -> bool:
	if not active():
		return false
	return not BellfordRiver.west(inst.geo, BellfordRiver.to_site(inst.geo, p))


## Whether a world point is on the repaired bridge's deck (land for Lumi, not water).
static func deck_at(p: Vector3) -> bool:
	if not active() or inst.bridge == null or not bridge_fixed():
		return false
	return inst.bridge.on_deck(p)


static func cfgv(key: String, def: Variant) -> Variant:
	return BellfordRiver.cfg().get(key, def)


static func bcfg() -> Dictionary:
	return BellfordRiver.cfg().get("bridge", {})


# --- Banks -------------------------------------------------------------------------------------------

func _split_banks() -> void:
	var g: OrbitPlanet = so.globe
	var r: float = float(cfgv("city_r_m", 430.0))
	var ec: Dictionary = BellfordRiver.cfg().get("east_town", {})
	var reach: float = maxf(r, BellfordRiver.east_core(geo).length() + float(ec.get("houses_r_m", 230.0)))
	var wl: Array[int] = []
	var el: Array[int] = []
	var axis: Vector2 = geo["N"]
	var span: Dictionary = geo["bridge"]
	# Include a full block outside the arrow's range. Otherwise following a
	# marked block to its nearest pieces switches the guide back to the arrow.
	var clearance := GlobeSpec.HEX_M + maxf(EXIT_RADIUS, float(bcfg().get("width_m", 7.0)) * 0.5)
	_ramp_cells.clear()
	for c: int in g.grid.cells_within(geo["c0"], reach):
		if g.cells.state[c] == 5 or (g.cells.flags[c] & SphereCells.F_HUB) != 0:
			continue
		var sp: Vector2 = BellfordRiver.to_site(geo, g.grid.centers[c])
		# The first block at each end can straddle the deck. Point Lumi
		# at open ground while still counting every clear on either bank.
		var nearest := axis * clampf(sp.dot(axis), float(span.a), float(span.b))
		if sp.distance_to(nearest) < clearance:
			_ramp_cells[c] = true
		var near: bool = sp.length() <= r
		if BellfordRiver.west(geo, sp):
			if near:
				wl.append(c)
		elif near or BellfordRiver.in_east_town(geo, sp):
			el.append(c)
	west_cells = PackedInt32Array(wl)
	east_cells = PackedInt32Array(el)


## Use the measured survey, never the infinite half-plane beyond the river.
func _bank_key(cell: int) -> String:
	if west_cells.has(cell):
		return "west"
	if east_cells.has(cell):
		return "east"
	return ""


func section_name(cell: int) -> String:
	return _bank_label(_bank_key(cell))


func _bank_label(key: String) -> String:
	match key:
		"west": return tr("West Bank")
		"east": return tr("East Bank")
	return ""


## Read the crossing objective's cached survey. Opening a map must never
## advance the story or substitute the base radius for a bank boundary.
func section_progress(cell: int) -> Dictionary:
	var key := _bank_key(cell)
	var counts: Vector2i = totals.get(key, Vector2i.ZERO)
	if counts.y <= 0:
		return {}
	return {"name": _bank_label(key), "ok": counts.x, "n": counts.y, "frac": float(counts.x) / counts.y}


static func progress_at(grid: SphereGrid, cell: int) -> Dictionary:
	if cell < 0 or not active() or not inst.inland() or inst.so.globe.grid != grid:
		return {}
	return inst.section_progress(cell)


static func section_at(grid: SphereGrid, cell: int) -> String:
	if cell < 0 or not active() or not inst.inland() or inst.so.globe.grid != grid:
		return ""
	return inst.section_name(cell)


func can_outline(h: int, east: bool) -> bool:
	if _ramp_cells.has(h):
		return false
	return east_cells.has(h) if east else west_cells.has(h)


func _measure_bank(key: String, list: PackedInt32Array) -> void:
	var cs: SphereCells = so.globe.cells
	var n: int = 0
	var ok: int = 0
	for c: int in list:
		if cs.state[c] == 5 or (cs.flags[c] & SphereCells.F_HUB) != 0:
			continue
		n += 1
		if not cs.is_dirty(c):
			ok += 1
	totals[key] = Vector2i(ok, n)
	shares[key] = float(ok) / maxf(1.0, float(n))


func _measure() -> void:
	_survey_revision = so.globe.cells.survey_revision
	_measure_bank("west", west_cells)
	_measure_bank("east", east_cells)
	_halfway()
	var goal: float = bank_goal()
	if not bool(GameState.flags.get(FLAG_BANKS, false)) and (not inland() or bridge_fixed()) and float(shares["west"]) >= goal and float(shares["east"]) >= goal:
		GameState.flags[FLAG_BANKS] = true
		EventBus.toast.emit(tr("Rocket parts recovered from both banks."), "info")
		print("[bellford] both banks clean (west %.0f%%, east %.0f%%)" % [float(shares["west"]) * 100.0, float(shares["east"]) * 100.0])


## The west bank is the longest job on Verdance: a find halfway breaks it in two.
func _halfway() -> void:
	if not local_route() or bridge_fixed() or bool(GameState.flags.get("wend_halfway", false)) or totals.west.y <= 0:
		return
	if totals.west.x * 2 < _blocks_needed(totals.west.y, west_needed()):
		return
	GameState.flags["wend_halfway"] = true
	var find: Dictionary = cfgv("starter", {}).get("west_half", {})
	for key: String in find:
		GameState.add_currency(key, BigNum.from_float(float(find[key])))
	Audio.play("upgrade", 1.0, -5.0)
	EventBus.toast.emit(tr("Halfway to the bridge! The crew found a Settler toolbox: %s.") % Outposts.cost_text(find), "info")


func _process(delta: float) -> void:
	if not _registered:
		_register()
	_t += delta
	# A newly clean block loses its partial fill immediately. Count it on
	# the same update, even when the crew finished it across the river.
	# After the crossing story, keep the slower survey for the map.
	if _t < POLL_S and (GameState.flags.get(FLAG_BANKS, false) or _survey_revision == so.globe.cells.survey_revision):
		return
	_t = 0.0
	_measure()


# --- The bridge --------------------------------------------------------------------------------------

func _build_bridge() -> void:
	bridge = BellfordBridge.new()
	bridge.name = "WendBridge"
	so.w.add_child(bridge)
	bridge.setup(so.globe, geo, bridge_fixed())


func _register() -> void:
	var ia: Variant = so.w.get("interactables")
	if not (ia is Interactables) or bridge == null:
		return
	(ia as Interactables).register(bridge.repair_anchor, 3.2, prompt.bind(true), use, func() -> bool: return not bridge_fixed(), cost)
	_registered = true


func cost() -> Dictionary:
	return bcfg().get("cost", {"parts": 25})


func _can_repair() -> bool:
	return float(shares["west"]) >= west_needed() and GameState.can_afford_all(cost())


## Only the centre of the repair pad takes priority over handling a bale.
## Keep the rim free for pickup, even if the bale is on the marker itself.
static func at_repair_controls(p: Patch) -> bool:
	if not active() or not inst._registered or bridge_fixed() or not p.world or inst.so.w != p.world:
		return false
	var anchor := inst.bridge.repair_anchor
	if not is_instance_valid(anchor) or not anchor.is_inside_tree():
		return false
	var offset := anchor.global_position - p.global_position
	if offset.length_squared() > 3.2 * 3.2 or offset.slide(p.up()).length_squared() > 1.25 * 1.25:
		return false
	var ia := p.world.get("interactables") as Interactables
	return ia != null and inst._can_repair() and ia.nearest(p.global_position).get("node") == anchor


func inland() -> bool:
	return so != null and so.globe != null and so.globe.shore_v >= 5


func bank_goal() -> float:
	var tuning: Dictionary = cfgv("starter", {}) if inland() else {}
	return float(tuning.get("banks_goal", cfgv("banks_goal", 0.35)))


## New landings finish the home side before crossing. Existing saves retain
## the threshold that was promised when their globe was built.
func local_route() -> bool:
	return inland() and bool(GameState.flags.get("wend_local_route", false))


func west_needed() -> float:
	var total: int = totals.west.y
	if local_route() and total > 0:
		var target := int(cfgv("starter", {}).get("west_blocks", 100))
		# Scale down on unusually small banks. Avoid a second west trip.
		var limit := maxi(1, floori(total * 0.2))
		var blocks := maxi(_blocks_needed(total, bank_goal()), mini(limit, target))
		return float(blocks) / total
	var tuning: Dictionary = cfgv("starter", {}) if inland() else {}
	return float(tuning.get("west_share", bcfg().get("west_share", 0.2)))


## Earlier profiles, atypical maps without a crossing and other planets retain
## their original route. Neither a mature profile nor an old rocket loses access.
static func crossing_due() -> bool:
	if not active() or not inst.inland() or inst.bridge == null or inst.east_cells.is_empty() or inst.west_cells.is_empty():
		return false
	return not (bridge_fixed() and bool(GameState.flags.get(FLAG_BANKS, false)))


func _blocks_needed(total: int, threshold: float) -> int:
	return maxi(1, ceili(total * threshold - 0.00001))


## Keep the saved journey step stable. Completing each local job advances this
## display directly, without replaying unrelated rewards or shifting old saves.
func crossing_task() -> Dictionary:
	if not crossing_due():
		return {}
	if not bridge_fixed() and shares.west >= west_needed():
		return {"id": "wend_repair", "type": "river", "bank": "repair",
			"text": tr("Repair the Wend Bridge"),
			"desc": tr("Use {interact} at the west end of the bridge.") if GameState.can_afford_all(cost()) else tr("Find Parts in trash on the west bank."),
			"lines": [tr("The controls are at the west end. Fix the bridge so your crew can cross.")]}
	var west: bool = not bridge_fixed() or shares.east >= bank_goal()
	var key: String = "west" if west else "east"
	var threshold: float = west_needed() if not bridge_fixed() else bank_goal()
	var counts: Vector2i = totals[key]
	var need := _blocks_needed(counts.y, threshold)
	var id := "wend_approach" if not bridge_fixed() else "wend_" + key
	var result := {"id": id, "type": "river", "bank": key, "need": need, "have": counts.x,
		"text": tr("Clean the west bank") if west else tr("Clean the east bank"),
		"desc": tr("Clear blocks with your crew to recover rocket parts.")}
	# A permanent total with short sections, never a moving finish line.
	if local_route():
		result["stage"] = maxi(1, int(cfgv("starter", {}).get(key + "_stage", 1)))
	if not bridge_fixed():
		result.desc = tr("Clear blocks near home to reach the bridge controls.")
		result.lines = [tr("There are rocket parts on both banks. Start on this side of the Wend.")]
	elif not west:
		result.lines = [tr("Cross the bridge, Lumi. Your crew can bring the bales back.")]
		if Pace.lift_class() < Pace.SIZE_LARGE:
			result.desc = tr("Let your crew handle heavy junk or buy Lift Strength II at the workbench.")
	return result


## Farther from the deck the river turns back into both banks. Only find a
## land path if the direct line crosses water. Juno, the map and the marker
## share the result until Lumi moves a metre or changes destination.
func _bank_target(pos: Vector3, goal: Vector3, allow_detour := false) -> Vector3:
	if so == null or so.globe == null or so.globe.grid == null or pos.distance_squared_to(goal) <= 20.0 * 20.0:
		return goal
	if goal == _bank_goal and pos.distance_squared_to(_bank_from) < 1.0:
		return _bank_aim
	if goal != _bank_goal:
		_bank_path.clear()
	_bank_from = pos
	_bank_goal = goal
	_bank_aim = goal
	var grid := so.globe.grid
	var here := grid.cell_at_exact(pos)
	if _dry_line(pos, goal, here):
		return goal
	var at := _bank_path.find(here)
	if at < 0:
		var land := func(h: int) -> bool: return so.globe.cells.state[h] != 5
		var end := grid.cell_at_exact(goal)
		_bank_path = SpherePath.astar_grid(grid, here, end, land, 800)
		if _bank_path.is_empty() and allow_detour:
			_bank_path = _river_detour(here, end)
		at = 0
	if _bank_path.size() < 2:
		return goal
	# Look ahead across several blocks, so the beam turns at the bend
	# instead of zigzagging at each hex edge.
	for i: int in range(mini(at + 6, _bank_path.size() - 1), at - 1, -1):
		var step := so.globe.terrain.ground(grid.centers[_bank_path[i]])
		if _dry_line(pos, step, here):
			_bank_aim = step
			break
	return _bank_aim


# A pre-repair save can put Lumi across the Wend from the road.
# Only pay for this wider search when the local route failed. Keep
# the dry next step for each visited cell so cutting corners is cheap.
var _detour_end := -1
var _detour_next := PackedInt32Array()


func _river_detour(here: int, end: int) -> PackedInt32Array:
	var grid := so.globe.grid
	var state := so.globe.cells.state
	var path := PackedInt32Array()
	if state[here] == 5 or state[end] == 5:
		return path
	if _detour_end != end or _detour_next[here] < 0:
		_detour_end = end
		_detour_next.resize(grid.cell_count())
		_detour_next.fill(-1)
		_detour_next[end] = end
		var queue := PackedInt32Array([end])
		var i := 0
		while i < queue.size() and _detour_next[here] < 0:
			var at := queue[i]
			i += 1
			var base := at * SphereGrid.MAX_N
			for k: int in grid.nbr_count[at]:
				var nb := grid.nbr[base + k]
				if _detour_next[nb] < 0 and state[nb] != 5:
					_detour_next[nb] = at
					queue.append(nb)
	if _detour_next[here] >= 0:
		path.append(here)
		while here != end:
			here = _detour_next[here]
			path.append(here)
	return path


func _dry_line(pos: Vector3, goal: Vector3, cell: int) -> bool:
	var grid := so.globe.grid
	var state := so.globe.cells.state
	# Keep a metre to either side clear so Lumi can turn without
	# clipping the corner of a water hex between successive samples.
	var side := pos.cross(goal).normalized()
	var steps := clampi(ceili(pos.distance_to(goal) * 0.5), 1, 320)
	for i: int in range(1, steps + 1):
		var p := pos.lerp(goal, float(i) / steps)
		cell = grid.walk(p.normalized(), cell)
		if state[cell] == 5 or state[grid.walk((p + side).normalized(), cell)] == 5 or state[grid.walk((p - side).normalized(), cell)] == 5:
			return false
	return true


## Surveys and hand deliveries keep their own destination. Only the
## approach, crossing and dry bends along the way belong to Bellford.
static func bank_leg(world: Node, goal: Vector3) -> Vector3:
	if not active() or not inst.bridge or not inst.so or inst.so != world.get("orbit"):
		return goal
	var at := (world.get("patch") as Patch).global_position
	if not bridge_fixed():
		return inst.broken_leg(at, goal)
	var east := on_east(goal)
	if on_east(at) != east or deck_at(at):
		var hop := inst.crossing_target({"bank": "east" if east else "west"}, at)
		return hop.get("pos", goal)
	return inst._bank_target(at, goal)


## Avoid sending the beam straight across the river. On the wrong bank it
## meets Lumi at the near end, then leads him along the repaired deck.
func crossing_target(task: Dictionary, pos: Vector3) -> Dictionary:
	var bank: String = task.get("bank", "")
	var spot := repair_spot()
	if bank == "repair":
		if GameState.can_afford_all(cost()):
			return {"to": "place", "pos": _bank_target(pos, spot, true), "row": []}
		bank = "west"
	var east := bank == "east"
	var district := BellfordRiver.to_site(geo, pos)
	if not bridge_fixed() and not east and inland() and on_east(pos):
		# Across a broken bridge: the same dry way round to the controls as a paid repair.
		return {"to": "place", "pos": broken_leg(pos, spot), "row": []}
	if bridge_fixed():
		var turn := _bridge_turn(district, east, deck_at(pos))
		if not turn.is_empty():
			var aim := world_at(turn.point)
			return {"to": "place", "pos": _bank_target(pos, aim) if turn.approach else aim, "row": []}
	if not east and not bridge_fixed() and spot != Vector3.ZERO:
		# Lumi can walk round the end of the Wend before the repair. When the
		# controls are across water from him, lead him back the long way on land
		# (as the repair step does) instead of at the river opposite a west block.
		var back := _bank_target(pos, spot, true)
		if back != spot:
			return {"to": "place", "pos": back, "row": []}
	if not east and district.length() > float(cfgv("city_r_m", 430.0)) - 15.0:
		return {"to": "place", "pos": broken_leg(pos, world_at(Vector2.ZERO)), "row": []}
	if east and not BellfordRiver.in_east_town(geo, district):
		return {"to": "place", "pos": world_at(BellfordRiver.east_core(geo)), "row": []}
	return {"to": "hex", "row": []}



## With the bridge down, a west-bank goal seen from the east bank leads over dry
## ground to the repair controls (the way the first walk already goes). One shared
## goal keeps the beam, Juno, the route badge and the home badge on one bearing.
func broken_leg(pos: Vector3, goal: Vector3) -> Vector3:
	if bridge_fixed() or not inland():
		return goal
	var panel := repair_spot()
	if on_east(pos) and not on_east(goal) and panel != Vector3.ZERO:
		goal = panel
	# Past the river's end the half-plane can call Lumi "west" with water still between.
	return _bank_target(pos, goal, true)


## The banks reach past the city circle into the east town (as _split_banks).
func _in_banks(p: Vector2) -> bool:
	return p.length() <= float(cfgv("city_r_m", 430.0)) or BellfordRiver.in_east_town(geo, p)


## Share the ramp geometry without replacing the mission's cached bank path.
func _bridge_turn(district: Vector2, east: bool, on_deck: bool) -> Dictionary:
	var span: Dictionary = geo["bridge"]
	var normal: Vector2 = geo["N"]
	var exit_end := float(span.b if east else span.a)
	var at_exit := district.distance_to(normal * exit_end) < EXIT_RADIUS
	if BellfordRiver.west(geo, district) == east or on_deck or at_exit:
		var direction := 1.0 if east else -1.0
		if not on_deck and not at_exit:
			# The repair controls stand outside the rail but only six
			# metres from the ramp. Line up on dry land before crossing.
			var entry := float(span.a if east else span.b)
			var lateral := district - normal * district.dot(normal)
			var along := (district.dot(normal) - entry) * direction
			if along < -8.0 or lateral.length() > bridge.width * 0.5 - 1.5:
				var approach := normal * (entry - direction * 3.0)
				# Already beside the rail, back out along it before turning.
				if along > 1.0 and lateral.length() > bridge.width * 0.5 and lateral.length() < bridge.width * 2.0:
					approach += lateral
				return {"point": approach, "approach": true}
		# Walk off the ramp before outlining the first block. This keeps
		# the trail from alternating between the deck and the same junk.
		var runout := EXIT_RADIUS + 2.0 * GlobeSpec.HEX_M
		var finish := normal * (exit_end + runout * direction)
		return {"point": finish, "approach": false}
	return {}


## Only bend local compass bearings across the Wend. The actual pin stays
## on its chosen hex and distances continue to refer to the destination.
func compass_turn(pos: Vector3, goal: Vector3) -> Vector3:
	if not bridge or not inland() or not geo.has("bridge"):
		return goal
	var start := BellfordRiver.to_site(geo, pos)
	var end := BellfordRiver.to_site(geo, goal)
	if not _in_banks(start) or not _in_banks(end):
		return goal
	var west := BellfordRiver.west(geo, start)
	var going_east := not BellfordRiver.west(geo, end)
	if (west != going_east and not deck_at(pos)) or deck_at(goal):
		return goal
	if not bridge_fixed():
		var panel := repair_spot()
		if panel == Vector3.ZERO:
			return goal
		return panel if west else broken_leg(pos, goal)
	var turn := _bridge_turn(start, going_east, deck_at(pos))
	if turn.is_empty():
		return goal
	return BellfordRiver.to_dir(geo, turn.point) * float(geo.R)


func prompt(at_controls: bool = false) -> String:
	if bridge_fixed():
		return ""
	if float(shares["west"]) < west_needed():
		var counts: Vector2i = totals["west"]
		# A read-only prompt needs the prefix to hide the action key.
		var progress := "%s  %d / %d" % [tr("Clean the west bank"), counts.x, _blocks_needed(counts.y, west_needed())]
		return "~ " + progress if at_controls else progress
	if not GameState.can_afford_all(cost()):
		var missing := Currencies.need_text(cost(), true)
		return "~ " + missing if at_controls else missing
	return tr("E   Repair the Wend Bridge  (%s)") % Outposts.cost_text(cost())


func use() -> void:
	if bridge_fixed():
		return
	_measure()
	# The field already shows the live count or shortage. A queued copy
	# can play after the crew finishes the work or the bridge opens.
	if not _can_repair():
		Audio.play("blip", 0.7, -6.0)
		return
	GameState.spend_all(cost())
	_fix(false)


func _fix(instant: bool) -> void:
	GameState.flags[FLAG_FIXED] = true
	GameState.inc_stat("bellford_bridge")
	bridge.set_fixed(true, not instant)
	if not instant:
		Audio.play("clunk", 0.9, -4.0)
		EventBus.toast.emit(tr("Wend Bridge open. Your crew can cross now."), "info")
	print("[bellford] bridge repaired")


# --- Dev ---------------------------------------------------------------------------------------------

func report() -> void:
	if so.sites and so.sites.sm:
		print("[bellford] planet clean and eligible cells ", so.sites.sm.planet_counts())
	var br: Dictionary = geo.get("bridge", {})
	print("[bellford] river: %d hexes, t %.0f..%.0f m, middle %.0f m from the pad, half width %.0f m" % [int(geo.get("cells", 0)), float(geo.get("t0", 0.0)), float(geo.get("t1", 0.0)), float(geo.get("D", 0.0)), float(geo.get("hw", 0.0))])
	print("[bellford] banks: west %d hexes %.1f%% clean, east %d hexes %.1f%% clean (goal %.0f%%)" % [west_cells.size(), float(shares["west"]) * 100.0, east_cells.size(), float(shares["east"]) * 100.0, bank_goal() * 100.0])
	print("[bellford] bridge: n %.1f..%.1f (water %.1f..%.1f), %s, repair spot %s" % [float(br.get("a", 0.0)), float(br.get("b", 0.0)), float(br.get("water_a", 0.0)), float(br.get("water_b", 0.0)), "fixed" if bridge_fixed() else "broken", str(repair_spot().snapped(Vector3.ONE * 0.1))])


## A world point at site metres (on the ground).
func world_at(p: Vector2) -> Vector3:
	return so.globe.terrain.ground(BellfordRiver.to_dir(geo, p))


func _dev_place() -> void:
	await get_tree().create_timer(1.0).timeout
	var patch: Patch = so.w.get("patch")
	if patch == null:
		return
	var br: Dictionary = geo.get("bridge", {})
	var N: Vector2 = geo["N"]
	var T: Vector2 = geo["T"]
	var where: String = DevHooks.get_s("bellford-at", "bridge")
	var p: Vector2 = N * (float(br.get("a", 0.0)) - 6.0)
	if where == "east":
		p = N * (float(br.get("b", 0.0)) + 25.0)
	elif where == "west":
		p = N * (float(br.get("a", 0.0)) - 30.0)
	var at: Vector3 = world_at(p)
	var face: Vector3 = world_at(p + N * 5.0) - at
	patch.place_on_sphere(at + at.normalized() * 0.5, face)
	print("[bellford] Lumi placed at the %s (%s)" % [where, str(T)])


## --bellford-view=side|high|deck: a fixed camera on the bridge (frames and clips; rendered runs).
func _dev_view() -> void:
	await get_tree().create_timer(0.5).timeout
	var br: Dictionary = geo.get("bridge", {})
	var N: Vector2 = geo["N"]
	var T: Vector2 = geo["T"]
	var mid: float = (float(br.get("a", 0.0)) + float(br.get("b", 0.0))) * 0.5
	var look: Vector3 = world_at(N * mid)
	var mode: String = DevHooks.get_s("bellford-view", "side")
	var from2: Vector2 = N * (float(br.get("a", 0.0)) - 10.0) + T * 38.0
	var lift: float = 9.0
	if mode == "high":
		from2 = N * (mid - 70.0) + T * 70.0
		lift = 55.0
	elif mode == "deck":
		from2 = N * (float(br.get("a", 0.0)) - 14.0) + T * 2.0
		lift = 3.2
		look = world_at(N * (float(br.get("b", 0.0)) + 30.0))
	elif mode == "east":
		from2 = N * (float(br.get("b", 0.0)) + 8.0) - T * 40.0
		lift = 10.0
	var from: Vector3 = world_at(from2)
	from += from.normalized() * lift
	var cam := Camera3D.new()
	cam.name = "BellfordView"
	cam.fov = 58.0
	so.w.add_child(cam)
	cam.global_position = from
	cam.look_at(look + look.normalized() * 2.0, from.normalized())
	cam.far = 4000.0
	cam.make_current()
	set_meta("view_cam", cam)
	print("[bellford] view %s from %s" % [mode, str(from.snapped(Vector3.ONE * 0.1))])


## --bellford-clip: in a rendered --fixed-fps run, the broken bridge, its repair (a calm settle) and
## Lumi walking over to the east bank, then quit. Use with --bellford-view and --write-movie.
func _dev_clip() -> void:
	var tree: SceneTree = get_tree()
	await tree.create_timer(DevHooks.get_f("bellford-clip", 3.0)).timeout
	var p: Patch = so.w.get("patch")
	var br: Dictionary = geo.get("bridge", {})
	var N: Vector2 = geo["N"]
	var west_end: Vector3 = world_at(N * (float(br["a"]) - 4.0))
	var east_end: Vector3 = world_at(N * (float(br["b"]) + 14.0))
	if p:
		p.place_on_sphere(west_end + west_end.normalized() * 0.4, east_end - west_end)
	await tree.create_timer(2.5).timeout
	_fix(false)
	await tree.create_timer(3.0).timeout
	if p:
		await DevHooks.tool("walk_bellford")._walk_to(tree, p, east_end, 16.0)
	await tree.create_timer(1.0).timeout
	tree.quit(0)
