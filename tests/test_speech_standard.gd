extends GutTest
## Speech and hints that once had a look of their own (a tip floating over the beetle, the old TV's
## captions, the corner hint of a film) use the shared bar, prompt line and text size.

const Beetles := preload("res://planet/sites/scrap_beetles.gd")

var _subtitles: bool
var _hold: float
var _text: float


class World:
	extends Node
	var orbit: SliceOrbit


func before_each() -> void:
	_subtitles = Settings.subtitles_enabled
	_hold = Settings.subtitle_hold
	_text = Settings.text_scale
	Settings.subtitles_enabled = true
	Settings.subtitle_hold = 1.0


func after_each() -> void:
	Settings.subtitles_enabled = _subtitles
	Settings.subtitle_hold = _hold
	Settings.text_scale = _text


func _bar() -> Subtitles:
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	return bar


func test_the_beetle_tip_is_on_the_prompt_line_only_when_nothing_can_be_used() -> void:
	var world: World = autofree(World.new())
	world.orbit = autofree(SliceOrbit.new())
	assert_eq(HUD._field_prompt(world, ""), "", "no sites yet")
	world.orbit.sites = autofree(OrbitSites.new())
	assert_eq(HUD._field_prompt(world, ""), "", "no beetles yet")
	var bugs := Beetles.new()
	bugs.name = "ScrapBeetles"
	world.orbit.sites.add_child(bugs)
	bugs.tip = "~ Hold {scoop} to toss scrap"
	assert_eq(HUD._field_prompt(world, ""), bugs.tip)
	assert_eq(HUD._field_prompt(world, "pick_up"), "pick_up")


func test_the_tv_speaks_on_the_bar_and_gives_it_back() -> void:
	var bar := _bar()
	bar.queue_line("Look up, Lumi.", "wren")
	var tv := TvBroadcast.new()
	add_child_autofree(tv)
	tv.set_process(false)
	tv.start()
	assert_eq(str(bar._cur.get("speaker", "")), "tv")
	assert_false(tv._caption.visible, "said once")
	assert_true(Subtitles.film_holds_toasts)
	tv.close()
	assert_false(Subtitles.film_holds_toasts)
	var waiting: Array[Dictionary] = bar._queue.duplicate()
	waiting.append(bar._cur)
	assert_true(waiting.any(func(q: Dictionary) -> bool: return q.get("speaker") == "wren"), "WREN's line comes back")
	assert_false(waiting.any(func(q: Dictionary) -> bool: return q.get("speaker") == "tv"))


func test_the_tv_keeps_its_own_caption_without_subtitles() -> void:
	Settings.subtitles_enabled = false
	var bar := _bar()
	var tv := TvBroadcast.new()
	add_child_autofree(tv)
	tv.set_process(false)
	tv.start()
	assert_true(tv._caption.visible)
	assert_true(bar._cur.is_empty())
	tv.close()


func test_the_tv_waits_for_slow_readers() -> void:
	_bar()
	Settings.subtitle_hold = 2.0
	var tv := TvBroadcast.new()
	add_child_autofree(tv)
	tv.set_process(false)
	tv.start()
	assert_gt(tv._frame_s, TvBroadcast.FRAME_S)
	tv.close()


func test_corner_hints_are_white_with_larger_text() -> void:
	var label: Label = autofree(Label.new())
	Settings.text_scale = 1.0
	StoryPause.dress(label, 0.45)
	assert_almost_eq(label.get_theme_color("font_color").a, 0.45, 0.001)
	Settings.text_scale = 1.3
	StoryPause.dress(label, 0.45)
	assert_almost_eq(label.get_theme_color("font_color").a, 1.0, 0.001)
	assert_eq(label.grow_horizontal, Control.GROW_DIRECTION_BEGIN)
