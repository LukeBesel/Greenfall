shader_type spatial;
// The inside of an old auger hole (lake_props.gd hole()): a disc on the ice through which one looks down
// a drilled shaft. thaw 0 = frozen over long ago, 1 = dark water with light under it.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

uniform float radius = 0.3;
uniform float thaw = 0.0;
uniform vec3 light : source_color = vec3(0.2, 0.75, 0.95);

varying vec3 lpos;
varying vec3 leye;

void vertex() {
	lpos = VERTEX;
	leye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	POSITION = lifted(PROJECTION_MATRIX, (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 v = normalize(lpos - leye);
	vec2 dn = v.xz / max(-v.y, 0.1);
	float deep = mix(0.05, 0.2, thaw);
	vec2 p = lpos.xz;
	vec2 q = p + dn * deep;
	// Where the look meets the shaft's wall.
	float A = dot(dn, dn);
	float B = dot(p, dn);
	float z = (-B + sqrt(max(B * B - A * (dot(p, p) - radius * radius), 0.0))) / max(A, 0.0001);
	float wall = 1.0 - smoothstep(deep - 0.01, deep + 0.01, z);
	vec2 at = p + dn * z;
	float ang = atan(at.y, at.x);
	float t = clamp(z / deep, 0.0, 1.0);
	float screw = 0.5 + 0.5 * sin(z * 130.0 + ang);  // the auger's thread
	vec3 wall_c = mix(vec3(0.62, 0.78, 0.86), vec3(0.06, 0.26, 0.36), t) * (0.8 + 0.25 * screw);
	float r = length(q) / radius;
	vec2 slope = (vec2(vnoise(q * 9.0 + TIME * vec2(0.3, 0.1)), vnoise(q * 9.0 - TIME * vec2(0.1, 0.27) + 7.0)) - 0.5) * 0.14;
	vec3 lid = mix(vec3(0.3, 0.46, 0.57), vec3(0.72, 0.82, 0.89), smoothstep(0.3, 0.75, fbm(q * 7.0) + (r - 0.6) * 0.5));
	float split = abs(q.x * 0.8 + q.y * 0.6 - (facet(q.y * 14.0) - 0.5) * 0.09);
	lid = mix(lid, vec3(0.9, 0.95, 1.0), (1.0 - smoothstep(0.003, 0.012, split)) * 0.6);
	vec3 water = vec3(0.005, 0.02, 0.03);
	vec3 col = mix(lid, water, thaw);
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y) * vec3(thaw, 1.0, thaw));
	ALBEDO = mix(col, wall_c, wall);
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(normalize(mix(n, vec3(-at.x / radius, 0.5, -at.y / radius), wall)), 0.0))).xyz);
	ROUGHNESS = mix(mix(0.6, 0.06, thaw), 0.35, wall);
	SPECULAR = 0.5;
	float breathe = 0.8 + 0.2 * sin(TIME * 0.8);
	EMISSION = light * thaw * breathe * mix(0.34 * smoothstep(1.1, 0.1, r) * (0.7 + 0.6 * vnoise(q * 5.0 + TIME * 0.2)) + 0.06, 0.26 * t + 0.05, wall);
}
