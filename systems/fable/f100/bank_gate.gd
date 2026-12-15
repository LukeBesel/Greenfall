extends "res://planet/bellford/bellford.gd"
## [F100] PR 140 (game/crash-fold) on the current branch: Bellford's bank shares follow the
## Verdance departure gate. CANDIDATE, not wired into the game.
##
## PR 140 multiplies bank_goal() and west_needed() by gate / gate_ref (data/bellford.json
## starter.gate_ref 0.15). Its two hunks do not fit this branch: west_needed() here has a new
## first path for new landings (the west_blocks count), which PR 140 never saw. `naive` is the
## PR's change put where its lines still exist; the default is the port that also scales the
## block count, so the whole route moves with the gate as the PR set out to do.

## data/bellford.json starter.gate_ref in PR 140. Here a constant, since data files are not mine.
const GATE_REF: float = 0.15

var naive: bool = false
## A gate to try (0.25 is the other value PR 140 names). Below zero: the game's own gate.
var gate_override: float = -1.0


func gate_scale_here() -> float:
	if not inland():
		return 1.0  # older profiles keep their shares (no gate_ref in their tuning)
	var gate: float = gate_override if gate_override >= 0.0 \
		else Homeward.leave_pct(maxi(0, Homeward.planet_index("verdance")))
	return gate / GATE_REF if gate > 0.0 else 1.0


func bank_goal() -> float:
	return super() * gate_scale_here()


func west_needed() -> float:
	var total: int = totals.west.y
	if local_route() and total > 0:
		if naive:
			return super()  # PR 140's lines are not on this path: only bank_goal() inside it moved
		var target := int(round(int(cfgv("starter", {}).get("west_blocks", 100)) * gate_scale_here()))
		var limit := maxi(1, floori(total * 0.2))
		var blocks := maxi(_blocks_needed(total, bank_goal()), mini(limit, target))
		return float(blocks) / total
	return super() * gate_scale_here()
