extends GutTest
## O112 · Resource imports, case mismatches and dynamic asset paths.
## Exercises the game's own dynamic loaders with every id production data feeds them, on Linux (a
## case-sensitive res://, the same lookup an exported .pck does), and simulates case folding:
## the same id with its case changed must NOT resolve, so a mismatch that a macOS / Windows editor
## hides would fail here. Static companions: tools/opus/o112/scan_paths.py, casefold_ids.py.

const TMP_SONGS: String = "user://o112_songs/"


func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Swaps the case of the first letter (and every letter if that changes nothing).
func _fold(s: String) -> String:
	var a: String = s.substr(0, 1)
	var b: String = a.to_upper() if a == a.to_lower() else a.to_lower()
	var out: String = b + s.substr(1)
	return out if out != s else s.to_upper()


func test_res_lookup_is_case_sensitive_here() -> void:
	# The guard every other test relies on: this run sees what a .pck / Linux player sees.
	assert_true(ResourceLoader.exists("res://art/vendor/polyhaven/models/Barrel_01/Barrel_01_1k.gltf"))
	assert_false(ResourceLoader.exists("res://art/vendor/polyhaven/models/barrel_01/barrel_01_1k.gltf"),
		"res:// must be case-sensitive for this suite to mean anything")
	assert_false(AssetLib.has_model("barrel_01"), "lower-case id of a mixed-case vendor model")
	assert_true(AssetLib.has_model("Barrel_01"))


func test_preload_manifest_resolves_exactly() -> void:
	var models: Array = OrbitPreload.listed()
	assert_gt(models.size(), 100, "data/orbit_preload.json read")
	var bad: Array = []
	var folded_hits: Array = []
	var n: int = 0
	for e: String in models:
		var id: String = e
		if e.begins_with("tex:"):
			var p: String = e.substr(4)
			n += 1
			if not ResourceLoader.exists(p):
				bad.append(e)
			continue
		if e.begins_with("lite:"):
			id = e.substr(5).get_slice("@", 0)
		elif e.begins_with("part:"):
			id = e.substr(5).get_slice("::", 0)
		n += 1
		if id.begins_with("ochre_") or id.begins_with("anvil_") or id.begins_with("rime_") or id.begins_with("tide_"):
			continue  # procedural, registered by a planet env at run time
		if not AssetLib.has_model(id):
			bad.append(e)
		if AssetLib.has_model(_fold(id)) and _fold(id) != id:
			folded_hits.append(id)
	gut.p("[o112] preload entries checked: %d" % n)
	assert_eq(bad, [], "every preload entry resolves with exact case")
	assert_eq(folded_hits, [], "no preload id also resolves with its case changed (fold collision)")


func test_data_model_ids_resolve() -> void:
	# data/assets.json lists the vendored Poly Haven models and textures that the builders ask for.
	var a: Dictionary = _json("res://data/assets.json")
	var missing: Array = []
	for id: String in a.get("polyhaven_models", []):
		if not AssetLib.has_model(id):
			missing.append(id)
	var tex_missing: Array = []
	for id: String in a.get("polyhaven_textures", []):
		if AssetLib.tex(id, "diff") == null:
			tex_missing.append(id)
	gut.p("[o112] models %d, textures %d" % [a.get("polyhaven_models", []).size(), a.get("polyhaven_textures", []).size()])
	assert_eq(missing, [], "assets.json models")
	assert_eq(tex_missing, [], "assets.json textures (diff map)")


func test_junk_look_kit_meshes_resolve() -> void:
	var looks: Dictionary = JunkLooks.data().get("looks", {})
	assert_gt(looks.size(), 0)
	var bad: Array = []
	var n: int = 0
	for model: String in looks:
		if not AssetLib.has_mesh(model):
			bad.append("host:" + model)
		for v: Dictionary in JunkLooks.variants(model):
			n += 1
			var m: String = str(v.get("mesh", ""))
			if JunkLooks.kit_mesh(m, 0) == null:
				bad.append("%s->%s" % [model, m])
	gut.p("[o112] junk look variants: %d" % n)
	assert_eq(bad, [], "every junk look names a host model and a kit mesh that load")


func test_base_character_builders_load() -> void:
	var bases: Dictionary = (_json("res://data/base_looks.json") as Dictionary).get("bases", {})
	var bad: Array = []
	for id: String in bases:
		var b: String = str((bases[id] as Dictionary).get("builder", ""))
		if b == "":
			continue
		var p: String = "res://planet/sites/character/%s.gd" % b
		if not ResourceLoader.exists(p):
			bad.append(id + ":" + b)
			continue
		var inst: Variant = (load(p) as Script).new()
		if not inst is BaseLook:
			bad.append(id + ":not BaseLook")
		if ResourceLoader.exists("res://planet/sites/character/%s.gd" % _fold(b)):
			bad.append(id + ":fold")
	gut.p("[o112] base builders: %d" % bases.size())
	assert_eq(bad, [], "every base_looks builder resolves exactly")


func test_planet_envs_skies_and_chains_resolve() -> void:
	var all: Dictionary = PlanetEnvs.all()
	var bad: Array = []
	for id: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var e: Dictionary = all.get(id, {})
		assert_false(e.is_empty(), "planet entry " + id)
		for k: String in ["env", "chain"]:
			var p: String = str(e.get(k, ""))
			if p != "" and not ResourceLoader.exists(p) and not FileAccess.file_exists(p):
				bad.append("%s.%s=%s" % [id, k, p])
		if SkyDirector.load_planet_sky(id).is_empty():
			bad.append("sky:" + id)
		if not SkyDirector.load_planet_sky(_fold(id)).is_empty():
			bad.append("sky fold:" + id)
	# every res:// string anywhere in planets.json (site scripts, chains, envs)
	var text: String = FileAccess.get_file_as_string(PlanetEnvs.PATH)
	var rx := RegEx.create_from_string("res://[^\"\\s]*[A-Za-z0-9]")
	var n: int = 0
	for m: RegExMatch in rx.search_all(text):
		n += 1
		var p: String = m.get_string()
		if not ResourceLoader.exists(p) and not FileAccess.file_exists(p):
			bad.append(p)
	gut.p("[o112] planets.json res:// refs: %d" % n)
	assert_eq(bad, [], "planet env/chain/site/sky paths")


func test_fauna_models_and_rigs() -> void:
	var species: Array = (_json("res://data/fauna.json") as Dictionary).get("species", [])
	var parts: int = 0
	var rigs: int = 0
	var bad: Array = []
	for s: Dictionary in species:
		var id: String = str(s.get("id", ""))
		if ResourceLoader.exists(FaunaModels.PARTS % id):
			parts += 1
			if FaunaModels.sculpted(id) == null:
				bad.append("sculpted:" + id)
		if FaunaRig.available(id):
			rigs += 1
		if ResourceLoader.exists(FaunaModels.PARTS % _fold(id)) or FaunaRig.available(_fold(id)):
			bad.append("fold:" + id)
		if FaunaModels.mesh(id) == null and FaunaModels.sculpted(id) == null and not FaunaRig.available(id):
			bad.append("no mesh:" + id)
	gut.p("[o112] fauna species %d, sculpted %d, rigs %d" % [species.size(), parts, rigs])
	assert_eq(bad, [])


func test_item_pictures_exact() -> void:
	var n: int = 0
	var bad: Array = []
	for f: String in DirAccess.get_files_at(ItemPicture.DIR):
		var name: String = f.trim_suffix(".import").trim_suffix(".remap")
		if name.get_extension() != "png":
			continue
		n += 1
		var id: String = name.get_basename()
		if ItemPicture.texture(id) == null:
			bad.append(id)
		if ItemPicture.texture(_fold(id)) != null:
			bad.append("fold:" + id)
	assert_gt(n, 0)
	assert_eq(bad, [])


func test_songs_shipped_resolve_and_case_variants() -> void:
	var found: Dictionary = Tunes.scan_files()
	assert_gt(found.size(), 10)
	var bad: Array = []
	for id: String in found:
		var p: String = str(found[id]["path"])
		if not ResourceLoader.exists(p):
			bad.append(p)
	assert_eq(bad, [], "every shipped song resolves")
	# Every songs.json entry naming a "file" must name one that exists with exact case.
	for s: Dictionary in Tunes.songs():
		if s.has("file"):
			var p2: String = Tunes.DIR.path_join(str(s["file"]))
			assert_true(ResourceLoader.exists(p2) or FileAccess.file_exists(p2), "songs.json file " + p2)


func test_dropin_songs_case_and_export_stubs() -> void:
	# A drop-in folder as an exported game lists it (only .import stubs) and as a case-folding
	# machine could produce it (two names that fold to one id, upper-case extensions).
	DirAccess.make_dir_recursive_absolute(TMP_SONGS + "ochre")
	for f: String in ["My Song.MP3", "my_song.mp3", "Loud.OGG.import", "ochre/Tide Tune.wav", "notes.txt"]:
		var h := FileAccess.open(TMP_SONGS + f, FileAccess.WRITE)
		h.store_string("x")
		h.close()
	var got: Dictionary = Tunes.scan_files(TMP_SONGS)
	gut.p("[o112] drop-in scan: %s" % str(got))
	assert_eq(got.keys().size(), 3, "My Song / my_song fold to one id; notes.txt ignored")
	assert_true(got.has("my_song"))
	assert_eq(str(got["my_song"]["path"]).get_file(), "My Song.MP3", "first by sort order wins, case kept")
	assert_true(got.has("loud") and str(got["loud"]["path"]).ends_with("Loud.OGG"), "export .import stub kept, case kept")
	assert_eq(str(got.get("tide_tune", {}).get("folder", "")), "ochre")
	for f: String in ["My Song.MP3", "my_song.mp3", "Loud.OGG.import", "ochre/Tide Tune.wav", "notes.txt"]:
		DirAccess.remove_absolute(TMP_SONGS + f)
	DirAccess.remove_absolute(TMP_SONGS + "ochre")
	DirAccess.remove_absolute(TMP_SONGS)


func test_decals_used_by_code_exist() -> void:
	# KitMat.decal(name) is called with literal names across the kit builders.
	var rx := RegEx.create_from_string("decal\\(\"([a-z0-9_A-Z]+)\"")
	var names: Dictionary = {}
	for dir: String in ["res://planet/sites/character", "res://planet/sites", "res://art/kit", "res://planet"]:
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				for m: RegExMatch in rx.search_all(FileAccess.get_file_as_string(dir.path_join(f))):
					names[m.get_string(1)] = dir.path_join(f)
	var bad: Array = []
	for n: String in names:
		if not ResourceLoader.exists("res://art/kit/decals/%s.png" % n):
			bad.append("%s (%s)" % [n, names[n]])
	gut.p("[o112] literal decal names: %d" % names.size())
	assert_eq(bad, [])


const MODEL_FIELDS: Array[String] = [
	"^biomes/[^/]+/(models|shore)/[^/]+/id$", "^biomes/[^/]+/landmarks/id$", "^biomes/[^/]+/horizon$",
	"^landmarks/id$", "^landmark_scenery$", "^types/models/id$", "^types/model$", "^species/model$",
	"^models$", "^biome_set/(models|shore)/[^/]+/id$", "^biome_set/landmarks/id$", "^(models|shore)/[^/]+/id$",
	"^horizon$", "^floaters/(lying|never|pools/[^/]+)$",
]


func _walk(v: Variant, path: String, out: Array) -> void:
	if v is Dictionary:
		for k: Variant in v:
			_walk(v[k], (path + "/" + str(k)) if path != "" else str(k), out)
	elif v is Array:
		for x: Variant in v:
			_walk(x, path, out)
	elif v is String:
		out.append([path, v])


func test_every_data_model_field_resolves() -> void:
	# Every model id that a data file hands to AssetLib (junk sets, landmarks, horizons, parts,
	# plants, preload lists, planet biome sets, Tidewell floaters), checked with exact case.
	var files: Array[String] = ["res://data/junk.json", "res://data/parts.json", "res://data/plants.json",
		"res://data/preload_models.json", "res://planet/planets/anvil/anvil.json", "res://planet/planets/ochre/junk_biome.json",
		"res://planet/planets/rime/rime_biome.json", "res://planet/planets/tidewell/tidewell.json"]
	var rxs: Array[RegEx] = []
	for p: String in MODEL_FIELDS:
		rxs.append(RegEx.create_from_string(p))
	var n: int = 0
	var bad: Array = []
	var procedural: Array = []
	for f: String in files:
		var all: Array = []
		var d: Variant = _json(f)
		if d is Dictionary:
			for k: String in d:
				var top: Variant = d[k]
				# planet files and junk biomes nest per planet / biome id; strip one level where it is a planet id
				_walk(top, "" if k in ["verdance", "ochre", "tidewell", "rime", "anvil"] else k, all)
		for e: Array in all:
			var path: String = e[0]
			var hit: bool = false
			for r: RegEx in rxs:
				if r.search(path) != null:
					hit = true
					break
			if not hit:
				continue
			var id: String = e[1]
			if id.begins_with("part:"):
				id = id.substr(5).get_slice("::", 0)
			elif id.begins_with("lite:"):
				id = id.substr(5).get_slice("@", 0)
			n += 1
			if AssetLib.has_model(id):
				continue
			if id.begins_with("ochre_") or id.begins_with("rime_") or id.begins_with("anvil_") or id.begins_with("tide_") or not id.contains("_") and id.length() < 3:
				procedural.append(id)
				continue
			bad.append("%s:%s=%s" % [f.get_file(), path, id])
	gut.p("[o112] data model fields checked: %d (procedural skipped: %s)" % [n, str(procedural)])
	assert_gt(n, 150)
	assert_eq(bad, [], "data model ids with no vendored model (exact case)")
