extends GutTest
## Godot 4.7.2 crashes when the layers of a mesh that stands in a lamp's light are changed and one of
## the two is freed (art/live_layers.gd). A save at Gantry Works crashed on every load on Low.
## Headless has no renderer that notes lamps, so this holds the rule: nothing changes layers live.

const SKIP: Array[String] = ["res://tests", "res://tools", "res://addons", "res://.godot", "res://art/live_layers.gd"]


func test_the_layers_change_and_the_mesh_shows_again() -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	add_child_autofree(mesh)
	LiveLayers.put(mesh, 0)
	assert_eq(mesh.layers, 0)
	assert_true(mesh.visible)
	LiveLayers.put(mesh, 5)
	assert_eq(mesh.layers, 5)
	var lamp := OmniLight3D.new()
	add_child_autofree(lamp)
	LiveLayers.shine_on(lamp, 3)
	assert_eq(lamp.light_cull_mask, 3)
	assert_true(lamp.visible)


## A cast such as `(node as MeshInstance3D).layers = x` or a node out of a list is a node that already
## stands in the world.
func test_nothing_in_the_world_changes_its_layers_directly() -> void:
	var direct := RegEx.create_from_string("(?m)^[^#\\n]*\\bas \\w+\\)\\.(?:layers|light_cull_mask)\\s*(?:[|&]?=)(?!=)[^\\n]*")
	var bad: Array[String] = []
	var files: Array[String] = []
	_scripts("res://", files)
	assert_gt(files.size(), 200, "the game's scripts were found")
	for path: String in files:
		for m: RegExMatch in direct.search_all(FileAccess.get_file_as_string(path)):
			bad.append("%s: %s" % [path, m.get_string().strip_edges()])
	assert_eq(bad, [] as Array[String], "use LiveLayers.put or LiveLayers.shine_on")


func _scripts(dir: String, out: Array[String]) -> void:
	for sub: String in DirAccess.get_directories_at(dir):
		var path := dir.path_join(sub)
		if not SKIP.has(path):
			_scripts(path, out)
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and not SKIP.has(dir.path_join(f)):
			out.append(dir.path_join(f))
