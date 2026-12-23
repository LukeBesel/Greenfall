extends GutTest
## The last scene on Ochre waits for open screens (tests/test_ochre_last_haul.gd). It did not know
## Juno's page with the robots, which leaves the game running, nor the base's name after a landing:
## either lay over its first picture (planet/planets/ochre/ochre_last_haul.gd _may_film).


class World extends Node:
	var orbit: SliceOrbit


class Orbit extends SliceOrbit:
	func any_screen_open() -> bool:
		return false


## Juno's page with the robots from above, as far as others see it.
class Page extends JunoHub:
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass


## Lumi beside the garden.
class Haul extends OchreLastHaul:
	func _process(_delta: float) -> void:
		pass
	func _on_stop(_local: Vector3) -> Variant:
		return Transform3D(Basis(), line.land.focus.global_position)


func _at_the_garden() -> Haul:
	var w := World.new()
	add_child_autofree(w)
	w.orbit = autofree(Orbit.new())
	w.orbit.sites = autofree(OrbitSites.new())
	w.orbit.sites.hop = autofree(HubHop.new())
	w.orbit.sites.purpose = autofree(HubPurpose.new())
	var page := Page.new()
	page.name = "JunoHub"
	w.add_child(page)
	var lumi := Node3D.new()
	w.add_child(lumi)
	var line := OchreLampLine.new()
	line.land = autofree(OchreHinter.new())
	line.land.focus = lumi
	w.add_child(line)
	line.set_process(false)
	var haul := Haul.new()
	haul.line = line
	line.add_child(haul)
	assert_true(haul._may_film(), "nothing in the way")
	return haul


func test_it_waits_for_junos_page() -> void:
	var haul := _at_the_garden()
	var juno := JunoHub.of(haul.line.get_parent())
	juno.is_open = true
	assert_false(haul._may_film(), "not under the page")
	juno.is_open = false
	assert_true(haul._may_film(), "it comes once the page is closed")


func test_it_waits_for_the_name_of_the_base_after_a_landing() -> void:
	var haul := _at_the_garden()
	var w: World = haul.line.get_parent()
	var title := Control.new()
	w.add_child(title)
	w.orbit.sites.purpose._title = title
	assert_false(haul._may_film(), "not under the name")
	title.queue_free()
	assert_true(haul._may_film(), "it comes once the name is gone")
	w.orbit.sites.purpose = null
	assert_true(haul._may_film(), "nothing there that could show a name")
