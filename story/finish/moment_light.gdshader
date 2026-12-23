shader_type spatial;
// [moments] The lamps of a woken base seen from orbit (story/finish/moment_flight.gd): a small warm
// point with a soft halo, bright on the night side and nearly gone by day.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 sun_dir = vec3(-0.6, 0.35, 0.72);
uniform vec3 lamp = vec3(1.0, 0.72, 0.38);
uniform float power = 1.0;
varying float dark;

void vertex() {
	vec3 n = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	dark = 1.0 - 0.94 * smoothstep(-0.12, 0.3, dot(n, normalize(sun_dir)));
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float halo = pow(clamp(1.0 - r, 0.0, 1.0), 3.0) * 0.42;
	float core = smoothstep(0.2, 0.06, r);
	ALBEDO = mix(lamp, vec3(1.0, 0.93, 0.8), core) * (halo + core) * dark * power * COLOR.r;
}
