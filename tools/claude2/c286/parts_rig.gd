extends RefCounted
## Claude 2 block C286-C290 (Parts economy), base 6762a034. One reusable rig for all five IDs.
##
## Production code driven: SphereField (materialize, bite, is_whole_take, remove_piece, check_clean,
## sweep), SphereCells, PlanetLook.junk/register_junk (each planet's junk density and model set),
## Patch._piece_arrived (the real per-bite roll: scoop_part_chance, rarity roll, RobotParts.salvage,
## slice.gd salvage_materials with data/hub.json), SliceOrbit.on_hex_clean (HexSalvage on Lumi's first
## clean), SphereCrew (finder + cleaners).
## Fixture parts (labelled in the report): no scene, no view, no physics walk. Lumi's take is the
## production order of Patch._take_piece + SliceOrbit.collect_piece / piece_bitten + write_cell
## without the junk view; the bite arrives at once instead of after its 0.4 s flight; the chest is
## emptied after every bite so auto-bale never runs. Global RNG is reseeded per bite
## (hash([seed, bite index])) so matched routes see common random numbers.

const HUB := 100

var g: SphereGrid
var t: SphereTerrain
var patch: Patch
var yard: Node  # scenes/slice.gd with data/hub.json (salvage_materials)
var orbit: SliceOrbit
var cells: SphereCells
var field: SphereField
var seed_base: int = 286
var bite_index: int = 0
## Ledgers independent of the wallet.
var led := {}


func _init(p_g: SphereGrid, p_t: SphereTerrain) -> void:
	g = p_g
	t = p_t


func reset_ledger() -> void:
	led = {"bites": {}, "vol": {}, "rolls_won": {}, "find_parts": {}, "material_parts": 0.0,
		"hex_salvage": 0, "cells_cleared": 0, "swept_vol": 0.0, "swept_pieces": 0, "swept_by": {}, "pieces": {}}


## A fresh field for `planet` (its PlanetLook junk density and biome set), seed `fseed`.
func make_world(owner: Node, planet: String, fseed: int = 17) -> void:
	cells = SphereCells.new(g.cell_count())
	field = SphereField.new(g, t, cells, fseed)
	var j: Dictionary = PlanetLook.junk(planet)
	field.density = maxf(0.0, float(j.get("density", 1.0)))
	var bs: Dictionary = PlanetLook.register_junk(planet)
	if not bs.is_empty():
		field.biome = str(j.get("biome", ""))
		field.biome_set = bs
	orbit = SliceOrbit.new()
	orbit.w = Node3D.new()
	owner.add_child(orbit.w)
	orbit.globe = OrbitPlanet.new()
	orbit.globe.cells = cells
	orbit.globe.field = field
	ensure_patch(owner)
	reset_ledger()


## The Patch whose _piece_arrived pays a bite (one per rig).
func ensure_patch(owner: Node) -> void:
	if patch == null:
		patch = Patch.new()
		patch.set_physics_process(false)
		owner.add_child(patch)
		yard = preload("res://scenes/slice.gd").new()
		yard.hub = Hub.new()
		yard.hub.data = Economy.read_json("res://data/hub.json")
		patch.world = yard


func free_world() -> void:
	if orbit:
		if is_instance_valid(orbit.w):
			orbit.w.queue_free()
		if is_instance_valid(orbit.globe):
			orbit.globe.free()
		orbit.free()
		orbit = null


func free_all() -> void:
	free_world()
	# The Patch first: its CleanTrail child reads patch.world on its next frame.
	if patch and is_instance_valid(patch):
		patch.free()
	if yard and is_instance_valid(yard):
		if yard.hub and is_instance_valid(yard.hub):
			yard.hub.free()
		yard.free()


## The n nearest dirty land cells to the hub, ring by ring (deterministic).
func route_cells(n: int, hub: int = HUB) -> Array[int]:
	var out: Array[int] = []
	for c: int in g.cells_around(hub, 12):
		if c == hub or not cells.is_dirty(c) or field.hex_water[c] == 1 or field.hex_hub[c] == 1:
			continue
		out.append(c)
		if out.size() >= n:
			break
	return out


func type_id(pid: int) -> String:
	return Economy.junk_ids[field.piece_type[pid]]


## The cell's live pieces in pickup order. policy: "nearest" (nearest neighbour from `from`),
## "metal_first", "electronics_first" (that material first, nearest first, then the rest).
func order(cell: int, policy: String, from: Vector3) -> PackedInt32Array:
	field.materialize(cell)
	var left: Array = []
	for pid: int in field.pieces_in(cell):
		if field.piece_alive[pid] == 1:
			left.append(pid)
	var want := ""
	if policy == "metal_first":
		want = "metal"
	elif policy == "electronics_first":
		want = "electronics"
	var out := PackedInt32Array()
	var at := from
	while not left.is_empty():
		var best := -1
		var bd := INF
		for i: int in left.size():
			var pid: int = left[i]
			var d: float = at.distance_squared_to(field.piece_pos[pid])
			if want != "" and type_id(pid) != want:
				d += 1.0e9
			if d < bd:
				bd = d
				best = i
		var p: int = left[best]
		left.remove_at(best)
		out.append(p)
		at = field.piece_pos[p]
	return out


## Lumi takes one bite of pid: Patch._take_piece's field steps, SliceOrbit's clean check and
## write_cell, then Patch._piece_arrived. Returns {vol, whole, flipped}.
func lumi_bite(pid: int) -> Dictionary:
	var hid: int = field.piece_hex[pid]
	var tid := type_id(pid)
	var live_vol := {}  # pieces alive before the bite: pid -> [type, vol], for the swept ledger
	for p: int in field.pieces_in(hid):
		if field.piece_alive[p] == 1 and p != pid:
			live_vol[p] = [type_id(p), field.piece_vol[p]]
	var vol: float = field.bite(pid, SphereField.FLAT_BITE_VOL)
	var whole: bool = field.is_whole_take(pid, vol)
	var flipped := false
	if whole:
		flipped = field.remove_piece(pid)
	else:
		flipped = field.check_clean(hid)
	# OrbitPlanet.write_cell without the planet data.
	var left: float = 1.0 - field.removed_fraction(hid)
	cells.set_junk(hid, left if field.hex_clean[hid] == 0 else 0.0)
	if flipped:
		for p: int in live_vol:
			if field.piece_alive[p] == 0:
				led.swept_pieces += 1
				led.swept_vol += float(live_vol[p][1])
				var k: String = live_vol[p][0]
				led.swept_by[k] = float(led.swept_by.get(k, 0.0)) + float(live_vol[p][1])
		var rep := {"bonus": 0.0, "parts": 0}
		orbit.on_hex_clean(hid, true, rep, true)
		led.hex_salvage += int(rep.parts)
		led.cells_cleared += 1
	_arrive(tid, vol)
	return {"vol": vol, "whole": whole, "flipped": flipped}


## The bite reaches the chest: production Patch._piece_arrived, global RNG seeded per bite.
func _arrive(tid: String, vol: float) -> void:
	seed(hash([seed_base, bite_index]))
	bite_index += 1
	var before_found := float(GameState.stats.get("parts_found", 0.0))
	var before_mat := float(GameState.stats.get("parts_salvaged", 0.0))
	_found_value = 0.0
	patch.compartment = Compartment.new()
	patch._piece_arrived(tid, vol, Callable())
	patch.compartment = Compartment.new()
	led.bites[tid] = int(led.bites.get(tid, 0)) + 1
	led.vol[tid] = float(led.vol.get(tid, 0.0)) + vol
	if float(GameState.stats.get("parts_found", 0.0)) > before_found:
		led.rolls_won[tid] = int(led.rolls_won.get(tid, 0)) + 1
		led.find_parts[tid] = float(led.find_parts.get(tid, 0.0)) + _found_value
	var m: Dictionary = (yard.hub.data.get("materials", {}) as Dictionary).get(tid, {})
	if not m.is_empty():
		led.material_parts += vol * float(m.get("per_unit", 0.0))


var _found_value: float = 0.0


func on_part_found(_type_idx: int, rarity: int) -> void:
	_found_value += RobotParts.value(rarity)


## Lumi clears every cell in `route` with `policy`. Stops after `max_bites` bites (0 = no limit).
func lumi_route(route: Array[int], policy: String, max_bites: int = 0) -> void:
	var from: Vector3 = g.centers[HUB] * g.radius_m
	for c: int in route:
		if field.hex_clean[c] == 1:
			continue
		for pid: int in order(c, policy, from):
			if field.hex_clean[c] == 1:
				break
			var tid := type_id(pid)
			led.pieces[tid] = int(led.pieces.get(tid, 0)) + 1
			while field.piece_alive[pid] == 1 and field.hex_clean[c] == 0:
				var r := lumi_bite(pid)
				if max_bites > 0 and bite_index >= max_bites:
					return
				if r.whole:
					break
			from = field.piece_pos[pid]


func total_parts() -> float:
	var s := float(led.material_parts) + float(led.hex_salvage)
	for k: String in led.find_parts:
		s += float(led.find_parts[k])
	return s


func wallet() -> float:
	var carry: float = float((GameState.flags.get("whole_carry", {}) as Dictionary).get("parts", 0.0))
	return GameState.get_currency("parts").to_float() + carry


## Expected Parts of one won roll (data/parts.json rarities, weights as percentages).
static func find_mean() -> float:
	var s := 0.0
	var w := 0.0
	for r: Dictionary in Economy.parts.get("rarities", []):
		s += float(r.weight) * float(r.parts)
		w += float(r.weight)
	return s / w


# --- Crew world (C287, C288): the headless crew fixture of tests/test_crew_v6.gd / opus O106 ------
## Real SphereCrew (finder + scoopie loops, claims, save), field = null so robots use the far
## work_cell path, visuals off. crew.cell_cleaned is wired as planet/orbit/orbit_crews.gd wires it
## (SliceOrbit.on_hex_clean, by_lumi false). Ledger: crew_reports (every crew clean report).

var crew_reports: Array[Dictionary] = []
var cleaned_at: Dictionary = {}  # cell -> [t, searched_before_clean]
var clock: float = 0.0


func make_crew(owner: Node, rings: int = -1) -> SphereCrew:
	cells = SphereCells.new(g.cell_count())
	var surface := SphereSurface.new(g.radius_m)
	surface.height_fn = t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	owner.add_child(crew)
	crew.setup(g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	if rings > 0:
		crew.rings = rings
	var lumi := Node3D.new()
	crew.add_child(lumi)
	lumi.global_position = surface.ground(g.centers[HUB])
	crew.focus = lumi
	orbit = SliceOrbit.new()
	orbit.w = Node3D.new()
	owner.add_child(orbit.w)
	orbit.globe = OrbitPlanet.new()
	orbit.globe.cells = cells
	orbit.globe.field = SphereField.new(g, t, cells, 17)
	field = orbit.globe.field
	field.density = maxf(0.0, float(PlanetLook.junk("verdance").get("density", 1.0)))
	ensure_patch(owner)
	reset_ledger()
	bite_index = 0
	crew_reports.clear()
	cleaned_at.clear()
	clock = 0.0
	crew.cell_cleaned.connect(func(c: int) -> void:
		var rep := {"bonus": 0.0, "parts": 0, "cell": c}
		cleaned_at[c] = [clock, crew.searched.has(c)]
		orbit.on_hex_clean(c, true, rep)
		crew_reports.append(rep))
	return crew


## Step the crew `seconds` at dt; `each(t)` returning true stops early.
func run_crew(crew: SphereCrew, seconds: float, dt: float = 0.1, each: Callable = Callable()) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)
		clock += dt
		if each.is_valid() and each.call(clock) == true:
			return


## Lumi clears block c: SliceOrbit.collect_piece's became_clean branch (opus O106 fixture).
func lumi_clears(c: int, searched: bool = false) -> Dictionary:
	cells.set_junk(c, 0.0)
	var rep := {"bonus": 0.0, "parts": 0}
	orbit.on_hex_clean(c, false, rep, true)
	cleaned_at[c] = [clock, searched]
	return rep


func free_crew(crew: SphereCrew) -> void:
	if is_instance_valid(crew):
		crew.free()
	free_world()
