class_name O043Crew
extends SphereCrew
## [O043] Prototype of the proposed fix, for the probe only. Nothing in the game uses it.
##
## The orbit breaker in _think passes a waypoint that has come no closer for 3 s. Its clock
## (u.wp_t) and best distance (u.wp_best) are reset only when the crew itself pops a waypoint.
## When the body pops one by itself (SphereBot.step reaching a corner, or _follow_span along
## the bridge lanes, whose ramp points the crew never passes) the clock keeps the old best
## distance, a few centimetres, and keeps counting. On the first ordinary waypoint after the
## bridge the clock already reads the whole crossing, so that waypoint is dropped at once and
## the robot drives straight for the one after it, a line pull_path never checked: across the
## shore water or through a building.
##
## The fix: the clock belongs to one waypoint. A new goal, whoever set it, starts it again.


func _think(u: Dictionary, dt: float) -> void:
	var b: SphereBot = u["bot"]
	if b != null and b.goal != u.get("wp_goal", Vector3.ZERO):
		u["wp_goal"] = b.goal
		u["wp_best"] = INF
		u["wp_t"] = 0.0
	super(u, dt)
