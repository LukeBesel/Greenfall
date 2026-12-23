extends GutTest
## [qa-words] Sentences on Verdance that players read: they reach the translators, and they are true.

const LANGS: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const DIRS: Array[String] = ["automation", "fauna", "planet", "player", "robots", "scenes", "story", "systems", "ui"]

var _known: Dictionary = {}


func before_all() -> void:
	var pot := FileAccess.get_file_as_string("res://locale/greenfall.pot")
	var re := RegEx.create_from_string("(?m)^msgid \"(.*)\"$")
	for m: RegExMatch in re.search_all(pot):
		_known[m.get_string(1).c_unescape()] = true


func _scripts(dir: String, out: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d: String in DirAccess.get_directories_at(dir):
		_scripts(dir + "/" + d, out)


## tr("A" if x else "B") is English in every language when the extractor does not see A and B.
func test_both_halves_of_a_choice_are_extracted() -> void:
	var files: Array[String] = []
	for d: String in DIRS:
		_scripts("res://" + d, files)
	var lit := "\"((?:[^\"\\\\\\n]|\\\\.)*)\""
	var re := RegEx.create_from_string("(?<![\\w.])(?:tr|_t|_tr|TranslationServer\\.translate)\\(\\s*" + lit
		+ "\\s+if\\s[^#]*?\\selse\\s+(?:" + lit + ")?")
	var seen := 0
	for f: String in files:
		for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(f).replace("  # l10n", "")):
			for i: int in [1, 2]:
				var s: String = m.get_string(i).c_unescape()
				if s != "":
					seen += 1
					assert_true(_known.has(s), "%s: \"%s\" is not in the word list" % [f, s])
	assert_gt(seen, 6, "the search finds the choices")


func test_sled_pets_telescope_and_juno_are_translated() -> void:
	HoverSled.register_upgrade()
	var words: Array[String] = [str(Economy.upgrade_defs[HoverSled.UPGRADE_ID]["name"]),
		str(Economy.upgrade_defs[HoverSled.UPGRADE_ID]["desc"]),
		str(Economy.read_json("res://data/telescope.json")["desc"]), "Repair Juno at the workbench"]
	for pet: Array in Designs.COMPANIONS:
		words.append(pet[0])
	for label: String in Designs.PET_LABELS.values():
		words.append(label)
	for lang: String in LANGS:
		var t: Translation = load("res://locale/%s.po" % lang)
		for w: String in words:
			assert_ne(str(t.get_message(w)), "", "%s: %s" % [lang, w])
	assert_false("hub" in words[1], "the game calls them bases")


func test_the_robots_page_is_not_called_a_second_map() -> void:
	for key: String in _known:
		assert_false("my map" in key or "Juno’s map" in key or "Juno's map" in key, key)


func test_planet_shares_in_the_bloom_texts() -> void:
	var bases: int = (Economy.read_json("res://data/planets.json")["verdance"]["hubs"] as Array).size()
	for ms: Dictionary in Bloom.milestones():
		assert_false("hologram" in str(ms["desc"]), str(ms["id"]))
		for cond: Dictionary in ms["any"]:
			if str(cond["type"]) == "planet_pct" and not bool(ms.get("finale", false)):
				# The HUD's share counts the ground round the bases, this one counts all land.
				assert_string_contains(str(ms["desc"]), "%s%% of the whole planet" % String.num(float(cond["target"])).trim_suffix(".0"))
			elif str(cond["type"]) == "thriving_districts" and float(cond["target"]) > bases:
				assert_false("bases" in str(ms["desc"]), "%s: there are only %d bases" % [ms["id"], bases])
	for key: String in _known:
		assert_false("hologram ({open_globe})" in key, key)


func test_research_and_goal_texts_match_their_effects() -> void:
	var node := {}
	for n: Dictionary in Economy.read_json("res://data/research.json")["nodes"]:
		node[n["id"]] = n
	assert_eq(node["haul_routes"]["effects"].map(func(e: Dictionary) -> String: return e["stat"]), ["haulbug.speed", "haulbug.carry"])
	assert_string_contains(node["haul_routes"]["desc"], "faster and carry one more bale")
	assert_eq(node["pump_lines"]["effects"].map(func(e: Dictionary) -> String: return e["stat"]), ["skimmer.speed"])
	assert_false("murk" in str(node["pump_lines"]["desc"]), "nothing moves the murk")
	for key: String in _known:
		assert_false("Upgrade the Workshop" in key, "level 2 is the Workshop itself")
		assert_false("Windpump still turns" in key, "it sleeps until Lumi wakes it")
		assert_false("spare bot" in key, "robots, as everywhere else")
