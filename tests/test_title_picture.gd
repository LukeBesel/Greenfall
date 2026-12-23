extends GutTest
## A first launch opens the title at once over a picture of its stage (ui/main_menu.gd _open_on_picture).

const TITLE := preload("res://scenes/main_menu.tscn")

var _was: Array
var _args: Dictionary
var _saves: bool


func before_each() -> void:
	_was = [ShaderPreheat._begun, ShaderPreheat._title_ready, ShaderPreheat._viewed]
	_args = DevHooks.args.duplicate()
	_saves = SaveManager.enabled
	DevHooks.args = {"menu": "1", "menu-nosave": "1"}


func after_each() -> void:
	ShaderPreheat._begun = _was[0]
	ShaderPreheat._title_ready = _was[1]
	ShaderPreheat._viewed = _was[2]
	DevHooks.args = _args
	SaveManager.enabled = _saves
	BuildBudget.end()
	get_viewport().disable_3d = false


## Where the first launch's work stands: the hidden view is there, the title's shaders aren't.
func _title() -> Node:
	ShaderPreheat._begun = true
	ShaderPreheat._title_ready = false
	var t: Node = TITLE.instantiate()
	t.set("force_picture", true)  # headless makes no shaders, so it never asks for one
	add_child(t)
	return t


func test_the_menu_works_while_the_stage_is_made_and_the_picture_goes() -> void:
	var t := _title()
	await get_tree().process_frame
	assert_false(t.building, "the loading screen may go")
	assert_not_null(t._picture)
	assert_not_null(t._picture.texture)
	assert_eq(t._picture.get_index(), 0, "the menu is over it")
	assert_not_null(t._first_btn)
	assert_true(get_viewport().disable_3d, "nothing of the stage is drawn yet")
	assert_null(t._cam)
	ShaderPreheat._title_ready = true
	for i: int in 900:
		if t._picture == null:
			break
		await get_tree().process_frame
	assert_null(t._picture, "the stage has taken over")
	assert_not_null(t._cam)
	assert_false(get_viewport().disable_3d)
	assert_null(BuildBudget.current, "no budget is left open")
	for n: Node in t.get_children():
		assert_false(n.has_meta(TitleModels.HIDDEN))
	t.free()


func test_a_player_who_leaves_early_gets_no_stage() -> void:
	var t := _title()
	await get_tree().process_frame
	t._leaving = true
	ShaderPreheat._title_ready = true
	for i: int in 20:
		await get_tree().process_frame
	assert_null(t._cam)
	assert_null(BuildBudget.current)
	t.free()
	assert_false(get_viewport().disable_3d, "the next scene draws")


func test_later_launches_wait_for_nothing() -> void:
	ShaderPreheat._begun = true
	ShaderPreheat._title_ready = true
	assert_false(ShaderPreheat.title_behind())


func test_a_slow_computer_keeps_the_loading_picture() -> void:
	ShaderPreheat._begun = true
	ShaderPreheat._slow = true
	assert_false(await ShaderPreheat.begin_title(), "a menu that keeps stopping is worse")
	ShaderPreheat._slow = false
	assert_true(await ShaderPreheat.begin_title())
