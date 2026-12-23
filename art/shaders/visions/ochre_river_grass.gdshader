shader_type spatial;
// The grassland of Ochre's first vision: blades in tufts, and the land they stand on (land = true).
// The same wind passes over both, so a gust runs from the bank to the foot of the bluffs.
//   blades: COLOR.r height (0 root .. 1 tip), g its own shade, b its own phase
//   land:   COLOR.r metres from the water / 12
render_mode cull_disabled, world_vertex_coords, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform bool land = false;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 root : source_color = vec3(0.36, 0.25, 0.11);
uniform vec3 tip : source_color = vec3(0.86, 0.66, 0.3);
uniform vec3 green : source_color = vec3(0.5, 0.5, 0.2);
uniform float now = 0.0;
uniform float bend = 0.5;
uniform float up_y = 1.0;  // -1 for the copy the water mirrors
varying vec3 wp;
varying float gust;
varying float tone;

float wind_at(vec2 p) {
	float w = sin(p.x * 0.17 - p.y * 0.09 - now * 1.05 + 3.0 * vn2(p * 0.035 + vec2(-now * 0.05, 0.0)));
	return smoothstep(0.1, 1.0, w);
}

void vertex() {
	vec2 o = land ? VERTEX.xz : MODEL_MATRIX[3].xz;
	gust = wind_at(o);
	tone = vn2(o * 0.09) * 0.7 + COLOR.g * 0.3;
	if (!land) {
		float k = COLOR.r * COLOR.r * bend * length(MODEL_MATRIX[1].xyz);
		float a = 0.25 + 0.95 * gust + 0.16 * sin(now * 2.1 + COLOR.b * 6.3 + o.x) * (0.4 + gust);
		VERTEX.x += a * k;
		VERTEX.z -= a * k * 0.35;
		VERTEX.y -= a * a * k * 0.3 * up_y;
		NORMAL = normalize(NORMAL + vec3(-0.75, 0.65, 0.3));
	}
	wp = VERTEX;
}

void fragment() {
	vec3 c;
	if (land) {
		float d = COLOR.r * 12.0;
		float n = vfbm(wp.xz * 0.7);
		vec3 g = texture(grass_tex, wp.xz / 3.1).rgb * 0.6 + texture(grass_tex, wp.zx / 17.0).rgb * 0.5;
		vec3 far_c = mix(mix(tip, root, 0.25), green, smoothstep(0.55, 0.85, tone) * 0.6);
		g *= far_c * 1.4 * (1.0 + 0.3 * gust);
		vec3 m = texture(mud_tex, wp.xz / 2.3).rgb * vec3(1.75, 1.35, 1.0);
		m *= mix(0.4, 1.0, smoothstep(0.15, 1.6, d + n * 0.8));
		c = mix(m, g, smoothstep(1.9, 4.2, d + (n - 0.5) * 3.2));
		ROUGHNESS = mix(0.45, 0.95, smoothstep(0.1, 1.3, d + n * 0.5));
		SPECULAR = 0.25;
	} else {
		c = mix(root, mix(tip, green, smoothstep(0.55, 0.9, tone) * 0.55), smoothstep(0.0, 0.75, COLOR.r));
		c *= 0.72 + 0.5 * COLOR.g + 0.28 * gust * COLOR.r;
		BACKLIGHT = c * 0.32 * COLOR.r;
		ROUGHNESS = 0.8;
		SPECULAR = 0.12;
	}
	ALBEDO = c;
}
