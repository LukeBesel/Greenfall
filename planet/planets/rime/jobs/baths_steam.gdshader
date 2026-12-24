shader_type spatial;
// Steam over a bath (baths.gd): one mesh of soft quads that rise, spread and thin out by themselves, so
// nothing runs on the processor. A quad's corner stands in UV, its own number (0 to 1) in COLOR.r.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled, skip_vertex_transform;

instance uniform float amount = 0.0; // 0 none, 1 a good warm bath, up to 1.6 far too hot
instance uniform vec2 reach = vec2(3.0, 3.0); // half axes of the water, in metres

varying float fade;
varying float over; // metres over the water, to melt into it without an edge
varying vec3 sky; // lit from above, whichever way a quad is turned

float h11(float n) {
	return fract(sin(n * 91.345 + 4.17) * 47453.545);
}

void vertex() {
	float id = COLOR.r * 97.0;
	float age = TIME * mix(0.13, 0.2, h11(id)) + h11(id + 1.7);
	float life = fract(age);
	float turn = floor(age); // born elsewhere each time
	float a = h11(id + turn * 3.1) * TAU;
	float r = sqrt(h11(id * 1.3 + turn * 5.7)) * 0.78;
	vec3 at = vec3(cos(a) * r * reach.x, 0.1, sin(a) * r * reach.y);
	at.y += life * mix(1.7, 3.0, h11(id + 9.0)) * (0.7 + 0.3 * amount);
	at.x += sin(TIME * 0.5 + id) * 0.25 * life + life * life * 0.7;
	float size = mix(0.55, 1.6, life) * mix(0.8, 1.3, h11(id + 5.0));
	float spin = id + life * 0.7;
	vec2 corner = (UV - 0.5) * 2.0;
	corner = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * corner;
	vec4 eye = VIEW_MATRIX * MODEL_MATRIX * vec4(at, 1.0);
	eye.xy += corner * size * vec2(1.0, 0.8);
	VERTEX = eye.xyz;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	sky = NORMAL;
	over = dot(eye.xyz - (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, NORMAL);
	fade = smoothstep(0.0, 0.2, life) * (1.0 - smoothstep(0.35, 1.0, life)) * amount;
	fade *= smoothstep(1.0, 3.5, -eye.z);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float soft = 1.0 - smoothstep(0.0, 1.0, d + 0.12 * sin(atan(p.y, p.x) * 3.0 + COLOR.r * 40.0) * d);
	NORMAL = normalize(sky);
	ALBEDO = vec3(0.7, 0.75, 0.79);
	ROUGHNESS = 1.0;
	EMISSION = vec3(0.03, 0.034, 0.04);
	ALPHA = clamp(soft * fade * smoothstep(0.02, 0.6, over) * 0.62, 0.0, 0.8);
}
