shader_type spatial;
// The windows of the head office: a sash, and behind it a small lit room with depth, or dusk on dark glass.
// UV over the window, UV2 its place in the picture of lights (column, row), COLOR its own chance.
render_mode diffuse_burley, specular_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform sampler2D lit : source_color, filter_nearest, repeat_disable;
uniform vec3 sky : source_color = vec3(0.3, 0.33, 0.42);
uniform float shade_x = 0.0;   // where something is busy in the basement
varying vec3 ray;
varying vec3 rnd;

void vertex() {
	ray = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	rnd = COLOR.rgb;
}

float bar(float x, float at, float w, float px) {
	return 1.0 - smoothstep(w - px, w + px, abs(x - at));
}

void fragment() {
	vec3 l = texture(lit, (UV2 + 0.5) / vec2(8.0, 5.0)).rgb;
	vec3 v = normalize(ray);
	vec2 px = fwidth(UV) + 0.002;
	bool low = UV2.y < 0.5;
	vec2 m = low ? vec2(1.75, 0.85) : vec2(1.7, 2.0);   // metres across and up
	vec2 at = vec2(UV.x, 1.0 - UV.y) * m;
	// Into the room: whichever of its walls the look meets first.
	float deep = low ? 2.6 : 3.4;
	vec3 lo = vec3(-0.8, low ? -1.6 : -0.9, 0.0);
	vec3 hi = vec3(m.x + 0.8, m.y + (low ? 0.25 : 0.45), deep);
	vec3 d = vec3(v.x, v.y, max(-v.z, 0.01));
	float tx = ((d.x > 0.0 ? hi.x : lo.x) - at.x) / (abs(d.x) < 0.001 ? 0.001 : d.x);
	float ty = ((d.y > 0.0 ? hi.y : lo.y) - at.y) / (abs(d.y) < 0.001 ? 0.001 : d.y);
	float tz = deep / d.z;
	float t = min(tz, min(tx, ty));
	vec3 q = vec3(at, 0.0) + d * t;
	vec3 lamp = vec3(m.x * (0.35 + 0.3 * rnd.x), hi.y - 0.55, deep * 0.55);
	float near = length(q - lamp);
	float room = 0.22 + 1.1 / (1.0 + near * near * 0.9);
	if (ty < min(tx, tz) && d.y > 0.0) {
		room *= 0.8;
	}
	if (tz <= min(tx, ty)) {   // shelves and cupboards against the far wall
		float c = floor(q.x * 1.3 + rnd.y * 7.0);
		float top = low ? -0.05 + 0.2 * vh21(vec2(c, 2.0)) : 0.1 + 1.0 * vh21(vec2(c, rnd.y * 9.0));
		room *= mix(0.4, 1.0, smoothstep(top - 0.02, top + 0.02, q.y));
	}
	vec3 k = vec3(at, 0.0) + d * (lamp.z / d.z) - lamp;
	room += (low ? 0.0 : 1.6) * exp(-dot(k.xy, k.xy) * 38.0);
	if (low) {
		// Soft and large on the far wall, never what throws it.
		vec2 s = (vec2(q.x, q.y) - vec2(shade_x - 0.15, 0.0)) / vec2(0.42, 0.85);
		room *= 1.0 - 0.86 * exp(-pow(dot(s, s), 1.5));
		room = room * 0.8 + 0.06;
		room *= 0.84 + 0.26 * vn2(UV * vec2(9.0, 5.0));   // years of dust on the pane
	} else if (rnd.z > 0.45) {                          // a blind part of the way down
		float edge = 1.0 - (rnd.z - 0.45) * 0.95;
		room = mix(0.62 + 0.25 * UV.y, room, 1.0 - smoothstep(edge - px.y, edge + px.y, 1.0 - UV.y));
	}
	float fr = max(max(bar(UV.x, 0.0, 0.045, px.x), bar(UV.x, 1.0, 0.045, px.x)), max(bar(UV.y, 0.0, 0.045, px.y), bar(UV.y, 1.0, 0.045, px.y)));
	if (low) {
		fr = max(fr, max(bar(UV.x, 0.5, 0.014, px.x), bar(UV.x, 0.25, 0.014, px.x)));
		fr = max(fr, bar(UV.x, 0.75, 0.014, px.x));
	} else {
		fr = max(fr, max(bar(UV.y, 0.5, 0.022, px.y), bar(UV.x, 0.5, 0.018, px.x)));
		fr = max(fr, max(bar(UV.y, 0.25, 0.01, px.y), bar(UV.y, 0.75, 0.01, px.y)));
	}
	float up = clamp(0.35 + 0.65 * (1.0 - UV.y), 0.0, 1.0);
	float f = 0.3 + 0.7 * pow(1.0 - clamp(-v.z, 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.012), vec3(0.3, 0.27, 0.24), fr);
	ROUGHNESS = 0.8;
	EMISSION = (l * room * (low ? 1.45 : 1.75) + sky * up * f * (0.8 + 0.4 * rnd.x)) * (1.0 - fr) + l * fr * 0.08;
}
