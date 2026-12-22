extends RefCounted
## F217: boats and drivers on the real Wend with a clock on every load.
## Two neighbouring boat routes: stretch 0 and stretch 1 of the river, one
## each side of the water hex nearest home, `reach_m` long. Only those are
## kept dirty. Each load is booked to the stretch its boat was over.

const Fixture := preload("res://tools/fable/f216/wend_fixture.gd")
const Handoff := preload("res://systems/fable/f216/handoff.gd")
const ShoreWatch := preload("res://systems/fable/f217/shore_watch.gd")

var fx: Fixture
var crew: SphereCrew
var t := 0.0
var born := {}       # bale id -> second it was pressed
var cellof := {}     # bale id -> bank cell it landed on
var road := {}       # bale id -> road metres to the scale where it landed
var pressed := 0
var samples: Array[Dictionary] = []
var reach_m := 110.0
var keep_dirty := true
var route := {}      # bale id -> 0 or 1
var stretch := {}    # water cell -> 0 or 1
var _boat_at := {}
var recalled: Array[Dictionary] = []
var watch: ShoreWatch
var states: Array[Array] = []  # [second, state] each time the watch changes its mind
var first_shared_t := -1.0
var _seen := 0
var _field: Handoff
var _next_sample := 0.0
var waits: Array[float] = []     # seconds on the bank of every load a driver picked up
var route_waits := [[], []]
var _lying := {}


func start(p_fx: Fixture, p_crew: SphereCrew, boats: int, boat_tier: int, drivers: int, driver_tier: int = 0) -> void:
	fx = p_fx
	crew = p_crew
	_mark_stretches()
	for c: int in stretch:
		fx.globe.cells.set_junk(c, 1.0)
	for i: int in boats:
		crew.spawn("skimmer", boat_tier, fx.home, fx.home)
	add_drivers(drivers, driver_tier)
	_field = Handoff.new().attach(crew, fx.home).build()
	watch = ShoreWatch.new().attach(crew, fx.home)


func _mark_stretches() -> void:
	var waters := fx.waters(crew)
	var g := crew.grid
	var origin: Vector3 = g.centers[waters[0]]
	var far: Vector3 = origin
	var near: Array[int] = []
	for c: int in waters:
		var d := g.centers[c].distance_to(origin) * crew.surface.radius
		if d <= reach_m:
			near.append(c)
			if g.centers[c].distance_to(origin) > far.distance_to(origin):
				far = g.centers[c]
	var axis := (far - origin).normalized()
	var along: Array[float] = []
	for c: int in near:
		along.append((g.centers[c] - origin).dot(axis))
	var sorted := along.duplicate()
	sorted.sort()
	var middle: float = sorted[sorted.size() / 2]
	for i: int in near.size():
		stretch[near[i]] = 0 if along[i] < middle else 1


func add_drivers(n: int, tier: int = 0) -> void:
	for i: int in n:
		crew.spawn("haulbug", tier, fx.home, fx.home)


func drivers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: Dictionary in crew.units:
		if str(u["role"]) == "haul" and int(u["hub"]) == fx.home:
			out.append(u)
	return out


## The rocket takes one home driver to the other base, as CrewRide.finish does.
## `want` picks the moment: "any", "loaded" (bales on the fork) or "claimed"
## (on its way to a bale). Returns false if no driver is in that state now.
func recall(want: String = "any") -> bool:
	for u: Dictionary in drivers():
		var loaded := not (u["carry"] as Array).is_empty()
		var claimed := int(u["bale"]) >= 0
		if (want == "loaded" and not loaded) or (want == "claimed" and not claimed):
			continue
		recalled.append({"t": t, "carry": (u["carry"] as Array).duplicate(), "bale": int(u["bale"]), "name": u["name"]})
		crew.transfer(u, int(crew.hubs[1]))
		return true
	return false


func run(seconds: float, step: float = 0.25) -> void:
	var until := t + seconds
	while t < until - 0.001:
		for u: Dictionary in crew.units:
			if str(u["role"]) == "skim":
				_boat_at[int(u["slot"])] = [float(u["log"]["bales"]), crew.unit_cell(u)]
		crew.tick(step)
		t += step
		_after_tick()
		if keep_dirty and int(round(t / step)) % 40 == 0:
			for c: int in stretch:
				if not crew.water_dirty(c):
					fx.globe.cells.set_junk(c, 1.0)
		if t >= _next_sample:
			_next_sample += 10.0
			samples.append(sample())
			watch.observe(t)
			var st := watch.state()
			if states.is_empty() or str(states[-1][1]) != st:
				states.append([t, st])
			if first_shared_t < 0.0 and int(samples[-1]["shared"]) > 0:
				first_shared_t = t


func _after_tick() -> void:
	var sources: Array[int] = []
	for u: Dictionary in crew.units:
		var slot := int(u["slot"])
		if str(u["role"]) == "skim" and _boat_at.has(slot):
			for i: int in int(float(u["log"]["bales"]) - float(_boat_at[slot][0])):
				sources.append(int(_boat_at[slot][1]))
	var now := {}
	for b: Dictionary in crew.bales:
		var id := int(b["id"])
		now[id] = true
		if id > _seen:
			_seen = id
			pressed += 1
			born[id] = t
			cellof[id] = int(b["cell"])
			road[id] = float(_field.road.get(int(b["cell"]), -1.0))
			route[id] = int(stretch.get(sources.pop_front(), 0)) if not sources.is_empty() else 0
	for id: int in _lying:
		if not now.has(id):
			waits.append(t - float(born[id]))
			route_waits[int(route[id])].append(t - float(born[id]))
	_lying = now


func sample() -> Dictionary:
	var s := {"t": t, "waiting": crew.bales.size(), "n0": 0, "n1": 0, "old0": 0.0, "old1": 0.0, "shared": shared()}
	for b: Dictionary in crew.bales:
		var id := int(b["id"])
		var r := str(int(route[id]))
		s["n" + r] += 1
		if str(b["claimed"]) == "":
			s["old" + r] = maxf(float(s["old" + r]), t - float(born[id]))
	return s


func shared() -> int:
	return ShoreWatch.shared(crew)


## Longest any unclaimed load has waited right now.
func oldest() -> float:
	var s := sample()
	return maxf(float(s["old0"]), float(s["old1"]))


func boats_idle() -> float:
	var idle := 0.0
	for u: Dictionary in crew.units:
		if str(u["role"]) == "skim":
			idle += float(u["log"]["idle_s"])
	return idle


## How many loads fit on the bank before one shares a spot, pressing in turn
## from the given water hexes. Leaves the crew's load list as it found it.
func bank_room(sources: Array[int]) -> int:
	var kept := crew.bales.duplicate()
	var n := 0
	while n < 2000:
		var src: int = sources[n % sources.size()]
		var at: Vector3 = crew._shore_slot(src, fx.home)
		var clash := false
		for b: Dictionary in crew.bales:
			if (b["dir"] as Vector3).distance_to(at) * crew.surface.radius < 0.5:
				clash = true
				break
		if clash:
			break
		crew.bales.append({"id": -1 - n, "cell": crew.grid.cell_at(at), "dir": at, "value": 0.0, "units": 0.0, "claimed": "", "info": {}})
		n += 1
	crew.bales.assign(kept)
	return n


## The water hex of a stretch farthest from the other stretch.
func stretch_end(which: int) -> int:
	var best := -1
	var far := -1.0
	for c: int in stretch:
		if int(stretch[c]) != which:
			continue
		var d := INF
		for o: int in stretch:
			if int(stretch[o]) != which:
				d = minf(d, crew.grid.distance_m(c, o))
		if d > far:
			far = d
			best = c
	return best


func delivered() -> float:
	var n := 0.0
	for u: Dictionary in crew.units:
		if str(u["role"]) == "haul":
			n += float(u["log"].get("hauled", 0.0))
	return n


func aboard() -> int:
	var n := 0
	for u: Dictionary in crew.units:
		n += (u["carry"] as Array).size()
	return n


## Loads a minute the pile grew by over the last `window` seconds.
func growth(window: float = 600.0) -> float:
	if samples.size() < 2:
		return 0.0
	var last: Dictionary = samples[-1]
	var first: Dictionary = samples[0]
	for s: Dictionary in samples:
		if float(s["t"]) >= float(last["t"]) - window:
			first = s
			break
	var span := float(last["t"]) - float(first["t"])
	return (int(last["waiting"]) - int(first["waiting"])) / span * 60.0 if span > 0.0 else 0.0


func line() -> String:
	var s := sample()
	var w := waits.duplicate()
	w.sort()
	return "t %.0f s: pressed %d, delivered %.0f, waiting %d (route A %d, route B %d, sharing a spot %d), oldest unclaimed A %.0f s / B %.0f s, median wait of picked loads %.0f s, worst %.0f s, growth %.2f loads/min, boats waited %.0f s, first shared spot at %.0f s, paid %.0f" % [
		t, pressed, delivered(), s["waiting"], s["n0"], s["n1"], s["shared"], s["old0"], s["old1"],
		w[w.size() / 2] if not w.is_empty() else 0.0, w[-1] if not w.is_empty() else 0.0, growth(), boats_idle(), first_shared_t, crew.cashed]


## The two water hexes, one of each stretch, that lie closest together.
func seam() -> Array[int]:
	var best: Array[int] = [-1, -1]
	var d := INF
	for a: int in stretch:
		if int(stretch[a]) != 0:
			continue
		for b: int in stretch:
			if int(stretch[b]) == 1 and crew.grid.distance_m(a, b) < d:
				d = crew.grid.distance_m(a, b)
				best = [a, b]
	return best
