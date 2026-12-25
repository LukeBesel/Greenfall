extends GutTest
## Lumi stands where the next stage of a late work becomes solid (systems/late/late_works.gd, _step_clear): he is put
## before its desk. From the second stage on the work of the stage before is still in the tree when the new one comes,
## so the engine gives the new one another name, and nobody was put anywhere.


class RideStage extends "res://tools/late_ride_test.gd":
	func _run() -> void:  # only its little round world
		pass


## The works without a planet's data: a desk is 6 m before the middle of its work.
class Works extends LateWorks:
	func _process(_delta: float) -> void:
		pass

	func desk(id: String) -> Transform3D:
		var at: Transform3D = (works[id]["root"] as Node3D).global_transform
		return Transform3D(at.basis, at * Vector3(0, 0, 6))


var _radius: float


func before_each() -> void:
	_radius = JunkCube.planet_radius


func after_each() -> void:
	JunkCube.planet_radius = _radius


## A floor 0.7 m high, as the Hanging Gardens have one.
func _slab() -> Node3D:
	var root := Node3D.new()
	root.name = "Late_gardens"
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(6, 2.7, 6)
	mi.mesh = box
	mi.position.y = 0.7 - box.size.y * 0.5
	root.add_child(mi)
	return root


func test_he_steps_out_of_every_stage_not_only_the_first() -> void:
	var stage := RideStage.new()
	JunkCube.planet_radius = stage.R
	add_child_autofree(stage)
	await stage._set_up(Vector3(0.3, 0.8, 0.4).normalized(), 0.7, true)
	var late := Works.new()
	late.world = stage.w
	stage.w.add_child(late)
	late.works = {"tower": {"root": null}, "gardens": {"root": null}}
	var dir: Vector3 = Vector3(-0.3, 0.8, 0.2).normalized()
	var frame := Transform3D(SphereMath.basis_from_up_fwd(dir, SphereMath.any_perpendicular(dir)), stage.surf.ground(dir))
	var lumi: Patch = stage.lumi
	lumi.set_physics_process(false)  # he stays where he was when it became solid
	for n: int in [1, 2, 3]:
		var old: Variant = late.works["gardens"]["root"]
		if old != null:
			(old as Node3D).queue_free()  # as _free does it: gone at the end of the frame
		var root: Node3D = _slab()
		late.add_child(root)
		root.global_transform = frame
		late.works["gardens"]["root"] = root
		lumi.global_position = frame.origin  # the old floor went for the film, he is on the ground
		SitePrefab.collision_for(root, root)
		await late._step_clear(root)
		var out: Vector3 = late.desk("gardens") * Vector3(0, 0, 2)
		assert_lt(lumi.global_position.distance_to(out), 0.3, "stage %d: he stands before the desk" % n)
		assert_false(late.blocked(lumi.global_position), "stage %d: and in nothing" % n)
