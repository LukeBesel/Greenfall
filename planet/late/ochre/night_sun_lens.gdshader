shader_type spatial;
// [late] The great lens: ribbed glass drawn solid, with its inside worked out for each point. The look
// ray bends at the prism it meets; how near it then passes to the middle says how much of the stored
// light it carries. So the bright heart breaks into bands that slide as Lumi walks round it.
render_mode cull_back;
uniform float night = 0.0;
uniform vec3 heart : source_color = vec3(1.0, 0.82, 0.5);
uniform vec3 amber : source_color = vec3(1.0, 0.5, 0.15);
uniform vec3 size = vec3(5.5, 4.4, 5.5);
varying vec3 op;
varying vec3 cam;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 rd = normalize(op - cam);
	vec3 n = normalize(on);
	vec3 r2 = refract(rd, n, 0.72);
	vec3 q = op / size;
	vec3 d = normalize(r2 / size);
	float t = max(dot(-q, d), 0.0);
	float miss = length(q + d * t);
	float core = exp(-miss * miss * 7.0);
	float body = 1.0 - smoothstep(0.1, 1.0, miss);
	float f = pow(1.0 - clamp(dot(n, -rd), 0.0, 1.0), 3.0);
	// By day the glass is pale and shows the land upside down, as a lens does: ground above, sky below.
	vec3 through = mix(vec3(0.5, 0.22, 0.07), vec3(0.95, 0.56, 0.22), smoothstep(-0.6, -0.05, -q.y + r2.y * 0.3));
	through = mix(through, vec3(0.34, 0.56, 0.84), smoothstep(0.0, 0.62, -q.y * 0.9 - r2.y * 0.35));
	vec3 rf = reflect(rd, n);
	vec3 sky = mix(vec3(0.85, 0.66, 0.46), vec3(0.32, 0.52, 0.82), smoothstep(-0.05, 0.6, rf.y));
	vec3 day = mix(through * 0.62, amber * 0.72, 0.25 + 0.4 * body * body) + heart * core * 0.62;
	day = mix(day, sky, 0.05 + 0.45 * f);
	vec3 dark = amber * (0.34 + 0.6 * body) + heart * core * 1.15;
	ALBEDO = mix(vec3(0.12, 0.09, 0.06), vec3(0.4), f * 0.4);
	ROUGHNESS = 0.06;
	SPECULAR = 0.9;
	EMISSION = mix(day, dark * (1.0 - 0.35 * f), night);
}
