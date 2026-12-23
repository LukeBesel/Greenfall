shader_type spatial;
// [art4] The start pad: a wet concrete quay painted in code (art/models/outpost/build_pad_maps.py).
// One picture of the whole 21 m pad (colour, normal, occlusion/roughness/metal) plus a small
// tiling micro tile that only shows up close (it fades out with distance, so wides do not shimmer).
// Wet patches are baked into roughness. Filter the aggregate before lighting so the
// low sun reflects as a continuous band across a slab at normal player distance.
render_mode diffuse_burley, specular_schlick_ggx;
#define WET_ASPHALT  // muted, as in the streets: the bare blue of the sky read as spilled paint
#include "res://art/shaders/street_sky.gdshaderinc"

uniform sampler2D alb_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D salvage_contact : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D life_tex : filter_nearest;
uniform float life_on = 0.0;
uniform float detail_scale = 0.85;      // repeats per metre
uniform float detail_normal = 0.021;
uniform float detail_fade = 8.0;       // metres at which the micro tile is gone
uniform float normal_strength = 0.115;
uniform float brightness = 1.0;
uniform float spec = 0.36;
uniform bool patched_apron = false;
// Which base this is (0 = as painted). The far bases share one picture: with it each has its own
// dry and wet slabs, so they do not all show the same puddle in the same place.
instance uniform float lot = 0.0;

varying vec3 opos;
varying vec3 onrm;
varying float v_repair;

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	// The full landing pad belongs to the central TownLife block.
	v_repair = life_on > 0.5 ? textureLod(life_tex, vec2(8.5) / 16.0, 0.0).a : 0.0;
}

float pad_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float pad_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(pad_hash(i), pad_hash(i + vec2(1.0, 0.0)), f.x),
			mix(pad_hash(i + vec2(0.0, 1.0)), pad_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float pixel_m = max(length(dFdx(opos)), length(dFdy(opos)));
	vec3 a = texture(alb_tex, UV, 0.6 * smoothstep(0.004, 0.025, pixel_m)).rgb;
	vec3 orm = texture(orm_tex, UV, 0.45).rgb;
	// The artist map contains centimetre-sized gravel in both roughness and
	// slope. A wet slab reflects light over a wider area. Use a minimum
	// physical filter size, even when a high-resolution screen resolves a
	// single texel. Preserve occlusion, drain edges and exposed metal.
	float slab_lod = max(2.85, log2(max(1.0, pixel_m * float(textureSize(orm_tex, 0).x) / 21.0)));
	float bed = textureLod(orm_tex, UV, slab_lod + v_repair).g;
	float stone = smoothstep(0.65, 0.98, orm.r) * (1.0 - orm.b);
	orm.g = mix(orm.g, bed, 0.87 * stone);
	if (lot > 0.5) {
		vec2 at = opos.xz + lot * vec2(37.3, 19.1);
		float low = pad_noise(at * 0.21) * 0.65 + pad_noise(at * 0.83) * 0.35;
		float slab_top = (1.0 - orm.b) * (1.0 - smoothstep(9.0, 9.3, max(abs(opos.x), abs(opos.z))));
		orm.g = mix(orm.g, max(orm.g, 0.66), slab_top * (1.0 - smoothstep(0.46, 0.60, low)));  // dried up here
		orm.g = mix(orm.g, 0.09, slab_top * smoothstep(0.715, 0.745, low + 0.05 * (pad_noise(at * 3.1) - 0.5)));  // stands here
		a *= mix(1.0, mix(0.84, 1.14, pad_noise(at * 0.13 + 7.0)), slab_top);
		// The one bright rusted plate is not at every base. Rust
		// has over twice as much red as green; the yellow safety paint has not.
		vec3 lin = OUTPUT_IS_SRGB ? a * a : a;
		float oxide = smoothstep(1.65, 2.1, lin.r / (lin.g + 0.002));
		float rust = oxide * step(0.4, fract(lot * 0.37));
		a = mix(a, vec3(dot(a, vec3(0.4, 0.4, 0.2))) * vec3(1.05, 1.0, 0.94), rust);
	}
	vec3 n = textureLod(nrm_tex, UV, max(2.15, slab_lod - 0.48)).xyz;
	float upright = 1.0 - smoothstep(0.35, 0.7, abs(onrm.y));
	vec2 duv = mix(opos.xz, vec2(opos.x + opos.z, opos.y * 1.7), upright) * detail_scale;
	vec4 d = texture(detail_tex, duv);
	float close = (1.0 - smoothstep(0.005, 0.023, pixel_m)) * (1.0 - smoothstep(detail_fade * 0.3, detail_fade, length(VERTEX)));
	float water = (1.0 - smoothstep(0.15, 0.57, orm.g)) * (1.0 - v_repair);
	float k = close * (1.0 - water);
	a *= mix(1.0, 0.96 + 0.08 * d.a, k);
	a *= mix(1.0, 0.72, upright * (1.0 - smoothstep(-0.25, 0.1, opos.y)));  // the quay face darkens toward the ground
	// The start yard's asphalt has pale 3 cm gravel baked into its colour.
	// Reuse the second detail sample for a 6 cm average. Limit bright
	// chips against that bed while retaining pores and hairline cracks.
	float apron = 0.0;
	if (patched_apron) {
		vec3 under = textureLod(alb_tex, UV, slab_lod - 0.15).rgb;
		apron = 1.0 - smoothstep(9.24, 9.42, max(abs(opos.x), abs(opos.z)));
		float paint = smoothstep(0.055, 0.155, max(a.r, a.g) - a.b);
		float tar = apron * (1.0 - paint) * (1.0 - upright) * stone;
		vec3 settled = min(mix(a, under, 0.52), under * 1.038);
		a = mix(a, settled * vec3(1.20, 1.14, 1.08), 0.92 * tar);
	} else {
		a *= 0.97 + 0.06 * texture(detail_tex, duv * 0.19 + vec2(0.37, 0.11)).a;
	}
	// Resurface the slab tops when the last street cell is swept. The
	// cracks are baked into albedo and AO. Protect the full 3.3 m joints
	// and the recessed tie-downs at quarter points in build_pad_maps.py.
	float coat = 0.0;
	float inlay = 0.0;
	if (v_repair > 0.0) {
		vec2 inset = abs(mod(opos.xz, 3.3) - 1.65);
		float panel = 1.0 - smoothstep(1.60, 1.63, max(inset.x, inset.y));
		float cup = 1.0 - smoothstep(0.055, 0.09, length(inset - 0.825));
		panel *= 1.0 - cup * (1.0 - smoothstep(0.56, 0.91, orm.r));
		panel *= 1.0 - smoothstep(9.28, 9.42, max(abs(opos.x), abs(opos.z)));
		// Leave the white bay paint, yellow safety bands, iron and drains.
		float mark = smoothstep(0.055, 0.14, max(a.r, a.g) - a.b);
		mark = max(mark, smoothstep(0.35, 0.49, OUTPUT_IS_SRGB ? a.b : sqrt(a.b)));
		coat = v_repair * panel * (1.0 - upright) * (1.0 - mark) * (1.0 - smoothstep(0.03, 0.25, orm.b));
		// A yard that is looked after, not a sheet of grey: every slab was cast on its own day, the
		// traffic has polished some paler, and there is an old dry stain here and there.
		vec2 cast_at = floor(opos.xz / 3.3) + lot * 7.0;
		float batch = pad_hash(cast_at + 11.3);
		float cloud = pad_noise(opos.xz * 0.55 + lot * 13.7) * 0.6 + pad_noise(opos.xz * 1.9 + 5.1) * 0.4;
		vec3 cast_tone = mix(vec3(0.80, 0.83, 0.87), vec3(1.19, 1.13, 1.02), batch) * mix(0.88, 1.12, cloud);
		vec2 stain_at = fract(opos.xz / 3.3) * 3.3 - vec2(0.9 + 1.5 * pad_hash(cast_at + 3.1), 0.9 + 1.5 * pad_hash(cast_at + 8.7));
		float stain_r = length(stain_at) + 0.34 * (pad_noise(opos.xz * 3.7) - 0.5);
		float stain = step(0.74, pad_hash(cast_at + 29.0)) * (1.0 - smoothstep(0.30, 0.52, stain_r));
		stain *= 0.55 + 0.45 * smoothstep(0.16, 0.42, stain_r);  // darkest at its old edge
		cast_tone *= mix(vec3(1.0), vec3(0.74, 0.70, 0.64), stain);
		if (OUTPUT_IS_SRGB) {
			cast_tone = sqrt(cast_tone);
		}
		vec3 cement = OUTPUT_IS_SRGB ? vec3(0.307, 0.306, 0.299) : vec3(0.077, 0.076, 0.073);
		float fill = 1.0 - smoothstep(0.52, 0.98, orm.r);
		a = mix(a, cement * cast_tone * (1.0 - 0.29 * water), (0.8 + 0.18 * fill) * coat);
		orm.r = mix(orm.r, 1.0, coat);
		orm.g = mix(orm.g, 0.57, coat);
		// Moss keeps to the joints, in runs, and creeps a hand's width onto the slabs beside them.
		float seam_d = 1.65 - max(inset.x, inset.y);
		float run = smoothstep(0.50, 0.68, pad_noise(opos.xz * 0.62 + lot * 5.3 + 40.0));
		float tuft = pad_noise(opos.xz * 17.0) * 0.6 + pad_noise(opos.xz * 41.0) * 0.4;
		float moss = run * smoothstep(0.30, 0.55, tuft + 0.42 - seam_d * 5.2) * v_repair * (1.0 - upright);
		moss *= 1.0 - smoothstep(9.28, 9.42, max(abs(opos.x), abs(opos.z)));
		vec3 green = mix(vec3(0.020, 0.027, 0.013), vec3(0.050, 0.060, 0.028), tuft);
		a = mix(a, OUTPUT_IS_SRGB ? sqrt(green) : green, 0.80 * moss);
		orm.g = mix(orm.g, 0.95, moss);
		orm.r = mix(orm.r, 0.9, moss);
		// Refinish the three bolted panels from build_pad_maps.py. Their
		// oxidised pixels have almost zero metallic, just like the apron.
		// The far bases have the same three panels in the same places.
		if (patched_apron || lot > 0.5) {
			vec2 m = (UV - 0.5) * 21.0;
			vec2 p = abs(m - vec2(2.3, 2.7)) - vec2(0.85, 0.575);
			vec2 q = abs(m - vec2(-3.3, -8.0)) - vec2(0.625);
			vec2 r = abs(m - vec2(6.9, -2.6)) - vec2(0.55, 0.75);
			float edge = min(max(p.x, p.y), min(max(q.x, q.y), max(r.x, r.y)));
			float steel = v_repair * (1.0 - upright) * (1.0 - smoothstep(-0.015, 0.025, edge));
			// A clean gasket covers the rust bleed baked around the plate.
			float footprint = clamp(pixel_m, 0.008, 0.05);
			float surround = v_repair * (1.0 - upright) * (1.0 - smoothstep(0.15, 0.24, edge));
			float rim = 1.0 - smoothstep(0.005, 0.012 + footprint, abs(edge));
			a = mix(a, cement, surround * panel);
			orm.r = mix(orm.r, 1.0, surround * panel);
			vec3 zinc = OUTPUT_IS_SRGB ? vec3(0.34, 0.38, 0.41) : vec3(0.095, 0.119, 0.140);
			vec2 nearest = max(p.x, p.y) < max(q.x, q.y) ? p : q;
			nearest = max(nearest.x, nearest.y) < max(r.x, r.y) ? nearest : r;
			float bolt = 1.0 - smoothstep(0.027, 0.032 + footprint, length(nearest + 0.09));
			a = mix(a, zinc * (1.0 + 0.42 * bolt), steel);
			a *= 1.0 - 0.58 * rim * surround;
			inlay = steel * (1.0 - smoothstep(0.005, 0.01 + footprint, abs(edge + 0.056)));
			inlay *= smoothstep(0.16, 0.24, -min(nearest.x, nearest.y)) * (1.0 - smoothstep(0.025, 0.05, pixel_m));
			n.xy = mix(n.xy, vec2(0.5), surround);
			orm.gb = mix(orm.gb, vec2(0.43, 0.65), steel);
		}
	}
	float resolved = mix(0.40, 1.0, 1.0 - smoothstep(0.006, 0.040, pixel_m));
	n.xy = (n.xy - 0.5) * normal_strength * resolved * (1.0 - 0.98 * water)
	     + (d.xy - 0.5) * detail_normal * k + 0.5;
	vec2 variance = fwidth(n.xy);
	// The low sun spreads across damp aggregate. Widen its lobe so the
	// reflection keeps the slab joints and paint visible in the highlight.
	float grazing = pavement_horizon.a * pavement_sun.w;
	float rough_min = mix(0.52, 0.36 + 0.115 * grazing, water) + min(0.12, 1.6 * length(variance));
	// Tinted cement binder. Keep exposed metal and safety markings neutral.
	float binder = 1.0 - smoothstep(0.07, 0.27, max(a.r, a.g) - a.b);
	// The baked ORM stores a flat pool at .04, damp stone near .23 and
	// rough binder over .6. Keep the marks, grates and vertical faces dry.
	float pool = 1.0 - smoothstep(0.10, 0.235, orm.g);
	float concrete = binder * (1.0 - orm.b) * (1.0 - upright) * orm.r;
	float film = (0.61 * pool + 0.15 * water) * concrete;
	// Rain seeps along recessed joints, softening their dark silhouette.
	float joint = apron * (1.0 - smoothstep(0.024, 0.074, opos.y));
	film += 0.14 * joint * (0.5 + 0.5 * water);
	film += apron * 0.085 * water * (1.0 - pool) * concrete;
	film *= 1.0 - v_repair;
	// The short occlusion at the feet of the salvage suppresses the
	// reflected sky even on settings without screen-space occlusion.
	float contact = texture(salvage_contact, opos.xz / 21.0 + 0.5).r;
	contact *= (1.0 - upright) * (1.0 - smoothstep(36.0, 49.0, length(VERTEX)));
	ALBEDO = a * brightness * mix(vec3(1.0),vec3(0.89, 0.945, 0.98),binder * (1.0 - orm.b));
	ALBEDO *= 1.0 - 0.36 * contact;
	EMISSION = street_reflection(VIEW, NORMAL, INV_VIEW_MATRIX, film * (1.0 - contact));
	EMISSION += vec3(0.03, 0.65, 0.86) * inlay;
	ROUGHNESS = clamp(orm.g + (d.b - 0.5) * 0.06 * k, rough_min, 1.0);
	METALLIC = orm.b;
	SPECULAR = mix(spec * 0.76, 0.185 - 0.045 * grazing, water) * (1.0 - 0.8 * contact);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 1.0 - 0.58 * coat;
	AO = orm.r * (1.0 - 0.44 * contact);
	AO_LIGHT_AFFECT = 0.25;
}
