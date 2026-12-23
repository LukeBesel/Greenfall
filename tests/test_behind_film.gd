extends GutTest
## A first start with the opening film: the loading screen waits only for what the film shows, and the world is
## made ready behind the film's space scenes (systems/behind_film.gd).

const FilmAudit := preload("res://tools/first_start/film.gd")

var _was: Array


func before_each() -> void:
	_was = [ShaderPreheat._ready, ShaderPreheat._behind, BehindFilm.on]


func after_each() -> void:
	ShaderPreheat._ready = _was[0]
	ShaderPreheat._behind = _was[1]
	BehindFilm.on = _was[2]


func test_the_list_knows_all_that_the_film_shows_in_space() -> void:
	var found: Dictionary = await FilmAudit.missing(self)
	assert_eq(found.keys(), [], "run tools/first_start/film.tscn -- --write")


func test_nothing_to_hide_without_a_film() -> void:
	BehindFilm.choose(false)
	assert_null(BehindFilm.begin(self))


func test_the_film_waits_at_the_cut_until_the_world_is_ready() -> void:
	ShaderPreheat._ready = false
	ShaderPreheat._behind = true
	BehindFilm.choose(true)
	var b := BehindFilm.begin(self)
	assert_not_null(b)
	assert_true(ShaderPreheat._behind, "what the film draws itself is finished first")
	for i: int in 600:
		if not ShaderPreheat._behind:
			break
		await get_tree().process_frame
	assert_false(ShaderPreheat._behind, "the pipelines may be made now")
	assert_true(b.hold(0.1))
	assert_null(b._note, "a short wait needs no word")
	assert_true(b.hold(1.0))
	assert_not_null(b._note)
	ShaderPreheat._ready = true
	for i: int in 600:
		if b.ready_now:
			break
		await get_tree().process_frame
	assert_true(b.ready_now)
	assert_false(b.hold(0.1), "the film goes on")
	assert_false(BehindFilm.on)
	b.free()


func test_the_film_stops_only_at_its_first_world_shot_or_for_a_skip() -> void:
	ShaderPreheat._ready = false
	BehindFilm.choose(true)
	var film := Intro.new()
	film._shots = Intro.timeline(Intro.load_table())
	film._fade = ColorRect.new()
	film._fade.color = Color(0, 0, 0, 0)
	add_child(film)
	film.set_process(false)
	film._behind = BehindFilm.begin(film)
	var last: int = film._shot_index("reentry")
	film._si = last - 1
	film._t = float(film._shots[last - 1]["t1"]) + 0.02
	assert_false(film._keep_out(0.02), "from one space shot to the next it goes on")
	film._si = last
	film._t = float(film._shots[last]["t1"]) - 0.5
	assert_false(film._keep_out(0.02))
	film._t = float(film._shots[last]["t1"]) + 0.02
	assert_true(film._keep_out(0.02), "not to the world yet")
	assert_almost_eq(film._t, float(film._shots[last]["t1"]), 0.001, "its clock stands")
	film._skip_asked = true
	for i: int in 30:
		film._keep_out(0.02)
	assert_almost_eq(film._fade.color.a, 1.0, 0.001, "a skip waits in black")
	film._fade.free()
	film.free()
	ShaderPreheat._ready = true
