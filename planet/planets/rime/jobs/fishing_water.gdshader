shader_type spatial;
// The water in a fishing hole on Lantern Lake: black and still, with rings that come faster and higher the
// harder something pulls on the line (`stir` 0..1). The mesh is a flat disc, 1 m across.
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform float stir = 0.0;
instance uniform float warm = 0.0;  // the ice lantern beside it is lit
varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0;
}

void fragment() {
	float r = length(at);
	float wave = sin(r * 17.0 - TIME * 5.0) * stir + sin(at.x * 5.0 + TIME * 0.9) * sin(at.y * 4.0 - TIME * 0.7) * 0.12;
	vec2 out_way = at / max(r, 0.05);
	vec2 slope = out_way * wave * 0.3 * (1.0 - smoothstep(0.8, 1.0, r));
	vec3 deep = vec3(0.012, 0.045, 0.075);
	// Light comes through the ice at the rim.
	vec3 col = mix(deep, vec3(0.05, 0.2, 0.28), smoothstep(0.55, 1.0, r) * 0.8);
	col += vec3(0.16, 0.24, 0.28) * max(wave, 0.0) * stir * 0.55;
	ALBEDO = col;
	NORMAL_MAP = vec3(0.5 + slope, 1.0);
	ROUGHNESS = 0.16;
	SPECULAR = 0.45;
	EMISSION = vec3(1.0, 0.55, 0.2) * warm * smoothstep(0.35, 1.0, r) * 0.16;
}
