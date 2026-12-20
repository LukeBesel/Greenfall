extends GutTest
## O186. The first Codex discovery (the one-time "The Codex keeps your discoveries. Open it with
## C" lesson) competing with a story cutscene that holds the message bar, and with a scene change
## (an interplanet flight: HubHop.depart_with releases the hold, then Homeward.travel_to_planet
## saves and changes scene in the same call).
## Production code: Achievements._codex_lesson, Codex.scan / introduce / lesson_text, a real
## Subtitles bar (queue_toast, film_hold, _flush_held_toasts, story_toast_ready), Subtitles.post
## (what HUD.show_toast calls for a "story" toast), CodexScreen.open_screen. Existing coverage:
## tests/test_achievements.gd (shuttle / hub_fly_3 / gantry guards, Continue, opening the book).

var _flags: Dictionary
var _stats: Dictionary
var _pad: bool


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_pad = Settings.last_input_pad
	Settings.last_input_pad = false
	GameState.flags = {}
	GameState.stats = {}
	Subtitles.film_holds_toasts = false


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	Settings.last_input_pad = _pad
	Subtitles.film_holds_toasts = false


func _bar() -> Subtitles:
	var bar := Subtitles.new()
	add_child(bar)
	return bar


func _queued(bar: Subtitles, needle: String) -> bool:
	for q: Dictionary in bar._queue + bar._held_toasts:
		if str(q.get("text", "")).contains(needle):
			return true
	return str(bar._cur.get("text", "")).contains(needle)


## One tracker tick as Achievements._process runs it (not the first tick after a load).
func _tick(tracker: Achievements, found: Array[String]) -> String:
	var lesson := tracker._codex_lesson(found)
	if lesson != "":
		Subtitles.post(lesson, "story")
	return lesson


func _found(k: int) -> Array[String]:
	var f: Array[String] = []
	if k == 0:
		f = Codex.scan()
	return f


## A Cine / HubHop film holds the bar while the first find happens; the bar survives the film.
func test_lesson_during_a_film_is_held_and_shown_after() -> void:
	var bar := _bar()
	await get_tree().process_frame
	var tracker := autofree(Achievements.new()) as Achievements
	var name := tr(str(Codex.entry("junk:glass").name))
	Subtitles.film_hold(true)
	GameState.stats["junk_removed"] = {"glass": 2}
	var said := _tick(tracker, Codex.scan())
	assert_eq(GameState.flags.get("codex_lesson"), "junk:glass", "the find is recorded at once")
	if said != "":
		assert_true(_queued(bar, name), "held by the film, not dropped")
	Subtitles.film_hold(false)
	for k: int in 40:  # the film is over: later tracker ticks and bar frames
		_tick(tracker, [])
		bar._flush_held_toasts()
		await get_tree().process_frame
		if _queued(bar, name):
			break
	assert_true(_queued(bar, name), "the lesson reaches the bar after the film")
	assert_false(GameState.flags.has("codex_lesson_pending"))
	bar.queue_free()


## The first find lands during the climb-out of an interplanet flight: the hold is released and
## the scene changes before the bar shows anything. Then the player comes back (or Continues).
func test_lesson_held_through_a_scene_change_is_not_lost() -> void:
	var bar := _bar()
	await get_tree().process_frame
	var tracker := autofree(Achievements.new()) as Achievements
	var name := tr(str(Codex.entry("junk:glass").name))
	Subtitles.film_hold(true)
	GameState.stats["junk_removed"] = {"glass": 2}
	var first := _tick(tracker, Codex.scan())
	# depart_with -> _release_radio -> travel_to_planet: save, change scene, same frame.
	Subtitles.film_hold(false)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags))
	bar.free()
	# The next world (or a Continue of this one) loads the saved flags with a fresh bar.
	GameState.flags = saved
	var bar2 := _bar()
	await get_tree().process_frame
	var tracker2 := autofree(Achievements.new()) as Achievements
	var later := ""
	for k: int in 40:
		later += _tick(tracker2, [])
		await get_tree().process_frame
	var shown := _queued(bar2, name)
	gut.p("first tick said %s; after the scene change: pending %s, lesson key '%s', shown again %s" % [
		first != "", GameState.flags.has("codex_lesson_pending"), GameState.flags.get("codex_lesson", ""), shown])
	assert_eq(GameState.flags.get("codex_lesson"), "junk:glass", "the unread entry is still marked")
	if first != "":
		# 6762a03: the lesson goes out at once, into the film's hold.
		assert_false(shown, "COUNTEREXAMPLE (base): the held lesson died with the old bar and is never said again")
	else:
		assert_eq(first, "", "the lesson waits for a free bar")
		assert_true(shown, "said once the new bar is free")
	# Either way the book itself still opens on the unread entry.
	var screen := CodexScreen.new()
	add_child_autofree(screen)
	screen.open_screen()
	assert_eq(screen._d_name.text, name, "Codex opens on the unread find")
	screen.close_screen()
	assert_eq(GameState.flags.get("codex_lesson"), "", "read")
	bar2.queue_free()


## Never twice: once said and read, a second find (even during another film) says nothing.
func test_lesson_is_said_once_across_films() -> void:
	var bar := _bar()
	await get_tree().process_frame
	var tracker := autofree(Achievements.new()) as Achievements
	GameState.stats["junk_removed"] = {"glass": 2}
	var n := 0
	for k: int in 30:
		n += 1 if _tick(tracker, _found(k)) != "" else 0
		await get_tree().process_frame
	GameState.stats["junk_removed"] = {"glass": 2, "metal": 3}
	Subtitles.film_hold(true)
	for k: int in 30:
		n += 1 if _tick(tracker, _found(k)) != "" else 0
		await get_tree().process_frame
	Subtitles.film_hold(false)
	for k: int in 30:
		n += 1 if _tick(tracker, []) != "" else 0
		await get_tree().process_frame
	assert_eq(n, 1, "one lesson in total")
	bar.queue_free()
