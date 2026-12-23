class_name ColorblindPalette
extends RefCounted
## [a11y] Colour-blind modes for the game's four meaning colours (docs/ART_DIRECTION.md):
##   amber = the one next step / usable, red = no / danger, green = clean, cyan = Lumi.
## Under protanopia and deuteranopia the shipped red, amber and green fall close together, and
## under tritanopia green meets Lumi's cyan and red meets amber (tests/test_colorblind.gd measures
## it). Each mode keeps Lumi's cyan and moves red and green (and, for deuteranopia and tritanopia,
## amber to a clear yellow) to colours that stay apart for that vision: picked by searching OKLCh
## for the largest CIEDE2000 gap under the Machado 2009 simulation and under normal vision, kept
## apart from the cream body text, and readable (4.5:1 or more) on the HUD's text halo over a
## bright sky. Gaps (closest pair, own vision): protanopia 23, deuteranopia 21, tritanopia 26;
## the shipped colours: 16, 10, 9.
##
## How it reaches the screen: one shared canvas material (ui/colorblind_remap.gdshader) on every 2D
## item of the interface remaps the amber, red and green hue bands to the mode's colours. Text, panels, bars and icons drawn in code all follow, so no
## screen needs its own colour-blind branch. Off: no material anywhere (the normal art, untouched).
## remap() is the same maths in GDScript (tests; anything that needs the colour in code).
## Not remapped: pictures (TextureRect, Sprite2D), 3D views shown in the UI (SubViewportContainer)
## and the survey map, which has its own colour-blind palette (UITheme.globe_state_color).

enum Mode { OFF, PROTANOPIA, DEUTERANOPIA, TRITANOPIA }

# l10n:begin
const MODE_NAMES: Array[String] = ["Off", "Protanopia (red-weak)", "Deuteranopia (green-weak)", "Tritanopia (blue-weak)"]
# l10n:end

## The four meaning colours as the art has them.
const NEXT := Color(1.0, 0.7, 0.26)        # amber #ffb342 (UITheme.GOLD)
const DANGER := Color(1.0, 0.45, 0.35)     # the HUD's "no" red
const CLEAN := Color(0.62, 0.86, 0.66)     # UITheme.GREEN
const LUMI := Color(0.55, 0.9, 1.0)        # Lumi's cyan (BenchKit.HOLO)
const ROLES: Array[StringName] = [&"next", &"danger", &"clean", &"lumi"]

## Per mode, the colours that move. Lumi's cyan never does; amber stays for protanopia.
const TARGETS: Dictionary = {
	Mode.PROTANOPIA: {&"danger": Color("#d875de"), &"clean": Color("#32ae9b")},  # orchid, teal
	Mode.DEUTERANOPIA: {&"next": Color("#f7ea3c"), &"danger": Color("#e2856d"), &"clean": Color("#66a79a")},  # lemon, terracotta, sea green
	Mode.TRITANOPIA: {&"next": Color("#f7dc1f"), &"danger": Color("#fd704d"), &"clean": Color("#8ea071")},  # gold, coral, sage
}

## Hue bands (OKLCh degrees) the remap acts on: [centre, half width at full strength, fade width].
## The UI's reds sit at 27..40 degrees, its ambers at 60..84, its greens at 145..163, cyan at 218+.
const BANDS: Dictionary = {
	&"next": Vector3(73.0, 17.0, 8.0),
	&"danger": Vector3(26.0, 16.0, 8.0),
	&"clean": Vector3(152.0, 20.0, 14.0),
}
## Each band's anchor (OKLCh: lightness, chroma, hue): the typical UI colour of that meaning.
const ANCHORS: Dictionary = {
	&"next": Vector3(0.82, 0.151, 72.6),
	&"danger": Vector3(0.72, 0.17, 31.0),
	&"clean": Vector3(0.87, 0.15, 151.0),
}
## How far each colour in a band is drawn onto its anchor's new colour (0 = keeps its own shade,
## 1 = all shades become one). 0.75 keeps a little of the art's variety and keeps every shade of
## one meaning apart from every shade of another (tested over the shades the HUD uses). Only text-
## bright colours are drawn in: below ATTRACT_L the pull fades out, so dark tints (a pressed button,
## a dimmed panel) keep their depth and only turn.
const ATTRACT: float = 0.75
const ATTRACT_L := Vector2(0.35, 0.6)
## Grey, cream and dark colours (chroma below this) are never touched.
const CHROMA_GATE := Vector2(0.03, 0.07)
## A remapped colour is not made darker than this OKLab lightness (keeps 4.5:1 on the HUD halo).
const L_FLOOR: float = 0.68

const SHADER_PATH: String = "res://ui/colorblind_remap.gdshader"

static var _mat: ShaderMaterial
static var _applied_mode: int = Mode.OFF


static func mode_now() -> int:
	return int(Settings.colorblind_mode) if Settings else Mode.OFF


## The colour a meaning has in `mode` (-1 = the current setting).
static func role_color(role: StringName, mode: int = -1) -> Color:
	if mode < 0:
		mode = mode_now()
	var base: Color = {&"next": NEXT, &"danger": DANGER, &"clean": CLEAN, &"lumi": LUMI}.get(role, Color.WHITE)
	if TARGETS.has(mode) and (TARGETS[mode] as Dictionary).has(role):
		return TARGETS[mode][role]
	return base


## Per band, for `mode`: [hue shift (deg), ln lightness ratio, ln chroma ratio] from anchor to target.
static func shift_for(mode: int, band: StringName) -> Vector3:
	var a: Vector3 = ANCHORS[band]
	if not TARGETS.has(mode) or not (TARGETS[mode] as Dictionary).has(band):
		return Vector3.ZERO
	var t: Vector3 = ColorCheck.oklch(TARGETS[mode][band])
	return Vector3(ColorCheck.hue_diff(a.z, t.z), log(t.x / a.x), log(t.y / a.y))


static func _band_weight(h: float, band: Vector3) -> float:
	var d: float = absf(ColorCheck.hue_diff(band.x, h))
	return 1.0 - smoothstep(band.y, band.y + band.z, d)


## `c` as the interface shows it in `mode` (-1 = the current setting). The shader does the same.
static func remap(c: Color, mode: int = -1) -> Color:
	if mode < 0:
		mode = mode_now()
	if not TARGETS.has(mode):
		return c
	var lch: Vector3 = ColorCheck.oklch(c)
	var gate: float = smoothstep(CHROMA_GATE.x, CHROMA_GATE.y, lch.y)
	if gate <= 0.0:
		return c
	var dh: float = 0.0
	var ln_l: float = 0.0
	var ln_c: float = 0.0
	var pull: float = ATTRACT * smoothstep(ATTRACT_L.x, ATTRACT_L.y, lch.x)
	for band: StringName in BANDS:
		var w: float = _band_weight(lch.z, BANDS[band]) * gate
		if w <= 0.0:
			continue
		var a: Vector3 = ANCHORS[band]
		var s: Vector3 = shift_for(mode, band)
		dh += w * (s.x + pull * ColorCheck.hue_diff(lch.z, a.z))
		ln_l += w * (s.y + pull * (log(a.x) - log(maxf(lch.x, 0.0001))))
		ln_c += w * (s.z + pull * (log(a.y) - log(maxf(lch.y, 0.0001))))
	if dh == 0.0 and ln_l == 0.0 and ln_c == 0.0:
		return c
	var l2: float = maxf(lch.x * exp(ln_l), minf(lch.x, L_FLOOR))
	return ColorCheck.from_oklch(Vector3(l2, lch.y * exp(ln_c), lch.z + dh), c.a)


# --- The canvas material -------------------------------------------------------------------

## The shared material for `mode` (null when Off).
static func material(mode: int = -1) -> ShaderMaterial:
	if mode < 0:
		mode = mode_now()
	if not TARGETS.has(mode):
		return null
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(SHADER_PATH) as Shader
	var i: int = 0
	for band: StringName in BANDS:
		var b: Vector3 = BANDS[band]
		var a: Vector3 = ANCHORS[band]
		_mat.set_shader_parameter("band%d" % i, Vector4(b.x, b.y, b.z, 0.0))
		_mat.set_shader_parameter("anchor%d" % i, Vector4(a.x, a.y, a.z, 0.0))
		var s: Vector3 = shift_for(mode, band)
		_mat.set_shader_parameter("shift%d" % i, Vector4(s.x, s.y, s.z, 0.0))
		i += 1
	_mat.set_shader_parameter("attract", ATTRACT)
	_mat.set_shader_parameter("attract_l", ATTRACT_L)
	_mat.set_shader_parameter("chroma_gate", CHROMA_GATE)
	_mat.set_shader_parameter("l_floor", L_FLOOR)
	return _mat


## Whether the remap belongs on `n`: 2D interface items, not pictures, 3D views or the survey map.
static func eligible(n: Node) -> bool:
	if not n is CanvasItem:
		return false
	if n is TextureRect or n is SubViewportContainer or n is Sprite2D or n is AnimatedSprite2D \
			or n is VideoStreamPlayer or n is NinePatchRect or n is MeshInstance2D or n is GPUParticles2D:
		return false
	var p: Node = n
	while p != null:
		if Later.is_a(p, &"GlobeView") or p.has_meta(&"a11y_own_palette"):
			return false
		p = p.get_parent()
	return true


## Puts the material on (or takes it off) one node, never replacing a material of its own.
static func apply_to(n: Node) -> void:
	if not n is CanvasItem:
		return
	var ci: CanvasItem = n
	var m: ShaderMaterial = _mat if _applied_mode != Mode.OFF else null
	if m != null:
		if ci.material == null and eligible(n):
			ci.material = m
	elif _mat != null and ci.material == _mat:
		ci.material = null


## Applies the current mode to the whole tree when it changed (Settings calls this on every change).
static func apply(tree: SceneTree, force: bool = false) -> void:
	var mode: int = mode_now()
	if mode == _applied_mode and not force:
		return
	_applied_mode = mode
	material(mode)
	if tree == null:
		return
	_walk(tree.root)


static func _walk(n: Node) -> void:
	apply_to(n)
	for c: Node in n.get_children(true):
		_walk(c)


## The mode the tree has now (ReadableUI's node hook reads it for new nodes).
static func applied_mode() -> int:
	return _applied_mode
