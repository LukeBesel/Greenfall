shader_type spatial;
// The light that runs along Blackglass Cut's face (a second skin just in front of the glass). Every facet
// answers a little differently, as cut glass does.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform float head = 0.0;    // metres along the face, from its middle
uniform float width = 5.0;
uniform float tail = 14.0;   // how far it goes on glowing behind the light
uniform float power = 0.0;
uniform vec3 tint : source_color = vec3(0.62, 0.5, 1.0);
varying flat vec3 flat_n;
varying vec3 at;

void vertex() {
	VERTEX.z += 0.1;  // not along NORMAL: this mesh's normals point into the wall
	flat_n = NORMAL;
	at = VERTEX;
}

void fragment() {
	float d = at.x - head;
	float near = exp(-d * d / (width * width));
	near += 0.45 * exp(d / tail) * step(d, 0.0);
	float facet = 0.25 + 0.75 * fract(sin(dot(round(flat_n * 200.0) * 0.005, vec3(12.98, 78.23, 37.71))) * 4375.5);
	ALBEDO = mix(tint, vec3(1.0, 0.86, 0.68), facet * 0.5) * near * facet * power;
}
