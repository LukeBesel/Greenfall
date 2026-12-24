shader_type spatial;
// [rime-tracks] The packed snow of a field (tracks_props.gd snow()), for any flat disc: hard, carved by the
// wind into low ridges, a little grey and blue in its hollows so that the pale ice of the prints stands out.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://planet/planets/rime/tales/tracks_snow.gdshaderinc"

uniform vec3 crest : source_color = vec3(0.66, 0.7, 0.74);
uniform vec3 hollow : source_color = vec3(0.5, 0.58, 0.67);
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float relief = 0.1;
uniform bool heaped = false;  // a drift or a cushion with a shape of its own instead of a flat field
uniform float soften = 0.45;  // how far a heap's faces are lit like the flat snow round it

varying vec2 metres;
varying vec3 eye;

void vertex() {
	metres = VERTEX.xz * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	if (heaped) {
		metres = VERTEX.xz + VERTEX.y * vec2(0.6, 0.8);
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), soften));
	}
	eye = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float px = length(fwidth(metres));
	float e = 0.05 + px;
	float h = carved(metres);
	vec2 d = vec2(carved(metres + vec2(e, 0.0)) - h, carved(metres + vec2(0.0, e)) - h) * relief / e;
	vec2 g = texture(grain_n, metres * 0.42).xy * 2.0 - 1.0;
	vec3 n = normalize(vec3(-d.x + g.x * 0.3, 1.0, -d.y + g.y * 0.3));
	mat3 turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	NORMAL = heaped ? normalize(NORMAL + mat3(VIEW_MATRIX) * (turn * vec3(g.x, 0.0, g.y)) * 0.22) : normalize(mat3(VIEW_MATRIX) * (turn * n));
	float tex = texture(grain, metres * 0.42).g;
	float wide = vnoise(metres * 0.16);
	if (heaped) {
		h = 0.35 + h * 0.5;
	}
	vec3 col = mix(hollow, crest, clamp(h * 0.95 + (wide - 0.5) * 0.35, 0.0, 1.0));
	col *= heaped ? mix(0.42, 1.0, COLOR.g) : 1.0;
	ALBEDO = col * (0.72 + 0.32 * tex);
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	EMISSION = (heaped ? col * vec3(0.05, 0.08, 0.15) * (OUTPUT_IS_SRGB ? 1.0 : 0.35) : vec3(0.0)) + vec3(0.55, 0.75, 1.0) * sparkle(metres, normalize(eye), px) * 0.55;
}
