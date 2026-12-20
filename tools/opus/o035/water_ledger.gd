extends RefCounted
## O035: the probe body (tools/opus/o035/water_probe.gd loads it once the game is up, so the
## SceneTree script itself names no game class before the autoloads exist).

var _fails: int = 0


func _check(ok: bool, what: String) -> void:
	print("[o035] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func run(_so: Node, _t0: int) -> int:
	var g: Node = _so.get("globe")
	var w: Node = _so.get("w")
	var sm: Variant = g.get("site_manager")
	var cells: SphereCells = g.get("cells")
	var pid: String = str(g.get("planet_id"))
	var k_planet: int = Homeward.planet_index(pid)
	var fleet: Fleet = w.get("fleet")
	var patch: Patch = w.get("patch")
	print("[o035] world up in %d ms planet=%s k=%d cells=%d hubs=%d all_regions=%s" % [Time.get_ticks_msec() - _t0, pid, k_planet, cells.n, (sm.get("sites") as Array).size(), str(sm.call("all_regions_count"))])

	# 1. ledger
	var water: int = 0
	var wdirty: int = 0
	var left: float = SphereCells.CLEAN_LEFT
	for c: int in cells.n:
		if cells.state[c] == 5:
			water += 1
			if cells.junk[c] > left:
				wdirty += 1
	var regions: Array = sm.get("regions")
	var reg_w: int = 0
	var reg_wd: int = 0
	var seen: Dictionary = {}
	var per_hub: Array = []
	for i: int in regions.size():
		var hw: int = 0
		for c: int in (regions[i] as PackedInt32Array):
			if cells.state[c] == 5 and cells.junk[c] > left:
				hw += 1
				if not seen.has(c):
					seen[c] = true
					reg_wd += 1
			if cells.state[c] == 5 and not seen.has(-c - 1):
				seen[-c - 1] = true
				reg_w += 1
		per_hub.append(hw)
	var pc0: Vector2i = sm.call("planet_counts")
	print("[o035] ledger water=%d water_dirty=%d region_water=%d region_water_dirty=%d per_hub_dirty_water=%s counted_land=%d clean_land=%d pct=%.4f" % [water, wdirty, reg_w, reg_wd, str(per_hub), pc0.y, pc0.x, float(pc0.x) / maxf(1.0, pc0.y)])

	# Campaign landings run the planet env (HomewardDirector); a dev --orbit-planet run on a
	# Verdance campaign does not. FIXTURE: run it as the campaign would (Tidewell: hover_water).
	var envp: String = "res://planet/planets/%s/env.gd" % pid
	if pid != "verdance" and ResourceLoader.exists(envp) and not w.has_meta("planet_env_applied"):
		w.set_meta("planet_env_applied", true)
		(load(envp) as GDScript).call("apply", w, w.get("field"), Frontiers.def(Frontiers.world_kind(w)))
	print("[o035] env: tower_tier=%d bench_tier=%d bay_block='%s' tower_node=%s tower_listed=%s tower_cost=%s" % [SignalTower.tier(), BenchTiers.tier(), BenchTiers.block_reason(w), str(w.get_node_or_null("SignalTower") != null), str(HubBuilds.listed(w, "signal_tower")), str(SignalTower.next_cost())])

	# 2. tools as landed (no fixture)
	print("[o035] landed: %s=%s parts=%s skimmer_rig=%s bay_home=%s hover_jets lvl=%d unlocked=%s reason='%s' cost=%s lumi_hover=%s world_hover=%s" % [
		Currencies.local_unit(), GameState.get_currency("cubes").to_string(), GameState.get_currency("parts").to_string(),
		str(Research.has("skimmer_rig")), str(BotBay.built()), GameState.level_of("hover_jets"), str(Economy.is_unlocked("hover_jets")),
		Economy.lock_reason("hover_jets"), Economy.upgrade_cost("hover_jets").to_string(), str(patch.can_hover_water()), str(w.has_meta("hover_water"))])
	for t: String in ["skimmer", "dredger"]:
		print("[o035] landed build %s: reason='%s' lock_text='%s' cost=%s parts=%s allowed_here=%s" % [t, fleet.build_block_reason(t), Research.robot_lock_text(t) if not Research.robot_unlocked(t) else "", fleet.build_cost(t).to_string(), fleet.build_parts(t).to_string(), str(PlanetRobots.allowed_here(t))])

	# 3. arrival kit (fixture) then broke
	if k_planet > 0:
		Homeward.apply_kit(Homeward.arrival_kit(k_planet))
	print("[o035] arrival(k=%d): %s=%s parts=%s skimmer_rig=%s haul_rig=%s" % [k_planet, Currencies.local_unit(), GameState.get_currency("cubes").to_string(), GameState.get_currency("parts").to_string(), str(Research.has("skimmer_rig")), str(Research.has("haul_rig"))])
	for t: String in ["skimmer", "dredger"]:
		print("[o035] arrival build %s: reason='%s'" % [t, fleet.build_block_reason(t)])
	GameState.spend("cubes", GameState.get_currency("cubes"))
	GameState.spend("parts", GameState.get_currency("parts"))
	for t: String in ["skimmer", "dredger"]:
		print("[o035] broke build %s: reason='%s'" % [t, fleet.build_block_reason(t)])
	print("[o035] broke hover_jets unlocked=%s reason='%s' affordable=%s" % [str(Economy.is_unlocked("hover_jets")), Economy.lock_reason("hover_jets"), str(GameState.can_afford("cubes", Economy.upgrade_cost("hover_jets")))])

	# 4. water-only end state (fixture): every land cell clean, water untouched
	var junk0: PackedFloat32Array = cells.junk.duplicate()
	var state0: PackedByteArray = cells.state.duplicate()
	for c: int in cells.n:
		if cells.state[c] == 5:
			continue
		cells.junk[c] = 0.0
		if cells.state[c] == 0:
			cells.state[c] = 1  # PlanetData.State.CLEAN
	cells.refresh_all()
	var wdirty2: int = 0
	for c: int in cells.n:
		if cells.state[c] == 5 and cells.junk[c] > left:
			wdirty2 += 1
	var pc1: Vector2i = sm.call("planet_counts")
	var pf: float = float(sm.call("planet_fraction"))
	var cf: float = cells.clean_fraction()
	var hf: float = Homeward.hud_fraction(false)
	var lp: float = Homeward.leave_pct(k_planet)
	print("[o035] water-only: water_dirty=%d planet_counts=%s planet_fraction=%.4f clean_fraction=%.4f hud_fraction=%.4f leave_pct=%.2f" % [wdirty2, str(pc1), pf, cf, hf, lp])
	_check(wdirty2 == wdirty and wdirty2 > 0 or wdirty == 0, "water junk untouched by the land fixture (%d dirty water cells)" % wdirty2)
	_check(is_equal_approx(pf, 1.0), "planet % reaches 100% with only water left")
	_check(is_equal_approx(cf, 1.0), "whole-globe share reaches 100% with only water left")
	_check(hf < 0.0 or pf >= lp, "leave gate %.0f%% met with only water left" % (lp * 100.0))
	cells.junk = junk0
	cells.state = state0
	cells.refresh_all()
	print("[o035] RESULT planet=%s fail=%d (%d ms)" % [pid, _fails, Time.get_ticks_msec() - _t0])
	return _fails
