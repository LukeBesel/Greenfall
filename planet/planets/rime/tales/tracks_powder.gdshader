shader_type spatial;
// [rime-tracks] Loose snow over a whole field (tracks_props.gd powder()): one grid, lifted here. Where `mask`
// is 0 it was blown away and the grid sinks under the packed snow; what was blown off lies as a rim.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://planet/planets/rime/tales/tracks_snow.gdshaderinc"

uniform sampler2D mask : hint_default_white, repeat_disable, filter_linear;
uniform float radius = 20.0;
uniform float shallow = 0.16;
uniform float deep = 0.25;
uniform vec3 crest : source_color = vec3(0.68, 0.715, 0.755);
uniform vec3 hollow : source_color = vec3(0.55, 0.62, 0.7);
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec2 at;
varying vec3 eye;

float lies(vec2 p) {
	float m = textureLod(mask, p / (radius * 2.0) + 0.5, 0.0).r;
	return m * (1.0 - smoothstep(radius - 1.2, radius, length(p)));
}

float height(vec2 p) {
	float m = lies(p);
	float ragged = m + (vnoise(p * 3.1) - 0.5) * 0.3 * (1.0 - abs(m * 2.0 - 1.0));
	float body = smoothstep(0.12, 0.85, ragged);
	float rim = smoothstep(0.25, 0.6, ragged) * (1.0 - smoothstep(0.6, 0.98, ragged));
	return mix(shallow, deep, duned(p)) * body + 0.055 * rim - 0.03 * (1.0 - smoothstep(0.0, 0.2, ragged));
}

void vertex() {
	at = VERTEX.xz;
	VERTEX.y = height(at);
	eye = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float px = length(fwidth(at));
	float m = lies(at);
	if (m < 0.03) {
		discard;
	}
	float e = 0.09 + px;
	float h = height(at);
	vec2 d = vec2(height(at + vec2(e, 0.0)) - h, height(at + vec2(0.0, e)) - h) / e;
	vec2 w = downwind(at);
	float ripple = sin(w.x * 21.0 + vnoise(at * 1.1) * 9.0) * smoothstep(0.35, 0.75, vnoise(at * 0.5 + 8.0)) * (1.0 - smoothstep(0.02, 0.07, px));
	vec3 n = normalize(vec3(-d.x * 1.5 + ripple * 0.09 * WIND.x, 1.0, -d.y * 1.5 + ripple * 0.09 * WIND.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * (mat3(MODEL_MATRIX) * n));
	float tex = texture(grain, at * 0.3).g;
	ALBEDO = mix(hollow, crest, clamp(duned(at) * 0.8 + 0.15, 0.0, 1.0)) * (0.8 + 0.22 * tex) * mix(0.82, 1.0, smoothstep(0.0, 0.1, h));
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	EMISSION = vec3(0.6, 0.78, 1.0) * sparkle(at, normalize(eye), px) * 0.5;
}
