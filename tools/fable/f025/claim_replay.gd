extends RefCounted
## F025 adversarial replay. A mixed crew (cleaners, haulers, a Multibot, a
## skimmer) works a seeded town with two hubs while a seeded stream of hostile
## events hits it: Lumi finishes a robot's tile, hoppers fill at once, a building
## lands on a target or a route, bales vanish, robots are ordered away, greeted,
## transferred, the paint and the call count change, and the game is saved and
## loaded. After every crew tick the ledger is audited. A claim with no robot
## behind it, a robot working an unclaimed tile, two robots on one tile and a
## bale claimed by nobody are "orphans"; the replay records how long each one
## lives. Everything goes through SphereCrew's own calls.

const Probe := preload("res://tools/fable/f021/dispatch_probe.gd")

var probe: Probe
var crew: SphereCrew
var rng := RandomNumberGenerator.new()
var second_hub := -1
var events: Array[String] = []
## kind|key -> first time seen. Closed orphans land in `healed` as lifetimes.
var open := {}
var healed: Array[float] = []
var worst_s := 0.0
var worst_what := ""
var counts := {}
var _obstacle_until := -1.0
## Event numbers (see _event) to leave out, to attribute a failure.
var skip: Array[int] = []
var _claim_kinds := ["clean", "skim", "plant", "water"]


func build(grid: SphereGrid, rng_seed: int) -> SphereCrew:
	probe = Probe.new()
	crew = probe.build(grid, rng_seed)
	rng.seed = rng_seed
	second_hub = grid.cells_around(Probe.HUB, 14)[rng_seed % 6]
	crew.hubs = PackedInt32Array([Probe.HUB, second_hub])
	crew.depots[second_hub] = second_hub
	var lake: int = grid.cells_around(Probe.HUB, 3)[rng_seed % 18]
	for c: int in grid.cells_around(lake, 1):
		crew.cells.set_state(c, 5)
		crew.cells.set_junk(c, 0.6)
	for c: int in grid.cells_around(Probe.HUB, Probe.RINGS + 16):
		if crew.cells.state[c] != 5 and rng.randf() < 0.12:
			crew.cells.set_state(c, 1)
			crew.cells.set_junk(c, 0.0)
	return crew


func staff() -> void:
	var n := probe.grid.neighbors(Probe.HUB)
	for i: int in 4:
		crew.spawn("scoopie", 0, n[i], Probe.HUB)
	crew.spawn("haulbug", 0, Probe.HUB, Probe.HUB)
	crew.spawn("haulbug", 0, n[4], Probe.HUB)
	crew.spawn("multibot", 0, n[5], Probe.HUB, "", "clean")
	crew.spawn("skimmer", 0, n[2], Probe.HUB)
	crew.spawn("scoopie", 0, second_hub, second_hub)
	crew.spawn("haulbug", 0, second_hub, second_hub)


## Runs `seconds` with a hostile event every `every_s` on average (0: none).
func run(seconds: float, every_s: float) -> void:
	var next := probe.t + (rng.randf_range(0.5, 1.5) * every_s if every_s > 0.0 else INF)
	var end := probe.t + seconds
	while probe.t < end:
		if probe.t >= next:
			_event()
			audit()  # the same instant, before the crew can react
			next = probe.t + rng.randf_range(0.5, 1.5) * every_s
		if _obstacle_until >= 0.0 and probe.t >= _obstacle_until:
			crew.set_obstacles("f025", [])
			_obstacle_until = -1.0
		probe.step(Probe.STEP_S)
		audit()


func _pick(list: Array) -> Variant:
	return list[rng.randi_range(0, list.size() - 1)] if not list.is_empty() else null


func _workers(roles: Array, modes: Array = []) -> Array:
	var out: Array = []
	for u: Dictionary in crew.units:
		if str(u["role"]) in roles and (modes.is_empty() or str(u["mode"]) in modes):
			out.append(u)
	return out


func _note(what: String) -> void:
	events.append("%.2f %s" % [probe.t, what])
	var kind := what.get_slice(" ", 0)
	counts[kind] = int(counts.get(kind, 0)) + 1


func _event() -> void:
	var grid := probe.grid
	var roll := rng.randi_range(0, 11)
	if roll in skip:
		return
	match roll:
		0:  # Lumi finishes the tile a robot is driving to or working
			var u: Variant = _pick(_workers(["clean", "skim"], ["go", "work"]))
			if u != null and int(u["job"]) >= 0:
				var c := int(u["job"])
				if crew.cells.state[c] != 5:
					crew.cells.set_state(c, 1)
				crew.cells.set_junk(c, 0.0)
				_note("lumi_clean %d (%s)" % [c, u["name"]])
		1:  # a hopper is suddenly full
			var u: Variant = _pick(_workers(["clean", "skim"]))
			if u != null:
				u["hopper"] = crew._capacity(u)
				_note("full_hopper %s" % u["name"])
		2:  # a building lands on a target (or beside the hub) for a while
			var u: Variant = _pick(_workers(["clean", "haul"], ["go", "to_bale", "work"]))
			var at: int = int(u["job"]) if u != null and int(u["job"]) >= 0 else int(_pick(Array(grid.cells_around(Probe.HUB, 2))))
			crew.set_obstacles("f025", [[grid.centers[at], rng.randf_range(12.0, 30.0)]])
			_obstacle_until = probe.t + rng.randf_range(5.0, 45.0)
			_note("building %d" % at)
		3:  # Lumi takes a bale, claimed or not
			var b: Variant = _pick(crew.bales)
			if b != null:
				_note("bale_gone %d (claimed '%s')" % [int(b["id"]), b["claimed"]])
				crew.bale_taken(b)
		4:  # a direct order somewhere else
			var u: Variant = _pick(_workers(["clean"], ["go", "work", "idle"]))
			if u != null:
				var c: int = int(_pick(Array(grid.cells_around(int(u["hub"]), rng.randi_range(1, 6)))))
				crew.order(u, c)
				_note("order %s -> %d" % [u["name"], c])
		5:  # the Bot Bay greets it again (drops what it does)
			var u: Variant = _pick(crew.units)
			if u != null and str(u["mode"]) != "passenger":
				crew.greet(u)
				_note("greet %s" % u["name"])
		6:  # the rocket carries one to the other hub
			var u: Variant = _pick(crew.units)
			if u != null:
				var to := second_hub if int(u["hub"]) == Probe.HUB else Probe.HUB
				crew.transfer(u, to)
				_note("transfer %s -> %d" % [u["name"], to])
		7:  # paint or erase a few tiles
			var role: String = _pick(["clean", "clean", "skim"])
			var centre: int = int(_pick(Array(grid.cells_around(Probe.HUB, 5))))
			var on := rng.randf() < 0.7
			for c: int in grid.cells_around(centre, 1):
				crew.set_zone_cell(role, c, on)
			_note("paint %s %d %s" % [role, centre, on])
		8:  # the call count changes
			var n := rng.randi_range(0, 3)
			crew.set_zone_count("clean", n, Probe.HUB)
			_note("count %d" % n)
		9:  # save and load
			crew.from_dict(crew.to_dict())
			_note("reload")
		10:  # a hire
			var hub: int = _pick([Probe.HUB, second_hub])
			if crew.units.size() < 16:
				crew.spawn(_pick(["scoopie", "haulbug"]), 0, hub, hub)
				_note("hire at %d" % hub)
		11:  # a tile another robot holds is ordered to a second robot
			var holders := _workers(["clean"], ["go", "work"])
			var a: Variant = _pick(holders)
			var b: Variant = _pick(_workers(["clean"], ["go", "work", "idle"]))
			if a != null and b != null and a != b and int(a["job"]) >= 0:
				crew.order(b, int(a["job"]))
				_note("order_held %s -> %d of %s" % [b["name"], int(a["job"]), a["name"]])


## One pass over the ledger. Opens and closes orphans.
func audit() -> void:
	var now := {}
	var holders := {}
	for u: Dictionary in crew.units:
		var job := int(u["job"])
		if job >= 0 and str(u["role"]) in _claim_kinds:
			if holders.has(job):
				now["two robots on tile|%d" % job] = true
			holders[job] = str(u["name"])
			if not crew._claimed.has(job):
				now["robot on unclaimed tile|%s %d" % [u["name"], job]] = true
			elif str(crew._claimed[job]) != str(u["name"]):
				now["tile claimed by another|%s %d" % [u["name"], job]] = true
		var bale := int(u["bale"])
		if bale >= 0:
			var found := false
			for b: Dictionary in crew.bales:
				if int(b["id"]) == bale:
					found = true
					if str(b["claimed"]) != str(u["name"]):
						now["robot after a bale it has no claim on|%s %d" % [u["name"], bale]] = true
			if not found and str(u["mode"]) != "to_bale":
				now["robot keeps a bale that is gone|%s %d" % [u["name"], bale]] = true
	for c: int in crew._claimed:
		if not holders.has(c):
			now["tile claim with no robot|%d" % c] = true
	for b: Dictionary in crew.bales:
		var who := str(b["claimed"])
		if who == "":
			continue
		var held := false
		for u: Dictionary in crew.units:
			if str(u["name"]) == who and int(u["bale"]) == int(b["id"]):
				held = true
		if not held:
			now["bale claim with no robot|%d" % int(b["id"])] = true
	for key: String in now:
		if not open.has(key):
			open[key] = probe.t
	for key: String in open.keys():
		var age := probe.t - float(open[key])
		if age > worst_s:
			worst_s = age
			worst_what = key
		if not now.has(key):
			healed.append(age)
			open.erase(key)


## Work a robot could still do: dirty land or lake tiles in either region that
## are not under a building, and bales on the ground.
func work_left() -> Dictionary:
	var grid := probe.grid
	var tiles := 0
	for hub: int in [Probe.HUB, second_hub]:
		for c: int in grid.cells_around(hub, Probe.RINGS + 1):
			if grid.distance_m(c, hub) < crew.region_m() and crew.cells.is_dirty(c) and not crew.blocked.has(c):
				tiles += 1
	return {"tiles": tiles, "bales": crew.bales.size()}


func summary() -> String:
	return "%d events %s, orphans healed %d, still open %d, longest %.2f s (%s)" % [
		events.size(), counts, healed.size(), open.size(), worst_s, worst_what]
