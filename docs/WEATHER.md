# Weather

Every planet has two kinds of weather:

1. **Showers and snow** follow the cloud cover (`planet/sky_director.gd` "weather" in `data/globe_skies/<planet>.json`, drawn by `planet/rainfall.gd`). `rain_tint`, `rain_soft` and `rain_fall` there give a planet its own rain.
2. **The planet's own spells** (`planet/weather/planet_weather.gd`, data in `data/weather/<planet>.json`): sand on the wind, sea fog, diamond dust, warm ash, seeds in the evening light. One spell at a time comes in over about 24 s, stays a few minutes and leaves. A shower ends it, unless it has `"with_rain": true`. The spell and its time left are saved per planet (`flags.weather_<planet>`).

As the planet is cleaned the spells turn: `weight` / `weight_clean` say how often each one comes on a dirty and on a healed planet, `amount` / `amount_clean` how strong it gets. Rough weather fades out, beautiful weather comes in.

Rules: no flashes, no camera shake, nothing sudden, and the way ahead always shows (a spell can thicken the distance fog at most 2.2 times, and low sheets open round Lumi). Reduced motion slows and thins everything.

## The file

- `first_rest`, `rests` [from, to]: seconds of calm before the first spell and between spells.
- `layers`: what the air can carry. Each is one draw that moves in its shader.
  - `kind` "drift": small pieces. `count`, `box` half extents round the camera (m), `size` (m), `stretch` (seconds of path a piece is drawn out to; 0 round), `sway` / `sway_speed`, `above` (m: the middle of the box stays this high over the ground, not at the camera), `shape` (0 grain, 1 tumbling leaf), `drift` [x, up, z] m/s, `alpha`(`_clean`), `color` / `color_b` (`_clean`), `glow` + `glow_color` + `glow_day` (own light; night only unless `glow_day`), `glint` (lit from behind toward a low sun).
  - `kind` "veil": wide thin upright sheets. `count`, `box`, `card` [w, h] m, `clear_m` (none nearer than this), `ribbon` (0 soft banks, 1 low streamers), `rise` (m climbed in a life: steam), `drift`, `alpha`, `color`, `glint`.
- `spells`: `id`, `when` (any, day, night, low_sun, after_rain), `sun_height` [from, to] (optional: the sine of the sun's height decides instead of the clock; use it with low_sun on a planet whose start is far from the equator), `weight`, `amount`, `lasts` [from, to] s, `layers` {layer: share 0..1}, `air` {`fog` colour, `fog_mix`, `fog_mult`, `sun`, `ambient`; each may have a `_clean` twin}, `sky` {sky shader number: value it eases toward}, and what others read with `PlanetWeather.eased()`: `wind` (plants, wind sound), `lamps` (robot lamps).

On Tidewell the `rain_mist` spell lifts `tide_wet`: on a healed planet a rainbow stands opposite the sun while the steam lasts (planet/orbit/sky_tidewell.gdshaderinc).

Reading it from other code: `PlanetWeather.of(world)`, then `.spell` (id or ""), `.level()` (0..1, how strong it shows now), signals `spell_began(id)` and `spell_ended(id)`.

## Looking at it

`--weather=SPELL[,AMOUNT]` holds a spell, `--weather-clean=0..1` says how healed the planet is, `--no-weather`, `--weather-log`. Many pictures from one start, without the globe:

`godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/sky_preview.tscn -- --fresh --quality=1 --preview-planet=ochre --orbit-clouds=0.3 "--weather-sheet=sand_drift@0@0.5;gold_dust@1@0.74" --sheet-out=/abs/prefix`
