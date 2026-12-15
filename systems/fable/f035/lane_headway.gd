extends RefCounted
## F035: following distance for robots on the Wend bridge lanes.
##
## On the span and its approaches a visible robot holds its lane line at full speed and
## ignores every other robot (SphereBot._follow_span). Opposing lanes are 2.2 m apart, so
## that is safe head-on. In the same lane a faster robot drives straight through a slower
## one. This gives the speed a follower may use: no faster than the robot ahead once the
## gap between their bodies is under HEADWAY_M.
##
## "Ahead" is decided by distance to the follower's own next lane point, so two robots
## can never each wait for the other. A follower held for more than PATIENCE_S goes at
## its own speed again (today's behaviour), so a robot stopped on the deck cannot block
## the bridge for good.
##
## Not wired into the game: SphereBot is not a file of this queue. The harness applies the
## limit through the public `speed` of each bot around the real step. Proposed diff:
## docs/fable/F035.md.

const HEADWAY_M := 0.5
const LOOK_M := 6.0
const PATIENCE_S := 8.0

var held_s := {}   # bot instance id -> seconds held behind a leader


static func in_span(bot: SphereBot) -> bool:
	var route: Object = bot.crossing
	if route == null or bot.goal == Vector3.ZERO:
		return false
	if not ((route.get("ramps") as Dictionary).has(bot.goal) or bool(route.call("on_deck", bot.goal))):
		return false
	return bot.dir.angle_to(bot.goal) * bot.surface.radius < 8.0 or bool(route.call("on_deck", bot.dir))


## The speed `bot` may drive this step, given the other visible robots.
func limit(bot: SphereBot, others: Array, delta: float) -> float:
	var id := bot.get_instance_id()
	if not in_span(bot):
		held_s.erase(id)
		return bot.speed
	var radius := bot.surface.radius
	var mine := bot.dir.angle_to(bot.goal) * radius
	var cap := bot.speed
	for other: SphereBot in others:
		if other == bot:
			continue
		var apart := bot.dir.angle_to(other.dir) * radius
		# A robot that has just left the lane end still counts while it turns away there,
		# unless it is coming towards us (that one is entering the other lane).
		var along := bot.heading.dot(other.heading)
		if apart > LOOK_M or along < (0.3 if in_span(other) else -0.3):
			continue  # far away, or the opposite lane
		var theirs := other.dir.angle_to(bot.goal) * radius
		if theirs >= mine - 0.05:
			continue  # beside or behind
		var gap := apart - bot.body_radius - other.body_radius
		if gap < HEADWAY_M:
			# Ease off with the gap: the leader's speed at a full gap, a stop when touching.
			# (The leader may itself be held or pausing at a lane end, below its own speed.)
			cap = minf(cap, other.moving_speed * clampf(gap / HEADWAY_M, 0.0, 1.0))
	if cap < bot.speed - 1e-6:
		held_s[id] = float(held_s.get(id, 0.0)) + delta
		if float(held_s[id]) > PATIENCE_S and cap < 0.2:
			return bot.speed
	else:
		held_s.erase(id)
	return cap
