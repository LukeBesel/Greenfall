shader_type canvas_item;
// Sam's old photograph held up before the live view: `picture` is the same view, so what it shows lies
// exactly on what is behind it. Everything is in the screen's own units (1280 x 720 and up).

uniform sampler2D picture : source_color, filter_linear;
uniform vec2 screen = vec2(1280.0, 720.0);
uniform vec4 area = vec4(310.0, 140.0, 660.0, 440.0);
uniform float border = 20.0;
uniform float foot = 60.0;
uniform float old = 1.0;    // the picture itself: 1 all of it, 0 the live view shows through
uniform float paper = 1.0;  // its white border
uniform float shade = 0.0;  // how much darker the rest is

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * screen - area.xy;
	vec2 q = p / area.zw;
	vec2 out_by = max(max(-p, p - area.zw), vec2(0.0));
	bool on_paper = p.x > -border && p.x < area.z + border && p.y > -border && p.y < area.w + foot;
	COLOR = vec4(0.05, 0.03, 0.02, shade);
	if (out_by.x + out_by.y <= 0.0) {
		vec2 e = 0.7 / area.zw;
		vec3 c = texture(picture, q).rgb * 0.4;
		c += (texture(picture, q + e).rgb + texture(picture, q - e).rgb) * 0.15;
		c += (texture(picture, q + vec2(e.x, -e.y)).rgb + texture(picture, q + vec2(-e.x, e.y)).rgb) * 0.15;
		float l = dot(c, vec3(0.34, 0.52, 0.14));
		l = smoothstep(-0.08, 1.02, l);
		vec3 brown = mix(vec3(0.13, 0.075, 0.035), vec3(0.97, 0.88, 0.71), l);
		brown += (hash(floor(p * 0.9)) - 0.5) * 0.09;
		float d = length((q - 0.5) * vec2(1.05, 1.0));
		brown *= 1.0 - 0.55 * smoothstep(0.38, 0.74, d);
		COLOR = vec4(brown, old);
	} else if (on_paper) {
		vec3 white = vec3(0.93, 0.89, 0.8) - hash(floor(p * 0.5)) * 0.025;
		vec2 far = max(max(-p - (border - 2.0), p - area.zw - vec2(border - 2.0, foot - 2.0)), vec2(0.0));
		white *= 1.0 - 0.12 * min(far.x + far.y, 1.0);
		COLOR = vec4(white, paper);
	}
}
