extends "res://tests/support/field_salvage.gd"
## The globe can load before or after the district. Three slots each
## have two looks, but every pick must map back to the same old item.
const PIECES := [
	"anvil_crucible", "anvil_flask", "anvil_lift_chain",
	"anvil_slag_cake", "anvil_gear_blank", "anvil_bent_rail",
	"anvil_flat_tongs", "anvil_feed_belt", "anvil_worn_sheave",
]
const TABLE := "res://planet/planets/anvil/salvage_biome.json"


func test_workshop_and_globe_keep_separate_catalogues() -> void:
	var district: Dictionary = AnvilEnv.load_json(AnvilEnv.DATA_PATH)["biome_set"]
	var table: Dictionary = AnvilEnv.load_json(TABLE)
	var expected: Dictionary = preload("res://assets/junk/field/field_variants.gd").mix(district, table)
	check_field_mix("anvil", expected, PIECES)
	var field := HexField.new(3, 3.2, 7)
	AnvilEnv.prepare_field(field)
	assert_eq_deep(field.biome_set, district)
	check_field_mix("anvil", expected, PIECES)
	var globe: Dictionary = PlanetLook.register_junk("anvil")
	assert_eq_deep(globe["landmarks"], district["landmarks"])
	assert_eq_deep(field.biome_set, district)
	assert_eq(globe["models"]["metal"].size(), 6)
	assert_eq(globe["models"]["paper"].size(), 1)
	assert_eq(globe["models"]["rubber"].size(), 2)


func test_a_second_look_preserves_the_original_pick() -> void:
	var flat := HexField.new(3, 3.2, 7)
	AnvilEnv.prepare_field(flat)
	var globe := HexField.new(3, 3.2, 7)
	globe.biome_set = PlanetLook.register_junk("anvil")
	var parent_id := {}
	var table: Dictionary = AnvilEnv.load_json(TABLE)
	for old_id: String in table:
		for option: Dictionary in table[old_id]:
			parent_id[option["field_model"]] = old_id
	var seen := {}
	for kind: String in ["metal", "paper", "rubber"]:
		for pid: int in 256:
			var original: Dictionary = flat.biome_model({}, kind, 0, pid)
			var current: Dictionary = globe.biome_model({}, kind, 0, pid)
			if original.is_empty() and current.is_empty():
				continue
			var item := str(current.get("id", ""))
			seen[item] = true
			assert_eq(parent_id.get(item, ""), original.get("id", "missing"))
			assert_eq(float(current.get("vol", -1.0)), float(original.get("vol", 0.0)))
	assert_eq(seen.size(), PIECES.size())
	# A belt or sheave has the old tyre's volume. Neither belongs in
	# the small-model fallback for the starting hex.
	var small: Dictionary = globe._small_model({}, "rubber", 7)
	assert_false(parent_id.has(small["id"]))


func test_anvil_uses_grounded_reductions_with_the_deck_shader() -> void:
	check_field_meshes("anvil", PIECES)
