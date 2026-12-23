shader_type spatial;
// The rope of water between a spout and where it lands (act_spray.gd): a tube bent along the flight
// of each bit of water. Clear in the middle, sky at the rims, white only where air gets into it.
render_mode cull_back, depth_draw_never, shadows_disabled;
#include "res://planet/sites/wake/act_spray.gdshaderinc"

uniform float bore = 0.1;  // the water's radius at the spout
varying float left;        // when this bit of water left the spout
varying float fell;        // how long it has been falling
varying float much;
varying float rust;

vec3 point(float k, out float te, out float s) {
	s = k * was(t, 2).w;
	for (int i = 0; i < 3; i++) {
		s = k * was(t - s, 2).w;
	}
	te = t - s;
	return flown(was(te, 0).xyz, was(te, 1).xyz, s);
}

void vertex() {
	float te;
	float s;
	vec3 a = point(max(UV.y - 0.012, 0.0), te, s);
	vec3 b = point(min(UV.y + 0.012, 1.0), te, s);
	vec3 c = point(UV.y, te, s);
	vec3 along = normalize(b - a + vec3(0.0, -1e-5, 0.0));
	vec3 side = normalize(cross(along, abs(along.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 out_ = cross(side, along);
	float ang = UV.x * TAU;
	vec3 n = side * cos(ang) + out_ * sin(ang);
	left = te;
	fell = s;
	much = was(te, 0).w * step(0.0, te);
	rust = was(te, 1).w;
	float v0 = max(length(was(te, 1).xyz), 0.6);
	float v = length(was(te, 1).xyz - vec3(0.0, G * s, 0.0));
	// It draws thin as it speeds up, and gathers into beads and lobes as it falls.
	float slack = smoothstep(0.05, 1.2, s);
	float bead = vn(vec2(te * 19.0, 3.0)) - 0.5 + 0.6 * (vn(vec2(te * 43.0, 9.0)) - 0.5);
	float lobe = vn(vec2(ang * 0.8 + te * 5.0, te * 16.0)) - 0.5;
	float r = bore * sqrt(max(much, 0.0)) * pow(v0 / max(v, v0), 0.38);
	r *= 1.0 + slack * (0.6 * bead + 0.45 * lobe) + 0.12 * lobe;
	c += side * (vn(vec2(te * 7.0, 21.0)) - 0.5) * 0.14 * slack + out_ * (vn(vec2(te * 7.0, 37.0)) - 0.5) * 0.14 * slack;
	VERTEX = c + n * r;
	NORMAL = n;
}

void fragment() {
	if (much < 0.03) {
		discard;
	}
	float ang = UV.x * TAU;
	vec2 skin = vec2(cos(ang) * 1.6 + sin(ang) * 1.1, left * 24.0);
	float w1 = vn(skin) - 0.5;
	float w2 = vn(skin.yx * vec2(1.9, 3.1) + 11.0) - 0.5;
	vec3 n = normalize(NORMAL + vec3(w1, w2, 0.0) * 0.75);
	float face = clamp(dot(n, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - face, 2.2);
	// Air: long threads in it from the spout on, more of them the further it has fallen.
	float thread = vn(vec2(cos(ang) * 2.3 + 5.0, left * 9.0)) * 0.6 + vn(vec2(sin(ang) * 4.1, left * 31.0)) * 0.4;
	float air = smoothstep(0.62 - 0.22 * smoothstep(0.1, 1.0, fell), 0.92, thread) * (0.35 + 0.65 * smoothstep(0.0, 0.8, fell));
	// It bends what is behind it: the sky from above lies low in it, the ground high.
	vec3 up = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xyz;
	vec3 seen = mix(sky_hor * 0.42, sky_zen * 0.55, clamp(dot(n, up) * 0.5 + 0.5, 0.0, 1.0));
	vec3 water = mix(seen * vec3(0.62, 0.86, 0.9), sky_hor, rim * 0.75);
	vec3 brown = vec3(0.24, 0.105, 0.035);
	ALBEDO = mix(mix(vec3(0.03, 0.05, 0.055), vec3(0.8, 0.86, 0.88), air), brown, rust * 0.9);
	EMISSION = water * (1.0 - air * 0.8) * (1.0 - rust * 0.85);
	ROUGHNESS = mix(0.07, 0.4, max(air, rust * 0.6));
	SPECULAR = 0.7;
	NORMAL = n;
	// The rope frays into drops at the end of a long fall.
	float whole = 1.0 - smoothstep(0.55, 0.95, vn(vec2(ang * 0.6, left * 27.0)) * smoothstep(0.5, 1.6, fell) * 1.3);
	ALPHA = mix(mix(0.56, 0.95, rim), 0.9, max(air, rust)) * whole * smoothstep(0.03, 0.12, much);
}
