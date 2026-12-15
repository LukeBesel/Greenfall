extends GutTest
## [GF-057] "Junk surrounds every base right up to the landing spot." Prefab planets with
## far_pad_junk keep their far bases' junk to the 21 m landing pad's edge (OrbitPlanet.far_keep_out),
## as Verdance's towns do. Measured with `--far-pad-report` (clean cells within 60 m of a far pad:
## about 40 before, 1 after; nearest junk cell 16-19 m from the pad centre on all three planets).


func test_tidewell_rime_and_anvil_keep_junk_to_the_far_pads() -> void:
	for pid: String in ["tidewell", "rime", "anvil"]:
		assert_true(PlanetCfg.far_pad_junk(pid), pid)
		assert_false(PlanetCfg.uses_towns(pid), "%s builds its own prefab bases" % pid)


func test_ochre_and_verdance_keep_their_own_rule() -> void:
	assert_false(PlanetCfg.far_pad_junk("ochre"), "Ochre's raised ground disc would bury pieces: art first")
	assert_false(PlanetCfg.far_pad_junk("verdance"), "Verdance's towns do it through the start yard keep-out")


func test_default_far_yard_spots_stand_on_the_pad() -> void:
	# A prefab's default anchors (12 m clear core, as every Tidewell, Rime and Anvil hub uses) and
	# FarYard's spots near them lie inside the pad, so no junk piece or buried part lands on them.
	var r: float = maxf(12.0, 9.0)
	for p: Vector3 in [Vector3(r * 0.5, 0, r * 0.3), Vector3(-r * 0.5, 0, r * 0.3), Vector3(0, 0, r * 0.7), SitePrefab.default_pad(r)]:
		assert_lt(maxf(absf(p.x), absf(p.z)), YardKeepOut.PAD_HALF_M, "anchor %s on the pad" % str(p))
