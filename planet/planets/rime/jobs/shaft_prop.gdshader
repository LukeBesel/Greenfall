shader_type spatial;
// Things in the Borehole's shaft, built with KitMesh.Builder: CUSTOM0 is their paint, its a says what they
// are made of (0 painted metal, 0.3 wood, 0.1 here: ice).
render_mode unshaded, fog_disabled, shadows_disabled;
#include "res://planet/planets/rime/jobs/shaft_light.gdshaderinc"
uniform float catch_k = 0.0;  // a mark the light has found shines back a little
uniform float gloss_k = 0.25;
uniform float melt = 0.0;     // frost and ice that go away
uniform bool in_hand = false; // the depth wheel by the view: lit evenly, not by the lamp

varying vec3 p;
varying vec3 n;
varying vec4 paint;
varying vec3 own;

void vertex() {
	p = (shaft_from_world * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(mat3(shaft_from_world) * MODEL_NORMAL_MATRIX * NORMAL);
	paint = vec4(pow(CUSTOM0.rgb, vec3(2.2)), CUSTOM0.a);
	own = VERTEX;
}

void fragment() {
	vec3 col = paint.rgb;
	float wood = step(0.2, paint.a);
	float icy = step(0.05, paint.a) * (1.0 - wood);
	vec3 nn = normalize(n);
	float g1 = vn(own.xy * 7.0 + own.z * 5.0);
	float g2 = vn(own.xy * 31.0 + own.zx * 17.0);
	if (in_hand) {
		vec3 e = normalize(NORMAL);
		ALBEDO = col * (0.30 + 0.55 * max(dot(e, normalize(vec3(-0.45, 0.65, 0.7))), 0.0)) * (0.85 + 0.15 * g2)
			+ vec3(0.35, 0.27, 0.16) * pow(max(dot(e, normalize(vec3(-0.2, 0.45, 0.9))), 0.0), 40.0) * gloss_k;
	} else {
		if (melt > 0.0 && vn(own.xy * 3.0 + own.z) * 0.75 + g2 * 0.25 < melt * 1.05) {
			discard;
		}
		float grain = vn(vec2(own.x + own.z, own.y) * vec2(3.0, 40.0)) * 0.5 + vn(vec2(own.y, own.x + own.z) * vec2(3.0, 40.0)) * 0.5;
		col *= mix(0.78 + 0.22 * g1 + 0.12 * (g2 - 0.5), 0.6 + 0.65 * grain, wood);
		float rime = smoothstep(0.55, 0.95, nn.y + (g1 - 0.5) * 0.6) * smoothstep(-64.0, -50.0, p.y);
		col = mix(col, vec3(0.74, 0.84, 0.92), max(rime * 0.85, icy * g1 * 0.35));
		float shine = mix(gloss_k * (0.6 + 0.8 * g2), 0.05, wood) * (1.0 - rime);
		vec3 lit = lamp_lit(col, p, nn, icy, mix(shine, 0.7, icy));
		lit += col * vec3(0.5, 0.75, 0.9) * icy * smoothstep(0.80, 0.98, dot(normalize(p - lamp), aim)) * 0.45;
		ALBEDO = lit * (1.0 + 0.35 * catch_k) + col * LAMP_COL * 0.10 * catch_k;
	}
}
