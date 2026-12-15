shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
void fragment() {
	// Sample the current world. Keep the city and passing crews legible.
	vec2 p = SCREEN_UV;
	float vignette = smoothstep(0.27,0.82,length(p - vec2(0.34,0.36)));
	float blur = 0.85 + 1.7 * vignette;
	vec3 c = textureLod(screen, p, blur).rgb;
	float k = 1.0 - 0.48 * vignette;
	c *= 0.94 * k;
	COLOR = vec4(c,1.0);
}
