extends RefCounted
## For tests about something other than the story: a later planet's way onward needs its clean share and
## its story (Homeward.leave_story_told). told() says every planet's story has come that far.


static func told() -> void:
	for k: int in range(1, Homeward.planets().size()):
		if str(Homeward.leave_def(k).get("story", "")) != "":
			Homeward.mark_beat(Homeward.leave_story_beat(k))


## Tidewell's crews ease from full speed at 15% clean to a third at 30%, as every later planet's did once.
## The shipped data slows only robots out of sight. Call SphereCrew._late_cfg.clear() afterwards.
static func slow_after_fifteen() -> void:
	var points: Array = [{"at": 0.15, "pace": 1.0, "unseen": 1.0, "away": 1.0}, {"at": 0.3, "pace": 0.35, "unseen": 0.2, "away": 0.35}]
	SphereCrew._late_cfg = {"late_work": {"way": points, "after": points}, "planets": {}}
