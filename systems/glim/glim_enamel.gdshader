shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// A ceramic colour coat over a pressed aluminium shell. The mesh supplies
// seam depth so wear follows the actual edges of every panel, including the
// service hatch on the back. Disappear below a pixel at gameplay distance.
uniform vec4 paint : source_color = vec4(0.92,0.94,0.96,1.0);
uniform vec4 lamp : source_color = vec4(0.0,0.9,1.0,1.0);
uniform float wake = 1.0;
varying vec3 panel;
varying vec2 channel;

void vertex() {
	panel = VERTEX;
	channel = COLOR.rg;
}

float hash21(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	h += dot(h, h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

void fragment() {
	vec3 n = normalize(panel);
	vec2 uv = vec2(atan(n.x, n.z),asin(clamp(n.y,-1.0,1.0)));
	vec2 grain = uv * vec2(56.0,48.0);
	float footprint = max(fwidth(grain.x),fwidth(grain.y));
	float closeup = 1.0 - smoothstep(0.33,1.07,footprint);
	float cast = hash21(floor(grain));
	float edge = 1.0 - channel.g;
	float wear = 0.0;
	if (closeup>0.001) {
		vec2 fleck = fract(grain) - vec2(0.5);
		float spot = 1.0 - smoothstep(0.16,0.53,length(fleck));
		wear = smoothstep(0.994-0.072*edge,1.0,cast) * closeup * spot;
		// A few narrow scuffs in the clear coat. Pair each with a glint.
		vec2 along = vec2(0.29*grain.x,grain.y*2.1+grain.x*0.55);
		float stripe = 1.0 - smoothstep(0.008,0.29,abs(fract(along.y)-0.5));
		wear += closeup*stripe*0.52*smoothstep(0.969,1.0,hash21(floor(along)));
	}
	float bevel = channel.r;
	vec3 steel = vec3(0.18,0.205,0.24);
	vec3 enamel = paint.rgb * (0.97 - edge*0.052);
	vec3 undercoat = mix(enamel,steel,clamp(wear,0.0,0.53));
	vec3 face = normalize(NORMAL);
	vec3 reflected = reflect(-VIEW,face);
	float fresnel = pow(1.0 - clamp(dot(face,VIEW),0.0,1.0),3.8);
	float horizon = exp(-abs(reflected.y+0.04)*12.0);
	float catchlight = smoothstep(0.77,0.94,reflected.y);
	float foot = smoothstep(0.77,1.0,-n.y) * smoothstep(0.10,0.5,-n.z);
	float projector = length(vec2(max(abs(n.x)-0.10,0.0),n.y+0.625));
	float spill = (0.36*foot + 0.22*exp(-projector*18.0)*step(0.0,-n.z));
	vec3 glint = horizon*mix(vec3(0.09,0.22,0.32),vec3(0.40,0.19,0.08),smoothstep(-0.2,0.4,reflected.x));
	glint += vec3(0.11,0.147,0.19)*catchlight;
	glint += fresnel * mix(vec3(0.44,0.20,0.08),vec3(0.17,0.19,0.28),smoothstep(-0.12,0.12,reflected.x));
	ALBEDO = mix(vec3(0.089,0.096,0.105),undercoat,smoothstep(0.2,1.0,wake)) * bevel;
	METALLIC = 0.23 + edge*0.16 + wear*0.28;
	ROUGHNESS = mix(0.86,0.262 + closeup*(cast-0.5)*0.055 + 0.12*wear,wake);
	SPECULAR = 0.48;
	CLEARCOAT = 0.65*wake;
	CLEARCOAT_ROUGHNESS = 0.28;
	EMISSION = wake * (0.06 * enamel + glint * 0.52 + lamp.rgb * spill) * bevel;
}
