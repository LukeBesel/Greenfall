shader_type canvas_item;
// A light falloff at the edge of the glass. Leave the view through
// the reticle clear, including at low resolutions.
uniform float strength = 1.0;

void fragment() {
	vec2 c = UV - 0.5;
	c.x *= clamp(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0, 1.8);
	float edge = smoothstep(0.42, 1.04, length(c));
	COLOR = vec4(0.015, 0.032, 0.044, edge * 0.52 * strength);
}
