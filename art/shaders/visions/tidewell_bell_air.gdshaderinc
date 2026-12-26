// The morning fog of "The bell in the fog", the same for the dome round the set and for the water that
// mirrors it. At the horizon it has the very colour of the set's own fog, so what is far away melts into it.
// story/visions/tidewell_bell.gd sets it every frame. vision_noise.gdshaderinc comes first.
uniform float now = 0.0;
uniform float thin = 0.0;                                   // 0 thick fog .. 1 nearly gone
uniform vec3 haze : source_color = vec3(0.66, 0.71, 0.72);  // the fog's own colour
uniform vec3 top : source_color = vec3(0.8, 0.84, 0.85);    // straight up
uniform vec3 gold : source_color = vec3(1.0, 0.82, 0.55);
uniform vec3 sun_at = vec3(-0.33, 0.18, -1.0);

vec3 air(vec3 d) {
	float el = abs(d.y);
	vec3 u = vec3(d.x, el, d.z);
	vec3 c = mix(haze, top, smoothstep(0.03, 0.75, el));
	float a = max(dot(u, normalize(sun_at)), 0.0);
	float over = smoothstep(0.03, 0.16, el);
	c += gold * (pow(a, 6.0) * 0.2 + pow(a, 60.0) * 0.4 + pow(a, 900.0) * 1.2) * over * (0.12 + 0.88 * thin);
	// Slow banks of it, only just to be seen.
	float n = vfbm(vec2(atan(d.x, -d.z) * 2.4 + now * 0.012, el * 5.0 - now * 0.006));
	return c * (1.0 + (n - 0.5) * 0.16 * over);
}
