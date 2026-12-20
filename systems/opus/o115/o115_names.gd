extends RefCounted
## O115 helpers and proposed name cleaners (headless only; never loaded at startup).
## The proposed production diff in docs/opus/O115.md copies clean_text() into
## ProfileSlots.clean_name / RobotBuilder.rename and format_once() into Wren.say.

const _POOL: Array[String] = [
	"a", "Z", "m", "0", " ", "  ", "'", "%", "%s", "%d", "{", "}", "{name}", "{robot}", "[b]", "[/b]", "\\", "\"",
	"\u0301", "\u0308", "\u0327", "\u20DD", "\u200D", "\u200B", "\u2060", "\uFE0F", "\u202E", "\u00A0", "\u3000",
	"é", "e\u0301", "👩", "🚀", "👩‍🚀", "👨‍👩‍👧‍👦", "🏽", "🇫", "🇷", "🇫🇷", "1️⃣",
	"\u1112", "\u1161", "\u11AB", "한", "न", "म", "्", "स", "ت", "م", "ر", "ש", "緑", "𝔊", "𐐷",
	"\n", "\t", "\r", "\u0000", "\u0085", "\u2028", "\u2029", "\u001B",
]

static var _ctrl := RegEx.create_from_string(r"[\p{Cc}\p{Zl}\p{Zp}]")
static var _cluster := RegEx.create_from_string(r"\X")
static var _visible := RegEx.create_from_string(r"[^\p{Z}\p{C}\p{M}\s]")


static func random_name(rng: RandomNumberGenerator) -> String:
	var s := ""
	for i: int in rng.randi_range(0, 40):
		s += _POOL[rng.randi_range(0, _POOL.size() - 1)]
	return s


static func has_visible(s: String) -> bool:
	return _visible.search(s) != null


## Grapheme cluster end offsets of s (code point indices).
static func boundaries(s: String) -> Array[int]:
	var out: Array[int] = [0]
	for m: RegExMatch in _cluster.search_all(s):
		out.append(m.get_end())
	return out


## "" when `cleaned` is a valid clean of `input` for a limit of `max_len` code points.
static func name_violation(input: String, cleaned: String, max_len: int, cleaner: Callable = Callable()) -> String:
	if _ctrl.search(cleaned) != null:
		return "control"
	if cleaned.length() > max_len:
		return "length"
	if cleaned != cleaned.strip_edges():
		return "edges"
	var t := _ctrl.sub(input, " ", true).strip_edges()
	if not t.begins_with(cleaned):
		return "not-a-prefix"
	if not (cleaned.length() in boundaries(t)):
		return "split-grapheme"
	if cleaner.is_valid() and str(cleaner.call(cleaned)) != cleaned:
		return "not-idempotent"
	return ""


## Proposed shared cleaner: one line, trimmed, at most max_len code points, never split a
## grapheme, and never empty when the first grapheme alone exceeds the limit (then its leading
## code points are kept: a base letter with some of its marks).
static func clean_text(s: String, max_len: int) -> String:
	var t := _ctrl.sub(s, " ", true).strip_edges()
	if t.length() <= max_len:
		return t
	var end := 0
	while end < max_len:
		var found := _cluster.search(t, end)
		if not found or found.get_end() > max_len:
			break
		end = found.get_end()
	if end == 0:
		end = max_len  # one oversized cluster (stacked marks): a visible, shortened name
	return t.left(end).strip_edges()


static func clean_robot_name(s: String) -> String:
	return clean_text(s, 16)


static func display_name_fixed(prof: Dictionary, n: int) -> String:
	var raw: Variant = prof.get("name", "")
	var nm: String = clean_text(raw, 24) if raw is String else ""
	return nm if nm != "" else TranslationServer.translate("Profile %d") % n



## Single-pass {key} substitution: an inserted value is never scanned again.
static func format_once(template: String, vars: Dictionary) -> String:
	var out := ""
	var i := 0
	while i < template.length():
		var a := template.find("{", i)
		if a < 0:
			break
		var b := template.find("}", a + 1)
		if b < 0:
			break
		var key := template.substr(a + 1, b - a - 1)
		if vars.has(key):
			out += template.substr(i, a - i) + str(vars[key])
		else:
			out += template.substr(i, b + 1 - i)
		i = b + 1
	return out + template.substr(i)
