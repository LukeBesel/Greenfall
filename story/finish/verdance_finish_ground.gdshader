shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// [verdance-finish] The banks of the Wend and the streets behind them. UV.x = metres from the
// river's middle (minus: Lumi's bank), UV.y = metres downstream. `green` is how far out from Lumi the
// grass has come; `lamps` how far the lamps have come on (each warms the path under it).

uniform sampler2D mud : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float green = 0.0;
uniform float lamps = 0.0;
uniform float swept = 0.0;
uniform vec2 lumi = vec2(-20.0, 0.0);
uniform vec3 lamp_col : source_color = vec3(1.0, 0.68, 0.34);
uniform float lamp_u = 27.0;
uniform float lamp_step = 14.0;
varying vec3 site;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float band(float x, float a, float b, float w) {
	return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x));
}

void vertex() {
	site = VERTEX;
}

void fragment() {
	vec2 p = site.xz;
	float u = abs(UV.x);
	float n1 = vn(p * 0.23);
	float n2 = vn(p * 1.3 + 7.0);
	vec3 soil = texture(mud, p * 0.21).rgb;
	soil = mix(soil, texture(mud, p.yx * 0.057 + 0.3).rgb, 0.4);
	soil = mix(vec3(dot(soil, vec3(0.33))), soil, 0.55) * mix(0.55, 0.85, n1);
	vec3 lawn = texture(grass, p * 0.27).rgb;
	float lum = dot(lawn, vec3(0.3, 0.55, 0.15));
	lawn = mix(lawn, mix(vec3(0.05, 0.1, 0.028), vec3(0.23, 0.33, 0.085), smoothstep(0.03, 0.4, lum)), 0.75) * mix(0.7, 1.15, n1);
	float d = distance(p, lumi) + (n1 - 0.5) * 16.0 + (n2 - 0.5) * 4.0;
	float g = smoothstep(0.0, 9.0, green - d);
	vec3 col = mix(soil, lawn, g);
	float rough = mix(0.86, 0.95, g);
	// The wet margin.
	float wet = 1.0 - smoothstep(0.0, 0.42, site.y);
	col *= 1.0 - 0.55 * wet;
	rough = mix(rough, 0.35, wet * 0.8);
	// Stone path along the top of the bank, a verge, the riverside street, and paving under the houses.
	float path = band(u, 25.2, 28.4, 0.06);
	float street = band(u, 30.4, 34.6, 0.05);
	float yard = smoothstep(34.6, 34.8, u) * (1.0 - smoothstep(262.0, 300.0, u));
	vec3 slab = texture(stone, p * 0.33).rgb * vec3(0.62, 0.6, 0.57);
	vec3 tar = texture(road, p * 0.24).rgb * vec3(0.46, 0.47, 0.5);
	float dust = (1.0 - swept) * (0.45 + 0.55 * smoothstep(0.35, 0.7, n1 * 0.6 + n2 * 0.4));
	col = mix(col, mix(slab, soil * 0.8, dust * 0.7), path);
	col = mix(col, mix(tar, soil * 0.7, dust * 0.6), street);
	// Between the houses: courts, half of them planted once the grass is back.
	vec2 lot = floor((p + 6.0) / 12.0);
	vec3 court = mix(slab * 0.75, lawn * 0.9, g * smoothstep(0.4, 0.6, vn(p * 0.09 + 3.0)));
	col = mix(col, mix(court, soil * 0.75, dust * 0.6), yard);
	rough = mix(rough, 0.7, max(path, street));
	// A kerb either side of the street.
	float kerb = band(u, 30.15, 30.4, 0.03) + band(u, 34.6, 34.85, 0.03);
	col = mix(col, slab * 1.25, kerb * (1.0 - 0.5 * dust));
	// Far land: the country beyond the last street, green again too.
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	// Under each lamp a soft pool of its light.
	float cell = floor(UV.y / lamp_step + 0.5);
	vec2 q = vec2(u - lamp_u, UV.y - cell * lamp_step);
	float lit = smoothstep(0.0, 5.0, lamps - distance(vec2(sign(UV.x) * lamp_u, cell * lamp_step), lumi));
	float pool = exp(-dot(q, q) * 0.085) + 0.25 * exp(-dot(q, q) * 0.02);
	EMISSION = col * lamp_col * pool * lit * 1.7 * step(abs(UV.y + 130.0), 190.0);
}
