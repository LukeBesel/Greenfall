shader_type spatial;
// Clear lake ice cut into blocks, on Derrick Nine's sledges (jobs/sledges.gd). Solid, so it needs no
// sorting: bright saw-cut edges, a blue heart, a milky cloud of trapped air. In the block's own space,
// so that nothing swims when the sledge moves.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float shine = 0.0; // a little of the light that goes through it by night
varying vec3 at;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973) + 0.31);
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	// Looked into a hand deep: the cloud inside shifts against the face as one walks by.
	vec3 into = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	into = transpose(mat3(MODEL_MATRIX)) * into;
	float cloud = smoothstep(0.42, 0.78, vn3((at + into * 0.16) * vec3(2.6, 3.4, 2.6)));
	float fine = vn3(at * vec3(9.0, 30.0, 9.0));
	float cloudy = cloud * (0.55 + 0.45 * vn3((at + into * 0.08) * 11.0));
	vec3 col = mix(vec3(0.15, 0.31, 0.42), vec3(0.32, 0.5, 0.6), fine * 0.35 + 0.3 * cloud);
	col = mix(col, vec3(0.66, 0.79, 0.87), cloudy * 0.6);
	// The cut edges are where the bevel turns the normal away from the block's axes.
	vec3 n = abs(transpose(mat3(MODEL_MATRIX)) * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float edge = 1.0 - smoothstep(0.86, 0.985, max(n.x, max(n.y, n.z)));
	col = mix(col, vec3(0.78, 0.88, 0.94), max(edge * 0.75, fres * 0.5));
	ALBEDO = col;
	ROUGHNESS = mix(0.16, 0.5, max(cloudy, edge));
	SPECULAR = 0.5;
	EMISSION = vec3(0.03, 0.08, 0.11) * (0.35 + shine) * (1.0 - fres) * (1.0 - cloudy * 0.5);
}
