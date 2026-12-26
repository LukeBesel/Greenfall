extends GutTest
## The translated sentences are complete phrases. Compare their English numbers
## with the same data that drives the card, without treating a save ID as a count.

const LakeLines := preload("res://planet/planets/rime/tales/lake_lines.gd")
const LATER := ["ochre", "tidewell", "rime", "anvil"]
const SMALL := ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
	"eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]

# Ignore OH-7 and OH-3 (truck names), and the 3 in m3. A second planet is
# ordinal prose. "One" also introduces the place in "20 charm at one base".
var _number := RegEx.create_from_string(r"\b(?<!oh-)(?:\d+(?:,\d{3})*|" + "|".join(SMALL.slice(2)) + r")\b")


func _numbers(line: String) -> Array:
	var out := []
	var text := line.to_lower().replace("a hundred and fifty", "150").replace("sixty", "60")
	for m: RegExMatch in _number.search_all(text):
		var token := m.get_string().replace(",", "")
		out.append(int(token) if token.is_valid_int() else SMALL.find(token))
	return out


func _data(file: String) -> Dictionary:
	return Economy.read_json("res://data/%s.json" % file)


func _by_id(rows: Array) -> Dictionary:
	var out := {}
	for row: Dictionary in rows:
		if row.has("id"):
			out[row["id"]] = row
	return out


func _card_counts(row: Dictionary) -> Array:
	var id := str(row["id"])
	var n := int(row["target"])
	if row["type"] == "planet_pct":
		return [roundi(100.0 * float(row["target"]))]
	if id.begins_with("hub_wake_"):
		# The home pad is already awake and does not increment hubs_woken.
		return [n + 1, HubPlan.main_total("verdance")]
	if id in ["rime_lake_2", "rime_lake_3"]:
		# The card names lines. Progress counts the cuts along those lines.
		assert_eq(n, LakeLines.pieces_of(id, "cut"), id)
		return [LakeLines.lines_of(id, "cut").size()]
	return [n]


func test_long_and_short_cards_name_the_real_target_on_all_five_planets() -> void:
	var rows: Array = _data("objectives")["objectives"]
	rows.append_array(_data("goals")["goals"])
	for pid: String in LATER:
		var route := _data("planets/%s/route" % pid)
		rows.append_array(route["objectives"])
		rows.append_array(route["goals"])
	var checked := 0
	for row: Dictionary in rows:
		if not row.has("id") or row["id"] == "rime_light_4":
			continue  # Generated flight, or a prism splitting light in two, not a bed count.
		for field: String in ["text", "short"]:
			var line := str(row.get(field, ""))
			var said := _numbers(line)
			if not said.is_empty():
				assert_eq_deep(said, _card_counts(row), "%s %s" % [row["id"], line])
				checked += 1
			elif field == "text" and row.get("type") == "planet_pct":
				assert_eq(float(row["target"]), 1.0, line)
	assert_gt(checked, 340, "the scan still reaches all the routes")


func test_exit_cards_and_tool_hints_use_their_own_thresholds() -> void:
	for pid: String in ["ochre", "tidewell", "rime"]:
		var leave: Dictionary = _data("planets/%s/homeward" % pid)["leave"]
		var last: Dictionary = _data("planets/%s/route" % pid)["objectives"].back()
		assert_eq(last["id"], leave["story"], pid)
		assert_eq(last["target"], leave["pct"], pid)
	var tide := _by_id(_data("planets/tidewell/route")["goals"])
	var caps := {}
	for pair: Array in _data("planets/tidewell/homeward")["needs_tech"]:
		caps[pair[0]] = roundi(100.0 * float(pair[1]))
	var tech := _by_id(_data("homeward")["tech"])
	var beacon := roundi(100.0 * float(tech["cryo_beacon"]["at"]))
	var heat := roundi(100.0 * float(tech["heat_core"]["at"]))
	for field: String in ["desc", "why"]:
		assert_eq_deep(_numbers(tide["tw_g_pct90"][field]), [caps["cryo_beacon"], beacon], field)
		assert_eq_deep(_numbers(tide["tw_sea100"][field]), [heat], field)


func test_juno_counts_the_task_even_when_the_step_id_is_older_than_the_target() -> void:
	var spoken := {
		"ochre": ["ochre_sifters5"],
		"tidewell": ["tw_dredger_3", "tw_crew15"],
		"rime": ["rime_camp", "rime_research3", "rime_recycle", "rime_requests", "rime_base4", "rime_plow5", "rime_exit"],
		"anvil": ["anvil_gate", "anvil_night_fuses", "anvil_hex60", "anvil_cutters3", "anvil_crew14",
			"anvil_hex150", "anvil_base5", "anvil_light_yard"],
	}
	for pid: String in spoken:
		var steps := _by_id(_data("planets/%s/route" % pid)["objectives"])
		var juno: Dictionary = _data("planets/%s/story" % pid)["juno"]
		for id: String in spoken[pid]:
			# The last number is the ask, after the drips or the harbour workers.
			var numbers := _numbers(juno[id])
			assert_false(numbers.is_empty(), id)
			if not numbers.is_empty():
				assert_eq(numbers.back(), _card_counts(steps[id])[0], id)
	for look: Dictionary in Glim.designs():
		for key: String in ["hexes", "scans", "glim_tier"]:
			if look["unlock"].has(key):
				assert_eq(Glim.unlock_hint("designs", look["id"])[1], int(look["unlock"][key]), look["id"])


func test_tool_limits_research_and_skimmer_plans() -> void:
	var upgrades := _by_id(_data("upgrades")["upgrades"])
	for id: String in ["heater", "air_conditioner"]:
		var u: Dictionary = upgrades[id]
		assert_eq(int(u["max_level"]), (u["chart_levels"] as Array).size(), id)
		assert_eq(float(u["chart_levels"].back()["resistance"]), 1.0, id)
		var level_text := str(u["desc"]).replace("second", "2")
		assert_eq_deep(_numbers(level_text), [int(u["max_level"])], id)
	var telescope: Dictionary = _by_id(_data("builds")["builds"])["telescope"]
	var research := _data("research")
	var optics: Dictionary = _by_id(research["nodes"])["observatory"]
	assert_eq_deep(_numbers(optics["desc"]), [int(telescope["base_level"])])
	var plans: Dictionary = _by_id(research["story_unlocks"])["skimmer_rig"]
	var hint: String = _data("codex")["robots"]["skimmer"]["hint"]
	assert_has(plans["requires"], "haul_rig")
	assert_string_contains(hint, "Haul Bug")
	var level := 0
	for gate: Array in plans["any"]:
		if gate[0] == "hub_level":
			level = int(gate[1])
	assert_gt(level, 0)
	assert_eq_deep(_numbers(hint), [level])
	assert_eq_deep(_numbers(plans["hint"]), [level])


func test_codex_rank_diamonds_use_the_visible_count() -> void:
	var ranks: String = _data("codex")["robots"]["haulbug"]["desc"]
	var pips := []
	var tiers: Array = _data("robots")["tiers"]
	assert_eq(BotBadge.pips_for(0), 0)
	assert_string_contains(ranks, "Mk I has none")
	for tier: int in range(1, tiers.size()):
		pips.append(BotBadge.pips_for(tier))
		assert_string_contains(ranks, tiers[tier]["name"])
	assert_eq_deep(_numbers(ranks), pips)


func test_patch_bonus_names_only_the_work_that_gets_faster() -> void:
	for d: Dictionary in Designs.defs():
		var bonus: Dictionary = d["buff"]
		var pct := roundi(100.0 * float(bonus["amount"]))
		assert_eq_deep(_numbers(bonus["text"]), [pct], d["id"])
	var patch := Designs.buff("patch")
	var line: String = patch["text"]
	for word: String in ["Parts", "planting", "watering"]:
		assert_string_contains(line, word)
	var saved := GameState.flags
	GameState.flags = {"patch_skin": "patch"}
	for stat: String in ["finder.work_rate", "seedling.work_rate", "drip.work_rate"]:
		assert_eq(Designs.mult(stat), 1.0 + float(patch["amount"]), stat)
	for stat: String in ["scoopie.scoop_rate", "haulbug.speed", "drip.refill_rate"]:
		assert_eq(Designs.mult(stat), 1.0, stat)
	GameState.flags = saved
