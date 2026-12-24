shader_type canvas_item;
// The soft shade behind the title menu. It eases to nothing (no edge where it ends) and carries
// a grain of about one 8-bit step, so the long fade over a bright sky shows no bands.

uniform vec4 shade : source_color = vec4(0.012, 0.04, 0.06, 0.8);
uniform float reach = 0.8;

void fragment() {
	float k = 1.0 - smoothstep(0.0, 1.0, UV.x / reach);
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	COLOR = vec4(shade.rgb, clamp(shade.a * k + grain * 0.012 * step(0.001, k), 0.0, 1.0));
}
