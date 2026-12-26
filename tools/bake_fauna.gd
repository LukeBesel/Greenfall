extends SceneTree
## Writes the animals' meshes (FaunaModels.IDS) into one file, so a load reads them on a loader
## thread instead of modelling them. Run it after a change to an animal; tests/test_fauna_baked.gd
## fails until you do:
##   godot --headless --path . -s tools/bake_fauna.gd


func _initialize() -> void:
	await process_frame  # the autoloads are in
	var models: GDScript = load("res://fauna/fauna_models.gd")
	# "-- ochre" writes that planet's own animals only; nothing named: every file.
	var only: PackedStringArray = OS.get_cmdline_user_args()
	if only.is_empty() or "shared" in only:
		_write(models, models.IDS, models.BAKED)
	for pid: String in load("res://core/planet_cfg.gd").ids(true):  # loaded now: named in the script it would compile before the autoloads are in
		var ids: Array = models.own_ids(pid)
		if not ids.is_empty() and (only.is_empty() or pid in only):
			_write(models, ids, models.OWN_BAKED % pid)
	quit()


func _write(models: GDScript, ids: Array, path: String) -> void:
	var all: Dictionary = {}
	for id: String in ids:
		all[id] = models.build(id)
	var file := Resource.new()
	file.set_meta("meshes", all)
	print("[bake] %d animals: %s" % [all.size(), error_string(ResourceSaver.save(file, path, ResourceSaver.FLAG_COMPRESS))])
