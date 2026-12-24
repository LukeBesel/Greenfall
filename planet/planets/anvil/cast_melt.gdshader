shader_type spatial;
// Molten metal of the casting yard (cast_props.gd): the bath in the furnace and the ladle, the
// metal in a mould, and the stream between them. `heat` 1 = ready to pour, 0 = set and cold, when it
// shows the metal's own colour. Slow and soft everywhere: a skin drifts over it, nothing blinks.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform float heat = 1.0;
uniform float share = 1.0;           // of `heat` that this piece takes
uniform vec4 quarters = vec4(1.0);   // each quarter of a ring's own share of `heat`, from +X towards +Z
uniform vec3 cold_col : source_color = vec3(0.3, 0.3, 0.3);
uniform float cold_metal = 0.7;
uniform vec3 tint = vec3(1.0);       // glass glows a little paler than metal
uniform float glow = 0.92;            // more than this and daylight washes it out to white
uniform float stream = 0.0;          // 1 = falling: UV.x round it, UV.y down it in metres
uniform float grain = 3.0;           // plates of skin per metre

varying vec3 lp;

void vertex() {
	lp = VERTEX;
	if (stream > 0.5) {
		// It narrows as it falls, and its edge wavers a little.
		float w = 1.0 - 0.35 * smoothstep(0.0, 1.0, UV.y);
		VERTEX.xz *= w * (1.0 + 0.09 * sin(UV.y * 9.0 - TIME * 7.0 + UV.x * 6.2832));
	}
}

void fragment() {
	float t;
	float skin = 0.0;
	float h = heat * share;
	if (stream > 0.5) {
		float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float n = vn(vec2(UV.x * 7.0, UV.y * 2.2 - TIME * 3.4)) * 0.6 + vn(vec2(UV.x * 17.0, UV.y * 5.0 - TIME * 5.1)) * 0.4;
		t = heat * (0.62 + 0.42 * pow(facing, 1.6)) * (0.88 + 0.24 * n);
	} else {
		// Which quarter: soft where two meet, as heat runs along the metal.
		float a = atan(lp.z, lp.x) / 1.5707963;
		a = a < 0.0 ? a + 4.0 : a;
		float f = fract(a - 0.5);
		int i = int(mod(floor(a - 0.5) + 4.0, 4.0));
		h *= mix(quarters[i], quarters[(i + 1) % 4], smoothstep(0.3, 0.7, f));
		vec2 p = lp.xz * grain;
		p += (vec2(fbm(p * 0.6 + TIME * 0.05), fbm(p * 0.6 + 31.0 - TIME * 0.04)) - 0.5) * 1.6;
		float field = fbm(p + vec2(TIME * 0.06, 0.0));
		float cover = mix(0.95, 0.24, smoothstep(0.35, 1.0, h));   // the skin closes as it cools
		skin = smoothstep(1.0 - cover - 0.16, 1.0 - cover + 0.16, field);
		float seam = 1.0 - smoothstep(0.0, 0.07, abs(field - (1.0 - cover)));
		t = h * mix(0.78 + 0.3 * field, 0.5 + 0.16 * field, skin) + seam * 0.12 * h;
	}
	float cold = 1.0 - smoothstep(0.02, 0.35, h);
	float g = vn(lp.xz * 46.0);
	ALBEDO = mix(vec3(0.09, 0.035, 0.02), cold_col * (0.8 + 0.35 * g), cold);
	METALLIC = cold_metal * cold;
	ROUGHNESS = mix(0.42 + 0.3 * skin, 0.46 + 0.2 * g, cold);
	SPECULAR = 0.4;
	EMISSION = hot_ramp(t) * tint * glow * (1.0 + 0.45 * smoothstep(0.82, 1.12, t));
}
