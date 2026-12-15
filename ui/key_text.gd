class_name KeyText
extends RefCounted
## [keys] Keys inside running text. One markup for "a key goes here", read three ways:
##  - "{action}"                 a token in source text (data, tr() strings): "Hold {scoop} to pick up trash"
##  - "[key=action]NAME[/key]"   the same key with its current name kept beside it, for text that
##                               is also read as words (Tutorial.glyphs_bb, the checklist card, the
##                               walks that look for "LMB" in the card)
##  - plain()                    words only: "Hold [LMB] to pick up trash" (logs, tests, world text
##                               that can't hold a badge, a Label's own measure)
## KeyLabel draws either markup with real badges (PromptGlyph) inline; the name in a mark is never
## trusted for drawing: the badge is always the action's binding on the device in use, so an old
## line follows a device switch or a rebind at once.
## Only real actions (InputMap) and the badge pseudo-actions (@move, @look, @dpad, #N pad buttons)
## count: "{fuel}" or "{planet}" in a format string stays as it is.

const OPEN: String = "[key="
const CLOSE: String = "[/key]"


## True when `a` names something a badge can be drawn for.
static func is_key(a: String) -> bool:
	if a == "":
		return false
	if a in ["@move", "@look", "@dpad"]:
		return true
	if a.begins_with("#"):
		return a.substr(1).is_valid_int()
	return InputMap.has_action(a)


## The key's short name on the device in use ("E", "LMB", "A", "RT", "WASD").
static func name_of(a: String) -> String:
	if a.begins_with("@") or a.begins_with("#"):
		var t: String = str(PromptGlyph.spec_for(a, Settings.last_input_pad).get("text", ""))
		if t != "":
			return t
		match a:
			"@look": return TranslationServer.translate("Mouse") if not Settings.last_input_pad else "R"
			"@dpad": return TranslationServer.translate("D-pad")
		return "—"
	return Settings.glyph(a)


## One key as a mark: "[key=scoop]LMB[/key]".
static func mark(a: String) -> String:
	return "%s%s]%s%s" % [OPEN, a, name_of(a), CLOSE]


## Every "{action}" token as a mark (other "{...}" stay).
static func marks(t: String) -> String:
	var out: String = ""
	for p: Array in parts(t):
		out += mark(str(p[1])) if p[0] == "key" else str(p[1])
	return out


## The text as words: each key as its name, in brackets by default ("Press [E] to open").
static func plain(t: String, brackets: bool = true) -> String:
	var out: String = ""
	for p: Array in parts(t):
		if p[0] == "key":
			out += ("[%s]" if brackets else "%s") % name_of(str(p[1]))
		else:
			out += str(p[1])
	return out


## True when the text holds at least one key (token or mark).
static func has_keys(t: String) -> bool:
	if not ("{" in t or OPEN in t):
		return false
	return parts(t).any(func(p: Array) -> bool: return p[0] == "key")


## [["text", s] | ["key", action]] in order; neighbouring text merged. Pure apart from InputMap.
static func parts(t: String) -> Array:
	var out: Array = []
	var buf: String = ""
	var i: int = 0
	var n: int = t.length()
	while i < n:
		var c: String = t[i]
		if c == "{":
			var j: int = t.find("}", i + 1)
			if j > i:
				var a: String = t.substr(i + 1, j - i - 1)
				if is_key(a):
					if buf != "":
						out.append(["text", buf])
						buf = ""
					out.append(["key", a])
					i = j + 1
					continue
		elif c == "[" and t.substr(i, OPEN.length()) == OPEN:
			var e: int = t.find("]", i + OPEN.length())
			var k: int = t.find(CLOSE, e + 1) if e > 0 else -1
			if e > 0 and k > 0:
				var a2: String = t.substr(i + OPEN.length(), e - i - OPEN.length())
				if is_key(a2):
					if buf != "":
						out.append(["text", buf])
						buf = ""
					out.append(["key", a2])
					i = k + CLOSE.length()
					continue
		buf += c
		i += 1
	if buf != "":
		out.append(["text", buf])
	return out


## [keys] The keyed line for `shown`, a plain(src) that a layout broke into lines (a space made a
## "\n", or a "\n" put between two CJK characters): the same breaks, the keys as "{action}"
## tokens, so plain() of the result is `shown` again. "" when `shown` is not that (scrambled,
## renamed, a break inside a key).
static func rekey(shown: String, src: String) -> String:
	var out: String = ""
	var i: int = 0
	var n: int = shown.length()
	for p: Array in parts(src):
		if p[0] == "key":
			if i < n and shown[i] == "\n":
				out += "\n"
				i += 1
			var nm: String = "[%s]" % name_of(str(p[1]))
			if shown.substr(i, nm.length()) != nm:
				return ""
			out += "{%s}" % str(p[1])
			i += nm.length()
			continue
		for c: String in str(p[1]):
			if i >= n:
				return ""
			var d: String = shown[i]
			if d == c:
				out += c
				i += 1
			elif d == "\n" and c == " ":
				out += "\n"
				i += 1
			elif d == "\n" and i + 1 < n and shown[i + 1] == c:
				out += "\n" + c
				i += 2
			else:
				return ""
	return out if i == n else ""


## [keys] The keyed run of `src` whose words are `piece` (one chunk of a long toast, cut from
## plain(src)), its keys as "{action}" tokens. "" when `piece` is not a run of plain(src) or would
## cut a key in two.
static func piece_of(src: String, piece: String) -> String:
	var words: String = ""
	var spans: Array = []  # [start, end, keyed text, is a key]
	for p: Array in parts(src):
		var s0: int = words.length()
		if p[0] == "key":
			words += "[%s]" % name_of(str(p[1]))
			spans.append([s0, words.length(), "{%s}" % str(p[1]), true])
		else:
			words += str(p[1])
			spans.append([s0, words.length(), str(p[1]), false])
	var at: int = words.find(piece) if piece != "" else -1
	if at < 0:
		return ""
	var end: int = at + piece.length()
	var out: String = ""
	for sp: Array in spans:
		var a: int = maxi(int(sp[0]), at)
		var b: int = mini(int(sp[1]), end)
		if a >= b:
			continue
		if bool(sp[3]):
			if a != int(sp[0]) or b != int(sp[1]):
				return ""
			out += str(sp[2])
		else:
			out += str(sp[2]).substr(a - int(sp[0]), b - a)
	return out


## Keys as "{action}" tokens with single spaces round them ("Press  {open_globe}  to see" ->
## "Press {open_globe} to see"): a badge carries its own margin. Other spacing is left alone.
static func tidy(t: String) -> String:
	var ps: Array = parts(t)
	var out: String = ""
	for i: int in ps.size():
		if ps[i][0] == "key":
			out += "{%s}" % str(ps[i][1])
			continue
		var s: String = str(ps[i][1])
		if i > 0 and ps[i - 1][0] == "key" and s.begins_with(" "):
			s = " " + s.lstrip(" ")
		if i < ps.size() - 1 and ps[i + 1][0] == "key" and s.ends_with(" "):
			s = s.rstrip(" ") + " "
		out += s
	return out


## A card line from checklist text: other BBCode tags out, marks kept, spaces evened
## ("Hold  [key=scoop]LMB[/key]  to scoop" -> "Hold [key=scoop]LMB[/key] to scoop").
static func squash(t: String) -> String:
	var re := RegEx.create_from_string("\\[(?!key=|/key\\])[^\\]]*\\]")
	var s: String = re.sub(t, "", true).strip_edges()
	while "  " in s:
		s = s.replace("  ", " ")
	return s


## [keys] A translated format line with its "%s" slots filled by keys as "{action}" tokens, for a
## line the message bar shows (it draws the badge): "Press [%s] to make a bale." -> "Press {cube}
## to make a bale." A slot's own brackets go, the badge is the bracket. Pure.
static func fill(fmt: String, actions: Array) -> String:
	var toks: Array = []
	for a: Variant in actions:
		toks.append("{%s}" % str(a))
	return fmt.replace("[%s]", "%s") % toks


## [keys] Old hint lines that spell keys as words ("Esc  Skip", "Enter / A  choose      Esc / B
## back", French "Échap" / "Entrée"): the words become the device in use's own names, so a pad
## never reads a keyboard word. Translations keep their wording; only the key names change.
const WORD_KEYS: Array = [
	["Enter / A", "ui_accept"], ["Entrée / A", "ui_accept"],
	["Esc / B", "ui_cancel"], ["Échap / B", "ui_cancel"],
	["Esc", "ui_cancel"], ["Échap", "ui_cancel"],
]


static func device_words(t: String) -> String:
	for w: Array in WORD_KEYS:
		if str(w[0]) in t:
			t = t.replace(str(w[0]), Settings.glyph(str(w[1])))
	return t


## [keys] Gameplay actions whose "[NAME]" in finished text is read back as a key (from_plain), in
## the order a clash is settled (two actions on one key: the first named here wins).
const READ_BACK: Array[String] = ["interact", "scoop", "cube", "drop", "glim_scan", "boost", "jump",
	"open_globe", "open_radio", "open_codex", "open_upgrades", "open_command", "lens_view",
	"garden_mode", "tool_plant", "tool_water", "photo_mode"]


## [keys] Text already written with key names ("Follow the signal and press [E] to dig.", built
## with Settings.glyph by code and tests that read words) as keyed text: each "[NAME]" that is the
## current name of a READ_BACK action becomes its "{action}" token, so a KeyLabel draws the badge.
## Anything else in brackets stays. Pure apart from the bindings.
static func from_plain(t: String) -> String:
	if not "[" in t:
		return t
	var names: Dictionary = {}
	for a: String in READ_BACK:
		if not InputMap.has_action(a):
			continue
		var n: String = Settings.glyph(a)
		if n != "" and n != "—" and not names.has(n):
			names[n] = a
	var out: String = ""
	var i: int = 0
	while i < t.length():
		var j: int = t.find("[", i)
		if j < 0:
			out += t.substr(i)
			break
		var k: int = t.find("]", j + 1)
		if k < 0:
			out += t.substr(i)
			break
		out += t.substr(i, j - i)
		var n2: String = t.substr(j + 1, k - j - 1)
		if names.has(n2) and t.substr(j, OPEN.length()) != OPEN:
			out += "{%s}" % str(names[n2])
		else:
			out += t.substr(j, k - j + 1)
		i = k + 1
	return out
