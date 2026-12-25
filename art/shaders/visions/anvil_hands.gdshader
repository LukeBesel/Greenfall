shader_type spatial;
// The town's hands in the sand (story/visions/anvil_hands.gd).
//   part 0 the bed of sand with the hands in it, and the iron that runs over it and cools: the iron is
//     thickest where a hand was, so the hands stay warm the longest, and the smallest one last of all
//   part 1 iron on its way: ladle, stream, basin and runner
//   part 2 the people: COLOR = their colours, UV.x = the joint's height, UV2.x = 1, 2 legs, 3, 4 arms;
//     INSTANCE_CUSTOM = bent forward, arm 3 lifted, arm 4 lifted, stride
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform int part = 0;
uniform float now = 0.0;             // the vision's own second
uniform vec2 cells = vec2(14.0, 8.0);
uniform float cell = 0.3;
uniform vec2 small = vec2(2.0, 7.0); // the cell of the last hand
uniform float pressed = 1.0;         // how deep that one is by now
uniform vec2 gate = vec2(-2.1, -1.2);
uniform float flow_from = 4.9;
uniform float flow_speed = 1.45;     // metres a second
uniform float heat = 1.0;
uniform float hip = 0.9;
varying vec3 op;
varying vec3 paint;

vec2 turn(vec2 v, float a) {
	return vec2(cos(a) * v.x - sin(a) * v.y, sin(a) * v.x + cos(a) * v.y);
}

float finger(vec2 p, vec2 a, vec2 b, float r) {
	vec2 d = b - a;
	vec2 q = p - a;
	return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)) - r;
}

// How far p is outside a hand, in metres; its palm at the origin, its fingers along +y.
float hand(vec2 p) {
	vec2 q = abs(p + vec2(0.0, 0.002)) - vec2(0.026, 0.03);
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.014;
	d = min(d, finger(p, vec2(-0.031, 0.034), vec2(-0.043, 0.094), 0.0088));
	d = min(d, finger(p, vec2(-0.0105, 0.04), vec2(-0.0135, 0.113), 0.0092));
	d = min(d, finger(p, vec2(0.0105, 0.038), vec2(0.0145, 0.105), 0.0088));
	d = min(d, finger(p, vec2(0.031, 0.03), vec2(0.044, 0.08), 0.0076));
	return min(d, finger(p, vec2(-0.03, -0.018), vec2(-0.074, 0.026), 0.0105));
}

// x: how deep the sand is pressed at p, 0..1; y: 1 in the cell of the last hand.
vec2 print_at(vec2 p) {
	vec2 g = p / cell + cells * 0.5;
	vec2 id = floor(g);
	if (id.x < 0.0 || id.y < 0.0 || id.x >= cells.x || id.y >= cells.y) {
		return vec2(0.0);
	}
	float mine = (1.0 - step(0.5, abs(id.x - small.x))) * (1.0 - step(0.5, abs(id.y - small.y)));
	float h1 = vh21(id + 3.7);
	float h2 = vh21(id * 1.3 + 17.0);
	float h3 = vh21(id * 2.1 + 41.0);
	if (mine < 0.5 && h1 < 0.16) {
		return vec2(0.0);
	}
	vec2 q = (g - id - 0.5) * cell;
	float size = 0.6;
	if (mine < 0.5) {
		q -= (vec2(h3, h1) - 0.5) * 0.06;
		size = mix(0.84, 1.12, h3);
	}
	// They reached in from both long sides.
	q = id.y > cells.y * 0.5 - 0.5 ? vec2(q.x, -q.y) : vec2(-q.x, q.y);
	q = turn(q, mine > 0.5 ? 0.12 : (h2 - 0.5) * 1.1);
	q.x *= mine < 0.5 && h2 * 7.0 - floor(h2 * 7.0) > 0.5 ? -1.0 : 1.0;
	float d = hand(q / size + vec2(0.0, 0.035)) * size;
	return vec2((1.0 - smoothstep(-0.007, 0.005, d)) * mix(1.0, pressed, mine), mine);
}

// What iron looks like at a heat of 0..1.
vec3 fire(float h) {
	return vec3(smoothstep(0.0, 0.35, h), smoothstep(0.12, 0.8, h) * 0.72, smoothstep(0.45, 1.1, h) * 0.55) * (h * h * 5.0 + h * 0.9);
}

vec2 bent(vec2 yz, float joint, float a) {
	vec2 q = yz - vec2(joint, 0.0);
	return vec2(cos(a) * q.x - sin(a) * q.y + joint, sin(a) * q.x + cos(a) * q.y);
}

void vertex() {
	op = VERTEX;
	paint = vec3(1.0);
	if (part == 2) {
		paint = pow(COLOR.rgb, vec3(2.2));
		vec4 own = INSTANCE_CUSTOM;
		float limb = UV2.x;
		vec3 v = VERTEX;
		vec3 n = NORMAL;
		if (limb > 0.5 && limb < 2.5) {
			float a = limb < 1.5 ? own.w : -own.w;
			v.yz = bent(v.yz, hip, a);
			n.yz = turn(n.yz, a);
		} else {
			float k = hip / 0.9;
			float w = smoothstep(hip - 0.1 * k, hip + 0.14 * k, v.y);
			if (limb > 2.5) {
				float a = limb < 3.5 ? -own.y : -own.z;
				v.yz = bent(v.yz, UV.x, a);
				n.yz = turn(n.yz, a);
				w = 1.0;
			} else {  // heads bowed a little: they look at the sand
				float a = 0.3 * smoothstep(hip + 0.56 * k, hip + 0.64 * k, v.y);
				v.yz = bent(v.yz, hip + 0.58 * k, a);
				n.yz = turn(n.yz, a);
			}
			v.yz = bent(v.yz, hip, own.x * w);
			n.yz = turn(n.yz, own.x * w);
		}
		VERTEX = v;
		NORMAL = n;
	}
}

void fragment() {
	vec3 c = paint;
	vec3 glow = vec3(0.0);
	float rough = 0.9;
	float metal = 0.0;
	if (part == 0) {
		vec2 p = op.xz;
		float near = 1.0 - smoothstep(1.5, 5.0, length(VERTEX));
		const float STEP_M = 0.0015;
		vec2 at = print_at(p);
		vec2 slope = vec2(print_at(p + vec2(STEP_M, 0.0)).x, print_at(p + vec2(0.0, STEP_M)).x) - at.x;
		// Black founders' sand, smoothed with a board.
		float grain = vn2(p * 210.0);
		vec2 gs = vec2(vn2(p * 210.0 + vec2(0.4, 0.0)), vn2(p * 210.0 + vec2(0.0, 0.4))) - grain;
		vec3 sand = mix(vec3(0.115, 0.085, 0.07), vec3(0.18, 0.135, 0.105), vn2(p * 3.1) * 0.6 + grain * 0.4 * near + 0.2 * (1.0 - near));
		sand *= 1.0 - 0.5 * at.x;
		vec2 tilt = slope * 0.012 / STEP_M - gs * 0.5 * near;
		// The iron: it fills the hands first, then runs on.
		float way = length((p - gate) * vec2(1.0, 1.2)) + 0.44 * (vn2(p * 2.3) - 0.5) - 0.1 * at.x;
		float age = now - flow_from - max(way, 0.0) / flow_speed;
		float wet = smoothstep(0.0, 0.14, age);
		float h = exp(-max(age, 0.0) / mix(2.5, mix(7.0, 13.0, at.y), at.x));
		float skin = vn2(p * 8.0) * 0.6 + vn2(p * 23.0 + 5.0) * 0.4;
		h *= mix(1.0, 0.72 + 0.56 * skin, smoothstep(0.0, 3.0, age));
		vec2 q = p * 5.0 + vec2(now * 0.12, now * 0.07);
		vec2 wave = (vec2(vn2(q + vec2(0.2, 0.0)), vn2(q + vec2(0.0, 0.2))) - vn2(q)) * 1.1 * h;
		vec2 crust = (vec2(vn2(p * 31.0 + vec2(0.3, 0.0)), vn2(p * 31.0 + vec2(0.0, 0.3))) - vn2(p * 31.0)) * 0.5 * near;
		tilt = mix(tilt, wave - slope * 0.004 / STEP_M + crust, wet);
		vec3 iron = mix(vec3(0.075, 0.072, 0.078), vec3(0.15, 0.125, 0.115), skin);
		c = mix(sand, iron, wet);
		rough = mix(0.95, 0.5, wet);
		metal = 0.35 * wet;
		glow = fire(clamp(h, 0.0, 1.0)) * wet;
		NORMAL = normalize((VIEW_MATRIX * vec4(tilt.x, 1.0, tilt.y, 0.0)).xyz);
	} else if (part == 1) {
		float n = vn2(vec2(UV.x * 6.0, UV.y * 2.0 - now * 0.9));
		c = vec3(0.09, 0.08, 0.08);
		rough = 0.5;
		glow = fire(clamp(heat, 0.0, 1.0)) * (0.9 + 0.2 * n);
	} else {
		c *= 0.9 + 0.2 * vn3(op * 24.0);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.4;
	EMISSION = glow;
}
