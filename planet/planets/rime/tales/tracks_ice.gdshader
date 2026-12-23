shader_type spatial;
// [rime-tracks] A print that stands up out of the snow: trodden snow turned to ice (tracks_props.gd). The
// pedestal and the bars are real; nail holes and the heel's crescent are cut into the flat top here, looked
// up along the view ray, so that they have walls and a floor.
//   COLOR  r the drifted foot, g how far it rises with a lift, b shade, a 1 = the flat top
//   UV     where on the sole, metres (toe +y); UV2.x = -1 on a left sole
//   INSTANCE_CUSTOM  x glow, y how heavy, z lift (metres), w the lee side's direction, turns
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

uniform int sole = 0;             // 1 nails, 2 crescent, else plain
uniform float heavy = 0.4;        // for what is not one of a line
uniform bool lined = true;        // one of a MultiMesh
uniform vec3 light_ice : source_color = vec3(0.5, 0.74, 0.86);
uniform vec3 heavy_ice : source_color = vec3(0.25, 0.5, 0.69);
uniform vec3 deep : source_color = vec3(0.05, 0.17, 0.31);
uniform vec3 snow : source_color = vec3(0.64, 0.69, 0.75);
uniform float inner = 0.34;       // the ice's own faint light at night

varying vec3 op;
varying vec3 eye;
varying float glow;
varying float weight;
varying float seed;

const vec2 NAILS[9] = {vec2(0.055, 0.225), vec2(-0.05, 0.215), vec2(0.0, 0.135), vec2(0.082, 0.115), vec2(-0.084, 0.105),
	vec2(0.042, 0.035), vec2(-0.045, 0.03), vec2(0.0, -0.165), vec2(0.0, -0.25)};

// How deep the sole is cut there, 0..1.
float cut(vec2 p) {
	if (sole == 1) {
		float d = 1.0;
		for (int k = 0; k < 9; k++) {
			d = min(d, length(p - NAILS[k]));
		}
		return 1.0 - smoothstep(0.021, 0.029, d);
	}
	if (sole == 2) {
		vec2 q = p - vec2(0.0, -0.2);
		float d = max(length(q) - 0.079, 0.066 - length(q - vec2(0.0, 0.062)));
		return 1.0 - smoothstep(-0.006, 0.006, d);
	}
	return 0.0;
}

void vertex() {
	vec4 c = lined ? INSTANCE_CUSTOM : vec4(0.0, heavy, 0.0, 0.0);
	glow = c.x;
	weight = c.y;
	seed = lined ? h11(float(INSTANCE_ID) + 3.7) : 0.5;
	VERTEX.y += c.z * COLOR.g / max(length(MODEL_MATRIX[1].xyz), 0.01);
	if (lined && COLOR.r > 0.5) {
		// Drift snow lies longer behind the print than before it.
		vec2 lee = vec2(cos(c.w), sin(c.w));
		VERTEX.xz += lee * (0.03 + 0.15 * smoothstep(-0.1, 0.9, dot(normalize(NORMAL.xz + 0.0001), lee)));
	}
	op = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize(eye - op);
	vec2 p = UV;
	float px = length(fwidth(UV));
	float sunk = 0.0;
	float wall = 0.0;
	vec2 slope = vec2(0.0);
	if (COLOR.a > 0.5 && sole > 0) {
		const float DEEP = 0.055;
		vec2 along = -v.xz / max(v.y, 0.25) * DEEP;
		along.x *= UV2.x;
		float t = 0.0;
		for (int k = 0; k < 7; k++) {
			if (cut(p + along * t) <= t) {
				break;
			}
			t += 1.0 / 7.0;
		}
		p += along * t;
		sunk = min(t, 1.0) * step(0.02, t);
		wall = sunk * (1.0 - step(0.98, cut(p)));
		float e = 0.006;
		slope = vec2(cut(UV + vec2(e, 0.0)) - cut(UV - vec2(e, 0.0)), cut(UV + vec2(0.0, e)) - cut(UV - vec2(0.0, e)));
		slope.x *= UV2.x;
	}
	float cloud = vnoise(op.xz * 9.0 + seed * 40.0);
	float grit = vnoise(op.xz * 60.0 + op.y * 80.0 + seed * 9.0);
	float layers = vnoise(vec2(op.y * 90.0 + cloud * 2.0, seed * 30.0));
	vec3 body = mix(light_ice, heavy_ice, clamp(weight + (cloud - 0.5) * 0.35, 0.0, 1.0));
	vec3 col = body * (0.86 + 0.24 * grit);
	float top = COLOR.a;
	col = mix(body * 0.55 + deep * 0.35, col, top);        // the sides: older, bluer
	col *= mix(0.85 + 0.3 * layers, 1.0, top);
	col = mix(col, deep, sunk * mix(0.94, 0.8, wall));
	col *= COLOR.b;
	float foot = smoothstep(0.25, 0.95, COLOR.r + (cloud - 0.5) * 0.4);
	col = mix(col, snow * (0.82 + 0.2 * grit), foot);
	ALBEDO = col;
	vec3 n = NORMAL;
	vec3 bump = vec3(slope.x * 0.8 + (cloud - 0.5) * 0.2, 0.0, slope.y * 0.8 + (grit - 0.5) * 0.16) * (1.0 - foot);
	NORMAL = normalize(n + mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * bump));
	ROUGHNESS = mix(0.34 + 0.25 * grit, 0.9, foot);
	SPECULAR = mix(0.45, 0.15, foot);
	float ice = 1.0 - foot;
	vec3 e = body * inner * ice * COLOR.b * mix(0.2, 1.0, top) * (1.0 - 0.95 * sunk);
	// The hint: light from inside, strongest low in the sides and in what is cut.
	e += vec3(0.42, 0.82, 1.0) * glow * (OUTPUT_IS_SRGB ? 1.0 : 0.42) * (ice * mix(0.42, 0.2, top) * (0.7 + 0.6 * cloud) * (0.4 + 0.6 * COLOR.b) + 0.1 * foot) * (1.0 - 0.9 * sunk);
	EMISSION = e;
}
