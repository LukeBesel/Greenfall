extends SceneTree
## Writes the animals' meshes (FaunaModels.IDS) into one file, so a load reads them on a loader
## thread instead of modelling them. Run it after a change to an animal; tests/test_fauna_baked.gd
## fails until you do:
##   godot --headless --path . -s tools/bake_fauna.gd


func _initialize() -> void:
	await process_frame  # the autoloads are in
	var models: GDScript = load("res://fauna/fauna_models.gd")
	var all: Dictionary = {}
	for id: String in models.IDS:
		all[id] = models.build(id)
	var file := Resource.new()
	file.set_meta("meshes", all)
	print("[bake] %d animals: %s" % [all.size(), error_string(ResourceSaver.save(file, models.BAKED, ResourceSaver.FLAG_COMPRESS))])
	quit()
