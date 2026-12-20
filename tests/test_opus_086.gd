extends GutTest
## O086: bulk compaction with variable capacity, reloaded mid-cycle. Conserves mass, sale
## value and sorting credit from the chest / field press to the scale or the recycler.
## Real production calls: AutoBaler (via a cfg-only subclass), Compartment, Economy.evaluate_cube,
## JunkCube.to_dict/from_dict, Recycler.recycle. See docs/opus/O086.md.

const TYPES: Array[String] = ["metal", "plastic", "glass", "rubber", "paper", "electronics"]
const EPS := 1e-6

var _saved := {}


func before_each() -> void:
	_saved = {"cur": GameState.currencies.duplicate(), "stats": GameState.stats.duplicate(true),
		"ups": GameState.upgrades.duplicate(), "flags": GameState.flags.duplicate(true)}
	GameState.currencies = {}
	GameState.upgrades = {}


func after_each() -> void:
	GameState.currencies = _saved["cur"]
	GameState.stats = _saved["stats"]
	GameState.upgrades = _saved["ups"]
	GameState.flags = _saved["flags"]
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		if is_instance_valid(n):
			n.free()


func _base_value(contents: Dictionary) -> float:
	var v := 0.0
	for t: String in contents:
		v += float(contents[t]) * float(Economy.junk_types.get(t, {}).get("value", 1.0))
	return v


func _sum(d: Dictionary) -> float:
	var s := 0.0
	for k: String in d:
		s += float(d[k])
	return s


func _new_baler(cfg_over: Dictionary) -> O086VarBaler:
	var b := O086VarBaler.new()
	b.cfg_over = cfg_over
	add_child(b)
	return b


func _step_tweens(dt: float) -> void:
	for tw: Tween in get_tree().get_processed_tweens():
		if tw.is_valid():
			tw.custom_step(dt)


## Volume in the machine as its save would see it, plus bales it holds.
func _volume_in(b: AutoBaler) -> float:
	var v := float(b.to_dict()["fill"])
	for h: Dictionary in b.held_dicts():
		v += float(h.get("volume", 0.0))
	return v


## One seeded run: random tips of mixed junk, random capacity and press time changes,
## random save + reload. Returns the ledger.
func _run(seed_i: int, reloads: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var cap := rng.randf_range(6.0, 30.0)
	var over := {"bale_capacity": cap, "press_time": rng.randf_range(1.0, 6.0), "store_max": 400.0, "output_limit": 1000}
	var b := _new_baler(over)
	var fed := 0.0
	var fed_value := 0.0
	var released_vol := 0.0
	var released_value := 0.0
	var released_base := 0.0
	var bales := 0
	var reloaded := 0
	var counted := {}
	for tick: int in 1500:
		var dt := 1.0 / 60.0
		if rng.randf() < 0.03:
			var tip := {}
			for i: int in rng.randi_range(1, 3):
				var t: String = TYPES[rng.randi() % TYPES.size()]
				tip[t] = float(tip.get(t, 0.0)) + rng.randf_range(0.3, 5.0)
			b.accept(tip, b.global_position)
			fed += _sum(tip)
			fed_value += _base_value(tip)
		if rng.randf() < 0.004:  # variable capacity: an upgrade/config change mid-cycle
			b.cfg_over["bale_capacity"] = rng.randf_range(6.0, 30.0)
		b._physics_process(dt)
		_step_tweens(dt)
		# Bales that left the ramp: count them once and take them away (the haulers).
		for n: Node in get_tree().get_nodes_in_group("junk_cube"):
			var c := n as JunkCube
			if c == null or counted.has(c.get_instance_id()) or c.carried or c.claimed:
				continue
			counted[c.get_instance_id()] = true
			released_vol += float(c.info.get("volume", 0.0))
			released_value += c.value.to_float()
			bales += 1
			c.free()
		if reloads and rng.randf() < 0.01:
			var d: Dictionary = b.to_dict()
			var held: Array = b.held_dicts()
			var cfg_now: Dictionary = b.cfg_over.duplicate()
			b.free()
			for n2: Node in get_tree().get_nodes_in_group("junk_cube"):  # the old machine's cubes die with the scene
				if is_instance_valid(n2) and not counted.has(n2.get_instance_id()):
					n2.free()
			b = _new_baler(cfg_now)
			b.restore(JSON.parse_string(JSON.stringify(d)))
			for hd: Dictionary in held:
				var c2 := JunkCube.from_dict(JSON.parse_string(JSON.stringify(hd)))
				released_vol += float(c2.info.get("volume", 0.0))
				released_value += c2.value.to_float()
				bales += 1
				c2.free()
			reloaded += 1
	var left := _volume_in(b)
	var store_sum := _sum(b.to_dict()["store"])
	var out := {"fed": fed, "released": released_vol, "left": left, "store_sum": store_sum,
		"fill": float(b.to_dict()["fill"]), "bales": bales, "reloads": reloaded,
		"value": released_value, "fed_value": fed_value}
	b.free()
	return out


func test_mass_conserved_with_variable_capacity_and_reloads() -> void:
	var worst := 0.0
	var runs := 0
	var all_bales := 0
	var all_reloads := 0
	for s: int in range(1, 21):
		for rl: bool in [false, true]:
			var r := _run(8600 + s, rl)
			runs += 1
			all_bales += int(r["bales"])
			all_reloads += int(r["reloads"])
			var gap: float = absf(float(r["fed"]) - float(r["released"]) - float(r["left"]))
			worst = maxf(worst, gap)
			assert_almost_eq(float(r["fed"]), float(r["released"]) + float(r["left"]), 1e-3,
				"seed %d reload=%s: fed %.4f vs out %.4f + left %.4f" % [8600 + s, rl, r["fed"], r["released"], r["left"]])
			assert_almost_eq(float(r["fill"]), float(r["store_sum"]), 1e-3, "store_fill matches the store's contents")
	gut.p("O086 mass: " + str(runs) + " runs, " + str(all_bales) + " bales, " + str(all_reloads) + " reloads, worst gap " + str(worst))
	assert_gt(all_bales, 100)
	assert_gt(all_reloads, 50)


## The auto-baler's bales are graded perfect=false, but evaluate_cube already applied the
## Perfect multiplier (x1.5) to their value when the chamber held a full bale.
func test_station_bale_paid_perfect_but_shown_plain() -> void:
	var b := _new_baler({"bale_capacity": 14.0, "press_time": 1.0, "output_limit": 1000})
	b.accept({"metal": 9.0, "plastic": 5.0}, Vector3.ZERO)
	b._physics_process(1.0 / 60.0)
	assert_eq(b.phase, "press")
	var info: Dictionary = b._bale_info
	assert_false(bool(info["perfect"]), "shown as not Perfect")
	assert_almost_eq(float(info["press_mult"]), 1.5, 1e-6, "but paid with the Perfect multiplier")
	var plain := _base_value({"metal": 9.0, "plastic": 5.0}) * 0.85
	assert_almost_eq((info["value"] as BigNum).to_float(), plain * 1.5, 1e-3)
	b.free()


## Reload while a partial (timed-out) bale is mid-stroke: its junk goes back to the chamber and
## joins later junk in a full bale, which then earns the hidden x1.5. Same mass, more money.
func test_reload_mid_partial_press_changes_value_not_mass() -> void:
	var over := {"bale_capacity": 14.0, "press_time": 1.0, "output_limit": 1000}
	var b := _new_baler(over)
	b.accept({"metal": 7.0}, Vector3.ZERO)  # 50%: presses only after the idle wait
	var t := 0
	while b.phase != "press" and t < 2000:
		b._physics_process(1.0 / 60.0)
		t += 1
	assert_eq(b.phase, "press")
	var partial: float = (b._bale_info["value"] as BigNum).to_float()
	assert_false(bool(b._bale_info["perfect"]))
	var d := b.to_dict()
	b.free()
	assert_almost_eq(float(d["fill"]), 7.0, 1e-6, "mid-stroke junk saved back to the chamber")
	var b2 := _new_baler(over)
	b2.restore(d)
	b2.accept({"metal": 7.0}, Vector3.ZERO)
	b2._physics_process(1.0 / 60.0)
	assert_eq(b2.phase, "press")
	var merged: float = (b2._bale_info["value"] as BigNum).to_float()
	gut.p("O086 partial 7.0 metal = %.3f; after reload merged 14.0 = %.3f (2x partial = %.3f)" % [partial, merged, partial * 2.0])
	assert_almost_eq(merged, partial * 2.0 * 1.5, 1e-3, "the merged bale earns x1.5 on the same junk")
	b2.free()


## Latent: with a new bale already made while the previous one still rides the eject ramp,
## held_dicts() saves only one of them (the early return). Unreachable at max Baler Hydraulics
## (x3.0: the next bale is made 0.59 * 1.67 s = 0.98 s after eject, the ramp takes 0.7 s).
func test_held_dicts_keeps_both_bales_when_they_overlap() -> void:
	var b := _new_baler({"bale_capacity": 14.0, "press_time": 1.0, "output_limit": 1000})
	var one := JunkCube.create(BigNum.from_float(10.0), {"volume": 14.0, "fill": 1.0})
	var two := JunkCube.create(BigNum.from_float(11.0), {"volume": 14.0, "fill": 1.0})
	b.add_child(one)
	b.add_child(two)
	one.claimed = true
	b._ejecting = one
	b._bale = two
	var n := b.held_dicts().size()
	gut.p("O086 held_dicts with bale + ejecting: %d record(s)" % n)
	assert_eq(n, 1, "base behaviour: the riding bale is not saved (flip to 2 with the diff)")
	b.free()


## The longest legal ramp overlap at max hydraulics: the next bale exists only after the old one left.
func test_no_overlap_at_max_hydraulics() -> void:
	GameState.upgrades["baler_speed"] = int(Economy.upgrade_defs["baler_speed"].get("max_level", 10))
	var mult := Stations.baler_mult()
	var dur := 5.0 / mult
	var gap := (1.0 - 0.86) * dur + 0.45 * dur
	gut.p("O086 hydraulics x%.2f: next bale %.2f s after eject, ramp 0.70 s" % [mult, gap])
	assert_gt(gap, 0.7)


## Lumi's chest: save mid-press (contents still in the chest) and Continue press the same bale.
func test_chest_reload_mid_press_same_bale() -> void:
	var cap := 12.0
	var c := Compartment.new()
	c.add("metal", 6.0)
	c.add("glass", 5.0)
	var before := Economy.evaluate_cube(c.contents, cap)
	var c2 := Compartment.new()
	c2.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	var after := Economy.evaluate_cube(c2.contents, cap)
	assert_almost_eq((before["value"] as BigNum).to_float(), (after["value"] as BigNum).to_float(), 1e-6)
	assert_eq(before["perfect"], after["perfect"])
	assert_eq(before["dominant"], after["dominant"])


## A bale's identity after Continue: value, volume, dominant (sorting credit key), grade.
func test_bale_record_round_trip() -> void:
	var info := Economy.evaluate_cube({"metal": 8.0, "plastic": 3.0}, 12.0)
	var cube := JunkCube.create(info["value"], info)
	add_child(cube)
	var d: Dictionary = JSON.parse_string(JSON.stringify(cube.to_dict()))
	var back := JunkCube.from_dict(d)
	assert_almost_eq(back.value.to_float(), cube.value.to_float(), 1e-6)
	assert_almost_eq(float(back.info["volume"]), 11.0, 1e-6)
	assert_eq(str(back.info["dominant"]), "metal")
	assert_eq(back.info["perfect"], info["perfect"])
	gut.p("O086 not kept across Continue: press_mult, penalized, streak_bonus (value already includes them)")
	assert_false(back.info.has("penalized"))
	cube.free()
	back.free()


## Recycler: the same junk pressed as one full bale or as N small bales. The flat
## parts_per_bale * (0.5 + clamp(fill, 0.25)) term pays per bale, not per volume.
func test_recycler_pays_more_parts_for_split_bales() -> void:
	var r := Recycler.new()
	var cap := 12.0
	var total := 12.0
	var rows: Array[String] = []
	var one_bale := 0.0
	for n: int in [1, 2, 4, 6, 10]:
		var parts := 0.0
		var cubes := 0.0
		for i: int in n:
			var info := Economy.evaluate_cube({"metal": total / n}, cap)
			var bale := JunkCube.create(info["value"], info)
			r.queue.append(bale)
			var got := r.recycle(bale)
			parts += float(got["parts"])
			cubes += (got["cubes"] as BigNum).to_float()
		if n == 1:
			one_bale = parts
		rows.append("%d bale(s) of %.2f metal: %.1f Parts, %.2f cubes" % [n, total / n, parts, cubes])
	for row: String in rows:
		gut.p("O086 recycler " + row)
	# 10 single-bite bales of the same 12 units:
	var ten := 0.0
	for i: int in 10:
		var info2 := Economy.evaluate_cube({"metal": 1.2}, cap)
		var bale2 := JunkCube.create(info2["value"], info2)
		r.queue.append(bale2)
		ten += float(r.recycle(bale2)["parts"])
	assert_gt(ten, one_bale * 2.5, "splitting 12 metal into 10 bales pays > 2.5x the Parts (base behaviour)")
	r.free()
