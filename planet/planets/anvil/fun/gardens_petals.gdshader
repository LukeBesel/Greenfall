shader_type spatial;
// Loose petals that drift downwind from one of the late gardens (gardens.gd), so that it can be found
// without a mark on the map. INSTANCE_CUSTOM: r where in its flight, g pace, b its lane. No CPU work.
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec3 tint : source_color = vec3(0.95, 0.6, 0.4);
uniform float reach = 13.0;
// The share of the petals that fly: fewer once the garden has been looked after.
uniform float share = 1.0;

void vertex() {
	float ph = INSTANCE_CUSTOM.r;
	float t = fract(TIME * (0.035 + 0.025 * INSTANCE_CUSTOM.g) + ph);
	float lane = INSTANCE_CUSTOM.b * 6.283;
	vec3 at = vec3(t * reach, 0.9 + 2.3 * sin(t * 2.6) + 0.35 * sin(t * 19.0 + lane), sin(lane) * (0.5 + 2.2 * t) + 0.4 * sin(t * 13.0 + lane));
	float size = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.86, 1.0, t)) * step(ph, share);
	float a = TIME * (1.1 + INSTANCE_CUSTOM.g) + lane;
	float b = TIME * 0.8 + lane * 2.0;
	vec3 v = VERTEX;
	v = vec3(v.x * cos(a) + v.z * sin(a), v.y, v.z * cos(a) - v.x * sin(a));
	v = vec3(v.x, v.y * cos(b) - v.z * sin(b), v.y * sin(b) + v.z * cos(b));
	VERTEX = v * size + at;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// a petal: round at one end, drawn in at the other
	if (dot(p, p) > 1.0 || abs(p.x) > 0.35 + 0.65 * smoothstep(-1.0, 0.2, p.y)) {
		discard;
	}
	ALBEDO = tint * (0.8 + 0.2 * p.y);
	ROUGHNESS = 0.9;
}
