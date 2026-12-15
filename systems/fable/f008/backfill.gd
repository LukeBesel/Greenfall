extends RefCounted
## F008: bounded backfill for a Fabricator line stuck behind an expensive request.
##
## The line serves an explicit request before the mix. While that request waits for
## funds, nothing else is built, even when a cheaper robot with a job is affordable.
## If income depends on that cheaper robot (Scoopies pressing bales with no Haul Bug to
## carry them), the request never gets its money: a priority inversion.
##
## This governor wraps BotFabricator.tick(). It lets the mix build one cheaper robot
## only when the request has made no progress toward its price for STALL_S of line
## time, and at most MAX_BYPASS times per request. The request keeps its place at the
## head of the queue, its "requested" mark and its own payment and delivery.
##
## It drives the real line through its public calls (cancel_priority, tick, enqueue),
## so the game's own payment, reserve, work check and delivery run unchanged. Not wired
## into the game: the proposed diff for BotFabricator._tick_line is in docs/fable/F008.md.

## Line seconds without the shortfall shrinking before the mix may step in.
const STALL_S := 90.0
## Cheaper robots the mix may build ahead of one waiting request.
const MAX_BYPASS := 2

## Tunable per instance for the harness; the proposal uses STALL_S.
var stall_after := STALL_S
var stall_s := 0.0
var bypassed := 0          # for the request now at the head
var total_bypassed := 0
var _head := ""
var _best := {}            # lowest shortfall seen per currency for this head
## Each backfill: {t, head, built, short: {id: missing}}
var log: Array[Dictionary] = []
var clock := 0.0


## What the head request still lacks, with the reserve when funds are protected.
static func shortfall(fab: BotFabricator, type_id: String) -> Dictionary:
	var need := BotFabricator.robot_cost(type_id, fab.planet_id)
	if fab.protected_funds():
		var keep := fab.reserve()
		for id: String in keep:
			need[id] = float(need.get(id, 0.0)) + float(keep[id])
	var out := {}
	for id: String in need:
		var missing := float(need[id]) - GameState.get_currency(id).to_float()
		if missing > 1e-6:
			out[id] = missing
	return out


static func _cheaper(a: Dictionary, b: Dictionary) -> bool:
	var strictly := false
	for id: String in b:
		if float(a.get(id, 0.0)) > float(b[id]):
			return false
		if float(a.get(id, 0.0)) < float(b[id]):
			strictly = true
	return strictly


## One line step. Returns the type the mix built ahead of the request, or "".
func step(fab: BotFabricator, delta: float) -> String:
	clock += delta
	var st := BotFabricator.state(fab.planet_id)
	var q: Array = st.get("queue", [])
	var head := str(q[0]) if not q.is_empty() else ""
	if head != _head:
		_head = head
		stall_s = 0.0
		bypassed = 0
		_best = {}
	var idle: bool = head != "" and str(st.get("cur", "")) == "" and not fab.paused() and not fab.shuttle_on() \
		and fab.fleet_size() < fab.cap_now()
	if not idle:
		fab.tick(delta)
		return ""
	var short := shortfall(fab, head)
	if short.is_empty():
		stall_s = 0.0
		fab.tick(delta)  # the line pays for the request itself
		return ""
	# Any currency closer to the price is progress: the request is being served.
	var progress := _best.is_empty()
	for id: String in short:
		if float(short[id]) < float(_best.get(id, INF)) - 1e-6:
			progress = true
	for id: String in _best:
		if not short.has(id):
			progress = true
	if progress:
		_best = short.duplicate()
		stall_s = 0.0
	else:
		stall_s += delta
	if stall_s < stall_after or bypassed >= MAX_BYPASS:
		fab.tick(delta)
		return ""
	# Step the request aside for one tick, let the line's own mix order run, put it back.
	var marked: bool = st.get("requested", "") == head
	q.pop_front()
	st.erase("requested")
	var cand: Array[String] = fab.upcoming(1)
	var built := ""
	var ticked := false
	if not cand.is_empty() and _cheaper(BotFabricator.robot_cost(cand[0], fab.planet_id), BotFabricator.robot_cost(head, fab.planet_id)) \
			and fab.order_shortfall(cand[0]) == "":
		fab.tick(delta)
		ticked = true
		built = str(st.get("cur", ""))
	q.push_front(head)
	if marked:
		st["requested"] = head
	if built == "":
		if not ticked:
			fab.tick(delta)
		stall_s = 0.0  # nothing cheaper to build now: look again after another stall
		return ""
	bypassed += 1
	total_bypassed += 1
	stall_s = 0.0
	_best = {}
	log.append({"t": clock, "head": head, "built": built, "short": short})
	return built
