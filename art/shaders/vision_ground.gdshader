shader_type spatial;
// Ground in the visions: sand with the net of caustics under the sea, leaf litter under the ferns,
// the grass and rock of the river valley.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_m = 3.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);   // the other tone of the patches
uniform vec3 steep : source_color = vec3(0.3, 0.28, 0.26);
uniform float steep_at = 0.8;
uniform float caustics = 0.0;
uniform float patch_m = 14.0;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec3 t = texture(tex, wp.xz / tex_m).rgb;
	vec3 t2 = texture(tex, wp.zx / (tex_m * 3.7)).rgb;
	float n = vfbm(wp.xz / patch_m);
	vec3 c = (t * 0.65 + t2 * 0.35) * mix(tint, tint_b, smoothstep(0.35, 0.65, n));
	float s = smoothstep(steep_at + 0.08, steep_at - 0.1, wn.y + (n - 0.5) * 0.12);
	c = mix(c, steep * (0.6 + 0.8 * vn2(vec2(wp.x + wp.z, wp.y * 3.0) * 0.3)), s);
	ALBEDO = c;
	NORMAL_MAP = texture(nrm, wp.xz / tex_m).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	if (caustics > 0.0) {
		EMISSION = c * vec3(0.8, 1.0, 0.92) * vcaustic(wp.xz * 0.8, TIME * 0.7) * caustics;
	}
}
