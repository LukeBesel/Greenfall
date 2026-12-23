shader_type spatial;
// [late] Icicle-glass of the Winter Wheel: faceted, deep blue where you look into it, white on its edges, with
// a still, soft light of its own at night.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
varying float along;
varying float sd;

void vertex() {
	along = UV.y;
	sd = COLOR.b;
}

void fragment() {
	// Every face catches the light its own way; the edges of a crystal are white, its heart is deep.
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 r = reflect(-VIEW, NORMAL);
	float glint = smoothstep(0.1, 0.9, (INV_VIEW_MATRIX * vec4(r, 0.0)).y);
	float vein = smoothstep(0.35, 0.65, sin(along * 23.0 + sd * 40.0) * 0.25 + sin(along * 9.0 + sd * 17.0) * 0.25 + 0.5);
	vec3 deep = mix(vec3(0.02, 0.2, 0.48), vec3(0.06, 0.36, 0.66), sd);
	vec3 c = mix(deep, vec3(0.36, 0.68, 0.86), vein * 0.2);
	c = mix(c, vec3(0.86, 0.95, 1.0), clamp(pow(f, 2.0) * 0.7 + glint * 0.3 + smoothstep(0.75, 1.0, along) * 0.35, 0.0, 0.95));
	ALBEDO = c * 0.7;
	ROUGHNESS = 0.08;
	SPECULAR = 0.9;
	EMISSION = c * mix(0.12, 0.6, night);
}
