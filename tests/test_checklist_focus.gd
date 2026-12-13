extends GutTest
## The first four instructions share the yard with the ordinary story.
## No amber/cream outlines across a bench or a bin the player needs now.

class Yard extends Node:
	var patch: Patch
	var tutorial: Tutorial
	var field: HexField

var yard: Yard
var ob: Objectives


func before_each() -> void:
	yard = autofree(Yard.new())
	yard.tutorial = autofree(Tutorial.new())
	yard.patch = autofree(Patch.new())
	yard.patch._focus_hex = 1
	yard.field = HexField.new()
	yard.field.hex_axial = [Vector2i.ZERO, Vector2i.RIGHT]
	yard.field.hex_clean = PackedByteArray([0, 0])
	yard.field.hex_hub = PackedByteArray([0, 0])
	ob = autofree(Objectives.new())
	ob.world = yard
	ob.outline = autofree(ObjectiveHex.new())
	ob.focus_outline = autofree(ObjectiveHex.new())


func test_story_progress_continues_but_its_lasers_wait_for_the_last_check() -> void:
	for step in Tutorial.STEPS.size():
		yard.tutorial.step = step
		ob._set_hex(0)
		ob._update_focus()
		assert_eq(ob.target_hex, 0)
		assert_eq(ob.outline._want, -1, yard.tutorial.step_id())
		assert_eq(ob.focus_outline._want, -1, yard.tutorial.step_id())
	yard.tutorial.step = Tutorial.STEPS.size()
	ob._set_hex(0)
	ob._update_focus()
	assert_eq(ob.outline._want, 0, "the first normal survey gets its outline")
	assert_eq(ob.focus_outline._want, 1)
	yard.patch._focus_hex = 0
	ob._update_focus()
	assert_eq(ob.focus_outline._want, -1, "only one border on a job")


func test_passing_the_repaired_bench_keeps_the_first_pickup_prompt_clear() -> void:
	yard.patch.prompt = tr("E   Fix the workbench")
	assert_eq(HUD._field_prompt(yard, yard.patch.prompt), yard.patch.prompt)
	for step in [1, 2]:
		yard.tutorial.step = step
		yard.patch.prompt = tr("E   Open the workbench")
		assert_eq(HUD._field_prompt(yard, yard.patch.prompt), "")
		assert_ne(yard.patch.prompt, "", "E still interacts normally")
		yard.patch.prompt = "dig"
		assert_eq(HUD._field_prompt(yard, yard.patch.prompt), "dig")
		yard.patch.prompt = tr("E   Empty the bin")
		assert_eq(HUD._field_prompt(yard, yard.patch.prompt), yard.patch.prompt)
	yard.patch.prompt = tr("E   Open the workbench")
	for step in [3, 4]:
		yard.tutorial.step = step
		assert_eq(HUD._field_prompt(yard, yard.patch.prompt), yard.patch.prompt)
