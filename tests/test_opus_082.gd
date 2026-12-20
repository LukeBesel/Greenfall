extends GutTest
## O082. Free power or extra pickup radius during boost, mounting, dismount and
## pause. Real Patch + SphereMotor + HoverSled + MagnetArm + SphereField scoop
## zone + Compartment + SceneTree pause (systems/opus/o082/pickup_probe.gd).
## Prints one "[o082]" row per scenario.

const P := preload("res://systems/opus/o082/pickup_probe.gd")

var _save: Dictionary
var _profile: Dictionary
var _planet: String
var _had_sled: bool
var _hold: bool
var _flags: Dictionary


func before_each() -> void:
	_save = GameState.to_dict()
	_profile = CradleMode.profile.duplicate(true)
	_planet = PlanetCfg.current
	_had_sled = Economy.upgrade_defs.has(HoverSled.UPGRADE_ID)
	_hold = Settings.hold_to_scoop
	_flags = GameState.flags.duplicate(true)
	seed(8201)


func after_each() -> void:
	get_tree().paused = false
	PlanetCfg.current = _planet
	CradleMode.profile = _profile
	GameState.from_dict(_save)
	GameState.flags = _flags
	Settings.hold_to_scoop = _hold
	if not _had_sled and Economy.upgrade_defs.has(HoverSled.UPGRADE_ID):
		Economy.upgrade_defs.erase(HoverSled.UPGRADE_ID)
		Economy.upgrade_order.erase(HoverSled.UPGRADE_ID)
		Economy._index_upgrades()


## One run. cfg keys:
##  levels: upgrade levels (GameState.upgrades), boost: bool, scoop: "hold"/"off"/"mash"
##  (held on even frames only), auto: Auto Collect on, sled: tier (0 none), start_mounted,
##  mount_at / dismount_at: frame, pause: [from, to) frames with the tree paused,
##  menu: [from, to) frames with input.enabled = false, frames, settle: frames after with
##  scoop off and no stick, field: [half_w, z0, z1, step]
func _run(cfg: Dictionary) -> Dictionary:
	GameState.upgrades = (cfg.get("levels", {}) as Dictionary).duplicate()
	if bool(cfg.get("auto", false)):
		GameState.upgrades["auto_collect"] = 1
		CradleMode.profile["manual_collect"] = false
	var tier: int = int(cfg.get("sled", 0))
	HoverSled.register_upgrade()
	if tier > 0:
		GameState.upgrades[HoverSled.UPGRADE_ID] = tier
	var st: Dictionary = P.steady()
	var fd: Array = cfg.get("field", [3.0, -160.0, 1.0, 0.6])
	var world := P.World.new()
	add_child_autofree(world)
	world.field = P.build_field(fd[0], fd[1], fd[2], fd[3])
	var rec := P.Recorder.new()
	rec.field = world.field
	world.view = rec
	var view := P.View.new()
	add_child_autofree(view)
	var inp := P.ProbeInput.new()
	var lumi := Patch.new()
	var real := bool(cfg.get("real_input", false))
	lumi.input = SphereInput.new() if real else inp
	lumi.world = world
	rec.lumi = lumi
	lumi.enable_sphere(SphereSurface.new(P.R), view)
	world.add_child(lumi)
	lumi.place_on_sphere(Vector3.UP * P.R, Vector3.FORWARD)
	view.frame = lumi.global_basis
	var sled := HoverSled.new()
	sled.name = "HoverSled"
	sled.lumi = lumi
	world.add_child(sled)
	sled.global_position = lumi.global_position
	var walk_params := P.motor_params(lumi.sphere_motor)
	for k: int in 3:
		await get_tree().physics_frame
	if bool(cfg.get("start_mounted", false)):
		sled.mount()
	var frames: int = int(cfg.get("frames", 240))
	var settle: int = int(cfg.get("settle", 90))
	var pause: Array = cfg.get("pause", [-1, -1])
	var menu: Array = cfg.get("menu", [-1, -1])
	var out := {"rows": [], "bad": [], "taken_vol": 0.0, "arrived": 0.0, "dist": 0.0}
	var taken_vol := 0.0
	var arrived := 0.0
	var last_take := -1000
	var gaps: Array = []
	var prev_pos := lumi.global_position
	var hv_max_after_dismount := 0.0
	var walk_boost_top: float = st["walk"] * float(walk_params["boost_mult"])
	var heat0: float = lumi.thermal.load_fraction
	for i: int in frames + settle:
		var live := i < frames
		var paused := i >= int(pause[0]) and i < int(pause[1])
		var in_menu := i >= int(menu[0]) and i < int(menu[1])
		if i == int(cfg.get("mount_at", -1)):
			sled.mount()
		if i == int(cfg.get("dismount_at", -1)):
			sled.dismount()
		get_tree().paused = paused
		inp.enabled = not in_menu
		inp.stick = Vector3(0, 0, -1) if live else Vector3.ZERO
		inp.boost = live and bool(cfg.get("boost", false))
		var sc: String = str(cfg.get("scoop", "hold"))
		var mn: int = int(cfg.get("mash_n", 2))
		inp.scoop = live and (sc == "hold" or (sc == "mash" and i % mn < (mn + 1) / 2))
		if real:  # the game's own SphereInput reading the "scoop" action
			if inp.scoop:
				Input.action_press("scoop")
			else:
				Input.action_release("scoop")
		var n_take := rec.takes.size()
		var n_move := rec.moves.size()
		var fill0 := lumi.compartment.fill
		var pend0 := lumi.compartment.pending
		rec.frame = i
		rec.phase = ("paused" if paused else ("menu" if in_menu else ("mounted" if sled.mounted else "walk")))
		var phase: String = rec.phase
		var mag_at := lumi.scoop_origin()
		await get_tree().physics_frame
		# Arrivals this frame (drained so the chest never fills: capacity is not under test).
		var got := lumi.compartment.fill - fill0
		arrived += lumi.compartment.fill
		lumi.compartment.take_all()
		var new_takes := rec.takes.size() - n_take
		for k: int in range(n_take, rec.takes.size()):
			var t: Dictionary = rec.takes[k]
			taken_vol += 0.05
			var ok: bool
			if lumi.input.scoop_held():
				ok = P.in_zone(t["pos"], t["origin"], t["fwd"], st["reach"], st["width"])
			else:
				ok = (t["pos"] as Vector3).distance_to(t["origin"]) <= float(st["reach"]) + 1e-3
			if not ok:
				out["bad"].append("frame %d %s: take outside steady zone (d=%.3f)" % [i, phase, (t["pos"] as Vector3).distance_to(t["origin"])])
		for k: int in range(n_move, rec.moves.size()):
			var m: Dictionary = rec.moves[k]
			if (m["from"] as Vector3).distance_to(m["origin"]) > float(st["reach"]) + float(st["mag"]) + 1e-3:
				out["bad"].append("frame %d %s: magnet pulled from %.3f m" % [i, phase, (m["from"] as Vector3).distance_to(m["origin"])])
		if paused or in_menu:
			if new_takes > 0:
				out["bad"].append("frame %d %s: %d takes" % [i, phase, new_takes])
			if rec.moves.size() > n_move and paused:
				out["bad"].append("frame %d paused: magnet moved" % i)
			if paused and (got > 0.0 or lumi.compartment.pending != pend0):
				out["bad"].append("frame %d paused: chest changed" % i)
		if new_takes > 0:
			if last_take >= 0:
				gaps.append(i - last_take)
			last_take = i
		var hv: float = lumi.sphere_motor.hv.length()
		if int(cfg.get("dismount_at", -1)) >= 0 and i >= int(cfg.get("dismount_at", -1)):
			hv_max_after_dismount = maxf(hv_max_after_dismount, hv)
		out["dist"] += lumi.global_position.distance_to(prev_pos)
		prev_pos = lumi.global_position
		out["rows"].append([i, phase, new_takes, hv, lumi.sphere_motor.boost_t, lumi.thermal.load_fraction])
	get_tree().paused = false
	Input.action_release("scoop")
	out["taken"] = rec.takes.size()
	out["moves"] = rec.moves.size()
	out["taken_vol"] = 0.05 * rec.takes.size()  # includes a passive take in the warm-up frames
	var pull_max := 0.0
	for m: Dictionary in rec.moves:
		pull_max = maxf(pull_max, (m["from"] as Vector3).distance_to(m["to"]) / P.DT)
	out["pull_max"] = pull_max
	out["arrived"] = arrived + lumi.compartment.pending
	out["pending_end"] = lumi.compartment.pending
	out["min_gap"] = gaps.min() if not gaps.is_empty() else -1
	out["steady"] = st
	out["period_frames"] = 1.0 / maxf(float(st["rate"]), 0.5) / P.DT
	out["hv_after_dismount"] = hv_max_after_dismount
	out["walk_boost_top"] = walk_boost_top
	out["heat"] = lumi.thermal.load_fraction - heat0
	out["walk_params"] = walk_params
	out["end_params"] = P.motor_params(lumi.sphere_motor)
	out["mounted_end"] = sled.mounted
	out["can_hover_end"] = lumi.can_hover_water()
	gut.p("[o082] %s taken=%d moves=%d min_gap=%s period=%.1f dist=%.1f hv_dismount=%.2f pull_max=%.1f bad=%d" % [
		str(cfg.get("name", "")), out["taken"], out["moves"], str(out["min_gap"]), out["period_frames"],
		out["dist"], hv_max_after_dismount, out.get("pull_max", 0.0), out["bad"].size()])
	gut.p("   steady=%s cap=%.2f arrived=%.2f cubing=%.2f stuck_left=%d" % [str(st), lumi.capacity(), out["arrived"], lumi._cubing, world.field.piece_alive.count(1)])
	for b: String in (out["bad"] as Array).slice(0, 5):
		gut.p("   " + b)
	return out


func _common_asserts(r: Dictionary, name: String) -> void:
	assert_eq(r["bad"].size(), 0, "%s: %s" % [name, str(r["bad"].slice(0, 3))])
	assert_almost_eq(float(r["arrived"]), float(r["taken_vol"]), 1e-4, "%s: every take arrives exactly once" % name)


# --- boost x mount x pause matrix with steady scoop -------------------------------------------

const LEVELS := [
	{},
	{"magnet_arm": 6, "laser_reach": 10, "scoop_width": 20, "scoop_speed": 15, "multi_lock": 4, "tread_speed": 20, "lift_strength": 2},
]


func test_matrix(p = use_parameters(_matrix())) -> void:
	var r: Dictionary = await _run(p)
	_common_asserts(r, p["name"])
	# Scoop pulses never come faster than the steady period (one frame of rounding).
	if int(r["min_gap"]) >= 0:
		assert_gte(float(r["min_gap"]), floorf(float(r["period_frames"])) - 1.0, "%s: pulse gap" % p["name"])
	if int(p.get("sled", 0)) > 0:
		assert_false(r["mounted_end"] and p.has("dismount_at"), "%s: dismounted" % p["name"])
		if not r["mounted_end"]:
			assert_eq(r["end_params"], r["walk_params"], "%s: walking motor restored exactly" % p["name"])


func _matrix() -> Array:
	var out: Array = []
	for li: int in LEVELS.size():
		for boost: bool in [false, true]:
			for sled_mode: String in ["walk", "mount", "dismount", "flip"]:
				for pause_mode: String in ["none", "tree", "menu"]:
					var c := {"levels": LEVELS[li], "boost": boost, "frames": 240}
					c["name"] = "L%d %s %s %s" % [li, "boost" if boost else "plain", sled_mode, pause_mode]
					if sled_mode != "walk":
						c["sled"] = 1 + li * 2
					if sled_mode == "mount":
						c["mount_at"] = 100
					elif sled_mode == "dismount":
						c["start_mounted"] = true
						c["dismount_at"] = 100
					elif sled_mode == "flip":
						c["mount_at"] = 60
						c["dismount_at"] = 101
					# Pause / menu straddle the mount event.
					if pause_mode == "tree":
						c["pause"] = [90, 130]
					elif pause_mode == "menu":
						c["menu"] = [90, 130]
					out.append(c)
	return out


# --- scoop rate: releasing and pressing again --------------------------------------------------

## Hold vs. press-and-release every mash_n frames (120 Hz physics): 2 = a turbo button,
## 15 = 8 presses a second (a human tapping), 40 = exactly the scoop period.
func test_mashing_the_scoop_beats_the_scoop_rate(n = use_parameters([2, 15, 24, 40])) -> void:
	var field := [2.0, -6.0, 1.0, 0.3]
	var held: Dictionary = await _run({"name": "held", "frames": 240, "field": field, "settle": 60})
	var mash: Dictionary = await _run({"name": "mash/%d" % n, "scoop": "mash", "mash_n": n, "frames": 240, "field": field, "settle": 60})
	_common_asserts(held, "held")
	_common_asserts(mash, "mash")
	gut.p("[o082] scoop_rate %.1f/s: held %d takes in 2 s, press every %d frames %d takes in 2 s" % [held["steady"]["rate"], held["taken"], n, mash["taken"]])
	var fixed: bool = "_pulse_left" in autofree(Patch.new())
	if fixed or n >= 40:
		assert_lte(int(mash["taken"]), int(held["taken"]) + 1, "re-pressing the scoop must not beat the scoop rate (press every %d frames)" % n)
	else:
		# O082-1 on base 6762a034: letting go zeroes _scoop_timer, so each new press pulses at once.
		assert_gt(int(mash["taken"]), int(held["taken"]) + 2, "reproduces O082-1: tapping beats the scoop rate (press every %d frames)" % n)


# --- auto collect while riding and boosting ----------------------------------------------------

func test_passive_collect_while_riding() -> void:
	for cfg: Dictionary in [
		{"name": "auto walk", "auto": true, "scoop": "off"},
		{"name": "auto walk boost", "auto": true, "scoop": "off", "boost": true},
		{"name": "auto sled3", "auto": true, "scoop": "off", "sled": 3, "start_mounted": true},
		{"name": "auto sled3 boost", "auto": true, "scoop": "off", "sled": 3, "start_mounted": true, "boost": true},
		{"name": "auto sled3 boost menu", "auto": true, "scoop": "off", "sled": 3, "start_mounted": true, "boost": true, "menu": [60, 180]},
		{"name": "auto sled3 boost pause", "auto": true, "scoop": "off", "sled": 3, "start_mounted": true, "boost": true, "pause": [60, 180]},
	]:
		cfg["frames"] = 240
		var r: Dictionary = await _run(cfg)
		_common_asserts(r, cfg["name"])


# --- mount / dismount cycles never drift the motor -------------------------------------------

func test_mount_cycles_restore_walk_params() -> void:
	var cfg := {"name": "cycles", "sled": 3, "boost": true, "frames": 400, "settle": 30}
	# Dismount/mount every 37 frames while boosting.
	var r: Dictionary
	GameState.upgrades = {HoverSled.UPGRADE_ID: 3}
	r = await _run_cycles(cfg)
	assert_eq(r["end_params"], r["walk_params"], "motor back to walking after 10 cycles under boost")


func _run_cycles(cfg: Dictionary) -> Dictionary:
	# Same as _run but toggles the sled repeatedly.
	HoverSled.register_upgrade()
	var world := P.World.new()
	add_child_autofree(world)
	world.field = P.build_field(0.0, -1.0, 0.0, 1.0)
	var rec := P.Recorder.new()
	rec.field = world.field
	world.view = rec
	var view := P.View.new()
	add_child_autofree(view)
	var inp := P.ProbeInput.new()
	var lumi := Patch.new()
	lumi.input = inp
	lumi.world = world
	rec.lumi = lumi
	lumi.enable_sphere(SphereSurface.new(P.R), view)
	world.add_child(lumi)
	lumi.place_on_sphere(Vector3.UP * P.R, Vector3.FORWARD)
	view.frame = lumi.global_basis
	var sled := HoverSled.new()
	sled.name = "HoverSled"
	sled.lumi = lumi
	world.add_child(sled)
	var walk_params := P.motor_params(lumi.sphere_motor)
	inp.stick = Vector3(0, 0, -1)
	inp.boost = true
	for i: int in int(cfg["frames"]):
		if i % 37 == 0:
			if sled.mounted:
				sled.dismount()
			else:
				sled.mount()
		await get_tree().physics_frame
	if sled.mounted:
		sled.dismount()
	return {"walk_params": walk_params, "end_params": P.motor_params(lumi.sphere_motor)}


# --- momentum carried off the sled ---------------------------------------------------------------

## Ride tier 3 at full boost, get off at frame 300 while still holding boost and the stick.
## Reports how long Lumi stays above his own boosted top speed and the metres that gains.
func test_dismount_momentum(tier = use_parameters([1, 3])) -> void:
	var r: Dictionary = await _run({"name": "momentum t%d" % tier, "sled": tier, "start_mounted": true, "boost": true,
		"scoop": "off", "frames": 420, "settle": 0, "dismount_at": 300, "field": [0.0, 100.0, 100.0, 1.0]})
	var top: float = r["walk_boost_top"]
	var over := 0
	var gain := 0.0
	var at_off: float = r["rows"][299][3]
	for row: Array in r["rows"]:
		if int(row[0]) >= 300 and float(row[3]) > top + 0.01:
			over += 1
			gain += (float(row[3]) - top) * P.DT
	gut.p("[o082] momentum t%d: %.1f m/s on the sled, walking boost top %.1f m/s, %d frames (%.2f s) above it, +%.2f m" % [
		tier, at_off, top, over, over * P.DT, gain])
	assert_eq(r["end_params"], r["walk_params"])
	assert_lt(over * P.DT, 1.5, "the sled's speed is shed within 1.5 s")
	assert_lt(gain, 30.0, "regression guard: the sled's speed after getting off is worth under 30 m (measured 18.9 m at tier 3)")


# --- heat per metre (Ochre's air-conditioner climate) -------------------------------------------

func test_boost_heat_per_metre() -> void:
	var rows := []
	for tier: int in [0, 1, 3]:
		PlanetCfg.current = "ochre"
		GameState.flags.erase("field_thermostat")
		var cfg := {"name": "heat t%d" % tier, "boost": true, "scoop": "off", "frames": 900, "settle": 0,
			"field": [0.0, 100.0, 100.0, 1.0]}
		if tier > 0:
			cfg["sled"] = tier
			cfg["start_mounted"] = true
		var r: Dictionary = await _run(cfg)
		var heat: float = r["heat"]
		rows.append([tier, heat, r["dist"]])
		gut.p("[o082] heat t%d: 7.5 s boosting: heat +%.3f, %.1f m, %.1f m per 1%% heat" % [tier, heat, r["dist"], r["dist"] / maxf(heat * 100.0, 0.001)])
		assert_gt(heat, 0.0, "boosting heats Lumi on Ochre (tier %d)" % tier)
	# Same heat per second on foot and on the sled.
	assert_almost_eq(float(rows[1][1]), float(rows[0][1]), 0.002, "the sled's boost heats like walking boost")


## The same taps through the game's SphereInput (Settings hold_to_scoop on, the default), standing.
func test_mashing_through_the_real_input(n = use_parameters([15])) -> void:
	Settings.hold_to_scoop = true
	var field := [2.0, -6.0, 1.0, 0.3]
	var held: Dictionary = await _run({"name": "real held", "real_input": true, "frames": 240, "field": field, "settle": 60})
	var mash: Dictionary = await _run({"name": "real mash/%d" % n, "real_input": true, "scoop": "mash", "mash_n": n, "frames": 240, "field": field, "settle": 60})
	_common_asserts(held, "real held")
	_common_asserts(mash, "real mash")
	gut.p("[o082] SphereInput: held %d takes in 2 s, a tap every %d frames %d takes" % [held["taken"], n, mash["taken"]])
	var fixed: bool = "_pulse_left" in autofree(Patch.new())
	if fixed:
		assert_lte(int(mash["taken"]), int(held["taken"]) + 1, "tapping never beats holding")
	else:
		assert_gt(int(mash["taken"]), int(held["taken"]) + 2, "reproduces O082-1 through SphereInput")
