extends RefCounted
## F106 prototype, not wired into the game. Bounded service for painted
## cleaning orders that lie away from the patch a crew has just finished.
##
## The crew code (robots/sphere/sphere_crew.gd) keeps cleaners beside a
## finished painted patch (STAY_RINGS). When other paint is open it frees
## the first half of the group in roster order, once, at the moment the
## patch closes. This policy replaces that one-off choice with three rules:
##
## 1. Who leaves: the cleaners that reach the open orders soonest
##    (distance / speed), not the first in the roster.
## 2. How many leave: in proportion to the work waiting in the orders
##    against the work beside the patch, at least one, and with two or
##    more cleaners at least one stays.
## 3. A bound: once a second, a painted island that has had no cleaner
##    for `bound_s` gets one: the soonest of the sweeping cleaners, else of
##    the cleaners on unpainted ground, else of an island that holds two.
##    It is sent to that island, after the tile it has started. A cleaner
##    released from a sweep owes it and returns when no order is open.
##
## It drives a real SphereCrew from outside: call before_tick() and
## after_tick() round crew.tick(). Nothing is saved; all of it is rebuilt
## from the crew's own records.

const Self := preload("res://systems/fable/f106/bounded_service.gd")

var crew: SphereCrew
## Seconds a painted island may stand open with no cleaner on it.
var bound_s := 90.0
## With two or more cleaners in a group, one stays beside the patch.
var keep_local := true
## Rule 3 may also take the second cleaner off a painted island that holds
## two. Off: cleaners on painted work are never moved, so an island can
## queue behind other paint for as long as that paint takes.
var share_islands := false
## Rule 3 and the debts run this often.
var check_every_s := 1.0

var released := 0
var called_back := 0
var returned := 0
## Sweeps owed: [{area: {cell: true}, hub: int}]
var debts: Array[Dictionary] = []

var sent := 0
var _pending := {}  # roster slot -> island cells it goes to after its tile
var _before := {}
var _unattended := {}  # island key (smallest cell) -> first time seen with no cleaner
var _check_t := 0.0
var _now := 0.0


func attach(p_crew: SphereCrew) -> Self:
	crew = p_crew
	return self


# --- Pure choices (what an integration would call from sphere_crew.gd) ---------------------------

## Open painted work of `hub`: dirty, not held, not skipped.
static func open_orders(c: SphereCrew, hub: int) -> Array[int]:
	var out: Array[int] = []
	for cell: int in c.zone_for("clean", hub):
		if c.cells.is_dirty(cell) and not c._claimed.has(cell) and float(c._skip.get(cell, -1.0)) < c._t:
			out.append(cell)
	return out


## Seconds for `u` to stand on the nearest of `targets`.
static func eta_s(c: SphereCrew, u: Dictionary, targets: Array[int]) -> float:
	var here := c.unit_cell(u)
	var best := INF
	for t: int in targets:
		best = minf(best, c.grid.distance_m(here, t))
	return best / maxf(float((u["rec"] as Dictionary).get("speed", 1.6)), 0.1)


static func _work_in(c: SphereCrew, list: Variant, skip_held: bool) -> float:
	var w := 0.0
	for cell: int in list:
		if c.cells.is_dirty(cell) and not (skip_held and c._claimed.has(cell)):
			w += c.junk_left(cell) * c.units_per(cell)
	return w


## How many of a group of `n` leave for `orders` when `area` is the ground
## beside the finished patch. 0 when nothing is open.
static func release_count(c: SphereCrew, n: int, orders: Array[int], area: Dictionary, hub: int, keep: bool = true) -> int:
	if n <= 0 or orders.is_empty():
		return 0
	var far := _work_in(c, orders, false)
	var near_free := {}
	var zone := c.zone_for("clean", hub)
	for cell: int in area:
		if not zone.has(cell):
			near_free[cell] = true
	var near := _work_in(c, near_free.keys(), true)
	var k := int(round(float(n) * far / maxf(far + near, 0.001)))
	var top := n - 1 if keep and n >= 2 else n
	k = clampi(k, 1, maxi(top, 1))
	var limit := c.zone_count("clean", hub)
	if limit > 0:
		k = mini(k, limit)
	return mini(k, orders.size())


## The members of `group` that leave, soonest arrival first.
static func pick_release(c: SphereCrew, group: Array, area: Dictionary, hub: int, keep: bool = true) -> Array:
	var orders := open_orders(c, hub)
	var k := release_count(c, group.size(), orders, area, hub, keep)
	if k <= 0:
		return []
	var scored: Array = []
	for u: Dictionary in group:
		scored.append([eta_s(c, u, orders), int(u["slot"]), u])
	scored.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	var out: Array = []
	for i: int in k:
		out.append(scored[i][2])
	return out


# --- Driving a live crew --------------------------------------------------------------------------

func before_tick() -> void:
	_before = (crew.zones.get("clean", {}) as Dictionary).duplicate()


func after_tick(dt: float) -> void:
	_now += dt
	_split_closed()
	_send_pending()
	_check_t -= dt
	if _check_t <= 0.0:
		_check_t = check_every_s
		_serve_waiting()
		_pay_debts()


func _sweeping(u: Dictionary) -> bool:
	return u.has("sweep_near") or u.has("stay_at")


func _mark(u: Dictionary, area: Dictionary) -> void:
	u["sweep_near"] = true
	u["sweep_area"] = area
	u.erase("stay_at")
	u.erase("last_local")
	u.erase("return_to_orders")


## Patches that closed in the last tick: redo the crew's split by rules 1 and 2.
func _split_closed() -> void:
	var now: Dictionary = crew.zones.get("clean", {})
	var gone := {}
	for cell: int in _before:
		if not now.has(cell) and not crew.cells.is_dirty(cell):
			gone[cell] = true
	while not gone.is_empty():
		var seed_cell: int = gone.keys()[0]
		var patch: Array[int] = [seed_cell]
		gone.erase(seed_cell)
		var i := 0
		while i < patch.size():
			for nb: int in crew.grid.neighbors(patch[i]):
				if gone.erase(nb):
					patch.append(nb)
			i += 1
		_split(patch)


func _split(patch: Array[int]) -> void:
	var area := crew._cells_beside(patch)
	var groups := {}
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean" or str(u["mode"]) == "hello":
			continue
		var mine: bool = u.get("sweep_area", {}).size() == area.size() and u.get("sweep_area", {}).has(patch[0])
		# A cleaner the crew code just freed has no mark left: it stands in
		# or holds a tile of the ground beside the patch.
		if not mine and not _sweeping(u):
			var job := int(u["job"])
			mine = area.has(job) if job >= 0 else area.has(crew.unit_cell(u))
		if mine:
			if not groups.has(int(u["hub"])):
				groups[int(u["hub"])] = []
			(groups[int(u["hub"])] as Array).append(u)
	for hub: int in groups:
		var group: Array = groups[hub]
		var leave := pick_release(crew, group, area, hub, keep_local)
		var waiting := _waiting_islands(hub)
		for u: Dictionary in group:
			if not u in leave:
				_mark(u, area)
		for u: Dictionary in leave:  # soonest first: each takes the island nearest to it
			if _sweeping(u):
				crew._leave_patch(u)
			released += 1
			var pick := -1
			var pick_eta := INF
			for j: int in waiting.size():
				var e := eta_s(crew, u, waiting[j])
				if e < pick_eta:
					pick_eta = e
					pick = j
			if pick >= 0:
				_send(u, waiting[pick])
				waiting.remove_at(pick)
		if not leave.is_empty():
			debts.append({"area": area, "hub": hub})
		crew._assign_dirty = true


func _islands(hub: int) -> Array:
	var zone := crew.zone_for("clean", hub)
	var seen := {}
	var out: Array = []
	for cell: int in zone:
		if seen.has(cell):
			continue
		var members: Array[int] = [cell]
		seen[cell] = true
		var i := 0
		while i < members.size():
			for nb: int in crew.grid.neighbors(members[i]):
				if zone.has(nb) and not seen.has(nb):
					seen[nb] = true
					members.append(nb)
			i += 1
		out.append(members)
	return out


## Islands of `hub` with open work and no cleaner: each a list of its open cells.
func _waiting_islands(hub: int) -> Array:
	var out: Array = []
	for members: Array[int] in _islands(hub):
		var open: Array[int] = []
		var held := false
		for cell: int in members:
			if crew._claimed.has(cell) or _promised(cell):
				held = true
			elif crew.cells.is_dirty(cell) and float(crew._skip.get(cell, -1.0)) < crew._t:
				open.append(cell)
		if not held and not open.is_empty():
			out.append(open)
	return out


func _promised(cell: int) -> bool:
	for slot: int in _pending:
		if (_pending[slot] as Array).has(cell):
			return true
	return false


## Send `u` to the island `open`: now if it is between tiles or driving to
## unpainted ground, else when the tile it has started is finished.
func _send(u: Dictionary, open: Array) -> void:
	_pending[int(u["slot"])] = open
	_send_pending()


func _send_pending() -> void:
	for slot: int in _pending.keys():
		var u: Dictionary = crew.units[slot] if slot < crew.units.size() else {}
		if u.is_empty() or str(u["role"]) != "clean":
			_pending.erase(slot)
			continue
		var mode := str(u["mode"])
		if mode == "work" or not mode in ["idle", "go"]:
			continue  # finish the tile, the hello or the unloading first
		var here := crew.unit_cell(u)
		var best := -1
		var best_d := INF
		for cell: int in _pending[slot]:
			if crew.cells.is_dirty(cell) and not crew._claimed.has(cell):
				var d := crew.grid.distance_m(here, cell)
				if d < best_d:
					best_d = d
					best = cell
		_pending.erase(slot)
		if best < 0 or float(u["hopper"]) >= crew._capacity(u):
			continue  # somebody took it, or it bales first and the crew's own search goes on
		if int(u["job"]) >= 0:
			crew._drop_job(u)
		crew._claimed[best] = u["name"]
		u["job"] = best
		u["idle"] = ""
		if crew._route_to(u, best, "go"):
			sent += 1


## The painted tile `u` holds, or the unfinished patch it belongs to. -1 when
## it is on unpainted ground or sweeping beside a closed patch.
func _painted_cell(u: Dictionary, zone: Dictionary) -> int:
	if zone.has(int(u["job"])):
		return int(u["job"])
	if u.has("stay_at") and zone.has(int(u["stay_at"])):
		return int(u["stay_at"])
	return -1


## Rule 3: an island with open work and no cleaner for bound_s gets one.
func _serve_waiting() -> void:
	var live := {}
	var hubs := {}
	for u: Dictionary in crew.units:
		if str(u["role"]) == "clean":
			hubs[int(u["hub"])] = true
	for hub: int in hubs:
		var zone := crew.zone_for("clean", hub)
		for open: Array in _waiting_islands(hub):
			var key: int = open.min()
			live[key] = true
			if not _unattended.has(key):
				_unattended[key] = _now
			if _now - float(_unattended[key]) < bound_s:
				continue
			# How many cleaners hold a tile of each painted island.
			var on_island := {}
			var serving := 0
			for u: Dictionary in crew.units:
				if str(u["role"]) != "clean" or int(u["hub"]) != hub:
					continue
				var at := _painted_cell(u, zone)
				if at >= 0:
					serving += 1
					var isle: int = (crew._patch_at(at).get("cells", {}) as Dictionary).keys().min()
					on_island[isle] = int(on_island.get(isle, 0)) + 1
			var limit := crew.zone_count("clean", hub)
			var best: Dictionary = {}
			var best_rank := 9
			var best_eta := INF
			for u: Dictionary in crew.units:
				if str(u["role"]) != "clean" or int(u["hub"]) != hub or _pending.has(int(u["slot"])) or u.has("ordered"):
					continue
				var rank := 9
				var at := _painted_cell(u, zone)
				if u.has("sweep_near"):
					rank = 0
				elif at < 0:
					rank = 1
				elif share_islands:
					var isle: int = (crew._patch_at(at).get("cells", {}) as Dictionary).keys().min()
					if int(on_island.get(isle, 0)) >= 2:
						rank = 2
				if rank == 9 or (limit > 0 and serving >= limit and rank < 2):
					continue
				var e := eta_s(crew, u, open)
				if rank < best_rank or (rank == best_rank and e < best_eta):
					best_rank = rank
					best_eta = e
					best = u
			if best.is_empty():
				continue
			var area: Dictionary = best.get("sweep_area", {})
			if best.has("sweep_near"):
				crew._leave_patch(best)
				crew._assign_dirty = true
				if not area.is_empty():
					debts.append({"area": area, "hub": hub})
			called_back += 1
			_send(best, open)
			_unattended[key] = _now
	for key: int in _unattended.keys():
		if not live.has(key):
			_unattended.erase(key)


## A cleaner with nothing painted left returns to a sweep it was called from.
func _pay_debts() -> void:
	var i := debts.size() - 1
	while i >= 0:
		var debt: Dictionary = debts[i]
		var owed := false
		for cell: int in debt["area"]:
			if crew.cells.is_dirty(cell) and not crew._claimed.has(cell):
				owed = true
				break
		if not owed:
			debts.remove_at(i)
		i -= 1
	if debts.is_empty():
		return
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean" or _sweeping(u) or not str(u["mode"]) in ["idle", "go", "work"]:
			continue
		var hub := int(u["hub"])
		var job := int(u["job"])
		if (job >= 0 and crew.zone_for("clean", hub).has(job)) or not open_orders(crew, hub).is_empty():
			continue
		if job >= 0 and _owed(job):
			continue  # already on owed ground: the mark follows when it is done
		var here := crew.unit_cell(u)
		var pick := -1
		var pick_d := INF
		for j: int in debts.size():
			if int(debts[j]["hub"]) != hub:
				continue
			for cell: int in debts[j]["area"]:
				if crew.cells.is_dirty(cell) and not crew._claimed.has(cell):
					var d := crew.grid.distance_m(here, cell)
					if d < pick_d:
						pick_d = d
						pick = j
		if pick >= 0:
			if job >= 0 and str(u["mode"]) == "go":
				crew._drop_job(u)  # it had set out for ground elsewhere; a started tile is finished first
				u["rescan"] = 0.0
			_mark(u, debts[pick]["area"])
			returned += 1


func _owed(cell: int) -> bool:
	for debt: Dictionary in debts:
		if (debt["area"] as Dictionary).has(cell):
			return true
	return false
