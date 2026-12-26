class_name CrewTending
extends RefCounted
## Planting and watering as crew jobs beside cleaning. Clean ground still greens by itself
## (plants/auto_grow.gd). A planter and then a waterer bring a hex up in small steps, minutes ahead
## of nature. Each hex counts its steps once: 0 bare, PLANT_STEPS planted, DONE watered. The count
## is saved with the crew, so a hex half done goes on where it was and never pays twice.
## The plants are the garden's own (Garden.tend_sow, tend_water), and hex levels, wildlife and
## restoration follow from them as always. Near robots walk from spot to spot in the hex. Far ones
## take the same steps on a clock. Numbers: data/plants.json "crew".

const PLANT_STEPS: int = 4
const DONE: int = 8
const ROLES: Array[String] = ["plant", "water"]
const NEAR_M: float = 40.0
## Hexes whose soil may be looked up for the first time in one search (each makes its plant slots).
const SOIL_LOOKS: int = 24

var crew: SphereCrew
var tended: Dictionary = {}  # cell -> steps done, 1..DONE
var _soil: Dictionary = {}  # cell -> has enough soil
var _looks: int = SOIL_LOOKS
var _rest: Dictionary = {}  # "role|hub" -> crew time of the next search


func _init(p_crew: SphereCrew) -> void:
	crew = p_crew


static func num(key: String, def: float) -> float:
	return float((AutoGrow.data().get("crew", {}) as Dictionary).get(key, def))


func garden() -> Garden:
	return crew.world.get("garden") as Garden if is_instance_valid(crew.world) else null


## False with the old planting rules or in a crew without a garden (cell states 2 and 3 then).
func live() -> bool:
	return AutoGrow.on() and garden() != null


func steps(c: int) -> int:
	return int(tended.get(c, 0))


func _has_soil(c: int) -> bool:
	if _soil.has(c):
		return bool(_soil[c])
	if _looks <= 0:
		return false  # looked at in a later search
	_looks -= 1
	var g := garden()
	g.ensure_hex(c)
	_soil[c] = g.soil_count(c) >= int(num("min_soil", 6.0))
	return bool(_soil[c])


func wants(role: String, c: int) -> bool:
	if not CellVerdure.is_land_clean(crew.cells.state[c]) or crew.cells.has_flag(c, SphereCells.F_HUB):
		return false
	var k := steps(c)
	if role == "water":
		return k >= PLANT_STEPS and k < DONE
	if k > 0:
		return k < PLANT_STEPS  # started: finished whatever nature did meanwhile
	var lv: int = crew.cells.level[c]
	return lv >= 1 and lv <= int(num("plant_max_level", 2.0)) and _has_soil(c)


## "plant", "water" or "" for a hex that just changed. Quick: no look at soil that nobody has seen yet.
func may_want(c: int) -> String:
	if not CellVerdure.is_land_clean(crew.cells.state[c]) or crew.cells.has_flag(c, SphereCells.F_HUB):
		return ""
	var k := steps(c)
	if k >= DONE:
		return ""
	if k > 0:
		return "plant" if k < PLANT_STEPS else "water"
	var lv: int = crew.cells.level[c]
	return "plant" if lv >= 1 and lv <= int(num("plant_max_level", 2.0)) and bool(_soil.get(c, true)) else ""


## The last search had more unseen soil before it than it may look at: "nothing found" says little.
func unsure() -> bool:
	return _looks <= 0


## Painted ground: finished for this job, or never any work for it.
func cell_done(role: String, c: int) -> bool:
	if crew.cells.state[c] == 5:
		return true
	if not CellVerdure.is_land_clean(crew.cells.state[c]):
		return false
	var k := steps(c)
	var past: bool = k == 0 and (crew.cells.level[c] > int(num("plant_max_level", 2.0)) or _soil.get(c, true) == false \
		or crew.cells.has_flag(c, SphereCells.F_HUB))
	return past or k >= (PLANT_STEPS if role == "plant" else DONE)


# --- Searches: an empty one rests, so a big idle crew costs one search every few seconds --------

func resting(role: String, hub: int) -> bool:
	_looks = SOIL_LOOKS
	return float(_rest.get("%s|%d" % [role, hub], -1.0)) > crew._t


func rest(role: String, hub: int) -> void:
	_rest["%s|%d" % [role, hub]] = crew._t + num("rest_s", 3.0)


## A helper keeps cleaning until its own job is back. Looks at most once per rest.
func has_work(u: Dictionary) -> bool:
	var role := str(u["role"])
	var hub := int(u["hub"])
	if resting(role, hub):
		return false
	if crew._free_target(crew.unit_cell(u), hub, crew.region_m(), role) >= 0:
		return true
	rest(role, hub)
	return false


# --- Work ---------------------------------------------------------------------------------------

## Where step k is done: a soil spot of its own in the hex, clear of the buildings.
func spot(c: int, k: int) -> Vector3:
	var g := garden()
	g.ensure_hex(c)
	var ids: PackedInt32Array = g.hex_slots.get(c, PackedInt32Array())
	var n := ids.size()
	for i: int in n:
		@warning_ignore("integer_division")
		var s: int = ids[((k % PLANT_STEPS) * n / PLANT_STEPS + i) % n]
		if (g.slot_species[s] >= 0 or g.plantable(s)) and not (crew.swarm != null and crew._inside_building(crew.surface.up_at(g.slot_pos[s]), 0.6)):
			return g.slot_pos[s]
	return Vector3.ZERO


func work(u: Dictionary, role: String, dt: float) -> void:
	var c := int(u["job"])
	if not wants(role, c):
		crew._finish_job(u)
		return
	var k := steps(c)
	var need := num("step_s", 6.0) / maxf(Economy.robot_stat(str(u["type"]), "work_rate", int(u["tier"])), 0.1)
	var b: SphereBot = u["bot"]
	if b == null:
		need += num("walk_s", 3.0)
	else:
		var key := c * 16 + k
		if int(u.get("tend_key", -1)) != key:
			u["tend_key"] = key
			u["tend_wait"] = 0.0
			u["work_t"] = 0.0
			var at := spot(c, k)
			if at != Vector3.ZERO:
				b.stop_m = 0.9  # beside the spot, not on it
				b.go_to_point(at)
		if b.has_goal():
			u["tend_wait"] = float(u["tend_wait"]) + dt
			if float(u["tend_wait"]) < SphereCrew.PIECE_GIVEUP_S:
				return
			crew._stop(u)  # something stands there: do it from here
	u["work_t"] = float(u["work_t"]) + dt
	while float(u["work_t"]) >= need and int(u["job"]) == c:
		u["work_t"] = float(u["work_t"]) - need
		_step(u, role, c)
		if b != null:
			return


func _step(u: Dictionary, role: String, c: int) -> void:
	var k := steps(c)
	var g := garden()
	if role == "plant":
		g.tend_sow(c, num("fill", 0.6) * float(k + 1) / PLANT_STEPS)
	else:
		g.tend_water(c, k - PLANT_STEPS, DONE - PLANT_STEPS, int(num("water_stages", 2.0)))
		u["water"] = maxf(0.0, float(u.get("water", crew._tank(u))) - SphereCrew.WATER_PER_CELL / (DONE - PLANT_STEPS))
	tended[c] = k + 1
	if k + 1 == DONE and crew.world.get("hex_levels") is HexLevels:
		(crew.world.get("hex_levels") as HexLevels).tended(c, num("lush_share", 0.75))
	var v := crew.world.get_node_or_null("CellVerdure") as CellVerdure
	if v != null:
		v.tend(c)
	var b: SphereBot = u["bot"]
	var seen: bool = b != null and crew.visuals and b.is_inside_tree() and crew._focus_dist(b.dir) < NEAR_M
	if seen and role == "plant":
		var at := b.global_position - b.global_basis.z * 0.7
		Vfx.burst("soil", at + b.dir * 0.05, Color(0.36, 0.27, 0.2), 0.5)
		Audio.play_at("dig", at, 1.15, -16.0, 0.04, "robot")
	if k + 1 != PLANT_STEPS and k + 1 != DONE:
		return
	var plant := role == "plant"
	u["log"]["planted" if plant else "watered"] += 1.0
	GameState.inc_stat("crew_planted" if plant else "crew_watered")
	_rest.clear()  # a planted hex is a waterer's work
	var pay := num("plant_cubes" if plant else "water_cubes", 8.0)
	var shift := crew._hub_log(int(u["hub"]))
	shift["cubes"] = float(shift["cubes"]) + pay
	GameState.add_currency("cubes", BigNum.from_float(pay))
	if seen:
		Vfx.float_text(b.global_position + b.dir * 1.7, "+" + Currencies.local_amount(pay), BotBadge.role_color(role), 1.0, 1.6)
	crew._finish_job(u)


# --- Save ---------------------------------------------------------------------------------------

## Forget hexes that can never ask for this work again.
func prune() -> void:
	for c: int in tended.keys():
		if steps(c) >= DONE and crew.cells.level[c] > int(num("plant_max_level", 2.0)):
			tended.erase(c)


func to_dict() -> Dictionary:
	prune()
	var ids: Array[int] = []
	var ks: Array[int] = []
	for c: int in tended:
		ids.append(c)
		ks.append(steps(c))
	return {"cells": ids, "steps": ks}


func from_dict(d: Variant) -> void:
	tended.clear()
	_soil.clear()
	_rest.clear()
	if not d is Dictionary or not (d as Dictionary).get("cells") is Array or not (d as Dictionary).get("steps") is Array:
		return
	var ids: Array = d["cells"]
	var ks: Array = d["steps"]
	for i: int in mini(ids.size(), ks.size()):
		if (ids[i] is int or ids[i] is float) and (ks[i] is int or ks[i] is float) and int(ids[i]) >= 0 and int(ids[i]) < crew.grid.cell_count():
			tended[int(ids[i])] = clampi(int(ks[i]), 0, DONE)
