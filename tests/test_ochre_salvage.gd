extends "res://tests/support/field_salvage.gd"
## The globe can be visited before or after a flat pit session. Both must
## keep the same roll order and item volumes.
const PIECES := [
	"ochre_ore_skip", "ochre_haul_reel", "ochre_tricone",
	"ochre_pit_helmet", "ochre_broken_axle", "ochre_digging_point",
	"ochre_sample_sack", "ochre_radiator", "ochre_cab_light",
]


func test_pit_and_globe_resolve_their_own_meshes_after_each_visit() -> void:
	var pit: Dictionary = Economy.read_json(OchreEnv.DIR + "junk_biome.json")
	var config: Dictionary = PlanetEnvs.entry("ochre")
	var biome := str(config.get("junk_biome", "ochre_pit"))
	check_field_mix("ochre", pit, PIECES)
	OchreEnv.prepare(config)
	assert_eq_deep(Economy.biome_set(biome), pit)
	check_field_mix("ochre", pit, PIECES)
	var mix: Dictionary = Economy.biome_set(biome)
	assert_eq(mix["models"]["paper"][2]["id"], "ochre_sample_sack")
	assert_eq(mix["models"]["plastic"][2]["id"], "ochre_pit_helmet")
	assert_eq(mix["models"]["paper"][0]["lie"], 0.0, "the drum stands on its flanges")
	assert_eq(mix["models"]["metal"][1]["lie"], 0.0, "the axle is already on its side")
	assert_eq(mix["models"]["glass"][1]["id"], "jug_01", "size-capped pickup remains")


func test_ochre_uses_grounded_reductions_with_the_deck_shader() -> void:
	check_field_meshes("ochre", PIECES)


## The set was in the planet's folder for weeks and never seen on the globe: the look named the shared dunes.
func test_the_globe_lays_the_pit_pieces_and_keeps_the_name_of_its_ground() -> void:
	assert_eq(PlanetLook.register_junk("ochre")["name"], "Ochre Pit")
	assert_eq(PlanetLook.junk("ochre")["biome"], "dust_dunes", "animals, wrecks and goals go by this name")
