extends GutTest
## C318 (Claude 2, release evidence audit): mutation-sensitive companion to O091.
##
## Finding: tests/test_opus_091.gd (opus/O091-6762a034) re-implements the egg draw in the test
## (_planet_eggs: district_eggs + frontier_eggs) instead of calling story/eggs.gd globe_eggs, so its
## "real seeds place weatherman" assert fails on 6762a034 AND with O091's diff applied: it cannot
## tell the fix from its absence. This test drives the production entry, EasterEggs.globe_eggs,
## on an unparented EasterEggs node for every hub of every campaign planet at the planets' own
## GlobeSpec seeds. Fixture/production-function evidence, not play.
##
## Expected: FAIL on 6762a034 (weatherman never placed, O091), PASS with O091's diff
## (tools/claude2/c316/c318_o091.diff = docs/opus/O091.md block 1).

const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]


func _placed_at_real_seeds() -> Dictionary:
	var data: Dictionary = Economy.read_json("res://data/eggs.json")
	var node := EasterEggs.new()
	for e: Dictionary in data.get("eggs", []):
		node.order.append(str(e["id"]))
		node.defs[str(e["id"])] = e
	var out: Dictionary = {}
	for planet: String in PLANETS:
		var s: int = int(GlobeSpec.of(planet).get("seed", 4471))
		for hub: int in SphereWork.hub_count(planet):
			node.hub_index = hub
			for id: String in node.globe_eggs(data, planet, s):
				out[id] = true
	node.free()
	return {"placed": out, "defs": _defs(data)}


func _defs(data: Dictionary) -> Dictionary:
	var d: Dictionary = {}
	for e: Dictionary in data.get("eggs", []):
		d[str(e["id"])] = e
	return d


func test_globe_eggs_places_every_campaign_egg_at_the_shipped_seeds() -> void:
	var r := _placed_at_real_seeds()
	var placed: Dictionary = r["placed"]
	var missing: Array[String] = []
	for id: String in r["defs"]:
		if str(r["defs"][id].get("where", "")) != "new_world" and not placed.has(id):
			missing.append(id)
	gut.p("[c318] globe_eggs at shipped seeds: %d placed, missing %s" % [placed.size(), str(missing)])
	assert_eq(missing.size(), 0, "every campaign curiosity has a spot (missing: %s)" % str(missing))


func test_orphan_deal_is_append_only() -> void:
	# Counterexample aimed at the fix: every egg the seeded draw already places keeps its slot (the
	# seeded draw is a prefix of globe_eggs on every hub). Eggs repeat across hubs by design.
	var data: Dictionary = Economy.read_json("res://data/eggs.json")
	var node := EasterEggs.new()
	for e: Dictionary in data.get("eggs", []):
		node.order.append(str(e["id"]))
		node.defs[str(e["id"])] = e
	var hubs := 0
	for planet: String in PLANETS:
		var s: int = int(GlobeSpec.of(planet).get("seed", 4471))
		for hub: int in SphereWork.hub_count(planet):
			node.hub_index = hub
			var seeded := EasterEggs.district_eggs(node.order, node.defs, hub, s + hub * 977, int(data.get("per_district", 9)),
				hub != 0, "", int(data.get("wild_per_district", 4)))
			seeded.append_array(EggPropsLate.frontier_eggs(node.order, node.defs, EggPropsLate.globe_frontier(planet, hub)))
			var got := node.globe_eggs(data, planet, s)
			assert_eq(got.slice(0, seeded.size()), seeded, "%s hub %d keeps its seeded eggs in order" % [planet, hub])
			hubs += 1
	node.free()
	gut.p("[c318] append-only checked on %d hubs" % hubs)
