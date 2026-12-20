extends RefCounted
## [O045] Skimmers at several coastal bases, each with one or more Bays.
##
## The real seeded Verdance planet (seed 4471: its own lakes, rivers and sea) with a crew whose
## hubs are a cluster of neighbouring bases 500-900 m apart, every yard awake (rings 16, the
## survey size), so neighbouring regions overlap. All land in reach is clean; all water carries
## junk. Each base gets 1-3 Skimmers released from Bays a ring or two from the base centre, and
## one Haul Bug. Far records, 0.5 s steps.
##
## Independent ledger (not the crew's bookkeeping):
##   for every Skimmer pick
##     own_m     distance from the robot's own base to the water it took;
##     foreign   another base is nearer to that water than its own;
##     excess_m  own_m minus the nearest free dirty water to its own base it could take (in its
##               region, reachable by its own route): how much farther than "the water closest
##               to its base" (Lucas, 15 Dec: a Skimmer serves the water closest to the base it
##               spawned at; far ponds do not come first);
##   for every load a Skimmer drops
##     wet       the bale lies on a water hex;
##     own_haul  its own base's Haul Bugs may take it (can_haul);
##     any_haul  some base's Haul Bugs may take it;
##     jump_m    distance from the boat to where the bale appears (it is placed, not carried);
##     road      a land route from its base's scale to the bale exists;
##   at the end: bales still on the ground, and how many no base can collect.

const Fixture := preload("res://tools/opus/o045/bank_fixture.gd")
const STEP := 0.5

const CLUSTERS := [[20, 25, 12], [2, 32, 11], [1, 9], [5, 21], [15, 32, 37], [26, 8, 3], [14, 4], [22, 2]]


class LedgerCrew extends SphereCrew:
	var picks: Array = []
	var drops: Array = []

	func claim_dirty(from: int, hub: int, p_rings: int = -1, role: String = "clean", who: String = "", use_zone: bool = true) -> int:
		var r := super(from, hub, p_rings, role, who, use_zone)
		if role == "skim" and who != "":
			picks.append([who, from, hub, r])
		return r

	func _drop_bale(u: Dictionary) -> void:
		var n := bales.size()
		var at: Vector3 = unit_dir(u)
		super(u)
		if bales.size() > n and str(u["role"]) == "skim":
			drops.append([str(u["name"]), int(u["hub"]), at, bales[-1]])


class FixedLedgerCrew extends O045Crew:
	var picks: Array = []
	var drops: Array = []

	func claim_dirty(from: int, hub: int, p_rings: int = -1, role: String = "clean", who: String = "", use_zone: bool = true) -> int:
		var r := super(from, hub, p_rings, role, who, use_zone)
		if role == "skim" and who != "":
			picks.append([who, from, hub, r])
		return r

	func _drop_bale(u: Dictionary) -> void:
		var n := bales.size()
		var at: Vector3 = unit_dir(u)
		super(u)
		if bales.size() > n and str(u["role"]) == "skim":
			drops.append([str(u["name"]), int(u["hub"]), at, bales[-1]])


var fx: Fixture
var crew: SphereCrew
var rng := RandomNumberGenerator.new()
var hubs: Array[int] = []
var t := 0.0
var _flags_before: Dictionary
var region: Dictionary = {}  # hub -> {cell: true} the cells its search may visit

var picks_n := 0
var foreign_n := 0
var foreign_with_own := 0  # foreign while free water nearer its own base was there
var excess: Array[float] = []
var far_first := 0  # excess over 100 m
var drops_n := 0
var wet_n := 0
var not_own_n := 0
var stranded_n := 0
var no_road_n := 0
var jumps: Array[float] = []
var over_shore: Array[float] = []  # jump minus the distance to the nearest valid shore
var first_excess: Array[float] = []  # the first pick of each Skimmer, from its Bay
var _seen_who: Dictionary = {}
var robot_extra: Array[float] = []  # metres from the boat to its pick minus to the nearest free water
var log_lines: Array[String] = []
var cleaned_water := 0
var near_water: Array[int] = []  # water within 150 m of any base
var near_clean_t := -1.0
var near_left_30 := -1
var hauled := 0.0


func build(parent: Node, run_seed: int, fixed: bool = false) -> void:
	rng.seed = run_seed
	seed(run_seed)
	_flags_before = GameState.flags
	GameState.flags = {}
	fx = Fixture.new()
	fx.build(parent)
	var all: Array = Array(fx.globe.planet.hubs)
	for i: int in CLUSTERS[(run_seed - 1) % CLUSTERS.size()]:
		hubs.append(int(all[i]))
	crew = FixedLedgerCrew.new() if fixed else LedgerCrew.new()
	crew.visuals = false
	parent.add_child(crew)
	crew.setup(fx.globe.grid, fx.globe.cells, null, fx.globe.surface, SphereSwarm.new(fx.globe.surface))
	crew.hub_cell = hubs[0]
	crew.depot_cell = hubs[0]
	crew.hubs = PackedInt32Array(hubs)
	crew.rings = 16
	crew.set_process(false)
	var g := crew.grid
	var lim := crew.region_m()
	for h: int in hubs:
		var r := {}
		for c: int in g.cells_around(h, 20):
			if g.distance_m(c, h) < lim:
				r[c] = true
		region[h] = r
		for c: int in g.cells_around(h, 40):
			if crew.cells.state[c] != 5:
				crew.cells.set_junk(c, 0.0)
	for h: int in hubs:
		for c: int in region[h]:
			if crew.cells.state[c] == 5 and g.distance_m(c, h) < 150.0 and crew.water_dirty(c):
				near_water.append(c)
	crew.cell_cleaned.connect(func(c: int) -> void:
		if crew.cells.state[c] == 5:
			cleaned_water += 1)
	for h: int in hubs:
		var bays := rng.randi_range(1, 2)
		for b: int in bays:
			var bay := _bay_cell(h)
			for k: int in rng.randi_range(1, 2):
				crew.spawn("skimmer", rng.randi_range(0, 2), bay, h, "", "skim")
		crew.spawn("haulbug", rng.randi_range(0, 2), h, h)


## A dry cell one or two rings from the base centre, like a Bot Bay's spot.
func _bay_cell(h: int) -> int:
	var ring: Array[int] = []
	for c: int in crew.grid.cells_around(h, 2):
		if c != h and crew.cells.state[c] != 5:
			ring.append(c)
	return ring[rng.randi_range(0, ring.size() - 1)] if not ring.is_empty() else h


func finish() -> void:
	crew.free()
	fx.free_all()
	GameState.flags = _flags_before


func run(limit_s: float) -> void:
	while t < limit_s:
		var np := (crew.get("picks") as Array).size()
		var nd := (crew.get("drops") as Array).size()
		crew.tick(STEP)
		t += STEP
		if fmod(t, 10.0) < STEP:
			var left := near_water.filter(func(c: int) -> bool: return crew.water_dirty(c)).size()
			if near_clean_t < 0.0 and left == 0:
				near_clean_t = t
			if near_left_30 < 0 and t >= 1800.0:
				near_left_30 = left
		for i: int in range(np, (crew.get("picks") as Array).size()):
			_judge_pick((crew.get("picks") as Array)[i])
		for i: int in range(nd, (crew.get("drops") as Array).size()):
			_judge_drop((crew.get("drops") as Array)[i])


func _judge_pick(p: Array) -> void:
	var who: String = p[0]
	var hub: int = p[2]
	var pick: int = p[3]
	if pick < 0:
		return
	picks_n += 1
	var g := crew.grid
	var own := g.distance_m(pick, hub)
	var other := INF
	for h: int in hubs:
		if h != hub:
			other = minf(other, g.distance_m(pick, h))
	# The nearest free dirty water to its own base inside its region.
	var best := INF
	for c: int in region[hub]:
		if crew.water_dirty(c) and (not crew._claimed.has(c) or c == pick) and float(crew._skip.get(c, -1.0)) < crew._t:
			best = minf(best, g.distance_m(c, hub))
	var ex := own - best if best < INF else 0.0
	excess.append(ex)
	if not _seen_who.has(who):
		_seen_who[who] = true
		first_excess.append(ex)
	var fromd: Vector3 = g.centers[int(p[1])]
	var nr := INF
	for c2: int in region[hub]:
		if crew.water_dirty(c2) and (not crew._claimed.has(c2) or c2 == pick):
			nr = minf(nr, fromd.angle_to(g.centers[c2]) * crew.surface.radius)
	robot_extra.append(fromd.angle_to(g.centers[pick]) * crew.surface.radius - nr)
	if ex > 100.0:
		far_first += 1
	if other < own:
		foreign_n += 1
		if ex > 34.0:
			foreign_with_own += 1
	if (other < own or ex > 100.0) and log_lines.size() < 30:
		log_lines.append("%.0f %s hub %d pick %d own %.0f m other %.0f m nearest-own %.0f m" % [t, who, hub, pick, own, other, best])


func _judge_drop(d: Array) -> void:
	var name: String = d[0]
	var hub: int = d[1]
	var at: Vector3 = d[2]
	var bale: Dictionary = d[3]
	drops_n += 1
	var c := int(bale["cell"])
	var bd: Vector3 = bale.get("dir", crew.grid.centers[c])
	var jump := at.angle_to(bd) * crew.surface.radius
	jumps.append(jump)
	# The nearest dry cell its own Haul Bugs may reach, from the boat.
	var shore := INF
	var boat := crew.grid.cell_at(at)
	for k: int in crew.grid.cells_around(boat, 10):
		if crew.cells.state[k] != 5 and not crew._no_land_way(k) and crew.can_haul(hub, k):
			shore = minf(shore, at.angle_to(crew.grid.centers[k]) * crew.surface.radius)
	if shore < INF:
		over_shore.append(jump - shore)
	var wet := crew.cells.state[c] == 5
	var own_ok := crew.can_haul(hub, c)
	var any_ok := own_ok
	for h: int in hubs:
		any_ok = any_ok or crew.can_haul(h, c)
	var road := not crew.route(crew.depot_of(hub), c, "haul").is_empty()
	if wet:
		wet_n += 1
	if not own_ok:
		not_own_n += 1
	if not any_ok:
		stranded_n += 1
	if not road:
		no_road_n += 1
	if (wet or not any_ok or not road or jump > 60.0) and log_lines.size() < 60:
		log_lines.append("%.0f drop %s hub %d boat cell %d bale cell %d jump %.0f m wet %s own %s any %s road %s" % [t, name, hub,
			crew.grid.cell_at(at), c, jump, str(wet), str(own_ok), str(any_ok), str(road)])


func row() -> Dictionary:
	var left := 0
	var left_stranded := 0
	for b: Dictionary in crew.bales:
		left += 1
		var ok := false
		for h: int in hubs:
			ok = ok or crew.can_haul(h, int(b["cell"]))
		if not ok:
			left_stranded += 1
	var ex := excess.duplicate()
	ex.sort()
	var jm := jumps.duplicate()
	jm.sort()
	var os := over_shore.duplicate()
	os.sort()
	var fe := first_excess.duplicate()
	fe.sort()
	var re := robot_extra.duplicate()
	re.sort()
	var q := func(a: Array, p: float) -> float: return float(a[mini(a.size() - 1, int(p * a.size()))]) if not a.is_empty() else -1.0
	var skim := 0
	for u: Dictionary in crew.units:
		if str(u["role"]) == "skim":
			skim += 1
	return {"hubs": hubs, "skimmers": skim, "picks": picks_n, "foreign": foreign_n, "foreign_with_own": foreign_with_own,
		"far_first": far_first, "excess_med": q.call(ex, 0.5), "excess_p90": q.call(ex, 0.9), "excess_max": q.call(ex, 1.0),
		"drops": drops_n, "wet": wet_n, "not_own": not_own_n, "stranded": stranded_n, "no_road": no_road_n,
		"over_shore_med": q.call(os, 0.5), "over_shore_p90": q.call(os, 0.9), "over_shore_max": q.call(os, 1.0),
		"first_excess_med": q.call(fe, 0.5), "first_excess_max": q.call(fe, 1.0), "robot_extra_p90": q.call(re, 0.9), "robot_extra_max": q.call(re, 1.0),
		"jump_med": q.call(jm, 0.5), "jump_p90": q.call(jm, 0.9), "jump_max": q.call(jm, 1.0),
		"water_cleaned": cleaned_water, "bales_left": left, "left_stranded": left_stranded, "cashed": crew.cashed, "near_water": near_water.size(), "near_clean_t": near_clean_t, "near_left_30": near_left_30, "fixed": crew is O045Crew}
