class_name ReadableUI
extends RefCounted
## [deck] Readability floor for handheld screens (Steam Deck at 1280x800): every Label, Button
## and RichTextLabel that enters the tree gets at least Settings.MIN_FONT_PX, whatever size its
## screen asked for. One hook instead of editing every screen; sizes below 4 px are treated as
## deliberate (hidden helper labels) and left alone.
## [a11y] Also the Text size setting: every such size (after the floor) is multiplied by
## Settings.text_factor(). The size a screen asked for is kept in meta, so a screen that sets a new
## size later (theme_changed) is scaled again from its own number, and a change of Text size
## rescales the whole tree at once. Text that opts out: meta "a11y_text_fixed" (the subtitle bar
## scales its own presets). Text drawn in code with draw_string() asks px() for its size instead.
## The same node hook gives new interface items the colour-blind material (ColorblindPalette).

const PROPS: Dictionary = {
	"Label": ["font_size"],
	"Button": ["font_size"],
	"LineEdit": ["font_size"],
	"RichTextLabel": ["normal_font_size", "bold_font_size", "italics_font_size", "mono_font_size"],
}
const META := &"_a11y_fs"  # prop -> [size the screen asked for, size applied]
const HOOKED := &"_a11y_hooked"

## The text multiplier in force (Settings.text_factor() when it was last applied).
static var scale: float = 1.0


static func install(tree: SceneTree) -> void:
	if tree.node_added.is_connected(_on_added):
		return
	tree.node_added.connect(_on_added)


static func _on_added(n: Node) -> void:
	if ColorblindPalette.applied_mode() != ColorblindPalette.Mode.OFF:
		ColorblindPalette.apply_to(n)
	if not n is Control or _props(n as Control).is_empty():
		return
	var c: Control = n as Control
	enforce(c)
	if not c.has_meta(HOOKED):
		c.set_meta(HOOKED, true)
		c.theme_changed.connect(func() -> void: enforce(c))  # a size set later is scaled too
	# Screens often set the size override right after add_child: check again next frame.
	var ref: WeakRef = weakref(n)
	(func() -> void:
		var o: Object = ref.get_ref()
		if o != null and (o as Node).is_inside_tree():
			enforce(o as Control)).call_deferred()


static func _props(c: Control) -> Array:
	if c is RichTextLabel:
		return PROPS["RichTextLabel"]
	if c is Label:
		return PROPS["Label"]
	if c is Button:
		return PROPS["Button"]
	if c is LineEdit:
		return PROPS["LineEdit"]
	return []


## The size a screen asked for -> the size shown (floor, then Text size). Pure; tested.
static func size_for(asked: int, floor_px: int = Settings.MIN_FONT_PX, factor: float = -1.0) -> int:
	if asked < 4:
		return asked
	if factor < 0.0:
		factor = scale
	return roundi(maxi(asked, floor_px) * factor)


## The size for text drawn in code (draw_string): `n` at the player's Text size.
static func px(n: int) -> int:
	return roundi(n * Settings.text_factor())


## The same for a box that cannot grow: as large as still fits `room`, never smaller than `n`.
static func fit_px(f: Font, text: String, n: int, room: float) -> int:
	var p: int = px(n)
	while p > n and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, p).x > room:
		p -= 1
	return p


## How much larger a part of the HUD that is drawn whole (the tool dock, the compass, the markers) is
## drawn: HUD size and Text size together, so its boxes grow with its words. Parts made of Labels take
## Settings.hud_factor() alone: their text follows Text size by itself.
static func drawn() -> float:
	return Settings.hud_factor() * Settings.text_factor()


## Brings `c`'s font size(s) to the floor and the Text size. Returns true when something changed.
static func enforce(c: Control, floor_px: int = Settings.MIN_FONT_PX) -> bool:
	if c.has_meta(&"a11y_text_fixed"):
		return false
	var props: Array = _props(c)
	if props.is_empty():
		return false
	var rec: Dictionary = c.get_meta(META, {})
	var changed: bool = false
	for p: String in props:
		var fs: int = c.get_theme_font_size(p)
		var asked: int = fs
		if rec.has(p) and int(rec[p][1]) == fs:
			asked = int(rec[p][0])  # the size on screen is ours: keep the screen's own number
		var want: int = size_for(asked, floor_px)
		rec[p] = [asked, want]
		if want != fs:
			c.set_meta(META, rec)
			c.add_theme_font_size_override(p, want)
			changed = true
	c.set_meta(META, rec)
	return changed


## Sets the Text size multiplier and rescales every text already on screen.
static func set_scale(factor: float, tree: SceneTree) -> void:
	if is_equal_approx(factor, scale):
		return
	scale = factor
	if tree:
		_walk(tree.root)


static func _walk(n: Node) -> void:
	if n is Control:
		enforce(n as Control)
	for c: Node in n.get_children(true):
		_walk(c)
