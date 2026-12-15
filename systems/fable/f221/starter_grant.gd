extends RefCounted
## [F221] The Locker's first two robot looks, without the node that used to hand them out.
##
## RobotBuilder._starter_looks gives Treads and the Bobble Plant once a Locker stands and one robot
## exists. It runs from RobotBuilder's own _process and robot_built handler, and the round world
## never makes a RobotBuilder node, so today nobody receives them ("Comes with the Locker").
## grant() is the same rule as a static call for whoever owns the Locker's tick.
##
## Not wired in. Call site proposed in docs/fable/F221.md.

const LOOKS := ["treads", "bobble_plant"]


## True when this call handed the looks over. Safe to call every frame.
static func grant() -> bool:
	var st: Dictionary = RobotBuilder.st()
	if st.get("starter", false) or not LockerCabinet.owned():
		return false
	var built: Variant = GameState.stats.get("robots_built", 0.0)
	if not ((built is float or built is int) and float(built) >= 1.0):
		return false
	st["starter"] = true
	for id: String in LOOKS:
		# A part bought before the Locker's gift arrives is not doubled.
		if RobotBuilder.count(id) <= 0:
			RobotBuilder.add_part(id)
	return true
