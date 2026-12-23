extends GutTest
## The last scene on Ochre (planet/planets/ochre/ochre_last_haul.gd) began 1.6 s after the press that
## ends the step, whatever was on screen by then: under the map or one of Juno's pages. It waits now, also
## for a Lumi who flew off from that screen.


class World extends Node:
	var orbit: SliceOrbit
	var launching := false
	var screen := false
	func any_modal_open() -> bool:
		return screen


class Orbit extends SliceOrbit:
	func set_input(_on: bool) -> void:
		pass


## Juno's page with the robots from above: the game runs on, and no menu counts as open.
class Page extends JunoHub:
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass


## The end of the chapter without its road and its truck.
class Haul extends OchreLastHaul:
	var stop: Variant = Transform3D()
	func _process(_delta: float) -> void:
		pass
	func _stop_frame() -> Variant:
		return stop


var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


func _at_the_garden() -> Haul:
	var w := World.new()
	add_child_autofree(w)
	var d := HomewardDirector.new()
	d.name = "HomewardDirector"
	d.world = w
	w.add_child(d)
	d.set_process(false)
	var page := Page.new()
	page.name = "JunoHub"
	w.add_child(page)
	var line := OchreLampLine.new()
	w.add_child(line)
	line.set_process(false)
	var haul := Haul.new()
	haul.line = line
	line.add_child(haul)
	return haul


func _film_runs(s: float) -> bool:
	var until: int = Time.get_ticks_msec() + int(s * 1000.0)
	while get_tree().get_nodes_in_group(StoryScene.FILMS).is_empty() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return not get_tree().get_nodes_in_group(StoryScene.FILMS).is_empty()


func test_it_waits_for_a_menu_or_the_map() -> void:
	var haul := _at_the_garden()
	var w: World = haul.line.get_parent()
	w.screen = true
	haul._farewell()
	assert_false(await _film_runs(3.0), "not under another screen")
	w.screen = false
	assert_true(await _film_runs(10.0), "it comes once that screen is closed")


func test_it_waits_for_junos_page() -> void:
	var haul := _at_the_garden()
	var juno := JunoHub.of(haul.line.get_parent())
	juno.is_open = true
	haul._farewell()
	assert_false(await _film_runs(3.0), "not under the page")
	juno.is_open = false
	assert_true(await _film_runs(10.0), "it comes once the page is closed")


func test_it_waits_for_lumi_to_come_back() -> void:
	var haul := _at_the_garden()
	haul.stop = null
	haul._farewell()
	assert_false(await _film_runs(3.0), "the truck stop is not there to be seen")
	haul.stop = Transform3D()
	assert_true(await _film_runs(10.0), "back at the truck stop")


## Back by rocket, the base's name stands over the picture for some seconds after touchdown.
func test_it_waits_for_the_name_of_the_base_after_a_landing() -> void:
	var haul := _at_the_garden()
	var w: World = haul.line.get_parent()
	w.orbit = autofree(Orbit.new())
	w.orbit.sites = autofree(OrbitSites.new())
	w.orbit.sites.hop = autofree(HubHop.new())
	w.orbit.sites.purpose = autofree(HubPurpose.new())
	var title := Control.new()
	w.add_child(title)
	w.orbit.sites.purpose._title = title
	haul._farewell()
	assert_false(await _film_runs(3.0), "not under the name")
	title.queue_free()
	assert_true(await _film_runs(10.0), "it comes once the name is gone")
