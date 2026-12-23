shader_type spatial;
// [late] The glass of The Long Slide: sheets cast from Ochre's own sand, deep amber at the top and teal where it comes
// down to the water. Looked through straight it is lighter; along the wall and at the rims it goes deep, as thick glass does. The run in the middle is polished
// matt by the sliding. UV = metres along the line, place across (-1 .. 1). UV2.x: 0 the chute, 1 an etched tunnel;
// UV2.y: metres up the tunnel's side.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform float night = 0.0;
uniform float lit = 0.0;        // 1: the rims carry lights (stage 2)
uniform float rider = -100.0;   // metres along the line where Lumi rides (under 0: nobody)
uniform float panel_m = 2.7;
uniform float total = 257.0;
uniform vec3 amber_thin : source_color = vec3(1.0, 0.55, 0.13);
uniform vec3 amber_deep : source_color = vec3(0.56, 0.17, 0.02);
uniform vec3 teal_thin : source_color = vec3(0.12, 0.66, 0.62);
uniform vec3 teal_deep : source_color = vec3(0.01, 0.25, 0.28);
uniform vec3 sky_c : source_color = vec3(1.0, 0.93, 0.82);
uniform vec3 glow_c : source_color = vec3(1.0, 0.62, 0.26);

float h11(float p) { return fract(sin(p * 127.1) * 43758.5453); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float line(float d, float w) { float a = fwidth(d) + 1e-4; return 1.0 - smoothstep(w, w + a * 1.5, abs(d)); }

// Etched into the tunnels: a low sun with rays over lines of dunes, one picture to a panel.
float etch(vec2 p) {
	float id = floor(p.x / panel_m);
	vec2 q = vec2((fract(p.x / panel_m) - 0.5) * panel_m, p.y);
	float e = 0.0;
	float r1 = h11(id + 3.0);
	float top = 0.0;
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		float y = 0.32 + fi * 0.165 + 0.12 * sin(p.x * 0.9 + fi * 0.75) + 0.03 * sin(p.x * 2.3 + fi * 2.0);
		e = max(e, line(q.y - y, 0.011));
		top = max(top, y);
	}
	vec2 s = q - vec2((r1 - 0.5) * 0.7, 1.62);
	float d = length(s);
	float over = smoothstep(0.0, 0.03, q.y - top);
	e = max(e, (1.0 - smoothstep(0.24, 0.24 + fwidth(d) * 1.5, d)) * 0.75 * over);
	float a = atan(s.y, s.x);
	float ray = abs(fract(a / 6.28318 * 22.0) - 0.5) * 2.0;
	float rl = 0.5 + 0.28 * step(0.5, fract(floor(a / 6.28318 * 22.0) * 0.5));
	e = max(e, smoothstep(0.72, 0.86, ray) * smoothstep(0.3, 0.33, d) * (1.0 - smoothstep(rl, rl + 0.03, d)) * over);
	return e;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float cell = floor(UV.x / panel_m);
	float r = h11(cell + 0.5);
	float across = abs(UV.y);
	bool tunnel = UV2.x > 0.5;
	// Sheet by sheet from amber to teal: a few teal ones early on, then more, then all.
	float teal = smoothstep(-0.16, 0.16, UV.x / total - 0.62 + (h11(cell + 9.5) - 0.5) * 0.3);
	vec3 thin_c = mix(amber_thin, teal_thin, teal);
	vec3 deep_c = mix(amber_deep, teal_deep, teal);
	// Cast glass is never quite flat.
	vec2 w = vec2(UV.x * 1.3, UV.y * 2.2) + cell * 3.7;
	float e0 = vn(w);
	vec2 wob = vec2(vn(w + vec2(0.12, 0.0)) - e0, vn(w + vec2(0.0, 0.12)) - e0);
	vec3 nn = normalize(n + (normalize(cross(n, vec3(0.31, 0.9, 0.3))) * wob.x + normalize(cross(n, vec3(0.9, 0.1, 0.4))) * wob.y) * 0.42);
	NORMAL = nn;
	float nv = clamp(dot(nn, VIEW), 0.0, 1.0);
	float f = pow(1.0 - nv, 3.0);
	float thick = 1.0 / max(nv, 0.2);
	float rim = tunnel ? 0.0 : smoothstep(0.62, 1.0, across);
	float dens = (tunnel ? 0.28 : 0.85) * (0.85 + 0.35 * r) * (1.0 + 1.5 * rim * rim);
	float a = 1.0 - exp(-dens * thick);
	vec3 col = mix(thin_c, deep_c, clamp(a * 1.25 - 0.1 + 0.4 * rim, 0.0, 1.0));
	// The run: fine lengthwise streaks where everybody slides.
	float run = tunnel ? 0.0 : 1.0 - smoothstep(0.22, 0.52, across + 0.06 * vn(vec2(UV.x * 0.4, 1.0)));
	float streak = 0.5 + 0.5 * vn(vec2(UV.x * 0.22, UV.y * 46.0));
	float matt = run * (0.35 + 0.65 * streak);
	// Sheet joints: a dark seal between two bright cut edges.
	float jx = abs(fract(UV.x / panel_m + 0.5) - 0.5) * panel_m;
	float seal = 1.0 - smoothstep(0.012, 0.02 + fwidth(UV.x), jx);
	float cut = (1.0 - smoothstep(0.03, 0.05 + fwidth(UV.x), jx)) * (1.0 - seal);
	float ice = tunnel ? etch(vec2(UV.x, UV2.y)) : 0.0;
	col = mix(col, vec3(1.0, 0.86, 0.66), matt * 0.16);
	col = mix(col, sky_c, max(f * 0.4, max(cut * 0.5, ice * 0.85)));
	col = mix(col, vec3(0.16, 0.12, 0.09), seal * 0.8);
	// The horizon lying in the glass: a crisp bright band, as in every polished pane.
	vec3 rw = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, nn), 0.0)).xyz;
	float band = smoothstep(-0.02, 0.05, rw.y) * (1.0 - smoothstep(0.1, 0.42, rw.y)) * (0.22 + 0.6 * f) * (1.0 - matt * 0.7) * (1.0 - night * 0.85);
	col = mix(col, sky_c, band * 0.5);
	ALBEDO = col;
	ALPHA = clamp(max(max(max(a, band * 0.75), f * 0.82), max(max(seal * 0.7, cut * 0.6), ice * 0.72)) + matt * 0.2, 0.0, 0.94);
	ROUGHNESS = mix(mix(0.05, 0.42, matt), 0.75, ice);
	SPECULAR = 0.75;
	METALLIC = 0.0;
	// Sun through the sheet, and by night the rim's lights running down into it.
	float day = 1.0 - night;
	BACKLIGHT = col * 0.7;
	float d = UV.x - rider;
	float ahead = rider < 0.0 ? 0.0 : smoothstep(-5.0, 2.0, d) * (1.0 - smoothstep(10.0, 34.0, d));
	float from_rim = tunnel ? 0.35 : mix(0.16, 1.0, pow(across, 3.0));
	EMISSION = mix(glow_c, vec3(1.0), 0.6 * teal) * thin_c * (0.16 * day + lit * night * from_rim * (0.34 + 0.75 * ahead) + lit * ice * night * (0.5 + 0.8 * ahead)) + thin_c * vec3(0.02, 0.018, 0.016) * night;
}
