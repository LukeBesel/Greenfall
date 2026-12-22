extends SphereCrew
## F217 test double: the real crew with the report's two proposed edits
## switched on by fields, so they can be measured without touching
## sphere_crew.gd. With both off it is the crew unchanged.

const ShoreWatch := preload("res://systems/fable/f217/shore_watch.gd")

var age_step_m := 0.0   # > 0: older loads score nearer for a driver
var age_cap_m := 60.0
var age_first_only := false  # only an empty fork's first pick looks at age
var hold_boats := false # a full boat waits while its bank is full
var bank_limit := 0     # 0 = wait only when no spot is free


func _haul_score(u: Dictionary, here: int, bale: Dictionary, aboard: int, taken: Array[Vector3]) -> float:
	var s := super(u, here, bale, aboard, taken)
	if age_step_m > 0.0 and (aboard == 0 or not age_first_only):
		s -= ShoreWatch.age_credit(_bale_seq, int(bale["id"]), age_step_m, age_cap_m)
	return s


func _waits_for_bank(u: Dictionary) -> bool:
	return hold_boats and str(u["role"]) == "skim" and float(u["hopper"]) >= _capacity(u) \
		and ShoreWatch.bank_full(self, unit_cell(u), int(u["hub"]), bank_limit)


func _hopper_full(u: Dictionary) -> bool:
	if _waits_for_bank(u):
		_drop_job(u)
		u["idle"] = "bank full"
		return true
	return super(u)


func _find_job(u: Dictionary) -> bool:
	if _waits_for_bank(u):
		u["idle"] = "bank full"
		return false
	return super(u)
