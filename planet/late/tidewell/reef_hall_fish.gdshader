shader_type spatial;
// [late works] Small fish that swim by themselves. Each instance: its place is the middle of an oval;
// INSTANCE_CUSTOM = radius x, radius z, where on it, turns per ten seconds (minus: the other way);
// instance colour, its alpha the fish's length in metres. The mesh is a metre long, nose to +X.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float night = 0.0;
varying vec3 tone;
varying float body;

void vertex() {
	float size = COLOR.a;
	float sp = INSTANCE_CUSTOM.w;
	float a = INSTANCE_CUSTOM.z + TIME * sp * 0.9 + 0.12 * sin(TIME * 0.23 + INSTANCE_CUSTOM.z * 5.0);
	float way = sign(sp);
	vec2 d = vec2(-INSTANCE_CUSTOM.x * sin(a), INSTANCE_CUSTOM.y * cos(a)) * way;
	d = normalize(d + vec2(0.0001));
	vec3 v = VERTEX;
	body = v.x;
	float tail = clamp(0.35 - v.x, 0.0, 1.0);
	v.z += sin(TIME * 5.0 + v.x * 5.5 + INSTANCE_CUSTOM.z * 40.0) * 0.13 * tail * tail;
	v *= size;
	mat3 turn = mat3(vec3(d.x, 0.0, d.y), vec3(0.0, 1.0, 0.0), vec3(-d.y, 0.0, d.x));
	NORMAL = turn * NORMAL;
	VERTEX = turn * v + vec3(INSTANCE_CUSTOM.x * cos(a), 0.12 * sin(TIME * 0.31 + INSTANCE_CUSTOM.z * 7.0), INSTANCE_CUSTOM.y * sin(a));
	tone = COLOR.rgb;
}

void fragment() {
	vec3 c = pow(max(tone, vec3(0.0)), vec3(2.0));
	float stripe = smoothstep(0.03, 0.05, abs(body - 0.22)) * smoothstep(0.03, 0.05, abs(body + 0.06));
	c *= mix(0.25, 1.0, stripe);
	ALBEDO = c;
	ROUGHNESS = 0.3;
	METALLIC = 0.15;
	SPECULAR = 0.6;
	EMISSION = c * mix(0.22, 0.55, night);
}
