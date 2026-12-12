extends GutTest
## Homecoming and CradleAnswers mark themselves with a static `playing` flag that other systems
## wait on (CoreCharge._quiet, HomewardDirector, the autoplay). Statics outlive the scene: a quit
## to the title in the middle of either left the flag set, so after Continue the Bloom Core beats
## never played again and Homecoming.play() returned at once, until the game was restarted.


func after_each() -> void:
	Homecoming.playing = false
	CradleAnswers.playing = false


func test_homecoming_leaving_the_tree_mid_play_releases_the_flag() -> void:
	var h := Homecoming.new()
	add_child(h)
	h.mark_playing()
	assert_true(Homecoming.playing, "playing while it runs")
	h.free()
	assert_false(Homecoming.playing, "released when the scene goes (quit to title)")


func test_cradle_answers_leaving_the_tree_mid_play_releases_the_flag() -> void:
	var c := CradleAnswers.new()
	add_child(c)
	c.mark_playing()
	assert_true(CradleAnswers.playing, "playing while it runs")
	c.free()
	assert_false(CradleAnswers.playing, "released when the scene goes (quit to title)")


func test_a_bystander_leaving_does_not_release_another_ones_flag() -> void:
	var a := Homecoming.new()
	var b := Homecoming.new()
	add_child(a)
	add_child(b)
	a.mark_playing()
	b.free()
	assert_true(Homecoming.playing, "the one that is playing still holds it")
	a.free()
	assert_false(Homecoming.playing)
