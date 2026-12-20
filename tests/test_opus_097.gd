extends GutTest
## O097 · Beetle pursuit across cell borders. Kill reward vs tile completion,
## duplicate hits and despawn. Every case drives the production
## ScrapBeetles._physics_process() toss loop (input -> tin flight -> _impact),
## not _impact() alone, while Lumi moves over real SphereGrid cell borders.
## Invariant: parts paid == REWARD * kills, each kill pays its spawn cell's
## claim exactly once, and nothing else (tile cleanup, despawn, repeated
## input, re-approach) pays or sets a claim.

const Bugs := preload("res://planet/sites/scrap_beetles.gd")
const SEED := 97


class Yard extends Node3D:
	var hud: HUD

	func any_modal_open() -> bool:
		return false


## Counting shim: production _impact() runs unchanged via super(); the shim only
## records that the tin actually landed and whether it was the killing hit.
class Probe extends "res://planet/sites/scrap_beetles.gd":
	var landed := 0
	var kills := 0

	func _impact(at: Vector3) -> void:
		landed += 1
		if hits == 1:
			kills += 1
		super(at)


class Held extends InputSource:
	var on := true

	func scoop_held() -> bool:
		return on


var b: Probe
var globe: OrbitPlanet
var cam: Camera3D
var held: Held
var _snapshot: Dictionary


func before_each() -> void:
	_snapshot = GameState.to_dict().duplicate(true)
	GameState.new_game()
	b = Probe.new()
	add_child_autofree(b)
	b.set_physics_process(false)
	b.lumi = Patch.new()
	add_child_autofree(b.lumi)
	b.lumi.set_physics_process(false)
	b.lumi.cine_hold = false
	held = Held.new()
	b.lumi.input = held
	b.sites = autofree(OrbitSites.new())
	b.sites.sm = autofree(SiteManager.new())
	var so: SliceOrbit = autofree(SliceOrbit.new())
	b.sites.so = so
	so.cam = autofree(SphereCam.new())
	so.w = autofree(Yard.new())
	globe = autofree(OrbitPlanet.new())
	so.globe = globe
	globe.grid = SphereGrid.for_freq(16)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.terrain = SphereTerrain.new(globe.grid)
	b.lumi.sphere = SphereSurface.new(globe.grid.radius_m)
	cam = Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()


func after_each() -> void:
	GameState.from_dict(_snapshot)


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _claims() -> Array:
	return GameState.flags.keys().filter(func(k: String) -> bool: return k.begins_with("scrap_beetle_"))


## Real spawn candidates on the frequency 16 globe, in id order.
func _spawns(limit: int) -> Array[int]:
	var out: Array[int] = []
	for id: int in globe.grid.cell_count():
		if hash(id) % 43 != 0:
			continue
		var pt := globe.terrain.ground(globe.grid.centers[id])
		b.lumi.global_position = pt + SphereGrid.frame(pt.normalized()).x * 4.0
		b._find()
		if b.cell == id:
			out.append(id)
		if b.cell >= 0:
			b._clear()
		if out.size() >= limit:
			break
	return out


## Lumi on an orbit of radius r (m) and bearing theta around the beetle,
## standing on real terrain, camera behind him aimed at the beetle.
func _place(id: int, r: float, theta: float) -> int:
	var up := globe.grid.centers[id].normalized()
	var f := SphereGrid.frame(up)
	var pt := globe.terrain.ground(up)
	var at := globe.terrain.ground((pt + (f.x * cos(theta) + f.z * sin(theta)) * r).normalized())
	b.lumi.global_position = at
	var lup := at.normalized()
	var toward := (pt - at).slide(lup).normalized()
	cam.global_position = at + lup * 2.0 - toward * 3.0
	cam.look_at(pt + lup * 0.6, lup)
	return globe.grid.cell_at(at.normalized())


class Run:
	var frames := 0
	var tosses := 0
	var impacts := 0
	var kills := 0
	var cells := {}
	var crossings := 0


## Pursue: sweep around the beetle crossing cell borders, scoop held.
## Counts tosses (flight start), impacts (hits rising) and kills (hits 1->0
## while the encounter disappears through _impact).
func _pursue(id: int, rng: RandomNumberGenerator, dt: float, seconds: float, r0: float, r1: float, spin: float, run: Run) -> void:
	var theta := rng.randf() * TAU
	var last := -1
	var t := 0.0
	while t < seconds:
		var r := lerpf(r0, r1, 0.5 + 0.5 * sin(t * 0.7))
		theta += spin * dt
		var here := _place(id, r, theta)
		run.cells[here] = true
		if last >= 0 and here != last:
			run.crossings += 1
		last = here
		var f0: float = b._flight
		var c0: int = b.cell
		var l0 := b.landed
		var k0 := b.kills
		b._physics_process(dt)
		if f0 < 0.0 and b._flight >= 0.0:
			run.tosses += 1
		run.impacts += b.landed - l0
		if b.kills > k0:
			assert_eq(c0, id, "the kill is the pursued encounter")
			assert_eq(b.cell, -1, "a landed second hit ends the encounter")
			run.kills += b.kills - k0
		run.frames += 1
		t += dt


func test_pursuit_across_borders_pays_once_per_kill_at_each_frame_rate() -> void:
	var ids := _spawns(6)
	assert_gte(ids.size(), 4, "real spawn candidates")
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var total_kills := 0
	var total_crossings := 0
	for dt: float in [1.0 / 144.0, 1.0 / 60.0, 1.0 / 30.0, 0.25]:
		for id: int in ids:
			var before := _parts()
			_place(id, 8.0, 0.0)
			b._find()
			assert_eq(b.cell, id, "encounter found for %d" % id)
			var run := Run.new()
			_pursue(id, rng, dt, 6.0, 5.0, 14.0, 0.9, run)
			var paid := _parts() - before
			total_crossings += run.crossings
			total_kills += run.kills
			# One kill only; afterwards this cell can never respawn.
			assert_eq(run.kills, 1, "dt=%.4f id=%d kills" % [dt, id])
			assert_eq(paid, float(Bugs.REWARD), "dt=%.4f id=%d paid" % [dt, id])
			assert_true(GameState.flags.has("scrap_beetle_%d" % id), "claim belongs to the spawn cell")
			assert_eq(run.tosses, run.impacts, "every toss lands once, no tin is double counted")
			assert_eq(run.impacts, 2, "two hits per kill")
			gut.p("O097 dt=%.4f id=%d frames=%d tosses=%d impacts=%d kills=%d cells=%d crossings=%d paid=%.0f" % [dt, id, run.frames, run.tosses, run.impacts, run.kills, run.cells.size(), run.crossings, paid])
		# Next frame rate starts from unclaimed cells again.
		GameState.new_game()
	# Claims name spawn cells only, never the cells Lumi crossed.
	assert_gt(total_crossings, 0, "pursuit really crossed cell borders")
	assert_eq(total_kills, ids.size() * 4)
	gut.p("O097 seed=%d spawns=%s kills=%d crossings=%d" % [SEED, str(ids), total_kills, total_crossings])


func test_crossed_cells_get_no_claim_and_a_second_pass_pays_nothing() -> void:
	var ids := _spawns(3)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var id: int = ids[0]
	_place(id, 8.0, 0.0)
	b._find()
	var run := Run.new()
	_pursue(id, rng, 1.0 / 60.0, 6.0, 5.0, 14.0, 0.9, run)
	assert_eq(_claims(), ["scrap_beetle_%d" % id])
	var after_kill := _parts()
	# Keep chasing, scoop held, round the same spot and across every crossed cell.
	var again := Run.new()
	_pursue(id, rng, 1.0 / 60.0, 20.0, 3.0, 17.0, 1.3, again)
	assert_eq(_parts(), after_kill, "no reward for the spent encounter")
	assert_eq(again.kills, 0)
	assert_eq(_claims(), ["scrap_beetle_%d" % id])
	# Save + Continue, then come back from the opposite side.
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	_place(id, 8.0, PI)
	b._find()
	assert_ne(b.cell, id)
	_pursue(id, rng, 1.0 / 60.0, 6.0, 5.0, 14.0, -0.9, again)
	assert_eq(_parts(), after_kill)


## Completing tiles while pursuing. Cleaning cells Lumi crosses is neutral; cleaning
## the beetle's own cell ends the encounter without pay (tile completion never pays
## the beetle reward). Measures the F190 timing loss on the real toss loop.
func test_tile_completion_never_pays_and_crossed_tiles_do_not_matter() -> void:
	var ids := _spawns(2)
	var id: int = ids[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	# (a) Clean every cell Lumi steps on except the beetle cell.
	_place(id, 8.0, 0.0)
	b._find()
	var before := _parts()
	var theta := 0.0
	var swept_kills := 0
	var swept := {}
	for i: int in 600:
		theta += 0.9 / 60.0
		var here := _place(id, lerpf(5.0, 14.0, 0.5 + 0.5 * sin(i / 60.0 * 0.7)), theta)
		if here != id:
			globe.cells.set_junk(here, 0.0)
			swept[here] = true
		var c0: int = b.cell
		b._physics_process(1.0 / 60.0)
		if c0 == id and b.cell < 0:
			swept_kills += 1
			break
	assert_eq(swept_kills, 1)
	assert_gte(swept.size(), 2, "completed several crossed tiles during the chase")
	assert_eq(_parts() - before, float(Bugs.REWARD))
	assert_eq(_claims(), ["scrap_beetle_%d" % id])
	# (b) Clean the beetle's own cell at each stage of a two-hit encounter.
	var outcomes := {}
	for stage: String in ["before_toss", "first_flight", "after_first", "second_flight_99"]:
		GameState.new_game()
		globe.cells = SphereCells.new(globe.grid.cell_count())
		b._clear()
		_place(id, 8.0, 0.0)
		b._find()
		assert_eq(b.cell, id)
		before = _parts()
		var cleaned := false
		var steps := 0
		var kills := 0
		var impacts := 0
		while b.cell == id and steps < 400:
			var h: int = b.hits
			var f: float = b._flight
			var hit := (stage == "before_toss" and f < 0.0 and h == 0) \
				or (stage == "first_flight" and h == 0 and f > 0.5) \
				or (stage == "after_first" and h == 1 and f < 0.0) \
				or (stage == "second_flight_99" and h == 1 and f >= 0.0 and f + (1.0 / 60.0) / Bugs.TOSS_S >= 1.0)
			if hit and not cleaned:
				globe.cells.set_junk(id, 0.0)
				cleaned = true
			var l0 := b.landed
			var k0 := b.kills
			b._physics_process(1.0 / 60.0)
			impacts += b.landed - l0
			kills += b.kills - k0
			steps += 1
		var paid := _parts() - before
		var claimed := GameState.flags.has("scrap_beetle_%d" % id)
		outcomes[stage] = {"paid": paid, "claim": claimed, "impacts": impacts, "kills": kills}
		assert_true(cleaned, stage)
		# Rewards belong to kills: tile completion itself never pays or claims.
		assert_eq(paid, float(Bugs.REWARD * kills), "pay only for a kill (%s)" % stage)
		assert_eq(claimed, kills == 1, "claim only for a kill (%s)" % stage)
		assert_true(kills == 0 or impacts == 2, "a kill is two real impacts (%s)" % stage)
		# A restored cell never starts a new encounter.
		b._find()
		assert_ne(b.cell, id, "restored cell never respawns (%s)" % stage)
	# Base 6762a034: cleanup cancels every stage, so every engaged encounter is lost.
	# With the O097 patch only the unengaged stage is cancelled.
	var lost := 0
	for k: String in outcomes:
		if outcomes[k]["kills"] == 0:
			lost += 1
	gut.p("O097 tile completion lost_engaged_or_not=%d of 4" % lost)
	gut.p("O097 tile completion outcomes=%s" % str(outcomes))


## Despawn: run past 65 m with a tin in the air after the first hit.
func test_despawn_mid_flight_pays_nothing_and_return_needs_two_fresh_hits() -> void:
	var ids := _spawns(2)
	var id: int = ids[0]
	_place(id, 8.0, 0.0)
	b._find()
	var before := _parts()
	var steps := 0
	while b.hits < 1 and steps < 300:
		b._physics_process(1.0 / 60.0)
		steps += 1
	assert_eq(b.hits, 1)
	while b._flight < 0.0 and steps < 600:
		b._physics_process(1.0 / 60.0)
		steps += 1
	assert_gte(b._flight, 0.0, "second tin in the air")
	# Flee along the surface across many borders until the encounter drops.
	var r := 8.0
	var crossed := {}
	while b.cell == id and r < 120.0:
		r += 3.0
		crossed[_place(id, r, 0.0)] = true
		b._physics_process(1.0 / 60.0)
	assert_eq(b.cell, -1, "despawned by distance")
	assert_gt(crossed.size(), 3, "ran over several cell borders")
	assert_eq(_parts(), before)
	assert_false(GameState.flags.has("scrap_beetle_%d" % id))
	assert_false(b._tin.visible)
	# Come back: damage was not banked.
	_place(id, 8.0, PI)
	b._find()
	assert_eq(b.cell, id)
	assert_eq(b.hits, 0)
	var run := Run.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_pursue(id, rng, 1.0 / 60.0, 6.0, 5.0, 14.0, 0.9, run)
	assert_eq(run.impacts, 2, "two fresh hits needed after despawn")
	assert_eq(_parts() - before, float(Bugs.REWARD))


## Duplicate hits: scoop held through every frame, including the impact frame and
## a pathological 1 s hitch, never stacks tins or lands a third hit.
func test_held_scoop_and_hitches_never_stack_tins() -> void:
	var ids := _spawns(2)
	var id: int = ids[0]
	_place(id, 8.0, 0.0)
	b._find()
	var before := _parts()
	var max_hits := 0
	var tosses := 0
	for dt: float in [1.0, 0.001, 1.0, 0.001, 1.0, 0.001, 1.0, 0.001]:
		var f0: float = b._flight
		b._physics_process(dt)
		if f0 < 0.0 and b._flight >= 0.0:
			tosses += 1
		max_hits = maxi(max_hits, b.hits)
	assert_eq(tosses, 2)
	assert_eq(b.landed, 2, "two tins landed, no third")
	assert_eq(b.kills, 1)
	assert_lte(max_hits, 1)
	assert_eq(_parts() - before, float(Bugs.REWARD))
	assert_eq(_claims().size(), 1)
