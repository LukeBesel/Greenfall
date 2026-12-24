extends GutTest
## Each area's recorded sounds (data/sounds/*.json, audio/area_sounds.gd): every file is there and is
## what plays, none is left over, no name is used twice, and each area lists where its sounds are from.


func _areas() -> Dictionary:
	var out: Dictionary = {}
	for file: String in DirAccess.get_files_at(AreaSounds.DIR):
		if file.get_extension() == "json":
			out[file.get_basename()] = JSON.parse_string(FileAccess.get_file_as_string(AreaSounds.DIR.path_join(file)))
	return out


func test_every_file_is_there_and_is_what_plays() -> void:
	for area: String in _areas():
		var data: Dictionary = _areas()[area]
		for sound: String in data["sounds"]:
			assert_true(Audio.has_sound(sound), sound)
			var takes: Array = Audio.streams_of(sound)
			assert_eq(takes.size(), (data["sounds"][sound] as Array).size(), sound)
			for k: int in takes.size():
				assert_eq((takes[k] as AudioStream).resource_path, AreaSounds.FILES + str(data["sounds"][sound][k]))
				assert_eq((takes[k] as AudioStreamOggVorbis).loop, sound in (data["loops"] as Array), sound)


func test_no_name_is_used_twice_and_no_file_is_left_over() -> void:
	var seen: Dictionary = {}
	for area: String in _areas():
		var used: Array = []
		for sound: String in _areas()[area]["sounds"]:
			assert_false(seen.has(sound), "%s is in %s and %s" % [sound, area, seen.get(sound, "")])
			seen[sound] = area
			used.append_array(_areas()[area]["sounds"][sound])
		for file: String in ResourceLoader.list_directory(AreaSounds.FILES + area):
			assert_has(used, area + "/" + file)


func test_every_area_names_its_sources() -> void:
	for area: String in _areas():
		assert_true(FileAccess.file_exists("res://docs/sounds/%s.md" % area), area)
