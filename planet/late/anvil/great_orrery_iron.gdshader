shader_type spatial;
// [late] The Great Orrery's foundry work, all in one surface (great_orrery_geo.gd packs it): CUSTOM0.rgb is
// the colour, CUSTOM0.a says what it is: 0 cast iron and its paint, 0.25 slag blocks, 0.5 a small enamel ball
// (lit from within at night), 1 hot light. Edges (COLOR.r) are worn bright and catch the warm sky. At night
// the iron is lit without real lamps: from the fires at the foot, and from the sun in the middle.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
uniform float lit = 0.0;            // the sun in the middle burns
uniform float foot = 1.0;           // 1 on what stands, 0 on the arms
uniform vec3 sun_at = vec3(0.0, 35.5, 0.0);
uniform vec3 warm = vec3(1.0, 0.44, 0.16);
uniform sampler2D tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 op;
varying vec3 on;
varying vec4 what;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	op = VERTEX;
	on = NORMAL;
	what = CUSTOM0;
}

void fragment() {
	vec3 n = normalize(on);
	vec3 an = abs(n);
	vec2 q = an.y > max(an.x, an.z) ? op.xz : (an.x > an.z ? op.zy : op.xy);
	vec3 t = texture(tex_alb, q * 0.4).rgb;
	float lum = dot(t, vec3(0.4, 0.45, 0.15));
	float grime = vn(q * 0.9) * 0.6 + vn(q * 3.7) * 0.4;
	vec3 alb;
	vec3 em = vec3(0.0);
	float rough = 0.55;
	float metal = 0.55;
	float bump = 0.5;
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	if (what.a > 0.8) {
		alb = what.rgb * 0.25;
		rough = 0.5;
		metal = 0.0;
		bump = 0.0;
		float melt = 0.75 + 0.5 * vn(q * 1.7 + vec2(TIME * 0.03, 0.0));
		em = what.rgb * mix(1.0, 1.35, night) * melt * (1.0 - 0.45 * f);
	} else if (what.a > 0.4) {
		alb = what.rgb;
		rough = 0.18;
		metal = 0.0;
		bump = 0.08;
		em = what.rgb * night * lit * (0.95 - 0.7 * f);
	} else if (what.a > 0.15) {
		// Blocks cast from slag: courses of 0.7 m, joints in shadow, each block its own shade.
		vec2 m = an.y > 0.7 ? op.xz : vec2(UV.x, op.y - 0.6);
		vec2 cell = an.y > 0.7 ? vec2(1.7, 1.7) : vec2(1.6, 0.7);
		float row = floor(m.y / cell.y);
		m.x += mod(row, 2.0) * 0.5 * cell.x;
		vec2 g = (0.5 - abs(fract(m / cell) - 0.5)) * cell;
		float px = length(fwidth(m)) + 0.001;
		float joint = 1.0 - smoothstep(0.02, 0.05 + px, min(g.x, g.y));
		float id = h21(vec2(floor(m.x / cell.x), row));
		alb = what.rgb * (0.7 + 0.5 * id) * (0.65 + 0.7 * lum) * (0.8 + 0.4 * grime);
		alb *= 1.0 - 0.6 * joint * (1.0 - smoothstep(0.05, 0.3, px));
		rough = 0.8;
		metal = 0.0;
		bump = 0.9;
	} else {
		alb = what.rgb * (0.62 + 0.8 * lum) * (0.82 + 0.36 * grime) * (0.92 + 0.16 * COLOR.b);
		// A breath of rust in the lee of things, bare metal on the worn edges.
		alb = mix(alb, vec3(0.2, 0.07, 0.03), smoothstep(0.62, 0.9, grime) * 0.35);
		float edge = smoothstep(0.35, 1.0, COLOR.r + (grime - 0.5) * 0.5);
		alb = mix(alb, alb * 0.9 + vec3(0.2, 0.125, 0.075), edge * 0.8);
		metal = mix(0.35, 0.7, edge);
		rough = mix(0.5, 0.36, edge) + 0.15 * grime;
	}
	if (what.a < 0.8) {
		alb *= mix(0.55, 1.0, COLOR.g);
		vec3 wv = vec3(1.0, 0.62, 0.38);
		// By day the dusty light wraps round the iron's rims, warmer from the lava land below.
		vec3 day = alb * vec3(0.16, 0.12, 0.1) + wv * (pow(f, 2.5) * 0.17 + COLOR.r * 0.035 + (0.5 - 0.5 * n.y) * 0.022);
		float up = foot * exp(-max(op.y - 2.5, 0.0) / 11.0) * (0.45 + 0.55 * clamp(0.6 - n.y, 0.0, 1.0));
		vec3 ts = sun_at - op;
		float d = length(ts);
		float sl = lit * clamp(dot(n, ts / d) * 0.8 + 0.2, 0.0, 1.0) * 1.7 / (1.0 + d * d * 0.006);
		vec3 base = alb * 0.8 / (1.0 + 3.0 * max(alb.r, alb.g)) + vec3(0.036, 0.031, 0.028);
		em += day * (1.0 - night) * (what.a > 0.15 ? 0.3 : 1.0);
		em += night * (base * vec3(1.0, 0.62, 0.38) * (up * 3.3 + sl * 6.0 + 0.95) + warm * (pow(f, 4.0) * 0.06 + COLOR.r * 0.06) * (up + sl + 0.25));
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = em;
	vec3 tn = texture(tex_nrm, q * 0.4).rgb * 2.0 - 1.0;
	vec3 wn = n + (an.y > max(an.x, an.z) ? vec3(tn.x, 0.0, tn.y) : (an.x > an.z ? vec3(0.0, tn.y, tn.x) : vec3(tn.x, tn.y, 0.0))) * bump * 0.5;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(wn, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
}
