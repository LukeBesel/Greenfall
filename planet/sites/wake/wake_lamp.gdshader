shader_type spatial;
// A base's lamps, trims and windows while its light spreads outward from the landmark (act_lamps.gd).
// It stands in for the kit's own materials for those seconds and looks as they do when lit:
//   look 0  kit_trim.gdshader (glow colour in CUSTOM0)
//   look 1  a plain lit StandardMaterial3D (window glass, lamp heads)
//   look 2  sash.gdshader
// Each lamp is lit once the wave has passed it. The late lamp has a level of its own.
render_mode diffuse_burley, specular_schlick_ggx;

uniform int look = 0;
uniform vec4 albedo : source_color = vec4(0.05, 0.11, 0.14, 1.0);
uniform vec3 emission : source_color = vec3(1.0, 0.7, 0.4);
uniform float energy = 2.2;
uniform float rough = 0.3;
uniform float metal = 0.0;
uniform float spec = 0.5;

uniform vec3 foot;           // where the wave starts (world), and up
uniform vec3 up_dir = vec3(0.0, 1.0, 0.0);
uniform float front = -1.0;  // how far it has come (m)
uniform vec3 late_at;
uniform float late_r = 0.0;
uniform float late_k = 0.0;

varying vec3 glow;
varying vec3 at_world;
varying vec3 pane_up;

void vertex() {
	glow = CUSTOM0.rgb;
	at_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pane_up = normalize(MODELVIEW_MATRIX[1].xyz);
}

void fragment() {
	vec3 d = at_world - foot;
	float past = front - length(d - up_dir * dot(d, up_dir));
	float on = smoothstep(0.0, 0.7, past);
	on *= 1.0 + 0.5 * exp(-max(past, 0.0) * 0.35);  // the newest ones a little warmer
	if (distance(at_world, late_at) < late_r) {
		on = late_k;
	}
	float lit = min(on, 1.0);
	if (look == 0) {
		vec3 off = mix(glow * 0.22, vec3(0.11), 0.55);
		ALBEDO = mix(off, mix(glow, vec3(1.0), 0.4) * 0.6, lit);
		ROUGHNESS = mix(0.5, 0.3, lit);
		float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		EMISSION = glow * energy * on * mix(0.35, 1.0, face * face);
	} else if (look == 1) {
		ALBEDO = albedo.rgb * mix(0.45, 1.0, lit);
		ROUGHNESS = rough;
		METALLIC = metal;
		SPECULAR = spec;
		EMISSION = emission * energy * on;
	} else {
		float seed = COLOR.b;
		vec3 right = normalize(cross(pane_up, NORMAL));
		vec2 slope = vec2(dot(right, VIEW), -dot(pane_up, VIEW)) / max(0.32, dot(NORMAL, VIEW));
		vec2 inner = UV - slope * 0.085;
		vec2 edge = min(inner, 1.0 - inner);
		float room = smoothstep(0.0, 0.035, min(edge.x, edge.y));
		float shade = 0.10 + fract(seed * 9.31) * 0.36;
		float open = smoothstep(shade - 0.01, shade + 0.01, inner.y);
		float slats = inner.y * 26.0;
		float ridges = cos(slats * TAU) * (1.0 - smoothstep(0.18, 0.5, fwidth(slats)));
		float trans = mix(0.21 + 0.09 * ridges, 1.0, open);
		float bounce = 1.0 - smoothstep(0.12, 1.0, inner.y);
		vec3 warm = mix(vec3(1.0, 0.48, 0.19), vec3(1.0, 0.76, 0.52), fract(seed * 3.7));
		EMISSION = warm * smoothstep(0.17, 0.62, seed) * on * room * trans * (0.06 + 0.32 * bounce);
		float rim = 1.0 - smoothstep(0.0, 0.08, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
		vec3 glass = mix(vec3(0.015, 0.033, 0.048), vec3(0.08, 0.16, 0.20), 1.0 - UV.y);
		ALBEDO = mix(glass, vec3(0.075, 0.059, 0.047), rim * 0.24);
		ROUGHNESS = 0.145 + 0.16 * rim;
		SPECULAR = 0.52;
	}
}
