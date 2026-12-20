extends RefCounted
## O027 (docs/opus/O027.md): Haul Bug stress bench. Builds a fresh production SphereCrew on a given
## grid / cells copy / surface (a real planet's, from haul_stress.gd, or a test grid), spawns a
## crew of cleaners and Haul Bugs at one hub, advances it with SphereCrew.run_far (the far-record
## path the game uses for every robot away from Lumi) and keeps independent ledgers:
##   - every bale's birth, pickup and the value it carried (from crew.bales, not crew logs)
##   - every Haul Bug's time per mode and each delivery's load against its fork limit
##   - conservation: value pressed = value delivered + aboard + still lying
## Nothing here changes production code: only public fields and run_far are used.
## Loaded at runtime (no class_name) so a SceneTree probe can use it before autoloads compile.

var grid: SphereGrid
var src_cells: SphereCells
var surface: SphereSurface
var planet: String = "verdance"
var hubs: PackedInt32Array = PackedInt32Array()
var depots: Dictionary = {}
var depot_points: Dictionary = {}
var blocked: Dictionary = {}
var rings: int = -1
var crossing: Variant = null
var home_hub: int = -1
var crew_script: Script = null  # override (tests, experiments): a SphereCrew subclass
var crew_props: Dictionary = {}  # set on that crew before it runs


## cfg: {hub, cleaners, haulers, clean_type, clean_tier, haul_tier, seconds, step, keep (0..1 of
## dirty land kept dirty: < 1 = a sparse late map), seed, sample_s}
func run(cfg: Dictionary) -> Dictionary:
	var sd: int = int(cfg.get("seed", 1))
	seed(sd)  # _drop_bale and rescans use the global RNG
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var hub: int = int(cfg["hub"])
	var cells := SphereCells.new(src_cells.n)
	cells.junk = src_cells.junk.duplicate()
	cells.state = src_cells.state.duplicate()
	cells.flags = src_cells.flags.duplicate()
	cells.biome = src_cells.biome.duplicate()
	cells.level = src_cells.level.duplicate()
	var crew: SphereCrew = (crew_script.new() if crew_script else SphereCrew.new()) as SphereCrew
	crew.visuals = false
	for k: String in crew_props:
		crew.set(k, crew_props[k])
	crew.setup(grid, cells, null, surface, null, null, planet)
	if rings > 0:
		crew.rings = rings
	crew.hub_cell = home_hub if home_hub >= 0 else hub
	crew.depot_cell = int(depots.get(crew.hub_cell, crew.hub_cell))
	crew.hubs = hubs.duplicate() if not hubs.is_empty() else PackedInt32Array([hub])
	crew.depots = depots.duplicate()
	crew.depot_points = depot_points.duplicate()
	crew.blocked = blocked.duplicate()
	if crossing != null and hub == crew.hub_cell:
		crew.crossing = crossing
	# Sparse late map: clean all but `keep` of the region's dirty land (seeded).
	# Everything a cleaner of this hub may claim: the region disc (claim_dirty's limit is a
	# distance, so take a few rings more and filter by metres) plus a woken hub's survey ring.
	var lim_m: float = crew.region_m() + 60.0
	var region := PackedInt32Array()
	for c: int in grid.cells_around(hub, crew.rings + 6):
		if grid.distance_m(c, hub) < lim_m:
			region.append(c)
	var dirty0 := 0
	var keep: float = float(cfg.get("keep", 1.0))
	for c: int in region:
		if cells.is_dirty(c):
			if keep < 1.0 and rng.randf() >= keep:
				cells.set_junk(c, 0.0)
			else:
				dirty0 += 1
	# D1 check: paint an edge-connected strip of dirty land from the yard to `strip_out_m`.
	var strip: Array[int] = []
	var strip_out: float = float(cfg.get("strip_out_m", 0.0))
	if strip_out > 0.0:
		var c0: int = hub
		while grid.distance_m(c0, hub) < strip_out:
			var nxt := -1
			for nb: int in grid.neighbors(c0):
				if cells.state[nb] == 5 or blocked.has(nb) or strip.has(nb):
					continue
				if nxt < 0 or grid.distance_m(nb, hub) > grid.distance_m(nxt, hub):
					nxt = nb
			if nxt < 0 or grid.distance_m(nxt, hub) <= grid.distance_m(c0, hub):
				break
			c0 = nxt
			strip.append(c0)
		for sc: int in strip:
			if cells.state[sc] <= 1 and not cells.has_flag(sc, SphereCells.F_HUB):
				cells.set_state(sc, 0)  # a thinned (keep < 1) map cleaned it: dirty again
				cells.set_junk(sc, 1.0)
			if cells.is_dirty(sc):
				crew.set_zone_cell("clean", sc, true)
	var C: int = int(cfg.get("cleaners", 1))
	var H: int = int(cfg.get("haulers", 0))
	var around: PackedInt32Array = grid.cells_around(hub, 1)
	for i: int in C:
		crew.spawn(str(cfg.get("clean_type", "scoopie")), int(cfg.get("clean_tier", 0)), around[i % around.size()], hub)
	for i: int in H:
		crew.spawn("haulbug", int(cfg.get("haul_tier", 0)), around[(i + 3) % around.size()], hub)
	var cap := SphereRobotKinds.bale_limit("haulbug", int(cfg.get("haul_tier", 0)))
	var seconds: float = float(cfg.get("seconds", 3600.0))
	var step: float = float(cfg.get("step", 1.0))
	var sample_s: float = float(cfg.get("sample_s", 60.0))
	var tm: float = Hub.trade_mult()
	var cashed0: float = crew.cashed
	# --- ledgers
	var born: Dictionary = {}  # id -> [t, value, cell]
	var bale_dist: Array[float] = []  # straight metres from the hub's scale point at birth
	var haul_odo := 0.0  # metres the Haul Bugs drove
	var picked: Array[float] = []  # waits (s)
	var picked_value := 0.0
	var pressed_value := 0.0
	var mode_s: Dictionary = {}  # mode -> hauler-seconds
	var idle_with_work_s := 0.0  # a Haul Bug idle while a bale it could take lay waiting
	var empty_wait_s := 0.0
	var loads: Array[int] = []
	var prev_carry: Dictionary = {}
	var backlog_max := 0
	var series: Array = []
	var next_sample := 0.0
	var idle_reason: Dictionary = {}
	var claim_orphans := 0
	var stuck_s: Dictionary = {}  # name -> seconds without moving while not idle
	var last_dir: Dictionary = {}
	var max_stuck := 0.0
	var t := 0.0
	var wall0 := Time.get_ticks_msec()
	while t < seconds - 1e-6:
		crew.run_far(step, step)
		t += step
		# bales born / taken
		var live: Dictionary = {}
		for b: Dictionary in crew.bales:
			var id := int(b["id"])
			live[id] = true
			if not born.has(id):
				born[id] = [t, float(b["value"]), int(b["cell"])]
				pressed_value += float(b["value"])
				bale_dist.append(crew.drop_dir(hub).angle_to(b.get("dir", grid.centers[int(b["cell"])])) * surface.radius)
			if str(b["claimed"]) != "":
				var owner_ok := false
				for u: Dictionary in crew.units:
					if str(u["name"]) == str(b["claimed"]) and int(u["bale"]) == id:
						owner_ok = true
						break
				if not owner_ok:
					claim_orphans += 1
		for id: int in born.keys():
			if not live.has(id) and (born[id] as Array).size() == 3:
				picked.append(t - float(born[id][0]))
				picked_value += float(born[id][1])
				(born[id] as Array).append(t)
		backlog_max = maxi(backlog_max, crew.bales.size())
		var waiting_ok := crew.bales_waiting(hub, 1) > 0
		for u: Dictionary in crew.units:
			var nm := str(u["name"])
			var d: Vector3 = crew.unit_dir(u)
			if u["mode"] != "idle" and last_dir.has(nm) and (last_dir[nm] as Vector3).angle_to(d) * surface.radius < 0.01 and u["mode"] != "work" and u["mode"] != "refill":
				stuck_s[nm] = float(stuck_s.get(nm, 0.0)) + step
				max_stuck = maxf(max_stuck, float(stuck_s[nm]))
			else:
				stuck_s[nm] = 0.0
			if str(u["role"]) == "haul" and last_dir.has(nm):
				haul_odo += (last_dir[nm] as Vector3).angle_to(d) * surface.radius
			last_dir[nm] = d
			if str(u["role"]) != "haul":
				continue
			var m := str(u["mode"])
			mode_s[m] = float(mode_s.get(m, 0.0)) + step
			if m == "idle":
				idle_reason[str(u["idle"])] = float(idle_reason.get(str(u["idle"]), 0.0)) + step
				if waiting_ok:
					idle_with_work_s += step
				else:
					empty_wait_s += step
			var n_c := (u["carry"] as Array).size()
			var before: int = int(prev_carry.get(nm, 0))
			if n_c == 0 and before > 0:
				loads.append(before)
			prev_carry[nm] = n_c
		if float(cfg.get("trace_s", 0.0)) > 0.0 and fmod(t, float(cfg["trace_s"])) < step * 0.5 and t <= float(cfg.get("trace_until", 600.0)):
			for u: Dictionary in crew.units:
				var j: int = int(u["job"])
				print("[o027] TRACE t=%.0f %s %s mode=%s job=%d (%.0f m) at %.0f m carry=%d hopper=%.1f idle=%s" % [t, u["name"], u["role"], u["mode"], j,
					grid.distance_m(j, hub) if j >= 0 else -1.0, crew.unit_dir(u).angle_to(grid.centers[hub]) * surface.radius, (u["carry"] as Array).size(), float(u["hopper"]), str(u["idle"])])
		if t >= next_sample:
			next_sample += sample_s
			series.append([int(t), crew.bales.size(), crew.cells_cleaned()])
	# --- totals
	var aboard := 0.0
	var aboard_n := 0
	var bales_made := 0.0
	var hauled := 0.0
	var clean_idle := 0.0
	for u: Dictionary in crew.units:
		bales_made += float(u["log"]["bales"])
		hauled += float(u["log"]["hauled"])
		if str(u["role"]) != "haul":
			clean_idle += float(u["log"]["idle_s"])
		for v: float in u["carry"]:
			aboard += v
			aboard_n += 1
	var lying := 0.0
	var stranded := 0
	var oldest := 0.0
	for b: Dictionary in crew.bales:
		lying += float(b["value"])
		if not crew.can_haul(hub, int(b["cell"])):
			stranded += 1
		oldest = maxf(oldest, t - float(born[int(b["id"])][0]))
	var delivered := (crew.cashed - cashed0) / tm
	var strip_past := 0
	for sc: int in strip:
		if grid.distance_m(sc, hub) > crew.region_m() + 60.0 and not cells.is_dirty(sc):
			strip_past += 1
	picked.sort()
	bale_dist.sort()
	var dirty_left := 0
	for c: int in region:
		if cells.is_dirty(c):
			dirty_left += 1
	var mean_load := 0.0
	for l: int in loads:
		mean_load += l
	mean_load = mean_load / loads.size() if not loads.is_empty() else 0.0
	var hs := float(H) * t
	var res := {
		"planet": planet, "hub": hub, "C": C, "H": H, "clean_type": str(cfg.get("clean_type", "scoopie")),
		"clean_tier": int(cfg.get("clean_tier", 0)), "haul_tier": int(cfg.get("haul_tier", 0)), "cap": cap,
		"keep": keep, "seed": sd, "sim_s": t, "dirty0": dirty0, "dirty_left": dirty_left,
		"bales_made": int(bales_made), "bales_logged_born": born.size(), "picked": picked.size(), "hauled": int(hauled),
		"waiting_end": crew.bales.size(), "stranded_end": stranded, "backlog_max": backlog_max, "aboard_end": aboard_n,
		"wait_med_s": _q(picked, 0.5), "wait_p90_s": _q(picked, 0.9), "wait_max_s": _q(picked, 1.0), "oldest_waiting_s": oldest,
		"trips": loads.size(), "mean_load": mean_load, "fill": mean_load / cap if cap > 0 else 0.0,
		"haul_idle_frac": (float(mode_s.get("idle", 0.0)) / hs) if hs > 0 else 0.0,
		"haul_idle_with_work_frac": idle_with_work_s / hs if hs > 0 else 0.0,
		"haul_to_bale_frac": float(mode_s.get("to_bale", 0.0)) / hs if hs > 0 else 0.0,
		"haul_to_depot_frac": float(mode_s.get("to_depot", 0.0)) / hs if hs > 0 else 0.0,
		"idle_reason": idle_reason, "cleaner_idle_frac": clean_idle / maxf(1.0, float(C) * t),
		"claim_orphan_samples": claim_orphans, "max_stuck_s": max_stuck,
		"pressed_value": pressed_value, "picked_value": picked_value, "delivered_value": delivered,
		"aboard_value": aboard, "lying_value": lying,
		"conservation_err": pressed_value - (delivered + aboard + lying),
		"bales_per_min": hauled / (t / 60.0), "made_per_min": bales_made / (t / 60.0),
		"bale_dist_med_m": _q(bale_dist, 0.5), "bale_dist_p90_m": _q(bale_dist, 0.9), "haul_m_per_bale": haul_odo / maxf(1.0, hauled),
		"strip_cells": strip.size(), "strip_cleaned_past_limit": strip_past,
		"series": series, "wall_ms": Time.get_ticks_msec() - wall0,
	}
	crew.free()
	return res


static func _q(a: Array[float], q: float) -> float:
	if a.is_empty():
		return -1.0
	return a[clampi(int(ceil(q * a.size())) - 1, 0, a.size() - 1)]
