extends GutTest
## WREN speaks a step's line on a planet's route only if the step has "radio": true, because Juno is
## repaired by then and explains the ordinary steps (Objectives._narrate). Without the mark the line is
## written and translated and nobody hears it: 131 lines on three planets were silent that way.


func test_no_story_line_is_silent() -> void:
	for planet: String in ["ochre", "tidewell", "rime", "anvil"]:
		var juno: Dictionary = PlanetFiles.read(planet, "story.json").get("juno", {})
		var tower: bool = false
		var spoken: int = 0
		for step: Dictionary in PlanetFiles.read(planet, "route.json")["objectives"]:
			var id: String = str(step.get("id", ""))
			if id == "tower":
				tower = true
			elif tower and step.has("trail") and not (step.get("lines", []) as Array).is_empty():
				assert_true(bool(step.get("radio", false)) or juno.has(id), "%s: %s" % [planet, id])
				spoken += int(bool(step.get("radio", false)))
		assert_gt(spoken, 5, "%s has its story steps" % planet)
