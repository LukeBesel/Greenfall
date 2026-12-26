extends GutTest
## Lists that only ever grew in a long session, and work that grew with every hex ever cleaned.
## (tools/soak finds them on real saves.)

class AskedField extends HexField:
	var asked: int = 0

	func hex_count() -> int:
		return hex_water.size()

	func is_water(id: int) -> bool:
		asked += 1
		return hex_water[id] == 1

class Place extends Node:
	var field: HexField
	var hex_levels: HexLevels


func test_a_crew_forgets_the_hexes_it_may_try_again() -> void:
	var crew := SphereCrew.new()
	crew._t = 100.0
	for c: int in 500:
		crew._skip[c] = 40.0
	crew._skip[900] = 101.0
	crew._rest_search(0, "clean", 60.0)
	assert_eq(crew._skip, {900: 101.0}, "only the one still waiting")
	assert_eq(float(crew._empty_work[0]["clean"]), 101.0, "and the search waits for it, as before")
	crew.free()


func test_shapes_of_every_size_do_not_pile_up() -> void:
	KitMesh.clear_cache()
	var first: Array = KitMesh.bevel_box(Vector3(1, 1, 1))
	KitMesh._prim_verts = KitMesh.PRIM_VERTS + 1  # as after a dozen bases
	KitMesh.bevel_box(Vector3(2, 1, 1))
	assert_eq(KitMesh._prims.size(), 1, "the old ones are let go")
	assert_lt(KitMesh._prim_verts, 1000, "and the count starts over")
	assert_eq(KitMesh.bevel_box(Vector3(1, 1, 1)), first, "a shape asked for again is the same")
	KitMesh.clear_cache()


func test_the_album_counts_finished_hexes_only_when_it_can_matter() -> void:
	var hub: int = GameState.current_hub
	var was: Variant = GameState.flags.get("album")
	GameState.flags["album"] = {}
	var w: Place = autofree(Place.new())
	var f := AskedField.new()
	f.hex_water.resize(100)
	f.hex_hub.resize(100)
	w.field = f
	w.hex_levels = autofree(HexLevels.new())
	w.hex_levels.sparse = true
	var album: PhotoAlbum = autofree(PhotoAlbum.new())
	album.world = w
	for h: int in 24:
		w.hex_levels.levels[h] = HexLevels.MAX_LEVEL
	assert_eq(album._thriving_share(), 0.0, "24 of 100 cannot be a quarter")
	assert_eq(f.asked, 0, "so none of them is looked at")
	w.hex_levels.levels[24] = 1
	assert_almost_eq(album._thriving_share(), 0.24, 0.001, "one that is not finished does not count")
	w.hex_levels.levels[24] = HexLevels.MAX_LEVEL
	assert_almost_eq(album._thriving_share(), 0.25, 0.001)
	assert_true("thriving" in PhotoAlbum.reached(0.0, album._thriving_share(), 1), "the picture is due")
	PhotoAlbum.entry(hub)["thriving"] = "x.jpg"
	f.asked = 0
	album._thriving_share()
	assert_eq(f.asked, 0, "and once it is taken nothing is counted")
	if was == null:
		GameState.flags.erase("album")
	else:
		GameState.flags["album"] = was
