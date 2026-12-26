extends GutTest
## Lumi is in the photo, whatever the camera left out before.


class Pilot extends Node3D:
	var model: PatchModel


class Yard extends Node3D:
	var patch: Pilot


func after_each() -> void:
	get_tree().paused = false
	get_tree().root.disable_3d = false


func test_photo_mode_shows_lumi_when_the_camera_had_hidden_him(hidden: bool = use_parameters([true, false])) -> void:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.patch = Pilot.new()
	yard.add_child(yard.patch)
	yard.patch.model = PatchModel.new()
	yard.patch.add_child(yard.patch.model)
	# SphereCam does this with a wall right behind him, and in the lens view.
	yard.patch.model.visible = not hidden
	var photo := PhotoMode.new()
	photo.world = yard
	add_child_autofree(photo)
	photo.open()
	assert_true(photo.is_open)
	assert_true(yard.patch.model.is_visible_in_tree(), "Lumi stands in the photo")
	photo.close()
	assert_eq(yard.patch.model.visible, not hidden, "the camera decides again afterwards")
