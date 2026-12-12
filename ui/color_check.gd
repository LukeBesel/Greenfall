class_name ColorCheck
extends RefCounted
## [a11y] Colour maths for the accessibility checks (tests/test_colorblind.gd, tests/test_contrast.gd)
## and the colour-blind palette (ui/colorblind_palette.gd): sRGB <-> linear, OKLab / OKLCh, CIELAB,
## CIEDE2000, colour-vision-deficiency simulation (Machado, Oliveira & Fernandes 2009, severity 1.0,
## applied in linear RGB) and the WCAG 2.x contrast ratio. Pure functions, no state.

## Machado 2009 dichromacy matrices (severity 1.0), rows act on linear RGB.
const MACHADO: Dictionary = {
	"protan": [Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)],
	"deutan": [Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.011820, 0.042940, 0.968881)],
	"tritan": [Vector3(1.255528, -0.076749, -0.178779), Vector3(-0.078411, 0.930809, 0.147602), Vector3(0.004733, 0.691367, 0.303900)],
}
const VISIONS: Array[String] = ["normal", "protan", "deutan", "tritan"]


static func to_linear(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


static func to_srgb(v: float) -> float:
	v = clampf(v, 0.0, 1.0)
	return v * 12.92 if v <= 0.0031308 else 1.055 * pow(v, 1.0 / 2.4) - 0.055


static func linear_rgb(c: Color) -> Vector3:
	return Vector3(to_linear(c.r), to_linear(c.g), to_linear(c.b))


## How `c` looks to someone with the given vision ("normal", "protan", "deutan", "tritan").
static func simulate(c: Color, vision: String) -> Color:
	if not MACHADO.has(vision):
		return c
	var m: Array = MACHADO[vision]
	var l: Vector3 = linear_rgb(c)
	return Color(to_srgb((m[0] as Vector3).dot(l)), to_srgb((m[1] as Vector3).dot(l)), to_srgb((m[2] as Vector3).dot(l)), c.a)


# --- OKLab (Björn Ottosson) ---------------------------------------------------------------

static func _cbrt(x: float) -> float:
	return signf(x) * pow(absf(x), 1.0 / 3.0)


static func oklab(c: Color) -> Vector3:
	var l: Vector3 = linear_rgb(c)
	var lm: float = _cbrt(0.4122214708 * l.x + 0.5363325363 * l.y + 0.0514459929 * l.z)
	var mm: float = _cbrt(0.2119034982 * l.x + 0.6806995451 * l.y + 0.1073969566 * l.z)
	var sm: float = _cbrt(0.0883024619 * l.x + 0.2817188376 * l.y + 0.6299787005 * l.z)
	return Vector3(0.2104542553 * lm + 0.7936177850 * mm - 0.0040720468 * sm,
		1.9779984951 * lm - 2.4285922050 * mm + 0.4505937099 * sm,
		0.0259040371 * lm + 0.7827717662 * mm - 0.8086757660 * sm)


static func from_oklab(p: Vector3, alpha: float = 1.0) -> Color:
	var l_: float = p.x + 0.3963377774 * p.y + 0.2158037573 * p.z
	var m_: float = p.x - 0.1055613458 * p.y - 0.0638541728 * p.z
	var s_: float = p.x - 0.0894841775 * p.y - 1.2914855480 * p.z
	var l: float = l_ * l_ * l_
	var m: float = m_ * m_ * m_
	var s: float = s_ * s_ * s_
	return Color(to_srgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
		to_srgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
		to_srgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s), alpha)


## OKLCh: x = lightness 0..1, y = chroma, z = hue in degrees 0..360.
static func oklch(c: Color) -> Vector3:
	var p: Vector3 = oklab(c)
	return Vector3(p.x, Vector2(p.y, p.z).length(), fposmod(rad_to_deg(atan2(p.z, p.y)), 360.0))


static func from_oklch(lch: Vector3, alpha: float = 1.0) -> Color:
	var h: float = deg_to_rad(lch.z)
	return from_oklab(Vector3(lch.x, lch.y * cos(h), lch.y * sin(h)), alpha)


## Signed shortest hue step from `a` to `b` in degrees (-180..180).
static func hue_diff(a: float, b: float) -> float:
	return fposmod(b - a + 180.0, 360.0) - 180.0


# --- CIELAB and CIEDE2000 -----------------------------------------------------------------

static func lab(c: Color) -> Vector3:
	var l: Vector3 = linear_rgb(c)
	var x: float = (0.4124564 * l.x + 0.3575761 * l.y + 0.1804375 * l.z) / 0.95047
	var y: float = 0.2126729 * l.x + 0.7151522 * l.y + 0.0721750 * l.z
	var z: float = (0.0193339 * l.x + 0.1191920 * l.y + 0.9503041 * l.z) / 1.08883
	var fx: float = _lab_f(x)
	var fy: float = _lab_f(y)
	var fz: float = _lab_f(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


static func _lab_f(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 216.0 / 24389.0 else (24389.0 / 27.0 * t + 16.0) / 116.0


## CIEDE2000 colour difference (about 2.3 is just noticeable; 20+ is clearly a different colour).
static func delta_e(c1: Color, c2: Color) -> float:
	return delta_e_lab(lab(c1), lab(c2))


## CIEDE2000 of two CIELAB colours (L, a, b).
static func delta_e_lab(p: Vector3, q: Vector3) -> float:
	var cb: float = (Vector2(p.y, p.z).length() + Vector2(q.y, q.z).length()) * 0.5
	var g: float = 0.5 * (1.0 - sqrt(pow(cb, 7.0) / (pow(cb, 7.0) + pow(25.0, 7.0))))
	var a1: float = (1.0 + g) * p.y
	var a2: float = (1.0 + g) * q.y
	var c1p: float = Vector2(a1, p.z).length()
	var c2p: float = Vector2(a2, q.z).length()
	var h1: float = fposmod(rad_to_deg(atan2(p.z, a1)), 360.0)
	var h2: float = fposmod(rad_to_deg(atan2(q.z, a2)), 360.0)
	var dl: float = q.x - p.x
	var dc: float = c2p - c1p
	var dh: float = 0.0
	if c1p * c2p != 0.0:
		dh = h2 - h1
		if dh > 180.0:
			dh -= 360.0
		elif dh < -180.0:
			dh += 360.0
	var dhh: float = 2.0 * sqrt(c1p * c2p) * sin(deg_to_rad(dh * 0.5))
	var lbar: float = (p.x + q.x) * 0.5
	var cbar: float = (c1p + c2p) * 0.5
	var hbar: float = h1 + h2
	if c1p * c2p != 0.0:
		if absf(h1 - h2) <= 180.0:
			hbar = (h1 + h2) * 0.5
		elif h1 + h2 < 360.0:
			hbar = (h1 + h2 + 360.0) * 0.5
		else:
			hbar = (h1 + h2 - 360.0) * 0.5
	var t: float = 1.0 - 0.17 * cos(deg_to_rad(hbar - 30.0)) + 0.24 * cos(deg_to_rad(2.0 * hbar)) \
		+ 0.32 * cos(deg_to_rad(3.0 * hbar + 6.0)) - 0.20 * cos(deg_to_rad(4.0 * hbar - 63.0))
	var dth: float = 30.0 * exp(-pow((hbar - 275.0) / 25.0, 2.0))
	var rc: float = 2.0 * sqrt(pow(cbar, 7.0) / (pow(cbar, 7.0) + pow(25.0, 7.0)))
	var sl: float = 1.0 + 0.015 * pow(lbar - 50.0, 2.0) / sqrt(20.0 + pow(lbar - 50.0, 2.0))
	var sc: float = 1.0 + 0.045 * cbar
	var sh: float = 1.0 + 0.015 * cbar * t
	var rt: float = -sin(deg_to_rad(2.0 * dth)) * rc
	return sqrt(pow(dl / sl, 2.0) + pow(dc / sc, 2.0) + pow(dhh / sh, 2.0) + rt * (dc / sc) * (dhh / sh))


## The difference between two colours as seen with `vision`.
static func delta_e_seen(c1: Color, c2: Color, vision: String) -> float:
	return delta_e(simulate(c1, vision), simulate(c2, vision))


# --- WCAG contrast ------------------------------------------------------------------------

static func luminance(c: Color) -> float:
	var l: Vector3 = linear_rgb(c)
	return 0.2126 * l.x + 0.7152 * l.y + 0.0722 * l.z


## WCAG 2.x contrast ratio (1..21) of two opaque colours. AA body text needs 4.5.
static func contrast(a: Color, b: Color) -> float:
	var la: float = luminance(a)
	var lb: float = luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## `top` (with its alpha) laid over the opaque `under` (plain sRGB blending, as the 2D renderer does).
static func over(top: Color, under: Color) -> Color:
	return Color(lerpf(under.r, top.r, top.a), lerpf(under.g, top.g, top.a), lerpf(under.b, top.b, top.a), 1.0)
