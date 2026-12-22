// The sky of a vision: three-colour gradient, soft clouds, and Verdance's two suns. The dome
// draws it and the river mirrors it, so both always agree.
uniform vec3 sky_top : source_color = vec3(0.2, 0.35, 0.6);
uniform vec3 sky_mid : source_color = vec3(0.6, 0.6, 0.6);
uniform vec3 sky_low : source_color = vec3(0.9, 0.6, 0.4);
uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);
uniform vec3 sun2_dir = vec3(0.2, 0.15, -1.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.85, 0.6);
uniform vec3 sun2_col : source_color = vec3(1.0, 0.55, 0.3);
uniform float sun_power = 6.0;
uniform float sun_size = 0.03;
uniform float cloud = 0.5;
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.8, 0.65);
uniform vec3 cloud_dark : source_color = vec3(0.45, 0.42, 0.5);

vec3 vsky(vec3 d, float t, float discs) {
	float h = max(d.y, 0.0);
	vec3 c = mix(sky_low, sky_mid, smoothstep(0.0, 0.16, h));
	c = mix(c, sky_top, smoothstep(0.1, 0.7, h));
	float a = max(dot(d, normalize(sun_dir)), 0.0);
	float b = max(dot(d, normalize(sun2_dir)), 0.0);
	c += sun_col * (pow(a, 6.0) * 0.16 + pow(a, 60.0) * 0.4);
	c += sun2_col * (pow(b, 40.0) * 0.16);
	vec2 q = d.xz / (h + 0.12);
	float n = vfbm(q * vec2(0.55, 1.3) + vec2(t * 0.012, 0.0));
	float n2 = vfbm(q * vec2(0.55, 1.3) + vec2(t * 0.012, 0.0) + normalize(sun_dir).xz * 0.22);
	float m = smoothstep(0.62 - cloud * 0.25, 0.86 - cloud * 0.12, n) * smoothstep(0.015, 0.12, h) * clamp(cloud * 1.6, 0.0, 1.0);
	vec3 cl = mix(cloud_dark, cloud_lit, clamp(0.45 + (n - n2) * 4.0 + pow(a, 5.0) * 0.6, 0.0, 1.0));
	float veil = 1.0 - m * 0.9;
	c = mix(c, cl, m * 0.8);
	c += discs * veil * sun_power * (sun_col * smoothstep(cos(sun_size), cos(sun_size * 0.86), a)
		+ sun2_col * 0.6 * smoothstep(cos(sun_size * 0.5), cos(sun_size * 0.42), b));
	return c;
}
