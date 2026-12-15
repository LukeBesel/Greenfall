extends GutTest
## [F086] The Parts sinks around the Fabricator, the bridge and the first rocket, and the proof
## that a player who has spent everything can still win the next step back.
## F086_REPORT=1 prints the tables for docs/fable/F086.md.

const Sinks := preload("res://systems/fable/f086/parts_sinks.gd")
## Buried Parts per land hex, measured over 12 seeds in tests/test_fable_087.gd (8.67).
const BURIED_PER_HEX: float = 8.67

var west: int
var east: int
var land: int
var _old: Array


func before_all() -> void:
	# The real Verdance and the real Bellford banks (as tests/test_bellford_crew.gd builds them).
	var globe := OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(4471, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, p.hubs[0], sea, 5)
	var geo := BellfordRiver.carve(p, p.hubs[0], sea, Array(p.hubs.slice(1)))
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.cells.state = p.state.duplicate()
	var town := Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = geo
	town._split_banks()
	for c: int in globe.grid.cell_count():
		land += 1 if p.state[c] == 0 else 0
	for c: int in town.west_cells:
		west += 1 if p.state[c] == 0 else 0
	for c: int in town.east_cells:
		east += 1 if p.state[c] == 0 else 0
	town.so.free()
	town.free()
	globe.free()


func before_each() -> void:
	_old = [GameState.stats, GameState.flags]
	GameState.stats = {}
	GameState.flags = {}


func after_each() -> void:
	GameState.stats = _old[0]
	GameState.flags = _old[1]


func test_the_tables_are_read() -> void:
	var chain := Sinks.chain()
	assert_eq(chain.size(), 6)
	for row: Dictionary in chain:
		assert_gt(float(row["parts"]), 0.0, row["id"])
	assert_gt(Sinks.optional().size(), 30)
	assert_gt(west, 1000)
	assert_gt(land, 100000)
	assert_eq(HexSalvage.per_hex(), 1.0, "a hex cleaned for the first time pays 1 Part before any far base wakes")


func test_the_west_bank_alone_always_pays_for_the_bridge() -> void:
	# The only place a player could run dry: before the bridge the west bank is all there is.
	var bridge := float(Sinks.chain()[0]["parts"])
	var everything := Sinks.total(Sinks.optional()) + Sinks.total(Sinks.chain()) - bridge
	var salvage := float(west) * HexSalvage.per_hex() + 40.0  # the bank's hexes and the Bot Bay kit
	var buried := float(west) * BURIED_PER_HEX
	assert_gt(salvage, bridge * 10.0, "a player who never digs has the bridge many times over")
	assert_gt(salvage + buried, everything + bridge,
		"even buying every other Parts price in Verdance's tables first, the bank's ground still holds the bridge")
	if OS.get_environment("F086_REPORT") != "":
		print("F086 | west bank %d junk hexes | salvage and kit %.0f | buried about %.0f | bridge %.0f | every other Verdance price %.0f | spare if all of it is bought first: %.0f with digging, %.0f without" % [
			west, salvage, buried, bridge, everything, salvage + buried - everything - bridge, salvage - everything - bridge])


func test_after_the_bridge_every_step_is_a_few_hundred_hexes_from_an_empty_pocket() -> void:
	var gate_hexes := int(float(land) * 0.15)  # the next planet opens at 15% clean
	var left := land - gate_hexes
	for row: Dictionary in Sinks.chain():
		var crew := Sinks.hexes_to_recover(float(row["parts"]))
		var dig := Sinks.hexes_to_recover(float(row["parts"]), BURIED_PER_HEX)
		assert_lt(crew, 400, "%s: under 400 hexes by salvage alone" % row["id"])
		assert_lt(dig, 40, "%s: under 40 hexes for a player who digs" % row["id"])
		assert_gt(left, crew * 100, "and the planet has hundreds of times that left even at the 15% gate")
		if OS.get_environment("F086_REPORT") != "":
			print("F086 | %s | %.0f Parts | from empty: %d hexes by salvage, about %d digging" % [row["id"], row["parts"], crew, dig])
	if OS.get_environment("F086_REPORT") != "":
		var rows := Sinks.optional()
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["parts"]) > float(b["parts"]))
		print("F086 | land junk hexes %d, east bank %d | optional prices %d rows, %.0f Parts | chain %.0f Parts" % [land, east, rows.size(), Sinks.total(rows), Sinks.total(Sinks.chain())])
		for r: Dictionary in rows:
			print("F086 | optional | %s | %.0f" % [r["where"], r["parts"]])


func test_the_fabricator_never_spends_the_next_steps_parts() -> void:
	# The one automatic sink: its line keeps a reserve and only spends what is above it.
	var keep: Dictionary = BotFabricator.reserve_for(null, "verdance")
	var chain := Sinks.chain()
	assert_gte(float(keep.get("parts", 0.0)), float(chain[4]["parts"]), "the reserve covers the first rocket")
	assert_gte(float(keep.get("parts", 0.0)), float(chain[5]["parts"]), "and the Mk II")
	assert_gte(float(keep.get("parts", 0.0)), float(chain[2]["parts"]), "and its own first speed upgrade")
