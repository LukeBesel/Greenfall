// The same surface crosses the near mesh and the distant terrain shell.
// SphereWater.sync_sky feeds both materials from the active sky.
uniform vec3 sky_zen : source_color = vec3(0.18, 0.38, 0.75);
uniform vec3 sky_hor : source_color = vec3(0.62, 0.66, 0.66);
uniform float sky_day = 1.0;
uniform float sky_low = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_vis = 1.0;
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float moon_vis = 0.0;

const vec3 CLEAR_DEEP = vec3(0.01, 0.058, 0.07);
const vec3 CLEAR_SHALLOW = vec3(0.035, 0.165, 0.135);
const vec3 SEA_DEEP = vec3(0.008, 0.041, 0.078);
const vec3 SEA_SHALLOW = vec3(0.032, 0.145, 0.165);
const vec3 MURKY_DEEP = vec3(0.031, 0.039, 0.036);
const vec3 MURKY_SHALLOW = vec3(0.05, 0.062, 0.058);
const vec3 SCUM = vec3(0.1, 0.097, 0.073);

// direction (any 3D: its part along the ground sets the heading), wavelength m, slope
const vec3 WD[7] = vec3[](vec3(0.71, 0.12, 0.69), vec3(-0.35, 0.62, 0.70), vec3(0.88, -0.45, 0.15),
	vec3(-0.6, -0.5, 0.62), vec3(0.2, 0.93, -0.3), vec3(0.55, 0.4, -0.73), vec3(-0.82, 0.21, -0.53));
// Wavelengths 9.0, 5.7, 3.4, 2.1, 1.3, 0.83, 0.53 m: k = 2 pi / L, speed = sqrt(9.8 / k).
const float WK[7] = float[](0.698132, 1.102313, 1.847996, 2.991993, 4.833219, 7.570103, 11.855067);
const float WSP[7] = float[](3.746661, 2.981677, 2.302834, 1.809809, 1.423950, 1.137790, 0.909203);
const float WS[7] = float[](0.05, 0.05, 0.045, 0.04, 0.035, 0.028, 0.02);
// [water] Ocean swell: 24 m and 15 m, slowed to periods of about 8 and 6 s (k, k x speed).
const vec3 SWD0 = vec3(0.62, -0.2, 0.76);
const vec3 SWD1 = vec3(0.12, 0.66, -0.74);
const float SWK0 = 0.261799;
const float SWK1 = 0.418879;
const float SWW0 = 0.785398;
const float SWW1 = 1.047198;


// Fixed speed across clean and dirty cells. Changing a TIME multiplier
// while cleaning would make the waves race after a long run.
// fp is metres per pixel. The variance of the filtered waves determines
// how far the sun and sky spread in the reflection.
vec3 water_slopes(vec3 p, float t, float calm, float fine, float s, float fp, float gust, out float variance) {
	vec3 g = vec3(0.0);
	float wave_t = t * 0.74;
	variance = 0.0;
	for (int i = 0; i < 4; i++) {
		float ph = dot(p, WD[i]) * WK[i] - wave_t * WSP[i] * WK[i] + float(i) * 1.7;
		float a = WS[i] * mix(1.0, i < 3 ? 0.6 : 0.2, calm) * gust;
		a *= i < 2 ? mix(0.65, 1.0, s) : 1.0;
		float keep = 1.0 - smoothstep(0.5, 1.3, fp * WK[i]);
		g += WD[i] * a * keep * cos(ph);
		variance += 0.5 * a * a * (1.0 - keep * keep);
	}
	if (fine > 0.0) {
		for (int i = 4; i < 7; i++) {
			float ph = dot(p, WD[i]) * WK[i] - wave_t * WSP[i] * WK[i] + float(i) * 1.7;
			float a = WS[i] * mix(1.0, 0.2, calm) * fine;
			g += WD[i] * a * cos(ph);
		}
	}
	if (s > 0.01) {
		float sa = s * mix(1.0, 0.5, calm) * (1.0 - smoothstep(1.2, 3.0, fp));
		g += SWD0 * (0.075 * sa) * cos(dot(p, SWD0) * SWK0 - wave_t * SWW0);
		g += SWD1 * (0.055 * sa) * cos(dot(p, SWD1) * SWK1 - wave_t * SWW1 + 2.3);
	}
	return g;
}

// Limit the warm sky band to grazing angles. As in orbit_sky.low_sky,
// it reaches higher toward the sun. A ripple alternately catches the
// apricot band and the cooler dome, even where the disc is out of view.
vec3 water_sky(vec3 ray, vec3 up, float spread, float clear_fraction) {
	float h = clamp(dot(ray, up) + spread * 2.0, 0.0, 1.0);
	float toward = smoothstep(0.1, 0.98, dot(ray, sun_dir));
	float reach = mix(0.45, mix(0.24, 0.56, toward), sky_low);
	float horizon = mix(0.7, 0.93, sky_low) * (1.0 - smoothstep(0.0, reach, h));
	vec3 band = mix(sky_hor, sun_col, 0.25 * sky_low * toward * sun_vis);
	vec3 sky = mix(sky_zen, band, horizon);
	float grey = dot(sky, vec3(0.3, 0.5, 0.2));
	return mix(sky, vec3(grey), 0.35 * (1.0 - clear_fraction));
}

// At a low sun the eye and light vectors can cancel exactly.
float water_half_cos(vec3 normal_w, vec3 light_view_sum) {
	float len2 = dot(light_view_sum, light_view_sum);
	return clamp(dot(normal_w, light_view_sum) * inversesqrt(max(len2, 0.0001)), 0.0, 1.0);
}

// Fold unresolved wave slopes into the width of the reflection. A broad
// shoulder carries the light between ripples without white pinpoints.
vec3 water_highlights(vec3 normal_w, vec3 view_w, float c, float variance) {
	float nh = water_half_cos(normal_w, sun_dir + view_w);
	float power = mix(130.0, 420.0, c);
	float filtered = power / (1.0 + variance * power);
	float sun = pow(nh, filtered) * mix(0.09, 0.82, c * c) * (filtered / power);
	sun += pow(nh, 46.0) * mix(0.035, 0.14, c);
	vec3 light_path = sun_col * sun * sun_vis;
	if (moon_vis > 0.001) {
		float nm = water_half_cos(normal_w, moon_dir + view_w);
		float moon = pow(nm, mix(80.0, 180.0, c)) * mix(0.14, 0.44, c) + pow(nm, 24.0) * 0.04;
		light_path += vec3(0.62, 0.72, 1.0) * moon * moon_vis;
	}
	return light_path;
}
