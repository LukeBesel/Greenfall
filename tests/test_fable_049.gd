extends GutTest
## [F049] A reserved bale never stays lost: pickups cancelled out of order, cargo aboard, and
## drivers diverted when their scale stops working. A seeded fuzz drives the game's own
## SphereCrew (three Haul Bugs, a home scale, a weigh station that sleeps, wakes and
## disappears, a second base) through the calls the game makes, and checks the reservation
## book after every step, then that everything still out there reaches a scale.
## F049_SEEDS=N runs N seeds (default 150); a failure prints the seed and the step list.

const HOME := 100
const OPS: Array[String] = ["bale", "bale", "bale", "lumi_takes", "lumi_takes", "run", "run", "run", "station_busy", "station_free",
	"station_gone", "station_back", "transfer", "transfer_back", "greet", "reload", "skip", "bale_rolls"]


class Yard extends Node3D:
	var launching := false
	var hub := Hub.new()
	var depot := Depot.new()
	var outposts := Outposts.new()


var crew: SphereCrew
var yard: Yard
var station: Outpost
var posts: Outposts
var second: int
var _old: Array
## What the fuzz really met (printed, so "no failure" is not "nothing happened").
var met := {"bales": 0, "sold": 0, "lumi_took_reserved": 0, "lumi_took_free": 0, "cancelled_with_cargo": 0,
	"diverted_from_station": 0, "transfer_with_target": 0, "transfer_with_cargo": 0, "greet_with_target": 0,
	"reload_with_target": 0, "reload_with_cargo": 0, "rolled_reserved": 0}
## Fault injection: the op "leak" forgets a driver's target without releasing the bale.
var inject_leak := false


func before_each() -> void:
	_old = [GameState.flags, GameState.upgrades, GameState.stats, GameState.currencies,
		GameState._income_log, SphereCrew.active, JunkCube.planet_radius, GameState.world]
	GameState.world = {}
	GameState.flags = {}
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.upgrades = _old[1]
	GameState.stats = _old[2]
	GameState.currencies = _old[3]
	GameState._income_log = _old[4]
	SphereCrew.active = _old[5]
	JunkCube.planet_radius = _old[6]
	GameState.world = _old[7]


func _build() -> void:
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	JunkCube.planet_radius = grid.radius_m
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.rings = SphereWork.REGION_RINGS
	second = grid.cell_at(_point(-420.0))
	crew.hubs = PackedInt32Array([HOME, second])
	yard = Yard.new()
	add_child_autofree(yard)
	crew.world = yard
	yard.hub.visuals = false
	yard.add_child(yard.hub)
	yard.hub.level = 2
	yard.depot.bare = true
	yard.depot.world = yard
	yard.add_child(yard.depot)
	yard.depot.global_position = crew.surface.ground(grid.centers[HOME])
	posts = yard.outposts
	yard.add_child(posts)
	station = Outpost.new()
	posts.add_child(station)
	posts.items.append(station)
	station.global_position = crew.surface.ground(_point(110.0))
	station.world = yard
	station.level = 1
	station._make_scale()


func _point(metres: float, side: float = 0.0) -> Vector3:
	var o := crew.grid.centers[HOME]
	var f := SphereGrid.frame(o)
	var d: Vector3 = SphereMath.advance(o, f.x, metres / crew.surface.radius)[0]
	return SphereMath.advance(d, f.z, side / crew.surface.radius)[0] if side != 0.0 else d


## The reservation book: a reserved bale has exactly one driver heading for it, and a driver's
## target is a bale reserved in its name. Returns "" or what is wrong.
func _book() -> String:
	var owners := {}
	var names := {}
	for u: Dictionary in crew.units:
		names[str(u["name"])] = u
		var id := int(u["bale"])
		if id < 0:
			continue
		if owners.has(id):
			return "bale %d is the target of two drivers" % id
		owners[id] = u
		var bi := crew._bale_index(id)
		# A target Lumi took from under a driver on the way is settled at arrival (bale gone).
		if bi >= 0 and str(crew.bales[bi]["claimed"]) != str(u["name"]):
			return "%s heads for bale %d reserved for '%s'" % [u["name"], id, crew.bales[bi]["claimed"]]
		if bi >= 0 and str(u["mode"]) != "to_bale":
			return "%s holds bale %d while %s" % [u["name"], id, u["mode"]]
	var ids := {}
	for b: Dictionary in crew.bales:
		if ids.has(int(b["id"])):
			return "bale %d listed twice" % int(b["id"])
		ids[int(b["id"])] = true
		var who := str(b["claimed"])
		if who == "":
			continue
		if not names.has(who):
			return "bale %d reserved for a driver that is gone (%s)" % [int(b["id"]), who]
		if int(names[who]["bale"]) != int(b["id"]):
			return "bale %d reserved for %s, who is %s with target %d" % [int(b["id"]), who, names[who]["mode"], int(names[who]["bale"])]
	return ""


func _aboard() -> int:
	var n := 0
	for u: Dictionary in crew.units:
		n += (u["carry"] as Array).size()
	return n


func _hauled() -> int:
	var n := 0
	for u: Dictionary in crew.units:
		n += int(u["log"]["hauled"])
	return n


## One seed. Returns "" or the failure with its step list.
func _fuzz(rng_seed: int, steps: int) -> String:
	_build()
	seed(rng_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	for i: int in 3:
		crew.spawn("haulbug", i % 2, HOME, HOME, "D%d" % i)
	var made := 0
	var lumi := 0
	var log: Array[String] = []
	var to_station := {}
	for k: int in steps:
		var op: String = OPS[rng.randi() % OPS.size()]
		var u: Dictionary = crew.units[rng.randi() % crew.units.size()]
		match op:
			"bale":
				for j: int in 1 + rng.randi() % 5:
					var d := _point(rng.randf_range(-200.0, 200.0), rng.randf_range(-150.0, 150.0))
					crew._bale_seq += 1
					crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": crew.grid.cell_at(d), "value": 10.0, "units": 10.0, "claimed": ""})
					made += 1
			"lumi_takes":  # SphereBales tells the crew the moment Lumi lifts a bale
				if not crew.bales.is_empty():
					var b: Dictionary = crew.bales[rng.randi() % crew.bales.size()]
					op += " %d(%s)" % [int(b["id"]), b["claimed"]]
					met["lumi_took_reserved" if str(b["claimed"]) != "" else "lumi_took_free"] += 1
					for o: Dictionary in crew.units:
						if int(o["bale"]) == int(b["id"]) and not (o["carry"] as Array).is_empty():
							met["cancelled_with_cargo"] += 1
					crew.bale_taken(b)
					lumi += 1
			"run":
				var span := rng.randf_range(0.5, 25.0)
				while span > 0.0:
					crew.run_far(0.5, 0.5)
					span -= 0.5
					for o: Dictionary in crew.units:
						var who := str(o["name"])
						var aboard := (o["carry"] as Array).size()
						if aboard == 0:
							to_station.erase(who)
						elif str(o["mode"]) == "to_depot" and str(o.get("drop", "")) == "outpost":
							to_station[who] = aboard
						elif str(o["mode"]) == "to_depot" and to_station.has(who) and aboard >= int(to_station[who]):
							met["diverted_from_station"] += 1  # same load, now bound for another scale
							to_station.erase(who)
			"station_busy":
				station.busy = true
			"station_free":
				station.busy = false
			"station_gone":  # Lumi left the yard: its stations are not loaded
				yard.outposts = null
			"station_back":
				yard.outposts = posts
			"transfer":  # CrewRide moves a worker to another base, never the last of its job
				if crew.hub_robots(HOME).size() < 2 or int(u["hub"]) != HOME:
					log.append("transfer refused")
					continue
				op += " " + str(u["name"])
				met["transfer_with_target"] += int(int(u["bale"]) >= 0)
				met["transfer_with_cargo"] += int(not (u["carry"] as Array).is_empty())
				crew.transfer(u, second)
			"transfer_back":
				op += " " + str(u["name"])
				crew.transfer(u, HOME)
			"greet":
				op += " " + str(u["name"])
				met["greet_with_target"] += int(int(u["bale"]) >= 0)
				crew.greet(u)
			"reload":
				for o: Dictionary in crew.units:
					met["reload_with_target"] += int(int(o["bale"]) >= 0)
					met["reload_with_cargo"] += int(not (o["carry"] as Array).is_empty())
				crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
			"skip":  # a failed route parks a hex for SKIP_S
				if not crew.bales.is_empty():
					crew._skip[int(crew.bales[rng.randi() % crew.bales.size()]["cell"])] = crew._t + SphereCrew.SKIP_S
			"bale_rolls":  # a bale pushed along the street after dispatch
				if not crew.bales.is_empty():
					var b: Dictionary = crew.bales[rng.randi() % crew.bales.size()]
					var d := _point(rng.randf_range(-200.0, 200.0), rng.randf_range(-150.0, 150.0))
					met["rolled_reserved"] += int(str(b["claimed"]) != "")
					b["dir"] = d
					b["cell"] = crew.grid.cell_at(d)
		if inject_leak and k == steps / 2:
			for o: Dictionary in crew.units:
				if int(o["bale"]) >= 0:
					o["bale"] = -1
					o["mode"] = "idle"
					op += " +leak"
					break
		log.append(op)
		var wrong := _book()
		if wrong != "":
			return "seed %d step %d: %s | %s" % [rng_seed, k, wrong, ", ".join(log)]
		if crew.bales.size() + _aboard() + _hauled() + lumi != made:
			return "seed %d step %d: %d made, %d waiting + %d aboard + %d sold + %d Lumi's | %s" % [rng_seed, k, made,
				crew.bales.size(), _aboard(), _hauled(), lumi, ", ".join(log)]
	# The disturbances stop (station as it was left). Everything still out there gets sold.
	var t := 0.0
	while t < 1500.0 and (not crew.bales.is_empty() or _aboard() > 0):
		crew.run_far(5.0, 0.5)
		t += 5.0
		var wrong := _book()
		if wrong != "":
			return "seed %d settling at %.0f s: %s | %s" % [rng_seed, t, wrong, ", ".join(log)]
	if not crew.bales.is_empty() or _aboard() > 0:
		var stuck: Array[String] = []
		for u: Dictionary in crew.units:
			stuck.append("%s hub %s %s '%s' aboard %d target %d" % [u["name"], "home" if int(u["hub"]) == HOME else "second", u["mode"], u["idle"], (u["carry"] as Array).size(), int(u["bale"])])
		var waiting: Array[String] = []
		for b: Dictionary in crew.bales:
			waiting.append("%d(%s, haul %s, skip %.0f)" % [int(b["id"]), b["claimed"], crew.can_haul(HOME, int(b["cell"])), float(crew._skip.get(int(b["cell"]), 0.0)) - crew._t])
		return "seed %d: after 1500 s %d bales wait, %d aboard | %s | %s | %s" % [rng_seed, crew.bales.size(), _aboard(), "; ".join(stuck), ", ".join(waiting), ", ".join(log)]
	if _hauled() + lumi != made:
		return "seed %d: %d made, %d sold + %d Lumi's" % [rng_seed, made, _hauled(), lumi]
	var paid := GameState.get_currency("cubes").to_float()
	if paid <= 0.0 and _hauled() > 0:
		return "seed %d: %d bales sold for nothing" % [rng_seed, _hauled()]
	met["bales"] += made
	met["sold"] += _hauled()
	crew.queue_free()
	yard.queue_free()
	return ""


func test_fuzzed_cancellations_and_diversions_never_lose_a_reserved_bale() -> void:
	var n := 150
	if OS.get_environment("F049_SEEDS") != "":
		n = int(OS.get_environment("F049_SEEDS"))
	var failures: Array[String] = []
	for s: int in n:
		var wrong := _fuzz(9001 + 13 * s, 70)
		if wrong != "":
			failures.append(wrong)
			if failures.size() >= 5:
				break
	for f: String in failures:
		gut.p("[f049] " + f)
	gut.p("[f049] %d seeds x 70 steps met: %s" % [n, met])
	for key: String in met:
		assert_gt(int(met[key]), 0, "the fuzz never met '%s'" % key)
	assert_eq(failures.size(), 0, "%d of %d seeds broke the reservation book or left bales behind" % [failures.size(), n])


func test_the_book_check_catches_a_forgotten_reservation() -> void:
	# The same fuzz with one planted fault: a driver forgets its target without releasing it.
	inject_leak = true
	var caught := 0
	var planted := 0
	for s: int in 12:
		var wrong := _fuzz(9001 + 13 * s, 70)
		if "+leak" in wrong or "reserved for" in wrong:
			planted += 1
		if wrong != "":
			caught += 1
		if crew != null and is_instance_valid(crew) and not crew.is_queued_for_deletion():
			crew.queue_free()
			yard.queue_free()
	inject_leak = false
	assert_gt(planted, 3, "the fault was planted in several seeds")
	assert_eq(caught, planted, "and every planted fault was reported")


func test_a_driver_bound_for_a_station_that_stops_working_sells_the_same_load_at_home(how: String = use_parameters(["busy", "unloaded", "levelled_down"])) -> void:
	_build()
	var u := crew.spawn("haulbug", 0, crew.grid.cell_at(_point(150.0)), HOME, "Solo", "", _point(150.0))
	for i: int in 3:
		var d := _point(152.0 + i, 1.0)
		crew._bale_seq += 1
		crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": crew.grid.cell_at(d), "value": 10.0, "units": 10.0, "claimed": ""})
	# A fourth bale on the far side of the station: reserved, then the driver is turned.
	var late := _point(60.0, 2.0)
	for k: int in 200:
		crew.run_far(0.5, 0.5)
		if str(u["mode"]) == "to_depot":
			break
	assert_eq(str(u["mode"]), "to_depot")
	assert_eq(str(u["drop"]), "outpost", "the weigh station is the nearer scale")
	assert_eq((u["carry"] as Array).size(), 3)
	match how:
		"busy":
			station.busy = true
		"unloaded":
			yard.outposts = null
		"levelled_down":
			station.level = 0
	crew._bale_seq += 1
	crew.bales.append({"id": crew._bale_seq, "dir": late, "cell": crew.grid.cell_at(late), "value": 10.0, "units": 10.0, "claimed": ""})
	crew.run_far(400.0, 0.5)
	assert_eq(_book(), "")
	assert_true(crew.bales.is_empty(), "nothing left reserved or waiting")
	assert_eq((u["carry"] as Array).size(), 0)
	assert_eq(int(u["log"]["hauled"]), 4)
	assert_eq(station.scale_depot.cashed, 0, "the sleeping station took nothing")
	assert_eq(yard.depot.cashed, 4)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 40.0 * Hub.trade_mult(), 0.001, "each bale paid once, at the home scale")
