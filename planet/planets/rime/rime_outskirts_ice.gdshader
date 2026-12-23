shader_type spatial;
// [rime outskirts] rime_prop_ice.gdshader for MultiMesh batches on the globe (rime_outskirts.gd):
// the same look, with the pattern and snow line in each instance's frame.
// [planet-rime] Solid glassy ice for props (frozen geysers, spires, arches, pressure-ridge slabs,
// the ice that grips the derricks). Opaque (no sorting): deep blue facing the camera, milky white
// at grazing angles and on top, site-space fractures and layers of compacted snow.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 ice_col : source_color = vec3(0.42, 0.66, 0.84);
uniform vec3 ice_deep : source_color = vec3(0.07, 0.24, 0.46);
uniform vec3 frost : source_color = vec3(0.9, 0.95, 1.0);
uniform float snow_top = 0.6;
uniform float rough_add = 0.0;     // frosted surfaces (round shapes glint less)
uniform float glow = 0.0;          // faint inner light (night crevasse blue / restored warmth)
uniform vec3 glow_col : source_color = vec3(0.3, 0.7, 1.0);

uniform float tone = 0.0;          // 0..1: paler and greyer, as the bases' ice reads in daylight
uniform float flat_cracks = 0.0;   // 1: a sheet seen from above (a pond): more and longer cracks
uniform bool site_local = false;
uniform mat4 site_from_world;
varying vec3 wpos;
varying vec3 wnrm;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	// Batched (MultiMesh) ice on the round moon: "up" is each instance's own Y, so the pattern
	// and the snow on top are taken in the instance's frame (metres), not in world space.
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	wpos = VERTEX * sc + fract(MODEL_MATRIX[3].xyz * 0.137) * 40.0;
	wnrm = normalize(NORMAL / sc);
}

void fragment() {
	vec3 n = normalize(wnrm);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float a = vn3(wpos * 0.35);
	float b = vn3(wpos * 1.3 + 7.0);
	// Narrow, interrupted seams. Fade lines too fine to resolve at range.
	float grain = vn3(wpos * vec3(6.0, 18.0, 6.0));
	float shear = dot(wpos, vec3(0.53, -0.19, 0.21)) + abs(b - 0.45) * 0.24;
	float fault = fract(shear + grain * 0.028) - 0.5;
	float width = max(0.008, fwidth(shear));
	float crack = (1.0 - smoothstep(0.0, width, abs(fault))) * (0.008 / width) * smoothstep(0.23, 0.62, b);
	if (flat_cracks > 0.0) {
		// A second set of seams across the first, and both a little wider: a sheet's crazing.
		float shear2 = dot(wpos, vec3(-0.17, 0.11, 0.41)) + abs(a - 0.5) * 0.5;
		float w2 = max(0.012, fwidth(shear2));
		float c2 = (1.0 - smoothstep(0.0, w2, abs(fract(shear2 + grain * 0.03) - 0.5))) * (0.012 / w2) * smoothstep(0.3, 0.6, a);
		crack = min(1.0, crack * 1.6 + c2) * flat_cracks;
		fres *= 0.4;
	}
	vec3 col = mix(ice_deep, ice_col, 0.21 + 0.46 * a + 0.14 * b);
	col = mix(col, frost, min(1.0, fres * 0.53 + crack * 0.26));
	float top = smoothstep(0.49, 0.93, n.y + (b - 0.5) * 0.51) * snow_top;
	col = mix(col, frost, top);
	if (site_local) {
		// Snow scatters light across exposed blue faces. Deep fractures
		// retain their tint under the wind-polished crust.
		float grey = dot(col, vec3(0.21, 0.72, 0.07));
		float shelter = smoothstep(-0.45, 0.65, n.y + (grain - 0.5) * 0.2);
		col = mix(vec3(grey), col, 0.54) * (0.33 + 0.26 * shelter + 0.1 * top);
	}
	if (tone > 0.0) {
		float grey2 = dot(col, vec3(0.21, 0.72, 0.07));
		col = mix(col, mix(mix(vec3(grey2), col, 0.5), frost, 0.22), tone);
	}
	ALBEDO = col * (0.74 + 0.26 * grain + 0.16 * b);
	ROUGHNESS = mix(0.19 + 0.18 * grain + rough_add + crack * 0.2, 0.78, top);
	SPECULAR = 0.5;
	// Fake light scattering through thick ice: a little of the deep colour shines back.
	EMISSION = ice_deep * 0.05 * (1.0 - fres) + glow_col * glow * (1.0 - fres) * (0.4 + 0.6 * a);
}
