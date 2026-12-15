extends RefCounted
## [f167] Player names across Windows and Mac: a truncation that never cuts a visible character in
## half, a check for characters that hide or reorder text, and detectors for a name reaching a
## file path or a machine path reaching saved or displayed data.
##
## Nothing here is wired in. ProfileSlots.clean_name is the live rule; docs/fable/F166.md (F167)
## has what it does to each name and the proposed two-line change.

## Windows device names: a file called one of these (with any extension) cannot be created.
const RESERVED: Array[String] = ["con", "prn", "aux", "nul", "com0", "com1", "com2", "com3", "com4", "com5", "com6", "com7",
	"com8", "com9", "lpt0", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9"]
const ZWJ: int = 0x200D


## True when code point `c` continues the visible character before it.
static func extends_previous(c: int) -> bool:
	return (c >= 0x0300 and c <= 0x036F) or (c >= 0x1AB0 and c <= 0x1AFF) or (c >= 0x1DC0 and c <= 0x1DFF) \
		or (c >= 0x20D0 and c <= 0x20FF) or (c >= 0xFE20 and c <= 0xFE2F) or (c >= 0xFE00 and c <= 0xFE0F) \
		or (c >= 0x1F3FB and c <= 0x1F3FF) or (c >= 0xE0020 and c <= 0xE007F) or c == ZWJ or c == 0x20E3 \
		or (c >= 0x0483 and c <= 0x0489) or (c >= 0x0591 and c <= 0x05BD) or (c >= 0x064B and c <= 0x065F) \
		or (c >= 0x093A and c <= 0x094F) or (c >= 0x0E31 and c <= 0x0E3A) or (c >= 0x3099 and c <= 0x309A)


static func _flag_half(c: int) -> bool:
	return c >= 0x1F1E6 and c <= 0x1F1FF


## Start offsets of each visible character (a base with its marks, a joined emoji, a flag pair).
static func clusters(s: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var flags: int = 0  # regional indicators in the current run
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		var joined: bool = i > 0 and (extends_previous(c) or s.unicode_at(i - 1) == ZWJ)
		if _flag_half(c):
			if flags % 2 == 1:
				joined = true
			flags += 1
		else:
			flags = 0
		if not joined:
			out.append(i)
	return out


## True when cutting `s` to its first `n` code points splits a visible character.
static func cut_splits(s: String, n: int) -> bool:
	return n > 0 and n < s.length() and not clusters(s).has(n)


## Characters that draw nothing or reorder the text around them: controls, bidi overrides and
## isolates, zero-width spaces, the byte-order mark, line and paragraph separators.
static func hidden(c: int) -> bool:
	return c < 0x20 or (c >= 0x7F and c <= 0x9F) or c == 0x200B or c == 0x200E or c == 0x200F or c == 0x061C \
		or (c >= 0x202A and c <= 0x202E) or (c >= 0x2066 and c <= 0x2069) or c == 0x2028 or c == 0x2029 \
		or c == 0xFEFF or c == 0x2060 or c == 0x00AD or (c >= 0xD800 and c <= 0xDFFF)


## The proposed rule: hidden characters become spaces or go, the result is at most `max_len` code
## points, and the cut falls between visible characters. A joiner left at either end is dropped.
static func safe_name(s: String, max_len: int = 24) -> String:
	var t: String = ""
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if c == 0x0A or c == 0x09 or c == 0x0D or c == 0x2028 or c == 0x2029:
			t += " "
		elif not hidden(c):
			t += String.chr(c)
	t = t.strip_edges()
	while t.length() > 0 and extends_previous(t.unicode_at(0)):
		t = t.substr(1)
	if t.length() > max_len:
		var keep: int = 0
		for start: int in clusters(t):
			if start > max_len:
				break
			keep = start
		t = t.substr(0, keep)
	while t.length() > 0 and t.unicode_at(t.length() - 1) == ZWJ:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges()


## True when `name` could not be a file name on Windows as it stands.
static func unsafe_as_file(name: String) -> bool:
	var stem: String = name.split(".")[0].strip_edges().to_lower()
	if RESERVED.has(stem) or name.ends_with(".") or name.ends_with(" ") or name == "":
		return true
	for ch: String in ["<", ">", ":", "\"", "/", "\\", "|", "?", "*"]:
		if name.contains(ch):
			return true
	for i: int in name.length():
		if name.unicode_at(i) < 0x20:
			return true
	return false


## Every file and folder under `dir`, as paths relative to it.
static func tree(dir: String, prefix: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f: String in DirAccess.get_files_at(dir):
		out.append(prefix + f)
	for sub: String in DirAccess.get_directories_at(dir):
		out.append(prefix + sub + "/")
		out.append_array(tree(dir.path_join(sub), prefix + sub + "/"))
	return out


## Strings inside `v` (any depth, keys too) that hold a machine path: one of `roots` (the user's
## data folder, the home folder), a drive letter, or a home folder pattern.
static func machine_paths(v: Variant, roots: PackedStringArray, out: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	if v is Dictionary:
		for k: Variant in v:
			machine_paths(k, roots, out)
			machine_paths(v[k], roots, out)
	elif v is Array:
		for x: Variant in v:
			machine_paths(x, roots, out)
	elif v is String or v is StringName:
		var s: String = str(v)
		var hit: bool = s.contains("/Users/") or s.contains("/home/") or s.contains("\\Users\\") or s.contains("AppData")
		for r: String in roots:
			if r != "" and s.contains(r):
				hit = true
		if not hit and s.length() > 2 and s[1] == ":" and (s[2] == "\\" or s[2] == "/"):
			hit = true
		if hit:
			out.append(s)
	return out
