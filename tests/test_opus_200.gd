extends GutTest
## O200 · What the card can say on a later planet with an empty wallet. The live measurements
## (time to the first actionable hint after each landing) are the real-game probe
## tools/opus/o200/hint_probe.gd; see docs/opus/O200.md. This pins the production rules the probe
## found behind its one guidance gap, so a change to them is visible:
##  1. every later planet's first card step has no price (a broke arrival can act at once);
##  2. the HUD card drops the price sentence (situation_price) and shows its Parts line only
##     when the money is covered (ObjectiveCard.parts_short), so a priced step that is short of
##     local money shows only the step's own line and the cost chips.

var _gs: Dictionary


func before_each() -> void:
	_gs = GameState.to_dict()


func after_each() -> void:
	GameState.from_dict(_gs)


func _first_step(p: String) -> Dictionary:
	var shared: Array = (Economy.read_json("res://data/objectives.json") as Dictionary)["objectives"]
	var chain: Array = PlanetSteps.objectives(shared, p)
	return chain[0] if not chain.is_empty() else {}


func test_first_step_on_each_later_planet_is_free_work() -> void:
	var ids: Array[String] = []
	for p: String in ["ochre", "tidewell", "rime", "anvil"]:
		var d := _first_step(p)
		ids.append(str(d.get("id", "")))
		assert_eq(str(d.get("type", "")), "stat", "%s first step is a work count, not a purchase" % p)
		assert_eq(str(d.get("key", "")), "hexes_cleaned", "%s first step is cleaning" % p)
	assert_eq(ids, ["ochre_depot", "tw_pad", "rime_camp", "anvil_gate"] as Array[String])


func test_card_parts_line_needs_money_first() -> void:
	var base3 := {"cubes": 1500.0, "parts": 80.0}  # Tidewell tw_base3 at 0 bases (probe value)
	GameState.currencies["cubes"] = BigNum.zero()
	GameState.currencies["parts"] = BigNum.zero()
	assert_false(ObjectiveCard.parts_short(base3), "broke on both: no Parts line on the card")
	GameState.currencies["parts"] = BigNum.from_float(100000.0)
	assert_false(ObjectiveCard.parts_short(base3), "money-only shortfall: no Parts line either")
	GameState.currencies["cubes"] = BigNum.from_float(1500.0)
	GameState.currencies["parts"] = BigNum.zero()
	assert_true(ObjectiveCard.parts_short(base3), "money covered: the Parts line appears")
	# The hint sentence the objectives compute (and the card hides while it is a price) does say how.
	GameState.currencies["cubes"] = BigNum.zero()
	assert_string_contains(ListDetail.short_text(base3), str(TranslationServer.translate("Pick up trash to earn more.")))
