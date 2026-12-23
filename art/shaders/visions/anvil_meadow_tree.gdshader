shader_type spatial;
// The red-leaved trees round the lake (story/visions/anvil_meadow.gd): the game's own oaks and
// birches (plants/flora_kit.gd, same vertex colours: sway, occlusion, phase, kind) in crimson and copper.
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool mirror = false;
uniform float now = 0.0;
uniform vec2 wind = vec2(-0.75, 0.66);
varying vec4 vc;
varying vec3 hue;
varying float lit;
varying vec3 wp;

void vertex() {
	vc = COLOR;
	vec3 o = MODEL_MATRIX[3].xyz;
	float r = fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 437.5);
	hue = mix(vec3(0.36, 0.028, 0.026), vec3(0.46, 0.13, 0.035), smoothstep(0.35, 0.9, r));
	hue = mix(hue, vec3(0.4, 0.075, 0.075), step(r, 0.18));
	float sc = length(MODEL_MATRIX[1].xyz);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = 0.5 + 0.35 * sin(now * 1.1 + r * 6.3 + o.x * 0.05) + 0.12 * sin(now * 2.3 + r * 11.0);
	w.xz += wind * s * vc.r * sc * 0.8;
	w += NORMAL * sin(now * (4.0 + 2.0 * vc.b) + vc.b * 37.0) * 0.014 * sc * step(0.25, vc.a);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	wp = w;
	vec2 q = o.xz + wind * -now * 8.0;
	lit = mix(0.42, 1.0, smoothstep(0.58, 0.4, vn2(q / 88.0 + vec2(7.9, 37.6)) * 0.68 + vn2(q / 37.0 + 5.0) * 0.32));   // the meadow's cloud shade
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;   // the crown's own puffed normals, the same from both sides
	}
	vec4 t = texture(atlas, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.42, 0.16, smoothstep(8.0, 45.0, length(VERTEX)));
	float leaf = step(0.25, vc.a);
	float l = dot(t.rgb, vec3(0.3, 0.55, 0.15));
	vec3 c = mix(t.rgb * vec3(1.5, 1.25, 1.15), hue * (0.12 + 2.9 * l) * (0.65 + 0.7 * vn3(wp * 2.3)), leaf);
	ALBEDO = min(c * mix(mix(0.5, 0.36, leaf), 1.0, vc.g), vec3(0.8));
	ROUGHNESS = 1.0;
}

void light() {
	vec3 l = LIGHT;
	if (mirror) {
		vec3 u = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		l -= 2.0 * dot(l, u) * u;
	}
	float ndl = dot(NORMAL, l);
	float leaf = step(0.25, vc.a);
	float wrap = clamp((ndl + 0.35) / 1.35, 0.0, 1.0);
	float through = (max(-ndl, 0.0) * 0.35 + pow(max(dot(VIEW, -l), 0.0), 3.0) * 0.7) * leaf * (0.35 + 0.65 * vc.g);
	float att = mirror ? 1.0 : mix(ATTENUATION, 1.0, 0.34 * leaf * vc.g);
	DIFFUSE_LIGHT += LIGHT_COLOR * att * lit * (vec3(wrap) + through * vec3(1.2, 0.98, 0.7)) / PI;
}
