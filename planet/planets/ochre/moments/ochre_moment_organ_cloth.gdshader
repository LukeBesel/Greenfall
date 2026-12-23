shader_type spatial;
// The wind organ's cloths and pennants, one MultiMesh. The mesh is a strip: UV.y runs down it, 0 at
// its knot. INSTANCE_CUSTOM: x how strong the wind takes it (0 hangs, 1 streams along local +X),
// y its own phase, z 1 for a pennant's point.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

const float HALF_W = 0.075;

void vertex() {
	float t = UV.y;
	float wind = INSTANCE_CUSTOM.x;
	float ph = INSTANCE_CUSTOM.y * TAU;
	float a = mix(0.12, 1.4, wind) - 0.3 * wind * t + sin(TIME * 1.1 + ph) * 0.06;
	float wave = sin(t * 5.5 - TIME * 3.2 + ph) * t * mix(0.015, 0.09, wind);
	vec2 along = vec2(sin(a), -cos(a));
	vec2 across = vec2(cos(a), sin(a));
	float w = mix(HALF_W, HALF_W * 1.7 * (1.0 - t), INSTANCE_CUSTOM.z);
	VERTEX = vec3(along * t + across * (UV.x * 2.0 - 1.0) * w, wave);
	NORMAL = normalize(vec3(along * -0.5 * cos(t * 5.5 - TIME * 3.2 + ph) * wind, 1.0));
}

void fragment() {
	vec2 weave = sin(UV * vec2(190.0, 900.0));
	ALBEDO = COLOR.rgb * (0.93 + 0.07 * weave.x * weave.y) * mix(1.0, 0.82, UV.y);
	ROUGHNESS = 0.9;
	BACKLIGHT = COLOR.rgb * 0.5;
}
