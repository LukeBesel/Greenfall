class_name TitleModels
## The title screen's models. The title loaded about sixty of them one after the other in a single
## frame: the loading picture stood still for 1.7 s on a fast Mac. fetch() reads their files on
## loader threads and makes their meshes on a worker first, so the title only has to place them.

## Placed one by one by ui/main_menu.gd _build_stage. One missing here only loads there, as before.
const PLACED: Array[String] = ["old_tyre", "can_rusted", "trashbag", "plastic_bottle_gallon", "cardboard_box_01",
	"Barrel_01", "rusted_wheel_rim_01", "metal_trash_can", "covered_car", "concrete_road_barrier", "street_lamp_01",
	"dead_tree_trunk", "utility_box_01", "flower_heliophila", "dandelion_01", "grass_medium_01"]
const LITTER_TRIS: int = 900  # ui/main_menu.gd _scatter_junk


## Behind the loading screen, before the title builds: `await TitleModels.fetch()`.
static func fetch() -> void:
	if not BuildBudget.active() or not BuildBudget.threads_ok():
		return
	if OrbitPreload._serial_imports(RenderingServer.get_current_rendering_driver_name(),
			RenderingServer.get_video_adapter_type(), RenderingServer.get_video_adapter_name()):
		return  # software drawing: many imports at once can stall the loading screen for good
	var litter := OrbitPreload._junk_ids()
	var ids: Array[String] = []
	for list: Variant in [PLACED, litter]:
		for id: String in list:
			if AssetLib.has_model(id) and not ids.has(id):
				ids.append(id)
	var paths := PackedStringArray()
	for id: String in ids:
		var path: String = AssetLib.MODEL_DIR % [id, id]
		if not AssetLib._meshes.has(id) and FileLine.ask(path):
			paths.append(path)
	var held: Array[Resource] = []  # until the meshes are made: a file let go is read again
	for path: String in paths:
		while FileLine.busy(path):
			if not BuildBudget.active():
				break
			await BuildBudget.pause("title models")
		held.append(FileLine.take(path))
	# Only the main thread may read a mesh back from the renderer (AssetLib.snapshot).
	for id: String in ids:
		await OrbitPreload.snapshot(id)
	var one := func(i: int) -> void:
		AssetLib.model_mesh(ids[i])
		if litter.has(ids[i]):
			AssetLib.model_mesh_lite(ids[i], LITTER_TRIS)
	var group := BuildBudget.add_group_task(one, ids.size(), "title meshes", 1)
	await BuildBudget.join_group(group, ids.size())
	OrbitPreload.done()


const HIDDEN: StringName = &"title_hidden"
const EACH: int = 4  # shown per frame


## Whatever draws in the title's stage waits out of sight. Lights and the sky stay.
static func hide_all(stage: Node) -> void:
	if not BuildBudget.active():
		return
	for n: Node in stage.get_children():
		if n is GeometryInstance3D and (n as Node3D).visible:
			(n as Node3D).visible = false
			n.set_meta(HIDDEN, true)


## A few more each frame, still behind the loading picture: the first frame with all of them made
## the renderer set up every model, shadow and shader at once.
static func show_in_turn(stage: Node) -> void:
	var shown: int = 0
	for n: Node in stage.get_children():
		if n.has_meta(HIDDEN):
			n.remove_meta(HIDDEN)
			(n as Node3D).visible = true
			shown += 1
			if shown % EACH == 0:
				await BuildBudget.pause("title shown")
