extends GutTest
## Lumi, Juno and WREN are all he. Check who the word describes.
## In "sa voix" the possessive agrees with the voice. German "die Lumi"
## can start a relative clause, and in "Igual a Lumi" a is a preposition.
## A name in direct address does not make the next sentence about him.

## Include Latin accents in the name boundaries so "la lumière" stays a noun.
## Japanese and Chinese can put the name right next to a particle or a verb.
const NAME := r"(?<![a-zÀ-ž])(?:WREN|Lumi|Juno|LM-1)(?![a-zÀ-ž])"
const NAMED := {
	"en": r"\b(?:she (?:is|was)|her name is|this girl is) @|@ (?:herself|(?:calls|introduces) herself|(?:is|was) (?:our |the |a )?(?:girl|sister|daughter|female))\b|(?:^|[.!?]\s+)@\s*[.:!]\s*she (?:is|has|was|can|does|will)\b|@ (?:closes|opens|raises|shakes|turns|tilts) her (?:eyes?|head|hands?|arms?|wings?)\b|@ (?:says|thinks|knows) (?:that )?she\b",
	"de": r"(?:^|[.!?]\s+)(?:Die|Eine|Meine) @|@\s+ist (?:eine|unsere|die) (?:Helferin|Begleiterin|Roboterin)\b|(?:^|[.!?]\s+)@\s*[.!:]\s*Sie (?:ist|hat|wird|kann|macht)\b|@ (?:sagt|denkt|weiß), dass sie\b",
	"es": r"\b(?:la|una|querida|nuestra amiga) @|@\s+(?:misma|está (?:sola|lista|cansada|despierta|perdida|reparada)|se ha quedado sola|se ha despertado sola)\b|(?:^|[.!?]\s+)@\s*[.!:]\s*Ella\b",
	"fr": r"\b(?:la|une|chère|notre amie) @|@\s+(?:elle-même|(?:est|reste) (?:toute )?(?:seule|prête|réparée|réveillée|perdue|fatiguée|arrivée|revenue|contente))\b|(?:^|[.!?]\s+)@\s*[.!:]\s*Elle\b|@ (?:dit|pense|sait) qu['’]elle\b",
	"pt_BR": r"(?:^|[.!?]\s+)a @|\b(?:da|na|pela|uma|à|minha amiga) @|@\s+(?:mesma|(?:está|ficou|foi) (?:sozinha|pronta|cansada|acordada|consertada|reparada|perdida))\b|(?:^|[.!?]\s+)@\s*[.!:]\s*Ela\b",
	"ja": r"@(?:のこと)?を[「『]?彼女(?:[」』]?と|[」』]?って)|彼女(?:の名前|の名)?は@|@は(?:女の子|女のロボット|少女)|@は彼女(?:です|だ|。|$)",
	"zh_CN": r"@(?:本人)?\s*(?:就是|是|叫)\s*(?:她|个女孩|一个女孩|女机器人)|她(?:的名字)?\s*(?:就是|是|叫)\s*@|@\s*(?:她自己|，她说|。她会)",
}

## A few descriptions have a single known subject. Check the whole translation
## there, including sentences where the name drops out. Spanish and Japanese
## can leave the pronoun out naturally.
const SUBJECT := r"(?:^He sees everything\.|^No wings\. He |^The small lantern robot that|^Workbench, under Base\. He lights|^This is Juno\b|\bThis is Juno[.,]|^Juno (?:scans|is still holding)|^Lumi can't swim|^Put up by Lumi |^Walk near loose trash and Lumi |^WREN reaches you through)"
const FORMS := {
	"en": r"\b(?:she|her|hers|herself|girl|sister)\b",
	"de": r"\b(?:sie|ihr(?:e[nmrs]?)?|Begleiterin|Helferin|Roboterin)\b",
	"es": r"\b(?:ella|sola|solita|pequeña|arreglada|reparada|despierta y sola|lista para|agarrada|sujetada|misma|repárala)\b",
	"fr": r"\b(?:elle|elle-même|petite|seule|réparée|prête|restée|réveillée|arrivée|répare-la)\b",
	"pt_BR": r"\b(?:ela|dela|nela|sozinha|pequena|consertada|reparada|agarrada|pronta|segurando sozinha|mesma|conserte-a)\b",
	"ja": r"彼女|女の子|女のロボット|少女",
	"zh_CN": r"她|女孩子?|女机器人",
}

## For each language, examples to catch by name, valid usage, then a wrong
## translation of a known line that need not repeat the name.
const SAMPLES := {
	"en": [
		["Lumi herself.", "She is Juno.", "WREN. She can help.", "Lumi tilts her head."],
		["Go gently, Lumi. She has waited a long while already.", "Juno found her headset."],
		["She sees everything."],
	],
	"de": [
		["Lumi ist eine Roboterin.", "Die Juno ist zurück.", "WREN. Sie ist wach."],
		["Wähl Erbstücke, die Lumi auf jeder Welt helfen.", "Die Stimme von WREN wird klarer."],
		["Sie leuchtet dir den Weg."],
	],
	"es": [
		["Lumi está cansada.", "Juno misma.", "La WREN te habla."],
		["Ruth dejó su radio aquí, Lumi.", "Sin ella, WREN no llega a Tidewell."],
		["Repárala en el banco de trabajo."],
	],
	"fr": [
		["Lumi est revenue.", "Juno est prête.", "WREN elle-même.", "WREN dit qu’elle a aidé."],
		["La lumière de Juno.", "WREN fait entendre sa voix. Elle porte loin."],
		["Une fois réparée, elle te suit."],
	],
	"pt_BR": [
		["A Lumi chegou.", "Juno ficou sozinha.", "A voz da WREN."],
		["Igual a Lumi", "Sem ela, o WREN não alcança Tidewell."],
		["Consertada, ela segue você."],
	],
	"ja": [
		["Lumiは女の子。", "彼女の名前はJuno。", "WRENのことを彼女と呼ぶ。", "Junoは彼女です。"],
		["そっとね、Lumi。彼女はもう長いこと待っているんだ。", "Junoは彼女のランプを見つけた。"],
		["彼女が道を照らす。"],
	],
	"zh_CN": [
		["Lumi 是个女孩。", "她叫 Juno。", "WREN，她说话了。"],
		["露丝有四十一盏灯。我们替她找到最后一盏吧，Lumi。"],
		["她照亮黑夜。"],
	],
}


func _named(lang: String) -> RegEx:
	return RegEx.create_from_string("(*UCP)(?i)" + str(NAMED[lang]).replace("@", NAME))


func _forms(lang: String) -> RegEx:
	return RegEx.create_from_string("(*UCP)(?i)" + str(FORMS[lang]))


func test_names_and_agreement_in_every_catalogue() -> void:
	var subject := RegEx.create_from_string(SUBJECT)
	for lang: String in NAMED:
		# The English originals are the catalogue keys.
		var book: Translation = load("res://locale/%s.po" % ("de" if lang == "en" else lang))
		var names := _named(lang)
		var forms := _forms(lang)
		var seen := {"Lumi": 0, "Juno": 0, "WREN": 0}
		var known := 0
		for id: String in book.get_message_list():
			var out := id if lang == "en" else str(book.get_message(id))
			var mentions_name := false
			var lower := out.to_lower()
			for who: String in seen:
				if lower.contains(who.to_lower()):
					seen[who] += 1
					mentions_name = true
			if mentions_name or lower.contains("lm-1"):
				assert_null(names.search(out), "%s / %s" % [lang, out])
			if subject.search(id) != null:
				known += 1
				assert_false(out.is_empty(), "%s / %s" % [lang, id])
				assert_null(forms.search(out), "%s / %s / %s" % [lang, id, out])
		for who: String in seen:
			assert_gt(int(seen[who]), 20, "%s mentions %s" % [lang, who])
		assert_gte(known, 8, "%s includes the personal descriptions" % lang)


func test_checks_accept_other_referents_and_detect_bad_forms() -> void:
	for lang: String in NAMED:
		var names := _named(lang)
		var forms := _forms(lang)
		for example: String in SAMPLES[lang][0]:
			assert_not_null(names.search(example), example)
		for example: String in SAMPLES[lang][1]:
			assert_null(names.search(example), example)
		for example: String in SAMPLES[lang][2]:
			assert_not_null(forms.search(example), example)


func _guide_line(path: String, step: String) -> String:
	var data: Dictionary = Economy.read_json(path)
	for entry: Dictionary in data["objectives"]:
		if entry.get("id") == step:
			var cues: Array = entry.get("lines", [])
			return str(cues[0]) if not cues.is_empty() else ""
	return ""


func test_japanese_before_the_tower_and_in_the_shared_haul_cue() -> void:
	# The tower fallback belongs to Juno. Depending on his repair, either
	# Juno or WREN can give the haul cue, so leave its speaker implicit.
	var tower := _guide_line("res://data/planets/tidewell/route.json", "tower")
	var haul := _guide_line("res://data/objectives.json", "haul")
	var book: Translation = load("res://locale/ja.po")
	var path := "res://tools/words/polish/astra-he-everywhere.json"
	var edits: Array = []
	if FileAccess.file_exists(path):
		var pending: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		edits = pending["words"]["ja"]
	for id: String in [tower, haul]:
		assert_false(id.is_empty())
		var out := str(book.get_message(id))
		# Before extraction, apply only the edit that still matches the old wording.
		for edit: Dictionary in edits:
			if edit["id"] == id and edit["was"] == out:
				out = str(edit["now"])
		assert_false(out.is_empty(), id)
		assert_false(out.contains("わたし") or out.contains("私"), out)
		if id == haul:
			assert_false(out.contains("ぼく") or out.contains("僕"), out)
