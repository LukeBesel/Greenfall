extends CanvasLayer
## The photograph in Lumi's hand (ochre_moment_photos.gd): large in the middle when he takes it out at
## the box, small at the left edge while he looks for the place. It takes no keys and goes by itself.

const Art: GDScript = preload("ochre_moment_photos_art.gd")
const View: GDScript = preload("ochre_moment_photos_view.gd")
const LARGE: float = 1.7
const SMALL: float = 0.92

var world: Node
var left_s: float = 0.0
var small: bool = false

var _card: PanelContainer
var _pic: TextureRect
var _words: Label
var _place: Label


func _init() -> void:
	layer = 4  # under the HUD's own words
	visible = false


func _ready() -> void:
	var box: StyleBoxFlat = UITheme.box(Color(0.93, 0.89, 0.8), Color(0.6, 0.52, 0.42), 1, 2, 9)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 8
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", box)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(rows)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(_pic)
	_words = _label(rows, View.hand())
	_place = _label(rows, UITheme.face("semibold", 1))


func _label(rows: Control, font: Font) -> Label:
	var l: Label = UITheme.label("", 14, Color(0.25, 0.17, 0.11))
	l.add_theme_font_override("font", font)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(l)
	return l


func show_photo(kind: String, words: String, place: String, in_corner: bool, seconds: float) -> void:
	small = in_corner
	left_s = seconds
	_pic.texture = ImageTexture.create_from_image(Art.picture(kind))
	_words.text = words
	_place.text = place
	_pic.custom_minimum_size = Vector2(Art.SIZE) * (SMALL if small else LARGE)
	for l: Label in [_words, _place]:
		l.custom_minimum_size.x = _pic.custom_minimum_size.x  # a wrapped label without a width asks for a tall column
	_words.visible = not small  # the small one only has to be recognised
	_words.add_theme_font_size_override("font_size", 19)
	_place.add_theme_font_size_override("font_size", 13 if small else 15)
	if not visible:
		_card.modulate.a = 0.0
	visible = true
	_card.reset_size()


func put_away() -> void:
	left_s = minf(left_s, 0.0)


func _process(delta: float) -> void:
	if not visible:
		return
	left_s -= delta
	var hud: Variant = world.get("hud") if is_instance_valid(world) else null
	var shown: bool = left_s > 0.0 and not (is_instance_valid(hud) and hud is CanvasLayer and not (hud as CanvasLayer).visible)
	if world.has_method("any_modal_open") and world.any_modal_open():
		shown = false
	_card.modulate.a = move_toward(_card.modulate.a, 1.0 if shown else 0.0, delta * 2.5)
	if _card.modulate.a <= 0.0 and left_s <= 0.0:
		visible = false
		return
	var screen: Vector2 = _card.get_viewport_rect().size
	var size: Vector2 = _card.get_combined_minimum_size()
	_card.size = size
	if small:
		var inset: float = maxf(0.0, (screen.x - screen.y * HudReadable.MAX_ASPECT) * 0.5)
		_card.position = Vector2(inset + HudReadable.SAFE, 128.0)
	else:
		_card.position = Vector2((screen.x - size.x) * 0.5, maxf(24.0, screen.y * 0.42 - size.y * 0.5))
