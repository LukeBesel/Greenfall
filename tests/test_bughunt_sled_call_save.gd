extends GutTest
## Bug hunt, 23 Dec: a save made while a called hover-sled is still flying in (autosave, quit, focus
## lost in those 2.4 s) kept the spot in the air: after Continue the sled hung 12 m up in the sky,
## out of E's reach. The save keeps where it is going to land.
## The whole round trip in the real game: tools/bughunt/boost_probe.gd (write, then read).


func _sites() -> OrbitSites:
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.sled = add_child_autofree(HoverSled.new())
	var c := SledCall.new()
	c.name = "SledCall"
	c.sites = sites
	sites.add_child(c)
	return sites


func test_a_save_in_mid_call_keeps_the_landing_spot() -> void:
	var sites := _sites()
	var c: SledCall = sites.get_node("SledCall")
	var ground := Transform3D(Basis(), Vector3(0, 500, 0))
	sites.sled.global_transform = Transform3D(Basis(), Vector3(20, 512, 0))  # on its way down
	c.flying = true
	c._to = ground
	assert_eq(sites.sled_rest().origin, ground.origin, "in flight: the save holds where it lands, not the sky")
	c.flying = false
	sites.sled.global_transform = ground
	assert_eq(sites.sled_rest().origin, ground.origin, "parked: where it stands")
	sites.sled.global_position = Vector3(0, 500, 30)
	assert_eq(sites.sled_rest().origin, Vector3(0, 500, 30), "moved since (ridden, parked again): the new spot")
