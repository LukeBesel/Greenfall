class_name LicensesPage
extends Control
## The notices the game has to carry, on a quiet page behind Settings > Gameplay > Licenses: the models and
## textures from docs/CREDITS.md (grouped by who made them), the fonts' licence and Godot's own. They are here
## because the ending shows only the title and slogan (ui/credits_roll.gd).

signal closed

var is_open: bool = true  # a screen of its own: the look stick leaves the list behind it alone (UIFeel.scroll_near)

const FONT_LICENSES: Array[String] = ["res://ui/fonts/barlow/OFL_Barlow.txt", "res://ui/fonts/OFL_AnonymousPro.txt",
	"res://ui/fonts/cjk/OFL_NotoSansCJK.txt"]

const SCROLL_SPEED: float = 900.0  ## px a second while up or down is held

var _text: RichTextLabel
var _owed: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.04, 0.07, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var vs: Vector2 = get_viewport_rect().size
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(860.0, vs.x - 24.0), minf(660.0, vs.y - 36.0))
	panel.add_theme_stylebox_override("panel", SettingsPanel.glass())
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	vb.add_child(UITheme.label(tr("Licenses").to_upper(), 28, BenchKit.HOLO))
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.threaded = true  # the engine's own list is long
	_text.focus_mode = Control.FOCUS_ALL
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 14)
	_text.add_theme_color_override("default_color", UITheme.CREAM)
	_text.text = page_text()
	vb.add_child(_text)
	var back := Button.new()
	back.text = tr("Back")
	Inst.tab(back, false)
	back.custom_minimum_size = Vector2(126, 36)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.pressed.connect(close)
	UITheme.juice(back)
	vb.add_child(back)
	# Up and down scroll, so left, right and Tab lead between the text and Back.
	for side: String in ["focus_neighbor_left", "focus_neighbor_right", "focus_next", "focus_previous"]:
		_text.set(side, _text.get_path_to(back))
		back.set(side, back.get_path_to(_text))
	for side: String in ["focus_neighbor_top", "focus_neighbor_bottom"]:
		_text.set(side, ^".")
	back.focus_neighbor_top = back.get_path_to(_text)
	_text.grab_focus.call_deferred()


## The text scrolls itself for the keyboard only; this does it for a controller as well.
func _process(delta: float) -> void:
	if _text.has_focus():
		var look: float = Input.get_axis("look_up", "look_down") if Settings.last_input_pad else 0.0
		_owed += clampf(Input.get_axis("ui_up", "ui_down") + look, -1.0, 1.0) * SCROLL_SPEED * delta
		if absf(_owed) >= 1.0:  # the bar moves in whole pixels
			_text.get_v_scroll_bar().value += _owed
			_owed = 0.0


func close() -> void:
	closed.emit()


## Everything on the page, as BBCode.
static func page_text() -> String:
	var gold: String = UITheme.ICE.to_html(false)
	var muted: String = UITheme.MUTED.to_html(false)
	var out: PackedStringArray = []
	for e: Array in entries():
		var t: String = _plain(str(e[1]))
		match str(e[0]):
			"head":
				out.append("[color=#%s]%s[/color]" % [gold, t])
			"small":
				out.append("[color=#%s]%s[/color]" % [muted, t])
			_:
				out.append(t)
	for path: String in FONT_LICENSES:
		out.append("\n[color=#%s]%s[/color]" % [muted, _plain(FileAccess.get_file_as_string(path))])
	out.append("\n[color=#%s]GODOT ENGINE[/color]" % gold)
	out.append("[color=#%s]%s" % [muted, _plain(Engine.get_license_text())])
	for part: Dictionary in Engine.get_copyright_info():
		out.append("\n" + _plain(str(part["name"])))
		for file: Dictionary in part["parts"]:
			for who: String in file["copyright"]:
				out.append("© " + _plain(who))
			out.append(_plain(str(file["license"])))
	var texts: Dictionary = Engine.get_license_info()
	for id: String in texts:
		out.append("\n" + _plain(id) + "\n" + _plain(str(texts[id])))
	out.append("[/color]")
	return "\n".join(out)


static func _plain(t: String) -> String:
	return t.replace("[", "[lb]")


## The notices as [kind, text] rows (pure: tests read it). Assets are grouped by author.
static func entries(md_path: String = "res://docs/CREDITS.md") -> Array:
	var out: Array = []
	# [ending] By where they came from: Quaternius's animals stood under the Poly Haven heading.
	var by_source: Dictionary = {"POLY HAVEN": {}, "QUATERNIUS": {}}
	var intro: Array[String] = []
	var tail: Array = []
	var in_tail: bool = false
	var f := FileAccess.open(md_path, FileAccess.READ)
	while f != null and not f.eof_reached():
		var line: String = f.get_line().strip_edges()
		if line.begins_with("| ") and not line.begins_with("| Asset") and not line.begins_with("|---"):
			var cells: PackedStringArray = line.split("|", false)
			if cells.size() < 3:
				continue
			var asset: String = cells[0].strip_edges()
			var paren: int = asset.find(" (`")
			if paren > 0:
				asset = asset.substr(0, paren)
			var source: String = "QUATERNIUS" if line.contains("quaternius.com") else "POLY HAVEN"
			var by_author: Dictionary = by_source[source]
			for a: String in cells[2].strip_edges().split(","):
				var who: String = a.strip_edges()
				if who == "":
					continue
				if not by_author.has(who):
					by_author[who] = []
				(by_author[who] as Array).append(asset)
		elif line.begins_with("## "):
			in_tail = true
			tail.append(["gap", ""])
			tail.append(["head", line.substr(3).to_upper()])
		elif in_tail and line != "":
			tail.append(["small", credit_text(line)])
		elif not in_tail and line != "" and not line.begins_with("#") and not line.begins_with("|") and not line.begins_with("Regenerated"):
			var said: String = credit_text(line)
			if said != "":
				intro.append(said)
	out.append(["name", TranslationServer.translate("Code, procedural meshes, synthesised music and sound, and writing are original to Greenfall.")])
	out.append(["name", TranslationServer.translate("Music by Lucas")])  # [tunes]
	out.append(["small", TranslationServer.translate("Built with the Godot Engine.")])
	out.append(["gap", ""])
	for s: String in intro:
		out.append(["small", s])
	for source: String in by_source:
		var by_author: Dictionary = by_source[source]
		if by_author.is_empty():
			continue
		out.append(["gap", ""])
		# TRANSLATORS: a heading in the credits; {source} is a website's name (Poly Haven, Quaternius).
		out.append(["head", TranslationServer.translate("MODELS AND TEXTURES FROM {source}").format({"source": source})])
		out.append(["small", TranslationServer.translate("Free for everyone to use (CC0). Thank you.")])
		for who: String in by_author:
			out.append(["name", who])
			out.append(["small", ", ".join(PackedStringArray(by_author[who]))])
	out.append_array(tail)
	return out


## A line of docs/CREDITS.md as it is read on screen: links and code marks go, and so do the notes
## to the people who keep the file ("Review the ...", "The table below ...", file paths in brackets).
static func credit_text(line: String) -> String:
	var links := RegEx.create_from_string(r"\[([^\]]+)\]\([^)]+\)")
	var paths := RegEx.create_from_string(r",? ?`[^`]*/[^`]*`( and `[^`]*`)?")
	var t: String = links.sub(line, "$1", true).replace(" (https://polyhaven.com)", "")
	var keep: PackedStringArray = []
	for part: String in t.split(". ", false):
		if part.begins_with("Review the") or part.begins_with("The table below"):
			continue
		keep.append(part)
	t = paths.sub(". ".join(keep), "", true).replace(" in were ", " were ").replace("`", "").strip_edges()
	return t
