extends GutTest
## WREN, Lumi and Juno are all "he" (Lucas's rule), in English and in every translation.
## The words live in data/, in scripts and in locale/, so this reads the language files, which hold them all.

## What gives a "she" away beside WREN's name. Portuguese puts an article before the name.
const SHE: Dictionary = {
	"en": "(?i)\\bWREN\\b[^.!?\\n]*\\b(she|her|hers|herself)\\b",
	"de": "WREN, die\\b|WREN[^.!?\\n]*\\b(ihre Stimme|dass sie)\\b",
	"fr": "WREN[^.!?\\n]*\\b(elle|qu'elle)\\b",
	"es": "\\b[Ll]a WREN\\b|WREN[^.!?\\n]*\\bella\\b",
	"pt_BR": "(?i)\\b(a|à|da|na|pela) WREN\\b|WREN[^.!?\\n]*\\b(dela|a deixa)\\b",
	"ja": "WREN[^。！？\\n]*彼女",
	"zh_CN": "WREN[^。！？\\n]*她",
}
## Lines about WREN whose "he" stands in a sentence without the name: the "he" each one needs.
const HE: Dictionary = {
	"He sees everything.": {"de": "Er ", "fr": "Il ", "pt_BR": "Ele ", "zh_CN": "他"},
	"The Settlers went to sleep and left WREN one line: wake us when all five worlds can feed us. He has read it every morning for three hundred years, in case there was more.":
		{"de": ". Er ", "fr": ". Il ", "pt_BR": ". Ele ", "zh_CN": "他"},
}


func _faults(lang: String, text: String) -> bool:
	return RegEx.create_from_string(str(SHE[lang])).search(text) != null


func test_nobody_calls_wren_she() -> void:
	for lang: String in SHE:
		if lang == "en":
			continue
		var book: Translation = load("res://locale/%s.po" % lang)
		var seen := 0
		for id: String in book.get_message_list():
			if lang == "de":
				assert_false(_faults("en", id), "English: %s" % id)
			var out := str(book.get_message(id))
			if out.contains("WREN"):
				seen += 1
				assert_false(_faults(lang, out), "%s: %s" % [lang, out])
		assert_gt(seen, 30, "%s: the lines with WREN's name were read" % lang)


func test_lines_about_wren_without_the_name_say_he() -> void:
	for id: String in HE:
		for lang: String in HE[id]:
			var out := str((load("res://locale/%s.po" % lang) as Translation).get_message(id))
			assert_string_contains(out, str(HE[id][lang]))


## In small talk the name often comes one line before the "he".
func test_small_talk_about_wren_says_he() -> void:
	var she := RegEx.create_from_string("(?i)\\b(she|her|hers|herself)\\b")
	var talks := 0
	for m: Dictionary in Economy.read_json("res://data/banter.json")["moments"]:
		var words := ""
		for beat: Dictionary in m.get("beats", []):
			words += " ".join(PackedStringArray(beat.values().map(func(v: Variant) -> String: return str(v)))) + "\n"
		if words.contains("WREN"):
			talks += 1
			assert_null(she.search(words), words)
	assert_gt(talks, 0, "there is small talk about WREN")


func test_the_check_finds_a_she() -> void:
	var wrong: Dictionary = {"en": "WREN reaches you. WREN wants it known she helped", "de": "WREN, die betonen möchte, dass sie geholfen hat",
		"fr": "WREN, qui tient à préciser qu'elle a aidé", "es": "La WREN te habla", "pt_BR": "A voz da WREN está mais clara.",
		"ja": "WRENは彼女の塔にいる", "zh_CN": "还有 WREN，她希望大家知道"}
	for lang: String in wrong:
		assert_true(_faults(lang, str(wrong[lang])), lang)
