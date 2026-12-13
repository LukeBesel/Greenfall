extends GutTest
## [v12load] Headless (the dummy renderer) no game path makes rendering resources on another thread
## while the main thread makes its own: in Godot 4.7 that renderer's mesh, material and texture
## owners are not thread-safe, and meshes made on two threads at once could share a slot (one dead
## RID: the save round trip failed now and then in the town build, SCRIPT ERROR in AssetLib.lite).
## BuildBudget.threads_ok() says so; tools/rid_race_stress.tscn shows the fault itself.


func after_each() -> void:
	BuildBudget.end()


func test_headless_says_no_threads() -> void:
	assert_eq(DisplayServer.get_name(), "headless")
	assert_false(BuildBudget.threads_ok(), "the dummy renderer's resource owners are not thread-safe")


func test_globe_preload_requests_nothing_on_threads() -> void:
	assert_eq(OrbitPreload.start(), 0, "no model file on a loader thread")
	for id: String in OrbitPreload.model_ids():
		var path: String = AssetLib.MODEL_DIR % [id, id]
		assert_ne(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_IN_PROGRESS, path)
	await OrbitPreload.finish()


func test_only_software_vulkan_uses_serial_scene_imports() -> void:
	var gpu := RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	var cpu := RenderingDevice.DEVICE_TYPE_CPU
	assert_true(OrbitPreload._serial_imports("vulkan", cpu, "CPU"))
	assert_true(OrbitPreload._serial_imports("vulkan", gpu, "llvmpipe (LLVM 19.1.7)"))
	assert_true(OrbitPreload._serial_imports("vulkan", gpu, "SwiftShader"))
	assert_false(OrbitPreload._serial_imports("vulkan", gpu, "Radeon"))
	assert_false(OrbitPreload._serial_imports("opengl3", cpu, "llvmpipe"))
	assert_false(OrbitPreload._serial_imports("d3d12", gpu, "GeForce"))


func test_serial_imports_are_held_once_even_when_warm_is_skipped() -> void:
	var original_held := OrbitPreload._held
	var original_queue := OrbitPreload._serial
	OrbitPreload._held = []
	OrbitPreload._serial = PackedStringArray()
	var path: String = AssetLib.MODEL_DIR % ["can_rusted", "can_rusted"]
	# The scene may already be resident in the long-running suite.
	OrbitPreload._serial.append(path)
	OrbitPreload._queue(path, true)
	assert_eq(OrbitPreload._serial.size(), 1)
	await OrbitPreload.finish()
	assert_true(OrbitPreload._serial.is_empty())
	assert_eq(OrbitPreload._held.size(), 1)
	assert_true(OrbitPreload._held.front() is PackedScene)
	OrbitPreload._queue(path, true)
	assert_true(OrbitPreload._serial.is_empty(), "a held scene needs no second import")
	OrbitPreload._held = original_held
	OrbitPreload._serial = original_queue


func test_continue_only_skips_title_junk_with_a_complete_mesh() -> void:
	var meshes := AssetLib._meshes
	AssetLib._meshes = {"can_rusted": BoxMesh.new(), "dandelion_01": BoxMesh.new()}
	var entries := ["lite:can_rusted@900", "can_rusted", "dandelion_01", "trashbag"]
	var cached := OrbitPreload._cached_junk(entries)
	assert_true(cached.has("can_rusted"), "the title's flattened mesh can supply another LOD")
	assert_false(cached.has("trashbag"), "missing junk still gets a source request")
	assert_false(cached.has("dandelion_01"), "a plant may need separate variants")
	entries.append("part:can_rusted::handle")
	assert_true(OrbitPreload._cached_junk(entries).is_empty(), "named parts need their source even after a full-mesh request")
	AssetLib._meshes = meshes


func test_landmarks_outside_the_preload_list_reuse_the_snapshotted_surfaces() -> void:
	var id := "old_military_compressor"
	var path := AssetLib.MODEL_DIR % [id, id]
	var cached := ResourceLoader.has_cached(path)
	var snapped := OrbitPreload._snapped
	var surfaces := AssetLib._surf
	var meshes := AssetLib._meshes
	OrbitPreload._snapped = {}
	AssetLib._surf = {}
	AssetLib._meshes = {}
	await OrbitPreload.snapshot(id)
	assert_true(ResourceLoader.has_cached(path), "the next reader needs no second disk load")
	var scene: PackedScene = load(path)
	var weak: WeakRef = weakref(scene)
	var root := scene.instantiate()
	var found: Array = []
	AssetLib._collect(root, Transform3D.IDENTITY, found)
	assert_false(found.is_empty())
	for entry: Dictionary in found:
		var mesh := (entry["mi"] as MeshInstance3D).mesh
		assert_true(AssetLib._surf.has(mesh.get_rid().get_id()))
	root.free()
	scene = null
	await OrbitPreload.snapshot(id)
	assert_eq(OrbitPreload._snapped.size(), 1)
	OrbitPreload.done()
	assert_true(OrbitPreload._snapped.is_empty())
	assert_true(AssetLib._surf.is_empty())
	if not cached:
		assert_null(weak.get_ref(), "the temporary scene is released after the loader")
	OrbitPreload._snapped = snapped
	AssetLib._surf = surfaces
	AssetLib._meshes = meshes


func test_fetch_leaves_the_load_to_the_main_thread() -> void:
	BuildBudget.begin(get_tree())
	var path: String = AssetLib.MODEL_DIR % [CityView.APT, CityView.APT]
	var r: Resource = await BuildBudget.fetch(path)
	assert_null(r, "the caller's own load() does it")
	assert_eq(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "never requested")


func test_mesh_task_runs_on_the_main_thread() -> void:
	BuildBudget.begin(get_tree())
	var box: Array = [-1]
	var work := func() -> void:
		box[0] = OS.get_thread_caller_id()
	await BuildBudget.run_mesh_task(work, "test")
	assert_eq(box[0], OS.get_main_thread_id())
