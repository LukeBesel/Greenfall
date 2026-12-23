extends Node
## Does the shader preparation know what the opening film's space scenes show? On a first start the loading
## screen waits for that and for the shaders alone; the world's pipelines are made while the film plays
## (systems/behind_film.gd). Builds the film's stage, plays every picture of its rehearsal and lists what the
## title's and the film's parts of data/shader_preheat.json lack:
##   godot --headless --path . res://tools/first_start/film.tscn [-- --write]
## tests/test_behind_film.gd runs the same check.

const Audit := preload("res://tools/scene_freezes/find_audit.gd")


func _ready() -> void:
	await get_tree().process_frame
	var found: Dictionary = await missing(self)
	for key: String in found:
		print("[film] %s%s %s" % ["" if found[key]["listed"] else "NOT LISTED ", key, (found[key]["formats"] as Dictionary).keys()])
	print("[film] %d shaders or vertex formats not prepared" % found.size())
	if "--write" in OS.get_cmdline_user_args():
		write(found)
	get_tree().quit(0 if found.is_empty() else 1)


## As find_audit.gd's: key of the list -> {"listed", "formats", "on", "item"}.
static func missing(host: Node) -> Dictionary:
	var listed: Dictionary = {}
	for item: Variant in ShaderPreheat._listed("title_") + ShaderPreheat._listed("film_"):
		listed[Audit._name_of(item)] = true
	var layouts: Dictionary = ShaderPreheat.film_layouts()
	var out: Dictionary = {}
	var loader := LoadingScreen.new()
	var r := FilmRehearsal.new()
	r._loader = loader
	host.add_child(r)
	r.set_process(false)
	while true:
		for g: Node in r._stage.find_children("*", "GeometryInstance3D", true, false) if is_instance_valid(r._stage) else []:
			Audit._look(g as GeometryInstance3D, "film", listed, layouts, out)
		if r._next >= r._plan.size():
			break
		r._process(0.0)
		await host.get_tree().process_frame
	r.free()
	loader.free()
	return out


static func write(found: Dictionary) -> void:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ShaderPreheat.LIST))
	for key: String in found:
		var item: Variant = found[key]["item"]
		if not found[key]["listed"]:
			var part: String = "film_codes" if key.begins_with("code ") else ("film_shaders" if item is String else "film_materials")
			(list.get_or_add(part, []) as Array).append(item)
		if not (found[key]["formats"] as Dictionary).is_empty():
			(list.get_or_add("film_layouts", {}).get_or_add(ShaderPreheat._key(item), []) as Array).append_array((found[key]["formats"] as Dictionary).keys())
	var f := FileAccess.open(ShaderPreheat.LIST, FileAccess.WRITE)
	f.store_string(JSON.stringify(list, "\t") + "\n")
