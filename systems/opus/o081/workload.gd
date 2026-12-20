extends RefCounted
## O081. A matched collection workload for walking, the real hover-sled and a modelled
## sweeper. Every mode starts at the scale with the same loadout, on the same seeded field,
## with the same pilot. Only the vehicle differs.
##
## Real, per 60 Hz tick (reused from F016 lumi_probe and F017 sled_trade, both on
## fable/verdance-F016-96cf7d7):
##  - the motor: SphereMotor on a CharacterBody3D, tuned as Patch.apply_move_cfg (walk) and
##    HoverSled.mount (HoverSled.TIERS + RIDE_LIFT), on the field's own terrain heights;
##  - Patch._move's scoop pace rule: scoop_walk, scoop_work while _scoop_busy, scoop_crawl
##    while SphereField.find_scoop_target_sized sees a piece within SCOOP_NEAR_M (looked at
##    every 0.1 s), 3% slower per carried bale, no movement while the ram is down;
##  - Patch._handle_scoop's pulse clock (scoop_rate, lateness carry, Multi-Lock, the manual
##    Perfect band stop and perfect_window_s hold, _scoop_busy = timer + 0.2);
##  - SphereField.find_scoop_target_sized from Patch.scoop_origin, bite, remove_piece,
##    check_clean, cluster_extra; Compartment; Economy.evaluate_cube; Economy.hex_bonus;
##  - the press: Patch.CUBE_TIME, the bale leaves at 0.68 of it (Patch._handle_cubing);
##  - the scale: Depot.PAD_RADIUS and FEED_INTERVAL per carried bale;
##  - the sled's E rules (HoverSled._unhandled_input): E while riding always dismounts, E
##    within HoverSled.REACH of the parked sled always mounts (so a bale is picked up from
##    beyond REACH), dismount puts Lumi 1.6 m to the side.
##
## Modelled, not played: the pilot (a competent player, the same for every mode, see
## Sim._lane_cap), the bale's resting point (BALE_BACK_M behind Lumi at ejection), key
## reaction (REACT_S per E press, the press cue reaction of F016), and the whole sweeper
## (no sweeper exists on base 6762a034; see SWEEPER and docs/opus/O081.md).
##
## No currency is credited. GameState is reset to a fresh game for the run and restored.

const HOME := 100
const HZ := 60.0
const DT := 1.0 / 60.0
## Seconds from a cue (Perfect band, bale out, sled in reach) to the key press (F016's).
const REACT_S := 0.32
## Where a bale lies after the ram pushes it out: this far behind Lumi's centre at ejection
## (Patch: back_hatch_point.z 0.2 + 0.3 spawn offset, pushed back at 1.4 m/s). Assumption.
const BALE_BACK_M := 0.9
const DISMOUNT_SIDE_M := 1.6

## Modelled sweeper (absent on base). A ride-on cleaner: drives like sled tier 1, scoops while
## driving through a widened mouth (brushes), bales go into an onboard bin (no stop, no E).
const SWEEPER := {"tier": 1, "width_mult": 1.5, "bin": 4, "cap_mult": 1.0}

## F016's MID loadout (the cheapest-payback path after eleven purchases).
const MID := {"baler": 1, "carry_stack": 1, "compactor_pressure": 1, "compartment_size": 3, "lift_strength": 2,
	"multi_lock": 1, "scoop_speed": 2, "tread_speed": 2}

var grid: SphereGrid
var terrain: SphereTerrain
var surface: SphereSurface
var world_seed := 4471
var host: Node3D
var body: CharacterBody3D
var motor: SphereMotor
var _restore: Dictionary = {}
var _open := false


## level: SphereGrid level with 10 m hexes (5: r 460 m, F016's; 7: r 1840 m, Verdance's size).
func open(parent: Node, p_seed: int = 4471, level: int = 5) -> void:
	_restore = {
		"save": GameState.to_dict(), "profile": CradleMode.profile, "planet": PlanetCfg.current,
		"clock": GameState._clock, "accum": GameState._sim_accum,
		"income": GameState._income_log.duplicate(), "crew_sales": GameState._crew_sales.duplicate(),
	}
	PlanetCfg.current = "verdance"
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Research.reload()
	HoverSled.register_upgrade()
	world_seed = p_seed
	grid = SphereGrid.for_hex_size(level, 10.0)
	terrain = SphereTerrain.new(grid, world_seed)
	surface = SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	host = Node3D.new()
	parent.add_child(host)
	body = CharacterBody3D.new()
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	body.wall_min_slide_angle = 0.0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 1.2
	shape.shape = capsule
	body.add_child(shape)
	host.add_child(body)
	_open = true


func close() -> void:
	if not _open:
		return
	_open = false
	if host:
		host.queue_free()
	host = null
	CradleMode.profile = _restore["profile"]
	PlanetCfg.current = _restore["planet"]
	GameState.from_dict(_restore["save"])
	GameState._clock = _restore["clock"]
	GameState._sim_accum = _restore["accum"]
	GameState._income_log = _restore["income"]
	GameState._crew_sales = _restore["crew_sales"]
	Research.reload()


static func options(overrides: Dictionary = {}) -> Dictionary:
	var o := {
		## Metres from the scale to the first block.
		"haul_m": 60.0,
		"cells": 4,
		## Metres between the blocks of a route (0 = neighbouring blocks, the F016 pick).
		"gap_m": 0.0,
		## Share of each block's pieces left on the ground (1 = the field as generated). A thinned
		## block models a sparse late route; removed pieces are taken out before the run.
		"density": 1.0,
		"limit_s": 3600.0,
		## Hold the boost on travel legs (to a block, to the scale and back).
		"boost_travel": true,
		## Hold the boost while scooping as well (the motor allows it; F016 never did).
		"boost_scoop": false,
	}
	o.merge(overrides, true)
	return o


## Modes: walk, boost, boostall, sled1..3 (scoop while riding), sledhaul1..3 (scoop on foot, ride the hauls),
## sweeper (MODEL; sweeperm: the same with its bin no bigger than Lumi's carry stack). `levels` is the same map for every mode.
func run(mode: String, levels: Dictionary = MID, overrides: Dictionary = {}) -> Dictionary:
	var sim := Sim.new()
	sim.w = self
	sim.opt = options(overrides)
	sim.mode = mode
	# walk: no boost anywhere; boost: boost on travel legs; boostall: also while scooping.
	if mode == "walk":
		sim.opt["boost_travel"] = false
	elif mode == "boost" or mode == "boostall":
		sim.mode = "walk"
		sim.opt["boost_travel"] = true
		sim.opt["boost_scoop"] = mode == "boostall"
	var cells := SphereCells.new(grid.cell_count())
	cells.set_junk(HOME, 0.0)
	sim.field = SphereField.new(grid, terrain, cells, world_seed)
	sim.depot = surface.ground(sim.field.hex_center(HOME).normalized())
	sim.work = _pick_cells(sim.field, sim.opt)
	for c: int in sim.work:
		sim.field.materialize(c)
	_thin(sim.field, sim.work, float(sim.opt["density"]))
	sim.setup(levels)
	var r := sim.play()
	r["mode"] = mode
	r["cells"] = Array(sim.work)
	return r


func _usable(field: SphereField, c: int) -> bool:
	return c != HOME and field.hex_water[c] == 0 and field.hex_hub[c] == 0 and not field.locked.has(c)


## Blocks: the first is the land cell whose centre is nearest haul_m from the scale. With
## gap_m 0 the rest are its nearest neighbours (F016). With a gap each next block is the usable
## cell nearest gap_m beyond the previous one, walking away from the scale (a sparse route).
func _pick_cells(field: SphereField, opt: Dictionary) -> PackedInt32Array:
	var depot := field.hex_center(HOME)
	var want := float(opt["haul_m"])
	var anchor := -1
	var best := INF
	for c: int in grid.cell_count():
		if not _usable(field, c):
			continue
		var d := absf(field.hex_center(c).distance_to(depot) - want)
		if d < best - 0.001:
			best = d
			anchor = c
	var out := PackedInt32Array([anchor])
	var gap := float(opt["gap_m"])
	if gap <= 0.0:
		var ranked: Array = []
		var at := field.hex_center(anchor)
		for c: int in grid.cell_count():
			if c == anchor or not _usable(field, c):
				continue
			var d := field.hex_center(c).distance_to(at)
			if d < 60.0:
				ranked.append([d, c])
		ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
		for i: int in mini(int(opt["cells"]) - 1, ranked.size()):
			out.append(ranked[i][1])
		return out
	while out.size() < int(opt["cells"]):
		var last := field.hex_center(out[out.size() - 1])
		var pick := -1
		var score := INF
		for c: int in grid.cell_count():
			if not _usable(field, c) or out.has(c):
				continue
			var p := field.hex_center(c)
			if p.distance_to(depot) < last.distance_to(depot) - 1.0:
				continue
			var s := absf(p.distance_to(last) - gap)
			if s < score - 0.001:
				score = s
				pick = c
		if pick < 0:
			break
		out.append(pick)
	return out


## Deterministic thinning: keeps the first `keep` share of each block's pieces in a seeded order.
func _thin(field: SphereField, work: PackedInt32Array, keep: float) -> void:
	if keep >= 0.999:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed * 7919 + 17
	for c: int in work:
		for p: int in field.pieces_in(c):
			if field.piece_alive[p] == 1 and rng.randf() >= keep:
				field.remove_piece(p)
		field.hex_clean[c] = 0


class Sim:
	var w: RefCounted
	var opt: Dictionary
	var mode: String
	var field: SphereField
	var depot: Vector3
	var work: PackedInt32Array
	var m: SphereMotor
	var b: CharacterBody3D
	var surface: SphereSurface
	# loadout
	var cap: float
	var width: float
	var reach: float
	var locks: int
	var period: float
	var move_speed: float
	var stack: int
	var value_mult: float
	var lift: int
	var band: Array
	var window_s: float
	var walk_k: float
	var work_k: float
	var crawl_k: float
	var mv: Dictionary
	# vehicle
	var tier := 0          # sled tier of the vehicle (0 = none)
	var riding := false
	var scoop_on_ride := false   # sled / sweeper scoop while riding
	var haul_on_ride := false
	var sweeper := false
	var sled_at := Vector3.INF   # parked sled (INF = with Lumi or none)
	# patch state
	var chest := Compartment.new()
	var scoop_timer := 0.0
	var scoop_busy := 0.0
	var look := 0.0
	var near := false
	var cubing := 0.0
	var spawned := false
	var press_wait := -1.0
	var carried := 0
	var held := 0.0
	var bales_loose: Array[Vector3] = []
	var bale_vals: Array[float] = []
	var t := 0.0
	var r: Dictionary

	func setup(levels: Dictionary) -> void:
		var ww: Variant = w
		m = SphereMotor.new(ww.surface)
		m.flat_slide = true
		b = ww.body
		surface = ww.surface
		cap = Economy.stat("capacity", levels)
		width = Economy.stat("scoop_width", levels)
		reach = Economy.stat("scoop_reach", levels)
		locks = maxi(1, roundi(Economy.stat("pickup_count", levels)))
		period = 1.0 / maxf(Economy.stat("scoop_rate", levels), 0.5)
		move_speed = Economy.stat("move_speed", levels)
		stack = maxi(1, roundi(Economy.stat("carry_stack", levels)))
		value_mult = Economy.stat("cube_value_mult", levels)
		lift = clampi(roundi(Economy.stat("lift_class", levels)), Pace.SIZE_SMALL, Pace.SIZE_LARGE)
		band = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
		window_s = float(Economy.cube_rules.get("perfect_window_s", 0.74))
		mv = Economy.read_json("res://data/patch.json").get("move", {})
		walk_k = float(mv.get("scoop_walk", 0.55))
		work_k = float(mv.get("scoop_work", walk_k))
		crawl_k = float(mv.get("scoop_crawl", work_k))
		if mode.begins_with("sledhaul"):
			tier = int(mode.substr(8))
			haul_on_ride = true
		elif mode.begins_with("sled"):
			tier = int(mode.substr(4))
			scoop_on_ride = true
			haul_on_ride = true
		elif mode == "sweeper" or mode == "sweeperm":
			tier = int(SWEEPER["tier"])
			sweeper = true
			scoop_on_ride = true
			haul_on_ride = true
			width *= float(SWEEPER["width_mult"])
			cap *= float(SWEEPER["cap_mult"])
			if mode == "sweeper":
				stack = int(SWEEPER["bin"])  # sweeperm keeps Lumi's own carry stack as its bin
		r = {
			"pieces": 0, "bites": 0, "volume": 0.0, "sales": 0.0, "bonus": 0.0, "bales": 0, "perfect": 0,
			"hexes": 0, "trips": 0, "m_foot": 0.0, "m_ride": 0.0, "s_scoop": 0.0, "s_travel": 0.0,
			"s_press": 0.0, "s_bale": 0.0, "s_haul": 0.0, "mounts": 0, "dismounts": 0, "bale_stops": 0,
			"skipped": 0, "left_vol": 0.0, "timeout": false, "lane_miss": 0,
		}

	# --- vehicle state --------------------------------------------------------------------------

	func tune_walk() -> void:
		var fresh := SphereMotor.new(surface)
		for k: String in ["accel", "decel", "ease_rate", "ease_floor", "turn_rate", "turn_max", "boost_mult", "boost_ramp"]:
			m.set(k, float(mv.get(k, fresh.get(k))))
		m.speed_mult = 1.0
		m.ride_height = 0.0
		riding = false

	## HoverSled.mount's numbers (the sweeper model drives like a sled of its tier).
	func tune_ride() -> void:
		tune_walk()
		var k := HoverSled.tune(tier)
		m.speed_mult = float(k["speed_mult"])
		m.boost_mult = float(k["boost_mult"])
		m.accel = float(k["accel"])
		m.decel = float(k["decel"])
		m.turn_rate = float(k["turn"])
		m.ride_height = HoverSled.RIDE_LIFT
		riding = true

	func pos() -> Vector3:
		return b.global_position

	func up() -> Vector3:
		return surface.up_at(b.global_position)

	func fwd() -> Vector3:
		return -b.global_basis.z

	func scoop_origin() -> Vector3:
		return pos() + up() * 0.2 + fwd() * 0.25  # Patch.scoop_origin (SCOOP_AHEAD 0.25)

	func flat(v: Vector3) -> Vector3:
		var u := up()
		return v - u * v.dot(u)

	func elapsed_over() -> bool:
		return t >= float(opt["limit_s"])

	# --- one tick of Patch ---------------------------------------------------------------------

	func ram_released() -> bool:
		return cubing <= 0.0 or spawned

	## wish: tangent direction x stick share. bucket: which time account this tick goes to.
	func tick(wish: Vector3, boost: bool, scoop: bool, bucket: String) -> void:
		var released := ram_released()
		if not released:
			wish = Vector3.ZERO
			bucket = "press"
		scoop_busy = maxf(0.0, scoop_busy - DT)
		var k := 1.0
		var may_scoop := scoop and (not riding or scoop_on_ride)
		if may_scoop and wish.length() > 0.1 and released and chest.can_accept(cap):
			k = work_k if scoop_busy > 0.0 else walk_k
			look -= DT
			if look <= 0.0:
				look = 0.1
				near = field.find_scoop_target_sized(scoop_origin(), fwd(), Patch.SCOOP_NEAR_M, width, lift) >= 0
			if near:
				k = minf(k, crawl_k)
		else:
			near = false
			look = 0.0
		m.speed = move_speed * k * (1.0 - 0.03 * carried)
		var p0 := pos()
		m.step(b, wish, DT, boost and released)
		var moved := surface.arc_dist(p0, pos())
		if riding:
			r["m_ride"] += moved
		else:
			r["m_foot"] += moved
		_cubing_tick()
		if may_scoop:
			_scoop_tick()
		else:
			scoop_timer = 0.0
		t += DT
		r["s_" + bucket] += DT

	func _cubing_tick() -> void:
		if press_wait >= 0.0:
			press_wait -= DT
			if press_wait < 0.0:
				_start_cube()
		if cubing <= 0.0:
			return
		cubing -= DT
		if not spawned and 1.0 - cubing / Patch.CUBE_TIME >= 0.68:
			spawned = true
			_spawn()

	func _start_cube() -> void:
		if cubing > 0.0 or chest.reserved_fill() <= 0.0001:
			return
		cubing = Patch.CUBE_TIME
		spawned = false

	func _spawn() -> void:
		var info := Economy.evaluate_cube(chest.take_all(), cap, value_mult)
		scoop_timer = 0.0
		r["bales"] += 1
		r["perfect"] += 1 if info["perfect"] else 0
		var v: float = (info["value"] as BigNum).to_float()
		if sweeper:
			carried += 1  # MODEL: the bin takes it, no stop
			held += v
			return
		bales_loose.append(surface.project(pos() - fwd() * BALE_BACK_M))
		bale_vals.append(v)

	## Patch._handle_scoop's pulse clock with the manual press.
	func _scoop_tick() -> void:
		if not ram_released() or not chest.can_accept(cap):
			scoop_timer = 0.0
			if not chest.can_accept(cap) and cubing <= 0.0 and press_wait < 0.0:
				press_wait = REACT_S
			return
		var late := 0.0
		if scoop_timer > 0.0:
			scoop_timer -= DT
			if scoop_timer > 0.000001:
				return
			late = maxf(0.0, -scoop_timer)
			scoop_timer = 0.0
		var took := 0
		var before := chest.reserved_fill()
		for i: int in locks:
			if i > 0 and (not chest.can_accept(cap) or chest.entered_band(before, cap, band)):
				break
			var pid := field.find_scoop_target_sized(scoop_origin(), fwd(), reach, width, lift)
			if pid < 0:
				break
			var extra := field.cluster_extra(pid)
			_take(pid)
			took += 1
			for e: int in extra:
				if not chest.can_accept(cap) or chest.entered_band(before, cap, band):
					break
				if field.piece_alive[e] == 1 and field.piece_size[e] <= lift:
					_take(e)
		if took > 0:
			scoop_timer = period - late if late < period else period
			if chest.entered_band(before, cap, band):
				if chest.can_accept(cap):
					scoop_timer = maxf(scoop_timer, window_s)
				if cubing <= 0.0 and press_wait < 0.0:
					press_wait = REACT_S  # the player presses on the Perfect cue
			scoop_busy = scoop_timer + 0.2

	func _take(p: int) -> void:
		var kind: String = Economy.junk_ids[field.piece_type[p]]
		var hex := field.piece_hex[p]
		var volume := field.bite(p)
		var whole := field.is_whole_take(p, volume)
		var clean := field.remove_piece(p) if whole else field.check_clean(hex)
		chest.reserve(volume)
		chest.add(kind, volume)
		r["volume"] += volume
		r["bites"] += 1
		if whole:
			r["pieces"] += 1
		if clean:
			r["hexes"] += 1
			r["bonus"] += Economy.hex_bonus(field.hex_total[hex]).to_float()

	# --- the pilot ----------------------------------------------------------------------------

	func top_speed(boost: bool) -> float:
		return move_speed * m.speed_mult * (m.boost_mult if boost else 1.0)

	## Drive to `to`. stop: arrive at rest within arrive_m. scoop: hold the scoop on the way.
	## Returns false if the leg was cut short (time limit or a service stop is due).
	## v_end: the speed to arrive at when stopping is not needed (driving over the scale's plate).
	func drive(to: Vector3, arrive_m: float, stop: bool, boost: bool, scoop: bool, bucket: String, max_s: float = 600.0, v_end: float = 0.0) -> bool:
		var t0 := t
		while not elapsed_over() and t - t0 < max_s:
			if scoop and service_due():
				return false
			var d := flat(to - pos())
			var dist := d.length()
			var v := m.hv.length()
			if dist <= arrive_m and (not stop or v < maxf(0.4, v_end + 0.3)):
				return true
			var dir := d / dist if dist > 0.001 else fwd()
			var want := top_speed(boost)
			if stop:
				want = minf(want, sqrt(v_end * v_end + 2.0 * m.decel * 0.95 * maxf(dist - arrive_m * 0.5, 0.0)))
			if scoop:
				want = minf(want, _lane_cap(dir))
			# Boost only while the wanted speed is above the unboosted top (as a player lets go of
			# Shift to brake); the stick share is taken against the top actually in use.
			var plain := top_speed(false)
			var use_boost := boost and want > plain * 1.02
			# The motor's own top this tick: boost_t eases in and out (SphereMotor.step), so a
			# released boost still lifts the top for a moment.
			var bt := move_toward(m.boost_t, 1.0 if use_boost else 0.0, DT / maxf(m.boost_ramp, 0.01) * (1.0 if use_boost else 2.0))
			var eb := bt * bt * (3.0 - 2.0 * bt)
			var eff := plain * lerpf(1.0, m.boost_mult, eb)
			var share := 1.0 if want >= eff else clampf(want / eff, 0.0, 1.0)
			share = maxf(share, minf(1.0, 0.5 / maxf(plain, 0.01)))  # creep at >= 0.5 m/s
			if opt.get("trace", false) and int(t * 60.0) % 15 == 0:
				print("[trace] t=%.2f d=%.2f v=%.2f want=%.2f share=%.2f boost=%s bt=%.2f alt=%.2f gr=%s" % [t, dist, v, want, share, use_boost, m.boost_t, m.altitude, m.grounded])
			tick(dir * share, use_boost, scoop, bucket)
		return dist_to(to) <= arrive_m

	func dist_to(p: Vector3) -> float:
		return flat(p - pos()).length()

	## A competent driver: never faster than the scoop can take what lies ahead in its path
	## (one pulse per piece and lock while it is in reach), and brakes in time for it.
	func _lane_cap(dir: Vector3) -> float:
		var u := up()
		var right := dir.cross(u)
		var o := scoop_origin()
		var n_zone := 0
		var cap_v := INF
		var v_ok := 0.8 * reach * float(locks) / period
		for hid: int in field.hexes_near(o, 1):
			for pid: int in field.pieces_in(hid):
				if field.piece_alive[pid] == 0 or field.piece_size[pid] > lift:
					continue
				var dd := field.piece_pos[pid] - o
				var z := dd.dot(dir)
				if z < -0.3 or z > 25.0:
					continue
				if absf(dd.dot(right)) > width * 0.5 + maxf(z, 0.0) * 0.25:
					continue
				if z <= reach:
					n_zone += 1
				else:
					cap_v = minf(cap_v, sqrt(v_ok * v_ok + 2.0 * m.decel * 0.8 * (z - reach)))
		if n_zone > 0:
			cap_v = minf(cap_v, v_ok / float(n_zone))
		return cap_v

	# --- services: bales and hauls -------------------------------------------------------------

	func service_due() -> bool:
		return not bales_loose.is_empty() and spawned and cubing <= 0.0 or carried >= stack

	## Picks up loose bales and hauls a full stack. Returns to `resume` afterwards.
	func service(resume: Vector3) -> void:
		while not bales_loose.is_empty() and not elapsed_over():
			if carried >= stack:
				haul(resume)
			_pick_bale()
		if carried >= stack:
			haul(resume)

	func _wait(s: float, bucket: String) -> void:
		var end := t + s
		while t < end:
			tick(Vector3.ZERO, false, false, bucket)

	func _pick_bale() -> void:
		var bale: Vector3 = bales_loose[0]
		r["bale_stops"] += 1
		if riding and not sweeper:
			# E rides off: brake to a stop first (the sled coasts), then E dismounts.
			while m.hv.length() > 0.4 and not elapsed_over():
				tick(Vector3.ZERO, false, false, "bale")
			_wait(REACT_S, "bale")
			sled_at = pos()
			tune_walk()
			b.global_position = surface.project(pos() + b.global_basis.x * DISMOUNT_SIDE_M, 0.0)
			r["dismounts"] += 1
		var stand := bale
		if sled_at != Vector3.INF:
			# Within HoverSled.REACH of the parked sled E mounts it: stand beyond REACH, in
			# pickup range of the bale (Patch.PICKUP_RANGE, +0.4 when facing it).
			var away := flat(bale - sled_at)
			var dir := away.normalized() if away.length() > 0.01 else -fwd()
			var need := HoverSled.REACH + 0.15
			if away.length() + 0.6 < need:
				stand = surface.project(sled_at + dir * need)
				if flat(stand - bale).length() > Patch.PICKUP_RANGE + 0.35:
					r["unpickable"] = int(r.get("unpickable", 0)) + 1
		if stand != bale or dist_to(bale) > Patch.PICKUP_RANGE - 0.2 or _sled_steals():
			drive(stand, Patch.PICKUP_RANGE - 0.3 if stand == bale else 0.3, true, false, false, "bale", 60.0)
		_wait(REACT_S, "bale")
		carried += 1
		held += bale_vals[0]
		bales_loose.remove_at(0)
		bale_vals.remove_at(0)
		if scoop_on_ride and not sweeper and carried < stack:
			_remount()

	## E within REACH of the parked sled mounts it (HoverSled._unhandled_input runs first).
	func _sled_steals() -> bool:
		return sled_at != Vector3.INF and flat(sled_at - pos()).length() < HoverSled.REACH

	func _remount() -> void:
		drive(sled_at, HoverSled.REACH - 0.4, true, false, false, "bale", 60.0)
		_wait(REACT_S, "bale")
		sled_at = Vector3.INF  # HoverSled.mount reparents the sled under Lumi where he stands
		tune_ride()
		r["mounts"] += 1

	## To the scale and back to `resume`, riding where the mode rides.
	func haul(resume: Vector3) -> void:
		if carried == 0:
			return
		if haul_on_ride and not riding:
			if sled_at != Vector3.INF:
				drive(sled_at, HoverSled.REACH - 0.4, true, bool(opt["boost_travel"]), false, "haul", 120.0)
				_wait(REACT_S, "haul")
				sled_at = Vector3.INF
				r["mounts"] += 1
			tune_ride()
		var boost := bool(opt["boost_travel"])
		# Over the plate long enough for Depot to feed every carried bale (FEED_INTERVAL each):
		# a rider need not stop, only cross the plate slowly enough.
		var feed := Depot.FEED_INTERVAL * carried + DT
		var v_pass := Depot.PAD_RADIUS / feed
		drive(depot, Depot.PAD_RADIUS * 0.6, true, boost, false, "haul", 900.0, v_pass)
		var through := flat(depot - pos()).normalized() if dist_to(depot) > 0.05 else fwd()
		var end := t + feed
		while t < end:
			tick(through * clampf(v_pass / top_speed(false), 0.0, 1.0), false, false, "haul")
		r["sales"] += held
		r["trips"] += 1
		held = 0.0
		carried = 0
		# Back at the work at scooping pace (a rider sheds the haul's speed before the lane).
		var v_work := minf(top_speed(false) * walk_k, 0.8 * reach * float(locks) / period)
		drive(resume, 1.5, true, boost, false, "haul", 900.0, 0.0 if riding and not scoop_on_ride else v_work)
		if riding and not scoop_on_ride:
			_wait(REACT_S, "haul")
			sled_at = pos()
			tune_walk()
			b.global_position = surface.project(pos() + b.global_basis.x * DISMOUNT_SIDE_M, 0.0)
			r["dismounts"] += 1

	# --- the work ------------------------------------------------------------------------------

	## Drive a leg with the scoop held, stopping for bales and hauls on the way.
	func scoop_leg(to: Vector3, arrive_m: float, stop: bool, max_s: float) -> bool:
		var t0 := t
		while not elapsed_over() and t - t0 < max_s:
			var at := pos()
			if drive(to, arrive_m, stop, bool(opt["boost_scoop"]), true, "scoop", max_s - (t - t0)):
				return true
			if service_due():
				service(at)
			elif t - t0 >= max_s:
				break
		return false

	func lanes(cell: int) -> void:
		var c := field.hex_center(cell)
		var u := c.normalized()
		var e1 := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
		var e2 := u.cross(e1)
		var radius := 0.0
		for p: int in field.pieces_in(cell):
			var d := field.piece_pos[p] - c
			radius = maxf(radius, (d - u * d.dot(u)).length())
		radius += 0.5
		var spacing := width + reach * 0.25
		var y := -radius + spacing * 0.5
		var flip := false
		while y < radius and not elapsed_over():
			var half := sqrt(maxf(radius * radius - y * y, 0.0))
			var from := surface.project(c + e2 * y + e1 * (half if flip else -half))
			var to := surface.project(c + e2 * y + e1 * (-half if flip else half))
			drive(from, 1.0, false, bool(opt["boost_travel"]) and dist_to(from) > 15.0, false, "travel", 300.0)
			scoop_leg(to, 0.8, false, 120.0)
			y += spacing
			flip = not flip

	func nearest(cell: int) -> void:
		var skip: Dictionary = {}
		while not elapsed_over():
			var target := -1
			var best := INF
			for p: int in field.pieces_in(cell):
				if field.piece_alive[p] == 0 or field.piece_size[p] > lift or skip.has(p):
					continue
				var d := field.piece_pos[p].distance_squared_to(pos())
				if d < best:
					best = d
					target = p
			if target < 0:
				return
			var at: Vector3 = field.piece_pos[target]
			var t0 := t
			while field.piece_alive[target] == 1 and not elapsed_over() and t - t0 < 20.0:
				if service_due():
					service(pos())
					continue
				drive(at, reach * 0.5, true, false, true, "scoop", 6.0)
				if field.piece_alive[target] == 0 or service_due():
					continue
				# Beside it at rest: creep toward it so the scoop turns to face it, as a player does.
				for i: int in 40:
					if field.piece_alive[target] == 0 or service_due():
						break
					tick(flat(at - pos()).normalized() * 0.15, false, true, "scoop")
				if field.piece_alive[target] == 1 and not service_due():
					break
			if field.piece_alive[target] == 1:
				skip[target] = true
				r["skipped"] += 1

	func play() -> Dictionary:
		tune_walk()
		var first := field.hex_center(work[0])
		m.place(b, depot, flat(first - depot))
		m.boost_t = 0.0
		m.distance = 0.0
		b.global_basis = SphereMath.basis_from_up_fwd(up(), m.fwd)
		if tier > 0 and scoop_on_ride:
			tune_ride()
			r["mounts"] += 1
		elif tier > 0:
			sled_at = surface.project(depot)  # parked at the pad, like the game's start
			tune_walk()
		else:
			tune_walk()
		for cell: int in work:
			if tier > 0 and haul_on_ride and not scoop_on_ride and not riding:
				# Ride to each block, park at its edge.
				if sled_at != Vector3.INF and dist_to(field.hex_center(cell)) > 30.0:
					drive(sled_at, HoverSled.REACH - 0.4, true, false, false, "travel", 120.0)
					_wait(REACT_S, "travel")
					sled_at = Vector3.INF
					tune_ride()
					r["mounts"] += 1
					drive(surface.project(field.hex_center(cell)), 6.0, true, bool(opt["boost_travel"]), false, "travel", 600.0)
					_wait(REACT_S, "travel")
					sled_at = pos()
					tune_walk()
					b.global_position = surface.project(pos() + b.global_basis.x * DISMOUNT_SIDE_M, 0.0)
					r["dismounts"] += 1
			lanes(cell)
			# What the strips left behind that the scoop could lift (the [g9] pace rule's job).
			for p: int in field.pieces_in(cell):
				if field.piece_alive[p] == 1 and field.piece_size[p] <= lift:
					r["lane_miss"] += 1
			nearest(cell)
			if elapsed_over():
				break
		# Last load: press what is in the chest, collect, sell.
		if chest.reserved_fill() > 0.0001 and not elapsed_over():
			press_wait = REACT_S
			while (press_wait >= 0.0 or cubing > 0.0) and not elapsed_over():
				tick(Vector3.ZERO, false, false, "press")
		var end := pos()
		while not bales_loose.is_empty() and not elapsed_over():
			_pick_bale()
			if carried >= stack:
				haul(end)
		if carried > 0 and not elapsed_over():
			stack = carried
			haul(end)
		r["timeout"] = elapsed_over()
		for cell: int in work:
			for p: int in field.pieces_in(cell):
				if field.piece_alive[p] == 1:
					r["left_vol"] += field.piece_vol[p]
		r["time_s"] = t
		r["income"] = float(r["sales"]) + float(r["bonus"])
		var mins := maxf(t, 0.001) / 60.0
		r["pieces_min"] = float(r["pieces"]) / mins
		r["income_min"] = float(r["income"]) / mins
		r["metres"] = float(r["m_foot"]) + float(r["m_ride"])
		r["bale_s_each"] = float(r["s_bale"]) / maxf(1.0, float(r["bale_stops"]))
		return r




## A straight trip on open ground from rest to rest with this harness's pilot: the cross-check
## against F017's sled_trade.trip_s (50 m: walk + boost 3.9 s, sled 1 5.3 s, Tread Speed 0).
func trip_s(distance_m: float, tier: int, levels: Dictionary = {}, boost: bool = true, trace: bool = false) -> Dictionary:
	var sim := Sim.new()
	sim.w = self
	sim.opt = options({"trace": trace})
	sim.mode = "walk" if tier == 0 else "sledhaul%d" % tier
	var cells := SphereCells.new(grid.cell_count())
	sim.field = SphereField.new(grid, terrain, cells, world_seed)
	sim.setup(levels)
	var start := surface.ground(sim.field.hex_center(HOME).normalized())
	if tier > 0:
		sim.tier = tier
		sim.tune_ride()
	else:
		sim.tune_walk()
	var u := surface.up_at(start)
	var dir := SphereMath.any_perpendicular(u)
	sim.m.place(body, start, dir)
	body.global_basis = SphereMath.basis_from_up_fwd(u, sim.m.fwd)
	var to := surface.project(start + dir * distance_m)
	sim.drive(to, 0.5, true, boost, false, "travel", 600.0)
	return {"s": sim.t, "m": surface.arc_dist(start, body.global_position)}
