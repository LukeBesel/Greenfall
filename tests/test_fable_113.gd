extends GutTest
## F113 · A Skimmer at work (and pressing its load) while Lumi walks away and its coast streams
## out, then back in. Real Verdance ground (seed 4471), real SphereCrew, real SphereField with the
## river's floating pieces, visible SphereBots stepped at 30 fps. Records only: no cube view.

var globe: OrbitPlanet
var town: Bellford
var crew: SphereCrew
var home: int
var river: PackedInt32Array  # water cells in the home region, nearest first
var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


func before_all() -> void:
	globe = OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(4471, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	home = p.hubs[0]
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, 5)
	var geo := BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	globe.terrain = SphereTerrain.new(globe.grid, 4471)
	globe.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	globe.surface = SphereSurface.new(globe.grid.radius_m)
	globe.surface.height_fn = globe.terrain.height
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.cells.state = p.state.duplicate()
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = geo
	town._split_banks()
	town.bridge = BellfordBridge.new()
	add_child(town.bridge)
	town.bridge.setup(globe, geo, true)


func after_all() -> void:
	town.bridge.free()
	town.so.free()
	town.free()
	globe.free()


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_money = GameState.currencies
	_income = GameState._income_log
	_active = SphereCrew.active
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	globe.cells.junk.fill(0.0)
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	crew.hub_cell = home
	crew.depot_cell = home
	crew.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	crew.set_banks(5, town)
	river = PackedInt32Array()
	for c: int in globe.grid.cells_within(globe.grid.centers[home], crew.region_m() - 1.0, home):
		if globe.cells.state[c] == 5:
			river.append(c)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money
	GameState._income_log = _income
	SphereCrew.active = _active



const DT := 1.0 / 30.0
const SwitchSettle := preload("res://systems/fable/f113/switch_settle.gd")


class SettledCrew extends SphereCrew:
	## The proposed diff, applied in a subclass so the real crew code runs around it.
	func _work_pieces(u: Dictionary, c: int, dt: float) -> void:
		var owed := SwitchSettle.owed_units(self, c)
		if owed > 0.0:
			u["hopper"] = float(u["hopper"]) + owed
			u["log"]["junk"] = float(u["log"]["junk"]) + owed
		super(u, c, dt)


var field: SphereField
var lumi: Node3D
var patch: PackedInt32Array
var near_at: Vector3
var far_at: Vector3


func _stage(n_cells: int, boats: int) -> Array:
	seed(113)
	patch = PackedInt32Array([river[0]])
	var i := 0
	while patch.size() < n_cells and i < patch.size():
		for k: int in globe.grid.neighbors(patch[i]):
			if patch.size() < n_cells and globe.cells.state[k] == 5 and not patch.has(k):
				patch.append(k)
		i += 1
	for c: int in patch:
		globe.cells.set_junk(c, 1.0)
	field = SphereField.new(globe.grid, globe.terrain, globe.cells, 4471)
	crew.field = field
	for c: int in patch:
		field.materialize(c)
	lumi = Node3D.new()
	add_child_autofree(lumi)
	near_at = globe.surface.ground(globe.grid.centers[river[0]])
	var far_cell := home
	for c: int in globe.grid.cells_around(home, 45):
		if globe.grid.distance_m(c, river[0]) > 600.0:
			far_cell = c
			break
	far_at = globe.surface.ground(globe.grid.centers[far_cell])
	lumi.global_position = near_at
	crew.focus = lumi
	var out: Array = []
	for b: int in boats:
		out.append(crew.spawn("skimmer", 0, river[0], home))
	return out


func _left_units() -> float:
	var sum := 0.0
	for c: int in patch:
		sum += crew.junk_left(c) * crew.units_per(c)
	return sum


func _held(boats: Array) -> float:
	var sum := 0.0
	for u: Dictionary in boats:
		sum += float(u["hopper"])
	for b: Dictionary in crew.bales:
		sum += float(b["units"])
	return sum


## Plays until the patch is clean. `away` is a list of [leave_s, back_s] windows, or a Callable
## that says each tick whether Lumi is away. Returns the audit.
func _replay(boats: Array, away: Variant, limit_s: float = 1500.0) -> Dictionary:
	var start := _left_units()
	var r := {"start": start, "worst_gap": 0.0, "min_gap": 0.0, "created": 0, "lost_cargo": 0, "double_job": 0, "bad_claim": 0,
		"bad_bale": 0, "demotes": 0, "promotes": 0, "done": -1.0, "drops": [], "trans_loss": 0}
	var t := 0.0
	var was_near: Array = []
	var hop: Array = []
	for u: Dictionary in boats:
		was_near.append(u["bot"] != null)
		hop.append(float(u["hopper"]))
	var n_bales := crew.bales.size()
	while t < limit_s:
		var gone := false
		if away is Callable:
			gone = bool((away as Callable).call(t, boats))
		else:
			for w: Array in away:
				if t >= float(w[0]) and t < float(w[1]):
					gone = true
		lumi.global_position = far_at if gone else near_at
		for u: Dictionary in boats:
			if u["bot"] != null:
				(u["bot"] as SphereBot).set_process(false)
				(u["bot"] as SphereBot).step(DT)
		crew.tick(DT)
		t += DT
		# Units: nothing may appear from nowhere, and only the 5% write-off may vanish.
		var gap := start - _left_units() - _held(boats)
		r["min_gap"] = minf(float(r["min_gap"]), gap)
		r["worst_gap"] = maxf(float(r["worst_gap"]), gap)
		if gap < -0.05:
			r["created"] = int(r["created"]) + 1
		# Cargo: a hopper only empties into a new bale of the same size.
		var new_bales := crew.bales.size() - n_bales
		var emptied := 0
		for i: int in boats.size():
			var u: Dictionary = boats[i]
			var h := float(u["hopper"])
			var near: bool = u["bot"] != null
			if near != bool(was_near[i]):
				r["promotes" if near else "demotes"] = int(r["promotes" if near else "demotes"]) + 1
				if h < float(hop[i]) - 0.001 and new_bales == 0:
					r["trans_loss"] = int(r["trans_loss"]) + 1
			if h < float(hop[i]) - 0.001:
				emptied += 1
				(r["drops"] as Array).append(t)
			hop[i] = h
			was_near[i] = near
		if emptied != new_bales:
			r["lost_cargo"] = int(r["lost_cargo"]) + 1
		n_bales = crew.bales.size()
		# Pickups: one boat per hex, and the claim names that boat.
		var jobs := {}
		for u: Dictionary in boats:
			var j := int(u["job"])
			if j < 0:
				continue
			if jobs.has(j):
				r["double_job"] = int(r["double_job"]) + 1
			jobs[j] = true
			if str(crew._claimed.get(j, "")) != str(u["name"]):
				r["bad_claim"] = int(r["bad_claim"]) + 1
		if _left_units() <= 0.0:
			var busy := false
			for u: Dictionary in boats:
				busy = busy or float(u["hopper"]) > 0.0
			if not busy:
				r["done"] = t
				break
	for b: Dictionary in crew.bales:
		if globe.cells.state[int(b["cell"])] == 5 or not crew.can_haul(home, int(b["cell"])):
			r["bad_bale"] = int(r["bad_bale"]) + 1
	var alive := 0
	for c: int in patch:
		for pid: int in field.pieces_in(c):
			alive += int(field.piece_alive[pid])
	r["ghost_pieces"] = alive
	r["baled"] = _held(boats)
	r["bales"] = crew.bales.size()
	r["claims_left"] = crew._claimed.size()
	return r


func _check(r: Dictionary, label: String) -> void:
	# MEASURED: a hex finished from afar while its pieces are still laid out writes off up to a
	# tenth of its units (the pieces run "a piece ahead" of the account and flip the hex clean at
	# 95% removed); beside Lumi it is 3.5%. See docs/fable/F113.md.
	var allowed := float(patch.size()) * crew.units_per(patch[0]) * 0.10 + 0.05
	assert_gt(float(r["done"]), 0.0, "%s: the patch came clean" % label)
	assert_eq(int(r["created"]), 0, "%s: no units appear from nowhere" % label)
	assert_lte(float(r["worst_gap"]), allowed, "%s: at most a tenth is written off (%.2f of %.2f)" % [label, float(r["worst_gap"]), allowed])
	assert_eq(int(r["lost_cargo"]), 0, "%s: every emptied hopper is one new load" % label)
	assert_eq(int(r["trans_loss"]), 0, "%s: no cargo lost on the switch itself" % label)
	assert_eq(int(r["double_job"]), 0, "%s: one boat per hex" % label)
	assert_eq(int(r["bad_claim"]), 0, "%s: the claim names the boat working it" % label)
	assert_eq(int(r["bad_bale"]), 0, "%s: every load is dry and reachable" % label)
	assert_eq(int(r["ghost_pieces"]), 0, "%s: no floating piece is left on a clean hex" % label)
	assert_eq(int(r["claims_left"]), 0, "%s: no claim outlives the work" % label)


func _line(label: String, r: Dictionary) -> void:
	print("[f113] %-26s done %6.1f s | loads %2d holding %6.2f of %6.2f | gap max %.3f min %.3f | switches out %d in %d | ghosts %d" % [
		label, float(r["done"]), int(r["bales"]), float(r["baled"]), float(r["start"]), float(r["worst_gap"]), float(r["min_gap"]), int(r["demotes"]), int(r["promotes"]), int(r["ghost_pieces"])])


func _fresh(settled: bool = false) -> void:
	globe.cells.junk.fill(0.0)
	for u: Dictionary in crew.units.duplicate():
		if u["bot"] != null:
			(u["bot"] as SphereBot).queue_free()
	crew.queue_free()
	before_each()
	if settled:
		var c2 := SettledCrew.new()
		c2.visuals = false
		add_child_autofree(c2)
		c2.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
		c2.hub_cell = home
		c2.depot_cell = home
		c2.hubs = crew.hubs
		c2.set_banks(5, town)
		crew.queue_free()
		crew = c2


func test_baseline_near_and_far_agree() -> void:
	var boats := _stage(5, 2)
	var near := _replay(boats, [])
	_line("always beside Lumi", near)
	_check(near, "near")
	_fresh()
	boats = _stage(5, 2)
	var far := _replay(boats, [[0.0, 1.0e9]])
	_line("Lumi never there", far)
	_check(far, "far")
	assert_almost_eq(float(far["baled"]), float(near["baled"]), float(near["start"]) * 0.07, "the same cargo either way, within the write-off")


## Lumi leaves at every 7 s through the first three minutes, for 45 s each time.
func test_leave_at_any_moment() -> void:
	var base := 0.0
	for k: int in 26:
		var leave := 2.0 + 7.0 * float(k)
		var boats := _stage(5, 2)
		var r := _replay(boats, [[leave, leave + 45.0]])
		if k % 5 == 0:
			_line("leave at %.0f s for 45 s" % leave, r)
		_check(r, "leave %.0f" % leave)
		if k == 0:
			base = float(r["baled"])
		assert_almost_eq(float(r["baled"]), base, float(r["start"]) * 0.07, "leave %.0f: the same cargo" % leave)
		_fresh()


## The coast streams out on the tick a boat presses its load, one tick before, one after, and
## streams back in on the next press.
func test_leave_on_the_tick_a_load_is_pressed() -> void:
	var boats := _stage(5, 2)
	var plain := _replay(boats, [])
	var drops: Array = plain["drops"]
	assert_gt(drops.size(), 1, "the patch fills more than one load")
	_fresh()
	for shift: float in [-2.0 * DT, -DT, 0.0, DT]:
		boats = _stage(5, 2)
		var leave := float(drops[0]) + shift
		var back := float(drops[1]) + shift if drops.size() > 1 else leave + 30.0
		var r := _replay(boats, [[leave, back]])
		_line("leave %+.0f ticks from press" % (shift / DT), r)
		_check(r, "press %+.3f" % shift)
		assert_almost_eq(float(r["baled"]), float(plain["baled"]), float(plain["start"]) * 0.07, "the same cargo")
		_fresh()


## Lumi paces at the edge of the stream range: out and in every 3 s for the whole job. Then the
## same with one return in the middle of a hex, and both again with the settle diff.
func test_flicker_at_the_stream_edge() -> void:
	var flick := func(t: float, _b: Array) -> bool: return int(t / 3.0) % 2 == 1
	var boats := _stage(5, 2)
	var plain := _replay(boats, [])
	_fresh()
	boats = _stage(5, 2)
	var r := _replay(boats, flick)
	_line("out and in every 3 s", r)
	assert_gt(int(r["demotes"]), 20, "the boats really did switch")
	assert_eq(int(r["created"]), 0)
	assert_eq(int(r["lost_cargo"]), 0, "hoppers and loads still agree")
	assert_eq(int(r["double_job"]) + int(r["bad_claim"]) + int(r["ghost_pieces"]) + int(r["claims_left"]), 0, "ownership holds")
	var lost := float(plain["baled"]) - float(r["baled"])
	assert_gt(lost, float(plain["start"]) * 0.10, "REPRODUCED: every return mid-hex drops the account; %.1f of %.1f units never reach a hopper" % [lost, float(plain["start"])])
	_fresh(true)
	boats = _stage(5, 2)
	var fixed := _replay(boats, flick)
	_line("same, account settled", fixed)
	var lost2 := float(plain["baled"]) - float(fixed["baled"])
	print("[f113] flicker: shipped loses %.2f units (%.1f%%) against staying beside Lumi; settled loses %.2f (%.1f%%)" % [lost, lost / float(plain["start"]) * 100.0, lost2, lost2 / float(plain["start"]) * 100.0])
	assert_lt(lost2, lost * 0.5, "settling the account on the switch keeps most of it")
	assert_eq(int(fixed["created"]), 0, "and creates nothing")
	_fresh(true)
	boats = _stage(5, 2)
	var calm := _replay(boats, [])
	assert_almost_eq(float(calm["baled"]), float(plain["baled"]), 0.001, "no switch, no change")
