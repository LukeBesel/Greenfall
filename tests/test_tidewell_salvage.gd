extends "res://tests/support/field_salvage.gd"
## Keep the raft district's vendor catalogue separate from the globe's
## salvage. Revisiting the globe must not subdivide a weight twice.
const PIECES := [
	"tidewell_crab_pot", "tidewell_net_bundle", "tidewell_channel_buoy",
	"tidewell_hull_port", "tidewell_mooring_line", "tidewell_fish_box",
	"tidewell_skeg_prop", "tidewell_line_tub", "tidewell_bow_section",
]


func test_the_raft_and_globe_keep_separate_pickup_tables() -> void:
	var config: Dictionary = PlanetEnvs.entry("tidewell")
	var district: Dictionary = TidewellEnv.data()["biome_set"].duplicate(true)
	var table: Dictionary = Economy.read_json(TidewellEnv.DIR + "salvage_biome.json")
	var expected: Dictionary = preload("res://assets/junk/field/field_variants.gd").mix(district, table)
	check_field_mix("tidewell", expected, PIECES)
	TidewellEnv.prepare(config)
	assert_eq_deep(Economy.biome_set("tidewell"), district)
	check_field_mix("tidewell", expected, PIECES)
	var globe: Dictionary = PlanetLook.register_junk("tidewell")
	for pool: String in ["models", "shore"]:
		var original: Dictionary = district[pool]
		var current: Dictionary = globe[pool]
		assert_eq_deep(current["rubber"][1], original["rubber"][1])
		for kind: String in ["plastic", "paper"]:
			assert_eq(current[kind].size(), 2)
			for row: Dictionary in current[kind]:
				assert_eq(float(row["vol"]), float(original[kind][0]["vol"]))
				assert_eq(float(row["w"]), float(original[kind][0]["w"]) * 0.5)
	assert_eq_deep(TidewellEnv.data()["biome_set"], district)


func test_either_new_look_takes_only_the_original_roll() -> void:
	var field := HexField.new(3, 3.2, 5)
	var before := RandomNumberGenerator.new()
	var after := RandomNumberGenerator.new()
	before.seed = 781
	after.seed = before.seed
	var flat: Dictionary = TidewellEnv.data()["biome_set"]
	var globe: Dictionary = PlanetLook.register_junk("tidewell")
	for kind: String in ["plastic", "paper"]:
		var seen := {}
		for i: int in 64:
			var old: Dictionary = field._pick_model(before, flat["models"][kind])
			var actual: Dictionary = field._pick_model(after, globe["models"][kind])
			seen[actual["id"]] = true
			assert_eq(float(actual["vol"]), float(old["vol"]))
		assert_eq(after.state, before.state)
		assert_eq(seen.size(), 2, "both looks appear for " + kind)


func test_tidewell_uses_grounded_reductions_with_the_deck_shader() -> void:
	check_field_meshes("tidewell", PIECES)
