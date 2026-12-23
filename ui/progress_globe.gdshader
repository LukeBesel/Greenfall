shader_type canvas_item;
// The small globe of the progress panel (ui/progress_globe.gd), drawn on one flat square: no 3D view,
// no mesh. Each pixel works out where on the planet it looks, reads that spot's big hex from
// `index_tex`, and colours it from `share_tex` (R cleaned, G the area Lumi is in, B counted, A water).

uniform sampler2D index_tex : filter_nearest, repeat_disable;
uniform sampler2D share_tex : filter_nearest, repeat_disable;
uniform vec2 index_size = vec2(512.0, 256.0);
uniform int share_w = 512;
uniform float ready = 0.0;    // 0 until the maps are built: a plain dark globe
uniform mat3 to_planet;       // view direction -> planet direction
uniform vec3 lumi = vec3(0.0, 0.0, 1.0);  // Lumi, seen from the viewer
uniform float px = 0.01;      // one screen pixel in globe radii
uniform float tall = 1.14;    // height / width of the square
uniform vec3 clean_col = vec3(0.475, 0.914, 0.969);

const float MARGIN = 1.12;

vec3 land_at(vec2 p) {
	float r2 = min(dot(p, p), 0.9999);
	vec3 d = to_planet * vec3(p.x, -p.y, sqrt(1.0 - r2));
	vec2 uv = vec2(atan(d.z, d.x) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec2 e = texelFetch(index_tex, ivec2(min(uv * index_size, index_size - 1.0)), 0).rg;
	int c = int(e.r * 255.0 + 0.5) + int(e.g * 255.0 + 0.5) * 256;
	vec4 s = texelFetch(share_tex, ivec2(c % share_w, c / share_w), 0);
	vec3 col = mix(vec3(0.15, 0.205, 0.24), vec3(0.235, 0.32, 0.365), s.b);
	col = mix(col, vec3(0.37, 0.49, 0.55), s.g);
	// A big hex holds about 16 real ones: the first clean one already shows.
	col = mix(col, clean_col, s.r > 0.0 ? 0.25 + 0.75 * s.r : 0.0);
	return mix(col, vec3(0.03, 0.075, 0.115), smoothstep(0.35, 0.65, s.a));
}

void fragment() {
	vec2 p = (vec2(UV.x, UV.y * tall) - 0.5) * 2.0 * MARGIN;
	float r = length(p);
	vec4 o = vec4(0.0);
	// The projector under the globe: a faint cone of light and its lens.
	float foot = (tall - 0.5) * 2.0 * MARGIN;
	float h = clamp((foot - p.y) / (foot - 0.55), 0.0, 1.0);
	float beam = (1.0 - smoothstep(0.55, 1.0, abs(p.x) / (0.16 + 0.62 * h))) * step(0.55, p.y) * (1.0 - h * 0.75);
	o = vec4(clean_col, beam * 0.26);
	float lens = length(vec2(p.x / 0.2, (p.y - foot + 0.06) / 0.05));
	o = mix(o, vec4(clean_col, 0.85), 1.0 - smoothstep(0.8, 1.1, lens));
	// A soft edge of light round the globe.
	o.a = max(o.a, 0.3 * (1.0 - smoothstep(1.0, MARGIN, r)));
	float inside = 1.0 - smoothstep(1.0 - px, 1.0 + px, r);
	if (inside > 0.0) {
		vec3 col = vec3(0.085, 0.125, 0.155);
		if (ready > 0.0) {
			float q = px * 0.5;
			vec3 land = (land_at(p + vec2(-q, -q * 0.4)) + land_at(p + vec2(q * 0.4, -q))
					+ land_at(p + vec2(q, q * 0.4)) + land_at(p + vec2(-q * 0.4, q))) * 0.25;
			col = mix(col, land, ready);
		}
		float z = sqrt(max(1.0 - r * r, 0.0));
		col *= 0.62 + 0.46 * z;
		col += clean_col * 0.38 * pow(1.0 - z, 3.0);
		if (lumi.z > 0.0) {
			float ld = length(p - vec2(lumi.x, -lumi.y));
			float seen = smoothstep(0.0, 0.2, lumi.z);
			col = mix(col, vec3(0.02, 0.04, 0.06), seen * (1.0 - smoothstep(0.085, 0.085 + px * 1.5, ld)));
			col = mix(col, vec3(1.0, 0.86, 0.5), seen * (1.0 - smoothstep(0.055, 0.055 + px * 1.5, ld)));
		}
		o = mix(o, vec4(col, 0.97), inside);
	}
	COLOR = vec4(o.rgb, o.a * COLOR.a);
}
