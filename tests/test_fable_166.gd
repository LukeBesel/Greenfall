extends GutTest
## [f166] Paths that only work on a disk that ignores case, and files the export leaves out.
## The trace itself is tools/fable/f166/trace.py (docs/fable/F166.md has the native pack and
## system-call evidence). Here: the trace finds every planted problem, the shipped tree has none
## reachable from the game, and the four places that build a path from a data id get the exact
## spelling of a real file for every real id.

const TOOL: String = "res://tools/fable/f166/trace.py"


func _run(args: Array) -> Dictionary:
	var out: Array = []
	var cmd: Array = [ProjectSettings.globalize_path(TOOL)]
	cmd.append_array(args)
	var code: int = OS.execute("python3", cmd, out, true)
	return {"code": code, "text": "\n".join(out)}


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text()) if f else null


## Exact-case check that does not depend on the disk: the name must be in its folder's listing.
func _listed(path: String) -> bool:
	return Array(DirAccess.get_files_at(path.get_base_dir())).has(path.get_file())


func _listed_any_case(path: String) -> bool:
	for n: String in DirAccess.get_files_at(path.get_base_dir()):
		if n.to_lower() == path.get_file().to_lower():
			return true
	return false


func test_the_trace_finds_every_planted_problem() -> void:
	var r := _run(["--selftest"])
	assert_eq(r["code"], 0, r["text"])


func test_the_shipped_tree_has_no_case_only_path() -> void:
	var out: String = OS.get_user_data_dir().path_join("f166_trace.json")
	var r := _run(["--json", out])
	assert_eq(r["code"], 0, r["text"])
	gut.p(str(r["text"]).split("\n")[0])
	var d: Dictionary = _json(out)
	DirAccess.remove_absolute(out)
	assert_eq((d["collisions"] as Array).size(), 0, "no two files differ only by case")
	var alias: Array = []
	var missing: Array = []
	for f: Dictionary in d["findings"]:
		if f["problem"] == "case alias":
			alias.append("%s (%s:%d)" % [f["path"], f["from"], f["line"]])
		# Developer tools write their own output folders; game code must not name a missing file.
		if f["problem"] == "missing" and f["reachable"] and not str(f["from"]).begins_with("tools/"):
			missing.append("%s (%s:%d)" % [f["path"], f["from"], f["line"]])
	assert_eq(alias, [], "a path spelled with the wrong case")
	assert_eq(missing, [], "game code names a file that does not exist")


func test_paths_built_from_real_ids_are_spelled_like_their_files() -> void:
	var paths: Array[String] = []
	var planets: Dictionary = _json("res://data/planets.json")
	for id: String in planets:
		if id.begins_with("_"):
			continue
		paths.append("res://data/globe_skies/%s.json" % id)  # SkyDirector.load_planet_sky
		paths.append("res://planet/planets/%s/env.gd" % id)  # WorldLook.env_path, HomewardDirector
	var fauna: Dictionary = _json("res://data/fauna.json")
	for sp: Dictionary in fauna["species"]:
		paths.append(FaunaModels.PARTS % str(sp["id"]))  # FaunaModels.sculpted
	var bases: Dictionary = BaseCharacter.data().get("bases", {})
	var builders: int = 0
	for id: String in bases:
		var b: String = str((bases[id] as Dictionary).get("builder", "")) if bases[id] is Dictionary else ""
		if b != "":
			builders += 1
			paths.append("res://planet/sites/character/%s.gd" % b)  # BaseCharacter.for_site
			assert_true(_listed("res://planet/sites/character/%s.gd" % b), "%s names a builder that exists" % id)
	var exact: int = 0
	for p: String in paths:
		if not DirAccess.dir_exists_absolute(p.get_base_dir()):
			continue  # optional: these callers fall back when there is no file
		if _listed_any_case(p):
			assert_true(_listed(p), "%s is spelled exactly like its file" % p)
			exact += 1
	gut.p("%d paths from real ids, %d have a file, %d builders" % [paths.size(), exact, builders])
	assert_gt(exact, 15)
	assert_gt(builders, 0)
