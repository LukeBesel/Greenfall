shader_type spatial;
// Opaque window into a shallow reveal. UV runs from top left to bottom
// right. Each pane keeps its own shade height when the camera moves.
uniform bool powered = false;
uniform bool damaged = false;
varying vec3 pane_up;

void vertex() {
	pane_up = normalize(MODELVIEW_MATRIX[1].xyz);
}

void fragment() {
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
	float glow = powered ? smoothstep(0.17, 0.62, seed) : 0.0;
	float bounce = 1.0 - smoothstep(0.12, 1.0, inner.y);
	vec3 warm = mix(vec3(1.0, 0.48, 0.19), vec3(1.0, 0.76, 0.52), fract(seed * 3.7));
	EMISSION = warm * glow * room * trans * (0.06 + 0.32 * bounce);
	float rim = 1.0 - smoothstep(0.0, 0.08, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	vec3 glass = mix(vec3(0.015, 0.033, 0.048), vec3(0.08, 0.16, 0.20), 1.0 - UV.y);
	ALBEDO = mix(glass, vec3(0.075, 0.059, 0.047), damaged ? 0.72 : rim * 0.24);
	ROUGHNESS = (damaged ? 0.53 : 0.145) + 0.16 * rim;
	SPECULAR = 0.52;
}
