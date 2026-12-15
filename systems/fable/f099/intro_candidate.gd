extends "res://story/intro.gd"
## [F099] CANDIDATE, pending Codex/Lucas. Not wired into the game.
## One frame long enough to jump from before the crash to after the end of the "impact" shot
## leaves the film with no crash at all: the crash is fired by the shot's per-frame code
## (_run_impact), and the catch-up loop in _process only fires the table's cues. The next shot then
## places the pod silently (_world_state -> _land(false)).
## This does the same as the two-line change proposed in docs/fable/F099.md, without editing
## story/intro.gd: when the film walks out of the impact shot and the pod has not landed, land it
## with its sound and effects, timed at the table's hit moment.


func _enter(i: int, lt: float) -> void:
	if running and _film and not _skipped and lt == 0.0 and i == _si + 1 \
			and str(_shots[_si]["id"]) == "impact" and not _placed:
		var hit_t: float = float(_shots[_si]["t0"]) + _p("hit_at", 1.0)
		_land(true)
		_land_t = hit_t
	super(i, lt)
