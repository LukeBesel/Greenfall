shader_type spatial;
// Everything at the hot springs that the first snow can settle on: the mossy banks, the timber,
// the sinter rims, the firs (story/visions/rime_snow.gd).
//   COLOR.rgb its own colour (linear)   UV = (how much it shines by itself, how well snow stays on it)
//   UV2.x roughness
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform float snow = 0.0;        // 0 none yet .. 1 white
uniform bool leafy = false;      // blades and boughs: lit from above on both sides
uniform bool mossy = false;      // a cushion of moss, whatever it is made of
uniform bool ground = false;     // the banks: moss from the texture, wet and bare round the pools
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 moss : source_color = vec3(0.3, 0.42, 0.17);
uniform vec3 moss_b : source_color = vec3(0.2, 0.3, 0.12);
uniform vec3 white : source_color = vec3(0.86, 0.9, 0.97);
uniform float grain = 7.0;
uniform float vary = 0.0;        // tone from copy to copy
uniform vec4 pools[4];           // x, z, half widths: the warm ground keeps clear longest
varying vec3 wp;
varying vec3 wn;
varying vec3 op;
varying float tone;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	op = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	tone = 1.0 + vary * (fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9, 78.2))) * 437.5) - 0.5);
}

void fragment() {
	if (!FRONT_FACING && !leafy) {
		NORMAL = -NORMAL;
	}
	float n = vfbm(wp.xz * 0.9);
	float g = vn2(wp.xz * 13.0) * 0.5 + vn2(wp.xz * 37.0) * 0.5;
	float keep = 1.0;
	float rough = UV2.x;
	vec3 c = COLOR.rgb * tone;
	if (ground) {
		vec3 t = texture(tex, wp.xz / 2.3).rgb;
		c = mix(moss, moss_b, smoothstep(0.35, 0.65, vn2(wp.xz * 0.33 + 4.0) * 0.6 + n * 0.4)) * (0.25 + 2.1 * t.g + 0.5 * vn2(wp.xz * 7.0));
		float d = 10.0;
		for (int i = 0; i < 4; i++) {
			d = min(d, (length((wp.xz - pools[i].xy) / pools[i].zw) - 1.0) * min(pools[i].z, pools[i].w));
		}
		float wet = 1.0 - smoothstep(0.5, 2.0 + n * 1.6, d);
		c = mix(c, vec3(0.2, 0.17, 0.13) * (0.4 + 1.2 * n), wet * 0.75);
		keep = 1.0 - 0.55 * (1.0 - smoothstep(0.4, 3.2, d));
		rough = 0.95;
	} else {
		if (mossy) {
			c = mix(moss_b, moss, vn3(op * 5.0 + wp.xxz)) * tone * 0.9;
		}
		c *= 0.72 + 0.56 * vn3(op * vec3(grain, grain * 0.35, grain));
		keep = UV.y;
	}
	// First single grains, then patches, then all of it.
	float s = smoothstep(0.0, 0.42, snow * keep * 1.46 - 0.12 - smoothstep(0.22, 0.78, n * 0.72 + g * 0.28) * 0.92);
	s *= smoothstep(0.3, 0.72, wn.y * (FRONT_FACING || leafy ? 1.0 : -1.0) + (g - 0.5) * 0.2);
	if (leafy && !FRONT_FACING) {
		s *= 0.15;  // the dark underside of a white bough
	}
	ALBEDO = mix(c, white * (0.9 + 0.1 * g), s);
	ROUGHNESS = mix(rough, 0.95, s);
	SPECULAR = leafy ? 0.04 : 0.3;
	EMISSION = COLOR.rgb * UV.x + (leafy ? c * 0.16 * (1.0 - s) : vec3(0.0));
}
