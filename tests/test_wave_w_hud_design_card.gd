extends GutTest
## "New design unlocked": the card of a look earned during a film or a flight (research and plants go
## on there) comes after it, not over the picture.

var _flags: Dictionary
var _stats: Dictionary
var _film: bool


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_film = Subtitles.film_holds_toasts
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["aurora"]}
	GameState.stats = {"robots_built": 15}
	DesignToast.clear()


func after_each() -> void:
	DesignToast.clear()
	Subtitles.film_holds_toasts = _film
	GameState.flags = _flags
	GameState.stats = _stats


func _cards() -> int:
	return get_tree().root.get_children().filter(func(n: Node) -> bool: return n is DesignToast and not n.is_queued_for_deletion()).size()


func test_a_design_earned_in_a_flight_is_announced_after_it() -> void:
	Subtitles.film_holds_toasts = true  # Subtitles.film_hold: every film and every flight
	assert_has(Designs.check_unlocks(), "bolt")
	await wait_process_frames(3)
	assert_eq(_cards(), 0, "no card over the picture")
	assert_has(Designs.pending_toasts, "bolt", "it is not lost")
	Subtitles.film_holds_toasts = false
	Designs.check_unlocks()  # Achievements asks once a second
	await wait_process_frames(3)
	assert_eq(_cards(), 1, "and now it is told")
	assert_does_not_have(Designs.pending_toasts, "bolt")
