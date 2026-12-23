shader_type sky;
// [orbit] Sky for a round planet. Everything is in world space (no sky_rotation): the zenith is the
// local up under the camera, the two suns are fixed in space, so the sky always matches the lit
// side. Day: Rayleigh-ish blue to a warm dusty horizon; sunrise/sunset glow toward the suns;
// below the horizon a haze (the planet curves away) instead of black; night: deep blue with stars
// that turn with the suns, never pitch black (shared vision: nights stay readable).
// [orbE] Driven by SkyDirector's sphere mode (planet/sky_director.gd): haze (dust that lifts as the
// planet is cleaned), a cloud deck anchored to the planet (3D noise on a shell above the ground,
// so clouds stay put as you walk and drift with the wind), a full moon opposite the suns, the
// binary companion's size and colour from the solar system data, storms and Long Nights.

uniform vec3 up_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 eye_pos = vec3(0.0, 1840.0, 0.0);  // camera, planet frame (centre = origin)
uniform float planet_r = 1840.0;
uniform vec3 sun1_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun2_dir = vec3(0.3, 0.9, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float day = 1.0;          // 0 night .. 1 full day (at the camera)
uniform float sun2_strength = 0.6;
uniform float sun2_size = 0.55;   // companion disc, relative to the primary
uniform mat3 world_to_stars = mat3(1.0);
uniform float star_phi = 0.0;     // planet rotation phase: stars turn with the suns
uniform float space = 0.0;        // 1 = seen from orbit: black space, stars and suns only
uniform float haze = 1.0;         // 1 dusty (Act 1) .. 0 clear
// [sky] How far the whole planet has come back, 0 (just landed) .. 1 (most of it clean). Haze lifts
// early (the dust over the start town); clarity keeps going all game: a deeper blue, whiter clouds,
// more stars. SkyDirector.clarity_of(cleaned share).
uniform float clarity = 0.0;
uniform float morning = 0.0;      // [sky] 1 before noon: dawn takes a fresher, pinker palette than dusk
uniform float harbour_sky = 0.0; // warm maritime light and stratified cloud banks
uniform float cloud_scale = 1.0;  // finer cloud banks above the port
uniform float clouds = 0.35;      // cloud cover 0..1
uniform bool still_night = false;
uniform float cloud_t = 0.0;      // seconds, wrapped every 10,752 s (twinkle, aurora, meteors)
uniform vec3 cloud_wind = vec3(0.0);  // [O060] unwrapped wind offset (cloud_t * (3, 0.35, 1.4))
uniform float storm = 0.0;        // dust storm 0..1
uniform float rain = 0.0;         // a shower 0..1 (planet/rainfall.gd): the deck closes and greys
uniform float night_lift = 1.0;   // brighter early nights (SkyDirector.night_lift)
uniform float night_dark = 0.0;   // Long Nights
uniform vec3 fog_col : source_color = vec3(0.9, 0.82, 0.7);  // [v5look] the depth fog's colour (SkyDirector)
uniform float film_sun_soft = 0.0;  // [opening-sky] opening film only (SkyDirector): the suns through its dust are soft glows, no discs. 0 in play
// Bit 2: Low leaves the finest wisps out of the clouds (systems/low_saves.gd, "sky").
global uniform int low_saves;
uniform vec3 zenith_day : source_color = vec3(0.17, 0.37, 0.76);
uniform vec3 zenith_clear : source_color = vec3(0.12, 0.38, 0.9);
uniform vec3 horizon_day : source_color = vec3(0.88, 0.79, 0.66);
uniform vec3 horizon_clear : source_color = vec3(0.46, 0.66, 0.95);
uniform vec3 haze_day : source_color = vec3(0.55, 0.52, 0.48);
uniform vec3 zenith_night : source_color = vec3(0.03, 0.05, 0.11);
uniform vec3 horizon_night : source_color = vec3(0.11, 0.15, 0.27);
// [art1] What the ground throws back up (the lower half of the radiance map, see sky()).
uniform vec3 ground_bounce : source_color = vec3(0.5, 0.42, 0.34);
uniform vec3 dusk : source_color = vec3(1.0, 0.52, 0.26);
uniform vec3 dust : source_color = vec3(0.78, 0.6, 0.4);
uniform vec3 sun1_color : source_color = vec3(1.0, 0.94, 0.82);
uniform vec3 sun2_color : source_color = vec3(1.0, 0.7, 0.48);
uniform vec3 moon_color : source_color = vec3(0.86, 0.9, 1.0);

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

vec3 star_dir(vec3 world_dir) {
	vec3 d = world_to_stars * world_dir;
	float cp = cos(-star_phi);
	float sp = sin(-star_phi);
	return vec3(cp * d.x + sp * d.z, d.y, -sp * d.x + cp * d.z);
}

#include "res://planet/orbit/sky_night.gdshaderinc"
#include "res://planet/orbit/sky_clouds.gdshaderinc"
#include "res://planet/orbit/sky_planets.gdshaderinc"

// [sky] The sky of a low sun, for a sun elevation s (sine) from about 0.3 down to -0.25 (the end
// of twilight). Toward the sun the warm colours climb high: a red-orange rim, gold, peach, a
// dusty rose, then the deepening blue. Away from the sun, once it is down: the planet's shadow,
// a dark blue band on the horizon that rises as the sun sinks, under a pink belt.
vec3 low_sky(float h, float side, float s) {
	float rise = 1.0 - smoothstep(-0.04, 0.08, s);  // 0 golden hour .. 1 sun down
	float reach = mix(0.08, mix(0.32, 0.22, rise), side * side);  // how high the warm colours climb
	float t = h / reach;
	vec3 warm = mix(vec3(1.0, 0.34, 0.1), vec3(1.0, 0.56, 0.24), smoothstep(0.0, 0.22, t));
	warm = mix(warm, vec3(1.0, 0.72, 0.5), smoothstep(0.18, 0.55, t));
	warm = mix(warm, vec3(0.74, 0.6, 0.7), smoothstep(0.5, 1.0, t));
	// Dawn: less red, more rose and pale gold, a cooler lilac above (dusk's air is warmer and dustier).
	vec3 dawn = mix(vec3(1.0, 0.48, 0.3), vec3(1.0, 0.7, 0.44), smoothstep(0.0, 0.25, t));
	dawn = mix(dawn, vec3(0.97, 0.78, 0.72), smoothstep(0.2, 0.55, t));
	dawn = mix(dawn, vec3(0.68, 0.66, 0.82), smoothstep(0.5, 1.0, t));
	warm = mix(warm, dawn, morning * 0.8);
	// A clean planet: the reds stay red and the blue stays blue (dust muddies both toward brown).
	warm = mix(warm, warm * vec3(0.92, 0.86, 0.8) + vec3(0.04), haze * 0.5);
	vec3 zen_low = mix(vec3(0.17, 0.25, 0.5), vec3(0.12, 0.21, 0.5), clarity);
	vec3 c = mix(warm, zen_low, smoothstep(0.75, 2.2, t));
	// Away from the sun.
	float shadow_h = clamp(-s * 0.55, 0.0, 0.09);
	// (The belt shows once the sun is down and fades as the shadow climbs past it.)
	float belt_on = 1.0 - smoothstep(-0.02, 0.14, s);
	vec3 belt = mix(vec3(0.84, 0.65, 0.7), vec3(0.34, 0.34, 0.54), smoothstep(0.06, 0.18, -s));
	vec3 anti_c = mix(vec3(0.5, 0.6, 0.8), belt, belt_on);  // pale before sunset, pink after, violet late
	// [light] With the sun low but still up, the horizon away from it is warm too (a peach band,
	// thinning within about ten degrees): on a clean planet there is no dust left to carry the warm
	// colour, and the whole sky away from the sun stayed a plain midday blue at the best hour.
	anti_c = mix(anti_c, vec3(1.0, 0.78, 0.6), (1.0 - belt_on) * exp(-h * 5.0) * 0.9);
	anti_c = mix(anti_c, zen_low, smoothstep(shadow_h + 0.05, shadow_h + 0.3, h));
	anti_c = mix(vec3(0.19, 0.25, 0.43), anti_c, smoothstep(shadow_h - 0.012, shadow_h + 0.02, h) * belt_on + (1.0 - belt_on));
	return mix(anti_c, c, smoothstep(0.08, 0.75, side));
}


// [sky] A sun's disc: limb-darkened, sharp-edged (a few pixels of soft edge), radius r radians;
// a is the angle off its centre.
float sun_disc(float a, float r) {
	float x = clamp(a / r, 0.0, 1.0);
	float mu = sqrt(1.0 - x * x);
	return (1.0 - smoothstep(0.9, 1.06, a / r)) * (1.0 - 0.55 * (1.0 - mu));
}


uniform vec3 solar_wind = vec3(0.0);

// Local magnetic curtains. Sample direction rather than azimuth to avoid a
// vertical seam. A thin oxygen-green fringe bleeds into taller violet rays.
vec3 high_air(vec3 d, float elev) {
	float t = still_night ? 0.0 : cloud_t;
	vec3 flat_dir = normalize(d-up_dir*elev+vec3(0.0001));
	vec3 out_light = vec3(0.0);
	if (solar_wind.x > 0.005) {
		vec3 p = flat_dir*2.6 + vec3(cos(solar_wind.z),sin(solar_wind.z),0.12*sin(t*0.09));
		float fold = vnoise(p) + 0.28*vnoise(p*3.3 + 0.18*sin(0.15*t));
		float height = elev - (0.04+0.42*fold);
		float streak = vnoise(p*32.0+fold*12.0+0.25*sin(0.27*t));
		float body = smoothstep(-0.04,0.024,height)*exp(-max(height,0.0)*6.8);
		vec3 low = mix(vec3(0.03,1.0,0.66),vec3(1.0,0.28,0.18),solar_wind.y);
		vec3 high = mix(vec3(0.32,0.34,1.0),vec3(0.97,0.12,0.63),solar_wind.y);
		out_light += mix(low,high,smoothstep(0.0,0.22,height))*solar_wind.x
			*body*(0.38+0.85*streak)*smoothstep(0.12,0.84,fold);
	}
	// A short, tapering trail crosses a different bearing on each pass.
	float sweep = t/21.0;
	float age = fract(sweep)*21.0-7.0;
	if (!still_night && age > 0.0 && age < 1.1) {
		float bearing = floor(sweep)*2.39996 + solar_wind.z;
		vec3 east = normalize(cross(up_dir,abs(up_dir.y)<0.96?vec3(0,1,0):vec3(1,0,0)));
		vec3 radial = east*cos(bearing)+cross(up_dir,east)*sin(bearing);
		vec3 travel = normalize(cross(up_dir,radial)-up_dir*0.45);
		vec3 start = normalize(radial+up_dir*0.68);
		vec3 axis = normalize(cross(start,travel));
		float behind = age*0.52-0.2-atan(dot(d,cross(axis,start)),dot(d,start));
		float side = abs(dot(d,axis));
		float tail = smoothstep(-0.005,0.0,behind)*exp(-max(0.0,behind)*22.0);
		out_light += vec3(0.74,0.9,1.0)*tail*(exp(-side*720.0)*4.0+0.25*exp(-side*160.0))
			*smoothstep(0.0,0.12,age)*(1.0-smoothstep(0.63,1.1,age));
	}
	return out_light;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float e = dot(d, up_dir);  // elevation of the view ray
	float h = clamp(e, 0.0, 1.0);
	// Vivid even in Act 1 (owner): the dust only warms the low sky, the zenith stays blue.
	// [sky] Clarity (the whole planet cleaned) deepens it further, all game long.
	vec3 zen = mix(zenith_clear, vec3(0.09, 0.27, 0.7), clarity);
	zen = mix(vec3(dot(zen, vec3(0.3, 0.5, 0.2))), zen, 0.8);  // deep, not electric (the grade adds saturation on top)
	zen = mix(zen, zenith_day, haze * 0.4);
	zen = mix(zen, vec3(dot(zen, vec3(0.3, 0.5, 0.2))) + vec3(0.0, 0.02, 0.08), haze * 0.3);  // [light] dusty air: a greyer blue overhead
	// [light] The art direction's ruling: the noon zenith rendered at 31,114,204 (saturation 0.85); it
	// wants about #5880ba. The grade adds saturation on top, so the dome goes in much greyer than that.
	zen = mix(zen, vec3(0.3, 0.4, 0.62), 0.45);
	// [v5look] The dust is a warm golden haze over the lower sky (flat Verdance's look); it
	// thins out as the planet is cleaned. [sky] Clean air: a pale, nearly white blue on the horizon.
	vec3 hor = mix(mix(horizon_clear, vec3(0.66, 0.79, 0.95), clarity * 0.85), horizon_day, haze * 0.7);
	// [art1] The dome goes blue quickly above the dust (it was beige to 40 degrees up); the dust
	// is a band low on the horizon, where it also is the brightest part of the sky.
	vec3 day_col = mix(hor, zen, 1.0 - exp(-h * mix(mix(6.5, 4.2, clarity), 3.0, haze)));  // [light] the tan haze stands higher in dusty air (4.2)
	day_col = mix(day_col, horizon_day, haze * 0.4 * (1.0 - smoothstep(0.0, 0.2, h)));
	float lift = 1.0 + 0.7 * night_lift - 0.5 * night_dark;
	vec3 night_col = mix(horizon_night, zenith_night, pow(h, 0.7)) * lift;
	float s1e = dot(sun1_dir, up_dir);
	float s2e = dot(sun2_dir, up_dir);
	// [sky] Where the view looks round the horizon: 1 toward the sun, 0 away from it.
	vec3 dh = d - up_dir * e;
	vec3 sh = sun1_dir - up_dir * s1e;
	float side = dot(dh, sh) / max(length(dh) * length(sh), 1e-4) * 0.5 + 0.5;
	// [sky] Golden hour, sunset and twilight. The low sky takes over as the sun nears the horizon
	// (by s = 0.3, about 17 degrees up); after sunset the dome dims slowly, the side of the sun
	// keeping its glow longest, until the night is there at about 14 degrees down.
	float g = 1.0 - smoothstep(0.0, 0.5, s1e);  // (0.4: the golden hour came late and short)
	g *= sqrt(g);
	vec3 lit = mix(day_col, low_sky(h, side, s1e), g);
	float tw = smoothstep(-0.25, 0.01, max(s1e, s2e - 0.04));
	float keep = mix(tw * tw * tw, tw, side * side * mix(0.55, 1.0, 1.0 - h));
	lit *= mix(0.3, 1.0, smoothstep(-0.2, 0.02, s1e));
	vec3 col = mix(night_col, lit, max(keep, day * (1.0 - g * 0.5)));
	// The horizon takes the depth fog's colour, so distant land melts into the sky. [sky] A
	// narrower band in clean air, and not over the glow of a low sun.
	float fogband = 1.0 - smoothstep(0.0, mix(0.1, 0.05, clarity), h);
	// (Away from a sun that is down the planet's shadow lies on the horizon: no lighter band under it.)
	float shade_side = g * (1.0 - side) * (1.0 - smoothstep(-0.02, 0.06, s1e));
	col = mix(col, fog_col, (0.55 + 0.35 * haze) * fogband * (1.0 - space) * (1.0 - 0.75 * g * side * side) * (1.0 - 0.7 * shade_side));
	// Moonlit night: a faint cool glow around the moon.
	float cm = dot(d, moon_dir);
	float vism = smoothstep(-0.03, 0.03, dot(moon_dir, up_dir));
	col += moon_color * (pow(max(cm, 0.0), 24.0) * 0.08 + pow(max(cm, 0.0), 500.0) * 0.35) * (1.0 - day) * vism;
	// A shower: grey behind the deck's gaps, not blue.
	col = mix(col, vec3(0.56, 0.6, 0.66) * mix(0.25, 1.0, day), rain * 0.65);
	// Dust storm: the whole dome goes ochre.
	col = mix(col, dust * mix(0.25, 1.0, day), storm * 0.75);
	// Sun disks and halos (only above the local horizon).
	float c1 = dot(d, sun1_dir);
	float c2 = dot(d, sun2_dir);
	float vis1 = smoothstep(-0.02, 0.02, s1e);
	float vis2 = smoothstep(-0.02, 0.02, s2e);
	float clear_sky = 1.0 - storm * 0.8;
	// [v5look] The discs stay out of the radiance map: the ambient light is the sky's, the suns
	// are real lights already (with the discs in, sunlit pale ground was lit twice and blew out).
	float disc_on = AT_CUBEMAP_PASS ? 0.0 : 1.0;
	float hard = 1.0 - film_sun_soft;
	// [sky] The suns: a crisp limb-darkened disc (1 degree; it was a 4-degree blob under a wide
	// glare), a tight bloom, then the aureole, the bright scatter round a sun that is wide in
	// dusty air and tight in clean air. Low suns redden and dim through the long air path.
	float a1 = 2.0 * asin(clamp(length(d - sun1_dir) * 0.5, 0.0, 1.0));
	float a2 = 2.0 * asin(clamp(length(d - sun2_dir) * 0.5, 0.0, 1.0));
	// A little atmospheric enlargement over the port. Keep a small clear disc
	// and let the light scatter in the vapour around it.
	float coast = harbour_sky * (1.0 - space) * (1.0 - rain) * (1.0 - storm);
	float low_day = coast * vis1 * (1.0 - smoothstep(0.12, 0.42, s1e));
	float r1 = 0.02 + 0.003 * low_day;
	float r2s = r1 * sun2_size;
	float path1 = smoothstep(-0.02, 0.3, s1e);
	vec3 ext1 = mix(vec3(1.0, 0.42, 0.16), vec3(1.0), path1 * (1.0 - 0.25 * haze));
	// (The display clips a little above the bright low sky: a strong aureole turns into one flat
	// white blob round the sun, so it stays faint and the disc does the work.)
	float aw = mix(0.05, 0.14, haze) * mix(1.0, 0.6, clarity);
	float aur1 = exp(-a1 / aw) * mix(0.07, 0.22, haze) * mix(1.0, 0.6, clarity) + pow(max(c1, 0.0), 5.0) * 0.04 * (0.4 + haze);
	float bloom1 = exp(-max(a1 - r1, 0.0) / (r1 * 0.4)) * 0.6;
	// [sky] The golden hour's glow (Lucas's target: a warm sun breaking through the clouds): a
	// low sun lights a broad warm patch of sky round itself, gold near, amber further out. It is
	// part of the sky, so the clouds in front of it take it too (cloud_deck runs after this).
	// At sea level the pink edge of the haze falls away rapidly into
	// cooler sky. Preserve the fog colour immediately above the skyline.
	float band = smoothstep(0.0, 0.07, h) * (1.0 - smoothstep(0.35, 0.64, h));
	vec3 coast_colour = mix(vec3(1.0, 0.52, 0.27), vec3(1.0, 0.63, 0.49), smoothstep(0.055, 0.15, h));
	coast_colour = mix(coast_colour, vec3(0.39, 0.43, 0.73), smoothstep(0.09, 0.31, h));
	coast_colour = mix(coast_colour, vec3(0.22, 0.33, 0.62), smoothstep(0.27, 0.50, h));
	float glow_edge = exp(-a1 * 7.0);
	col = mix(col, coast_colour, low_day * band * (0.54 + 0.18 * side) * (1.0 - 0.66 * glow_edge));
	float gold = (1.0 - smoothstep(0.04, 0.42, s1e)) * vis1 * clear_sky * (1.0 - rain * 0.7);
	col += (vec3(1.0, 0.62, 0.28) * exp(-a1 / 0.34) * 0.4 + vec3(1.0, 0.78, 0.5) * exp(-a1 / 0.09) * 0.34) * gold * mix(1.0, 0.75, clarity);
	col += sun1_color * ext1 * ((sun_disc(a1, r1) * mix(5.0, 16.0, path1) + bloom1) * disc_on * hard + aur1 * mix(1.0, 0.6, float(AT_CUBEMAP_PASS))) * vis1 * clear_sky;
	// Amber limb scatter. Exclude the environment map so polished machines
	// reflect the sky without a second bright spot in the same direction.
	col += vec3(1.0, 0.35, 0.085) * (0.27 * glow_edge + 0.44 * exp(-a1 * 27.0)) * low_day * hard * disc_on;
	float path2 = smoothstep(-0.02, 0.3, s2e);
	vec3 ext2 = mix(vec3(1.0, 0.5, 0.25), vec3(1.0), path2);
	float aur2 = exp(-a2 / (aw * 0.6)) * mix(0.04, 0.12, haze) * mix(1.0, 0.6, clarity);
	float bloom2 = exp(-max(a2 - r2s, 0.0) / (r2s * 0.35)) * 0.35;
	col += sun2_color * ext2 * ((sun_disc(a2, r2s) * mix(4.0, 10.0, path2) + bloom2) * sun2_strength * disc_on * hard + aur2 * sun2_strength) * vis2 * clear_sky;
	// [opening-sky] Golden hour through the film's dust: the primary diffused into a warm glow.
	float g1 = max(c1, 0.0);
	col += (mix(sun1_color, dusk, 0.15) * pow(g1, 1000.0) * 0.85 + mix(sun1_color, dusk, 0.45) * (pow(g1, 120.0) * 0.38 + pow(g1, 14.0) * 0.2)) * vis1 * disc_on * film_sun_soft;
	// The moon: a pale disc with soft maria, bright at night, a ghost by day.
	float md = smoothstep(0.99972, 0.99978, cm);
	col = moon_disc(col, d, cm, md, vism, clear_sky);  // [sky] planet/orbit/sky_night.gdshaderinc
	// [sky] Each planet's own sky features (planet/orbit/sky_planets.gdshaderinc): a gas giant, aurora,
	// an ice halo, the glow of a smog city. `occl` hides the stars behind a giant.
	float occl = 0.0;
	col = planet_extras(col, d, e, c1, s1e, occl, AT_CUBEMAP_PASS);
	col = night_stars(col, d, e, clear_sky * (1.0 - occl), AT_CUBEMAP_PASS);
	if (!AT_CUBEMAP_PASS && day < 0.26 && e > 0.025 && e < 0.99 && space < 0.5) {
		col += high_air(d,e)*smoothstep(0.025,0.18,e)*(1.0-smoothstep(0.78,0.99,e))
			*(1.0-smoothstep(0.0,0.26,day))*(1.0-occl)*(1.0-md)*(1.0-storm)
			*(1.0-rain)*(0.48+0.52*night_seeing());
	}
	col = cloud_deck(col, d, e, c1, cm, vism, vis1, lift, (low_saves & 2) == 0 ? 0 : (AT_CUBEMAP_PASS ? 2 : 1));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// The harbour palette and cloud rims are painted for the display.
	// Restore contrast under linear lighting. Preserve the fog seam,
	// overhead blues and the radiance used for reflections and bounce.
	if (!AT_CUBEMAP_PASS && low_day > 0.0) {
		float harbour = low_day * smoothstep(0.0, 0.063, h) * (1.0 - smoothstep(0.49, 0.89, h));
		float slant = side * side * side * (1.0 - smoothstep(0.12, 0.49, h));
		float warmth = (0.32 + 0.68 * slant) * (1.0 - 0.32 * morning);
		vec3 bank = col * vec3(1.0 + 0.05 * slant, 1.0 - 0.27 * warmth, 1.0 - 0.47 * warmth);
		float rim = smoothstep(0.90, 1.25, max(col.r, max(col.g, col.b)));
		vec3 lit_bank = mix(pow(max(bank, vec3(0.0)), vec3(1.46)), bank, rim);
		col = mix(col, lit_bank * vec3(0.96, 0.78, 0.84), harbour);
	}
#endif
	// Below the horizon: the planet curves away; show haze, never black.
	vec3 below = mix(horizon_night * 1.2 * lift, mix(horizon_clear * 0.75, haze_day, haze), day);
	below = mix(below, dust * mix(0.3, 0.8, day), storm * 0.7);
	below = mix(below, fog_col, 0.8);  // [v5look]
	if (AT_CUBEMAP_PASS) {
		// [art1] The ambient light's lower half is the ground's bounce, not pale haze: what the suns
		// and the sky put on the ground, times the ground's colour. Shade is filled from above by the
		// blue sky and from below by warm bounce, so it keeps a direction and a colour.
		float sun_h = max(dot(sun1_dir, up_dir), 0.0);
		vec3 lit = sun1_color * sun_h * 0.85 * (1.0 - 0.55 * storm) + mix(zenith_night * lift, zen * 0.35, day);
		lit += moon_color * max(dot(moon_dir, up_dir), 0.0) * 0.05 * (1.0 - day);
		below = mix(ground_bounce * lit, below, 0.15);
	}
	col = mix(below, col, smoothstep(-0.06, 0.01, e));
	if (space > 0.5) {
		vec3 cell = floor(star_dir(d) * 260.0);
		col = vec3(0.004, 0.006, 0.014) + vec3(0.85, 0.9, 1.0) * step(0.9975, hash3(cell)) * (0.5 + hash3(cell + 7.0))
			+ sun1_color * sun_disc(a1, r1) * 16.0 + sun2_color * sun_disc(a2, r2s) * 10.0 * sun2_strength
			+ moon_color * md * 1.2;
	}
	COLOR = col;
}
