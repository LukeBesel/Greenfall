extends GutTest
## The bot chooses a job, drives Patch's input and pays through the real
## Bellford interaction. No report file or running playtest scene is needed.

class Yard extends Node3D:
	var patch: Patch
	var orbit: SliceOrbit
	var interactables: Interactables
	var objectives: Objectives
	var field := HexField.new()
	var first_seed: FirstSeed
	var fleet: Fleet
	var garden: Garden
	var shards: ShardSystem
	var launching := false

	func try_interact(p: Patch) -> void:
		orbit.try_interact(p)

	func interact_prompt(p: Patch) -> String:
		return orbit.interact_prompt(p)


class Card extends Objectives:
	var offered: Dictionary

	func current() -> Dictionary:
		return offered


class Bank extends Bellford:
	# A bend in the dry route. Going straight at the controls misses it.
	func _bank_target(pos: Vector3, goal: Vector3, allow_detour := false) -> Vector3:
		if allow_detour and pos.distance_to(goal) > 30.0:
			return goal + Vector3.LEFT * 27.0
		return goal


class Bridge extends BellfordBridge:
	func set_fixed(on: bool, _animate: bool) -> void:
		fixed = on  # no mesh


func test_gather_then_follow_the_bank_and_pay_at_the_controls() -> void:
	var previous := Bellford.inst
	var flags := GameState.flags
	var stats := GameState.stats
	var wallet := GameState.currencies
	var planet := PlanetCfg.current
	var radius := JunkCube.planet_radius
	var args := DevHooks.args
	DevHooks.args = {}
	PlanetCfg.current = "verdance"
	JunkCube.planet_radius = 500.0
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = wallet.duplicate()
	GameState.currencies.parts = BigNum.from_float(24.0)

	var yard := Yard.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.w = yard
	yard.orbit.globe = autofree(OrbitPlanet.new())
	yard.orbit.globe.shore_v = 5
	yard.orbit.globe.cells = SphereCells.new(2)
	yard.orbit.globe.cells.set_junk(0, 0.0)
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = yard.orbit
	sites.sm = autofree(SiteManager.new())
	sites.hop = autofree(HubHop.new())
	yard.orbit.sites = sites
	var town: Bank = autofree(Bank.new())
	Bellford.inst = town
	town.so = yard.orbit
	town.west_cells = PackedInt32Array([0])
	town.east_cells = PackedInt32Array([1])
	town._measure()
	town.bridge = autofree(Bridge.new())
	var anchor := Node3D.new()
	yard.add_child(anchor)
	anchor.position = Vector3(27, 500, -17)
	town.bridge.repair_anchor = anchor
	town._register()
	var card: Card = autofree(Card.new())
	card.offered = town.crossing_task()
	yard.objectives = card
	assert_eq(card.offered.get("id"), "wend_repair")
	assert_eq(int(town.cost().parts), 25)

	var bot := AutoplayBot.new(yard)
	yard.tree_exiting.disconnect(bot.write_report)
	await get_tree().process_frame  # let the deferred PauseWatch join the yard
	var p := Patch.new()
	yard.patch = p
	p.world = yard
	p.input = bot
	yard.add_child(p)
	p.set_physics_process(false)
	p.position = Vector3.UP * JunkCube.planet_radius
	yard.field.hex_clean = PackedByteArray([0])
	yard.field.hex_pieces.append(PackedInt32Array([0]))
	yard.field.piece_alive = PackedByteArray([1])
	yard.field.piece_size = PackedByteArray([Pace.SIZE_SMALL])
	yard.field.piece_hex = PackedInt32Array([0])
	yard.field.piece_pos.append(p.position + Vector3.LEFT * 0.5)
	bot._focus_hex = 0
	bot._bench_trip = true
	bot.update(0.02)
	assert_eq(bot._task, "clean")
	assert_true(bot.scoop_held(), "24 Parts: keep gathering")
	assert_false(bot.interact_pressed())

	GameState.currencies.parts = BigNum.from_float(25.0)
	yard.launching = true
	bot._manage(p)
	bot.update(0.02)
	assert_eq(bot.get_world_move(0.0), Vector3.ZERO, "never walk during a launch")
	yard.launching = false
	bot.update(0.02)
	assert_false(bot.scoop_held())
	assert_eq(bot.get_world_move(0.0), Vector3.FORWARD, "follow the bend")
	assert_false(bot.interact_pressed())
	p.position += Vector3.FORWARD * 17.0
	bot.update(0.02)
	assert_eq(bot.get_world_move(0.0), Vector3.RIGHT, "turn towards the controls")
	assert_false(bot.interact_pressed(), "a waypoint cannot pay")
	p.position = anchor.position + Vector3.LEFT * 1.7
	bot.update(0.02)
	assert_false(bot.interact_pressed(), "still on the rim")
	assert_eq(GameState.get_currency("parts").to_float(), 25.0)

	var other := Node3D.new()
	yard.add_child(other)
	other.position = anchor.position + Vector3.LEFT * 0.8
	yard.interactables.register(other, 1.0, "Other", func() -> void: pass)
	p.position = other.position
	bot.update(0.02)
	assert_false(bot.interact_pressed(), "a closer prompt owns this press")
	yard.interactables.unregister(other)

	p.position = anchor.position
	var bale := JunkCube.create(BigNum.from_float(20.0), {})
	yard.add_child(bale)
	bale.position = p.position
	p.pick_up(bale)
	p._cubing = 0.1
	bot.update(0.02)
	assert_false(bot.interact_pressed(), "let the ram finish first")
	p._cubing = 0.0
	bot.update(0.02)
	assert_eq(bot.get_world_move(0.0), Vector3.ZERO)
	assert_false(Bellford.bridge_fixed(), "only Patch may spend the Parts")
	p._handle_interact()
	assert_true(Bellford.bridge_fixed())
	assert_true(p.carried.has(bale))
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)
	assert_eq(town.crossing_task().get("id"), "wend_east")
	assert_false(bot.interact_pressed(), "Patch consumed the press")
	GameState.currencies.parts = BigNum.from_float(25.0)
	bot._cooldown = 0.0
	assert_false(bot._arc(p), "release even a stale repair card after payment")
	assert_false(bot.interact_pressed())
	assert_eq(GameState.stats.get("bellford_bridge"), 1.0)

	Bellford.inst = previous
	GameState.flags = flags
	GameState.stats = stats
	GameState.currencies = wallet
	PlanetCfg.current = planet
	JunkCube.planet_radius = radius
	DevHooks.args = args
