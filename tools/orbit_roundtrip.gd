class_name OrbitRoundtrip
extends RefCounted
## [orbB] Save/load round trip for the slice on the globe (tools/save_roundtrip.tscn with
## --orbit): builds state in one orbit slice, saves it to the round trip's slot, loads it into a
## second slice and compares. Grows with each ported system.


static func _snap(s: Node) -> Dictionary:
	var g: OrbitPlanet = (s.get("orbit") as SliceOrbit).globe
	var p: Patch = s.get("patch")
	var cd: Dictionary = g.cells.to_dict()
	s.set_meta("rt_cells", {"junk": g.cells.junk.duplicate(), "state": g.cells.state.duplicate(), "garden": _garden_sig(s), "frame": Engine.get_process_frames()})  # [v6qa] for FAIL-INFO
	var at: Array = g.to_dirh(p.global_position)
	var cubes: Array = []
	for n: Node in (s.get("_cubes_root") as Node).get_children():
		if n is JunkCube:
			var c: JunkCube = n
			var a: Array = g.to_dirh(c.global_position)
			cubes.append("%s %.4f,%.4f,%.4f" % [c.dominant_type() if c.has_method("dominant_type") else "", a[0], a[1], a[2]])
	cubes.sort()
	var bots: Array = []  # [orbC] the crew: type, tier, cargo (positions are checked with a tolerance)
	var crew: SphereCrew = (s.get("orbit") as SliceOrbit).crews.crew
	if crew:
		for u: Dictionary in crew.robots():
			bots.append("%s %s t%d hopper %.0f carry %d junk %.0f" % [u["name"], u["type"], int(u["tier"]), float(u["hopper"]), (u["carry"] as Array).size(), float(u["log"]["junk"])])
	return {
		"robots": bots,  # [orbC]
		"schema": int(GameState.orbit.get("schema", 0)),
		"cells_n": g.grid.cell_count(),
		"freq": "%d saved=%d %s" % [g.grid.freq, int(GameState.orbit.get("freq", 0)), str(GameState.orbit.get("planet_id", ""))],
		"cubes": snappedf(GameState.get_currency("cubes").to_float(), 0.01),
		"cells_junk": hash(cd["junk"]),
		"cells_state": hash(cd["state"]),
		"cells_level": hash(cd["level"]),
		"cleaned": s.field.cleaned_count,
		"planet_clean": snappedf(g.planet.restored_fraction(), 0.000001),
		"lumi_dir": "%.4f,%.4f,%.4f" % [at[0], at[1], at[2]],
		"lumi_fill": snappedf(p.compartment.fill, 0.01),
		"parts_found": s.field.part_found.count(1),
		"sites": str(OrbitSave.site_cells(GameState.orbit)),
		"sites_built": str(OrbitSave.sites_to_array((s.get("orbit") as SliceOrbit).globe.sites)),
		"hexes_paid": (GameState.orbit.get("hexes_paid", {}) as Dictionary).size(),
		"hex_level_target": (s.get("hex_levels") as HexLevels).level_of(int(s.get_meta("rt_target", -1))),
		"cells_level_target": g.cells.level[int(s.get_meta("rt_target", 0))],
		"milestone_1": GameState.flags.get("hexm_1", false),
		"hub_level": (s.get("hub") as Hub).level,
		"bench_ok": Camp.bench_ok(),
		"garden": _garden_sig(s),
		"garden_plants": _garden_full(s)["plants"],  # [v13goals] count, species, stages, slots
		"garden_growth": _garden_full(s)["growth"],
		"hex_levels": _hex_levels_sig(s),  # [v13goals] every tracked hex's level
		"planet_count": _planet_drift(s),  # the survey's running count is what its states recount to
		"outposts": "%s live %s" % [_outpost_state(), str(_outpost_levels(s))],  # [orbB]
		"decor": _decor_state(),  # [orbB]
		"yard_built": JSON.stringify(YardBuilds.state().get("built", {})),
		"site_stage": g.site_manager.levels[0] if g.site_manager else -1,
		"parts_near": s.field.part_pos.size() > 0,
		"loose_cubes": cubes,
		"sky_spin": (s.get("sky_director") as SkyDirector).spin if s.get("sky_director") is SkyDirector else -1.0,  # [orbE] compared within 0.05 rad
		"sky_clouds": snappedf((s.get("sky_director") as SkyDirector).clouds, 0.01) if s.get("sky_director") is SkyDirector else -1.0,  # [orbE]
	}


## [v6qa] The cells and garden of a slice as it stands (its "built" moment on a reload).
static func _loaded_sig(s: Node) -> Dictionary:
	var g: OrbitPlanet = (s.get("orbit") as SliceOrbit).globe
	var cd: Dictionary = g.cells.to_dict()
	var gs: String = _garden_sig(s)
	var gf: Dictionary = _garden_full(s)
	return {"cells_junk": hash(cd["junk"]), "cells_state": hash(cd["state"]), "garden": gs,
		"garden_plants": gf["plants"], "garden_growth": gf["growth"], "hex_levels": _hex_levels_sig(s),
		"raw": {"junk": g.cells.junk.duplicate(), "state": g.cells.state.duplicate(), "garden": gs, "frame": Engine.get_process_frames()}}


## [v6qa] Which cells (and garden cells) differ between the saved slice and the reloaded one.
static func _cells_fail_info(ca: Dictionary, cb: Dictionary, g: OrbitPlanet) -> void:
	var ja: PackedFloat32Array = ca["junk"]
	var jb: PackedFloat32Array = cb["junk"]
	var sa: PackedByteArray = ca["state"]
	var sb: PackedByteArray = cb["state"]
	var diff: Array = []
	for c: int in mini(ja.size(), jb.size()):
		if ja[c] != jb[c] or sa[c] != sb[c]:
			diff.append("%d junk %.3f->%.3f state %d->%d hub %d %.0fm" % [c, ja[c], jb[c], sa[c], sb[c], int(g.field.hex_hub[c]), g.grid.great_circle_m(g.grid.centers[c], g.grid.centers[g.start_cell()])])
	print("[roundtrip] FAIL-INFO cells: %d differ: %s" % [diff.size(), "; ".join(diff.slice(0, 12))])
	print("[roundtrip] FAIL-INFO garden a: %s" % str(ca["garden"]))
	print("[roundtrip] FAIL-INFO garden b: %s" % str(cb["garden"]))


static func _outpost_state() -> String:
	var out: Array = []
	var by_hub: Dictionary = GameState.world.get("orbit_outposts", {})
	for k: String in by_hub:
		out.append("%s:%s" % [k, str(((by_hub[k] as Dictionary).get("levels", []) as Array).map(func(v: Variant) -> int: return int(v)))])
	out.sort()
	return " ".join(out)


static func _decor_state() -> String:
	var lists: Dictionary = {"0": GameState.world.get("decor", {})}
	for k: String in (GameState.world.get("orbit_decor", {}) as Dictionary):
		lists[k] = GameState.world["orbit_decor"][k]
	var out: Array = []
	for k: String in lists:
		for it: Variant in (lists[k] as Dictionary).get("items", []):
			out.append("%s:%s %d,%d r%d" % [k, str(it["t"]), int(it["x"]), int(it["z"]), int(it.get("r", 0))])
	out.sort()
	return " ".join(out)


## A free decor cell near Lumi (frame-local), or Vector2i(9999, 9999).
static func _free_decor_cell(dc: Decor, t: String, near: Vector3) -> Vector2i:
	var c0: Vector2i = Decor.cell_at(dc.to_local(near))
	for r: int in range(2, 14):
		for k: int in 16:
			var c: Vector2i = c0 + Vector2i(roundi(cos(TAU * k / 16.0) * r), roundi(sin(TAU * k / 16.0) * r))
			if dc.place_block_reason(t, c, 0) == "":
				return c
	return Vector2i(9999, 9999)


static func _outpost_levels(s: Node) -> Array:
	var out: Array = []
	var op: Outposts = s.get("outposts") as Outposts
	if op:
		for o: Outpost in op.items:
			out.append(o.level)
	return out



## [v13goals] Every plant of the garden as it would be saved: how many in how many hexes, the
## stages' histogram, and a hash over each cell's species and stage per slot ("where" is the slot's
## index in its hex; _plant_places gives the metres). `growth` is the water and progress beside it.
static func _garden_full(s: Node) -> Dictionary:
	var gdn: Garden = s.get("garden")
	if gdn == null:
		return {"plants": "-", "growth": "-"}
	var cells: Dictionary = gdn.persist_sparse().get("cells", {})
	var keys: Array = cells.keys()
	keys.sort()
	var n: int = 0
	var stages: Array[int] = [0, 0, 0, 0, 0]
	var by_species: Dictionary = {}
	var sig: Array = []
	var grow: Array = []
	for k: Variant in keys:
		var e: Array = cells[k]
		var sp: PackedByteArray = Marshalls.base64_to_raw(str(e[0]))
		var st: PackedByteArray = Marshalls.base64_to_raw(str(e[1]))
		for i: int in sp.size():
			if sp[i] > 0:
				n += 1
				stages[clampi(st[i], 0, 4)] += 1
				by_species[int(sp[i]) - 1] = int(by_species.get(int(sp[i]) - 1, 0)) + 1
		sig.append("%s:%s:%s" % [str(k), str(e[0]), str(e[1])])
		grow.append("%s:%s:%s" % [str(k), str(e[2]), str(e[3]) if e.size() > 3 else ""])
	var sk: Array = by_species.keys()
	sk.sort()
	var spn: Array = []
	for k2: Variant in sk:
		spn.append("%s x%d" % [str(gdn.species[int(k2)]["id"]), int(by_species[k2])])
	return {"plants": "%d plants in %d hexes, stages %s, %s, sig %d" % [n, keys.size(), str(stages), ", ".join(spn), hash(sig)],
		"growth": "water and progress sig %d" % hash(grow)}


## [v13goals] The hex levels as saved: how many hexes at each level (data/hex_levels.json
## auto_levels' names while clean ground greens by itself) and a hash over every tracked hex.
static func _hex_levels_sig(s: Node) -> String:
	var hl: HexLevels = s.get("hex_levels") as HexLevels
	if hl == null:
		return "-"
	var ids: Array = hl.levels.keys()
	ids.sort()
	var hist: Array[int] = [0, 0, 0, 0, 0, 0]
	var sig: Array = []
	for id: Variant in ids:
		var lv: int = int(hl.levels[id])
		if lv <= 0:
			continue  # (a tracked hex still at 0 is not saved: it reads 0 untracked too)
		hist[clampi(lv, 0, 5)] += 1
		sig.append("%d:%d" % [int(id), lv])
	var names: Array = []
	for l: int in range(1, 6):
		names.append("%s %d" % [str(hl.level_def(l).get("name", "?")), hist[l]])
	return "%s, sig %d" % [", ".join(names), hash(sig)]


## [v13goals] Where each plant stands: "hex#slot species x,y,z" (mm) for every grown slot. With
## `only` (another slice's list) the same slots are read here, whatever came up since.
static func _plant_places(s: Node, only: Array = []) -> Array:
	var gdn: Garden = s.get("garden")
	var out: Array = []
	if gdn == null:
		return out
	if not only.is_empty():
		for line: Variant in only:
			var key: PackedStringArray = str(line).split(" ")[0].split("#")
			var h: int = int(key[0])
			var k: int = int(key[1])
			gdn.ensure_hex(h)
			var ids: PackedInt32Array = gdn.hex_slots.get(h, PackedInt32Array())
			if k >= ids.size():
				out.append("%d#%d gone" % [h, k])
				continue
			var sl: int = ids[k]
			out.append("%d#%d %s %.3f,%.3f,%.3f" % [h, k, str(gdn.species[gdn.slot_species[sl]]["id"]) if gdn.slot_species[sl] >= 0 else "empty", gdn.slot_pos[sl].x, gdn.slot_pos[sl].y, gdn.slot_pos[sl].z])
		return out
	var hs: Array = gdn.hex_slots.keys()
	hs.sort()
	for h: Variant in hs:
		var ids: PackedInt32Array = gdn.hex_slots[h]
		for k: int in ids.size():
			var sl: int = ids[k]
			if gdn.slot_species[sl] >= 0 and not gdn.bed_slots.has(sl):
				out.append("%d#%d %s %.3f,%.3f,%.3f" % [int(h), k, str(gdn.species[gdn.slot_species[sl]]["id"]), gdn.slot_pos[sl].x, gdn.slot_pos[sl].y, gdn.slot_pos[sl].z])
	return out


## [v13goals] What replaced planting, set up to be saved: six clean hexes greened by AutoGrow itself
## (sow_auto up to max_fill, no seed), their plants at every stage from sprout to full bloom, and
## the hex levels HexLevels gives them from that (Grassy for sprouts, Blooming once grown).
static func _auto_grow_setup(s: Node, so: SliceOrbit, check: Callable) -> void:
	var gdn: Garden = s.get("garden")
	var hl: HexLevels = s.get("hex_levels")
	var f: HexField = so.globe.field
	var max_fill: float = clampf(float(AutoGrow.cfg().get("max_fill", 0.9)), 0.0, 1.0)
	var ids: Array = hl.levels.keys()
	ids.sort()
	var used: Array = []
	var sown: int = 0
	for id: Variant in ids:
		var h: int = int(id)
		if used.size() >= 6:
			break
		if not f.is_clean(h) or f.is_water(h) or f.hex_hub[h] != 0:
			continue
		gdn.ensure_hex(h)
		if gdn.soil_count(h) < 4 or gdn.hex_life.get(h, 0.0) > 0.0:
			continue
		while gdn.sow_auto(h, max_fill):
			sown += 1
		var k: int = used.size()
		var j: int = 0
		for sl: int in gdn.hex_slots[h]:
			if gdn.slot_species[sl] >= 0:
				# hexes 0 and 1 stay sprouts (Grassy), 2 and 3 are in full bloom, 4 and 5 are mixed
				gdn.slot_stage[sl] = 0 if k < 2 else (4 if k < 4 else j % 5)
				gdn.slot_progress[sl] = 0.125 * float(j % 7)
				gdn._update_inst(sl)
				j += 1
		gdn._recount(h)
		hl.levels[h] = 1  # (the fauna check wrote a 4 here by hand: let HexLevels find the level itself)
		used.append(h)
	check.call("orbit_auto_sown_hexes", 6, used.size())
	check.call("orbit_auto_sown_plants", true, sown >= 6 * 3)
	hl.step(float(hl.cfg.get("sample_s", 1.0)))
	var lv: Array = used.map(func(h: int) -> int: return hl.level_of(h))
	check.call("orbit_auto_levels_from_plants", "[2, 2, 3, 3]", str(lv.slice(0, 4)))
	check.call("orbit_auto_level_names", "Grassy Blooming", "%s %s" % [str(hl.level_def(2).get("name", "")), str(hl.level_def(3).get("name", ""))])
	s.set_meta("rt_auto_hexes", used)


## The survey's live count against a recount of its own states (what a reload does): cells whose
## state says clean or better while the running count never heard of them.
static func _planet_drift(s: Node) -> String:
	var g: OrbitPlanet = (s.get("orbit") as SliceOrbit).globe
	var pd: PlanetData = g.planet
	var n: int = 0
	for i: int in pd.cell_count():
		if pd.state[i] != PlanetData.State.WATER and pd.state[i] >= PlanetData.State.CLEAN:
			n += 1
	return "live %d recount %d" % [pd.restored_count(), n]

## [orbC] Stops a slice's robot crew (the brain and every real robot) so state compares as saved.
static func _freeze_crew(s: Node) -> void:
	var so: SliceOrbit = s.get("orbit")
	var crew: SphereCrew = so.crews.crew if so and so.crews else null
	if crew == null:
		return
	crew.set_process(false)
	for u: Dictionary in crew.robots():
		if u["bot"] != null:
			(u["bot"] as Node).set_process(false)


static func _garden_sig(s: Node) -> String:
	var gdn: Garden = s.get("garden")
	if gdn == null:
		return "-"
	var cells: Dictionary = gdn.persist_sparse().get("cells", {})
	var keys: Array = cells.keys()
	keys.sort()
	var parts: Array = []
	for k: Variant in keys:
		parts.append("%s:%s" % [str(k), str((cells[k] as Array)[0])])
	return ",".join(parts)


## [orbB] Fauna in its hub frame: animals on greened cells near the start hub, standing on the
## globe's ground; a hop to hub 1 moves the frame and rebuilds them there; between hubs they sleep.
static func _fauna_check(tree: SceneTree, s: Node, so: SliceOrbit, check: Callable) -> void:
	var hf: HubFrame = so.hub_frame
	check.call("orbit_fauna_frame_at_start", 0, hf.hub)
	var g: OrbitPlanet = so.globe
	var hl: HexLevels = s.get("hex_levels")
	var region: PackedInt32Array = hf.region()
	var n: int = 0
	for c: int in region:
		if g.field.hex_hub[c] == 0 and g.field.hex_water[c] == 0 and n < 60 and not hl.levels.has(c) and g.field.is_clean(c) == false:
			so.crews.work_cell(c, 0.0)
			hl.track(c)
			hl.levels[c] = 4
			n += 1
	var fa: Fauna = hf.node("Fauna") as Fauna
	fa.replan()
	for i: int in 30:
		await tree.process_frame
	var bad: Array = []
	for a: Variant in fa.animals:
		var wp: Vector3 = fa.to_global(a.pos)
		var alt: float = g.surface.altitude(wp)
		if alt < -1.5 or alt > 40.0 or g.grid.great_circle_m(wp, g.grid.centers[g.start_cell()]) > 450.0:
			bad.append("%s alt %.1f" % [str(a.sp), alt])
	check.call("orbit_fauna_animals", true, fa.animals.size() > 0)
	check.call("orbit_fauna_on_the_ground", "[]", str(bad))
	var far_p := Vector3(0, 0, 120.0)  # 120 m out the frame's up is degrees off; the animal's is the ground's
	var off_frame: float = rad_to_deg((fa.global_basis * Vector3.UP).angle_to(fa.to_global(far_p).normalized()))
	var off_animal: float = rad_to_deg((fa.global_basis * (fa._tilt(far_p) * Vector3.UP)).angle_to(fa.to_global(far_p).normalized()))
	check.call("orbit_fauna_upright_far_out", true, off_frame > 3.0 and off_animal < 0.05)
	# Easter eggs: this hub's set, standing on the ground clear of the yard; one can be poked.
	var eg: EasterEggs = hf.node("EasterEggs") as EasterEggs
	check.call("orbit_eggs_placed", true, eg != null and eg.placed.size() > 0)
	var off: Array = []
	for e: Dictionary in eg.placed:
		var en0: Node3D = e["node"]
		var alt: float = g.surface.altitude(en0.global_position)
		var dm: float = g.grid.great_circle_m(en0.global_position, g.grid.centers[g.start_cell()])
		if absf(alt) > 0.6 or dm < 13.0 or dm > 450.0:
			off.append("%s alt %.2f at %.0f m" % [str(e["id"]), alt, dm])
	check.call("orbit_eggs_on_the_ground", "[]", str(off))
	var e0: Dictionary = eg.placed[0]
	var en: Node3D = e0["node"]
	en.visible = true
	var p: Patch = s.get("patch")
	var back: Vector3 = p.global_position
	p.place_on_sphere(en.global_position + en.global_basis.z * 1.4, p.forward())
	await tree.physics_frame
	check.call("orbit_egg_prompt", true, s.interact_prompt(p) != "")
	var eggs0: Array = eg.placed.map(func(x: Dictionary) -> String: return str(x["id"]))
	# Outposts: 3-4 ruins round the hub just outside its site, upright on the ground; one repaired
	# (its level lives per hub in the start site's dict) becomes the nearest scale for a hauler.
	var op: Outposts = hf.node("Outposts") as Outposts
	check.call("orbit_outposts_placed", true, op != null and op.items.size() >= 3 and s.get("outposts") == op)
	var opbad: Array = []
	for o: Outpost in op.items:
		var alt2: float = g.surface.altitude(o.global_position)
		var tilt: float = rad_to_deg(o.global_basis.y.normalized().angle_to(o.global_position.normalized()))
		var cell: int = g.field.hex_at(o.global_position)
		if absf(alt2) > 0.6 or tilt > 1.0 or not region.has(cell) or g.cells.has_flag(cell, SphereCells.F_SITE):
			opbad.append("outpost %d alt %.2f tilt %.1f cell %d" % [o.index, alt2, tilt, cell])
	check.call("orbit_outposts_on_the_ground", "[]", str(opbad))
	p.place_on_sphere(op.items[0].anchor.global_position, p.forward())
	await tree.physics_frame
	check.call("orbit_outpost_prompt", true, s.interact_prompt(p).to_lower().contains("outpost"))
	op.repair(0, false, true)
	var lv0: Array = ((GameState.world.get("orbit_outposts", {}) as Dictionary).get("0", {}) as Dictionary).get("levels", [])
	check.call("orbit_outpost_repaired_state", 1, int(lv0[0]) if lv0.size() > 0 else -1)
	check.call("orbit_outpost_nearest_scale", true, Outposts.nearest_depot(s, op.items[0].pad_world()) == op.items[0].scale_depot)
	# The Ledger is gone (owner item 105): no node of it at the hub, nothing of it on the world.
	check.call("orbit_no_ledger_at_hub", true, hf.node("Ledger") == null and s.get("ledger") == null)
	p.place_on_sphere(back, p.forward())
	await tree.physics_frame
	# Garden Mode: this hub's decor sits in the frame on the ground; the yard's machines and its
	# buildings block a spot; the placer opens on it with the SphereCam following its cursor.
	var dc: Decor = hf.node("Decor") as Decor
	var lt: LateDirector = LateDirector.of(s)
	check.call("orbit_decor_at_hub", true, dc != null and lt != null and lt.decor == dc and lt.placer.decor == dc)
	var t0: String = Decor.type_ids()[0]
	var c0: Vector2i = _free_decor_cell(dc, t0, back)
	check.call("orbit_decor_placed", true, c0.x != 9999 and dc.place(t0, c0, 1, false, false))
	if not dc.nodes.is_empty():
		var dn: Node3D = dc.nodes[0]
		var dtilt: float = rad_to_deg(dn.global_basis.y.angle_to(dn.global_position.normalized()))
		check.call("orbit_decor_on_the_ground", true, absf(g.surface.altitude(dn.global_position)) < 0.4 and dtilt < 1.0)
	check.call("orbit_decor_state", 1, ((GameState.world.get("decor", {}) as Dictionary).get("items", []) as Array).size())
	var pod: Node3D = s.get_meta("orbit_pod") as Node3D if s.has_meta("orbit_pod") else null
	check.call("orbit_decor_sees_solid", true, pod != null and dc._solid_at(dc.to_local(pod.global_position)))
	check.call("orbit_decor_blocked_at_bench", true, dc.place_block_reason(t0, Decor.cell_at(dc.to_local(so.yard_point("bench"))), 0) != "")
	var hl0: int = int(GameState.world.get("hub_level", 1))
	GameState.world["hub_level"] = 5
	var sc: SphereCam = so.cam
	check.call("orbit_garden_mode_opens", true, lt.placer.open() and lt.placer.is_open and sc.target != null and sc.target.get_parent() == dc)
	lt.placer.close()
	check.call("orbit_garden_mode_closes", true, not lt.placer.is_open and sc.target == p)
	GameState.world["hub_level"] = hl0
	var h1: Vector3 = g.terrain.ground(g.grid.centers[int(g.sites[1]["cell"])])
	var sp1: SitePrefab = g.site_manager.build_hub(1, true)  # [v4world] the frame wakes a hub once its town is built (as a walk or a hop gets it)
	if not sp1.is_built:
		await sp1.rebuilt
	p.place_on_sphere(h1, p.forward())
	hf.check_now()
	check.call("orbit_fauna_frame_hops", 1, hf.hub)
	check.call("orbit_fauna_rebuilt_at_hub", true, hf.node("Fauna") != null and hf.node("Fauna") != fa)
	var eg1: EasterEggs = hf.node("EasterEggs") as EasterEggs
	var op1: Outposts = hf.node("Outposts") as Outposts
	var dc1: Decor = hf.node("Decor") as Decor
	var t1: String = Decor.type_ids()[0]
	var c1: Vector2i = _free_decor_cell(dc1, t1, h1) if dc1 else Vector2i(9999, 9999)
	check.call("orbit_decor_hub1_own", true, dc1 != null and dc1 != dc and dc1.items.is_empty() and lt.decor == dc1 and dc1.place(t1, c1, 1, false, false))
	check.call("orbit_decor_hub1_state", 1, (((GameState.world.get("orbit_decor", {}) as Dictionary).get("1", {}) as Dictionary).get("items", []) as Array).size())
	check.call("orbit_outposts_hub1_own", true, op1 != null and op1 != op and op1.hub_index == 1 and op1.repaired_count() == 0 and s.get("outposts") == op1)
	check.call("orbit_eggs_hub1_own_set", true, eg1 != null and eg1 != eg and eg1.hub_index == 1 and (eg1.placed.size() == 0 or eg1.placed.map(func(x: Dictionary) -> String: return str(x["id"])) != eggs0))
	var mid: Vector3 = (back.normalized() + h1.normalized()).normalized()
	p.place_on_sphere(g.terrain.ground(mid), p.forward())
	hf.check_now()
	check.call("orbit_fauna_sleeps_between_hubs", -1, hf.hub)
	p.place_on_sphere(back, p.forward())
	hf.check_now()
	check.call("orbit_fauna_back_at_start", 0, hf.hub)
	check.call("orbit_outpost_rebuilt_repaired", 1, (hf.node("Outposts") as Outposts).items[0].level)
	check.call("orbit_decor_rebuilt", 1, (hf.node("Decor") as Decor).items.size())
	for i: int in 3:
		await tree.process_frame


## First Seed: the greenhouse stands on open ground east of the start yard; with enough clean
## cells the tin gives the prompt, and the cinematic (sped up here) unlocks seeds and hands
## the controls back.
static func _first_seed_check(tree: SceneTree, s: Node, so: SliceOrbit, check: Callable) -> void:
	for i: int in 4:
		await tree.physics_frame
	var p0: Patch = s.get("patch")
	var back0: Vector3 = p0.global_position
	if AutoGrow.on():
		_no_planting_check(s, so, check)
	else:
		await _planting_check(tree, s, so, check)
	await _shard_check(tree, s, so, check)
	p0.place_on_sphere(back0, p0.forward())


## [v13goals] The game now (data/plants.json player_planting false): the player only cleans. No
## greenhouse and no seed tin stand, the seed step has nothing to point at, the scoop is the only
## tool even with an old save's "seeds_unlocked" flag, and there is no press and no seed finds.
static func _no_planting_check(s: Node, so: SliceOrbit, check: Callable) -> void:
	var seedy: Array = []
	for n: Node in s.find_children("*", "Node", true, false):
		if n is FirstSeed or n is Composter or n is SeedFinds or n is GardenMarks:
			seedy.append(str(s.get_path_to(n)))
	check.call("orbit_no_greenhouse_tin_press", "[]", str(seedy))
	check.call("orbit_no_first_seed", true, s.get("first_seed") == null)
	var gdn: Garden = s.get("garden")
	var unl0: Variant = GameState.flags.get("seeds_unlocked", false)
	GameState.flags["seeds_unlocked"] = true  # (as an old save has it)
	check.call("orbit_garden_never_unlocked", false, gdn.unlocked())
	var p: Patch = s.get("patch")
	p.set_tool(Patch.Tool.PLANT)
	var t_seed: int = p.tool
	p.set_tool(Patch.Tool.WATER)
	check.call("orbit_scoop_is_the_only_tool", "%d %d" % [Patch.Tool.SCOOP, Patch.Tool.SCOOP], "%d %d" % [t_seed, p.tool])
	p.set_tool(Patch.Tool.SCOOP)
	GameState.flags["seeds_unlocked"] = unl0
	# Nothing offers a seed: no prompt names one where Lumi stands, at the pod or at the bench.
	var asks: Array = []
	for at: Vector3 in [p.global_position, so.bench_position(), so.yard_point("composter")]:
		p.place_on_sphere(at + at.normalized() * 0.3, p.forward())
		var pr: String = str(s.interact_prompt(p)).to_lower()
		if pr.contains("seed") or pr.contains("compost") or pr.contains("plant") or pr.contains("water"):
			asks.append(pr)
	check.call("orbit_no_seed_prompt", "[]", str(asks))
	# The yard's stand-in press stays packed away even in a save that had built one.
	var shown: Array = []
	for n: Node in s.find_children("*", "Node3D", true, false):
		if n is YardSite and (n as YardSite).get("_composter") is Node3D and ((n as YardSite).get("_composter") as Node3D).visible:
			shown.append(str(s.get_path_to(n)))
	check.call("orbit_no_press_stand_in", "[]", str(shown))


## The planting game (player_planting true): the greenhouse, the tin's cinematic, the press, the finds.
static func _planting_check(tree: SceneTree, s: Node, so: SliceOrbit, check: Callable) -> void:
	var fs: FirstSeed = s.get("first_seed") as FirstSeed
	check.call("orbit_first_seed_built", true, fs != null and fs._tin != null)
	if fs == null:
		return
	var g: OrbitPlanet = so.globe
	var gh: Vector3 = fs.greenhouse_point()
	var site: Transform3D = g.sites[0]["transform"]
	var local: Vector3 = site.affine_inverse() * gh
	var tilt: float = rad_to_deg(fs.global_basis.y.angle_to(gh.normalized()))
	check.call("orbit_greenhouse_east_on_ground", true, absf(g.surface.altitude(gh)) < 0.7 and tilt < 1.0 and local.x > 0.0 and Vector2(local.x, local.z).length() > 14.0 and Vector2(local.x, local.z).length() < 75.0)
	# [v4grow] #48/#55: the tin is reachable and seen (nothing in the footprint, open sky), and the
	# seed step's beacon stands on it once its signal is in.
	var bl: Array[String] = fs.blockers()
	check.call("orbit_greenhouse_clear", "[]", str(bl))
	var ob: Objectives = s.get("objectives") as Objectives
	if ob:
		var sig0: Variant = GameState.flags.get("seed_signal", false)
		var unl0: Variant = GameState.flags.get("seeds_unlocked", false)
		GameState.flags["seed_signal"] = true
		GameState.flags.erase("seeds_unlocked")
		var bt: Variant = ob.step_target({"id": "seed"}).get("pos", null)
		check.call("orbit_seed_beacon_on_tin", true, bt is Vector3 and (bt as Vector3).distance_to(fs._tin.global_position) < 0.6)
		GameState.flags["seed_signal"] = sig0
		GameState.flags["seeds_unlocked"] = unl0
	var fcfg: Dictionary = s.garden.cfg.get("first_seed", {})
	var need0: Variant = fcfg.get("hexes_needed", 5)
	fcfg["hexes_needed"] = 0
	s.garden.cfg["first_seed"] = fcfg
	var p: Patch = s.get("patch")
	var back: Vector3 = p.global_position
	var tin: Vector3 = fs._tin.global_position
	p.place_on_sphere(tin + (fs.global_basis.x.normalized()) * 1.2, p.forward())
	GameState.flags.erase("seeds_unlocked")  # (the garden check above unlocked them by hand)
	await tree.physics_frame
	check.call("orbit_seed_tin_prompt", "seed", s.interact_prompt(p))
	var seeds0: float = GameState.get_currency("seeds").to_float()
	s.try_interact(p)
	check.call("orbit_seed_cinematic_runs", true, fs._active and not (s.get("hud") as CanvasLayer).visible and not so.cam.input_enabled)
	Engine.time_scale = 30.0
	var t0: int = Time.get_ticks_msec()
	var handback: String = ""  # [v6qa] read on the frame the cinematic hands the HUD back: at 30x a later
	# frame can already be inside another cinematic (a few game seconds pass per slow frame)
	while (fs._active or not (s.get("hud") as CanvasLayer).visible) and Time.get_ticks_msec() - t0 < 15000:  # (the lines' timers drift a frame each)
		await tree.process_frame
		if handback == "" and (s.get("hud") as CanvasLayer).visible:
			handback = "hud true cam %s" % str(so.cam.input_enabled)
	Engine.time_scale = 1.0
	check.call("orbit_seed_unlocked", true, GameState.flags.get("seeds_unlocked", false) and GameState.get_currency("seeds").to_float() > seeds0)
	await tree.process_frame
	check.call("orbit_seed_controls_back", "hud true cam true", handback if handback != "" else "hud %s cam %s" % [str((s.get("hud") as CanvasLayer).visible), str(so.cam.input_enabled)])
	fcfg["hexes_needed"] = need0
	# The compost press stands on the "composter" anchor, hidden until it's a Hub build; once
	# built, its own model replaces the yard's stand-in, paper feeds it and it presses seeds.
	var cmp: Composter = s.get("composter") as Composter
	check.call("orbit_composter_on_anchor", true, cmp != null and cmp.global_position.distance_to(so.yard_point("composter")) < 0.1 and not cmp.visible)
	if cmp:
		YardBuilds.mark_built("composter")
		(s.get("camp") as Camp)._apply_builds()  # (a Hub build does this through Camp's build handler)
		await tree.create_timer(1.3).timeout
		var stand_in: bool = false
		for n: Node in s.find_children("*", "Node3D", true, false):
			if n is YardSite and (n as YardSite).get("_composter") != null:
				stand_in = true
		check.call("orbit_composter_built_one_model", true, cmp.visible and not stand_in)
		p.place_on_sphere(cmp.global_position + cmp.global_basis.z * 1.6, p.forward())
		await tree.physics_frame
		check.call("orbit_composter_prompt", true, s.interact_prompt(p).contains("compost press"))
		GameState.flags["first_sprout"] = true
		var h0: float = Composter.hopper()
		s.salvage_materials("paper", 10.0)
		check.call("orbit_composter_takes_paper", true, Composter.hopper() > h0)
		var sd0: float = GameState.get_currency("seeds").to_float()
		Engine.time_scale = 20.0
		await tree.create_timer(cmp.cycle_seconds() + 1.0).timeout
		Engine.time_scale = 1.0
		check.call("orbit_composter_presses_seeds", true, GameState.get_currency("seeds").to_float() > sd0)
	var sf: SeedFinds = null
	for n2: Node in s.get_children():
		if n2 is SeedFinds:
			sf = n2
	check.call("orbit_seed_finds", true, sf != null and sf.chance_for("paper") > 0.0)
	p.place_on_sphere(back, p.forward())


## Memory shards: placed in the start hub's region; one surfaces when its cell is clean, on the
## ground; E reads it in the document view and it counts as found.
static func _shard_check(tree: SceneTree, s: Node, so: SliceOrbit, check: Callable) -> void:
	var g: OrbitPlanet = so.globe
	var p: Patch = s.get("patch")
	var back: Vector3 = p.global_position
	var sh: ShardSystem = s.get("shards") as ShardSystem
	var region0: PackedInt32Array = g.grid.cells_around(g.start_cell(), SiteManager.REGION_RINGS)
	var placed_ok: bool = sh != null and sh._placed.size() == sh.docs.size() and sh.docs.size() > 0
	if placed_ok:
		for hid: int in sh._placed:
			placed_ok = placed_ok and region0.has(hid)
	check.call("orbit_shards_placed", true, placed_ok)
	if sh and placed_ok:
		var first: int = -1
		for hid2: int in sh._placed:
			if int(sh._placed[hid2]) == 0:
				first = hid2
		so.crews.work_cell(first, 0.0)
		sh._reveal(first, true)
		var sn: Node3D = sh._visible.get(first) as Node3D
		check.call("orbit_shard_surfaces_on_ground", true, sn != null and absf(g.surface.altitude(sn.global_position)) < 0.4)
		if sn:
			p.place_on_sphere(sn.global_position + sn.global_basis.z * 1.0, p.forward())
			await tree.physics_frame
			check.call("orbit_shard_prompt", "shard", s.interact_prompt(p))
			s.try_interact(p)
			var dv: DocumentView = s.get("doc_view") as DocumentView
			check.call("orbit_shard_read", true, dv != null and dv.is_open and sh.found(0))
			if dv:
				dv.close_doc()
			check.call("orbit_shard_closed_input_back", true, not tree.paused and so.cam.input_enabled)
	p.place_on_sphere(back, p.forward())


static func run(rt: Node, check: Callable) -> void:
	var tree: SceneTree = rt.get_tree()
	var packed: PackedScene = load("res://scenes/slice.tscn")
	var s1: Node = packed.instantiate()
	tree.root.add_child(s1)
	var pw := PauseWatch.new()  # [main] a choice that pauses the tree (a scratched CD, a reading) is answered and logged, as in autoplay
	pw.world = s1
	s1.add_child(pw)
	for i: int in 5:
		await tree.process_frame
	var so: SliceOrbit = s1.get("orbit")
	check.call("orbit_slice_built", true, so != null and so.globe != null)
	if so == null:
		return
	var g: OrbitPlanet = so.globe
	var p: Patch = s1.get("patch")
	# The start view: the crashed pod stays behind the follow camera, and nothing big sits between
	# the camera and Lumi (orbE's render had the camera inside the pod).
	var cam3: Camera3D = so.cam.camera
	var site: Node3D = s1.get_meta("orbit_pod", null) as Node3D
	if site and cam3:
		var to_pod: Vector3 = site.global_position - cam3.global_position
		var fwd3: Vector3 = -cam3.global_basis.z
		check.call("orbit_pod_out_of_view", true, to_pod.normalized().dot(fwd3) < cos(deg_to_rad(cam3.fov * 0.8)))
		check.call("orbit_camera_clear_of_pod", true, to_pod.length() > 3.0)
	var blockers: Array = []
	if cam3:
		for n: Node in s1.find_children("*", "GeometryInstance3D", true, false):
			var gi := n as GeometryInstance3D
			if not gi.is_visible_in_tree() or gi is MultiMeshInstance3D or s1.get("patch").is_ancestor_of(gi) or (s1.get_node_or_null("Glim") and s1.get_node("Glim").is_ancestor_of(gi)):
				continue
			if gi.is_in_group("see_through"):  # [v2feel] the pod's smoke plume fades out near the camera
				continue
			if n.get_parent() is OrbitPlanet or str(n.get_path()).contains("Streamer") or str(n.get_path()).contains("Content/"):
				continue
			var ab: AABB = gi.global_transform * gi.get_aabb()
			if ab.size.length() < 1.5:
				continue
			var mid: Vector3 = cam3.global_position.lerp(p.global_position, 0.5)
			if ab.grow(0.2).has_point(mid) or ab.grow(0.2).has_point(cam3.global_position):
				blockers.append(str(s1.get_path_to(gi)))
	check.call("orbit_start_view_clear", "[]", str(blockers))
	OrbitBeaconCheck.run(s1, so, check)  # [v2guide] every beacon on its object (playtest 2 #33)
	GameState.add_currency("cubes", BigNum.from_float(1234))
	# Clean the dirty near cell closest to Lumi, by hand.
	var target: int = -1
	var best: float = INF
	for c: int in g.streamer.near_cells():
		if g.field.hex_hub[c] == 0 and not g.field.is_clean(c) and not g.field.pieces_in(c).is_empty():
			var d: float = g.field.hex_center(c).distance_to(p.global_position)
			if d < best:
				best = d
				target = c
	check.call("orbit_has_dirty_near_cell", true, target >= 0)
	var clean0: int = s1.field.cleaned_count
	if target >= 0:
		for pid: int in g.field.pieces_in(target):
			if g.field.piece_alive[pid] == 1:
				s1.collect_piece(pid)
	check.call("orbit_cell_cleaned", clean0 + 1, s1.field.cleaned_count)
	# [v6qa] The clean cell is tracked and reaches level 1 at HexLevels' next sample; take that sample
	# now. (CI flake: the 1 s sampler raced a junk-drop check in _fauna_check, which re-dirtied this
	# very cell, the region's first clean unplanted one: dirty before a sample, it stays level 0.)
	var hl1: HexLevels = s1.get("hex_levels")
	check.call("orbit_hex_tracked_on_clean", true, hl1.levels.has(target))
	hl1.step(float(hl1.cfg.get("sample_s", 1.0)))
	check.call("orbit_hex_level_1", 1, hl1.level_of(target))
	s1.set_meta("rt_target", target)
	# The garden: plant and water in the cell Lumi just cleaned (its slots are made on demand).
	var gdn: Garden = s1.get("garden")
	if not AutoGrow.on():  # (the planting game: seeds in the tin. The game now has no such currency)
		GameState.flags["seeds_unlocked"] = true
		GameState.add_currency("seeds", BigNum.from_float(10))
	var ctr: Vector3 = g.field.hex_center(target)
	var fwd: Vector3 = SphereGrid.frame(ctr.normalized()).x
	# [v4grow] Planting stays off streets, kerbs and the pad: if this cell is all paving, clean a
	# nearby cell with open ground and plant there.
	if gdn.free_slot_near(ctr - fwd * 1.0, fwd, 6.0) < 0:
		for c2: int in g.field.hexes_near(ctr, 3):
			if g.field.hex_hub[c2] != 0 or g.field.is_water(c2):
				continue
			so.crews.work_cell(c2, 0.0)
			gdn.ensure_hex(c2)
			var c2p: Vector3 = g.field.hex_center(c2)
			if gdn.free_slot_near(c2p - fwd * 1.0, fwd, 6.0) >= 0:
				var open_n: int = 0
				for sl2: int in gdn.hex_slots.get(c2, PackedInt32Array()):
					open_n += 1 if gdn.plantable(sl2) and gdn.slot_pos[sl2].distance_to(c2p) < 6.0 else 0
				if open_n >= 3:
					ctr = c2p
					break
	var planted_n: int = 0
	for k: int in 3:
		if AutoGrow.on():  # [v13goals] nobody plants: the clean hex sprouts by itself (no seed, never thirsty)
			planted_n += 1 if gdn.sow_auto(g.field.hex_at(ctr), 1.0) else 0
			continue
		var sl: int = gdn.free_slot_near(ctr - fwd * 1.0, fwd, 6.0)
		if sl >= 0 and gdn.plant(sl):
			gdn.water(sl, 120.0)
			planted_n += 1
	check.call("orbit_garden_sown_by_itself" if AutoGrow.on() else "orbit_garden_planted", 3, planted_n)
	var s0: int = 0  # [v8seed] the first ground slot (the greenhouse beds' slots stand on the beds)
	while s0 < gdn.slot_pos.size() and gdn.bed_slots.has(s0):
		s0 += 1
	check.call("orbit_garden_slots_on_ground", true, s0 < gdn.slot_pos.size() and absf(gdn.slot_pos[s0].length() - (g.grid.radius_m + g.terrain.height(gdn.slot_pos[s0].normalized()))) < 0.05)
	# [v4grow] #51: the planted cell reads from Lumi's camera (mounds, a ring on the cell, real-size
	# plants once grown).
	var gm: GardenMarks = s1.get_node_or_null("GardenMarks") as GardenMarks
	if AutoGrow.on():  # [v13goals] nothing to plant or water: no soil mounds, water drops or rings
		check.call("orbit_no_garden_marks", true, gm == null)
	else:
		if gm:
			gm._refresh()
		check.call("orbit_garden_marks", "planted 3 rings 1", "planted %d rings %d" % [int(gm.shown["planted"]), int(gm.shown["rings"])] if gm else "none")
	var big: bool = true
	for sl: int in gdn.planted_slots():
		var st0: int = gdn.slot_stage[sl]
		gdn.slot_stage[sl] = 4
		var vs: Array = PlantParts.variants(str(gdn.species[gdn.slot_species[sl]]["model"]), Garden.VARIANT_TRIS)
		var sz: Vector3 = (vs[gdn._variant_of(sl)] as Mesh).get_aabb().size * gdn.globe_scale(sl)
		big = big and (sz.y >= 0.4 or maxf(sz.x, sz.z) >= 1.0)
		gdn.slot_stage[sl] = st0
	check.call("orbit_garden_blooms_read", true, big)
	# [v5text] One system map on the round game (the orbit set-up and Homeward share it), and the
	# survey card shows the HUD's planet %.
	var maps: int = 0
	for c: Node in s1.get_children():
		if c is SystemMap:
			maps += 1
	var hd: HomewardDirector = HomewardDirector.of(s1)
	check.call("orbit_one_system_map", "1 shared true", "%d shared %s" % [maps, hd != null and so.layers != null and hd.map == so.layers.system_map])
	check.call("orbit_survey_pct_is_the_hud_pct", "%s %%" % HUD.fmt_small_pct(so.sites.planet_fraction() * 100.0), str(so.layers.survey.headline(1, 2)[0]))
	await _fauna_check(tree, s1, so, check)
	await _first_seed_check(tree, s1, so, check)
	# Glim's scanner marks the junk of the cell Lumi stands in (pieces by how big they look).
	var gd: GlimDirector = GlimDirector.of(s1)
	if gd:
		Glim.set_found(true)
		if gd.bot == null:
			gd.call("_spawn", false)
		var dc: int = -1
		for c: int in g.streamer.near_cells():
			if g.field.hex_hub[c] == 0 and not g.field.is_clean(c) and g.field.hex_water[c] == 0 and g.field.pieces_in(c).size() > 20:
				dc = c
				break
		if dc >= 0:
			p.place_on_sphere(g.field.hex_center(dc), p.forward())
			await tree.physics_frame
			check.call("orbit_glim_scan_marks", true, gd.do_scan(false) > 0)
	# The objective outline draws around a globe cell, in that cell's frame.
	var ob: Objectives = s1.get("objectives")
	if ob and ob.outline:
		var oc: int = g.grid.neighbors(target)[2]
		ob.set_process(false)  # [v1guide] every step now outlines its own dirty hex: hold it still for the check
		for i: int in 600:  # [v1guide] the outline fades out its old hex before it moves: wait for the move (+ a few frames)
			ob.outline.set_hex(oc)  # [main] a goal finishing by signal (not _process) can clear it mid-wait on slow runners: keep it pinned
			await tree.process_frame
			if i >= 40 and ob.outline.hex == oc:
				break
		var aabb: AABB = (ob.outline.get_child(0) as MeshInstance3D).get_aabb() if ob.outline.get_child_count() > 0 else AABB()
		check.call("orbit_outline_on_cell", true, ob.outline.global_position.distance_to(g.field.hex_center(oc)) < 0.5)
		check.call("orbit_outline_cell_sized", true, aabb.size.x > 12.0 and aabb.size.x < 24.0 and absf(aabb.size.y) < 3.0)
		ob.set_process(true)
	check.call("orbit_first_hex_milestone", true, GameState.flags.get("hexm_1", false))
	# Half-clean a second one and set a level on a third (the far shell / future layer read these).
	for c: int in g.grid.neighbors(target if target >= 0 else g.start_cell()):
		if g.field.hex_hub[c] == 0 and not g.field.is_clean(c):
			so.crews.work_cell(c, 0.4)
			break
	g.cells.set_level(g.start_cell(), 3)
	if g.field.part_pos.size() > 0:  # the detector dug one up
		g.field.part_found[0] = 1
	# The workbench: Lumi at the start site's bench anchor gets the prompt, E opens the Upgrades.
	var so1: SliceOrbit = so
	p.place_on_sphere(so1.bench_position() + so1.bench_position().normalized() * 0.3, p.forward())
	await tree.physics_frame
	check.call("orbit_bench_starts_broken", false, Camp.bench_ok())
	check.call("orbit_bench_prompt", TranslationServer.translate("E   Fix the workbench"), s1.interact_prompt(p))
	s1.try_interact(p)  # the first E repairs it
	await tree.create_timer(float(Camp.cfg().get("bench_repair_s", 2.6)) + 0.6).timeout
	check.call("orbit_bench_repaired", true, Camp.bench_ok())
	s1.try_interact(p)
	check.call("orbit_upgrades_open", true, (s1.get("upgrades") as UpgradesScreen).is_open)
	(s1.get("upgrades") as UpgradesScreen).close_screen()
	# The trash bin answers at the start site's "bin" anchor; a yard build's state lives in the hub.
	p.place_on_sphere(so1.yard_point("bin") + so1.yard_point("bin").normalized() * 0.3, p.forward())
	await tree.physics_frame
	check.call("orbit_bin_prompt", true, s1.interact_prompt(p) != "")
	YardBuilds.mark_built("radio")
	var scope: Telescope = Telescope.of(s1)
	check.call("orbit_telescope_at_anchor", true, scope != null and scope.door_point().distance_to(so1.yard_point("telescope")) < 3.0)
	var ex: ExtrasDirector = ExtrasDirector.of(s1)
	check.call("orbit_radio_on_anchor", true, ex != null and ex.radio != null and ex.radio.global_position.distance_to(so1.yard_point("radio")) < 0.1)
	if ex and ex.radio:
		ex.radio.set_built(true, false)
		var reach: Node3D = ex.radio.get("_anchor") as Node3D
		p.place_on_sphere(reach.global_position, p.forward())
		await tree.physics_frame
		check.call("orbit_radio_prompt", true, s1.interact_prompt(p).contains(TranslationServer.translate("E   CD player: %s").split(":")[0]))
	# The base: a hub upgrade raises the start site's stage and stays in the site's own dict.
	GameState.add_currency("cubes", BigNum.from_float(1e6))
	GameState.add_currency("parts", BigNum.from_float(1e5))
	check.call("orbit_hub_upgrade", true, (s1.get("hub") as Hub).upgrade())
	check.call("orbit_site_stage", 2, g.site_manager.levels[0] if g.site_manager else -1)
	# Lumi walks 40 m off the pad with something in the chest.
	var d: Vector3 = g.terrain.local_to_dir(g.start_cell(), 40.0, -25.0)
	p.place_on_sphere(g.terrain.ground(d), -SphereGrid.frame(d).z)
	p.compartment.fill = 3.5
	# [orbC] Two robots: one beside Lumi (near), one at the farthest hub (a far record), with cargo.
	var crew: SphereCrew = so.crews.crew
	var far_hub: int = int(g.sites[g.sites.size() - 1]["cell"])
	var nb: Dictionary = crew.spawn("scoopie", 1, g.grid.cell_at(d), g.start_cell(), "RT-near")
	nb["hopper"] = 5.25
	var fb: Dictionary = crew.spawn("haulbug", 0, far_hub, far_hub, "RT-far")
	fb["carry"] = [3.0, 4.0]
	crew.set_process(false)
	var bot_dirs: Array[Vector3] = [crew.unit_dir(nb), crew.unit_dir(fb)]
	var rad: float = g.grid.radius_m
	check.call("orbit_robot_near_far", "near far", ("near " if crew.is_near(nb) else "far ") + ("near" if crew.is_near(fb) else "far"))
	if AutoGrow.on():
		_auto_grow_setup(s1, so, check)
	SharedRoundtrip.setup(s1, check)  # [v6flat] the shared state the flat round trip used to check
	for i: int in 3:
		await tree.physics_frame
	var live: String = _planet_drift(s1)
	check.call("orbit_planet_count_is_its_states", live.get_slice(" ", 1), live.get_slice(" ", 3))
	var ok: bool = SaveManager.save_game()
	check.call("orbit_saved", true, ok)
	var a: Dictionary = _snap(s1)
	var places_a: Array = _plant_places(s1)
	var shared_a: Dictionary = SharedRoundtrip.snap(s1)
	var disk: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
	check.call("orbit_flat_world_untouched", false, (disk.get("world", {}) as Dictionary).has("hub_level"))
	check.call("orbit_hub_world_saved", 2, int((((disk.get("orbit", {}) as Dictionary).get("hub_worlds", {}) as Dictionary).get("0", {}) as Dictionary).get("hub_level", 0)))
	var s1_target: int = int(s1.get_meta("rt_target", -1))
	var s1_cells: Dictionary = s1.get_meta("rt_cells")
	check.call("orbit_save_has_no_flat_xz", false, JSON.stringify(GameState.orbit.get("lumi", {})).contains("\"pos\""))
	s1.queue_free()
	await tree.process_frame
	await tree.process_frame
	GameState.new_game()
	check.call("orbit_loads", true, SaveManager.load_game())
	GameState.reload_in_memory = true
	var s2: Node = packed.instantiate()
	# [v6qa] The cells and the garden are compared as loaded (on the slice's "built", before a frame
	# of play): the comparison used to come 5 frames later, and anything that works cells in play
	# (robots before the freeze reaches them, the site's growth) made it flaky (v6crew).
	s2.connect("built", func() -> void: s2.set_meta("rt_loaded", _loaded_sig(s2)), CONNECT_ONE_SHOT)
	tree.root.add_child(s2)
	_freeze_crew(s2)  # [orbC] the reloaded robots must not work before the comparison
	for i: int in 5:
		await tree.process_frame
		_freeze_crew(s2)
	s2.set_meta("rt_target", s1_target)
	var b: Dictionary = _snap(s2)
	var ld: Dictionary = s2.get_meta("rt_loaded", {})
	check.call("orbit_loaded_sig_taken", true, not ld.is_empty())
	if not ld.is_empty() and (ld["cells_junk"] != b["cells_junk"] or ld["cells_state"] != b["cells_state"] or ld["garden"] != b["garden"]):
		print("[roundtrip] NOTE cells or garden changed in the frames after the reload (what changes them:)")  # [v6qa] the flake's cause, for CI logs
		_cells_fail_info(ld["raw"], s2.get_meta("rt_cells"), (s2.get("orbit") as SliceOrbit).globe)
	for k2: String in ["cells_junk", "cells_state", "garden", "garden_plants", "garden_growth", "hex_levels"]:
		if ld.has(k2):
			b[k2] = ld[k2]
	if ld.has("raw"):
		s2.set_meta("rt_cells", ld["raw"])
	for k: String in a:
		if k == "sky_spin":  # [orbB] the reloaded sky runs a few frames before the snapshot: within 0.05
			check.call("orbit_sky_spin_within_0.05", true, absf(angle_difference(float(a[k]), float(b[k]))) <= 0.05)
			continue
		check.call("orbit_" + k, a[k], b[k])
	if a["cells_junk"] != b["cells_junk"] or a["cells_state"] != b["cells_state"] or a["garden"] != b["garden"]:
		_cells_fail_info(s1_cells, s2.get_meta("rt_cells"), (s2.get("orbit") as SliceOrbit).globe)
	# [v13goals] Every plant stands where it stood (the slots are made again from the hex's seed) and
	# is the species it was.
	var places_b: Array = _plant_places(s2, places_a)
	check.call("orbit_plants_saved", true, places_a.size() >= 3)
	check.call("orbit_plant_places", "%d plants, sig %d" % [places_a.size(), hash(places_a)], "%d plants, sig %d" % [places_b.size(), hash(places_b)])
	if hash(places_a) != hash(places_b):
		var moved: Array = []
		for i: int in mini(places_a.size(), places_b.size()):
			if places_a[i] != places_b[i]:
				moved.append("%s -> %s" % [str(places_a[i]), str(places_b[i])])
		print("[roundtrip] FAIL-INFO plants: %d differ: %s" % [moved.size(), "; ".join(moved.slice(0, 8))])
	var shared_b: Dictionary = SharedRoundtrip.snap(s2)
	for k: String in shared_a:
		check.call("shared_" + k, shared_a[k], shared_b[k])
	var crew2: SphereCrew = (s2.get("orbit") as SliceOrbit).crews.crew  # [orbC] robots back where they were
	var worst: float = INF if crew2 == null or crew2.robots().size() != 2 else 0.0
	if worst == 0.0:
		for i: int in 2:
			worst = maxf(worst, crew2.unit_dir(crew2.robots()[i]).angle_to(bot_dirs[i]) * rad)
	check.call("orbit_robot_positions_within_1m", true, worst < 1.0)
	# Owner item 110: a save stamped 2 h (and 30 days) in the past, and one from the future, load
	# as they were saved: the crew is restored and nothing is paid or cleaned for the closed time.
	if crew2 != null:
		var so2: SliceOrbit = s2.get("orbit")
		var f2: SphereField = so2.globe.field as SphereField
		var same: bool = true
		for back: float in [7200.0, 30.0 * 86400.0, -7200.0]:
			GameState.saved_unix = Time.get_unix_time_from_system() - back
			var c0: float = GameState.get_currency("cubes").to_float()
			var n0: int = f2.cleaned_count
			so2.crews.restore_crew(so2, GameState.orbit)
			var got: Dictionary = RemoteProgress.arrive(so2.crews)
			same = same and got.is_empty() and GameState.get_currency("cubes").to_float() == c0 and f2.cleaned_count == n0
		check.call("orbit_closed_time_pays_nothing", true, same)
		# Play time on another planet does count: 2 h of it at the full pace is what the fleet's
		# rate says (10%), and the crews' regions are really cleaned.
		var res: Dictionary = so2.crews.catch_up(7200.0, 1.0)
		var flat: Dictionary = CrewRate.fleet_work([{"type": "scoopie", "tier": 1}, {"type": "haulbug", "tier": 0}], 7200.0)
		var fc: float = float(flat["cubes"]) + float(flat["waiting_value"])
		var oc: float = float(res.get("cubes", 0.0)) + float(res.get("waiting_value", 0.0))
		check.call("orbit_other_planet_2h_play_within_10pct", true, fc > 0.0 and absf(oc - fc) / fc <= 0.10 and int(res.get("cells", 0)) > 0)
	s2.queue_free()
	await tree.process_frame
	# [v7planet] Old flat saves migrate onto Verdance's grid only (OrbitMigrate.can_migrate): on any
	# other globe (--orbit-planet) these checks do not apply, and say so instead of failing.
	var mig_f: int = 1 << (OrbitMigrate.FROM_LEVEL + 1)
	var rt_pid: String = GlobeSpec.current_id()
	if int(GlobeSpec.of(rt_pid)["frequency"]) != mig_f:
		print("[roundtrip] SKIP orbit_old_*: old flat saves migrate onto a f=%d globe only; %s is f=%d" % [mig_f, rt_pid, int(GlobeSpec.of(rt_pid)["frequency"])])
	else:
		await _old_save(tree, packed, check)


## An old flat save (tests/fixtures) loads into the globe: its cleaned cells, base level and
## chest come over, Lumi stands on the start site, and the migrated globe saves and reloads.
static func _old_save(tree: SceneTree, packed: PackedScene, check: Callable) -> void:
	var d: Dictionary = SaveManager.read_dict(ProjectSettings.globalize_path("res://tests/fixtures/flat_v4_oldtown.save"))
	check.call("orbit_old_fixture", true, not d.is_empty())
	if d.is_empty():
		return
	SaveManager.write_dict(SaveManager.slot_path(), d)
	GameState.new_game()
	check.call("orbit_old_loads", true, SaveManager.load_game())
	GameState.reload_in_memory = true
	var s: Node = packed.instantiate()
	tree.root.add_child(s)
	for i: int in 5:
		await tree.process_frame
	var so: SliceOrbit = s.get("orbit")
	var g: OrbitPlanet = so.globe
	check.call("orbit_old_migrated", "flat_v%d" % GameState.SAVE_VERSION, str(GameState.orbit.get("migrated", "")))
	check.call("orbit_old_base_level", 2, OrbitSave.hub_level({"hubs": so.hub_states}, 0))
	var clean_cells: int = 0
	for c: int in g.cells.n:
		if g.cells.state[c] == 1 and not g.cells.has_flag(c, SphereCells.F_HUB):
			clean_cells += 1
	check.call("orbit_old_cells_cleaned", true, clean_cells >= 9)
	var p: Patch = s.get("patch")
	check.call("orbit_old_lumi_on_start_site", 0, g.site_at(p.global_position))
	check.call("orbit_old_chest", 2.5, snappedf(p.compartment.fill, 0.01))
	var cubes0: float = GameState.get_currency("cubes").to_float()
	check.call("orbit_old_saved", true, SaveManager.save_game())
	var cd: Dictionary = g.cells.to_dict()
	s.queue_free()
	await tree.process_frame
	GameState.new_game()
	SaveManager.load_game()
	GameState.reload_in_memory = true
	var s2: Node = packed.instantiate()
	tree.root.add_child(s2)
	for i: int in 5:
		await tree.process_frame
	var g2: OrbitPlanet = (s2.get("orbit") as SliceOrbit).globe
	check.call("orbit_old_reload_cells", hash(cd["state"]), hash(g2.cells.to_dict()["state"]))
	check.call("orbit_old_reload_base_level", 2, OrbitSave.hub_level({"hubs": (s2.get("orbit") as SliceOrbit).hub_states}, 0))
	check.call("orbit_old_reload_cubes", cubes0, GameState.get_currency("cubes").to_float())
	s2.queue_free()
	await tree.process_frame
