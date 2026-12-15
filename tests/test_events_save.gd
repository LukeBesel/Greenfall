extends GutTest
## A world event running when the game is saved (systems/events.gd): the event itself is not in
## the save, and the save must not start a new one the moment it loads.

var _before: Dictionary


## The director without a scene: the rain event's props are left out.
class QuietEvents extends WorldEvents:
	func _start_rain(_d: Dictionary, _force: bool) -> bool:
		return true


func before_each() -> void:
	_before = GameState.to_dict()
	GameState.new_game()


func after_each() -> void:
	GameState.from_dict(_before)


func _director() -> QuietEvents:
	var ev := QuietEvents.new()
	ev.world = autofree(Node.new())
	ev.streak = Streak.new(WorldEvents.cfg().get("streak", {}))
	return autofree(ev)


func test_a_save_during_an_event_loads_with_a_wait_for_the_next() -> void:
	var st: Dictionary = WorldEvents.persist_state()
	st["next_in"] = -0.05  # the countdown ran out: this is what starts an event
	var ev: QuietEvents = _director()
	assert_true(ev.start("rain_shower", true))
	assert_false(ev.active.is_empty(), "the event runs")
	# Saved now, through text like a save file, and loaded.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(SaveManager.migrate(saved))
	var wait: float = float(WorldEvents.persist_state().get("next_in", 0.0))
	var s: Dictionary = WorldEvents.sched()
	assert_gt(wait, 0.0, "no new event the moment the save loads")
	assert_between(wait, WorldEvents.next_delay(0.0, s), WorldEvents.next_delay(1.0, s), "a normal wait between events")


func test_an_event_that_ends_still_sets_the_next_wait() -> void:
	var ev: QuietEvents = _director()
	assert_true(ev.start("rain_shower", true))
	WorldEvents.persist_state()["next_in"] = 0.0
	ev.cancel()
	assert_gt(float(WorldEvents.persist_state()["next_in"]), 0.0)
	assert_true(ev.active.is_empty())


func test_rain_has_no_repeated_start_toast() -> void:
	var ev := _director()
	watch_signals(EventBus)
	assert_true(ev.start("rain_shower", true))
	assert_signal_not_emitted(EventBus, "toast")
	assert_eq(int(GameState.stats.get("ev_events_started", 0)), 1)
