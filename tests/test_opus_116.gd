extends GutTest
## O116 (Opus queue, release resilience): every runtime translation formatter call, in every
## shipped locale, through the real engine formatter (GDScript `%` on the real
## TranslationServer output), every plural form, every .format() key set, and the real
## L10nFmt entry points. Report: docs/opus/O116.md.
##
## The call manifest (tools/opus/o116/calls.json) is extracted from the runtime sources by
##   python3 -I tools/opus/o116/extract_calls.py . tools/opus/o116/calls.json
## Regenerate it after source changes; test_manifest_loaded only checks it is present.

const MANIFEST: String = "res://tools/opus/o116/calls.json"
const LOCALES: Array[String] = ["en", "de", "es", "fr", "pt_BR", "ja", "zh_CN", "pseudo"]
## Counts that pick every plural form of the shipped rules (n != 1, n > 1, 0) plus large values.
const COUNTS: Array[int] = [0, 1, 2, 3, 5, 11, 21, 101, 1000001]
const SPEC: String = "%[-+0]*(?:\\d+|\\*)?(?:\\.\\d+)?[sdcoxXfv]"
## Names that GDScript lets one bare value stand for several % arguments: none. A bare non-array
## value is one argument; a bare name with >1 spec must hold an Array (checked against English).

var _calls: Array = []
var _spec := RegEx.create_from_string(SPEC)
var _brace := RegEx.create_from_string("\\{([^{}\\s]*)\\}")
var _locale: String


func before_all() -> void:
	_locale = TranslationServer.get_locale()
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	_calls = (d as Dictionary)["calls"] if d is Dictionary else []


func after_all() -> void:
	TranslationServer.set_locale(_locale)


func _specs(s: String) -> Array[String]:
	var out: Array[String] = []
	for m: RegExMatch in _spec.search_all(s.replace("%%", "")):
		out.append(m.get_string())
	return out


func _arg_for(spec: String, n: int) -> Variant:
	match spec.right(1):
		"d", "o", "x", "X":
			return n
		"f":
			return float(n) + 0.5
		"c":
			return "A"
		"v":
			return Vector2(n, n)
	return "Ab%d" % n


## The real engine formatter. Returns null when the engine reports an error (and the caller's
## function would abort at that line in the game).
func _fmt(t: String, args: Variant) -> Variant:
	return t % args


func _args(specs: Array[String], n: int, count: int) -> Array:
	var a: Array = []
	for i: int in count:
		a.append(_arg_for(specs[i] if i < specs.size() else "%s", n))
	return a


func _tr(c: Dictionary, n: int) -> String:
	if c["plural"] != null:
		return TranslationServer.translate_plural(c["msgid"], c["plural"], n, c["ctx"])
	return TranslationServer.translate(c["msgid"], c["ctx"])


func _where(c: Dictionary) -> String:
	return "%s:%d" % [c["file"], int(c["line"])]


func test_manifest_loaded() -> void:
	assert_gt(_calls.size(), 700, "manifest has the runtime calls")


## Every `%` call and every plural pattern, every locale, every plural branch, real formatter.
func test_every_percent_call_formats_in_every_locale() -> void:
	var formatted := 0
	var failures: Array[String] = []
	var code_bugs: Array[String] = []
	for c: Dictionary in _calls:
		var is_plural: bool = c["plural"] != null
		var en: Array[String] = _specs(c["msgid"])
		# Patterns formatted later (var fmt := tr("..."); ... fmt % x): run with the English spec count.
		if c["op"] != "%" and not is_plural and (c["op"] != "" or en.is_empty()):
			continue
		var argc: int
		if c["op"] == "%" and bool(c.get("bracket", false)):
			argc = int(c["argc"])
		else:
			argc = en.size()  # bare value: one argument, or a name holding the Array the msgid needs
			if c["op"] == "%" and en.size() == 0:
				argc = 1
		var counts: Array[int] = [7]
		if is_plural:
			counts = COUNTS
		for loc: String in LOCALES:
			TranslationServer.set_locale(loc)
			for n: int in counts:
				var t := _tr(c, n)
				var args: Variant = _args(en, n, argc)
				if c["op"] == "%" and not bool(c.get("bracket", false)) and argc == 1:
					args = (args as Array)[0]
				var out: Variant = _fmt(t, args)
				formatted += 1
				if out == null:
					var line := "%s [%s n=%d] msgid=%s -> %s (args %d)" % [_where(c), loc, n, JSON.stringify(c["msgid"]), JSON.stringify(t), argc]
					if loc == "en":
						code_bugs.append(line)
					else:
						failures.append(line)
	for e: Variant in get_errors():
		e.handled = true  # counted above, one per null
	TranslationServer.set_locale(_locale)
	gut.p("%% formats run: %d (calls x locales x plural counts); locale failures %d, English code failures %d" % [formatted, failures.size(), code_bugs.size()])
	for l: String in code_bugs.slice(0, 20):
		gut.p("  CODE " + l)
	for l: String in failures.slice(0, 30):
		gut.p("  LOC  " + l)
	assert_eq(code_bugs, [] as Array[String], "every call passes the argument count its English msgid needs")
	assert_eq(failures, [] as Array[String], "no translation makes a formatter call fail")


## .format({...}) calls: every {token} in each translation is one the call supplies.
func test_every_format_call_has_its_keys_in_every_locale() -> void:
	var bad: Array[String] = []
	var dropped: Array[String] = []
	var n := 0
	for c: Dictionary in _calls:
		if c["op"] != "format" or c["keys"] == null:
			continue
		for loc: String in LOCALES:
			TranslationServer.set_locale(loc)
			var t := _tr(c, 7)
			n += 1
			var vars: Dictionary = {}
			for k: String in c["keys"]:
				vars[k] = "<%s>" % k
			var out := t.format(vars)
			for m: RegExMatch in _brace.search_all(out):
				bad.append("%s [%s] {%s} left in %s" % [_where(c), loc, m.get_string(1), JSON.stringify(out)])
			for k: String in c["keys"]:
				if ("{%s}" % k) in str(c["msgid"]) and not ("<%s>" % k) in out:
					dropped.append("%s [%s] drops {%s}" % [_where(c), loc, k])
	TranslationServer.set_locale(_locale)
	gut.p(".format calls x locales: %d; leftover tokens %d; dropped keys %d" % [n, bad.size(), dropped.size()])
	for l: String in bad + dropped:
		gut.p("  " + l)
	assert_eq(bad, [] as Array[String])
	assert_eq(dropped, [] as Array[String])


## Every plural msgid in the code has an entry with every form filled in each full locale
## (Translation.get_plural_message returns "" when the catalogue has none: shown in English).
func test_plural_forms_translated() -> void:
	var missing: Array[String] = []
	var checked := 0
	for loc: String in ["de", "es", "fr", "pt_BR", "ja", "zh_CN", "pseudo"]:
		var cat: Translation = load("res://locale/%s.po" % loc)
		for c: Dictionary in _calls:
			if c["plural"] == null:
				continue
			for n: int in COUNTS:
				checked += 1
				if cat.get_plural_message(c["msgid"], c["plural"], n, c["ctx"]) == "":
					missing.append("%s [%s n=%d] %s" % [_where(c), loc, n, JSON.stringify(c["msgid"])])
					break
	gut.p("plural lookups checked %d; missing entries %d" % [checked, missing.size()])
	for l: String in missing.slice(0, 30):
		gut.p("  " + l)
	# REPRODUCES on base 6762a034: the title card's Parts count (ui/profile_picker.gd summary_text)
	# uses a plural msgid that no catalogue (not even locale/greenfall.pot) contains, so every
	# language shows "%d part(s)" in English. Anything else missing is a new gap.
	var known: Array[String] = []
	for loc: String in ["de", "es", "fr", "pt_BR", "ja", "zh_CN", "pseudo"]:
		known.append("ui/profile_picker.gd:148 [%s n=0] \"%%d part\"" % loc)
	assert_eq(missing, known, "only the known title-card gap (REPRODUCES)")


## Positive control: the harness really sees a failing formatter call and a missing plural entry.
func test_harness_positive_control() -> void:
	assert_null(_fmt("%s %s", ["a"]), "missing argument -> null (the game line aborts)")
	assert_null(_fmt("abc", ["a"]), "dropped placeholder -> null")
	assert_null(_fmt("%d", ["a"]), "reordered %s/%d -> null")
	assert_null(_fmt("50 % de %d", [3]), "a bare % in a translation -> null")
	assert_eq(_fmt("%d%%", [5]), "5%")
	for e: Variant in get_errors():
		e.handled = true
	var cat: Translation = load("res://locale/de.po")
	assert_eq(cat.get_plural_message("o116 no such", "o116 no such pl", 2), "", "missing plural entry reads as empty")
	assert_ne(cat.get_plural_message("+%d seed", "+%d seeds", 2), "")


## Real L10nFmt entry points: every currency (and legacy id), every planet money, every count, every locale.
func test_l10n_fmt_real_calls_every_locale() -> void:
	var ids: Array[String] = ["cubes", "seeds", "parts"]
	for legacy: String in ["bolts", "data"]:
		if Currencies.canonical(legacy) != legacy:
			ids.append(legacy)
	var planets: Array[String] = ["", "verdance", "ochre", "tidewell", "rime", "anvil"]
	var runs := 0
	var bad: Array[String] = []
	for loc: String in LOCALES:
		TranslationServer.set_locale(loc)
		for cur: String in ids:
			for pl: String in planets:
				for n: int in COUNTS:
					var r: Variant = L10nFmt.reward(cur, n, pl)
					var a: Variant = L10nFmt.amount(cur, float(n), true, pl)
					var e: Variant = L10nFmt.amount(cur, float(n), false, pl, true)
					runs += 3
					for v: Variant in [r, a, e]:
						if not (v is String) or (v as String).is_empty() or "%" in (v as String):
							bad.append("[%s] %s %s n=%d -> %s" % [loc, cur, pl, n, str(v)])
		for v: Variant in [L10nFmt.part_label("Rusty", "Chassis Frame"), L10nFmt.stat_effect("10", true, "Scoopie", "speed"),
				L10nFmt.stat_effect("10", false, "", "speed"), L10nFmt.stat_effect("10", true, "", "speed"),
				L10nFmt.stat_effect("10", false, "Scoopie", "speed"), L10nFmt.rewards({"cubes": 25, "parts": 1, "seeds": 2})]:
			runs += 1
			if not (v is String) or "{" in (v as String) or (v as String).is_empty():
				bad.append("[%s] -> %s" % [loc, str(v)])
	for e: Variant in get_errors():
		e.handled = true
	TranslationServer.set_locale(_locale)
	gut.p("L10nFmt real calls: %d; bad %d" % [runs, bad.size()])
	for l: String in bad.slice(0, 20):
		gut.p("  " + l)
	assert_eq(bad, [] as Array[String])


## Strings shown through Tutorial.glyphs / glyphs_bb: a translation may only carry {tokens} that
## its msgid carries (a stray brace pair is replaced by a key glyph or "—").
func test_unsafe_tokens_in_translations() -> void:
	var stray: Array[String] = []
	var bb: Array[String] = []
	var bbre := RegEx.create_from_string("\\[/?(b|i|u|s|color|url|img|font|font_size|code|center|right|fill|indent|table|cell|wave|shake|rainbow)(=[^\\]]*)?\\]")
	var total := 0
	for loc: String in ["de", "es", "fr", "pt_BR", "ja", "zh_CN"]:
		var tr_res: Translation = load("res://locale/%s.po" % loc)
		for msg: String in tr_res.get_message_list():
			var out := tr_res.get_message(msg)
			if out == "" or msg == "":
				continue
			total += 1
			var want: Dictionary = {}
			for m: RegExMatch in _brace.search_all(msg):
				want[m.get_string()] = true
			for m: RegExMatch in _brace.search_all(out):
				if not want.has(m.get_string()):
					stray.append("[%s] %s -> %s" % [loc, JSON.stringify(msg), JSON.stringify(out)])
			if bbre.search(out) != null and bbre.search(msg) == null:
				bb.append("[%s] %s -> %s" % [loc, JSON.stringify(msg), JSON.stringify(out)])
	gut.p("translations scanned %d; stray {tokens} %d; BBCode not in msgid %d" % [total, stray.size(), bb.size()])
	for l: String in stray.slice(0, 15) + bb.slice(0, 15):
		gut.p("  " + l)
	assert_eq(stray, [] as Array[String])
	assert_eq(bb, [] as Array[String])
