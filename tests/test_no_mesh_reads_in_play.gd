extends GutTest
## Reading a mesh, a MultiMesh or a picture back from the graphics card makes the game wait for it:
## about 30 ms on every frame that did it, over a second in a grown town. So nothing a frame or a
## tick runs may do it. This follows the calls inside each script from _process and _physics_process
## (not from one script into another). Read once and keep the answer, or do it while loading.

const READS: String = "\\b(surface_get_arrays|surface_get_blend_shape_arrays|get_faces|get_mesh_arrays|generate_triangle_mesh|create_trimesh_shape|create_convex_shape|create_outline|create_from_surface|mesh_get_surface|mesh_surface_get_arrays|multimesh_get_buffer|get_image|surf_arrays|surf_lods)\\s*\\("
const STARTS: Array[String] = ["_process", "_physics_process", "_integrate_forces", "_draw"]
const SKIP: Array[String] = ["res://tests", "res://tools", "res://addons", "res://.godot"]
## "file::function": why it may.
const ALLOWED: Dictionary[String, String] = {
	"art/kit/kit_lineup.gd::_process": "only when a developer option asks for a picture",
	"autoload/DevHooks.gd::save_viewport": "only when a developer option asks for a picture",
	"planet/planets/anvil/finish_preview.gd::_process": "only when a developer option asks for a picture",
	"planet/planets/rime/finish_preview.gd::_after_picture": "only when a developer option asks for a picture",
	"planet/planets/rime/rime_finish.gd::_probe": "only when a developer option asks for a picture",
	"planet/planets/rime/rime_finish.gd::_stills": "only when a developer option asks for a picture",
	"planet/sites/bld_watch.gd::_burst": "only when a developer option asks for a picture",
	"planet/sites/sphere_litter.gd::_process": "only when a developer option asks for a picture",
	"scenes/story_preview.gd::_process": "only when a developer option asks for a picture",
	"story/finish/verdance_finish_preview.gd::_process": "only when a developer option asks for a picture",
	"systems/perf_split.gd::_report": "only when a developer option asks for a picture",
	"ui/loading_screen.gd::_dev_shot": "only when a developer option asks for a picture",
	"ui/loading_screen.gd::_handover_capture": "only when a developer option asks for a picture",
	"ui/photo_mode.gd::capture": "the player takes a photo",
	"systems/extras/album.gd::_read_back": "an album picture, read without waiting where the card can",
	"planet/lumi_lod.gd::_coarse": "only when Lumi's look changes",
	"planet/sites/orbit_sites.gd::_sync_rocket_obstacle": "a solid's faces, kept in memory, not a drawn mesh",
	"ui/globe_view.gd::_mesh_hit": "once per mesh a sight line meets, then kept",
}


func test_no_frame_or_tick_reads_from_the_graphics_card() -> void:
	var files: Array[String] = []
	_scripts("res://", files)
	assert_gt(files.size(), 200, "the game's scripts were found")
	var bad: Array[String] = []
	for path: String in files:
		for found: String in reads_in_play(FileAccess.get_file_as_string(path)):
			var where: String = "%s::%s" % [path.trim_prefix("res://"), found.get_slice(" ", 0)]
			if not ALLOWED.has(where):
				bad.append("%s (%s)" % [where, found])
	assert_eq(bad, [] as Array[String], "\n".join(bad))


func test_it_finds_a_read_two_calls_down_and_leaves_a_build_alone() -> void:
	var src: String = "func _ready():\n\tbuild()\nfunc build():\n\tvar a = m.surface_get_arrays(0)\nfunc _process(d):\n\tdrain()\nfunc drain():\n\tcount()\nfunc count():\n\tm.get_faces()  # x\n"
	assert_eq(reads_in_play(src), ["count from _process"] as Array[String])
	assert_eq(reads_in_play("func _process(d):\n\tpass  # m.get_faces()\n"), [] as Array[String])


## "function from start" for each function that reads and that a frame or a tick reaches.
static func reads_in_play(src: String) -> Array[String]:
	var out: Array[String] = []
	var read := RegEx.create_from_string(READS)
	if read.search(src) == null:
		return out
	var head := RegEx.create_from_string("^(?:static )?func (\\w+)")
	var call_ := RegEx.create_from_string("(?<![\\w.])(?:self\\.)?(\\w+)\\s*\\(")
	var body: Dictionary[String, String] = {}
	var now: String = ""
	for line: String in src.split("\n"):
		var h: RegExMatch = head.search(line)
		if h:
			now = h.get_string(1)
			body[now] = ""
		elif line != "" and not line.begins_with("\t") and not line.begins_with("#"):
			now = ""
		elif now != "":
			body[now] += line.get_slice("#", 0) + "\n"
	for start: String in STARTS:
		var todo: Array[String] = [start]
		var seen: Dictionary[String, bool] = {}
		while not todo.is_empty():
			var f: String = todo.pop_back()
			if seen.has(f) or not body.has(f):
				continue
			seen[f] = true
			if read.search(body[f]):
				out.append("%s from %s" % [f, start])
			for c: RegExMatch in call_.search_all(body[f]):
				todo.append(c.get_string(1))
	return out


static func _scripts(dir: String, out: Array[String]) -> void:
	for d: String in DirAccess.get_directories_at(dir):
		var path: String = dir.path_join(d)
		if not d.begins_with(".") and not path in SKIP:
			_scripts(path, out)
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
