extends GutTest
## ui/title_models.gd: the title's stage comes into view a few items per frame, and all of it does.


func _stage() -> Node3D:
	var stage := Node3D.new()
	for i: int in 10:
		stage.add_child(MeshInstance3D.new())
	stage.add_child(DirectionalLight3D.new())
	(stage.get_child(3) as Node3D).visible = false  # hidden on purpose
	add_child_autofree(stage)
	return stage


func _seen(stage: Node3D) -> int:
	return stage.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and (n as Node3D).visible).size()


func test_everything_hidden_for_the_first_frame_is_shown_again() -> void:
	var stage := _stage()
	var budget := BuildBudget.current
	if budget == null:
		BuildBudget.begin(get_tree())
	TitleModels.hide_all(stage)
	assert_eq(_seen(stage), 0)
	assert_true((stage.get_child(10) as Node3D).visible, "the light stays")
	await TitleModels.show_in_turn(stage)
	assert_eq(_seen(stage), 9, "all but the one hidden on purpose")
	if budget == null:
		BuildBudget.end()


func test_without_a_loading_screen_nothing_is_hidden() -> void:
	if BuildBudget.current != null:
		pending("a budget is running")
		return
	var stage := _stage()
	TitleModels.hide_all(stage)
	assert_eq(_seen(stage), 9)
