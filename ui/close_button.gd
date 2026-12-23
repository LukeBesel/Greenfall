class_name CloseButton
extends Button
## The Close button of every full screen: the word and the drawn key that does it (Esc, or the
## controller's button), at the right end of the header. Follows the device in use and the language.

const PX: int = 16
const HEIGHT: float = 40.0
const PAD: float = 12.0
const GAP: float = 8.0

var glyph: PromptGlyph


func _init(action: String = "ui_cancel") -> void:
	Inst.secondary(self)
	add_theme_font_size_override("font_size", PX)
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size.y = HEIGHT
	glyph = PromptGlyph.new(action, PX)
	glyph.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	glyph.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	glyph.offset_right = -PAD
	glyph.offset_left = -PAD
	add_child(glyph)
	glyph.minimum_size_changed.connect(_make_room)
	_word()


func _ready() -> void:
	_make_room()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and glyph:
		_word()


func _word() -> void:
	text = TranslationServer.translate("Close")


## The word keeps clear of the key, whatever the key's width.
func _make_room() -> void:
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb: StyleBox = get_theme_stylebox(state)
		sb.content_margin_left = PAD
		sb.content_margin_right = PAD + GAP + glyph.get_combined_minimum_size().x
	update_minimum_size()
