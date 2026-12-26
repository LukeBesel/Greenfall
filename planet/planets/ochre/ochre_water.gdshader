shader_type spatial;
// [planet-ochre] The pit-floor pond: brown tailings sludge with a salt rim while ruined, a clear
// turquoise oasis pool once restored (clean 0..1).
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float clean = 0.0;
uniform float time_s = 0.0;
// A base's pond: a round sheet this wide (m), laid out in its own space wherever it stands on the
// globe. 0 = the pit's pond, whose UV.x runs from the middle to the shore.
uniform float pond_r = 0.0;
uniform sampler2D tex_mud : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sludge = vec3(0.34, 0.27, 0.16);
uniform vec3 oasis_deep = vec3(0.03, 0.3, 0.33);
uniform vec3 oasis_shallow = vec3(0.2, 0.62, 0.55);
uniform vec3 salt = vec3(0.92, 0.9, 0.82);
varying vec3 wpos;
varying vec3 lpos;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lpos = VERTEX; }

void fragment() {
	bool own = pond_r > 0.0;
	vec2 p = own ? lpos.xz : wpos.xz;
	float edge = own ? length(lpos.xz) / pond_r : UV.x; // 0 centre .. 1 shore
	float t = own ? TIME : time_s;
	float w1 = vn(p * 0.35 + vec2(t * 0.15, t * 0.1));
	float w2 = vn(p * 0.9 - vec2(t * 0.22, -t * 0.12));
	vec3 nrm = normalize(vec3((w1 - 0.5) * 0.5 + (w2 - 0.5) * 0.3, 1.0, (w2 - 0.5) * 0.5));
	vec3 dirty = sludge * (0.8 + 0.35 * vn(p * 0.08)) ;
	float crust = smoothstep(0.7, 0.95, edge + (vn(p * 0.5) - 0.5) * 0.25) + smoothstep(0.72, 0.8, vn(p * 0.21 + 3.0)) * 0.6;
	float wet = 1.0 - clamp(crust, 0.0, 1.0);
	if (own && clean < 0.99) {
		// Seen from Lumi's height a dead pool is dried mud, not a smooth brown sheet: cracked plates that turn
		// pale along a ragged shore, and wet only in the lowest places.
		vec3 mud = mix(texture(tex_mud, p * 0.21).rgb, texture(tex_mud, p * 0.057 + 0.37).rgb, 0.35);
		float lum = dot(mud, vec3(0.33));
		lum = OUTPUT_IS_SRGB ? lum : pow(lum, 1.0 / 2.2);
		float fine = (vn(p * 1.3) - 0.5) * 0.16 + (vn(p * 3.1 + 7.0) - 0.5) * 0.09 + (lum - 0.45) * 0.5;
		crust = smoothstep(0.62, 0.98, edge + (vn(p * 0.5) - 0.5) * 0.3 + fine);
		wet = (1.0 - crust) * smoothstep(0.52, 0.66, vn(p * 0.26 + 3.0) - fine);
		dirty = mix(sludge * 1.7, salt * 0.9, crust) * clamp(0.35 + lum * 1.35, 0.3, 1.3);
		dirty = mix(dirty, sludge * 0.75, wet);
	} else {
		dirty = mix(dirty, salt, (1.0 - wet) * 0.85);
	}
	vec3 clear = mix(oasis_deep, oasis_shallow, smoothstep(0.45, 1.0, edge));
	float c = smoothstep(0.0, 1.0, clean);
	ALBEDO = mix(dirty, clear, c);
	ROUGHNESS = mix(mix(0.9, 0.35, wet), 0.03, c);
	METALLIC = 0.0;
	SPECULAR = mix(0.4, 0.7, c);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(mix(vec3(0.0, 1.0, 0.0), nrm, mix(0.3, 1.0, c)), 0.0)).xyz);
}
