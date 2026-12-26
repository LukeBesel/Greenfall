extends GutTest
## Outposts (automation/outposts.gd + outpost.gd): seeded placement on the frontier, the clean
## gate and costs for repair, upgrades, nearest-scale delivery, the recharge pad, refill points
## and persistence in GameState.world.

class FakeWorld:
	extends Node3D
	var field: HexField
	var depot: Depot
	var patch: Node3D
	var outposts: Outposts
	var interactables: Interactables

var _cur: Dictionary
var _world_state: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_world_state = GameState.world
	_stats = GameState.stats.duplicate(true)
	GameState.currencies = {}
	GameState.world = {}


func after_each() -> void:
	GameState.currencies = _cur
	GameState.world = _world_state
	GameState.stats = _stats


static func _types() -> Array:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	return types


static func _field(seed_v: int, wild: bool) -> HexField:
	var f := HexField.new(3, 10.0, seed_v, CityLayout.new(seed_v, 150.0, wild))
	f.generate(_types(), Vector2i(12, 18))
	return f


func _world(seed_v: int = 4471) -> FakeWorld:
	var w := FakeWorld.new()
	w.field = _field(seed_v, false)
	add_child_autofree(w)
	w.depot = Depot.new()
	w.depot.position = Vector3(0, 0, -1.8)
	w.add_child(w.depot)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	w.outposts = Outposts.new()
	w.outposts.world = w
	w.add_child(w.outposts)
	w.outposts.setup()
	return w


func _rich() -> void:
	for k: String in Currencies.IDS:  # [money]
		GameState.add_currency(k, BigNum.from_float(1.0e6))


func _clean_hex(w: FakeWorld, i: int) -> void:
	for pid: int in w.field.hex_pieces[int(w.outposts.spots[i]["hex"])]:
		w.field.remove_piece(pid)


func test_leaving_during_a_hub_switch_releases_only_its_own_work() -> void:
	# Continue at an outlying town starts these systems over several frames.
	# The player can leave before either placement pass has finished.
	var grid := SphereGrid.for_hex_size(3)
	for key: String in ["Outposts", "EasterEggs"]:
		for replace: bool in [false, true]:
			var w := FakeWorld.new()
			add_child(w)
			var field := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
			w.field = field
			var frame := HubFrame.new()
			w.add_child(frame)
			frame.set_process(false)
			frame.so = SliceOrbit.new()
			w.add_child(frame.so)
			frame.so.globe = OrbitPlanet.new()
			w.add_child(frame.so.globe)
			frame.so.globe.set_process(false)
			frame.so.globe.sites.append({"transform": Transform3D(Basis(), Vector3.UP * grid.radius_m)})
			frame.host(key, func(host: HubFrame, hub: int) -> Node:
				var n: Node = Outposts.new() if key == "Outposts" else EasterEggs.new()
				n.world = w
				n.hub_index = hub
				n.frame_cells = PackedInt32Array(range(grid.cell_count()))
				host.add_child(n)
				n.setup()
				return n)
			var busy := BuildBudget.busy
			frame._set_hub_spread(0)
			var active := BuildBudget.current
			active._slice_us = 1  # force a yield at the first placement check
			active.play_slice_us = 1
			await get_tree().process_frame
			var host := frame.node(key)
			assert_not_null(host)
			if key == "Outposts":
				assert_true((host as Outposts).building, "the outpost scan is still in progress")
			else:
				assert_eq(BuildBudget.busy, busy + 1, "the egg planner has an outstanding job")
			var next := BuildBudget.begin(get_tree()) if replace else null
			w.free()
			await get_tree().process_frame  # a static scan can resume after its owner has gone
			assert_eq(BuildBudget.current, next, "unloading %s preserves the next scene's budget" % key)
			assert_eq(BuildBudget.busy, busy, "the next loader can leave idle after unloading %s" % key)
			if BuildBudget.current:
				BuildBudget.end()


func test_plan_is_deterministic_and_on_the_frontier() -> void:
	for seed_v: int in [4471, 5480, 7498, 9000]:
		for wild: bool in [false, true]:
			var f: HexField = _field(seed_v, wild)
			var a: Array[Dictionary] = Outposts.plan(f)
			var b: Array[Dictionary] = Outposts.plan(f)
			assert_eq(str(a), str(b), "same field, same spots")
			assert_between(a.size(), 3, 4, "3-4 outposts per district (seed %d wild %s)" % [seed_v, wild])
			for s: Dictionary in a:
				var h: int = int(s["hex"])
				var p: Vector3 = s["pos"]
				assert_eq(f.hex_at(p), h, "spot lies in its hex")
				assert_eq(f.hex_hub[h], 0, "a junk hex, not the yard or a building block")
				assert_false(f.is_water(h), "not on a lake")
				assert_gte(Hex.distance(f.hex_axial[h], Vector2i.ZERO), f.radius - 1, "on the outer rings")
				var surf: int = f.layout.surface_at(p.x, p.z)
				assert_false(surf in [CityLayout.Surface.BUILDING, CityLayout.Surface.YARD, CityLayout.Surface.ROAD], "open ground, not blocking a road")
				for o: Dictionary in a:
					if o != s:
						assert_gt((o["pos"] as Vector3).distance_to(p), 10.0, "spread apart")


func test_repair_needs_a_clean_hex_and_materials() -> void:
	var w: FakeWorld = _world()
	var op: Outposts = w.outposts
	assert_eq(op.items.size(), op.spots.size())
	assert_eq(op.level_of(0), 0)
	assert_null(op.items[0].scale_depot, "a ruin has no scale")
	assert_string_starts_with(op.repair_block(0), "Clear the trash")
	assert_string_contains(op.prompt(0), "clear its hex")
	_clean_hex(w, 0)
	assert_eq(op.repair_block(0), "Not enough cubes or Parts.")
	assert_false(op.repair(0, false))
	_rich()
	var cubes0: float = GameState.get_currency("cubes").to_float()
	assert_string_contains(op.prompt(0), "Repair outpost")
	assert_true(op.repair(0, false))
	assert_eq(op.level_of(0), 1)
	assert_eq(int(GameState.world["outposts"]["levels"][0]), 1, "saved per district")
	assert_not_null(op.items[0].scale_depot, "a working scale")
	assert_true(op.items[0].working())
	assert_almost_eq(cubes0 - GameState.get_currency("cubes").to_float(), float(op.cfg["repair_cost"]["cubes"]), 0.5)
	assert_eq(int(GameState.stats.get("outposts_repaired", 0)), 1)
	assert_false(op.repair(0, false), "only once")
	# The second repair in a district costs more.
	assert_gt(float(op.repair_cost(1)["cubes"]), float(op.cfg["repair_cost"]["cubes"]))


## Lumi hopped into a notch between leaning walls and could not get out: he needs flat tops and
## straight sides on the wreck's big parts, and nothing tall leaning over them.
func test_nothing_tall_leans_on_the_wreck() -> void:
	var o := Outpost.new()
	add_child_autofree(o)
	o.setup(2, 0, null)
	var props: Node = o.get_node("Ruin/Props")
	var tall: int = 0
	for n: Node in props.get_children():
		var cs := n as CollisionShape3D
		if cs == null or not cs.shape is BoxShape3D:
			continue
		var half: Vector3 = (cs.shape as BoxShape3D).size * 0.5
		var b: Basis = cs.global_basis
		var top: float = cs.global_position.y + absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z
		if top < 1.3 or cs.global_position.y > 2.5 or half.x * half.z < 0.3:
			continue  # low enough to step off, the lamp's head, thin things
		if absf(b.y.dot(Vector3.UP)) > 0.99:
			tall += 1
		elif cs.global_position.y + half.y < 1.4:
			pass  # the roof sheet: a slope that starts on the hut and runs down to the ground
		else:
			fail_test("a tall part leans: %s %s" % [cs.global_position, half * 2.0])
	assert_eq(tall, 3, "the hut, its eave and the skip")


## Gantry Works' third outpost, 23 Dec 2026: Lumi hopped onto the edge of the fallen roof sheet, beside
## the leaning wall. He touched nothing, stood on a perch, and no way he walked moved him. That edge is
## under the hut's flat top now. (In the game: --orbit-hop=7 --hop-skip --spot-probe-foot
## --spot-probe=-429.9,865.7,-1574.4 --spot-probe-step=0.2 --spot-probe-drop=0.8.)
func test_no_ledge_beside_the_wreck_where_he_hung_at_gantry_works() -> void:
	var o := Outpost.new()
	add_child_autofree(o)
	o.setup(2, 0, null)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = o.get_world_3d().direct_space_state
	# Along the sheet's front edge, and the spot itself: straight down, the first thing met is the flat top.
	for at: Vector2 in [Vector2(2.75, 0.55), Vector2(2.95, 0.7), Vector2(3.0, 0.95), Vector2(3.4, 0.9), Vector2(3.9, 0.8), Vector2(4.3, 0.7)]:
		var top: Vector3 = o.to_global(Vector3(at.x, 4.0, at.y))
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 6.0))
		assert_false(hit.is_empty(), "solid at %s" % at)
		if not hit.is_empty():
			assert_gt((hit.normal as Vector3).y, 0.99, "flat at %s" % at)
			assert_almost_eq(o.to_local(hit.position).y, 1.9, 0.12, "the hut's own height at %s" % at)


func test_upgrades_bigger_skip_then_recharge_pad() -> void:
	var w: FakeWorld = _world()
	var op: Outposts = w.outposts
	_rich()
	assert_eq(op.upgrade_block(0), "Repair it first.")
	op.repair(0, false, true)
	var d: Depot = op.items[0].scale_depot
	var r1: float = d.pad_radius
	assert_eq(d.value_bonus, 0.0)
	assert_true(op.upgrade(0, false))
	assert_eq(op.level_of(0), 2)
	assert_gt(d.pad_radius, r1, "Big Skip: wider plate")
	assert_gt(d.value_bonus, 0.0, "Big Skip: better price")
	assert_almost_eq(d.sell_factor(), (1.0 + d.value_bonus) * Hub.trade_mult(), 0.001)  # [v6pace] far_hub.pace
	assert_true(op.upgrade(0, false))
	assert_eq(op.level_of(0), 3)
	assert_eq(op.upgrade_block(0), "Fully upgraded.")
	assert_false(op.upgrade(0, false))
	assert_eq(int(GameState.stats.get("outpost_pads", 0)), 1)


## E pressed again while the parts still drop in: the answer was English in every language.
func test_a_second_press_during_the_build_answers_in_the_players_language() -> void:
	var op: Outposts = _world().outposts
	_rich()
	op.repair(0, false, true)
	op.items[0].busy = true
	var before: String = TranslationServer.get_locale()
	TranslationServer.set_locale("de")
	var said: String = op.upgrade_block(0)
	var want: String = TranslationServer.translate("Building.")
	TranslationServer.set_locale(before)
	assert_eq(said, want)
	assert_ne(said, "Building.", "German has its own word")


func test_upgrade_prompt_keeps_the_price_bale_rate_and_action_at_720p() -> void:
	var w := _world()
	var posts := w.outposts
	var prompt := WorldPrompt.make(HudReadable.PX_TITLE)
	prompt.theme = HudReadable.theme()
	add_child_autofree(prompt)
	prompt.set_process(false)
	prompt.max_w = 1280.0 - 2.0 * HudReadable.SAFE
	var locale := TranslationServer.get_locale()
	var pad := Settings.last_input_pad
	var widest := 0.0
	for code: String in Settings.SYSTEM_LOCALES:
		TranslationServer.set_locale(code)
		CJKFallback.apply(code)
		for level: int in [1, 2]:
			posts._set_level(0, level)
			var cost := posts.upgrade_cost(0)
			for funded: bool in [false, true]:
				GameState.currencies = {}
				if funded:
					for k: String in cost:
						GameState.currencies[k] = BigNum.from_float(float(cost[k]))
				var bill := {}
				var line := w.interactables.prompt(posts.items[0].anchor.global_position, bill)
				assert_eq(bill, cost)
				assert_eq(line, posts.prompt(0))
				var shown := WorldPrompt.parse(line, bill)
				assert_has(shown.parts, ["price", "cubes", Currencies.exact_text(cost.cubes)], code)
				assert_has(shown.parts, ["price", "parts", Currencies.exact_text(cost.parts)], code)
				assert_eq(shown.parts[0], ["glyph", "interact"], code)
				assert_eq(shown.dim, not funded, code)
				assert_string_contains(line, Outposts.cost_text(cost))
				assert_string_contains(line, tr("Bales +%d%%") % 15)
				if level == 2:
					assert_string_contains(line, "→ +20%")
				for device: bool in [false, true]:
					Settings.last_input_pad = device
					var layout := prompt.measure(line, bill)
					widest = maxf(widest, float(layout.w))
					assert_eq(layout.lines, 1, line)
					assert_lte(float(layout.w), prompt.max_w, code)
	TranslationServer.set_locale(locale)
	CJKFallback.apply(locale)
	Settings.last_input_pad = pad
	print("[outpost] widest 720p prompt %.1f / %.1f" % [widest, prompt.max_w])


func test_field_price_keeps_exact_pairs_and_leaves_the_original_action_readable() -> void:
	var prompt := WorldPrompt.make(HudReadable.PX_TITLE)
	add_child_autofree(prompt)
	prompt.set_process(false)
	prompt.max_w = WorldPrompt.MIN_COLUMN
	var cost := {"cubes": 12345, "parts": 25}
	var line := tr("E   Build the rocket here  (%s)") % Currencies.cost_text(cost)
	prompt.text = line
	prompt.bill = cost
	prompt._process(0.3)
	assert_eq(prompt.text, line)
	assert_string_contains(prompt.accessibility_name, Currencies.cost_text(cost, 1.0, true))
	assert_gt(prompt.line_count(), 1)
	assert_lte(prompt.content_width(), prompt.max_w)
	var prices := []
	for row: Array in prompt._lay.lines:
		for item: Array in row:
			if item[0] == "price":
				prices.append(item[1])
	assert_eq(prices, [["price", "cubes", Currencies.exact_text(12345)], ["price", "parts", "25"]])
	cost.clear()
	prompt._process(0.3)
	assert_true(prompt.accessibility_name.is_empty())
	assert_eq(prompt.shown.parts, WorldPrompt.parse(line).parts, "moving away removes the purchase even with unchanged text")
	var bridge := {"parts": 25}
	var repair := tr("E   Repair the Wend Bridge  (%s)") % Currencies.cost_text(bridge)
	assert_eq(WorldPrompt.parse(repair, bridge).parts[-1], ["price", "parts", "25"])
	assert_eq(WorldPrompt.parse("E   25 / 60", bridge), WorldPrompt.parse("E   25 / 60"))


func test_signal_tower_field_price_matches_each_upgrade_on_pad_and_rebound_keyboard() -> void:
	var flags := GameState.flags
	var profile := CradleMode.profile
	var pad := Settings.last_input_pad
	var bindings := InputMap.action_get_events("interact")
	GameState.flags = {"signal_tower": 1}
	CradleMode.profile = {}
	InputMap.action_erase_events("interact")
	InputMap.action_add_event("interact", Settings._key(KEY_F))
	InputMap.action_add_event("interact", Settings._joy(JOY_BUTTON_A))
	var yard := FakeWorld.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	var tower := SignalTower.new()
	tower.world = yard
	yard.add_child(tower)
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(hud)
	var bill := {}
	for tier: int in range(1, SignalTower.max_tier()):
		var cost: Dictionary = SignalTower.cfg().tiers[tier].cost
		for device: bool in [true, false]:
			Settings.last_input_pad = device
			var line := hud._prompt_text(yard.interactables.prompt(tower.global_position, bill))
			assert_string_starts_with(line, Settings.glyph("interact") + "  ")
			assert_eq(bill, cost)
			var shown := WorldPrompt.parse(line, bill)
			assert_has(shown.parts, ["glyph", "interact"])
			for id: String in Currencies.IDS:
				assert_has(shown.parts, ["price", id, Currencies.exact_text(cost[id])])
		for id: String in Currencies.IDS:
			GameState.currencies[id] = BigNum.from_float(cost[id])
		assert_true(yard.interactables.try_use(tower.global_position))
		assert_eq(SignalTower.tier(), tier + 1)
		for id: String in Currencies.IDS:
			assert_true(GameState.get_currency(id).is_zero())
	assert_eq(yard.interactables.prompt(tower.global_position, bill), "")
	assert_true(bill.is_empty(), "the last upgrade retires both prices")
	InputMap.action_erase_events("interact")
	for event: InputEvent in bindings:
		InputMap.action_add_event("interact", event)
	Settings.last_input_pad = pad
	CradleMode.profile = profile
	GameState.flags = flags


func test_haulers_deliver_to_the_nearest_working_scale() -> void:
	var w: FakeWorld = _world()
	var op: Outposts = w.outposts
	var far: Vector3 = op.items[0].global_position + Vector3(0.5, 0, 0.5)
	assert_eq(Outposts.nearest_depot(w, far), w.depot, "ruins don't take bales")
	assert_eq(Outposts.idle_spot(w, far, 0), Vector3.INF, "no outpost to park at")
	op.repair(0, false, true)
	assert_eq(Outposts.nearest_depot(w, far), op.items[0].scale_depot, "outpost is closer")
	assert_eq(Outposts.nearest_depot(w, Vector3(0, 0, 1)), w.depot, "the base is closer")
	assert_true(Outposts.on_pad(w, op.items[0].pad_world()))
	assert_false(Outposts.on_pad(w, Vector3.ZERO))
	assert_ne(Outposts.idle_spot(w, far, 0), Vector3.INF, "idle robots park at the outpost")
	var pts: Array[Dictionary] = op.refill_points()
	assert_eq(pts.size(), 1, "the drum is a Drip refill point")
	assert_eq(pts[0]["kind"], "outpost")


func test_recharge_pad_speeds_up_robots() -> void:
	var w: FakeWorld = _world()
	var op: Outposts = w.outposts
	var bot := Node3D.new()
	w.add_child(bot)
	op.repair(0, false, true)
	bot.global_position = op.items[0].charger_world()
	assert_eq(Outposts.charge_mult(bot, w, 0.1), 1.0, "level 1: no pad")
	op.upgrade(0, false, true)
	op.upgrade(0, false, true)
	assert_gt(Outposts.charge_mult(bot, w, 0.1), 1.0, "on the pad: charged")
	bot.global_position = Vector3(0, 0, 0)
	assert_gt(Outposts.charge_mult(bot, w, 1.0), 1.0, "the charge lasts a while")
	bot.set_meta("charge_t", 0.0)
	assert_eq(Outposts.charge_mult(bot, w, 0.1), 1.0, "spent")


## The pad's promise held only for the flat game's robots: the crews on the globe never asked it.
func test_a_charged_crew_robot_drives_faster() -> void:
	var way: Array[float] = []
	for charge: float in [1.0, 1.4]:
		var b := SphereBot.new()
		b.surface = SphereSurface.new()
		b.surface.radius = 500.0
		b.avoid_static = false
		add_child_autofree(b)
		b.set_physics_process(false)
		b.dir = Vector3.UP
		b.heading = Vector3.FORWARD
		b.speed = 3.0
		b.charge = charge
		b.goal = Vector3(0, 1, -0.2).normalized()
		for i: int in 120:
			b.step(1.0 / 60.0)
		way.append(b.dir.angle_to(Vector3.UP) * 500.0)
	assert_almost_eq(way[1] / way[0], 1.4, 0.05)


func test_levels_persist_into_a_new_district_load() -> void:
	var w: FakeWorld = _world()
	w.outposts.repair(1, false, true)
	w.outposts.upgrade(1, false, true)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.world))  # ints come back as floats
	GameState.world = saved
	var w2: FakeWorld = _world()
	assert_eq(w2.outposts.level_of(1), 2)
	assert_eq(w2.outposts.items[1].level, 2)
	assert_not_null(w2.outposts.items[1].scale_depot)
	assert_eq(w2.outposts.items[0].level, 0)
	assert_string_contains(w2.outposts.hex_note(int(w2.outposts.spots[1]["hex"])), "BIG SKIP")


func test_outpost_achievements_and_wren_lines_exist() -> void:
	var ach: Dictionary = Economy.read_json("res://data/achievements.json")
	var ids: Array = []
	for a: Dictionary in ach["achievements"]:
		ids.append(a["id"])
	assert_has(ids, "outpost_1")
	var lines: Dictionary = Economy.read_json("res://data/wren_lines.json")
	assert_true(lines.has("outpost_repaired"))
	assert_eq((lines["outpost_repaired"] as Array).size(), 3, "one pool per WREN stage")


## The hut and the tipped skip are 2 m wide: the camera looked past them as past a post, with Lumi hidden.
func test_the_camera_comes_in_front_of_the_wreck() -> void:
	var o := Outpost.new()
	add_child_autofree(o)
	o.setup(2, 0, null)
	var panels := o.get_node("Ruin").find_children("*", "CollisionShape3D", true, false).filter(func(n: Node) -> bool: return n.is_in_group(&"shelter_panel"))
	assert_eq(panels.size(), 3, "the hut, its fallen roof and the skip")
	for y: float in [0.3, 0.9, 1.5]:
		assert_true(panels.any(func(n: CollisionShape3D) -> bool:
			var half := (n.shape as BoxShape3D).size * 0.5
			return AABB(-half, half * 2.0).has_point(n.global_transform.affine_inverse() * (o.global_transform * (Outpost.KIOSK + Vector3(0, y, 0))))), "%.1f m up in the hut" % y)


## The tipped skip's boxes stood over its floor, 0.6 m off: he walked half into it, and with his back
## to it the camera stopped inside.
func test_the_tipped_skip_is_solid_where_it_lies() -> void:
	var o := Outpost.new()
	add_child_autofree(o)
	o.setup(2, 0, null)
	var sk: Vector3 = Outpost._skip_size(1)
	var lies := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-84), deg_to_rad(14), 0)), Outpost._skip_pos(1) + Vector3(-0.2, sk.z * 0.5, -0.2))
	var boxes := o.find_children("*", "CollisionShape3D", true, false).filter(func(n: CollisionShape3D) -> bool: return n.shape is BoxShape3D)
	for solid: bool in [true, false]:
		var mine := boxes.filter(func(n: CollisionShape3D) -> bool: return (n.get_parent() is CollisionObject3D) == solid)
		for h: float in [0.12, 0.5, 0.88]:
			var at: Vector3 = o.global_transform * (lies * Vector3(0, sk.y * h, 0))
			assert_true(mine.any(func(n: CollisionShape3D) -> bool:
				var half := (n.shape as BoxShape3D).size * 0.5
				return AABB(-half, half * 2.0).has_point(n.global_transform.affine_inverse() * at)), "%s, %.2f of the way in" % ["solid" if solid else "seen by the camera", h])
