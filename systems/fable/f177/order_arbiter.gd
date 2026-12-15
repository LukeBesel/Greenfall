extends SphereCrew
## F177: one rule for who may take a robot off its job. A real SphereCrew with the three
## decision points wrapped (order, the zone call, transfer). Not wired into the game.
##
## Every job has a source, read from live state, never stored twice:
##   direct  the player sent this robot to this tile (a drag order, SphereCrew.order)
##   paint   the tile lies in a painted zone of the robot's role
##   story   the tile is one of the home blocks the story asks for first
##   auto    anything the robot found by itself
## A source may take a robot off its job only if it ranks above the job's own source.
## Two commands of the same rank: the newer one to the same robot wins, and a tile that
## another robot holds by direct order is refused.
##
## The direct mark ends by itself when the robot's job is no longer that tile, for any reason
## (finished, Lumi finished it, a stall, a newer order, a transfer).

const RANK := {"none": -1, "auto": 0, "story": 1, "paint": 2, "direct": 3}

## false = today's behaviour, for before and after on the same trace.
var arbitrate := true
## A direct order may take a tile that another robot holds for a lower-ranked reason.
var preempt_lower := true
var decisions: Array[String] = []


func source_of(u: Dictionary) -> String:
	var job := int(u.job)
	if job < 0:
		return "none"
	if int(u.get("direct", -1)) == job:
		return "direct"
	if (zones.get(str(u.role), {}) as Dictionary).has(job):
		return "paint"
	if _home_blocks.has(job):
		return "story"
	return "auto"


func _settle(u: Dictionary) -> void:
	if u.has("direct") and int(u["direct"]) != int(u.job):
		u.erase("direct")


func _holder(cell: int) -> Dictionary:
	var who := str(_claimed.get(cell, ""))
	for u: Dictionary in units:
		if str(u.name) == who:
			return u
	return {}


func order(u: Dictionary, cell: int) -> void:
	_settle(u)
	if arbitrate and preempt_lower and cell >= 0 and cell < grid.cell_count() and _claimed.has(cell) and int(u.job) != cell:
		var other := _holder(cell)
		if not other.is_empty() and not is_same(other, u):
			_settle(other)
			var path := _route_from_worker(u, cell)
			var reachable := not path.is_empty() and path[-1] == cell
			if reachable and RANK[source_of(other)] < RANK["direct"] and str(other.mode) in ["go", "work", "idle"]:
				decisions.append("%s takes tile %d from %s (%s)" % [str(u.name), cell, str(other.name), source_of(other)])
				_drop_job(other)  # its hopper is kept; the tile keeps the work already done
				other["rescan"] = 0.0
	var before := int(u.job)
	super(u, cell)
	if int(u.job) == cell and before != cell:
		u["direct"] = cell


func _answer_call(u: Dictionary, z: Dictionary) -> void:
	_settle(u)
	if arbitrate and source_of(u) == "direct":
		decisions.append("%s keeps its direct order %d against a zone call" % [str(u.name), int(u.job)])
		return
	super(u, z)


func transfer(u: Dictionary, hub: int) -> void:
	u.erase("direct")  # a transfer is the newer explicit command to this robot
	super(u, hub)
