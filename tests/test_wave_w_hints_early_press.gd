extends GutTest
## E pressed a moment before there is something to use is kept for it (interact_buffer_s). A line that
## is only to read ("~ ") counted as something to use, and the press was lost beside it.

const LINE := "~ Water tower: asleep."


class Ground extends Node:
	var said := ""

	func interact_prompt(_p: Node) -> String:
		return said


class Body extends Node:
	var prompt := ""
	var carried: Array = []
	var world: Node


func after_each() -> void:
	Input.action_release("interact")


func test_an_early_press_beside_a_line_to_read_is_kept(where: String = use_parameters(["on the screen", "in the world"])) -> void:
	var ground: Ground = autofree(Ground.new())
	var body: Body = autofree(Body.new())
	body.world = ground
	if where == "on the screen":
		body.prompt = LINE
	ground.said = LINE
	var inp := SphereInput.new()
	inp.body = body
	inp.enabled = true
	inp._was_enabled = true
	await get_tree().physics_frame
	Input.action_press("interact")
	Input.action_release("interact")
	await get_tree().physics_frame  # reported from the next tick on
	inp.update(0.016)
	assert_true(inp.interact_pressed(), "the press itself")
	await get_tree().physics_frame
	inp.update(0.016)
	assert_false(inp.interact_pressed(), "nothing to use yet")
	body.prompt = "E   Open the workbench"
	await get_tree().physics_frame
	inp.update(0.016)
	assert_true(inp.interact_pressed(), "now the kept press opens it")
	await get_tree().physics_frame
	inp.update(0.016)
	assert_false(inp.interact_pressed(), "once")
