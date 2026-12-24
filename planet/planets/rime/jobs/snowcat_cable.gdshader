shader_type spatial;
// The warming cable at Snowcat Depot: a tube along z from 0 to 1 that hangs from its start to `to`.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 to = vec3(0.0, 0.0, 1.0);
uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform float sag = 0.5;

void vertex() {
	float t = VERTEX.z;
	vec3 way = to - up * sag * 4.0 * (1.0 - 2.0 * t);
	vec3 z = normalize(way);
	vec3 x = normalize(cross(up + vec3(0.001, 0.0, 0.0), z));
	vec3 y = cross(z, x);
	NORMAL = x * NORMAL.x + y * NORMAL.y;
	VERTEX = to * t - up * sag * 4.0 * t * (1.0 - t) + x * VERTEX.x + y * VERTEX.y;
}

void fragment() {
	ALBEDO = vec3(0.5, 0.13, 0.04);
	ROUGHNESS = 0.7;
}
