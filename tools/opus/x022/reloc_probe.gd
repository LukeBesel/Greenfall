extends GutTest
## X022 (from O246 fleet_probe.gd): the same start, idle robot-minutes and the relocation rule (X022_RULE=1). SYNTHETIC FLEET INJECTION:
## robots are spawned straight into the crew (crew.spawn), not hired, built or paid for. Live
## balance is unchanged: no data file, price or rate is touched.
##
## Ground: the real Verdance planet (seed 4471) with the carved Wend and Bellford's banks
## (tools/opus/o246/bank_fixture.gd, from O154/O043/F110/F036), the planet's own junk per cell
## (PlanetData.junk, as OrbitPlanet loads it), the bridge repaired, and every planet site in
## crew.hubs (as SphereCrewDev.install). Fleet: half Scoopies, half Haul Bugs, tier 0, spread
## evenly over six bases: the home pad and the five sites nearest to it (the local baseline in
## docs/OPUS_REPLY.md af9de09 was 8 Scoopies + 8 Haul Bugs on six bases). Far records only
## (headless, no bodies), the crew's own tick.
##
## Reported per size (mean over seeds):
##   net clean hexes per game minute (cells of the six regions dirty at the start and clean now),
##     overall and in the last 15 minutes;
##   hauling backlog: bales lying (mean, max, at the end) and bales on forks;
##   idle seconds per job: cleaner seconds with no job / cells finished; same for haulers / bales hauled;
##   job distribution: cells per cleaner (min, median, max, Gini), cells per base, bales per hauler;
##   wall time per game minute (the cost of the run, not of the game).
## Run: tools/opus/x022/run.sh TAG SIZE RULE [STEP] [MIN]  (or X022_SIZES=196 X022_MIN=90 X022_SEEDS=1 X022_RULE=1 godot --headless --path . \
##        -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/x022/reloc_probe.gd -gexit)

const Fixture := preload("res://tools/opus/x022/bank_fixture.gd")
var STEP := 0.5
const BASES := 6


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


static func gini(xs: Array) -> float:
	var v: Array = xs.duplicate()
	v.sort()
	var n := v.size()
	if n == 0:
		return 0.0
	var s := 0.0
	var w := 0.0
	for i: int in n:
		s += float(v[i])
		w += float(i + 1) * float(v[i])
	return 0.0 if s <= 0.0 else (2.0 * w) / (float(n) * s) - float(n + 1) / float(n)


func one(size: int, run_seed: int, minutes: float) -> Dictionary:
	seed(run_seed)
	var flags := GameState.flags
	var stats := GameState.stats
	var cur := GameState.currencies
	GameState.flags = {Bellford.FLAG_FIXED: true}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	var fx := Fixture.new()
	fx.build(self)
	fx.town.bridge.set_fixed(true, false)
	var g := fx.globe.grid
	fx.globe.cells.junk = fx.globe.planet.junk.duplicate()
	var crew := fx.crew(self)
	crew.hubs = PackedInt32Array(fx.globe.planet.hubs)
	crew.relocate = env("X022_RULE", "0") == "1"
	if env("X022_TURNS", "") != "":
		crew.far_turns = int(env("X022_TURNS", "4"))
	var idle_m := {"clean": 0.0, "haul": 0.0}
	var idle_m_last30 := {"clean": 0.0, "haul": 0.0}
	var first_reloc := -1.0
	var idle_curve: Array = []
	var home := fx.home
	var bases: Array[int] = [home]
	var others: Array = Array(fx.globe.planet.hubs).filter(func(h: int) -> bool: return h != home)
	others.sort_custom(func(a: int, b: int) -> bool: return g.distance_m(a, home) < g.distance_m(b, home))
	for h: int in others.slice(0, BASES - 1):
		bases.append(h)
	for h: int in bases:
		crew.depot_points[h] = g.centers[h]
		for c: int in g.cells_around(h, 6):
			if g.distance_m(c, h) <= 80.0 and fx.globe.cells.state[c] == 0:
				fx.globe.cells.set_junk(c, 0.0)  # each yard's Lift I clearing
	# The six regions' cells, and which base each belongs to.
	var lim := crew.region_m() + 60.0
	var region := {}
	for h: int in bases:
		for c: int in g.cells_within(g.centers[h], lim):
			if fx.globe.cells.state[c] == 0 and crew._zone_reaches(h, c, lim) and crew.nearest_hub(g.centers[c]) == h:
				region[c] = h
	var dirty0 := 0
	for c: int in region:
		if fx.globe.cells.is_dirty(c):
			dirty0 += 1
	# Synthetic fleet: half cleaners, half haulers, round-robin over the bases.
	var per_base: Array[int] = []
	for i: int in size:
		# Pairs (one cleaner, one hauler) round-robin over the bases: every base gets both kinds.
		var h: int = bases[(i / 2) % BASES]
		var ring := g.cells_around(h, 1)
		crew.spawn("scoopie" if i % 2 == 0 else "haulbug", 0, ring[(i / (2 * BASES)) % ring.size()], h)
	var cleaned := {}
	var cleaned_all := {}
	crew.cell_cleaned.connect(func(c: int) -> void:
		cleaned_all[c] = true
		if region.has(c):
			cleaned[c] = true)
	var idle := {}
	var idle_why := {}
	var bales_sum := 0.0
	var bales_max := 0
	var samples := 0
	var curve: Array = []
	var t := 0.0
	var t_wall := Time.get_ticks_msec()
	var limit := minutes * 60.0
	var mark_45 := -1
	var every := maxi(1, int(round(0.5 / STEP)))
	var n_tick := 0
	while t < limit:
		crew.tick(STEP)
		t += STEP
		n_tick += 1
		if first_reloc < 0.0 and crew.relocations > 0:
			first_reloc = t
		if n_tick % every != 0:
			continue
		var idle_now := 0
		for u: Dictionary in crew.units:
			var key := str(u.name)
			var busy := int(u.job) >= 0 or str(u.mode) not in ["idle"] or not (u.carry as Array).is_empty()
			if not busy:
				idle_now += 1
				var rl := str(u.role)
				if idle_m.has(rl):
					idle_m[rl] += 0.5 / 60.0
					if t > limit - 1800.0:
						idle_m_last30[rl] += 0.5 / 60.0
				idle[key] = float(idle.get(key, 0.0)) + 0.5
				if str(u.role) == "clean":
					var hw: Dictionary = idle_why.get(int(u.hub), {})
					var why := str(u.get("idle", ""))
					hw[why] = float(hw.get(why, 0.0)) + 0.5
					idle_why[int(u.hub)] = hw
		if int(round(t * 2.0)) % 1200 == 0:
			idle_curve.append([int(round(t / 60.0)), idle_now, crew.relocations])
		if int(round(t * 2.0)) % 20 == 0:
			samples += 1
			bales_sum += crew.bales.size()
			bales_max = maxi(bales_max, crew.bales.size())
		if mark_45 < 0 and t >= limit - 15.0 * 60.0:
			mark_45 = cleaned.size()
		if int(round(t * 2.0)) % 1200 == 0:
			curve.append([int(t / 60.0), cleaned.size(), crew.bales.size(), cleaned_all.size()])
	var wall_s := (Time.get_ticks_msec() - t_wall) / 1000.0
	if OS.has_environment("X022_DEBUG"):
		for u: Dictionary in crew.units:
			print("[o246dbg] %s %s hub %d mode %s job %d bale %d idle '%s' carry %d" % [u.name, u.role, int(u.hub), u.mode, int(u.job), int(u.bale), str(u.get("idle", "")), (u.carry as Array).size()])
		for b: Dictionary in crew.bales.slice(0, 5):
			print("[o246dbg] bale %s cell %d near hub %d can_pick %s" % [str(b.get("id")), int(b.cell), crew.nearest_hub(g.centers[int(b.cell)]), str(crew.can_pick_up_bale(crew.nearest_hub(g.centers[int(b.cell)]), int(b.cell)))])
	var cells_per: Array = []
	var bales_per: Array = []
	var idle_clean := 0.0
	var idle_haul := 0.0
	var jobs_clean := 0.0
	var jobs_haul := 0.0
	var forks := 0
	for u: Dictionary in crew.units:
		var lg: Dictionary = u["log"]
		if str(u.role) == "clean":
			cells_per.append(float(lg.get("cells", 0.0)))
			idle_clean += float(idle.get(str(u.name), 0.0))
			jobs_clean += float(lg.get("cells", 0.0))
		elif str(u.role) == "haul":
			bales_per.append(float(lg.get("hauled", 0.0)))
			idle_haul += float(idle.get(str(u.name), 0.0))
			jobs_haul += float(lg.get("hauled", 0.0))
			forks += (u.carry as Array).size()
	# Per base: cleaners, their cells, their idle seconds, and the idle reasons heard.
	var base_stat := {}
	for u: Dictionary in crew.units:
		if str(u.role) != "clean":
			continue
		var h := int(u.hub)
		if not base_stat.has(h):
			base_stat[h] = {"n": 0, "cells": 0.0, "idle_s": 0.0}
		base_stat[h]["n"] += 1
		base_stat[h]["cells"] += float(u["log"].get("cells", 0.0))
		base_stat[h]["idle_s"] += float(idle.get(str(u.name), 0.0))
	var reg_n := {}
	var reg_dirty := {}
	for c: int in region:
		reg_n[region[c]] = int(reg_n.get(region[c], 0)) + 1
		if fx.globe.cells.is_dirty(c):
			reg_dirty[region[c]] = int(reg_dirty.get(region[c], 0)) + 1
	var base_rows: Array = []
	for h: int in bases:
		var pb: Dictionary = base_stat.get(h, {"n": 0, "cells": 0.0, "idle_s": 0.0})
		base_rows.append([int(pb["n"]), int(pb["cells"]), int(pb["idle_s"]), str(idle_why.get(h, {})), int(reg_n.get(h, 0)), int(reg_dirty.get(h, 0)), int(round(g.distance_m(h, home)))])
	var by_base := {}
	for c: int in cleaned:
		by_base[region[c]] = int(by_base.get(region[c], 0)) + 1
	var base_counts: Array = []
	for h: int in bases:
		base_counts.append(int(by_base.get(h, 0)))
	cells_per.sort()
	var made := 0
	for u: Dictionary in crew.units:
		made += int(float(u["log"].get("bales", 0.0)))
	var out := {
		"size": size, "seed": run_seed, "region": region.size(), "dirty0": dirty0, "net": cleaned.size(), "net_all": cleaned_all.size(), "all_per_min": cleaned_all.size() / minutes,
		"per_min": cleaned.size() / minutes, "last15_per_min": (cleaned.size() - mark_45) / 15.0,
		"bales_mean": bales_sum / maxf(1.0, samples), "bales_max": bales_max, "bales_end": crew.bales.size(), "forks_end": forks,
		"bales_made": made, "bales_hauled": int(jobs_haul),
		"idle_per_cell": idle_clean / maxf(1.0, jobs_clean), "idle_per_bale": idle_haul / maxf(1.0, jobs_haul),
		"cells_min": cells_per[0] if not cells_per.is_empty() else 0.0, "cells_med": cells_per[cells_per.size() / 2] if not cells_per.is_empty() else 0.0,
		"cells_max": cells_per[-1] if not cells_per.is_empty() else 0.0, "gini": gini(cells_per), "haul_gini": gini(bales_per),
		"by_base": base_counts, "base_rows": base_rows, "wall_per_min": wall_s / minutes, "curve": curve,
		"units": crew.units.size()}
	var before: Array = []
	var hub_n0 := {}
	for u: Dictionary in crew.units:
		before.append("%s|%s|%d" % [u.name, u.type, int(u.hub)])
		hub_n0[int(u.hub)] = int(hub_n0.get(int(u.hub), 0)) + 1
	var saved: Variant = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(saved)
	var after: Array = []
	var names := {}
	var dup := 0
	var hub_n1 := {}
	for u: Dictionary in crew.units:
		after.append("%s|%s|%d" % [u.name, u.type, int(u.hub)])
		if names.has(str(u.name)):
			dup += 1
		names[str(u.name)] = true
		hub_n1[int(u.hub)] = int(hub_n1.get(int(u.hub), 0)) + 1
	var lost := 0
	var left := {}
	for k: String in after:
		left[k] = int(left.get(k, 0)) + 1
	for k: String in before:
		if int(left.get(k, 0)) > 0:
			left[k] -= 1
		else:
			lost += 1
	var added := 0
	for k: Variant in left:
		added += int(left[k])
	out["reload"] = {"before": before.size(), "after": after.size(), "lost": lost, "added": added, "dup": dup, "hubs_equal": hub_n0 == hub_n1, "hubs": hub_n1}
	out["idle_robot_min"] = idle_m
	out["idle_robot_min_last30"] = idle_m_last30
	out["relocations"] = crew.relocations
	out["ride_robot_min"] = crew.reloc_ride_s / 60.0
	out["first_reloc_min"] = first_reloc / 60.0
	out["idle_curve"] = idle_curve
	out["rule"] = crew.relocate
	out["step"] = STEP
	out["turns"] = crew.far_turns
	crew.free()
	fx.free_all()
	GameState.flags = flags
	GameState.stats = stats
	GameState.currencies = cur
	return out


func test_fleet() -> void:
	STEP = float(env("X022_STEP", "0.5"))
	var minutes := float(env("X022_MIN", "60"))
	var seeds := int(env("X022_SEEDS", "2"))
	for s_txt: String in env("X022_SIZES", "16,48,98,196,392").split(","):
		var size := int(s_txt)
		for k: int in seeds:
			var o := one(size, int(env("X022_SEED0", "246")) + k, minutes)
			print("[x022] %s" % JSON.stringify(o))
	pass_test("measured")
