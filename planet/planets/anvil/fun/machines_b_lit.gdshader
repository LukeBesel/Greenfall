shader_type spatial;
// Paper lanterns, the light that climbs the tower, coals: a warm thing lit from inside. UV.y 0 is its foot.
render_mode cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.62, 0.28);
uniform float energy = 1.4;
uniform float ribs = 0.0;
varying float up;

void vertex() {
	up = UV.y;
}

void fragment() {
	float line = ribs > 0.0 ? 0.72 + 0.28 * smoothstep(0.0, 0.25, abs(fract(up * ribs) - 0.5)) : 1.0;
	ALBEDO = tint * 0.6 * line;
	ROUGHNESS = 0.9;
	EMISSION = tint * line * energy * (ribs > 0.0 ? mix(1.0, 0.45, up) : 1.0);
}
