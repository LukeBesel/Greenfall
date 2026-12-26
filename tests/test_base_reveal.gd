extends GutTest
## [h4] A new base level shows what it changed once the workbench is closed (systems/camp/base_reveal.gd).


class World:
	extends Node3D
	var orbit: Object
	var patch: Node3D
	var modal: bool = true

	func any_modal_open() -> bool:
		return modal


class Orbit:
	extends RefCounted
	var globe: Object


class Globe:
	extends RefCounted
	var site_manager: SiteManager


var w: World
var site: SitePrefab
var yard: Node3D


func before_each() -> void:
	w = World.new()
	add_child_autofree(w)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	var sm := SiteManager.new()
	sm.set_process(false)
	w.add_child(sm)
	site = SitePrefab.new()
	w.add_child(site)
	yard = Node3D.new()
	site.add_child(yard)
	site.content = yard
	site.is_built = true
	sm.prefabs = [site]
	var g := Globe.new()
	g.site_manager = sm
	w.orbit = Orbit.new()
	w.orbit.globe = g


func _piece(at: Vector3, size: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = at
	yard.add_child(m)
	return m


func test_new_pieces_wait_for_the_screen_then_rise_and_end_as_they_were() -> void:
	var old := _piece(Vector3(5, 1, 0), Vector3(1, 2, 1))
	var show := BaseReveal.begin(w)
	var crate := _piece(Vector3(0, 1, -8), Vector3(1, 2, 1))
	crate.scale = Vector3(1.5, 1.5, 1.5)
	var house := _piece(Vector3(0, 5, -20), Vector3(8, 10, 8))
	show.show_change("Workshop")
	show._process(0.1)
	assert_null(w.get_node_or_null("MachineReveal"), "nothing plays behind the workbench")
	w.modal = false
	show._process(0.1)
	var named := w.get_node_or_null("MachineReveal") as MachineReveal
	assert_not_null(named)
	assert_eq(named.label_text, "Workshop")
	assert_lt(crate.scale.y, 0.1, "the new crate rises")
	assert_eq(house.scale, Vector3.ONE, "a house never grows out of the ground")
	assert_eq(old.scale, Vector3.ONE, "what stood stays")
	for k: int in 40:
		show._process(0.1)
	assert_almost_eq(crate.scale, Vector3.ONE * 1.5, Vector3.ONE * 0.001)
	assert_true(show.is_queued_for_deletion())


func test_a_yard_built_anew_shows_only_what_differs() -> void:
	_piece(Vector3(5, 1, 0), Vector3(1, 2, 1))
	var show := BaseReveal.begin(w)
	yard.free()
	yard = Node3D.new()
	site.add_child(yard)
	site.content = yard
	var same := _piece(Vector3(5, 1, 0), Vector3(1, 2, 1))
	var fresh := _piece(Vector3(-6, 1, 0), Vector3(1, 2, 1))
	site.is_built = false
	w.modal = false
	show.show_change("Depot")
	show._process(0.1)
	assert_false(show._live, "waits for the yard")
	site.is_built = true
	show._process(0.1)
	assert_eq(same.scale.y, 1.0)
	assert_lt(fresh.scale.y, 0.1)
	show.free()
	assert_eq(fresh.scale.y, 1.0, "cut short: left standing")


## Ochre and Anvil build their yard anew at every level: bought at once, the second one finds no yard.
func test_two_levels_at_once_show_the_last_name_and_all_that_is_new() -> void:
	_piece(Vector3(5, 1, 0), Vector3(1, 2, 1))
	var first := BaseReveal.begin(w)
	yard.free()
	site.content = null
	site.is_built = false
	first.show_change("Workshop")
	var second := BaseReveal.begin(w)
	assert_not_null(second, "the second level has its show too")
	if second == null:
		return
	second.show_change("Depot")
	assert_true(first.is_queued_for_deletion(), "one show for both")
	assert_false(first.is_processing(), "and not one more frame with the first name")
	yard = Node3D.new()
	site.add_child(yard)
	site.content = yard
	var same := _piece(Vector3(5, 1, 0), Vector3(1, 2, 1))
	var fresh := _piece(Vector3(-6, 1, 0), Vector3(1, 2, 1))
	site.is_built = true
	w.modal = false
	second._process(0.1)
	assert_eq((w.get_node_or_null("MachineReveal") as MachineReveal).label_text, "Depot")
	assert_eq(same.scale.y, 1.0, "what stood before the first level is not new")
	assert_lt(fresh.scale.y, 0.1)


func test_a_level_without_new_pieces_still_has_its_moment() -> void:
	w.modal = false
	var show := BaseReveal.begin(w)
	show.show_change("Garden Yard")
	show._process(0.1)
	assert_not_null(w.get_node_or_null("MachineReveal"))


func test_no_base_no_show() -> void:
	assert_null(BaseReveal.begin(null))
	assert_null(BaseReveal.begin(autofree(Node3D.new())))


func test_the_light_never_stands_in_the_lens() -> void:
	var eye := Vector3(0, 3, 8)
	var bench := Vector3(0, 0, -2)
	var near_lens: Array[Vector3] = [Vector3(3, 0, 4)]
	assert_eq(BaseReveal.lead(near_lens, Vector3.ZERO, Vector3.FORWARD, eye, bench), bench)
	var both: Array[Vector3] = [Vector3(3, 0, 4), Vector3(9, 0, 0), Vector3(1, 0, -12)]
	assert_eq(BaseReveal.lead(both, Vector3.ZERO, Vector3.FORWARD, eye, bench), Vector3(1, 0, -12), "the one in view")
	var aside: Array[Vector3] = [Vector3(20, 0, 6)]
	assert_eq(BaseReveal.lead(aside, Vector3.ZERO, Vector3.FORWARD, eye, bench), bench, "not where nobody looks")


class HeardReveal extends MachineReveal:
	var cues := 0

	func _cue() -> void:
		cues += 1


func test_the_trail_and_its_sound_wait_for_the_view_and_resume_once() -> void:
	var trail := HeardReveal.new()
	w.add_child(trail)  # bought at the workbench
	trail._process(1.0)
	assert_eq(trail.cues, 0)
	assert_eq(trail._t, 0.0)
	w.modal = false
	trail._process(0.25)
	assert_eq(trail.cues, 1)
	var alpha := trail._label.modulate.a
	w.modal = true
	trail._process(MachineReveal.LIFE)
	w.modal = false
	var film := Node.new()
	w.add_child(film)
	film.add_to_group(StoryScene.FILMS)
	trail._process(MachineReveal.LIFE)
	film.free()
	assert_false(trail.is_queued_for_deletion())
	assert_eq(trail._t, 0.25)
	assert_eq(trail._label.modulate.a, alpha)
	trail._process(0.25)
	assert_eq(trail._t, 0.5)
	assert_eq(trail.cues, 1, "hearing the first moment once is enough")
	trail._process(MachineReveal.LIFE - 0.5)
	assert_true(trail.is_queued_for_deletion())


func test_a_second_light_stays_quiet_on_return() -> void:
	var light := HeardReveal.new()
	light._quiet = true
	w.add_child(light)
	light._process(0.5)
	w.modal = false
	light._process(0.5)
	assert_eq(light.cues, 0)
	assert_eq(light._t, 0.5)
