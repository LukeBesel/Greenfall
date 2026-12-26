extends GutTest
## The goal card on the way to a base: out on the land the walk is measured from where Lumi stands. It took
## the rocket every time there, and sent him 5 km back although the base was 1 km ahead (Anvil).


class Card extends Objectives:
	var lumi: Patch

	func _patch() -> Patch:
		return lumi


class Pads extends SiteManager:
	func pad_xf(i: int) -> Transform3D:
		return Transform3D(Basis.IDENTITY, Vector3(1000.0 * i, 0.0, 0.0))


var card: Card
var sites: OrbitSites


func before_each() -> void:
	card = autofree(Card.new())
	card.lumi = autofree(Patch.new())
	add_child(card.lumi)
	card.lumi.set_process(false)
	card.lumi.set_physics_process(false)
	sites = autofree(OrbitSites.new())
	sites.sm = autofree(Pads.new())
	sites.sm.sites = [{}, {}, {}]
	sites.purpose = autofree(HubPurpose.new())


func test_in_a_base_the_way_begins_at_its_pad() -> void:
	sites.purpose.site = 2
	card.lumi.global_position = Vector3(2040.0, 0.0, 30.0)
	assert_eq(card._back_start(sites), Vector3(2000.0, 0.0, 0.0))


func test_out_on_the_land_it_begins_where_he_stands_and_moves_in_steps() -> void:
	sites.purpose.site = -1
	card.lumi.global_position = Vector3(500.0, 0.0, 0.0)
	assert_eq(card._back_start(sites), Vector3(500.0, 0.0, 0.0))
	card.lumi.global_position = Vector3(500.0 + Objectives.BACK_STEP_M * 0.9, 0.0, 0.0)
	assert_eq(card._back_start(sites), Vector3(500.0, 0.0, 0.0), "no new search at every step")
	card.lumi.global_position = Vector3(500.0 + Objectives.BACK_STEP_M * 1.1, 0.0, 0.0)
	assert_eq(card._back_start(sites), card.lumi.global_position)
