shader_type spatial;
// [late works] The Hanging Gardens' own green. One quad is a spray of seven leaflets, or (UV.y 0.5) a head of
// small blossoms, cut out here; far away it closes to a plain leaf so the mass stays. UV2: across -1..1 and along
// 0..1, UV.x: sway, UV.y 1: bark. COLOR.a: the lamplight the plant stands in by night.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float night = 0.0;
varying float lit;

float leaflet(vec2 p, vec2 c, vec2 dir, float hl, float hw) {
	vec2 q = p - c;
	float a = dot(q, dir) / hl;
	float b = dot(q, vec2(-dir.y, dir.x)) / hw;
	return 1.0 - length(vec2(a, b * (1.0 + 0.35 * a)));
}

float floret(vec2 p, vec2 c, float r) {
	vec2 q = p - c;
	return 1.0 - length(q) / (r * (0.76 + 0.24 * cos(atan(q.y, q.x) * 5.0)));
}

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float ph = o.x * 0.9 + o.z * 0.7;
	float w = UV.x * UV.x;
	VERTEX.x += sin(TIME * 0.8 + ph + VERTEX.y * 0.6) * 0.06 * w;
	VERTEX.z += sin(TIME * 1.05 + ph * 1.3 + VERTEX.x) * 0.05 * w;
	lit = COLOR.a;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float bark = step(0.9, UV.y);
	float bloom = step(0.4, UV.y) * (1.0 - bark);
	if (bark < 0.5) {
		vec2 p = vec2(UV2.x * 0.36, UV2.y);
		float px = max(length(dFdx(p)), length(dFdy(p)));
		float near = 1.0 - smoothstep(0.05, 0.16, px);
		float s;
		if (bloom > 0.5) {
			s = max(floret(p, vec2(-0.13, 0.45), 0.17), max(floret(p, vec2(0.13, 0.5), 0.17), max(floret(p, vec2(0.0, 0.74), 0.15), floret(p, vec2(0.0, 0.24), 0.13))));
			c *= 0.75 + 0.45 * clamp(1.0 - s, 0.0, 1.0) * near;
			c = mix(c, vec3(0.9, 0.55, 0.12), smoothstep(0.72, 0.85, s) * near);
		} else {
			vec2 q = vec2(abs(p.x), p.y);
			vec2 d = normalize(vec2(0.8, 0.62));
			float t = leaflet(p, vec2(0.0, 0.83), vec2(0.0, 1.0), 0.17, 0.085);
			float a = leaflet(q, vec2(0.105, 0.24), d, 0.13, 0.062);
			float b = leaflet(q, vec2(0.14, 0.43), d, 0.165, 0.075);
			float e = leaflet(q, vec2(0.105, 0.63), d, 0.145, 0.068);
			s = max(max(t, a), max(b, e));
			float stem = step(q.x, 0.012) * step(p.y, 0.8);
			c *= 0.82 + 0.36 * near * smoothstep(0.0, 0.8, s) + 0.12 * step(p.x, 0.0) * near;
			s = max(s, stem);
		}
		if (s < 0.02 && near > 0.5) {
			discard;
		}
	}
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = c;
	ROUGHNESS = mix(0.55, 0.92, bark);
	SPECULAR = 0.3 * (1.0 - bark);
	BACKLIGHT = c * mix(vec3(0.8, 0.8, 0.35), vec3(0.6, 0.4, 0.3), bloom) * (1.0 - bark) * 0.7;
	EMISSION = c * mix(vec3(0.65), vec3(1.0, 0.8, 0.56) * (0.22 + lit * 1.7), night);
}
