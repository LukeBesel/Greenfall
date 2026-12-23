extends GutTest
## While a radio line is up, the "press now" cue for a perfect bale borrows the prompt's place. A line
## that is only to read ("~ ") gives it up; a prompt with a key keeps it.


class Pilot extends Patch:
	func _ready() -> void:
		pass


func test_a_line_to_read_lends_its_place_to_the_press_cue() -> void:
	var hud: HUD = autofree(HUD.new())
	hud.patch = autofree(Pilot.new())
	hud.hotbar = autofree(Hotbar.new())
	hud._prompt = autofree(WorldPrompt.make())
	hud.patch.prompt = "~ Water tower: asleep."
	hud._refresh_prompt()
	assert_eq(hud._prompt.text, "Water tower: asleep.", "the line is on the screen")
	assert_true(hud.hotbar.prompt_available, "and makes room for the cue")
	hud.patch.prompt = "E   Open the workbench"
	hud._refresh_prompt()
	assert_false(hud.hotbar.prompt_available, "a key to press keeps its place")
	hud.patch.prompt = ""
	hud._refresh_prompt()
	assert_true(hud.hotbar.prompt_available)
