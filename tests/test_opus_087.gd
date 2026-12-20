extends GutTest
## O087: hover-sled ("truck") upgrade breakpoints. Drives the production SphereMotor through the
## production HoverSled.mount() tuning and the production Economy prices, and prints `[o087]` lines
## that tools/opus/o087/breakpoints.py turns into the workload / breakpoint tables in
## docs/opus/O087.md. Asserts only facts read off production code paths.

const DT: float = 1.0 / 60.0
const R: float = 1840.0
const DISTS: Array[float] = [5.0, 10.0, 25.0, 50.0, 100.0, 200.0, 400.0, 800.0, 1700.0]

var _saved_upgrades: Dictionary = {}


class Stick:
	extends InputSource
	var v := Vector3.ZERO
	var boost := false

	func get_world_move(_cam_yaw: float) -> Vector3:
		return v

	func boost_held() -> bool:
		return boost


func before_all() -> void:
	_saved_upgrades = GameState.upgrades.duplicate()
	HoverSled.register_upgrade()


func after_all() -> void:
	GameState.upgrades = _saved_upgrades


func _walker(inp: Stick) -> SphereWalker:
	var root := Node3D.new()
	add_child_autofree(root)
	var w := SphereWalker.new(SphereSurface.new(R))
	w.with_model = false
	w.input = inp
	root.add_child(w)
	var p := Patch.new()
	p.sphere_motor = w.motor
	p.apply_move_cfg(Economy.read_json("res://data/patch.json").get("move", {}))
	p.free()
	w.place(Vector3(0, R, 0), Vector3.FORWARD)
	return w


## Puts the walker on the sled the way the game does: HoverSled.mount() on a Patch whose motor is
## the walker's (the Patch stays out of the tree; mount only reads/writes motor fields).
func _mount(w: SphereWalker, tier: int) -> void:
	GameState.upgrades[HoverSled.UPGRADE_ID] = tier
	var holder := Node3D.new()
	add_child_autofree(holder)
	var p := Patch.new()
	p.sphere_motor = w.motor
	var sled := HoverSled.new()
	sled.lumi = p
	holder.add_child(sled)
	sled.mount()  # reparents the sled under the (out-of-tree) Patch
	assert_true(sled.mounted, "tier %d mounts" % tier)
	assert_almost_eq(w.motor.speed_mult, float(HoverSled.tune(tier)["speed_mult"]), 0.0001)
	p.free()  # frees the sled with it


## Seconds to cover `dist` metres along the ground from rest (top speed base `spd`), and the speed
## reached at the end.
func _time_to(cfg: Dictionary, dist: float, spd: float) -> Array:
	var inp := Stick.new()
	var w: SphereWalker = _walker(inp)
	if int(cfg["sled"]) > 0:
		_mount(w, int(cfg["sled"]))
	inp.v = Vector3(0, 0, -1)
	inp.boost = bool(cfg["boost"])
	var t: float = 0.0
	var gone: float = 0.0
	var prev: Vector3 = w.global_position
	while gone < dist and t < 1200.0:
		w.motor.speed = spd  # Patch sets this from stat("move_speed") * scoop share every tick
		# Straight ahead along the ground: the wish follows the motor's own (transported) heading,
		# as a player's stick held forward under the follow camera does. A fixed world vector
		# stops being tangent after a few hundred metres on a 1840 m globe.
		w.motor.step(w, w.motor.fwd, DT, inp.boost, false)
		t += DT
		gone += w.global_position.distance_to(prev)
		prev = w.global_position
	return [t, w.motor.hv.length()]


func _cfgs() -> Array:
	var out: Array = []
	for s: int in [0, 1, 2, 3]:
		for b: bool in [false, true]:
			out.append({"sled": s, "boost": b, "name": ("walk" if s == 0 else "sled%d" % s) + ("+boost" if b else "")})
	return out


func test_sled_registers_with_production_prices() -> void:
	assert_true(Economy.upgrade_defs.has("hover_sled"))
	var c: Array = []
	for lv: int in 3:
		c.append(Economy.upgrade_cost("hover_sled", lv).to_float())
	print("[o087] cost hover_sled %s" % JSON.stringify(c))
	assert_eq(c, [10000.0, 15000.0, 90000.0], "first_cost 10000, then 2500 * 6^lv")
	for id: String in ["tread_speed", "compartment_size", "scoop_speed", "multi_lock", "scoop_width", "laser_reach", "magnet_arm", "auto_collect", "hover_jets"]:
		var row: Array = []
		var mx: int = Economy.upgrade_max(id)
		for lv: int in mini(mx if mx > 0 else 25, 25):
			row.append(Economy.upgrade_cost(id, lv).to_float())
		print("[o087] cost %s %s" % [id, JSON.stringify(row)])
	for id: String in ["move_speed", "capacity", "scoop_rate", "pickup_count", "scoop_width", "scoop_reach"]:
		print("[o087] base %s %.3f" % [id, Economy.base_stat(id)])


## The sled multiplies the scoop's own pace too: nothing in Patch keeps scoop_walk / work / crawl
## off speed_mult, so on the sled the "wait for the trash" crawl is 3.0-4.3x a walker's.
func test_scoop_paces_on_the_sled() -> void:
	var mv: Dictionary = Economy.read_json("res://data/patch.json").get("move", {})
	var ms: float = Economy.base_stat("move_speed")
	for s: int in [0, 1, 2, 3]:
		var mult: float = 1.0 if s == 0 else float(HoverSled.tune(s)["speed_mult"])
		print("[o087] pace %s walk %.2f scoop_walk %.2f scoop_work %.2f scoop_crawl %.2f m/s" % [
			"walk" if s == 0 else "sled%d" % s, ms * mult, ms * mult * float(mv["scoop_walk"]),
			ms * mult * float(mv["scoop_work"]), ms * mult * float(mv["scoop_crawl"])])
	# Measured on the real motor: crawl share with the sled on.
	var r: Array = _time_to({"sled": 3, "boost": false}, 5.0, ms * float(mv["scoop_crawl"]))
	print("[o087] crawl sled3 5 m in %.2f s, %.2f m/s" % [float(r[0]), float(r[1])])
	assert_gt(float(r[1]), ms * float(mv["scoop_crawl"]) * 3.0, "sled crawl outruns the walking crawl 3x+")


func test_travel_times_on_the_motor() -> void:
	var levels: Array[int] = [0, 5, 10, 20]
	var t0: int = Time.get_ticks_msec()
	for tl: int in levels:
		var spd: float = Economy.stat("move_speed", {"tread_speed": tl})
		for cfg: Dictionary in _cfgs():
			var row: Array = []
			for d: float in DISTS:
				var r: Array = _time_to(cfg, d, spd)
				row.append(snappedf(float(r[0]), 0.001))
			print("[o087] travel tread=%d %s %s" % [tl, cfg["name"], JSON.stringify(row)])
	print("[o087] dists %s" % JSON.stringify(DISTS))
	print("[o087] travel wall %d ms" % (Time.get_ticks_msec() - t0))
	# Ordering facts on the production numbers.
	var spd0: float = Economy.base_stat("move_speed")
	var walk_b: float = float(_time_to({"sled": 0, "boost": true}, 400.0, spd0)[0])
	var sled1: float = float(_time_to({"sled": 1, "boost": false}, 400.0, spd0)[0])
	var sled1_b: float = float(_time_to({"sled": 1, "boost": true}, 400.0, spd0)[0])
	assert_lt(walk_b, sled1, "boosted walking (4x) beats an unboosted tier-1 sled (3x) over 400 m")
	assert_lt(sled1_b, walk_b, "a boosted sled beats boosted walking")


## Seconds to go `dist` metres from rest and stop there (speed under 0.3 m/s), with the plain
## braking policy a player uses: hold forward (and boost) until the motor's own stopping distance
## at its decel reaches what is left, then let go. Returns [seconds, overshoot m].
func _time_to_stop(cfg: Dictionary, dist: float, spd: float) -> Array:
	var inp := Stick.new()
	var w: SphereWalker = _walker(inp)
	if int(cfg["sled"]) > 0:
		_mount(w, int(cfg["sled"]))
	var t: float = 0.0
	var gone: float = 0.0
	var prev: Vector3 = w.global_position
	var started := false
	while t < 1200.0:
		var v: float = w.motor.hv.length()
		var brake: float = v * v / (2.0 * maxf(w.motor.decel, 0.1)) + v * DT
		var push: bool = gone + brake < dist
		w.motor.speed = spd
		var fwd: Vector3 = w.motor.fwd
		w.motor.step(w, fwd if push else Vector3.ZERO, DT, bool(cfg["boost"]) and push, false)
		t += DT
		gone += w.global_position.distance_to(prev)
		prev = w.global_position
		if w.motor.hv.length() > 0.3:
			started = true
		elif started and not push:
			break
	return [t, gone - dist]


func test_point_to_point_with_stop() -> void:
	var spd0: float = Economy.base_stat("move_speed")
	for tl: int in [0, 5, 6, 10, 11]:
		var spd: float = Economy.stat("move_speed", {"tread_speed": tl})
		for cfg: Dictionary in _cfgs():
			var row: Array = []
			var over: Array = []
			for d: float in DISTS:
				var r: Array = _time_to_stop(cfg, d, spd)
				row.append(snappedf(float(r[0]), 0.001))
				over.append(snappedf(float(r[1]), 0.01))
			print("[o087] stop tread=%d %s %s over %s" % [tl, cfg["name"], JSON.stringify(row), JSON.stringify(over)])
	assert_gt(spd0, 0.0)
