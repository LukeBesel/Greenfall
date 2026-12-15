extends GutTest
## [F228] Song ownership across languages. Discovery runs through the game's own calls while
## the language changes; two songs share a title; file names arrive in other scripts. What is
## saved must be song ids and nothing a language can change.

const Audit := preload("res://systems/fable/f228/ownership_audit.gd")
const Runs := preload("res://tools/fable/f228/discovery_runs.gd")

var _r: Runs


func before_each() -> void:
	_r = Runs.new()
	_r.begin()


func after_each() -> void:
	_r.end()
	_r = null


func test_every_language_is_really_loaded() -> void:
	var seen: Dictionary = {}
	for locale: String in Audit.LOCALES:
		TranslationServer.set_locale(locale)
		seen[str(TranslationServer.translate("New CD: %s by %s"))] = locale
	assert_eq(seen.size(), Audit.LOCALES.size(), "each language words the discovery line its own way")


func test_song_ids_are_unique_and_plain() -> void:
	var ids: Dictionary = {}
	for s: Dictionary in Tunes.songs():
		var id: String = str(s["id"])
		assert_false(ids.has(id), "id used twice: " + id)
		ids[id] = true
		assert_eq(Tunes.slug(id + ".mp3"), id, "an id survives the file-name rule unchanged: " + id)


func test_the_shipped_catalog_has_no_two_songs_with_one_title_in_any_language() -> void:
	var shipped: Array = Tunes.songs().filter(func(s: Dictionary) -> bool: return not str(s["id"]).begins_with("f228_"))
	for locale: String in Audit.LOCALES:
		assert_eq(Audit.title_collisions(locale, shipped), [], locale)
	# The check itself must be able to fail: two songs given one Japanese title.
	var planted := {Tunes.title("clean_sweep"): "同じ題名", Tunes.title("neon_gutters"): "同じ題名"}
	var hits: Array = Audit.title_collisions("ja", shipped, planted)
	assert_eq(hits.size(), 1, str(hits))
	if hits.size() == 1:
		assert_eq((hits[0][1] as Array).size(), 2)
	# And the two fixture twins are seen in every language.
	for locale: String in Audit.LOCALES:
		assert_eq(Audit.title_collisions(locale, Tunes.songs()).size(), 1, locale)


func test_the_same_discoveries_leave_the_same_save_in_every_language() -> void:
	var mixed := RandomNumberGenerator.new()
	var total := 0
	for seed_n: int in 30:
		var english: String = _r.play(seed_n, 40, func(_i: int) -> String: return "en")
		var english_toasts: Array[String] = _r.toasts.duplicate()
		for locale: String in Audit.LOCALES.slice(1):
			assert_eq(_r.play(seed_n, 40, func(_i: int) -> String: return locale), english, "seed %d in %s" % [seed_n, locale])
			total += 1
			if seed_n == 0 and not english_toasts.is_empty():
				assert_ne(_r.toasts, english_toasts, "the run really spoke %s" % locale)
		mixed.seed = 9000 + seed_n
		assert_eq(_r.play(seed_n, 40, func(_i: int) -> String: return Audit.LOCALES[mixed.randi() % Audit.LOCALES.size()]), english,
			"seed %d, language changing every step" % seed_n)
		total += 1
	gut.p("[F228] %d runs of 40 discovery steps matched their English run byte for byte" % total)


func test_the_save_holds_ids_only_and_every_id_is_known() -> void:
	var strings: Dictionary = Audit.display_strings(Tunes.songs(), Tunes.artists())
	assert_gt(strings.size(), 400, "titles and artist names in eight languages")
	var known: Dictionary = {}
	for s: Dictionary in Tunes.songs():
		known[str(s["id"])] = true
	var mixed := RandomNumberGenerator.new()
	var owned_most := 0
	for seed_n: int in 30:
		mixed.seed = 100 + seed_n
		_r.play(seed_n, 60, func(_i: int) -> String: return Audit.LOCALES[mixed.randi() % Audit.LOCALES.size()])
		assert_eq(Audit.leaks({"flags": GameState.flags, "stats": GameState.stats}, strings), [], "seed %d" % seed_n)
		assert_eq(Audit.unknown_ids(Tunes.st(), known), [], "seed %d" % seed_n)
		owned_most = maxi(owned_most, (Tunes.st()["found"] as Array).size())
	gut.p("[F228] 30 mixed-language runs of 60 steps: no title or artist name in the save, largest collection %d CDs" % owned_most)
	# The check itself must be able to fail.
	assert_eq(Audit.leaks({"songs": {"found": [Tunes.title("sunbaked")]}}, strings).size(), 1)
	assert_eq(Audit.unknown_ids({"found": ["no_such_song"]}, known), [["found", "no_such_song"]])


func test_two_songs_with_one_title_are_owned_one_at_a_time() -> void:
	var a: String = Runs.TWINS[0]
	var b: String = Runs.TWINS[1]
	GameState.flags = {}
	GameState.stats = {}
	Tunes.find_first_cd()
	var counted: int = int(GameState.stats.get("cds_found", 0))
	assert_eq(Tunes.title(a), Tunes.title(b))
	for locale: String in ["en", "ja", "de"]:
		TranslationServer.set_locale(locale)
		assert_false(Tunes.is_found(a))
		assert_false(Tunes.is_found(b))
	TranslationServer.set_locale("ja")
	assert_true(Tunes.grant(a))
	TranslationServer.set_locale("fr")
	assert_true(Tunes.is_found(a))
	assert_false(Tunes.is_found(b), "owning one twin is not owning the other")
	assert_false(Tunes.grant(a), "the same CD is not counted twice")
	# The other twin can still be kept as a scratched disc, played once, then found for good.
	CdFinds.pending()["s:" + b] = {"hub": 0, "hex": 7, "planet": "verdance", "scratched": true}
	assert_true(Tunes.hold(b))
	TranslationServer.set_locale("zh_CN")
	assert_true(Tunes.spend_scratched(b, false))
	assert_eq(Tunes.play_count(b), 1)
	assert_eq(Tunes.play_count(a), 0, "the listen is booked to the right twin")
	assert_false(Tunes.is_found(b))
	TranslationServer.set_locale("en")
	assert_true(Tunes.grant(b))
	var found: Array = Tunes.st()["found"]
	assert_eq(found.count(a), 1)
	assert_eq(found.count(b), 1)
	assert_eq(int(GameState.stats.get("cds_found", 0)) - counted, 2, "one count per twin")


func test_dropped_in_file_names_in_other_scripts_get_no_id_and_near_twins_share_one() -> void:
	var report: Dictionary = Audit.drop_in_ids(["夜の歌.mp3", "朝の歌.mp3", "Été.mp3", "Ete.mp3", "My Song.ogg", "My-Song.mp3", "Canción 2.mp3", "Cancion 2.mp3", "Ünïcödé.wav"])
	gut.p("[F228] drop-in file names: %s" % JSON.stringify(report))
	assert_eq((report.skipped as Array).size(), 2, "names with no Latin letter or digit get no id and never play")
	assert_eq(report.ids.get("my_song"), "My Song.ogg")
	assert_true((report.shadowed as Array).any(func(e: Array) -> bool: return e[2] == "my_song"), "the second file of a pair is hidden")
	# Accented letters are dropped, so these two are different songs with different ids...
	assert_ne(Tunes.slug("Été.mp3"), Tunes.slug("Ete.mp3"))
	# ...and these two are different recordings with ONE id.
	assert_eq(Tunes.slug("Canción 2.mp3"), "canci_n_2")
	assert_eq(Tunes.slug("Ünïcödé.wav"), "n_c_d")


func test_the_real_scan_keeps_the_first_of_two_files_with_one_id() -> void:
	var dir := "user://f228_songs"
	DirAccess.make_dir_recursive_absolute(dir)
	for n: String in ["My Song.wav", "My-Song.wav", "夜の歌.wav"]:
		var f := FileAccess.open(dir.path_join(n), FileAccess.WRITE)
		f.store_buffer(PackedByteArray([0]))
		f.close()
	var found: Dictionary = Tunes.scan_files(dir)
	for n: String in ["My Song.wav", "My-Song.wav", "夜の歌.wav"]:
		DirAccess.remove_absolute(dir.path_join(n))
	DirAccess.remove_absolute(dir)
	assert_eq(found.keys(), ["my_song"])
	assert_eq(str(found["my_song"]["name"]), "My Song", "sorted order decides: add a file that sorts earlier and the owned id plays another recording")
