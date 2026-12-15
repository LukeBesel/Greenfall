extends GutTest
## [F060] The signal session (systems/fable/f060/signal_session.gd): seeded campaigns of level
## upgrades, test-radius changes, trips, base restores and batches of orders on a small planet
## laid out like Verdance, each step checked against rules computed apart from the session; three
## deliberately wrong sessions that the same checks must catch; and one trip on a real new game.

const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")
const SignalNetwork := preload("res://systems/fable/f056/signal_network.gd")
const SignalSession := preload("res://systems/fable/f060/signal_session.gd")
const Faulty := preload("res://tools/fable/f060/session_faults.gd")
const Reach := preload("res://tools/fable/f056/reach_report.gd")

var _mini: SphereGrid
var _net: SignalNetwork
var _dirs: Array[Vector3] = []


func before_all() -> void:
	var real := SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	_dirs = Reach.dirs_of(real, Reach.VERDANCE_CELLS)
	_mini = SphereGrid.for_hex_size(5, 10.0)
	# Reaches scaled so the small planet has the same mix of small and large masks; Lumi's steps
	# are widened so a level is several rings of hexes.
	var s: float = _mini.radius_m / real.radius_m
	var relay: Array[float] = []
	var link: Array[float] = []
	for v: float in SignalNetwork.PROPOSED_RELAY_M:
		relay.append(v * s)
	for v: float in SignalNetwork.PROPOSED_LINK_M:
		link.append(v * s)
	_net = SignalNetwork.new(_mini, relay, link, [30.0, 50.0, 80.0, 120.0, 170.0])


## The live hexes worked out from the plain facts, with no use of the session or the mask class.
func _expected_live(lumi: Vector3, linked: bool, level: int, cap: float, bases: Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_mini.cell_count())
	var src: Array = []
	var limit: float = cap if cap >= 0.0 else INF
	if linked and lumi != Vector3.ZERO:
		src.append([lumi, minf(_net.lumi_reach_m(level), limit)])
	for i: int in _net.solve(bases, lumi if linked else Vector3.ZERO, level)["live"]:
		src.append([(bases[i]["dir"] as Vector3).normalized(), minf(_net.relay_reach_m(int(bases[i]["level"])), limit)])
	for pair: Array in src:
		var d: Vector3 = pair[0]
		out[_mini.cell_at(d)] = 1
		var lim: float = cos(float(pair[1]) / _mini.radius_m)
		for c: int in _mini.cell_count():
			if _mini.centers[c].dot(d) >= lim:
				out[c] = 1
	return out


## Plays one seeded campaign on `s`. Returns "" or the first rule broken.
func _campaign(s: SignalSession, seed_value: int, steps: int = 45) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var world: Array = []   # an Array, so the callables below see every later change
	world.resize(_mini.cell_count())
	for c: int in _mini.cell_count():
		world[c] = 1 if rng.randf() < 0.6 else 0
	var truth: Dictionary = {}   # order id -> stage index, advancing whether or not anyone sees it
	var live := PackedByteArray()
	var box: Array = [live]  # the callables read the current live set through this
	var broke: Array[String] = []
	var work := func(c: int) -> bool:
		if (box[0] as PackedByteArray)[c] == 0 and broke.is_empty():
			broke.append("read hex %d outside the signal" % c)
		return world[c] == 1
	var stage := func(id: Variant) -> String:
		if broke.is_empty() and (box[0] as PackedByteArray)[int(s.orders[id]["cell"])] == 0:
			broke.append("read order %s outside the signal" % str(id))
		return SignalSession.STAGES[int(truth.get(id, 0))]
	# The plain facts, tracked here.
	var lumi: Vector3 = _dirs[0]
	var linked: bool = true
	var level: int = 0
	var cap: float = -1.0
	var restored: Array[int] = [0]
	var levels: Dictionary = {0: 1}
	var bases: Array = Reach.bases_at(_mini, _dirs, restored, levels)
	var ever := PackedByteArray()
	ever.resize(_mini.cell_count())
	var next_id: int = 0
	live = _expected_live(lumi, linked, level, cap, bases)
	box[0] = live
	for c: int in live.size():
		if live[c] == 1:
			ever[c] = 1
	s.apply({"type": "bases", "bases": bases}, work, stage)
	s.apply({"type": "arrive", "dir": lumi}, work, stage)
	for step: int in steps:
		# The world moves on everywhere, seen or not.
		for _k: int in 40:
			world[rng.randi_range(0, world.size() - 1)] = 0
		for id: Variant in truth.keys():
			if rng.randf() < 0.3:
				truth[id] = mini(2, int(truth[id]) + 1)
		var before: Dictionary = s.report()
		var before_live: PackedByteArray = live.duplicate()
		var ev: Dictionary = {"type": "tick"}
		var roll: float = rng.randf()
		var shrink: bool = false
		if roll < 0.12:
			ev = {"type": "earn", "level": rng.randi_range(0, 4)}
			level = maxi(level, int(ev["level"]))
		elif roll < 0.32:
			var m: float = -1.0 if rng.randf() < 0.35 else rng.randf_range(0.0, 150.0)
			shrink = m >= 0.0 and (cap < 0.0 or m <= cap)
			ev = {"type": "test_radius", "m": m}
			cap = m
		elif roll < 0.42:
			ev = {"type": "depart"}
			linked = false
		elif roll < 0.57:
			var to: Vector3 = _dirs[rng.randi_range(0, 9)]
			ev = {"type": "arrive" if rng.randf() < 0.6 else "move", "dir": to}
			if str(ev["type"]) == "arrive" or linked:
				lumi = to
				linked = true
		elif roll < 0.72:
			var i: int = rng.randi_range(1, 9)
			if restored.has(i):
				levels[i] = mini(5, int(levels[i]) + 1)
			else:
				restored.append(i)
				levels[i] = 2
			bases = Reach.bases_at(_mini, _dirs, restored, levels)
			ev = {"type": "bases", "bases": bases}
		elif roll < 0.92:
			var batch: Array = []
			var pool: Array = (before["cells"] as Dictionary).keys()
			for _n: int in rng.randi_range(2, 6):
				var c: int = int(pool[rng.randi_range(0, pool.size() - 1)]) if not pool.is_empty() and rng.randf() < 0.8 else rng.randi_range(0, world.size() - 1)
				batch.append({"id": "o%03d" % next_id, "cell": c})
				next_id += 1
			if batch.size() > 2:
				batch.append({"id": "o%03d" % next_id, "cell": batch[0]["cell"]})  # two orders for one hex
				next_id += 1
			ev = {"type": "orders", "orders": batch}
		live = _expected_live(lumi, linked, level, cap, bases)
		box[0] = live
		for c: int in live.size():
			if live[c] == 1:
				ever[c] = 1
		# The same batch listed backwards must end the same way.
		var twin_out: Variant = null
		if str(ev["type"]) == "orders":
			var twin := SignalSession.new(_net)
			twin.from_dict(s.to_dict())
			var back: Array = (ev["orders"] as Array).duplicate()
			back.reverse()
			var quiet_work := func(c: int) -> bool: return world[c] == 1
			var quiet_stage := func(id: Variant) -> String: return SignalSession.STAGES[int(truth.get(id, 0))]
			twin_out = twin.apply({"type": "orders", "orders": back}, quiet_work, quiet_stage)
		var out: Dictionary = s.apply(ev, work, stage)
		if not broke.is_empty():
			return "step %d (%s): %s" % [step, ev["type"], broke[0]]
		for id: Variant in out["accepted"]:
			truth[id] = 0
		var after: Dictionary = s.report()
		var m: SignalMask = s.live_mask()
		for c: int in live.size():
			if (live[c] == 1) != m.sees_cell(c):
				return "step %d (%s): hex %d live by the facts %s, by the session %s" % [step, ev["type"], c, live[c] == 1, m.sees_cell(c)]
		if int(after["level"]) != level:
			return "step %d (%s): level %d, earned %d" % [step, ev["type"], after["level"], level]
		var cells_before: Dictionary = before["cells"]
		var cells_after: Dictionary = after["cells"]
		for c: Variant in cells_before:
			if not cells_after.has(c):
				return "step %d (%s): hex %d was known and is gone" % [step, ev["type"], c]
			if live[int(c)] == 0 and cells_after[c]["work"] != cells_before[c]["work"]:
				return "step %d (%s): hex %d changed while out of signal" % [step, ev["type"], c]
		for c: Variant in cells_after:
			if ever[int(c)] == 0:
				return "step %d (%s): hex %d is shown and was never in signal" % [step, ev["type"], c]
			if live[int(c)] == 1 and bool(cells_after[c]["work"]) != (world[int(c)] == 1):
				return "step %d (%s): live hex %d shows stale work" % [step, ev["type"], c]
		if shrink:
			if cells_after.size() != cells_before.size():
				return "step %d: a smaller test radius changed what is known (%d to %d hexes)" % [step, cells_before.size(), cells_after.size()]
			for c: int in live.size():
				if live[c] == 1 and before_live[c] == 0:
					return "step %d: a smaller test radius brought hex %d into signal" % [step, c]
		var orders_before: Dictionary = before["orders"]
		var orders_after: Dictionary = after["orders"]
		for id: Variant in orders_before:
			if not orders_after.has(id):
				return "step %d (%s): order %s is gone" % [step, ev["type"], id]
			if SignalSession.STAGES.find(orders_after[id]["stage"]) < SignalSession.STAGES.find(orders_before[id]["stage"]):
				return "step %d (%s): order %s went backwards" % [step, ev["type"], id]
		var per_hex: Dictionary = {}
		for id: Variant in orders_after:
			var o: Dictionary = orders_after[id]
			if bool(o["contact"]) != (live[int(o["cell"])] == 1):
				return "step %d: order %s contact is wrong" % [step, id]
			if bool(o["contact"]) and str(o["stage"]) != SignalSession.STAGES[int(truth[id])]:
				return "step %d: order %s in contact shows a stale stage" % [step, id]
			if str(o["stage"]) != "done":
				if per_hex.has(o["cell"]):
					return "step %d: two open orders on hex %d" % [step, o["cell"]]
				per_hex[o["cell"]] = true
		for id: Variant in out["accepted"]:
			if before_live.size() > 0 and live[int(orders_after[id]["cell"])] == 0:
				return "step %d: order %s accepted outside the signal" % [step, id]
		if twin_out != null and (str(_sorted(twin_out["accepted"])) != str(_sorted(out["accepted"])) or str(twin_out["rejected"]) != str(out["rejected"]) and _sorted((twin_out["rejected"] as Dictionary).keys()) != _sorted((out["rejected"] as Dictionary).keys())):
			return "step %d: the same batch listed backwards ended differently" % step
		# Continue: now and then the session is saved and loaded mid-campaign.
		if step % 9 == 8:
			var saved: Dictionary = s.to_dict()
			s.from_dict(bytes_to_var(var_to_bytes(saved)))  # binary: positions come back exact
			if str(s.report()) != str(after):
				return "step %d: save and load changed the report" % step
	return ""


func _sorted(a: Array) -> Array:
	var b: Array = a.duplicate()
	b.sort()
	return b


func test_seeded_campaigns_keep_every_rule() -> void:
	var orders: int = 0
	var known: int = 0
	for seed_value: int in 30:
		var s := SignalSession.new(_net)
		var bad: String = _campaign(s, 6000 + seed_value)
		if bad != "":
			fail_test("seed %d: %s" % [seed_value, bad])
			return
		orders += s.orders.size()
		known += s.remembered.size()
	print("[f060] 30 seeded campaigns x 45 events: no rule broken; %d orders accepted and all kept, %d hexes known on average at the end" % [orders, known / 30])
	assert_gt(orders, 100, "the campaigns do give orders")
	assert_gt(known / 30, 200)


func test_the_checks_catch_three_wrong_sessions() -> void:
	for fault: String in ["forget", "peek", "level"]:
		var caught: int = 0
		var first: String = ""
		for seed_value: int in 10:
			var s := Faulty.new(_net)
			s.fault = fault
			var bad: String = _campaign(s, 6000 + seed_value)
			if bad != "":
				caught += 1
				if first == "":
					first = bad
		print("[f060] wrong session '%s': caught in %d of 10 campaigns, first as: %s" % [fault, caught, first])
		assert_eq(caught, 10, "'%s' is caught every time" % fault)


func test_shrinking_and_restoring_the_test_radius_is_a_round_trip() -> void:
	var world: Array = []
	world.resize(_mini.cell_count())
	world.fill(1)
	var stages: Dictionary = {}
	var work := func(c: int) -> bool: return world[c] == 1
	var stage := func(id: Variant) -> String: return str(stages.get(id, "queued"))
	var s := SignalSession.new(_net)
	s.apply({"type": "bases", "bases": Reach.bases_at(_mini, _dirs, [0, 9], {0: 3, 9: 2})}, work, stage)
	s.apply({"type": "arrive", "dir": _dirs[0]}, work, stage)
	s.apply({"type": "earn", "level": 3}, work, stage)
	var full: PackedInt32Array = s.live_mask().cells()
	var edge: int = full[full.size() - 1]
	var got: Dictionary = s.apply({"type": "orders", "orders": [{"id": "a", "cell": edge}, {"id": "b", "cell": edge}, {"id": "c", "cell": full[0]}]}, work, stage)
	assert_eq(got["accepted"], ["a", "c"])
	assert_eq(got["rejected"], {"b": "taken"})
	var known: int = s.remembered.size()
	var sizes: Array[int] = []
	for m: float in [100.0, 40.0, 10.0, 0.0]:
		s.apply({"type": "test_radius", "m": m}, work, stage)
		sizes.append(s.live_mask().cell_total())
		assert_eq(s.earned_level, 3, "the earned level is untouched at %d m" % m)
		assert_eq(s.remembered.size(), known, "nothing known is lost at %d m" % m)
		assert_eq(s.orders.size(), 2, "both orders are kept at %d m" % m)
	assert_true(sizes[0] > sizes[1] and sizes[1] > sizes[2] and sizes[2] >= sizes[3], "the live mask shrinks: %s" % str(sizes))
	assert_gt(sizes[3], 0, "at 0 m each source still sees the hex it stands on")
	# While shrunk: the far order finishes unseen, a hidden hex is cleaned, an order there is refused.
	stages["a"] = "done"
	world[edge] = 0
	var hidden: int = _mini.cell_at(-_dirs[0])
	var refused: Dictionary = s.apply({"type": "orders", "orders": [{"id": "d", "cell": hidden}, {"id": "e", "cell": edge}]}, work, stage)
	assert_eq(refused["rejected"], {"d": "no_signal", "e": "no_signal"}, "one answer for never seen and for seen before")
	assert_eq(s.orders["a"]["stage"], "queued", "out of contact: the last thing seen stands")
	assert_false(s.orders["a"]["contact"])
	assert_true(s.remembered[edge], "and the hex shows what was last seen there")
	assert_false(s.remembered.has(hidden))
	s.apply({"type": "test_radius", "m": -1.0}, work, stage)
	assert_eq(s.live_mask().cells(), full, "restored: exactly the mask from before")
	assert_eq(s.orders["a"]["stage"], "done", "and the finished order is seen at once")
	assert_false(s.remembered[edge], "with the hex as it is now")
	assert_eq(s.remembered.size(), known)


func test_a_trip_and_a_reconnection_keep_orders_given_together() -> void:
	var world: Array = []
	world.resize(_mini.cell_count())
	world.fill(1)
	var stages: Dictionary = {}
	var work := func(c: int) -> bool: return world[c] == 1
	var stage := func(id: Variant) -> String: return str(stages.get(id, "queued"))
	var s := SignalSession.new(_net)
	s.apply({"type": "bases", "bases": Reach.bases_at(_mini, _dirs, [0], {0: 1})}, work, stage)
	s.apply({"type": "arrive", "dir": _dirs[4]}, work, stage)  # out at Stack Works, not restored
	var here: PackedInt32Array = _net.lumi_mask(_dirs[4], 0).cells()  # the hexes round Lumi
	var home_cell: int = _mini.cell_at(_dirs[0])
	var batch: Array = [{"id": "far1", "cell": here[0]}, {"id": "far2", "cell": here[1]}, {"id": "home", "cell": home_cell}]
	var given: Dictionary = s.apply({"type": "orders", "orders": batch}, work, stage)
	assert_eq(given["accepted"], ["far1", "far2", "home"], str(given["rejected"]))
	assert_eq(s.apply({"type": "move", "dir": _dirs[4]}, work, stage)["ok"], true)
	s.apply({"type": "depart"}, work, stage)
	assert_eq(s.conn, SignalSession.TRAVELLING)
	assert_false(s.live_mask().sees_dir(_dirs[4]), "Lumi's own signal went with him")
	assert_true(s.orders["home"]["contact"], "the home base still relays")
	assert_false(s.orders["far1"]["contact"])
	assert_eq(s.apply({"type": "move", "dir": _dirs[2]}, work, stage)["reason"], "travelling", "a move does not end a trip")
	assert_eq(s.apply({"type": "depart"}, work, stage)["reason"], "already_travelling")
	stages.merge({"far1": "done", "far2": "working", "home": "working"}, true)
	s.apply({"type": "tick"}, work, stage)
	assert_eq([s.orders["far1"]["stage"], s.orders["far2"]["stage"], s.orders["home"]["stage"]], ["queued", "queued", "working"], "only the order in contact moved on")
	s.apply({"type": "arrive", "dir": _dirs[2]}, work, stage)   # lands somewhere else
	assert_eq(s.orders.size(), 3)
	assert_eq(s.orders["far1"]["stage"], "queued", "still out of contact at the new place")
	s.apply({"type": "arrive", "dir": _dirs[4]}, work, stage)   # back where the orders were given
	assert_eq([s.orders["far1"]["stage"], s.orders["far2"]["stage"]], ["done", "working"], "reconnected: both caught up")
	assert_eq(s.apply({"type": "earn", "level": 0}, work, stage)["reason"], "not_higher")
	assert_eq(s.apply({"type": "warp"}, work, stage)["reason"], "unknown_event")


# --- A real new game -------------------------------------------------------------------------------

func test_a_real_hop_to_garden_row_with_the_games_own_bases_and_ground() -> void:
	var spec: Dictionary = GlobeSpec.of("verdance")
	var globe: OrbitPlanet = OrbitPlanet.new()
	globe.shore_v = JourneyGround.VERSION
	globe.bellford_v = BellfordRiver.VERSION
	add_child_autofree(globe)
	var sm: SiteManager = SiteManager.new()
	autofree(sm)
	globe.build(int(spec.get("seed", 4471)), spec, -1, {}, {}, PackedInt32Array(), func(p: OrbitPlanet) -> void:
		sm.setup(p, "verdance", p.sites))
	sm.set_process(false)
	var cells: SphereCells = globe.cells
	var work := func(c: int) -> bool: return cells.is_dirty(c)   # the game's own rule for work on a hex
	var stages: Dictionary = {}
	var stage := func(id: Variant) -> String: return str(stages.get(id, "queued"))
	var s := SignalSession.new(SignalNetwork.new(globe.grid))
	var home: Vector3 = globe.grid.centers[int(sm.sites[0]["cell"])]
	var garden: Vector3 = globe.grid.centers[int(sm.sites[9]["cell"])]
	s.apply({"type": "bases", "bases": SignalNetwork.bases_from_sites(sm)}, work, stage)
	s.apply({"type": "arrive", "dir": home}, work, stage)
	var target: int = -1
	for c: int in s.live_mask().cells():
		if cells.is_dirty(c) and globe.grid.great_circle_m(globe.grid.centers[c], home) > 80.0:
			target = c
			break
	assert_gt(target, -1, "a dirty hex in the home signal")
	assert_eq(s.apply({"type": "orders", "orders": [{"id": "first", "cell": target}]}, work, stage)["accepted"], ["first"])
	var known_home: int = s.remembered.size()
	s.apply({"type": "depart"}, work, stage)
	s.apply({"type": "arrive", "dir": garden}, work, stage)
	assert_true(s.orders["first"]["contact"], "the home base (150 m at level 1) still covers the order")
	SphereWork.write_cell(cells, null, target, 0.0)  # the crew finishes it while Lumi is away
	stages["first"] = "done"
	s.apply({"type": "test_radius", "m": 30.0}, work, stage)
	assert_false(s.orders["first"]["contact"], "a 30 m test radius cuts it off")
	assert_eq(s.orders["first"]["stage"], "queued")
	assert_true(s.remembered[target], "the hex still reads as last seen")
	assert_gte(s.remembered.size(), known_home, "and nothing known at home was dropped")
	sm.set_level(9, 2)
	sm.set_built(9)   # the wake, as HubPurpose does it
	s.apply({"type": "bases", "bases": SignalNetwork.bases_from_sites(sm)}, work, stage)
	s.apply({"type": "test_radius", "m": -1.0}, work, stage)
	assert_eq(s.orders["first"]["stage"], "done", "radius restored: the finished order shows")
	assert_false(s.remembered[target])
	assert_gt(s.live_mask().cell_total(), 2000, "Garden Row restored and linked: its 450 m joins the mask")
	print("[f060] real hop: %d hexes known, %d live after Garden Row is restored" % [s.remembered.size(), s.live_mask().cell_total()])
