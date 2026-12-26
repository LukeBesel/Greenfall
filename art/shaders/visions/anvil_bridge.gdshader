shader_type spatial;
// Anvil's first builders (story/visions/anvil_bridge.gd): the two towers of iron earth with their
// small doors, the grains they are made of, those who carry them, and a grain on its way.
//   part 0 a tower: UV = (once round 0..1, height in metres), UV2 = (its width there, which tower)
//   part 1 a grain in its place: INSTANCE_CUSTOM.x = the second it was put there
//   part 2 a builder: COLOR = its colour, UV = pivot (y, z), UV2.x = 1 head, 2 legs, 3 feelers, 4 their tips;
//     INSTANCE_CUSTOM = head turned, lit, feelers forward, its own phase
//   part 3 a grain on its way
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform int part = 0;
uniform float now = 0.0;          // the vision's own second
uniform float meet = 11.0;        // when the last grain is in
uniform vec3 mid = vec3(0.0, 6.6, 0.0);
uniform float high = 4000.0;      // how far up the set stands (VisionScenes.LIFT)
uniform float door_k = 1.0;       // the far towers' doors are wider, or they would be too small to see
varying vec3 wp;
varying vec3 op;
varying vec4 own;
varying vec3 paint;
varying float kind;

const float NECK = 0.17;
const float DOORS = 10.0;         // round a tower
const float STOREY = 0.95;
const vec3 LAMP = vec3(1.0, 0.42, 0.12);

vec2 turn(vec2 v, float a) {
	return vec2(cos(a) * v.x - sin(a) * v.y, sin(a) * v.x + cos(a) * v.y);
}

void vertex() {
	own = INSTANCE_CUSTOM;
	op = VERTEX;
	paint = vec3(1.0);
	kind = 0.0;
	if (part == 1) {
		VERTEX *= smoothstep(0.0, 0.5, now - own.x);
	} else if (part == 2) {
		kind = UV2.x;
		paint = pow(COLOR.rgb, vec3(2.2));
		vec3 v = VERTEX;
		vec3 n = NORMAL;
		if (kind > 2.5) {
			float a = own.z + 0.09 * sin(now * 1.6 + own.w + sign(v.x));
			v.yz = turn(v.yz - UV, a) + UV;
			n.yz = turn(n.yz, a);
		}
		if (kind > 0.5 && (kind < 1.5 || kind > 2.5)) {
			vec2 q = vec2(v.x, v.z - NECK);
			float c = cos(own.x);
			float s = sin(own.x);
			v.xz = vec2(c * q.x + s * q.y, c * q.y - s * q.x + NECK);
			n.xz = vec2(c * n.x + s * n.z, c * n.z - s * n.x);
		}
		VERTEX = v;
		NORMAL = n;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - vec3(0.0, high, 0.0);
}

void fragment() {
	float far = length(VERTEX);
	vec3 c = paint;
	vec3 glow = vec3(0.0);
	float rough = 0.6;
	if (part < 2) {
		float near = 1.0 - smoothstep(9.0, 30.0, far);
		float n = vn3(wp * 1.3) * 0.6 + vn3(wp * 3.9 + 7.0) * 0.4;
		float fine = mix(0.5, vn3(wp * 15.0), near);
		c = mix(vec3(0.075, 0.042, 0.038), vec3(0.3, 0.1, 0.048), smoothstep(0.3, 0.68, n));
		c = mix(c, vec3(0.44, 0.21, 0.1), smoothstep(0.55, 0.8, vn3(wp * 0.7 + 20.0)) * 0.5);
		c *= (0.62 + 0.7 * fine) * (0.94 + 0.06 * sin(wp.y * 19.0 + n * 5.0) * near);
		float fleck = smoothstep(0.8, 0.9, vn3(wp * 41.0)) * (1.0 - smoothstep(4.0, 13.0, far));
		c = mix(c, vec3(0.75, 0.48, 0.28), fleck * 0.6);
		rough = mix(0.84, 0.35, fleck);
		vec3 q = wp * 5.0;
		vec3 g = vec3(vn3(q + vec3(0.3, 0.0, 0.0)), vn3(q + vec3(0.0, 0.3, 0.0)), vn3(q + vec3(0.0, 0.0, 0.3))) - vn3(q);
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g, 0.0)).xyz * 1.1 * near);
	}
	if (part == 0) {
		vec2 g = vec2(UV.x * DOORS, UV.y / STOREY);
		float row = floor(g.y);
		g.x += 0.5 * mod(row, 2.0);
		vec2 id = vec2(mod(floor(g.x), DOORS), row);
		float h = vh21(id + UV2.y * 17.0 + 3.0);
		float h2 = vh21(id * 1.7 + 31.0 + UV2.y * 5.0);
		vec2 at = vec2(0.5 + (h2 - 0.5) * 0.3, 0.5 + (h - 0.25) * 0.4);
		float wide = 6.28318 * UV2.x / DOORS;
		vec2 d = (fract(g) - at) * vec2(wide, STOREY);
		float size = min((0.1 + 0.06 * h2) * door_k, wide * 0.2);
		float e = length(d * vec2(1.0, 0.72)) / max(size, 0.001);
		float there = step(h, 0.5) * step(0.5, UV.y);
		float hole = there * (1.0 - smoothstep(0.8, 1.05, e));
		float lip = there * smoothstep(0.95, 1.12, e) * (1.0 - smoothstep(1.15, 1.5, e));
		// The light runs from the bridge down through both towers, and over the plain to the others.
		float way = length(wp - mid);
		float on = smoothstep(0.0, 1.5, now - meet - 1.0 - min(way * 0.34, 1.9 + way * 0.004) - h2 * 0.8);
		c = mix(c * (1.0 + 0.35 * lip), vec3(0.012, 0.008, 0.008), hole);
		float halo = 1.0 - smoothstep(0.9, 1.6, e);
		glow += LAMP * on * there * (hole * max(2.5 - 1.1 * e, 0.0) + halo * halo * 0.3);
	} else if (part == 1) {
		float fresh = exp(-max(now - own.x, 0.0) * 0.5);  // the newest still gleam
		c = mix(c, vec3(0.8, 0.4, 0.17), fresh * 0.7);
		glow += vec3(0.5, 0.2, 0.06) * fresh * 0.5;
	} else if (part == 2) {
		c *= 0.85 + 0.3 * vn3(op * 40.0);
		float spot = 0.0;
		if (kind < 0.5 && op.y > 0.13) {
			rough = 0.38;
			float z0 = floor(op.z / 0.085 + 0.5) * 0.085;
			spot = (1.0 - smoothstep(0.014, 0.022, length(vec2(abs(op.x) - 0.135, op.z - z0)))) * step(abs(z0), 0.1);
		}
		spot = kind > 3.5 ? 1.0 : spot;
		c = mix(c, vec3(0.6, 0.34, 0.15), spot * 0.8);
		glow += LAMP * spot * (0.04 + own.y * 2.4);
	} else {
		c = vec3(0.85, 0.42, 0.16) * (0.8 + 0.4 * vn3(op * 30.0));
		rough = 0.3;
		glow += vec3(0.75, 0.3, 0.08) * (0.55 + 0.2 * sin(now * 1.3 + own.x));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	EMISSION = glow + c * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.45;
}
