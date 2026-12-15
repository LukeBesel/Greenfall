extends RefCounted
## [F053] One worker's order as a transaction: checked before anything changes, placed through
## the crew's own order(), and undoable. Domain code only; it changes a SphereCrew solely through
## calls the Command view already makes. Not wired into the game yet (docs/fable/F053.md).
##
## Why: SphereCrew.order() drops the worker's current job first and looks for a way second. An
## order to a place the worker cannot get to leaves him idle with his old job gone, and an order
## to a cell another worker holds takes the claim from under that worker.
##
## A worker is named by his roster slot (the save's order), never by his name (two can share
## one) and never by a dot on screen (one dot can stand for several).

const OK := ""
const R_NO_WORKER := "no_worker"        # no such slot (sold, or never there)
const R_OFF_GRID := "off_grid"
const R_NO_WORK := "no_work"            # nothing for this worker's role on that cell
const R_SAME := "same_job"              # he is already on it
const R_CLAIMED := "claimed"            # another worker holds the cell
const R_BUSY := "busy"                  # mid-haul, refilling, saying hello: not interruptible
const R_UNREACHABLE := "unreachable"    # no way from where he stands (water, the broken bridge)
const R_REFUSED := "refused"            # the crew's own order() declined
const R_ALREADY := "already_undone"
const R_SUPERSEDED := "superseded"      # he has finished or moved on since; nothing to undo

const FREE_MODES: Array[String] = ["go", "work", "idle"]


## The worker in a roster slot, {} when there is none.
static func worker(crew: SphereCrew, slot: int) -> Dictionary:
	for u: Dictionary in crew.robots():
		if int(u.get("slot", -1)) == slot:
			return u
	return {}


## The workers behind one display dot, in a fixed order (roster slot). `turn` picks one: the
## first click takes the first, the next click on the same dot the next, and so on round.
static func pick(slots: Array, turn: int = 0) -> int:
	var order: Array[int] = []
	for s: Variant in slots:
		if not order.has(int(s)):
			order.append(int(s))
	if order.is_empty():
		return -1
	order.sort()
	return order[posmod(turn, order.size())]


static func _holder(crew: SphereCrew, cell: int, but: Dictionary) -> bool:
	if not crew._claimed.has(cell):
		return false
	for u: Dictionary in crew.robots():
		if not is_same(u, but) and int(u["job"]) == cell:
			return true
	# A claim with no worker on it at all is stale; the crew's own dispatch skips the cell, so do we.
	return int(but.get("job", -1)) != cell


## Why this order cannot be placed, or "" when it can. Changes nothing.
static func check(crew: SphereCrew, slot: int, cell: int) -> String:
	var u: Dictionary = worker(crew, slot)
	if u.is_empty():
		return R_NO_WORKER
	if cell < 0 or cell >= crew.grid.cell_count():
		return R_OFF_GRID
	if not FREE_MODES.has(str(u["mode"])):
		return R_BUSY
	if int(u["job"]) == cell:
		return R_SAME
	if not crew.wants(str(u["role"]), cell):
		return R_NO_WORK
	if _holder(crew, cell, u):
		return R_CLAIMED
	var way: PackedInt32Array = crew.route(crew.unit_cell(u), cell, str(u["role"]))
	# route() sends a walker bound for a cell with water all round it to the nearest shore
	# instead: a way that ends somewhere else is not a way to this cell.
	if way.is_empty() or way[way.size() - 1] != cell:
		return R_UNREACHABLE
	return OK


## Place the order. Returns the transaction: {ok, reason, slot, to, from_job, from_mode,
## from_work_t, from_cell, undone}. When ok is false nothing about the crew has changed.
static func place(crew: SphereCrew, slot: int, cell: int) -> Dictionary:
	var txn: Dictionary = {"ok": false, "reason": check(crew, slot, cell), "slot": slot, "to": cell, "undone": false}
	if str(txn["reason"]) != OK:
		return txn
	var u: Dictionary = worker(crew, slot)
	txn["from_job"] = int(u["job"])
	txn["from_mode"] = str(u["mode"])
	txn["from_work_t"] = float(u["work_t"])
	txn["from_cell"] = crew.unit_cell(u)
	crew.order(u, cell)
	if int(u["job"]) == cell:
		txn["ok"] = true
		return txn
	# The crew declined after all (its own shore rule, or a route that failed on the day).
	txn["reason"] = R_REFUSED
	_put_back(crew, u, txn)
	return txn


## Cancel a placed order and send the worker back to what he was doing, if that still makes
## sense. {ok, reason, back_on}: back_on is the job he returned to, or -1 when he was left free
## (he had no job, or it is done, or another worker took it).
static func undo(crew: SphereCrew, txn: Dictionary) -> Dictionary:
	if not bool(txn.get("ok", false)):
		return {"ok": false, "reason": str(txn.get("reason", R_REFUSED)), "back_on": -1}
	if bool(txn.get("undone", false)):
		return {"ok": false, "reason": R_ALREADY, "back_on": -1}
	var u: Dictionary = worker(crew, int(txn["slot"]))
	if u.is_empty():
		return {"ok": false, "reason": R_NO_WORKER, "back_on": -1}
	if int(u["job"]) != int(txn["to"]) or not FREE_MODES.has(str(u["mode"])):
		return {"ok": false, "reason": R_SUPERSEDED, "back_on": -1}
	txn["undone"] = true
	crew._drop_job(u)
	return {"ok": true, "reason": OK, "back_on": _put_back(crew, u, txn)}


static func _put_back(crew: SphereCrew, u: Dictionary, txn: Dictionary) -> int:
	var job: int = int(txn.get("from_job", -1))
	if job < 0 or int(u["job"]) == job:
		return int(u["job"]) if int(u["job"]) == job else -1
	if int(u["job"]) >= 0:
		return -1  # the crew gave him something else in the meantime
	if not crew.wants(str(u["role"]), job) or _holder(crew, job, u):
		return -1
	if crew.unit_cell(u) == int(txn.get("from_cell", -2)) and str(txn.get("from_mode", "")) == "work":
		# He has not left the cell he was working: carry on where he stopped.
		crew._claimed[job] = u["name"]
		u["job"] = job
		u["mode"] = "work"
		u["work_t"] = float(txn.get("from_work_t", 0.0))
		return job
	crew._claimed[job] = u["name"]
	u["job"] = job
	if not crew._route_to(u, job, "go"):
		return -1  # _route_to released the claim and left him free
	return job


static func is_same(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and int(a.get("slot", -1)) == int(b.get("slot", -2))


## A text of everything an order may touch, for "nothing changed" checks: every worker's job,
## mode, progress, bale and route, every claim, every bale claim.
static func fingerprint(crew: SphereCrew) -> String:
	var rows: Array = []
	for u: Dictionary in crew.robots():
		var rec: Dictionary = u["rec"]
		var path_n: int = (u["bot"] as SphereBot).path.size() if u["bot"] != null else (rec["path"] as Array).size()
		var goal: Vector3 = (u["bot"] as SphereBot).goal if u["bot"] != null else rec["goal"]
		rows.append([int(u["slot"]), str(u["name"]), str(u["role"]), int(u["job"]), str(u["mode"]), float(u["work_t"]),
			int(u["bale"]), float(u["hopper"]), path_n, goal, crew.unit_dir(u)])
	var claims: Array = []
	for c: Variant in crew._claimed:
		claims.append([int(c), str(crew._claimed[c])])
	claims.sort()
	var bale_rows: Array = []
	for b: Dictionary in crew.bales:
		bale_rows.append([int(b["id"]), str(b["claimed"])])
	return var_to_str([rows, claims, bale_rows])


## Claims that no worker is on, and cells two workers are both on. Both empty when all is well.
static func audit(crew: SphereCrew) -> Dictionary:
	var jobs: Dictionary = {}
	var doubled: Array[int] = []
	for u: Dictionary in crew.robots():
		var j: int = int(u["job"])
		if j < 0:
			continue
		if jobs.has(j):
			doubled.append(j)
		jobs[j] = true
	var orphans: Array[int] = []
	for c: Variant in crew._claimed:
		if not jobs.has(int(c)):
			orphans.append(int(c))
	orphans.sort()
	doubled.sort()
	return {"orphan_claims": orphans, "double_jobs": doubled}
