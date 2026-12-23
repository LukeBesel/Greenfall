shader_type spatial;
// The signs painted on the crates (cast_props.gd): one picture for each metal, so they are told
// apart by shape and not only by colour. The picture's number is in UV.x: number * 2 + 0..1.
//   0 copper: the bridge it came from   1 glass: a sun in a mirror   2 tin: a stack of bars
//   3 bronze: a bell                    4 cold: a snow star         5 steel: a girder's end
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform vec3 white : source_color = vec3(0.84, 0.8, 0.7);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float seg(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r;
}

float picture(int id, vec2 p) {
	if (id == 0) {
		float d = min(box(p - vec2(0.0, -0.1), vec2(0.68, 0.055)), max(abs(length(p - vec2(0.0, -0.42)) - 0.72) - 0.055, -(p.y + 0.12)));
		for (int k = -2; k <= 2; k++) {
			float x = float(k) * 0.24;
			d = min(d, seg(p, vec2(x, -0.1), vec2(x, sqrt(0.5184 - x * x) - 0.42), 0.028));
		}
		return min(d, min(box(p - vec2(-0.5, -0.33), vec2(0.075, 0.2)), box(p - vec2(0.5, -0.33), vec2(0.075, 0.2))));
	}
	if (id == 1) {
		float d = length(p) - 0.27;
		float a = mod(atan(p.y, p.x) + 0.3927, 0.7854) - 0.3927;
		vec2 q = vec2(cos(a), sin(a)) * length(p);
		return min(d, seg(q, vec2(0.41, 0.0), vec2(0.62, 0.0), 0.048));
	}
	if (id == 2) {
		float d = 1.0;
		for (int k = 0; k < 6; k++) {
			int row = k < 3 ? 0 : (k < 5 ? 1 : 2);
			int first = k < 3 ? 0 : (k < 5 ? 3 : 5);
			vec2 at = vec2((float(k - first) - float(2 - row) * 0.5) * 0.46, -0.36 + float(row) * 0.34);
			vec2 q = p - at;
			q.x *= 1.0 + (q.y + 0.13) * 0.9;
			d = min(d, box(q, vec2(0.18, 0.115)) - 0.015);
		}
		return d;
	}
	if (id == 3) {
		float w = 0.24 + 0.32 * smoothstep(0.1, -0.42, p.y) * smoothstep(0.1, -0.42, p.y);
		float body = max(abs(p.x) - w, max(p.y - 0.18, -0.4 - p.y));
		body = min(body, max(length(p - vec2(0.0, 0.18)) - 0.24, -p.y));
		body = min(body, length(p - vec2(0.0, 0.5)) - 0.075);
		return min(body, length(p - vec2(0.0, -0.5)) - 0.1);
	}
	if (id == 4) {
		float a = mod(atan(p.y, p.x) + 0.5236, 1.0472) - 0.5236;
		vec2 q = vec2(cos(a), abs(sin(a))) * length(p);
		float d = seg(q, vec2(0.0), vec2(0.64, 0.0), 0.045);
		d = min(d, seg(q, vec2(0.3, 0.0), vec2(0.44, 0.15), 0.036));
		return min(d, seg(q, vec2(0.46, 0.0), vec2(0.57, 0.11), 0.032));
	}
	return min(box(p, vec2(0.1, 0.5)), min(box(p - vec2(0.0, 0.46), vec2(0.42, 0.1)), box(p + vec2(0.0, 0.46), vec2(0.42, 0.1))));
}

const vec3 GROUND[6] = {vec3(0.42, 0.13, 0.05), vec3(0.05, 0.22, 0.24), vec3(0.2, 0.2, 0.21), vec3(0.09, 0.17, 0.08), vec3(0.06, 0.13, 0.3), vec3(0.055, 0.06, 0.07)};

void fragment() {
	int id = clamp(int(floor(UV.x * 0.5 + 0.0001)), 0, 5);
	vec2 p = (vec2(UV.x - float(id) * 2.0, 1.0 - UV.y) - 0.5) * 2.0;
	float px = fwidth(p.y);
	float wear = fbm(lp.xy * 11.0 + lp.zz * 7.0 + float(id) * 3.0) * 0.65 + vn(lp.xy * 60.0 + lp.z * 31.0) * 0.35;
	float d = picture(id, p * 1.12);
	float rim = abs(box(p, vec2(0.86)) ) - 0.025;
	float ink = 1.0 - smoothstep(-px, px, min(d, rim) + (wear - 0.5) * 0.03);
	vec3 c = mix(GROUND[id] * (0.85 + 0.3 * wear), white * (0.82 + 0.25 * wear), ink * smoothstep(0.24, 0.36, wear));
	float chip = smoothstep(0.66, 0.72, wear + max(abs(p.x), abs(p.y)) * 0.1);
	c = mix(c, vec3(0.2, 0.12, 0.08), chip * 0.85);
	c = mix(c, c * vec3(0.5, 0.42, 0.36), smoothstep(-0.2, -1.0, p.y) * 0.5);
	ALBEDO = c;
	ROUGHNESS = 0.62 + 0.2 * wear;
	METALLIC = 0.0;
	SPECULAR = 0.35;
}
