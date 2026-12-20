extends GutTest
## O046: two cleaners and Lumi claim the final piece of a block at once.
## docs/opus/O046.md, tools/opus/o046/final_race.gd.

const Race := preload("res://tools/opus/o046/final_race.gd")

var _g: SphereGrid
var _t: SphereTerrain
var _world_state: Dictionary


func before_all() -> void:
	var gt: Array = Race.new_globe()
	_g = gt[0]
	_t = gt[1]


func before_each() -> void:
	_world_state = GameState.world.duplicate(true)


func after_each() -> void:
	GameState.world = _world_state


func _race(p: Dictionary) -> Dictionary:
	var r := Race.new(_g, _t, self)
	return r.run(p)


## Visible robots: Lumi scoops the block a robot is sweeping, at 10 points of
## its work and in both orders within a frame. Exactly one completion, the
## junk conserved, the robot hub log credits only a block a robot finished,
## no claim left. The second robot's order for the same block is refused.
func test_near_race_is_exact() -> void:
	for s: int in [1, 2]:
		for pre: float in [0.6, 0.93]:
			var base := _race({"seed": s, "pre": pre})
			assert_eq(base["faults"], [], "seed %d pre %.2f alone" % [s, pre])
			assert_false(bool(base["second"]), "a second cleaner cannot take a claimed block")
			var fin: float = float(base["finish_t"])
			var by_lumi := 0
			for k: int in 6:
				for first: bool in [true, false]:
					var r := _race({"seed": s, "pre": pre, "lumi_at": fin * float(k) / 5.0, "lumi_first": first})
					assert_eq(r["faults"], [], "seed %d pre %.2f Lumi at %.1f s" % [s, pre, fin * float(k) / 5.0])
					if bool(r["by_lumi"]):
						by_lumi += 1
			assert_gt(by_lumi, 0, "Lumi took the final piece in some races")


## Defect 1 (minimal): an off-screen robot works the block (its account is
## ahead of the pieces it removed), Lumi takes the final piece. _think erases
## the account and the robot is never paid for pieces it already removed.
func test_far_account_lost_when_lumi_finishes() -> void:
	var p := {"near": false, "seed": 3, "pre": 0.6, "lumi_at": 33.1851851851847, "lumi_first": false}
	var r := _race(p)
	assert_true(bool(r["by_lumi"]))
	var lost: float = float(r["units_start"]) - float(r["robot_units"]) - float(r["lumi_units"]) - float(r["crumbs"])
	assert_almost_eq(lost, 0.7491, 0.002, "base 6762a034 loses 0.75 junk units")
	p["fixed"] = true
	var f := _race(p)
	assert_eq(f["faults"], [], "prototype: conserved")


## Defect 2 (minimal): no Lumi at all. Lumi walks in and out of range while a
## robot sweeps; each promotion drops a negative account (paid for junk still
## lying), and the near sweep pays that piece again.
func test_promotion_pays_prepaid_junk_twice() -> void:
	var p := {"near": false, "flip_every": 3.3, "seed": 3, "pre": 0.6}
	var r := _race(p)
	var extra: float = float(r["robot_units"]) + float(r["crumbs"]) - float(r["units_start"])
	assert_almost_eq(extra, 0.1479, 0.002, "base 6762a034 pays 0.15 junk units twice")
	p["fixed"] = true
	var f := _race(p)
	assert_eq(f["faults"], [], "prototype: conserved")


## Both defects across seeds, in a few minutes: faults on the base, none with the prototype.
func test_matrix_base_vs_prototype() -> void:
	var base_bad := 0
	var fix_bad := 0
	for v: Dictionary in [{"near": false}, {"near": true, "flip_every": 2.0}]:
		for s: int in [1, 4]:
			var p: Dictionary = v.duplicate()
			p["seed"] = s
			p["pre"] = 0.6
			var fin: float = float(_race(p)["finish_t"])
			for k: int in 4:
				var q: Dictionary = p.duplicate()
				q["lumi_at"] = fin * float(k) / 3.0
				if not (_race(q)["faults"] as Array).is_empty():
					base_bad += 1
				q["fixed"] = true
				var f := _race(q)
				if not (f["faults"] as Array).is_empty():
					fix_bad += 1
					print("[o046] prototype fault ", q, f["faults"])
	print("[o046] matrix base faulty=%d prototype faulty=%d of 16" % [base_bad, fix_bad])
	assert_gt(base_bad, 0)
	assert_eq(fix_bad, 0)


## Full matrix (1,440 races, ~6 min): O046_FULL=1, add O046_FIXED=1 for the prototype.
func test_variants() -> void:
	if OS.get_environment("O046_FULL") == "":
		pass_test("set O046_FULL=1 for the full matrix")
		return
	var fixed: bool = OS.get_environment("O046_FIXED") != ""
	var n := 0
	var bad := 0
	for v: Dictionary in [{"near": false}, {"near": true, "flip_every": 2.0}, {"near": false, "flip_every": 3.3}, {"near": true, "reload_at": 15.0}, {"near": false, "reload_at": 9.0}, {"near": true, "tier": 3}]:
		for s: int in [1, 2, 3, 4]:
			for pre: float in [0.6, 0.85, 0.93]:
				var p: Dictionary = v.duplicate()
				p["seed"] = s
				p["pre"] = pre
				p["fixed"] = fixed
				var base := _race(p)
				var fin: float = float(base["finish_t"])
				if not (base["faults"] as Array).is_empty():
					bad += 1
					print("[o046] FAULT base %s %s" % [p, base["faults"]])
				for k: int in 10:
					for first: bool in [true, false]:
						var q: Dictionary = p.duplicate()
						q["lumi_at"] = maxf(0.0, fin * float(k) / 9.0)
						q["lumi_first"] = first
						var r := _race(q)
						n += 1
						if not (r["faults"] as Array).is_empty():
							bad += 1
							print("[o046] FAULT %s lumi=%s %s" % [q, r["by_lumi"], r["faults"]])
	print("[o046] variants runs=%d faulty=%d" % [n, bad])
	assert_eq(bad, 0)


func test_sweep() -> void:
	if OS.get_environment("O046_FULL") == "":
		pass_test("set O046_FULL=1")
		return
	var n := 0
	var bad := 0
	for near: bool in [true]:
		for s: int in [1]:
			for keep: float in [0.6, 0.85]:
				var base := _race({"seed": s, "near": near, "pre": keep})
				var fin: float = float(base["finish_t"])
				print("[o046] base near=%s seed=%d keep=%.2f finish=%.2f second=%s faults=%s" % [near, s, keep, fin, base["second"], base["faults"]])
				for k: int in 16:
					for first: bool in [true, false]:
						var at: float = maxf(0.0, fin * float(k) / 15.0)
						var r := _race({"seed": s, "near": near, "pre": keep, "lumi_at": at, "lumi_first": first})
						n += 1
						if k % 4 == 0:
							print("[o046] run near=%s s=%d keep=%.2f at=%.2f first=%s -> lumi=%s lt=%.2f lu=%.3f ru=%.3f cr=%.3f start=%.3f fin=%.2f rc=%.0f" % [near, s, keep, at, first, r["by_lumi"], r["lumi_t"], r["lumi_units"], r["robot_units"], r["crumbs"], r["units_start"], r["finish_t"], r["robot_cells"]])
						if not (r["faults"] as Array).is_empty():
							bad += 1
							print("[o046] FAULT near=%s seed=%d keep=%.2f at=%.2f first=%s lumi=%s %s" % [near, s, keep, at, first, r["by_lumi"], r["faults"]])
	print("[o046] runs=%d faulty=%d" % [n, bad])
	assert_eq(bad, 0)


func test_trace() -> void:
	if OS.get_environment("O046_TRACE") == "":
		pass_test("set O046_TRACE")
		return
	var p: Dictionary = JSON.parse_string(OS.get_environment("O046_TRACE"))
	p["trace"] = true
	for k: String in ["seed"]:
		if p.has(k):
			p[k] = int(p[k])
	var r := _race(p)
	print("[o046] trace result ", r)
	pass_test("trace")
