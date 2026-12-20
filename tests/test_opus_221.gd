extends GutTest
## O221: energy (the field thermostat's heat / frost load) and upgrade break-even for rides
## between distant yards. Drives the production SphereMotor (SphereWalker on a SphereSurface of
## each planet's real radius), tuned by the production HoverSled.mount(), with boost gated by the
## production systems/thermal_control.gd exactly as Patch._move does (tick before step, boost only
## while reset_left <= 0). Yard distances are the real pads' great-circle distances from the home
## pad, dumped from the real game by tools/opus/o221/driver.gd on 6762a034. Prints `[o221]` rows;
## asserts only facts read off production code paths and the real-game comparison trace.

const Thermal := preload("res://systems/thermal_control.gd")
const DT: float = 1.0 / 120.0  # the game's physics_ticks_per_second

## Real radius (m) and home-pad -> pad great-circle distances (m), from the real game
## (`--fresh --orbit --orbit-planet=<id>`, seed fixed by the planet, tools/opus/o221/driver.gd).
const YARDS: Dictionary = {
	"ochre": {"R": 1567.3, "d": [4579, 2732, 2311, 2395, 3291, 2735, 1782]},
	"anvil": {"R": 3681.0, "d": [9311, 6543, 5719, 5287, 4372, 8276, 5572, 3562, 8020, 3111, 9295, 3401, 7006, 2195, 8152, 5255, 4458, 8088, 6206]},
	"rime": {"R": 2947.6, "d": [8874, 4520, 5179, 4987, 5893, 2937, 2731, 2884, 6631, 7357, 7007, 1941, 3283, 3645, 5349]},
	"verdance": {"R": 1840.5, "d": [5560, 2879, 3203, 2655, 2359, 4114, 1865, 3035, 1867]},
}
## The real pilot stops 25 m from the pad centre and starts 20 m out of home.
const END_GAP: float = 25.0
const START_GAP: float = 20.0

var _saved_upgrades: Dictionary = {}


func before_all() -> void:
	_saved_upgrades = GameState.upgrades.duplicate()
	HoverSled.register_upgrade()


func after_all() -> void:
	GameState.upgrades = _saved_upgrades


func _walker(R: float) -> SphereWalker:
	var root := Node3D.new()
	add_child_autofree(root)
	var w := SphereWalker.new(SphereSurface.new(R))
	w.with_model = false
	root.add_child(w)
	var p := Patch.new()
	p.sphere_motor = w.motor
	p.apply_move_cfg(Economy.read_json("res://data/patch.json").get("move", {}))
	p.free()
	w.place(Vector3(0, R, 0), Vector3.FORWARD)
	return w


func _mount(w: SphereWalker, tier: int) -> void:
	GameState.upgrades[HoverSled.UPGRADE_ID] = tier
	var holder := Node3D.new()
	add_child_autofree(holder)
	var p := Patch.new()
	p.sphere_motor = w.motor
	var sled := HoverSled.new()
	sled.lumi = p
	holder.add_child(sled)
	sled.mount()
	assert_true(sled.mounted, "tier %d mounts" % tier)
	p.free()


## One ride from rest along the ground with the stick held forward. policy "hold": boost held the
## whole way (the thermostat decides); "ease": let go of boost at the warning (WARN) and press it
## again once the load is back under `ease_lo`; "none": no boost. Returns crossing times for each
## distance in `marks` (ascending) and energy stats.
func _ride(pid: String, tier: int, level: int, daylight: float, policy: String, marks: Array, tread: int = 0, ease_lo: float = 0.5) -> Dictionary:
	var R: float = float(YARDS[pid]["R"])
	var w: SphereWalker = _walker(R)
	if tier > 0:
		_mount(w, tier)
	var th = Thermal.new()
	th.configure(pid)
	var res: float = Economy.resistance(th.module, level) if th.module != "" else 0.0
	var spd: float = Economy.stat("move_speed", {"tread_speed": tread})
	var t: float = 0.0
	var gone: float = 0.0
	var prev: Vector3 = w.global_position
	var out: Array = []
	var mi: int = 0
	var resets: int = 0
	var was: bool = false
	var boost_s: float = 0.0
	var reset_s: float = 0.0
	var max_load: float = 0.0
	var easing: bool = false
	var trace: Array = []
	var next_tr: float = 10.0
	while mi < marks.size() and t < 3000.0:
		var held: bool = policy != "none"
		if policy == "ease":
			if th.load_fraction >= Thermal.WARN:
				easing = true
			elif th.load_fraction <= ease_lo:
				easing = false
			held = not easing
		# Patch._move: tick with pushing = boost held and a stick; boost only while not reset.
		th.advance(DT, held, false, daylight, 0.0, 0.0, false, false, res)
		var boost: bool = held and th.reset_left <= 0.0
		w.motor.speed = spd
		w.motor.step(w, w.motor.fwd, DT, boost, false)
		t += DT
		gone += w.global_position.distance_to(prev)
		prev = w.global_position
		if boost:
			boost_s += DT
		var r_now: bool = th.reset_left > 0.0
		if r_now and not was:
			resets += 1
		if r_now:
			reset_s += DT
		was = r_now
		max_load = maxf(max_load, th.load_fraction)
		if t >= next_tr:
			next_tr += 10.0
			trace.append([snappedf(t, 0.1), roundi(gone), snappedf(w.motor.hv.length(), 0.1), snappedf(th.load_fraction, 0.01)])
		while mi < marks.size() and gone >= float(marks[mi]):
			out.append({"d": marks[mi], "t": t, "resets": resets, "load": th.load_fraction, "reset_s": reset_s, "boost_s": boost_s})
			mi += 1
	return {"marks": out, "max_load": max_load, "trace": trace, "t": t, "gone": gone}


## Real-game trips (tools/opus/o221/driver.gd, --fixed-fps 120, frozen noon at the home pad,
## boost held, pilot straight at the pad over real terrain, colliders and water, production
## Patch thermostat): [planet, tier, AC level, start gc m, end gc m, real s, real resets, note].
## The smooth-globe motor must be a lower bound within 25% (slopes and steering make the real
## ride longer) and show the same number of resets where daylight stays 1.0 on the whole route.
const REAL: Array = [
	["ochre", 1, 0, 1762.0, 25.0, 70.63, 1, "noon"],
	["ochre", 1, 1, 1762.0, 25.0, 66.91, 0, "noon"],
	["anvil", 1, 0, 2175.0, 25.0, 83.88, 2, "noon"],
	["anvil", 3, 0, 2176.0, 28.0, 54.41, 1, "noon; pilot pinned 28 m out for the last 6 s (not counted)"],
	["ochre", 1, 0, 4559.0, 25.0, 164.19, 1, "crosses the terminator: daylight 1.0 -> 0.0"],
]


func test_matches_real_game_trips() -> void:
	for row: Array in REAL:
		var dist: float = float(row[3]) - float(row[4])
		var noon: Dictionary = _ride(str(row[0]), int(row[1]), int(row[2]), 1.0, "hold", [dist])["marks"][0]
		var night: Dictionary = _ride(str(row[0]), int(row[1]), int(row[2]), 0.0, "hold", [dist])["marks"][0]
		var real_t: float = float(row[5])
		print("[o221] compare %s sled%d L%d %.0f m: real %.2f s %d resets | sim noon %.2f s %d resets | sim night %.2f s %d resets | real/noon %.3f (%s)" % [
			row[0], row[1], row[2], dist, real_t, row[6], noon["t"], noon["resets"], night["t"], night["resets"], real_t / float(noon["t"]), row[7]])
		if str(row[7]).begins_with("noon"):
			assert_between(real_t, float(noon["t"]), float(noon["t"]) * 1.25, "%s: sim is a lower bound within 25%%" % str(row))
			assert_eq(int(noon["resets"]), int(row[6]), "%s: same resets" % str(row))
		else:
			assert_between(real_t, float(night["t"]), float(noon["t"]) * 1.25, "%s: between the night and noon bounds" % str(row))


func test_prices() -> void:
	var c: Dictionary = {}
	for id: String in ["hover_sled", "air_conditioner", "heater", "tread_speed"]:
		var row: Array = []
		var mx: int = Economy.upgrade_max(id)
		for lv: int in mini(mx if mx > 0 else 12, 12):
			row.append(Economy.upgrade_cost(id, lv).to_float())
		c[id] = row
	print("[o221] prices " + JSON.stringify(c))
	assert_eq(c["hover_sled"], [10000.0, 15000.0, 90000.0])
	print("[o221] resistance AC %s heater %s" % [str([Economy.resistance("air_conditioner", 1), Economy.resistance("air_conditioner", 2)]),
		str([Economy.resistance("heater", 1), Economy.resistance("heater", 2)])])


## The sweep: every planet's real yard distances x mode x protection level x noon/night x
## tread 0/10 x policy. One ride per configuration, crossing times read at each yard distance.
func test_sweep_yards() -> void:
	var t0: int = Time.get_ticks_msec()
	var rows: int = 0
	for pid: String in ["ochre", "anvil", "rime", "verdance"]:
		var marks: Array = []
		for d: int in YARDS[pid]["d"]:
			marks.append(float(d) - END_GAP - START_GAP)
		marks.sort()
		var module: String = str(PlanetCfg.value(pid, "climate", {}).get("module", ""))
		var levels: Array = [0, 1, 2] if module != "" else [0]
		var days: Array = [1.0, 0.0] if module != "" else [1.0]
		for tread: int in [0, 10]:
			for day: float in days:
				for lv: int in levels:
					for tier: int in [0, 1, 2, 3]:
						for pol: String in ["hold", "ease"]:
							if module == "" and pol == "ease":
								continue
							var r: Dictionary = _ride(pid, tier, lv, day, pol, marks, tread)
							var ms: Array = r["marks"]
							assert_eq(ms.size(), marks.size(), "%s reaches every yard" % pid)
							var tot: float = 0.0
							var tot_res: int = 0
							var tot_reset_s: float = 0.0
							for m: Dictionary in ms:
								tot += float(m["t"])
								tot_res += int(m["resets"])
								tot_reset_s += float(m["reset_s"])
							var far: Dictionary = ms[ms.size() - 1]
							var med: Dictionary = ms[ms.size() / 2]
							print("[o221] row " + JSON.stringify({"planet": pid, "module": module, "level": lv, "day": day, "tread": tread,
								"mode": "walk" if tier == 0 else "sled%d" % tier, "policy": pol, "yards": ms.size(),
								"sum_t": snappedf(tot, 0.1), "sum_resets": tot_res, "sum_reset_s": snappedf(tot_reset_s, 0.1),
								"med_d": roundi(float(med["d"])), "med_t": snappedf(float(med["t"]), 0.1), "med_resets": int(med["resets"]),
								"far_d": roundi(float(far["d"])), "far_t": snappedf(float(far["t"]), 0.1), "far_resets": int(far["resets"]),
								"far_reset_s": snappedf(float(far["reset_s"]), 0.1), "far_boost_s": snappedf(float(far["boost_s"]), 0.1),
								"max_load": snappedf(float(r["max_load"]), 0.001)}))
							rows += 1
	print("[o221] sweep %d rows in %d ms" % [rows, Time.get_ticks_msec() - t0])
	assert_gt(rows, 100)


## Energy invariants read off the production thermostat on the yard runs:
## 1. A ride never makes boost unusable for longer than RESET_S at a time, and every reset ends
##    with the load at SAFE (no lock-out chain).
## 2. Rime: holding boost while riding only warms (frost never resets with boost held).
## 3. Level-2 protection (resistance 1.0) means zero load and zero resets on every hot/cold world.
func test_energy_invariants() -> void:
	for pid: String in ["ochre", "anvil", "rime"]:
		var far: float = 0.0
		for d: int in YARDS[pid]["d"]:
			far = maxf(far, float(d))
		for tier: int in [0, 1, 3]:
			var r2: Dictionary = _ride(pid, tier, 2, 1.0, "hold", [far - END_GAP - START_GAP])
			assert_eq(int(r2["marks"][0]["resets"]), 0, "%s level 2: no resets" % pid)
			assert_almost_eq(float(r2["max_load"]), 0.0, 0.0001, "%s level 2: no load" % pid)
			if pid == "rime":
				for day: float in [1.0, 0.0]:
					var rr: Dictionary = _ride(pid, tier, 0, day, "hold", [far - END_GAP - START_GAP])
					assert_eq(int(rr["marks"][0]["resets"]), 0, "rime: boost held never frosts over (day %.0f)" % day)
	# Reset length: one reset is exactly RESET_S of game time, ending at SAFE.
	var th = Thermal.new()
	th.configure("anvil")
	var n: int = 0
	while th.reset_left <= 0.0 and n < 100000:
		th.advance(DT, true, false, 1.0, 0.0, 0.0, false, false, 0.0)
		n += 1
	var lock: int = 0
	while th.reset_left > 0.0:
		th.advance(DT, true, false, 1.0, 0.0, 0.0, false, false, 0.0)
		lock += 1
	print("[o221] anvil noon: boost from 0 to reset %.2f s, lockout %.2f s, load after %.3f" % [n * DT, lock * DT, th.load_fraction])
	assert_almost_eq(lock * DT, Thermal.RESET_S, 0.02)
	assert_almost_eq(th.load_fraction, Thermal.SAFE, 0.002)


## D1 (design): a thermostat reset leaves the load at SAFE (0.2), so riding straight into the
## reset is faster than easing off at the warning, which the game's own hint asks for. On foot at
## noon on Anvil and Ochre, over 3 km: hold vs ease (let go at WARN, press again under 0.5, and a
## tight feather 0.95/0.99). Asserts the current behaviour (hold wins); flips if the rule changes.
func test_overheating_beats_easing_off() -> void:
	for pid: String in ["anvil", "ochre"]:
		var hold: float = float(_ride(pid, 0, 0, 1.0, "hold", [3000.0])["marks"][0]["t"])
		var ease: float = float(_ride(pid, 0, 0, 1.0, "ease", [3000.0])["marks"][0]["t"])
		print("[o221] %s walk 3000 m noon: hold %.1f s, ease at WARN %.1f s (+%.1f%%)" % [pid, hold, ease, (ease / hold - 1.0) * 100.0])
		assert_lt(hold, ease, "%s: holding boost into the reset is faster than easing off at the warning" % pid)
		# Steady-state boost share: hold = (1 - SAFE) / heat / ((1 - SAFE) / heat + RESET_S);
		# best feather near the top = cool / (heat + cool), cool = 0.067 / s (no rain, not working).
		var heat: float = 1.0 / float(PlanetCfg.value(pid, "climate", {}).get("exposure_s", 60.0))
		var hold_share: float = (1.0 - Thermal.SAFE) / heat / ((1.0 - Thermal.SAFE) / heat + Thermal.RESET_S)
		var feather_share: float = 0.067 / (heat + 0.067)
		print("[o221] %s boost share: hold %.3f, best feather %.3f" % [pid, hold_share, feather_share])
		assert_gt(hold_share, feather_share)
