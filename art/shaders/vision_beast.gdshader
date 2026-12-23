shader_type spatial;
// Living things in the visions on the old TVs: the drifting giants of the warm sea, the herd under
// the ferns and the Settlers in their street. One smooth mesh each (story/vision_kit.gd), moved
// here by where a point is on the body, so nothing needs bones.
//   UV   = the limb's pivot (y, z)   UV2 = (limb: 0 body, 1..4 legs or arms; knee height)
//   COLOR.r how pale (belly)   COLOR.g dark markings   COLOR.b occlusion
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://art/shaders/vision_noise.gdshaderinc"

uniform int mode = 0;            // 0 swims, 1 walks
uniform bool many = false;       // drawn as a MultiMesh: INSTANCE_CUSTOM = phase, gait, sway, -
uniform float phase = 0.0;
uniform float gait = 0.4;
uniform float body_len = 20.0;
uniform float body_half = 2.0;
uniform float flap = 0.42;
uniform vec3 back : source_color = vec3(0.2, 0.25, 0.28);
uniform vec3 belly : source_color = vec3(0.7, 0.72, 0.68);
uniform vec3 mark : source_color = vec3(0.1, 0.12, 0.14);
uniform float mottle = 0.6;
uniform float mottle_m = 1.4;    // metres
uniform float caustics = 0.0;
uniform float rough = 0.7;
uniform float rim = 0.2;

varying vec3 op;
varying vec3 wp;
varying vec3 wn;
varying vec3 coat;

vec3 turn_x(vec3 p, vec2 piv, float a) {
	float c = cos(a);
	float s = sin(a);
	vec2 q = p.yz - piv;
	return vec3(p.x, piv.x + c * q.x - s * q.y, piv.y + s * q.x + c * q.y);
}

vec3 pose(vec3 p, vec2 piv, vec2 limb, float ph, float g, float sway) {
	if (mode == 0) {
		float z = p.z / body_len;
		float tail = clamp(0.28 - z, 0.0, 1.0);
		float fin = max(abs(p.x) - body_half * 0.7, 0.0) * smoothstep(-0.34, -0.2, z);
		p.y += sin(ph + z * 5.0) * pow(tail, 1.7) * body_len * 0.16;
		p.y += sin(ph * 0.5 + 0.6 - fin * 0.16 + z * 1.5) * fin * flap;
		p.x -= sign(p.x) * fin * (0.05 + 0.1 * abs(sin(ph * 0.5 + 0.6)));
		p.x += sin(ph * 0.31 + z * 2.2) * body_len * 0.012;
		return p;
	}
	if (limb.x > 0.5) {
		float off = (limb.x > 1.5 && limb.x < 3.5) ? 3.14159 : 0.0;
		off += limb.x > 2.5 ? 0.55 : 0.0;
		float h = max(piv.x, 0.1);
		float knee = max(limb.y, 0.0);
		float low = 1.0 - smoothstep(knee - h * 0.07, knee + h * 0.07, p.y);
		float bend = max(cos(ph + off), 0.0) * g * 1.5;
		p = turn_x(p, vec2(knee, piv.y), bend * low);
		float w = 1.0 - smoothstep(h - h * 0.24, h + h * 0.08, p.y);
		p = turn_x(p, piv, -sin(ph + off) * g * w);
	} else {
		p.y += sin(ph * 2.0) * body_len * 0.006 * step(0.05, g);
		float front = smoothstep(0.1, 0.9, p.z / body_len + 0.2);
		p.x += sin(ph * 0.5) * front * front * body_len * 0.03;
		p.y += sin(ph + 0.8) * front * front * body_len * 0.02;
		float tail = clamp(-p.z / body_len - 0.25, 0.0, 1.0);
		p.x += sin(ph * 0.5 + 1.0 + p.z * 0.5) * tail * body_len * 0.2;
	}
	p.x += sway * p.y;
	return p;
}

void vertex() {
	float ph = phase;
	float g = gait;
	float sway = 0.0;
	coat = back;
	if (many) {
		ph = INSTANCE_CUSTOM.x + TIME * INSTANCE_CUSTOM.w;
		g = INSTANCE_CUSTOM.y;
		sway = INSTANCE_CUSTOM.z * sin(TIME * 1.7 + INSTANCE_CUSTOM.x);
		coat = INSTANCE_CUSTOM.x >= 0.0 ? back : back;
	}
	op = VERTEX;
	vec3 n = dot(NORMAL, NORMAL) > 0.01 ? normalize(NORMAL) : vec3(0.0, 1.0, 0.0);
	vec3 t = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0, 1, 0)) : cross(n, vec3(1, 0, 0)));
	vec3 b = cross(n, t);
	float e = body_len * 0.004;
	vec3 p0 = pose(VERTEX, UV, UV2, ph, g, sway);
	vec3 p1 = pose(VERTEX + t * e, UV, UV2, ph, g, sway);
	vec3 p2 = pose(VERTEX + b * e, UV, UV2, ph, g, sway);
	VERTEX = p0;
	vec3 nn = cross(p1 - p0, p2 - p0);
	NORMAL = dot(nn, nn) > 1e-14 ? normalize(dot(nn, n) < 0.0 ? -nn : nn) : n;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	NORMAL = dot(NORMAL, NORMAL) > 0.0001 ? normalize(NORMAL) : VIEW;
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = normalize(NORMAL - VIEW * dot(NORMAL, VIEW) * 1.05);  // a thin edge, seen just past its rim
	}
	float n = vn3(op / mottle_m) * 0.6 + vn3(op / mottle_m * 2.7 + 5.0) * 0.4;
	float fine = vn3(op / mottle_m * 11.0);
	vec3 c = many ? pow(COLOR.rgb, vec3(2.2)) * back : mix(coat, belly, COLOR.r);
	if (!many) {
		c = mix(c, mark, smoothstep(0.5, 0.72, n) * mottle * (1.0 - COLOR.r * 0.8));
		c = mix(c, mark, COLOR.g * 0.8);
		c *= (0.82 + 0.3 * fine) * mix(0.45, 1.0, COLOR.b);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * r * rim;
	if (caustics > 0.0) {
		float up = smoothstep(-0.1, 0.8, wn.y);
		EMISSION += c * vec3(0.75, 1.0, 0.9) * vcaustic(wp.xz * 0.8, TIME * 0.7) * up * caustics;
	}
}
