extends RefCounted
## F100: a game script as another branch would leave it, built in memory.
##
## build(source, patch) runs the system `patch` tool on a temporary copy of a script of this
## checkout, drops its class_name line (the global name stays with the real script) and compiles
## the result. The real file, the class cache and the project are untouched. A test can then run
## the same fixture through today's script and through the patched one and compare what they do.
##
## Returns null (and says why in `error`) when the patch tool is missing or the patch no longer
## applies: a caller must treat that as "not measured", never as a pass.

static var error: String = ""


static func build(source: String, patch_path: String, swaps: Dictionary = {}) -> GDScript:
	error = ""
	var src: String = ProjectSettings.globalize_path(source)
	var pat: String = ProjectSettings.globalize_path(patch_path)
	var out_path: String = OS.get_cache_dir().path_join("f100_variant_%d_%d.gd" % [OS.get_process_id(), Time.get_ticks_usec()])
	var output: Array = []
	var code: int = OS.execute("patch", ["--batch", "--quiet", "-o", out_path, src, pat], output, true)
	if code != 0 or not FileAccess.file_exists(out_path):
		error = "patch failed (%d) for %s: %s" % [code, patch_path, " ".join(output).strip_edges()]
		DirAccess.remove_absolute(out_path)
		DirAccess.remove_absolute(out_path + ".rej")
		return null
	var text: String = FileAccess.get_file_as_string(out_path)
	DirAccess.remove_absolute(out_path)
	return compile(text, swaps)


## The script of this checkout itself, compiled the same way (the control of a comparison).
static func plain(source: String, swaps: Dictionary = {}) -> GDScript:
	error = ""
	return compile(FileAccess.get_file_as_string(source), swaps)


## `swaps` (exact text -> replacement) is for the few lines that cannot compile without the global
## name: the copy is not the named class, so a line such as `inst = self`, where `inst` is typed
## with it, has to go. Keep them to lines the fixture never runs, and name them in the test.
static func compile(text: String, swaps: Dictionary = {}) -> GDScript:
	var lines: PackedStringArray = text.split("\n")
	for i: int in lines.size():
		if lines[i].begins_with("class_name "):
			lines[i] = "# " + lines[i]
			break
	var body: String = "\n".join(lines)
	for from: String in swaps:
		if not body.contains(from):
			error = "swap text not found: %s" % from.strip_edges()
			return null
		body = body.replace(from, str(swaps[from]))
	var script := GDScript.new()
	script.source_code = body
	var err: int = script.reload()
	if err != OK:
		error = "variant does not compile (error %d)" % err
		return null
	return script
