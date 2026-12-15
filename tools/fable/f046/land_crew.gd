extends "res://robots/sphere/sphere_crew.gd"
## [F046] Harness only: a SphereCrew whose Haul Bugs score a pickup over land (ReachQueue)
## away from Bellford's road. Everything else is the game's own crew. This is the proposed
## change to SphereCrew._haul_score applied from outside, so both orders run on one code base.

const ReachQueue := preload("res://systems/fable/f046/reach_queue.gd")

var reach: ReachQueue


func _haul_score(u: Dictionary, here: int, bale: Dictionary, aboard: int, taken: Array[Vector3]) -> float:
	if reach == null or (crossing != null and int(u["hub"]) == hub_cell):
		return super(u, here, bale, aboard, taken)
	return reach.score(u, here, bale, aboard, taken)
