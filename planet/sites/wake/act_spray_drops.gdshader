shader_type spatial;
// Drops round the rope of water, the crown it throws up where it lands and the fine mist over that
// (act_spray.gd). INSTANCE_CUSTOM: r when in its round, g and b chance, a what it is (0 falls along
// with the water, 1 splash, 2 mist). Each is a small lens: ground above, sky below, a lit edge.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://planet/sites/wake/act_spray.gdshaderinc"

uniform float size = 1.0;
varying float kind;
varying float show;
varying float rust;
varying float chance;
varying float bow;  // the sun is behind the viewer

void vertex() {
	kind = floor(INSTANCE_CUSTOM.a + 0.5);
	chance = INSTANCE_CUSTOM.g;
	float turn = INSTANCE_CUSTOM.b * TAU;
	float life = kind < 0.5 ? 1.35 : (kind < 1.5 ? 0.62 : 1.5);
	float born = (floor(t / life - INSTANCE_CUSTOM.r) + INSTANCE_CUSTOM.r) * life;
	float age = t - born;
	float seed = h11(floor(t / life - INSTANCE_CUSTOM.r) * 7.13 + chance * 91.0);
	vec3 p;
	vec3 v;
	float amount;
	vec2 card;
	vec3 round_ = vec3(cos(turn + seed * 6.0), 0.0, sin(turn + seed * 6.0));
	if (kind < 0.5) {
		vec4 a = was(born, 0);
		vec4 b = was(born, 1);
		v = b.xyz * (0.9 + 0.22 * seed) + round_ * (0.12 + 0.5 * chance * chance) + vec3(0.0, 0.45 * (seed - 0.4), 0.0);
		p = flown(a.xyz, v, age);
		v.y -= G * age;
		amount = a.w * step(0.0, born) * step(age, was(born, 2).w * 0.98) * smoothstep(0.02, 0.16, age);
		rust = b.w;
		card = vec2(0.02 + 0.03 * chance * seed) * vec2(1.0, 1.25 + length(v) * 0.16);
	} else {
		float te = born - was(born, 2).w;
		te = born - was(te, 2).w;
		vec4 l = was(te, 2);
		amount = was(te, 0).w * step(0.0, te);
		rust = was(te, 1).w;
		if (kind < 1.5) {
			v = round_ * (0.35 + 1.5 * chance) + vec3(0.0, 1.0 + 1.9 * seed * (1.1 - 0.6 * chance), 0.0);
			p = flown(l.xyz + round_ * 0.06, v, age);
			v.y -= G * age;
			amount *= step(l.y - 0.01, p.y);
			card = vec2(0.012 + 0.019 * seed) * vec2(1.0, 1.2 + length(v) * 0.14);
		} else {
			v = vec3(0.0, 1.0, 0.0);
			p = l.xyz + round_ * (0.12 + 0.5 * age * chance) + vec3(0.0, 0.16 + 0.42 * age * seed, 0.0);
			card = vec2(0.34 + 0.4 * age);
			amount *= smoothstep(0.0, 0.3, age) * smoothstep(1.5, 0.5, age);
		}
	}
	show = smoothstep(0.05, 0.5, amount);
	card *= size * step(0.01, show);
	vec4 mid = MODELVIEW_MATRIX * vec4(p, 1.0);
	vec2 way = (MODELVIEW_MATRIX * vec4(v, 0.0)).xy;
	way = kind > 1.5 ? vec2(0.0, 1.0) : normalize(way + vec2(0.0, 1e-4));
	vec2 q = VERTEX.xy * 2.0 * card;
	mid.xy += way * q.y + vec2(way.y, -way.x) * q.x;
	POSITION = PROJECTION_MATRIX * mid;
	vec3 to = normalize((INV_VIEW_MATRIX * mid).xyz - CAMERA_POSITION_WORLD);
	bow = smoothstep(0.35, 0.85, dot(to, -sun_dir)) * sun_vis;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float day = clamp(dot(sky_hor, vec3(0.4)), 0.02, 1.0);
	if (kind > 1.5) {
		float body = exp(-r * r * 3.2) * smoothstep(1.0, 0.6, r);
		ALBEDO = mix(sky_hor * 0.95 + sun_col * 0.12 * sun_vis, vec3(0.4, 0.24, 0.13) * day, rust);
		ALPHA = body * (0.5 + 0.5 * vn(q * 2.3 + chance * 17.0 + t * 0.4)) * 0.17 * show;
	} else {
		float rim = smoothstep(0.35, 0.95, r);
		vec3 lens = mix(sky_hor, sky_zen * 0.6, smoothstep(-0.5, 0.7, -q.y));
		float spark = exp(-dot(q - vec2(-0.3, -0.4), q - vec2(-0.3, -0.4)) * 14.0);
		vec3 hue = 0.5 + 0.5 * cos(TAU * (chance + vec3(0.0, 0.33, 0.67)));
		vec3 glint = sun_col * mix(vec3(1.0), 0.45 + hue * 0.8, bow * 0.55) * (0.35 + 0.9 * sun_vis);
		vec3 c = mix(lens, sky_hor * 1.05, rim * 0.35) + glint * spark;
		ALBEDO = mix(c, vec3(0.3, 0.15, 0.06) * day, rust * 0.85);
		ALPHA = smoothstep(1.0, 0.78, r) * mix(0.7, 0.85, max(rim, spark)) * show;
	}
}
