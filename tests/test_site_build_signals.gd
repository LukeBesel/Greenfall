extends GutTest
## Count the first-build callback itself. The full town's power and
## footprint work is replaced by a counter, so no globe is needed.


class Visits extends SiteManager:
	var calls := 0
	var deliveries := 0

	func _finish_build(i: int, p: SitePrefab, play: BuildBudget, completed: bool) -> void:
		calls += 1
		super._finish_build(i, p, play, completed)

	func _on_built(_i: int, _p: SitePrefab) -> void:
		deliveries += 1


var _towns: Visits
var _previous: BuildBudget
var _reporting: bool


func before_each() -> void:
	_previous = BuildBudget.current
	_reporting = BuildBudget.lap_on
	BuildBudget.lap_on = false
	_towns = Visits.new()
	add_child_autofree(_towns)
	_towns.set_process(false)
	_towns.prefabs.resize(2)


func after_each() -> void:
	BuildBudget.current = _previous
	BuildBudget.lap_on = _reporting


func _visit(ready_now: bool = false) -> SitePrefab:
	var p := SitePrefab.new()
	_towns.add_child(p)
	_towns.prefabs[1] = p
	p.is_built = ready_now
	var play := BuildBudget.new()
	play.tree = get_tree()
	BuildBudget.current = play
	_towns._building = play
	_towns._watch_build(1, p, play)
	return p


func test_three_visits_each_close_once_even_after_a_level_change() -> void:
	for i: int in 3:
		var p := _visit()
		p.is_built = true
		p.rebuilt.emit()
		assert_null(BuildBudget.current)
		assert_null(_towns._building)
		p.rebuilt.emit()
		p.free()  # also emits tree_exiting
		assert_eq(_towns.calls, i + 1)
		assert_eq(_towns.deliveries, i + 1)


func test_exit_before_completion_drops_the_rebuild_listener() -> void:
	var p := _visit()
	_towns.remove_child(p)
	assert_null(BuildBudget.current)
	assert_null(_towns._building)
	p.is_built = true
	p.rebuilt.emit()
	p.free()
	assert_eq(_towns.calls, 1)
	assert_eq(_towns.deliveries, 0)


func test_old_town_leaving_cannot_reopen_the_stream_during_a_new_build() -> void:
	var old := _visit()
	old.is_built = true
	old.rebuilt.emit()
	var fresh := _visit()
	var active := BuildBudget.current
	old.free()
	assert_same(_towns._building, active)
	assert_same(BuildBudget.current, active)
	assert_eq(_towns.calls, 1)
	fresh.free()
	assert_eq(_towns.calls, 2)
	assert_null(BuildBudget.current)


func test_replaced_mid_build_neither_delivers_nor_ends_the_new_budget() -> void:
	var old := _visit()
	var fresh := _visit()
	var active := BuildBudget.current
	old.is_built = true
	old.rebuilt.emit()
	old.free()
	assert_eq(_towns.deliveries, 0)
	assert_same(_towns._building, active)
	assert_same(BuildBudget.current, active)
	fresh.is_built = true
	fresh.rebuilt.emit()
	fresh.free()
	assert_eq(_towns.calls, 2)
	assert_eq(_towns.deliveries, 1)
	assert_null(BuildBudget.current)


func test_already_built_and_a_loader_taking_over() -> void:
	var immediate := _visit(true)
	immediate.free()
	assert_eq(_towns.calls, 1)
	assert_eq(_towns.deliveries, 1)
	assert_null(BuildBudget.current)
	var p := _visit()
	var loader := BuildBudget.new()
	BuildBudget.current = loader
	p.free()
	assert_same(BuildBudget.current, loader)
	assert_null(_towns._building)
	assert_eq(_towns.calls, 2)


func test_loader_owned_build_reports_once_without_ending_the_loader() -> void:
	var loader := BuildBudget.new()
	BuildBudget.current = loader
	var p := SitePrefab.new()
	_towns.add_child(p)
	_towns.prefabs[1] = p
	_towns._watch_build(1, p, null)
	p.is_built = true
	p.rebuilt.emit()
	p.free()
	assert_eq(_towns.calls, 1)
	assert_eq(_towns.deliveries, 1)
	assert_same(BuildBudget.current, loader)
