class_name O059Motor
extends SphereMotor
## O059 prototype, not wired into the game: SphereMotor with the proposed
## max_dt substep of docs/opus/O059.md applied as an override, so tests can run
## the same steps on both. A physics delta longer than max_dt (Engine.time_scale
## above 1: the --time-scale=4 / 8 autoplay, soak and walk tools) is split into
## equal substeps no longer than max_dt, so Lumi's hop, hover spring and slide
## integrate as they do at the game's own 120 Hz. At 120 Hz and 1x it is one
## call: the live game is unchanged.

## Longest single integration step (s). 0 = no limit (SphereMotor as it is).
var max_dt: float = 1.0 / 120.0


func step(body: CharacterBody3D, wish: Vector3, delta: float, boost: bool = false, jump: bool = false) -> void:
	if max_dt <= 0.0 or delta <= max_dt * 1.001:
		super.step(body, wish, delta, boost, jump)
		return
	var n: int = ceili(delta / max_dt - 0.001)
	var sub: float = delta / float(n)
	var all_hits: Array[KinematicCollision3D] = []
	for i: int in n:
		super.step(body, wish, sub, boost, jump and i == 0)
		all_hits.append_array(hits)
	hits = all_hits
