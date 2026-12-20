extends GutTest
## O085: held manual collection and passive (Auto Collect) collection by the
## real Patch against a simultaneous real SphereCrew Scoopie pickup on the
## same cell. Each piece is collected once, by one actor; volume, Lumi's XP
## and Part rolls follow Lumi's own takes only; the hex pays/emits once.
## Harness: systems/opus/o085/race_harness.gd.

const H := preload("res://systems/opus/o085/race_harness.gd")
const HOME := 100

var _g: SphereGrid
var _t: SphereTerrain
var _saved: Array
var _xp := {}


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.currencies, GameState.upgrades, GameState.orbit,
		get_tree().paused, Loader.active, CradleMode.profile]
	Loader.active = false
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}
	GameState.orbit = {}
	CradleMode.profile = CradleMode.default_profile()
	_xp = {}


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.currencies = _saved[2]
	GameState.upgrades = _saved[3]
	GameState.orbit = _saved[4]
	get_tree().paused = _saved[5]
	Loader.active = _saved[6]
	CradleMode.profile = _saved[7]


func _on_xp(n: int, source: String) -> void:
	_xp[source] = int(_xp.get(source, 0)) + n


## One race. mode "held" or "passive"; order "lumi_first", "crew_first" or "alternate".
func _build(seed_: int, cell_k: int, heading_deg: float, off: Vector2, mode: String, keep: int = 0) -> Dictionary:
	GameState.upgrades = {"baler": 1, "auto_compactor": 1, "lift_strength": 2, "magnet_arm": 1, "auto_collect": 1,
		"compartment_size": 20, "scoop_width": 3}
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {}
	_xp = {}
	var cells := SphereCells.new(_g.cell_count())
	var field := H.LedgerField.new(_g, _t, cells, seed_)
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(cc: int) -> Vector3: return _g.centers[cc]
	var yard := H.Yard.new()
	yard.field = field
	yard.view = yard
	yard.events = yard
	add_child(yard)
	var lvl := LumiLevel.new()
	yard.add_child(lvl)
	lvl.xp_gained.connect(_on_xp)
	var crew := SphereCrew.new()
	crew.visuals = false
	yard.add_child(crew)
	crew.setup(_g, cells, field, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.cell_cleaned.connect(func(cc: int) -> void: yard.on_hex_clean(cc, false))
	var c: int = _g.cells_around(HOME, 1)[cell_k]
	field.materialize(c)
	# Lumi stands in the cell, scoop facing heading_deg.
	var p := H.Collector.new()
	p.world = yard
	var inp := H.HeldInput.new()
	inp.held = mode == "held"
	p.input = inp
	yard.patch = p
	yard.add_child(p)
	p.set_physics_process(false)
	p.set_process(false)
	var ctr: Vector3 = _g.centers[c]
	var f: Basis = SphereGrid.frame(ctr)
	var d: Vector3 = (ctr + (f.x * off.x + f.z * off.y) / _g.radius_m).normalized()
	var fwd: Vector3 = f.z.rotated(d, deg_to_rad(heading_deg))
	fwd = (fwd - d * fwd.dot(d)).normalized()
	p.global_transform = Transform3D(SphereMath.basis_from_up_fwd(d, fwd), surface.ground(d))
	crew.focus = p
	crew.junk_view = null
	if keep > 0:
		# End game: only the `keep` pieces nearest Lumi's scoop are left, and
		# they are the whole hex, so the last 5% flips it clean mid-race.
		var near: Array = []
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 1:
				near.append([field.piece_pos[pid].distance_squared_to(p.scoop_origin()), pid])
		near.sort()
		var kept := 0.0
		for i: int in near.size():
			var pid: int = near[i][1]
			if i < keep:
				kept += field.piece_vol[pid]
			else:
				field.piece_alive[pid] = 0
		# The kept pieces are the last 8% of an otherwise worked hex, so a
		# piece costs the crew what it would in play (units per hex volume).
		field.hex_total[c] = kept / 0.08
		field.hex_left[c] = kept
		cells.set_junk(c, 0.08)
	var u: Dictionary = crew.spawn("scoopie", 0, c)
	crew.order(u, c)
	var v0 := 0.0
	var start_alive := {}
	for pid: int in field.pieces_in(c):
		if field.piece_alive[pid] == 1:
			v0 += field.piece_vol[pid]
			start_alive[pid] = field.piece_vol[pid]
	return {"yard": yard, "field": field, "cells": cells, "crew": crew, "p": p, "u": u, "c": c, "v0": v0, "start_alive": start_alive, "mode": mode}


func _race(seed_: int, cell_k: int, heading_deg: float, off: Vector2, mode: String, order: String, seconds: float = 40.0, keep: int = 0) -> Dictionary:
	var ctx := _build(seed_, cell_k, heading_deg, off, mode, keep)
	var field: H.LedgerField = ctx["field"]
	var crew: SphereCrew = ctx["crew"]
	var p: H.Collector = ctx["p"]
	var u: Dictionary = ctx["u"]
	var c: int = ctx["c"]
	var dt := 1.0 / 30.0
	var now := 0.0
	var seen := {}
	var overlap_ticks := 0  # ticks where both actors removed or bit something
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, cell_k, heading_deg, mode, order])
	for tick: int in int(seconds / dt):
		now += dt
		var lumi_first := order == "lumi_first" or (order == "alternate" and tick % 2 == 0) or (order == "random" and rng.randf() < 0.5)
		var before_r := field.removed.size()
		var before_b := field.bites.size()
		var acts: Array = ["lumi", "crew"] if lumi_first else ["crew", "lumi"]
		var who := {}
		for a: String in acts:
			field.actor = a
			var r0 := field.removed.size() + field.bites.size()
			if a == "lumi":
				p._handle_scoop(dt)
			else:
				if u.get("bot") != null:
					(u["bot"] as SphereBot).step(dt)
				crew.tick(dt)
			if field.removed.size() + field.bites.size() > r0:
				who[a] = true
		if who.size() == 2:
			overlap_ticks += 1
		field.actor = "?"
		# Deliver Lumi's bites on the sim clock (the flight is 0.4-0.52 s).
		for ticket: int in p._incoming.keys():
			if not seen.has(ticket):
				seen[ticket] = now
			elif now - float(seen[ticket]) >= 0.52:
				p._deliver_field_bite(ticket)
		if field.hex_clean[c] == 1 and p._incoming.is_empty() and tick > 30:
			break
	return _ledger(ctx, order, overlap_ticks)


func _ledger(ctx: Dictionary, order: String, overlap_ticks: int) -> Dictionary:
	var field: H.LedgerField = ctx["field"]
	var crew: SphereCrew = ctx["crew"]
	var p: H.Collector = ctx["p"]
	var u: Dictionary = ctx["u"]
	var c: int = ctx["c"]
	var yard: H.Yard = ctx["yard"]
	var mode: String = ctx["mode"]
	var v0: float = ctx["v0"]
	var start_alive: Dictionary = ctx["start_alive"]
	for ticket: int in p._incoming.keys():
		p._deliver_field_bite(ticket)
	# Independent ledger.
	var lumi_vol := 0.0
	var lumi_bites := 0
	var empty_bites := 0
	for b: Array in field.bites:
		if b[0] == "lumi":
			lumi_vol += float(b[2])
			lumi_bites += 1
			if float(b[2]) <= 0.0:
				empty_bites += 1
	var crew_vol := 0.0
	var crew_n := 0
	var lumi_whole := 0
	var foreign := 0
	for pid: int in field.removed:
		var row: Array = field.removed[pid]
		if not start_alive.has(pid):
			foreign += 1
			continue
		if row[0] == "crew":
			crew_vol += float(row[1])
			crew_n += 1
		elif row[0] == "lumi":
			lumi_whole += 1
	var swept := 0.0
	var alive_end := 0.0
	for pid: int in start_alive:
		if field.piece_alive[pid] == 1:
			alive_end += field.piece_vol[pid]
		elif not field.removed.has(pid):
			swept += field.piece_vol[pid]
	var upc: float = crew.units_per(c)
	var per_unit: float = upc / maxf(field.hex_total[c], 0.001)
	var junk_removed := 0.0
	for k: Variant in (GameState.stats.get("junk_removed", {}) as Dictionary).values():
		junk_removed += float(k)
	var calls: Array = yard.clean_calls.get(c, [0, 0])
	var res := {
		"cell": c, "mode": mode, "order": order, "v0": v0, "lumi_vol": lumi_vol, "crew_vol": crew_vol,
		"swept": swept, "alive_end": alive_end, "gap": v0 - (lumi_vol + crew_vol + swept + alive_end),
		"lumi_bites": lumi_bites, "lumi_whole": lumi_whole, "empty_bites": empty_bites, "crew_pieces": crew_n,
		"foreign_removed": foreign, "dup_remove": field.dup_remove, "takes": p.takes, "rolls": p.rolls,
		"xp_scoop": int(_xp.get("scoop", 0)), "xp_hex": int(_xp.get("hex_cleaned", 0)),
		"clean_lumi": int(calls[0]), "clean_crew": int(calls[1]), "hex_clean": field.hex_clean[c],
		"chest": p.compartment.fill + p.compartment.pending, "junk_removed": junk_removed,
		"crew_units": float(u["log"]["junk"]), "crew_units_from_pieces": crew_vol * per_unit,
		"overlap_ticks": overlap_ticks, "stats_hexes": int(GameState.stats.get("hexes_cleaned", 0)),
	}
	yard.free()
	return res


func _check(r: Dictionary) -> void:
	var tag := "%s %s cell %d" % [r["mode"], r["order"], r["cell"]]
	assert_almost_eq(float(r["gap"]), 0.0, 0.0005, tag + ": volume conserved")
	assert_eq(int(r["dup_remove"]), 0, tag + ": no second removal of a removed piece")
	assert_eq(int(r["empty_bites"]), 0, tag + ": Lumi never bites a gone piece")
	assert_eq(int(r["xp_scoop"]), int(r["lumi_bites"]), tag + ": one scoop XP per Lumi take")
	assert_eq(int(r["rolls"]), int(r["lumi_bites"]), tag + ": one Part roll per Lumi take")
	assert_eq(int(r["takes"]), int(r["lumi_bites"]))
	assert_almost_eq(float(r["chest"]), float(r["lumi_vol"]), 0.0005, tag + ": chest holds exactly Lumi's volume")
	assert_almost_eq(float(r["junk_removed"]), float(r["lumi_vol"]), 0.0005, tag + ": junk_removed stat = Lumi's volume")
	assert_lte(int(r["clean_lumi"]) + int(r["clean_crew"]), 1, tag + ": hex clean flow runs at most once")
	assert_eq(int(r["xp_hex"]), 25 * (int(r["clean_lumi"]) + int(r["clean_crew"])), tag + ": hex XP once")
	assert_lte(int(r["stats_hexes"]), 1)
	# The crew is paid in work units; it may be paid the hex's last-5% write-off
	# (F071), never for Lumi's volume.
	var crew_cap: float = float(r["crew_units_from_pieces"]) + (float(r["swept"]) + float(r["alive_end"])) * float(r["crew_units_from_pieces"]) / maxf(float(r["crew_vol"]), 0.0001) + 0.01
	if float(r["crew_vol"]) > 0.0:
		assert_lte(float(r["crew_units"]), crew_cap, tag + ": crew units never include Lumi's take")


func test_held_and_passive_race_a_scoopie_in_every_frame_order() -> void:
	var n := 0
	var both := 0
	var overlap := 0
	var lumi_total := 0
	var crew_total := 0
	for mode: String in ["held", "passive"]:
		for order: String in ["lumi_first", "crew_first", "alternate", "random"]:
			for k: int in [1, 3]:
				var r := _race(7, k, 30.0 * k, Vector2(1.5, -1.0), mode, order)
				print("[o085] %s" % str(r))
				_check(r)
				n += 1
				lumi_total += int(r["lumi_bites"])
				crew_total += int(r["crew_pieces"])
				overlap += int(r["overlap_ticks"])
				if int(r["lumi_bites"]) > 0 and int(r["crew_pieces"]) > 0:
					both += 1
	print("[o085] races %d, both actors took pieces in %d, same-tick takes %d, Lumi takes %d, crew pieces %d" % [n, both, overlap, lumi_total, crew_total])
	assert_gt(both, n / 2, "the actors really contend for the same cell")
	assert_gt(overlap, 0, "some frames had both actors taking in the same tick")


## The last pieces of a hex: both actors are on them, the 95% flip and the
## final crumbs happen mid-race. Exactly one clean flow, whoever wins.
func test_final_pieces_race_flips_the_hex_once() -> void:
	var flips := {"lumi": 0, "crew": 0}
	var n := 0
	for mode: String in ["held", "passive"]:
		for order: String in ["lumi_first", "crew_first", "random"]:
			for k: int in [0, 1, 3, 5]:
				for keep: int in [4, 9]:
					var r := _race(11 + k, k, 60.0 * k, Vector2(0.5 * k, -0.5), mode, order, 60.0, keep)
					print("[o085-end] %s" % str(r))
					_check(r)
					n += 1
					assert_eq(int(r["hex_clean"]), 1, "the hex finishes")
					assert_eq(int(r["clean_lumi"]) + int(r["clean_crew"]), 1, "exactly one clean flow")
					if int(r["clean_lumi"]) == 1:
						flips["lumi"] += 1
					else:
						flips["crew"] += 1
	print("[o085-end] races %d, flips %s" % [n, str(flips)])
	assert_gt(int(flips["lumi"]), 0, "Lumi wins some final pieces")
	assert_gt(int(flips["crew"]), 0, "the crew wins some final pieces")


## Forced collision: in ONE frame, Lumi's held scoop and a Scoopie at reach
## with its work time banked both want the same piece X. Both frame orders,
## X small (whole take) and X large (Lumi bites 1.22, the crew takes the rest).
func test_same_piece_same_frame_both_orders() -> void:
	for big: bool in [false, true]:
		for lumi_first: bool in [true, false]:
			var ctx := _build(7, 3, 30.0, Vector2(1.5, -1.0), "held", 3)
			var field: H.LedgerField = ctx["field"]
			var crew: SphereCrew = ctx["crew"]
			var p: H.Collector = ctx["p"]
			var u: Dictionary = ctx["u"]
			var c: int = ctx["c"]
			var x := Pace.find_scoop_target(field, p.scoop_origin(), p.forward(), p.stat("scoop_reach"), p.stat("scoop_width"), Pace.lift_class())
			assert_gte(x, 0, "Lumi has a target")
			if x < 0:
				(ctx["yard"] as Node).free()
				continue
			if big:
				var add := 3.0 - field.piece_vol[x]
				field.piece_vol[x] = 3.0
				field.hex_left[c] += add
				field.hex_total[c] += add / 0.08
				ctx["v0"] = float(ctx["v0"]) + add
				(ctx["start_alive"] as Dictionary)[x] = 3.0
			var b: SphereBot = u["bot"]
			assert_not_null(b, "a near Scoopie")
			b.global_position = field.piece_pos[x]
			u["job"] = c
			u["mode"] = "work"
			u["pid"] = x
			u["reach_at"] = field.piece_pos[x]
			u["acc"] = 1000.0
			u["piece_t"] = 0.0
			var vol_before := field.piece_vol[x]
			var dt := 1.0 / 60.0
			for a: String in (["lumi", "crew"] if lumi_first else ["crew", "lumi"]):
				field.actor = a
				if a == "lumi":
					p._handle_scoop(dt)
				else:
					crew._work_pieces(u, c, dt)
			field.actor = "?"
			var tag := "%s, %s first" % ["big" if big else "small", "Lumi" if lumi_first else "crew"]
			var lumi_bit := 0.0
			for row: Array in field.bites:
				if row[0] == "lumi" and int(row[1]) == x:
					lumi_bit += float(row[2])
			var crew_got := 0.0
			if field.removed.has(x) and field.removed[x][0] == "crew":
				crew_got = float(field.removed[x][1])
			var left := field.piece_vol[x] if field.piece_alive[x] == 1 else 0.0
			print("[o085-forced] %s: X=%d vol %.3f -> Lumi %.3f, crew %.3f, left %.3f, removed by %s" % [tag, x, vol_before, lumi_bit, crew_got, left, str(field.removed.get(x, ["-"])[0])])
			assert_almost_eq(lumi_bit + crew_got + left, vol_before, 0.0001, tag + ": X's volume splits exactly")
			assert_eq(field.dup_remove, 0, tag)
			if not big:
				assert_true((lumi_bit > 0.0) != (crew_got > 0.0), tag + ": exactly one actor takes X")
			elif lumi_first:
				assert_almost_eq(lumi_bit, SphereField.FLAT_BITE_VOL, 0.0001, tag + ": Lumi bites first")
				assert_almost_eq(crew_got, 3.0 - SphereField.FLAT_BITE_VOL, 0.0001, tag + ": the crew gets only the rest")
			var r := _ledger(ctx, "forced", 1)
			r["mode"] = "forced " + tag
			_check(r)
