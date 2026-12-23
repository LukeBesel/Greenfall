shader_type spatial;
// Warm light behind frosted panes, and the fire in the stove's door (soup.gd). lit 0..1; flame 1 = tongues
// of fire that lick up slowly, 0 = a lamp-lit room, with the shapes of a table and people's places in it.
render_mode unshaded, shadows_disabled;

instance uniform float lit = 0.0;
uniform float flame = 0.0;
uniform float strength = 1.0;

float h(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec3 dark = vec3(0.022, 0.028, 0.034);
	vec2 p = UV - 0.5;
	// The room: a lamp's pool high in the pane, dimmer toward the sill, clouded by old frost.
	float pool = 1.0 - smoothstep(0.0, 0.85, length(p * vec2(0.9, 1.0) + vec2(0.0, 0.16)));
	float frost = noise(UV * vec2(5.0, 6.0)) * 0.5 + noise(UV * 19.0) * 0.5;
	float rim = smoothstep(0.32, 0.5, max(abs(p.x), abs(p.y)));
	vec3 room = mix(vec3(0.42, 0.17, 0.04), vec3(1.0, 0.62, 0.26), pool) * (0.72 + 0.36 * frost);
	room = mix(room, vec3(0.75, 0.6, 0.45), rim * frost * 0.5);
	// The fire: embers low down, tongues above them.
	float t = TIME * 0.9;
	float tongue = noise(vec2(UV.x * 6.0, UV.y * 3.0 + t * 1.6)) * 0.65 + noise(vec2(UV.x * 13.0, UV.y * 6.0 + t * 2.4)) * 0.35;
	float up = 1.0 - UV.y;
	float heat = smoothstep(up * 0.95, up * 0.95 + 0.4, tongue + 0.12);
	vec3 fire = mix(vec3(0.16, 0.03, 0.01), vec3(1.0, 0.36, 0.07), heat);
	fire = mix(fire, vec3(1.0, 0.76, 0.34), smoothstep(0.55, 1.0, heat) * smoothstep(0.75, 0.1, up));
	ALBEDO = mix(dark, mix(room, fire, flame) * strength, lit);
}
