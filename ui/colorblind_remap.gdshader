// [a11y] Colour-blind remap for the interface (ui/colorblind_palette.gd sets every uniform; its
// remap() is the same maths in GDScript and is what the tests check). In OKLCh: colours in a
// band (amber, red, green) turn by the band's hue shift, scale lightness and chroma by its ratios,
// and are drawn ATTRACT of the way onto the band's anchor. Greys and creams are left alone.
shader_type canvas_item;

uniform vec4 band0; // centre deg, full half width, fade width
uniform vec4 band1;
uniform vec4 band2;
uniform vec4 anchor0; // L, C, h (deg)
uniform vec4 anchor1;
uniform vec4 anchor2;
uniform vec4 shift0; // hue shift (deg), ln lightness ratio, ln chroma ratio
uniform vec4 shift1;
uniform vec4 shift2;
uniform float attract = 0.75;
uniform vec2 attract_l = vec2(0.35, 0.6); // the pull fades out below this lightness (dark tints)
uniform vec2 chroma_gate = vec2(0.03, 0.07);
uniform float l_floor = 0.68;

vec3 to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 to_srgb(vec3 c) {
	c = clamp(c, 0.0, 1.0);
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 cbrt3(vec3 v) {
	return sign(v) * pow(abs(v), vec3(1.0 / 3.0));
}

vec3 oklab(vec3 rgb) {
	vec3 l = to_lin(rgb);
	vec3 lms = cbrt3(vec3(
		0.4122214708 * l.r + 0.5363325363 * l.g + 0.0514459929 * l.b,
		0.2119034982 * l.r + 0.6806995451 * l.g + 0.1073969566 * l.b,
		0.0883024619 * l.r + 0.2817188376 * l.g + 0.6299787005 * l.b));
	return vec3(
		0.2104542553 * lms.x + 0.7936177850 * lms.y - 0.0040720468 * lms.z,
		1.9779984951 * lms.x - 2.4285922050 * lms.y + 0.4505937099 * lms.z,
		0.0259040371 * lms.x + 0.7827717662 * lms.y - 0.8086757660 * lms.z);
}

vec3 from_oklab(vec3 p) {
	vec3 lms = vec3(
		p.x + 0.3963377774 * p.y + 0.2158037573 * p.z,
		p.x - 0.1055613458 * p.y - 0.0638541728 * p.z,
		p.x - 0.0894841775 * p.y - 1.2914855480 * p.z);
	lms = lms * lms * lms;
	return to_srgb(vec3(
		4.0767416621 * lms.x - 3.3077115913 * lms.y + 0.2309699292 * lms.z,
		-1.2684380046 * lms.x + 2.6097574011 * lms.y - 0.3413193965 * lms.z,
		-0.0041960863 * lms.x - 0.7034186147 * lms.y + 1.7076147010 * lms.z));
}

float hue_diff(float a, float b) {
	return mod(b - a + 180.0, 360.0) - 180.0;
}

float band_w(float h, vec4 b) {
	return 1.0 - smoothstep(b.y, b.y + b.z, abs(hue_diff(b.x, h)));
}

void add_band(float h, float L, float C, float gate, vec4 b, vec4 a, vec4 s, inout vec3 acc) {
	float w = band_w(h, b) * gate;
	if (w <= 0.0) {
		return;
	}
	float pull = attract * smoothstep(attract_l.x, attract_l.y, L);
	acc.x += w * (s.x + pull * hue_diff(h, a.z));
	acc.y += w * (s.y + pull * (log(a.x) - log(max(L, 0.0001))));
	acc.z += w * (s.z + pull * (log(a.y) - log(max(C, 0.0001))));
}

void fragment() {
	vec4 col = COLOR;
	vec3 p = oklab(col.rgb);
	float C = length(p.yz);
	float gate = smoothstep(chroma_gate.x, chroma_gate.y, C);
	if (gate > 0.0) {
		float h = mod(degrees(atan(p.z, p.y)), 360.0);
		vec3 acc = vec3(0.0);
		add_band(h, p.x, C, gate, band0, anchor0, shift0, acc);
		add_band(h, p.x, C, gate, band1, anchor1, shift1, acc);
		add_band(h, p.x, C, gate, band2, anchor2, shift2, acc);
		if (acc != vec3(0.0)) {
			float L2 = max(p.x * exp(acc.y), min(p.x, l_floor));
			float C2 = C * exp(acc.z);
			float h2 = radians(h + acc.x);
			col.rgb = from_oklab(vec3(L2, C2 * cos(h2), C2 * sin(h2)));
		}
	}
	COLOR = col;
}
