extends GutTest
## Planet and world have different genders in French. Each Ark count can reach one separately.

const Soup := preload("res://planet/planets/rime/jobs/soup.gd")

class Kitchen extends Node:
	var interactables := Interactables.new()


var _keep: Array


func before_each() -> void:
	_keep = [CradleMode.profile, CradleMode.persist, GameState.flags, GameState.stats,
			GameState.orbit, DevHooks.args, TranslationServer.get_locale()]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {}
	DevHooks.args = DevHooks.args.duplicate()
	DevHooks.args["open-planets"] = true
	TranslationServer.set_locale("en")


func after_each() -> void:
	CradleMode.profile = _keep[0]
	CradleMode.persist = _keep[1]
	GameState.flags = _keep[2]
	GameState.stats = _keep[3]
	GameState.orbit = _keep[4]
	DevHooks.args = _keep[5]
	TranslationServer.set_locale(_keep[6])


func _labels(node: Node) -> Array[String]:
	var lines: Array[String] = []
	for child: Node in node.find_children("*", "Label", true, false):
		lines.append((child as Label).text)
	return lines


func test_picker_uses_the_planet_form_and_preserves_unvisited_rows() -> void:
	assert_eq(WorldPicker.status_line({}, 0), "Home world")
	assert_eq(WorldPicker.status_line({}, 1), "Not visited yet")
	var w := {"stats": {"time_played": 4800.0, "hexes_cleaned": 1.0}}
	assert_eq(WorldPicker.status_line(w, 1), "1:20 h  ·  Hexes cleared: 1")
	w["finale"] = true
	assert_eq(WorldPicker.status_line(w, 1), "1:20 h  ·  Hexes cleared: 1  ·  Planet restored")
	w.stats.hexes_cleaned = 287
	assert_eq(WorldPicker.status_line(w, 1), "1:20 h  ·  Hexes cleared: 287  ·  Planet restored")


func test_world_card_keeps_each_count_with_its_own_label() -> void:
	var bridge: ArkBridge = autofree(ArkBridge.new())
	var w := CradleMode.current_world()
	assert_has(_labels(autofree(bridge._world_row(0))), "Not visited yet")
	w["stats"] = {"time_played": 60.0, "hexes_cleaned": 1.0, "ark_waves": 3.0, "eggs": 0.0}
	assert_has(_labels(autofree(bridge._world_row(0))), "0:01 h  ·  Hexes: 1  ·  Ark waves: 3  ·  Curiosities: 0")
	w["stats"] = {"hexes_cleaned": 4096, "ark_waves": 1, "eggs": 1}
	w["finale"] = true
	assert_has(_labels(autofree(bridge._world_row(0))), "0:00 h  ·  Hexes: 4096  ·  Ark waves: 1  ·  Curiosities: 1  ·  World restored")


func test_ark_and_map_show_the_same_unspent_choices() -> void:
	var bridge: ArkBridge = autofree(ArkBridge.new())
	var item: Dictionary = CradleMode.heirloom_defs()[0]
	var chart: SystemMap = autofree(SystemMap.new())
	chart._layout_orbits()
	for n: int in [0, 1, 4]:
		Homeward.state()["picks"] = n
		var row: Control = autofree(bridge._heirloom_row(item))
		var buttons := row.find_children("*", "Button", true, false)
		var footer := "\n".join(_labels(autofree(chart._info_panel())))
		if n == 0:
			assert_true(buttons.is_empty())
			assert_false(footer.contains("Heirloom picks:"))
		else:
			assert_eq(buttons.size(), 1)
			if not buttons.is_empty():
				assert_eq((buttons[0] as Button).text, "Take  (%d left)" % n)
			assert_string_contains(footer, "Heirloom picks: %d" % n)
		assert_eq(Homeward.picks(), n, "reading either screen must not spend a pick")


func test_ark_gain_keeps_the_value_before_the_world_name() -> void:
	var bridge := ArkBridge.new()
	add_child_autofree(bridge)
	CradleMode.current_world()["name"] = "Verdance"
	bridge._rebuild(1)
	assert_eq(bridge._banked_label.text, "+1 earned on Verdance")


func test_seed_preview_uses_the_existing_catalogue_forms() -> void:
	var kit := CradleMode.start_kit({})
	assert_eq(ArkBridge._kit_text(kit), "Starting kit: just Lumi. Heirlooms add to it.")
	kit["seeds"] = 1.0
	assert_eq(ArkBridge._kit_text(kit), "Starting kit: 1 seed")
	TranslationServer.set_locale("es")
	assert_string_contains(ArkBridge._kit_text(kit), "1 semilla")
	assert_false(ArkBridge._kit_text(kit).contains("1 semillas"))
	kit["seeds"] = 3.0
	assert_string_contains(ArkBridge._kit_text(kit), "3 semillas")


func test_the_mess_hall_offers_the_ingredient_at_each_spot() -> void:
	var kitchen: Kitchen = autofree(Kitchen.new())
	kitchen.add_child(kitchen.interactables)
	var soup := Soup.new()
	kitchen.add_child(soup)
	soup.world = kitchen
	for step: Dictionary in HubPlan.chain("rime", 10):
		if step.get("id") == "soup":
			soup.step = step
	assert_true(soup.step.has("jars"))
	if not soup.step.has("jars"):
		return
	for place: String in ["shelf", "note"]:
		var spot := Node3D.new()
		soup.add_child(spot)
		soup._at[place] = spot
	soup._build_shelf()
	var jars: Array = soup.step["jars"]
	assert_false(jars.is_empty())
	var seen := 0
	for entry: Dictionary in kitchen.interactables._items:
		var spot: Node3D = entry["node"]
		if spot.get_meta("soup") != "jar":
			continue
		var k := soup._jars.find(spot.get_child(0) as Node3D)
		assert_gte(k, 0)
		if k >= 0:
			assert_eq(Interactables._entry_prompt(entry), "E   take this jar of %s" % str(jars[k]["name"]))
			seen += 1
	assert_eq(seen, jars.size())
