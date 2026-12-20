extends SphereCrew
## O027 experiment (not production): the production crew with an age credit in the Haul Bug's
## pickup score. An empty driver treats a bale that has waited `age_pull_m_per_min` metres
## closer for every minute it has lain (capped at `age_cap_min`). Used by haul_stress.gd
## --o027-age=M[,CAP] to price queue fairness against throughput. Bale birth time is kept here
## (production bales carry no timestamp).

var age_pull_m_per_min: float = 0.0
var age_cap_min: float = 60.0
var _born: Dictionary = {}  # bale id -> crew time


func _drop_bale(u: Dictionary) -> void:
	var n := bales.size()
	super(u)
	if bales.size() > n:
		_born[int(bales[-1]["id"])] = _t


func _haul_score(u: Dictionary, here: int, bale: Dictionary, aboard: int, taken: Array[Vector3]) -> float:
	var s := super(u, here, bale, aboard, taken)
	if aboard == 0 and age_pull_m_per_min > 0.0:
		var age_min := (_t - float(_born.get(int(bale["id"]), _t))) / 60.0
		s -= age_pull_m_per_min * minf(age_min, age_cap_min)
	return s
