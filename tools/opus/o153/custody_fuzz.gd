extends GutTest
## O153: loaded Haul Bugs whose scale goes away under them. Real SphereCrew far-tick haulers on the
## yard fixture of tests/test_haul_scale.gd (Codex; copied here, the two-yard globe of
## _second_yard): home yard HOME with its far-yard Depot and two weigh stations (Outposts hub 1),
## the landing yard on the far side with world.depot. Random events while bales are on forks:
##   busy      a station's scale is rebuilt (Outpost.busy, the 3.3 s upgrade animation)
##   level     a station is upgraded at once (_make_scale with a new level)
##   sleep     the hub frame sleeps (world.outposts = null) and wakes later
##   flip      the frame moves to the other hub (outposts.hub_index = 0) and back
##   gone      HOME's yard Depot is removed from FarYard (hypothetical demolition) and comes back
##   transfer  a hauler (loaded or not) is reassigned to the other hub (SphereCrew.transfer)
##   reload    crew.to_dict -> JSON -> from_dict
##   bales     new robot bales (real _drop_bale) and player bales (raw, as SphereBales.adopt)
## Ledger, every tick: bales made == bales lying + bales on forks + bales hauled (no bale lost or
## made twice); money moves only with a delivery and stays inside the price band of the scales
## standing; every hauled bale is counted by exactly one scale or by a pad-less sale (reported).
## Then everything comes back and the crew must clear every bale (no stranded cargo).
## Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o153/custody_fuzz.gd -gexit
## Env: O153_SEEDS (200), O153_EVENTS (weights "busy,level,sleep,flip,gone,transfer,reload,bales").

const HOME := 100
const MANUAL_RAW := 20.0
const STORM_S := 600.0
const SETTLE_S := 900.0
const STEP := 0.5

class Yard extends Node3D:
	var launching := false
	var hub := Hub.new()
	var depot := Depot.new()
	var outposts := Outposts.new()
	var orbit: SliceOrbit

var crew: SphereCrew
var yard: Yard
var stations: Array[Outpost] = []
var posts: Outposts
var far: FarYard
var local: Depot
var landing: int
var made := 0
var faults: Array[String] = []
var padless := 0
var t := 0.0
var _old: Array


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func _setup() -> void:
	GameState.world = {}
	GameState.flags = {}
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var surface := SphereSurface.new(grid.radius_m)
	JunkCube.planet_radius = grid.radius_m
	crew = SphereCrew.new()
	crew.visuals = false
	add_child(crew)
	crew.setup(grid, cells, null, surface)
	crew.bale_view = SphereBales.new()
	crew.bale_view.crew = crew
	crew.add_child(crew.bale_view)
	yard = Yard.new()
	add_child(yard)
	crew.world = yard
	yard.hub.visuals = false
	yard.add_child(yard.hub)
	yard.hub.level = 2
	yard.depot.bare = true
	yard.depot.world = yard
	yard.depot.value_bonus = 0.25
	yard.add_child(yard.depot)
	var origin := grid.centers[HOME]
	var road := SphereGrid.frame(origin).x
	yard.add_child(yard.outposts)
	posts = yard.outposts
	stations.clear()
	for k: int in 2:
		var st := Outpost.new()
		posts.add_child(st)
		posts.items.append(st)
		var dirv: Vector3 = road if k == 0 else SphereGrid.frame(origin).z
		st.global_position = surface.ground(SphereMath.advance(origin, dirv, (110.0 if k == 0 else 80.0) / grid.radius_m)[0])
		st.world = yard
		st.level = 1
		st._make_scale()
		stations.append(st)
	# _second_yard: HOME is the local far yard, the landing yard is on the other side.
	landing = grid.cell_at(-origin)
	crew.hub_cell = landing
	crew.depot_cell = landing
	crew.rings = SphereWork.REGION_RINGS
	crew.hubs = PackedInt32Array([landing, HOME])
	yard.depot.global_position = surface.ground(grid.centers[landing])
	posts.hub_index = 1
	yard.orbit = SliceOrbit.new()
	yard.add_child(yard.orbit)
	yard.orbit.sites = OrbitSites.new()
	yard.orbit.add_child(yard.orbit.sites)
	far = FarYard.attach(yard.orbit.sites)
	local = Depot.new()
	local.bare = true
	local.world = yard
	yard.add_child(local)
	local.global_position = surface.ground(SphereMath.advance(origin, road, 13.0 / grid.radius_m)[0])
	far._depots[1] = local


func _teardown() -> void:
	crew.free()
	yard.free()


func _near_cell(r: RandomNumberGenerator, hub: int) -> int:
	var g := crew.grid
	var o: Vector3 = g.centers[hub]
	var f := SphereGrid.frame(o)
	var dirv: Vector3 = (f.x * cos(r.randf() * TAU) + f.z * sin(r.randf() * TAU)).normalized()
	return g.cell_at(SphereMath.advance(o, dirv, r.randf_range(15.0, 190.0) / g.radius_m)[0])


func _robot_bale(r: RandomNumberGenerator, hub: int) -> void:
	var c := _near_cell(r, hub)
	var cleaner := crew.spawn("scoopie", 0, c, hub)
	cleaner.hopper = r.randf_range(4.0, 12.0)
	crew._drop_bale(cleaner)
	crew.units.erase(cleaner)
	made += 1


var _manual_id := 900000


func _manual_bale(r: RandomNumberGenerator, hub: int) -> void:
	var c := _near_cell(r, hub)
	_manual_id += 1
	crew.bales.append({"id": _manual_id, "dir": crew.grid.centers[c], "cell": c, "claimed": "",
		"raw": MANUAL_RAW, "value": MANUAL_RAW * yard.depot.sell_factor() / Hub.trade_mult()})
	made += 1


func _held() -> int:
	var n := crew.bales.size()
	for u: Dictionary in crew.units:
		n += (u["carry"] as Array).size()
	return n


func _hauled() -> int:
	var n := 0.0
	for u: Dictionary in crew.units:
		n += float(u["log"]["hauled"])
	return int(round(n))


func _scale_counts() -> int:
	var n := yard.depot.cashed + local.cashed
	for st: Outpost in stations:
		if st.scale_depot:
			n += st.scale_depot.cashed
	return n + _retired_counts


var _retired_counts := 0


func _factors() -> Array[float]:
	var fs: Array[float] = [Hub.trade_mult(), yard.depot.sell_factor(), local.sell_factor()]
	for st: Outpost in stations:
		if st.scale_depot:
			fs.append(st.scale_depot.sell_factor())
	return fs


func _fault(msg: String) -> void:
	if faults.size() < 8:
		faults.append("t=%.1f %s" % [t, msg])


## One seeded run. Returns a summary.
func one(seed_v: int, weights: Array) -> Dictionary:
	_setup()
	made = 0
	padless = 0
	_retired_counts = 0
	faults.clear()
	t = 0.0
	var r := RandomNumberGenerator.new()
	r.seed = seed_v * 7919 + 153
	var n_haul := r.randi_range(1, 3)
	for i: int in n_haul:
		crew.spawn("haulbug", r.randi_range(0, 2), _near_cell(r, HOME), HOME)
	if r.randi_range(0, 2) == 0:
		crew.spawn("haulbug", 0, _near_cell(r, landing), landing)
	for i: int in r.randi_range(3, 10):
		if r.randf() < 0.4:
			_manual_bale(r, HOME)
		else:
			_robot_bale(r, HOME)
	var kinds := ["busy", "level", "sleep", "flip", "gone", "transfer", "reload", "bales"]
	var total_w := 0.0
	for w: float in weights:
		total_w += w
	var busy_until := [0.0, 0.0]
	var asleep := false
	var flipped := false
	var gone := false
	var next_ev := r.randf_range(2.0, 25.0)
	var counts := {}
	var cash0 := crew.cashed
	var last_hauled := 0
	var last_cash := crew.cashed
	var stuck_s := {}
	var events_on_load := 0
	var settled := false
	var hires := 0
	while t < STORM_S + SETTLE_S:
		if t < STORM_S and t >= next_ev:
			next_ev = t + r.randf_range(2.0, 40.0)
			var pick := r.randf() * total_w
			var kind := ""
			for i: int in kinds.size():
				pick -= float(weights[i])
				if pick <= 0.0:
					kind = kinds[i]
					break
			if kind == "":
				kind = "bales"
			var loaded := false
			for u: Dictionary in crew.units:
				if not (u["carry"] as Array).is_empty():
					loaded = true
			if loaded:
				events_on_load += 1
			counts[kind] = int(counts.get(kind, 0)) + 1
			match kind:
				"busy":
					var k := r.randi_range(0, 1)
					stations[k].busy = true
					busy_until[k] = t + r.randf_range(1.0, 6.0)
				"level":
					var st: Outpost = stations[r.randi_range(0, 1)]
					st.level = clampi(st.level + (1 if r.randf() < 0.7 else -1), 1, 3)
					st._make_scale()
				"sleep":
					asleep = not asleep
					yard.outposts = null if asleep else posts
				"flip":
					flipped = not flipped
					posts.hub_index = 0 if flipped else 1
				"gone":
					gone = not gone
					if gone:
						far._depots.erase(1)
					else:
						far._depots[1] = local
				"transfer":
					var hs: Array[Dictionary] = []
					for u: Dictionary in crew.units:
						if u["role"] == "haul":
							hs.append(u)
					if not hs.is_empty():
						var u: Dictionary = hs[r.randi_range(0, hs.size() - 1)]
						crew.transfer(u, landing if int(u["hub"]) == HOME else HOME)
				"reload":
					crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
				"bales":
					for i: int in r.randi_range(1, 4):
						var hub: int = HOME if r.randf() < 0.8 else landing
						if r.randf() < 0.4:
							_manual_bale(r, hub)
						else:
							_robot_bale(r, hub)
		if t >= STORM_S and (asleep or flipped or gone):
			asleep = false
			flipped = false
			gone = false
			yard.outposts = posts
			posts.hub_index = 1
			far._depots[1] = local
		if t >= STORM_S and not settled:
			# Transfers can leave a hub with bales and no driver (the player moved them all):
			# not a custody fault. Give each such hub one new driver, as a player would hire.
			settled = true
			for hb: int in [HOME, landing]:
				var drivers := 0
				for u: Dictionary in crew.units:
					if u["role"] == "haul" and int(u["hub"]) == hb:
						drivers += 1
				var lying := 0
				for b: Dictionary in crew.bales:
					if crew.nearest_hub(crew.grid.centers[int(b["cell"])]) == hb:
						lying += 1
				if drivers == 0 and lying > 0:
					crew.spawn("haulbug", 0, _near_cell(r, hb), hb)
					hires += 1
		for k: int in 2:
			if stations[k].busy and t >= busy_until[k]:
				stations[k].busy = false
		var before_lv := {}
		crew.run_far(STEP, STEP)
		t += STEP
		# --- ledger ---
		var held := _held()
		var hauled := _hauled()
		if made != held + hauled:
			_fault("count: made %d != lying+forks %d + hauled %d" % [made, held, hauled])
		var dn := hauled - last_hauled
		var dc := crew.cashed - last_cash
		if dn < 0:
			_fault("hauled went down %d -> %d" % [last_hauled, hauled])
		if dc < -0.0001:
			_fault("money went down %.3f" % dc)
		if dn == 0 and dc > 0.0001:
			_fault("paid %.3f with no delivery" % dc)
		if dn > 0:
			var fs := _factors()
			var lo: float = fs.min() * 0.5
			var hi: float = MANUAL_RAW * fs.max() * 1.001
			for u: Dictionary in crew.units:
				pass
			if dc < float(dn) * lo * 0.01 or dc > float(dn) * hi:
				_fault("paid %.3f for %d bales (band %.3f..%.3f each)" % [dc, dn, lo * 0.01, hi])
		var counted := _scale_counts()
		padless = hauled - counted
		if padless < 0:
			_fault("scales counted %d bales but only %d hauled" % [counted, hauled])
		last_hauled = hauled
		last_cash = crew.cashed
		# A loaded hauler parked idle with every scale up after the storm = stranded cargo.
		if t > STORM_S:
			for u: Dictionary in crew.units:
				var key := str(u["name"])
				if not (u["carry"] as Array).is_empty() and str(u["mode"]) == "idle":
					stuck_s[key] = float(stuck_s.get(key, 0.0)) + STEP
				else:
					stuck_s[key] = 0.0
				if float(stuck_s[key]) > 120.0:
					_fault("%s idle with %d bales aboard for 120 s (%s)" % [key, (u["carry"] as Array).size(), str(u.get("idle", ""))])
					stuck_s[key] = -INF
	var left := _held()
	if left > 0:
		var where: Array[String] = []
		for u: Dictionary in crew.units:
			if not (u["carry"] as Array).is_empty():
				where.append("%s %s carry %d hub %d" % [u["name"], u["mode"], (u["carry"] as Array).size(), u["hub"]])
		for b: Dictionary in crew.bales:
			var hb := crew.nearest_hub(crew.grid.centers[int(b["cell"])])
			var drivers := 0
			for u: Dictionary in crew.units:
				if u["role"] == "haul" and int(u["hub"]) == hb:
					drivers += 1
			where.append("lying at hub %d (%d drivers there, can_pick %s)" % [hb, drivers, str(crew.can_pick_up_bale(hb, int(b["cell"])))])
		_fault("END %d bales never delivered (lying %d) %s" % [left, crew.bales.size(), " | ".join(where)])
	var cubes := GameState.get_currency("cubes").to_float()
	if absf(cubes - (crew.cashed - cash0)) > 0.01:
		_fault("wallet %.3f != crew sales %.3f" % [cubes, crew.cashed - cash0])
	var out := {"made": made, "hauled": _hauled(), "padless": padless, "faults": faults.duplicate(),
		"events_on_load": events_on_load, "hires": hires, "counts": counts, "cashed": crew.cashed}
	_teardown()
	return out


func before_all() -> void:
	_old = [GameState.flags, GameState.upgrades, GameState.stats, GameState.currencies,
		GameState._income_log, SphereCrew.active, JunkCube.planet_radius, GameState.world]


func after_all() -> void:
	GameState.flags = _old[0]
	GameState.upgrades = _old[1]
	GameState.stats = _old[2]
	GameState.currencies = _old[3]
	GameState._income_log = _old[4]
	SphereCrew.active = _old[5]
	JunkCube.planet_radius = _old[6]
	GameState.world = _old[7]


static func weights_from(s: String) -> Array:
	var out: Array = []
	for p: String in s.split(","):
		out.append(float(p))
	return out


func measure(seeds: int, weights: Array, report: bool) -> Dictionary:
	var tot := {"hires": 0, "runs": 0, "faulty": 0, "made": 0, "hauled": 0, "padless": 0, "events_on_load": 0, "lines": []}
	var counts := {}
	for s: int in range(1, seeds + 1):
		var o := one(s, weights)
		tot["runs"] += 1
		tot["made"] += int(o["made"])
		tot["hauled"] += int(o["hauled"])
		tot["padless"] += int(o["padless"])
		tot["events_on_load"] += int(o["events_on_load"])
		tot["hires"] += int(o["hires"])
		for k: String in o["counts"]:
			counts[k] = int(counts.get(k, 0)) + int(o["counts"][k])
		if not (o["faults"] as Array).is_empty():
			tot["faulty"] += 1
			if (tot["lines"] as Array).size() < 10:
				(tot["lines"] as Array).append("seed %d: %s" % [s, " | ".join((o["faults"] as Array).slice(0, 3))])
	tot["counts"] = counts
	if report:
		print("[o153] weights %s runs %d faulty %d bales %d hauled %d padless %d settle-hires %d events-while-loaded %d events %s" % [
			str(weights), tot["runs"], tot["faulty"], tot["made"], tot["hauled"], tot["padless"], tot["hires"], tot["events_on_load"], str(counts)])
		for line: String in tot["lines"]:
			print("[o153fault] " + line)
	return tot


func test_custody() -> void:
	measure(int(env("O153_SEEDS", "200")), weights_from(env("O153_EVENTS", "2,1,1,1,1,2,2,3")), true)
	pass_test("measured")
