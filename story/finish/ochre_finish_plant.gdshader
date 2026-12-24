shader_type spatial;
// [ochre-finish] Everything that grows in the finish film, drawn as MultiMeshes: it comes up out of the
// ground when the green has followed the water as far as the plant. INSTANCE_CUSTOM: r = metres of
// `green_front` at which it starts, g = a random, b = petal hue 0..1, a = how much it takes a tint.
// atlas_on: the regrowth kit's cards (art/models/flora: COLOR r sway, g shade, a kind);
// else Ochre's own palms and succulents (vertex colours in sRGB, a = sway).
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform bool atlas_on = false;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float green_front = 0.0;
uniform float grow_m = 26.0;
uniform float time_s = 0.0;
uniform float wind = 1.0;
uniform vec3 leaf_a = vec3(0.1, 0.21, 0.035);
uniform vec3 leaf_b = vec3(0.3, 0.42, 0.09);
varying vec4 vc;
varying vec3 petal;
varying float rnd;

void vertex() {
	vc = COLOR;
	rnd = INSTANCE_CUSTOM.g;
	float k = clamp((green_front - INSTANCE_CUSTOM.r) / grow_m, 0.0, 1.0);
	float s = 1.0 - pow(1.0 - k, 3.0);
	VERTEX *= vec3(mix(0.55, 1.0, s), 1.0, mix(0.55, 1.0, s)) * max(s, 0.0001);
	float h = INSTANCE_CUSTOM.b;
	petal = h < 0.46 ? vec3(1.0, 0.42, 0.12) : (h < 0.62 ? vec3(0.98, 0.86, 0.7) : (h < 0.76 ? vec3(0.72, 0.36, 0.86) : vec3(1.0, 0.74, 0.12)));
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = o.x * 0.13 + o.z * 0.09 + rnd * 3.0;
	float w = atlas_on ? COLOR.r : COLOR.a * COLOR.a * 0.12;
	float gust = 0.5 + 0.5 * sin(dot(o.xz, vec2(0.05, 0.035)) - time_s * 0.9);
	VERTEX.x += (sin(time_s * 1.6 + ph) * 0.08 + gust * 0.12) * w * wind * s;
	VERTEX.z += sin(time_s * 2.1 + ph * 1.7) * 0.05 * w * wind * s;
	// Lit from the sky, both faces alike: a leaf is thin, and a crown with its own hard faces went black.
	NORMAL = normalize(mix(NORMAL * sign(NORMAL.y + 0.001), vec3(0.0, 1.0, 0.0), 0.6));
}

void fragment() {
	if (atlas_on) {
		vec4 t = texture(atlas, UV);
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = mix(0.42, 0.18, smoothstep(8.0, 45.0, length(VERTEX)));
		float is_leaf = step(0.25, vc.a);
		float is_petal = step(0.75, vc.a);
		vec3 col = t.rgb;
		float mx = max(col.r, max(col.g, col.b));
		float mn = min(col.r, min(col.g, col.b));
		float white = is_petal * (1.0 - smoothstep(0.1, 0.32, (mx - mn) / max(mx, 0.001)));
		float lum = dot(col, vec3(0.3, 0.55, 0.15));
		vec3 leaf = mix(leaf_a, leaf_b, smoothstep(0.03, 0.4, lum)) * mix(vec3(0.85, 1.0, 1.0), vec3(1.15, 1.02, 0.8), rnd);
		col = mix(col, leaf, 0.85 * is_leaf * (1.0 - white));
		col = mix(col, col * petal, white);
		ALBEDO = col * mix(0.45, 1.0, vc.g);
		BACKLIGHT = col * 0.45;
	} else {
		vec3 own = pow(COLOR.rgb, vec3(2.2));
		ALBEDO = own * mix(1.0, 1.45, rnd);
		BACKLIGHT = own * 0.7;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.8;
}
