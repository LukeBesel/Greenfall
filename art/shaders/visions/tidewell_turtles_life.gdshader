shader_type spatial;
// A sea turtle, new or very old, moved here by which part a point belongs to.
//   UV = the part's joint (x, z)   UV2.x = 0 body, 1 2 front flippers, 3 4 back ones, 5 head
//   COLOR.r how pale, COLOR.g 0 shell, 0.5 skin, 1 eye, COLOR.b occlusion
//   INSTANCE_CUSTOM = step or stroke (radians), how far it reaches 0..1, 0 walks .. 1 swims, head turned (radians)
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform vec3 shell : source_color = vec3(0.27, 0.27, 0.27);
uniform vec3 seam : source_color = vec3(0.42, 0.4, 0.35);
uniform vec3 skin : source_color = vec3(0.3, 0.32, 0.34);
uniform vec3 pale : source_color = vec3(0.86, 0.83, 0.74);
uniform vec3 rim : source_color = vec3(0.62, 0.74, 0.9);
uniform float moon = 1.0;
varying vec3 op;
varying float up;

vec3 yaw(vec3 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(c * p.x + s * p.z, p.y, -s * p.x + c * p.z);
}

void vertex() {
	op = VERTEX;
	float ph = INSTANCE_CUSTOM.x;
	float far = INSTANCE_CUSTOM.y;
	float swim = INSTANCE_CUSTOM.z;
	float part = floor(UV2.x + 0.5);
	vec3 joint = vec3(UV.x, 0.0, UV.y);
	if (part > 4.5) {
		VERTEX = yaw(VERTEX - joint, INSTANCE_CUSTOM.w) + joint;
		NORMAL = yaw(NORMAL, INSTANCE_CUSTOM.w);
	} else if (part > 0.5) {
		float sd = joint.x < 0.0 ? -1.0 : 1.0;
		bool front = part < 2.5;
		// On sand one front flipper goes with the back one across from it; in water both beat as one.
		float own = (sd > 0.0 ? 0.0 : 3.14159) * (1.0 - swim) + (front ? 0.0 : 3.14159 * (1.0 - swim) + swim);
		float reach_ = far * (front ? 0.62 : 0.42);
		float a = sin(ph + own) * reach_ * sd * mix(1.0, 0.35, swim);
		vec3 q = yaw(VERTEX - joint, a);
		float out_ = abs(VERTEX.x - joint.x);
		q.y += out_ * far * (mix(max(cos(ph + own), 0.0) * 0.32, cos(ph + own) * 0.62, swim)) * (front ? 1.0 : 0.4);
		VERTEX = q + joint;
		NORMAL = yaw(NORMAL, a);
	}
	// The body rocks from flipper to flipper.
	float lean = 0.07 * sin(ph) * far * (1.0 - swim);
	VERTEX.y += VERTEX.x * lean;
	VERTEX = yaw(VERTEX, lean * 0.8);
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	vec3 n = dot(NORMAL, NORMAL) > 0.0001 ? normalize(NORMAL) : VIEW;
	NORMAL = dot(n, VIEW) < -0.2 ? -n : n;
	vec3 c = skin;
	if (COLOR.g < 0.25) {
		// The plates: a row down the middle, one to each side of it.
		float x = abs(op.x) - 0.14;
		float z = op.z * 4.4 + (x > 0.0 ? 0.5 : 0.0) + max(x, 0.0) * 1.2;
		float line = min(abs(x), abs(fract(z) - 0.5) / 4.4);
		c = mix(shell * (0.8 + 0.4 * fract(sin(floor(z + 0.5) * 7.1 + sign(op.x)) * 43.7)), seam, (1.0 - smoothstep(0.008, 0.024, line)) * 0.8);
	} else if (COLOR.g > 0.75) {
		c = vec3(0.004);
	}
	ALBEDO = mix(c, pale, COLOR.r) * COLOR.b;
	ROUGHNESS = COLOR.g > 0.75 ? 0.08 : 0.42;
	SPECULAR = 0.5;
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim * r * 0.3 * clamp(up * 0.6 + 0.5, 0.0, 1.0) * (0.35 + 0.65 * moon) * step(COLOR.g, 0.75);
}
