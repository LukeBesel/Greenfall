shader_type spatial;
// A track flag at Snowcat Depot: hangs stiff with ice (fly 0) or flies (fly 1). UV.x runs from the pole out.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform vec3 cloth : source_color = vec3(0.72, 0.3, 0.08);
uniform vec3 rime : source_color = vec3(0.75, 0.83, 0.92);
instance uniform float fly = 0.0;
instance uniform float turn = 0.0;

void vertex() {
	float t = TIME * 3.1 + turn;
	float x = UV.x;
	vec3 out_ = vec3(x * 1.4, VERTEX.y - x * 0.08, sin(x * 5.0 - t) * 0.1 * x + sin(x * 9.0 - t * 1.7) * 0.03 * x);
	vec3 hang = vec3(0.06 + x * 0.3, VERTEX.y - x * 0.8, sin(x * 11.0) * 0.05);
	VERTEX = mix(hang, out_, fly);
	NORMAL = normalize(vec3(0.0, 0.15, 1.0) + vec3(cos(x * 5.0 - t) * 0.4 * fly, 0.0, 0.0));
}

void fragment() {
	float ice = (1.0 - fly) * smoothstep(0.35, 0.9, UV.y + 0.25 * sin(UV.x * 23.0));
	ALBEDO = mix(cloth, rime, ice * 0.8);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.9;
}
