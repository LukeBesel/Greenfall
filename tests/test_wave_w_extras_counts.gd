extends GutTest
## Counts that could never fill: the Codex, the Collection and the Museum listed animals and wrecks
## from the old flat districts that no planet places, so they stayed at "23 / 26" for ever and the
## Museum could not be completed. What is listed is checked here against the planets' own data.

var _kept: Array
var _dev: Dictionary


func before_each() -> void:
	_kept = [GameState.flags, GameState.stats, GameState.orbit]
	_dev = DevHooks.args.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	DevHooks.args.erase("close-planets")
	DevHooks.args["open-planets"] = true
	PlanetLook.reload()


func after_each() -> void:
	GameState.flags = _kept[0]
	GameState.stats = _kept[1]
	GameState.orbit = _kept[2]
	DevHooks.args.clear()
	DevHooks.args.merge(_dev)


func _planet_ids() -> Array:
	return Homeward.planets().map(func(p: Dictionary) -> String: return str(p["id"]))


## Animals with a planet to live on: the region tags Fauna.setup gives each planet's bases.
func _living() -> Array[String]:
	var out: Array[String] = []
	for planet: String in _planet_ids():
		var regs: Array = FaunaRules.regions(str(PlanetLook.junk(planet).get("biome", "")))
		regs.append("coast")
		for d: Dictionary in FaunaRules.defs():
			if FaunaRules.in_region(d, regs) and not str(d["id"]) in out:
				out.append(str(d["id"]))
	out.sort()
	return out


## Wreck models some planet rolls (OrbitPlanet._planet_junk).
func _placed_wrecks() -> Array[String]:
	var out: Array[String] = []
	for planet: String in _planet_ids():
		var own: Dictionary = PlanetLook.register_junk(planet)
		for d: Dictionary in own.get("landmarks", Economy.landmarks):
			if not str(d["id"]) in out:
				out.append(str(d["id"]))
	out.sort()
	return out


func _listed(cat: String) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in Codex.shown():
		if str(e["cat"]) == cat:
			out.append(str(e["id"]))
	out.sort()
	return out


func test_the_codex_lists_the_animals_that_live_on_a_planet() -> void:
	assert_eq(_listed("animals"), _living())
	assert_eq(Codex.total("animals"), _living().size())


func test_the_codex_lists_the_wrecks_that_lie_on_a_planet() -> void:
	assert_eq(_listed("landmarks"), _placed_wrecks())
	assert_eq(Codex.total("landmarks"), _placed_wrecks().size())


func test_the_trinket_case_of_the_museum_can_be_filled() -> void:
	var living := _living()
	for t: Dictionary in Collection.defs():
		var id: String = str(t["id"])
		if not id.begins_with("pic_") or id.trim_prefix("pic_") in living:
			assert_true(Collection.grant(id, true), id)
	assert_eq(Collection.count(), Collection.total(), "everything there is to find")
	assert_true(Museum.is_full(Museum.exhibit("trinkets")))
	assert_eq(Museum.case_slots("trinkets", MuseumHall.WIDTH, 20.0).size(), Collection.total(), "no empty place left over")


func test_a_save_that_holds_an_old_find_keeps_its_page() -> void:
	var animals: int = Codex.total("animals")
	var trinkets: int = Collection.total()
	assert_true(Codex.unlock("animals:turtle"))
	assert_true(Collection.grant("pic_turtle", true))
	assert_true("turtle" in _listed("animals"))
	assert_eq(Codex.count("animals"), 1)
	assert_gte(Codex.total("animals"), animals)
	assert_eq(Collection.count(), 1)
	assert_gte(Collection.total(), trinkets)
