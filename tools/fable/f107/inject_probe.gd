extends RefCounted
## F107 probe. Real SphereCrew far records finish a painted patch and start
## on the ground beside it; `offset` frames after the first of them takes a
## neighbour tile, a new order is painted. Records, frame by frame, who
## drops what and who answers. Policies: "head" (the base) and "select"
## (systems/fable/f107/order_response.gd).

const Base := preload("res://tools/fable/f106/wait_probe.gd")
const Policy := preload("res://systems/fable/f107/order_response.gd")
const FRAME := 1.0 / 60.0

var base: Base
var crew: SphereCrew
var policy: Policy
var order: Array[int] = []
var t := 0.0
var inject_t := -1.0
## At the moment of the order: slot -> {state, job, left, eta}
var before := {}
var claim_s := INF  # order -> some cleaner holds an order tile and is under way
var arrive_s := INF  # order -> a cleaner works an order tile
var done_s := INF  # order -> every order tile clean
var dropped := 0  # cleaners that lost the tile they held within 2 s
var dropped_started := 0  # of those, tiles already started
var went_back := 0  # dropped cleaners that took the same tile again
var answer_extra_s := 0.0  # first answerer's travel time minus the best available
var answer_state := ""
var promised_s := 0.0
var _first_answer := -1
var _frame := 0
var kept_jobs := 0  # cleaners not answering that still hold their tile 2 s later (or finished it)
var on_order_max := 0


func build(grid: SphereGrid, p_policy: String, rng_seed: int, layout: Dictionary) -> SphereCrew:
	base = Base.new()
	crew = base.build(grid, "head", rng_seed)
	base.lay_out(layout)
	if p_policy == "select":
		policy = Policy.new().attach(crew)
	return crew


func _tick(dt: float) -> void:
	crew.tick(dt)
	t += dt
	if policy:
		policy.after_tick()


func _closed() -> bool:
	var z: Dictionary = crew.zones.get("clean", {})
	for c: int in base.patch:
		if z.has(c):
			return false
	return true


func _continuing() -> bool:
	for u: Dictionary in crew.units:
		if str(u["role"]) == "clean" and u.has("sweep_near") and int(u["job"]) >= 0:
			return true
	return false


## Order tiles: `size` dirty free tiles starting `ring` rings from the hub.
func pick_order(ring: int, size: int, rng: RandomNumberGenerator) -> void:
	var inner := {}
	for c: int in base.grid.cells_around(Base.HUB, ring - 1):
		inner[c] = true
	var shell: Array[int] = []
	for c: int in base.grid.cells_around(Base.HUB, ring):
		if not inner.has(c) and crew.cells.is_dirty(c) and not crew.is_claimed(c):
			shell.append(c)
	order = [shell[rng.randi_range(0, shell.size() - 1)]]
	var tries := 0
	while order.size() < size and tries < 60:
		tries += 1
		var nbs := base.grid.neighbors(order[rng.randi_range(0, order.size() - 1)])
		var nb: int = nbs[rng.randi_range(0, nbs.size() - 1)]
		if not order.has(nb) and crew.cells.is_dirty(nb) and not crew.is_claimed(nb):
			order.append(nb)


func run(offset_frames: int, ring: int, size: int, rng: RandomNumberGenerator, limit_s: float = 1500.0) -> bool:
	while not _closed() and t < 4000.0:
		_tick(0.25)
	var guard := 0
	while not _continuing() and guard < 3600:
		_tick(FRAME)
		guard += 1
	if not _continuing():
		return false
	for i: int in offset_frames:
		_tick(FRAME)
	pick_order(ring, size, rng)
	var best_eta := INF
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean":
			continue
		var st := Policy.state_of(crew, u)
		var eta := INF
		if st != "busy":
			for c: int in order:
				eta = minf(eta, Policy.travel_s(crew, u, c))
			best_eta = minf(best_eta, eta)
		before[int(u["slot"])] = {"state": st, "job": int(u["job"]), "eta": eta,
			"left": crew.junk_left(int(u["job"])) if int(u["job"]) >= 0 else 0.0}
	if policy:
		policy.before_paint()
	for c: int in order:
		crew.set_zone_cell("clean", c, true)
	if policy:
		policy.after_paint(order)
		promised_s = policy.last_bound_s
	inject_t = t
	var lost := {}  # slot -> the tile it dropped
	var checked := false
	while t - inject_t < limit_s and done_s == INF:
		_tick(FRAME if t - inject_t < 30.0 else 0.25)
		var since := t - inject_t
		var left := false
		for c: int in order:
			if crew.cells.is_dirty(c):
				left = true
		for u: Dictionary in crew.units:
			if str(u["role"]) != "clean":
				continue
			var slot := int(u["slot"])
			var was: Dictionary = before[slot]
			var job := int(u["job"])
			if since <= 2.0 and not lost.has(slot) and int(was["job"]) >= 0 and job != int(was["job"]) \
					and crew.cells.is_dirty(int(was["job"])) and not order.has(job):
				lost[slot] = int(was["job"])
				dropped += 1
				if str(was["state"]) == "load":
					dropped_started += 1
			if lost.has(slot) and job == int(lost[slot]) and since <= 4.0:
				went_back += 1
				lost[slot] = -2
			if order.has(job):
				if _first_answer < 0 or _first_answer == _frame:
					# Several can answer in one frame: the soonest of them is the answer.
					if _first_answer < 0 or float(was["eta"]) - best_eta < answer_extra_s:
						answer_state = str(was["state"])
						answer_extra_s = float(was["eta"]) - best_eta
					_first_answer = _frame
				if str(u["mode"]) == "go":
					claim_s = minf(claim_s, since)
				if str(u["mode"]) == "work":
					claim_s = minf(claim_s, since)
					arrive_s = minf(arrive_s, since)
		_frame += 1
		var on_order := 0
		for u: Dictionary in crew.units:
			if order.has(int(u["job"])):
				on_order += 1
		on_order_max = maxi(on_order_max, on_order)
		if not checked and since >= 2.0:
			checked = true
			for u: Dictionary in crew.units:
				var was: Dictionary = before.get(int(u["slot"]), {})
				if str(u["role"]) == "clean" and int(was.get("job", -1)) >= 0 and not order.has(int(u["job"])) \
						and (int(u["job"]) == int(was["job"]) or not crew.cells.is_dirty(int(was["job"]))):
					kept_jobs += 1
		if not left:
			done_s = since
	return true
