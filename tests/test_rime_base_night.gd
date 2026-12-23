extends GutTest
## A Rime base follows the sky's night (planet/planets/rime/rime_site.gd): its crevasses light up and
## its bare ice roughens. The shader could do it, but nothing on the globe ever told a base.


class World:
	extends Node3D
	var sky_director: SkyDirector


func test_a_base_hears_that_night_fell_and_that_day_came() -> void:
	var w := World.new()
	w.sky_director = autofree(SkyDirector.new())
	w.sky_director.daylight = 0.0
	add_child_autofree(w)
	var holder := Node3D.new()
	w.add_child(holder)
	var s: RimeHubSite = RimeHubSite.place("hub_melt", holder)
	assert_eq(float(s.ground_mat.get_shader_parameter("night")), 1.0, "built at night")
	w.sky_director.daylight = 1.0
	(s.get_node("NightWatch") as Timer).timeout.emit()
	assert_eq(float(s.ground_mat.get_shader_parameter("night")), 0.0, "day came")


func test_a_base_without_a_sky_stays_as_it_is() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var s: RimeHubSite = RimeHubSite.place("hub_melt", holder)
	s.set_night(0.5)
	(s.get_node("NightWatch") as Timer).timeout.emit()
	assert_eq(float(s.ground_mat.get_shader_parameter("night")), 0.5)
