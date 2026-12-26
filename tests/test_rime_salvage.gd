extends "res://tests/support/field_salvage.gd"
## A globe visit must never leak the ice-road mesh IDs into the flat field.
const PIECES := [
	"rime_fuel_sledge", "rime_camp_stove", "rime_broken_skis",
	"rime_snow_chains", "rime_ice_auger", "rime_frozen_crate",
	"rime_core_rack", "rime_drift_shovel", "rime_fan_heater",
]


func test_rime_preserves_the_district_roll_and_the_board() -> void:
	var original: Dictionary = Economy.read_json(RimeEnv.BIOME_PATH)
	check_field_mix("rime", original, PIECES)
	assert_eq_deep(RimeEnv.register_biome(), original)
	var globe: Dictionary = PlanetLook.register_junk("rime")
	assert_eq(globe["models"]["electronics"][1]["id"], "circuit_board")
	assert_eq(globe["models"]["metal"][3]["lie"], 0.0, "a loaded sledge sits on its runners")
	assert_eq(globe["models"]["paper"][0]["lie"], 0.0, "the skis are already flat")
	assert_eq(globe["models"]["plastic"][0]["lie"], 0.0, "the shovel rests on its heel")


func test_rime_keeps_one_draw_and_ground_contact_at_each_grade() -> void:
	check_field_meshes("rime", PIECES)
