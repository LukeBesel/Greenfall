extends RefCounted
## A language change under screens that are already built. Text set with tr() once (the title's menu,
## the pause menu, the bench's tabs) holds the finished words, not the key, and Godot only
## re-translates keys: the words are looked up in the language that was on and swapped here.

const PROPS: Array[StringName] = [&"text", &"tooltip_text", &"accessibility_name", &"placeholder_text"]


static func swap(root: Node, was: String, now: String) -> void:
	var words := table(was, now)
	if words.is_empty():
		return
	var todo: Array[Node] = [root]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is PromptLabel:  # it makes its own labels from the template
			var line: String = (n as PromptLabel).template
			if words.has(line):
				(n as PromptLabel).set_template(words[line])
			continue
		todo.append_array(n.get_children())
		if (n is Control and not n is LineEdit and not n is TextEdit) or n is Label3D:
			for p: StringName in PROPS:
				var shown: Variant = n.get(p)
				if not shown is String:
					continue
				var core: String = str(shown).strip_edges()  # some labels keep their distance with spaces
				if words.has(shown):
					n.set(p, words[shown])
				elif core != "" and words.has(core):
					n.set(p, str(shown).replace(core, words[core]))


## The words of every key in one language -> the same in the other, as they are and in capitals.
static func table(was: String, now: String) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	var from: Translation = _catalog(was)
	var to: Translation = _catalog(now)
	var book: Translation = from if from else to
	if book == null or was == now:
		return out
	var plain: Dictionary[String, bool] = {}  # words whose key is written like a name: "Map" before "map"
	for raw: String in book.get_message_list():
		var parts: PackedStringArray = raw.split("\u0004")
		var id: String = parts[-1]
		var context: String = parts[0] if parts.size() > 1 else ""
		var a: String = _word(from, id, context)
		var b: String = _word(to, id, context)
		var named: bool = id.left(1) != id.left(1).to_lower() and id != id.to_upper()
		if not out.has(a) or (named and not plain.has(a)):
			out[a] = b
			if named:
				plain[a] = true
	for a: String in out.keys():
		if not out.has(a.to_upper()):
			out[a.to_upper()] = out[a].to_upper()
	return out


static func _catalog(locale: String) -> Translation:
	var path := "res://locale/%s.po" % locale
	return load(path) as Translation if ResourceLoader.exists(path) else null


static func _word(book: Translation, id: StringName, context: StringName) -> String:
	var s: String = str(book.get_message(id, context)) if book else ""
	return s if s != "" else str(id)
