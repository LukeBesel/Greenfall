extends GutTest
## The first four instructions share the yard with the ordinary story.
## No amber/cream outlines across a bench or a bin the player needs now.

class Yard extends Node:
	var patch: Patch
	var tutorial: Tutorial
	var field: HexField
	var at_bench := false

	func near_bench() -> bool:
		return at_bench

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


func test_approach_and_repair_share_one_live_step(pad: bool = use_parameters([false, true])) -> void:
	var saved_world := GameState.world
	var saved_pad := Settings.last_input_pad
	GameState.world = {}
	Camp.set_bench_ok(false)
	Settings.last_input_pad = pad
	var tut := yard.tutorial
	tut.world = yard
	var card := ChecklistCard.new()
	card.tutorial = tut
	add_child_autofree(card)
	EventBus.tutorial_changed.connect(card.set_text)
	watch_signals(EventBus)
	tut._announce()
	var walk := tut.current_text()
	var key := Settings.glyph("move_forward") if pad else PromptGlyph.move_keys()
	assert_eq(ObjectiveCard.key_of(walk), key)
	assert_eq(ChecklistCard._strip_bb(walk), tr("Reach the workbench") + "  " + key)
	tut._process(0.2)
	assert_signal_emit_count(EventBus, "tutorial_changed", 1)
	yard.at_bench = true
	tut._process(0.1)
	tut._process(0.2)
	assert_eq(ObjectiveCard.key_of(tut.current_text()), Settings.glyph("interact"))
	assert_false(card._busy, "reaching the bench is not a repair")
	assert_true(card._key_chip.visible)
	assert_eq(card._key.text, Settings.glyph("interact"))
	assert_signal_emitted_with_parameters(EventBus, "tutorial_changed", [tut.current_text()], 1)
	yard.at_bench = false
	tut._process(0.1)
	assert_signal_emit_count(EventBus, "tutorial_changed", 3, "only crossing the boundary changes the prompt")
	assert_signal_emitted_with_parameters(EventBus, "tutorial_changed", [walk], 2)
	assert_eq(tut.step_id(), "repair")
	assert_eq(card._key.text, key)
	assert_false(card._busy)
	tut.step = 1
	tut._announce()
	assert_true(card._busy, "completing the repair still ticks once")
	Settings.last_input_pad = saved_pad
	GameState.world = saved_world


func test_approach_respects_rebound_keys_without_four_long_key_names() -> void:
	var saved_pad := Settings.last_input_pad
	var saved_keys := InputMap.action_get_events("move_forward")
	Settings.last_input_pad = false
	yard.tutorial.world = yard
	var forward := InputEventKey.new()
	forward.physical_keycode = KEY_I
	Settings.set_binding("move_forward", forward)
	var key := ObjectiveCard.key_of(yard.tutorial.current_text())
	assert_eq(key, PromptGlyph.move_keys())
	assert_true(key.begins_with(Settings.glyph("move_forward")))
	var named := InputEventKey.new()
	named.physical_keycode = KEY_HOME
	Settings.set_binding("move_forward", named)
	assert_eq(ObjectiveCard.key_of(yard.tutorial.current_text()), Settings.glyph("move_forward"))
	Settings._set_events("move_forward", saved_keys)
	Settings.last_input_pad = saved_pad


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


func test_a_returning_player_can_skip_the_checklist() -> void:
	var tut := yard.tutorial
	tut.world = yard
	watch_signals(EventBus)
	tut.skip()
	assert_true(tut.done())
	assert_eq(int(GameState.flags["tutorial_step"]), Tutorial.STEPS.size())
	assert_signal_emitted_with_parameters(EventBus, "tutorial_changed", [""])
	tut.skip()
	assert_signal_emit_count(EventBus, "tutorial_changed", 1, "skipping twice changes nothing")
	GameState.flags.erase("tutorial_step")
	GameState.flags.erase("tutorial_count")
