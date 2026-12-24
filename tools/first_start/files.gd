extends SceneTree
## Writes data/first_files.json: what autoload/FirstPicture.gd reads while the scripts compile. Run it after
## a change to what the first world loads (tests/test_first_picture.gd says when):
##   godot --headless --path . -s tools/first_start/files.gd


func _initialize() -> void:
	await process_frame
	var preload_script: GDScript = load("res://planet/orbit_preload.gd")
	var files: PackedStringArray = preload_script.call("first_files")
	var f := FileAccess.open("res://data/first_files.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"_note": "Written by tools/first_start/files.gd", "files": files}, "\t") + "\n")
	f.close()
	print("[first-files] %d files" % files.size())
	quit()
