shader_type spatial;
// The snowcat's two tracks (snowcat_props.gd belts()): cleats that run round the belt. UV.x is where a
// cleat sits along the belt in metres, UV.y its side (0 left, 1 right); VERTEX.z runs along the belt and
// VERTEX.y out from it.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float straight = 3.0;   // between the two end wheels
uniform float r = 0.46;
uniform float mid_y = 0.48;
uniform float roll_left = 0.0;
uniform float roll_right = 0.0;
uniform vec3 steel : source_color = vec3(0.42, 0.45, 0.48);
varying float worn;

void vertex() {
	float arc = PI * r;
	float len = 2.0 * (straight + arc);
	float s = mod(UV.x + VERTEX.z + (UV.y < 0.5 ? roll_left : roll_right), len);
	vec2 p;   // y, z
	vec2 out_;
	if (s < straight) {           // under the cat, front to back
		p = vec2(-r, straight * 0.5 - s);
		out_ = vec2(-1.0, 0.0);
	} else if (s < straight + arc) {
		float a = (s - straight) / r;
		out_ = vec2(-cos(a), -sin(a));
		p = vec2(0.0, -straight * 0.5) + out_ * r;
	} else if (s < 2.0 * straight + arc) {
		p = vec2(r, -straight * 0.5 + s - straight - arc);
		out_ = vec2(1.0, 0.0);
	} else {
		float a = (s - 2.0 * straight - arc) / r;
		out_ = vec2(cos(a), sin(a));
		p = vec2(0.0, straight * 0.5) + out_ * r;
	}
	vec2 on = vec2(-out_.y, out_.x);
	worn = clamp(VERTEX.y * 14.0, 0.0, 1.0);
	VERTEX = vec3(VERTEX.x, mid_y + p.x + out_.x * VERTEX.y, p.y + out_.y * VERTEX.y);
	NORMAL = normalize(vec3(NORMAL.x, out_.x * NORMAL.y + on.x * NORMAL.z, out_.y * NORMAL.y + on.y * NORMAL.z));
}

void fragment() {
	ALBEDO = mix(steel * 0.55, steel * 1.25, worn);
	METALLIC = 0.6;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
}
