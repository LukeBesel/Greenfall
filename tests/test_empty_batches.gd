extends GutTest
## A town-wide batch with nothing in it is hidden (it costs its draws all the same) and shows with
## its first piece.


func test_a_bin_batch_shows_with_its_first_piece() -> void:
	var street: StreetFurniture = autofree(StreetFurniture.new())
	street.town_r = 60.0
	var b := KitMesh.Builder.new(1, {}, "broken")
	b.box("paint:#141416", Vector3.ONE, Transform3D.IDENTITY, 0.01)
	var mm := street._bin_batch("Spills", b, 3)
	var view := street.get_node("Spills") as MultiMeshInstance3D
	street._show_count(mm, 0)
	assert_false(view.visible)
	street._show_count(mm, 2)
	assert_true(view.visible)
	assert_eq(mm.visible_instance_count, 2)
	street._show_count(mm, 0)
	assert_false(view.visible)
