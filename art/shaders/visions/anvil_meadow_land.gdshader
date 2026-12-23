shader_type spatial;
// Anvil's red meadows, long before the foundries (story/visions/anvil_meadow.gd): the hills, the
// grass on them, the white birds and the drifting leaves. The hills and the blades take colour,
// wind and cloud shade from the same place on the map, so the grass grows out of its own ground.
//   part 0 hills   1 grass: COLOR = height, tone, phase, seed head
//   part 2 a bird: COLOR = its colour, UV = pivot (y, z), UV2.x = 1 neck, 2 legs, 3 wings; INSTANCE_CUSTOM = beat, wings open, in flight, head down
//   part 3 a leaf
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform int part = 0;
uniform bool mirror = false;     // the copy that stands on its head under the lake
uniform float now = 0.0;         // the vision's own second
uniform vec2 wind = vec2(-0.75, 0.66);
uniform vec3 crimson = vec3(0.2, 0.017, 0.02);
uniform vec3 copper = vec3(0.36, 0.1, 0.035);
uniform vec3 rose = vec3(0.42, 0.115, 0.115);
uniform vec3 straw = vec3(0.58, 0.37, 0.17);
uniform vec3 green = vec3(0.1, 0.16, 0.04);
uniform vec3 lake = vec3(0.0, -72.0, 48.0);   // middle x, z and radius
varying vec3 wp;
varying vec3 wn;
varying vec3 tone;
varying float thru;    // light that comes through from behind
varying float lit;     // 1 in the sun, less under a cloud
varying float thru_px; // the same two for the light, per pixel
varying float lit_px;

// Long soft fronts that travel downwind, bent and broken up: 0 calm .. 1 the crest of a gust.
float gust(vec2 p) {
	vec2 q = vec2(dot(p, wind), dot(p, vec2(-wind.y, wind.x)));
	q.x -= now * 5.5;
	float a = vn2(vec2(q.x / 13.0 + 1.2 * sin(q.y * 0.03), q.y / 46.0));
	float b = vn2(vec2(q.x / 5.0 + 3.0, q.y / 15.0 + 7.0));
	return smoothstep(0.4, 0.85, a * 0.72 + b * 0.28);
}

float cloud_lit(vec2 p) {
	vec2 q = p + wind * -now * 8.0;
	return mix(0.2, 1.0, smoothstep(0.58, 0.4, vn2(q / 88.0 + vec2(7.9, 37.6)) * 0.68 + vn2(q / 37.0 + 5.0) * 0.32));
}

vec3 meadow(vec2 p, float g) {
	float a = vfbm(p / 48.0 + 3.0);
	float b = vfbm(p / 15.0 + 11.0);
	vec3 c = mix(crimson, copper, smoothstep(0.36, 0.64, a));
	c = mix(c, rose, smoothstep(0.5, 0.72, b) * 0.6);
	c = mix(c, straw, smoothstep(0.6, 0.78, a * 0.5 + (1.0 - b) * 0.5) * 0.8);
	float shore = length(p - lake.xy) - lake.z;
	c = mix(c, green, smoothstep(5.0, 0.5, shore + (b - 0.5) * 7.0) * 0.75);
	return mix(c, rose * 1.15 + vec3(0.06, 0.04, 0.02), g * 0.42);
}

vec2 turn(vec2 v, float a) {
	return vec2(cos(a) * v.x - sin(a) * v.y, sin(a) * v.x + cos(a) * v.y);
}

void vertex() {
	mat4 m = MODEL_MATRIX;
	if (part == 2) {
		float k = UV2.x;
		vec3 v = VERTEX;
		vec3 n = NORMAL;
		if (k > 2.5) {
			float sd = sign(v.x);
			float out_ = abs(v.x);
			// Folded, the long wing lies along the flank; open, it beats, the hand a little behind the arm.
			vec3 shut = vec3(sd * (0.135 - out_ * 0.05), UV.x - 0.02 - (v.z - UV.y) * -0.42 - out_ * 0.12, UV.y - out_ * 0.5 + 0.1);
			float a = sin(INSTANCE_CUSTOM.x) * 0.62 + 0.16;
			float h = a + sin(INSTANCE_CUSTOM.x - 0.9) * 0.4;
			float arm = min(out_, 0.5);
			float hand = max(out_ - 0.5, 0.0);
			vec3 wide = vec3(sd * (arm * cos(a) + hand * cos(h)), v.y + arm * sin(a) + hand * sin(h), v.z);
			v = mix(shut, wide, INSTANCE_CUSTOM.y);
			n = mix(vec3(sd, 0.3, 0.0), vec3(-sd * sin(a), cos(a), 0.0), INSTANCE_CUSTOM.y);
		} else if (k > 1.5) {
			float a = INSTANCE_CUSTOM.z * 1.45;
			v.yz = turn(v.yz - UV, a) + UV;
		} else if (k > 0.5) {
			float a = INSTANCE_CUSTOM.z * 0.95 + INSTANCE_CUSTOM.w;
			v.yz = turn(v.yz - UV, a) + UV;
			n.yz = turn(n.yz, a);
		}
		VERTEX = v;
		NORMAL = normalize(n);
		tone = COLOR.rgb;
		thru = k > 2.5 ? 0.6 : 0.12;
	}
	wp = (m * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(m) * NORMAL);
	if (mirror) {
		wn.y = -wn.y;
	}
	lit = 1.0;
	if (part == 1) {
		vec3 o = m[3].xyz;
		float g = gust(o.xz);
		float w = COLOR.r * COLOR.r * length(m[1].xyz);
		float sw = sin(now * 1.9 + COLOR.b * 6.28 + o.x * 0.7) * 0.07 + sin(now * 3.1 + COLOR.b * 17.0) * 0.025;
		float lean = 0.1 + g * 0.55 + sw * (0.6 + g);
		wp.xz += wind * lean * w;
		wp.y -= lean * lean * w * 0.55;
		VERTEX = (inverse(m) * vec4(wp, 1.0)).xyz;
		vec3 c = meadow(o.xz, g);
		float r = fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 437.5);   // no two tufts quite alike
		c = mix(c, mix(copper, straw, smoothstep(0.75, 1.0, r)), smoothstep(0.55, 0.8, r) * 0.65);
		c *= (0.72 + 0.56 * COLOR.g) * (1.0 + 0.45 * g);
		c = mix(c, (straw * 0.8 + 0.1) * (0.6 + 0.6 * COLOR.g), COLOR.a * 0.9);
		tone = c * mix(0.48, 1.12, smoothstep(0.0, 0.75, COLOR.r));
		thru = smoothstep(0.25, 1.0, COLOR.r) * mix(0.55, 1.5, COLOR.a);
		wn = normalize(mix(wn, vec3(0.0, 1.0, 0.0), 0.8));
		lit = cloud_lit(o.xz);
	} else if (part == 3) {
		tone = INSTANCE_CUSTOM.rgb;
		thru = 0.9;
	}
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 c = tone;
	thru_px = thru;
	lit_px = lit;
	if (part == 0) {
		float g = gust(wp.xz);
		lit_px = cloud_lit(wp.xz);
		float d = length(VERTEX);
		c = meadow(wp.xz, g);
		// Tufts, coarser with distance so that they never shimmer.
		float near = vn2(wp.xz * vec2(2.6, 1.3)) - 0.5;
		float mid_ = vn2(wp.xz * vec2(0.62, 0.36) + 4.0) - 0.5;
		c *= mix(vec3(0.62, 0.5, 0.52), vec3(1.2, 1.12, 0.95), smoothstep(0.3, 0.68, vn2(wp.xz / 95.0 + 8.0) * 0.7 + vn2(wp.xz / 31.0) * 0.3)) + near * 0.8 * smoothstep(90.0, 20.0, d) + mid_ * 0.7 * smoothstep(420.0, 90.0, d);
		c *= mix(0.55, 1.0, smoothstep(4.0, 34.0, d));   // the dark between the blades
		c *= mix(0.62, 1.0, lit_px);
		thru_px = 0.3 + 0.35 * g;
	} else if (part == 2 && !FRONT_FACING && thru > 0.5) {
		n = -n;
	}
	if (mirror) {
		n.y = -n.y;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}

void light() {
	vec3 l = LIGHT;
	if (mirror) {   // lit as the things above the water are
		vec3 u = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		l -= 2.0 * dot(l, u) * u;
	}
	float ndl = dot(NORMAL, l);
	float wrap = clamp((ndl + 0.25) / 1.25, 0.0, 1.0);
	float behind = pow(max(dot(VIEW, -l), 0.0), 3.0);
	float att = mirror ? 1.0 : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * att * lit_px * (vec3(wrap) + thru_px * (0.15 + 1.1 * behind) * vec3(1.1, 0.96, 0.78)) / PI;
}
