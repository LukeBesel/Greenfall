shader_type spatial;
// The first pit of Ochre before sunrise (story/visions/ochre_lamps.gd). Every light of the picture
// is worked out here, so it costs no lamps and no shadow maps: the dim sky, the lamp each miner
// carries (a pool of light on the road beside every one of them), the lantern on the shift board,
// and the first sun, whose light comes over the far rim and slides down the benches.
//   mode 0 rock: UV = metres along the road, metres away from it (up the wall counts on)
//                COLOR = how much a wall, open to the sky
//   mode 1 miners, a MultiMesh: COLOR = paint; UV, UV2 = limbs as in vision_beast; custom = phase, gait, tint
//   mode 2 things: COLOR = paint, a = how much bare metal
//   mode 3 loose rock
render_mode unshaded, fog_disabled, shadows_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform int mode = 0;
uniform sampler2D tex_wall : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_ground : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float now = 0.0;
uniform float dawn = 0.0;        // 0 night still .. 1 the sun is up
uniform float sun_t = -0.1;      // tangent of the sun's height
uniform float walked = 0.0;      // metres the line has gone
uniform float gap = 3.0;         // metres between two miners
uniform vec2 centre = vec2(0.0); // of the pit (x, z)
uniform float rim_r = 62.0;
uniform float lift = 4000.0;     // where y = 0 lies in the world
uniform vec3 lantern = vec3(0.0);
uniform vec4 stand[20];          // what throws a long shadow near us: x, z, half its width, its top
varying vec3 wp;
varying vec3 wn;
varying vec3 lp;
varying vec3 ln;
varying float tint;
const vec3 WARM = vec3(1.0, 0.58, 0.26);
const vec2 TO_SUN = vec2(-0.5736, -0.8192);

vec2 turn(vec2 p, vec2 piv, float a) {
	vec2 q = p - piv;
	return piv + vec2(cos(a) * q.x - sin(a) * q.y, sin(a) * q.x + cos(a) * q.y);
}

void vertex() {
	vec3 p = VERTEX;
	tint = 0.0;
	if (mode == 1) {
		tint = INSTANCE_CUSTOM.z;
		float ph = INSTANCE_CUSTOM.x + now * 6.2;
		if (UV2.x > 0.5 && UV2.x < 2.5) {
			float off = UV2.x > 1.5 ? 3.14159 : 0.0;
			float h = max(UV.x, 0.1);
			float low = 1.0 - smoothstep(UV2.y - 0.06, UV2.y + 0.06, p.y);
			p.yz = turn(p.yz, vec2(UV2.y, UV.y), max(cos(ph + off), 0.0) * INSTANCE_CUSTOM.y * 1.4 * low);
			p.yz = turn(p.yz, UV, -sin(ph + off) * INSTANCE_CUSTOM.y * (1.0 - smoothstep(h * 0.76, h * 1.08, p.y)));
		}
		p.y += 0.018 * sin(ph * 2.0);
	}
	VERTEX = p;
	lp = p;
	ln = NORMAL;
	wp = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

// 1 where the first sun reaches: the far rim's shadow, worked out along the light.
float sunlit(vec3 p, float rough) {
	vec2 q = p.xz - centre;
	float b = dot(q, TO_SUN);
	float c = dot(q, q) - rim_r * rim_r;
	float line = 9.0 - 420.0 * sun_t;       // outside the pit: the land beyond
	float soft = 3.0;
	if (c < 0.0) {
		float s = -b + sqrt(b * b - c);
		line = 1.0 - s * sun_t;
		soft = 0.35 + s * 0.012;
	}
	return smoothstep(line - soft, line + soft, p.y + rough);
}

float shadows(vec3 p) {
	float f = 1.0;
	for (int i = 0; i < 20; i++) {
		vec2 d = stand[i].xy - p.xz;
		float s = dot(d, TO_SUN);
		float side = abs(d.x * TO_SUN.y - d.y * TO_SUN.x);
		float soft = 0.03 + max(s, 0.0) * 0.012;
		f *= 1.0 - step(0.0, s) * (1.0 - smoothstep(stand[i].z - soft, stand[i].z + soft, side)) * (1.0 - smoothstep(-0.12, 0.05, p.y + s * sun_t - stand[i].w));
	}
	return f;
}

void fragment() {
	vec3 n = dot(wn, wn) > 1e-8 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
	vec3 p = vec3(wp.x, wp.y - lift, wp.z);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	vec3 alb;
	float occ = 1.0;
	float metal = 0.0;
	vec3 warm = vec3(0.0);
	float grain = 0.5;
	if (mode == 0 || mode == 3) {
		float wall = mode == 0 ? COLOR.r : 0.5;
		occ = mode == 0 ? COLOR.g : 0.8;
		vec2 along = mode == 0 ? vec2(UV.x, p.y) : p.xy + p.zz;
		vec3 a = texture(tex_wall, along / vec2(9.0, 7.0)).rgb;
		vec3 g = texture(tex_ground, p.xz / 3.4).rgb * 0.6 + texture(tex_ground, p.zx / 13.0).rgb * 0.4;
		grain = dot(mix(g, a, wall), vec3(0.333));
		// The banded rock of Ochre: rust, cream and plum, a little wavy.
		float k = p.y * 0.42 + vn2(along * vec2(0.07, 0.25)) * 1.5;
		float band = vn2(vec2(k, 3.0)) * 0.7 + vn2(vec2(k * 2.7, 9.0)) * 0.3;
		vec3 rock = mix(vec3(0.42, 0.17, 0.09), vec3(0.62, 0.36, 0.17), smoothstep(0.3, 0.6, band));
		rock = mix(rock, vec3(0.72, 0.56, 0.38), smoothstep(0.66, 0.8, band));
		rock = mix(rock, vec3(0.24, 0.12, 0.13), smoothstep(0.32, 0.18, band));
		alb = mix(g * vec3(0.95, 0.88, 0.76), rock * (0.35 + 1.7 * dot(a, vec3(0.333))), wall);
		// The stone's own light and dark, as a little relief for low light to catch.
		n = normalize(n + (grain - 0.4) * vec3(-0.6, 0.0, -0.8) * 0.9);
		if (mode == 0 && UV.y < 9.0) {
			float u = (UV.x - walked) / gap;
			float i0 = floor(u);
			for (float j = -1.0; j < 1.5; j += 1.0) {
				float i = i0 + j;
				if (i > 0.5) {
					break;  // nobody has come this far down yet
				}
				float ds = UV.x - walked - (i + 0.5 + 0.28 * sin(i * 2.4)) * gap;
				float dl = UV.y - 0.45 * sin(i * 1.7);
				float d2 = ds * ds + dl * dl + 0.45;
				warm += WARM * 0.62 / (d2 * (0.7 + 0.35 * d2));
			}
		}
	} else {
		alb = pow(COLOR.rgb, vec3(2.2));
		if (mode == 1) {
			alb *= mix(vec3(1.25, 0.95, 0.8), vec3(0.7, 0.85, 1.15), tint);
			vec3 to = vec3(0.34, 0.86, 0.3) - lp;  // the lamp in the hand
			float d2 = dot(to, to);
			warm += WARM * (0.25 + 0.75 * max(dot(normalize(ln), normalize(to)), 0.0)) * 0.3 / (0.06 + d2);
		} else {
			metal = COLOR.a;
		}
	}
	vec3 to = lantern - wp;
	float ld = dot(to, to);
	if (ld < 80.0) {
		vec3 l = to / sqrt(ld);
		float f = (1.0 - ld / 80.0) / (0.25 + ld);
		warm += WARM * (0.15 + 0.85 * max(dot(n, l), 0.0)) * f * 1.5;
		warm += WARM * metal * pow(max(dot(n, normalize(l + v)), 0.0), 24.0) * f * 14.0;
	}
	float deep = clamp(-p.y / 36.0, 0.0, 1.0);
	vec3 up = mix(vec3(0.36, 0.46, 0.95), vec3(0.58, 0.55, 0.92), dawn);
	vec3 east = mix(vec3(0.6, 0.32, 0.34), vec3(1.7, 0.85, 0.5), dawn);
	float e = clamp(dot(n, vec3(-0.52, 0.3, -0.8)) * 0.5 + 0.5, 0.0, 1.0);
	vec3 light = (up * (0.45 + 0.55 * n.y) + east * e * e) * occ * mix(1.0, 0.45, deep);
	float nl = clamp(dot(n, vec3(TO_SUN.x, 0.16, TO_SUN.y)) * 0.92 + 0.07, 0.0, 1.0);
	float lit = sunlit(p, (grain - 0.4) * 1.5);
	if (mode == 0 && lit > 0.01 && p.y > -1.5 && dist < 45.0) {
		lit *= mix(shadows(p), 1.0, 0.12);
	}
	light += vec3(2.6, 1.5, 0.8) * nl * lit * mix(0.5, 1.0, occ);
	if (mode == 1 || mode == 2) {  // the sunrise behind them draws an edge of light
		float edge = 1.0 - clamp(dot(n, v), 0.0, 1.0);
		light *= 1.5;
		light += edge * edge * mix(east * 0.8, vec3(5.0, 2.9, 1.5), lit) * max(dot(-v.xz, TO_SUN), 0.0);
	}
	vec3 c = alb * (light + warm);
	c += vec3(1.0, 0.55, 0.25) * metal * lit * pow(max(dot(n, normalize(vec3(TO_SUN.x, 0.1, TO_SUN.y) + v)), 0.0), 12.0) * 0.8;
	// Blue night lies in the pit, and the haze between here and there takes the sky's colour.
	c = mix(c, vec3(0.045, 0.085, 0.22) * (0.7 + 0.5 * dawn), smoothstep(0.1, 1.0, deep) * 0.72);
	float s = max(dot(-v.xz, normalize(vec2(-0.25, -0.97))), 0.0);
	vec3 haze = mix(vec3(0.15, 0.13, 0.28), vec3(0.65, 0.31, 0.22), s * s * s * (0.35 + 0.65 * dawn));
	haze = mix(haze, vec3(0.05, 0.09, 0.22), clamp(deep * 2.5, 0.0, 1.0));
	c = mix(c, haze, 1.0 - exp(-max(dist - 12.0, 0.0) * 0.0021));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = pow(max(c, vec3(0.0)), vec3(1.5)) * 0.9;  // the other renderers brighten the dark end of unshaded colour
#endif
	ALBEDO = c;
}
