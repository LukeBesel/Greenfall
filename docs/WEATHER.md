# Weather

Every planet has two kinds of weather:

1. **Showers and snow** follow the cloud cover (`planet/sky_director.gd` "weather" in `data/globe_skies/<planet>.json`, drawn by `planet/rainfall.gd`). `rain_tint`, `rain_soft` and `rain_fall` there give a planet its own rain.
2. **The planet's own spells** (`planet/weather/planet_weather.gd`, data in `data/weather/<planet>.json`): sand on the wind, sea fog, diamond dust, warm ash, seeds in the evening light. One spell at a time comes in over about 24 s, stays a few minutes and leaves. A shower ends it, unless it has `"with_rain": true`. The spell and its time left are saved per planet (`flags.weather_<planet>`).

As the planet is cleaned the spells turn: `weight` / `weight_clean` say how often each one comes on a dirty and on a healed planet, `amount` / `amount_clean` how strong it gets. Rough weather fades out, beautiful weather comes in.

Rules: no flashes, no camera shake, nothing sudden, and the way ahead always shows (a spell can thicken the distance fog at most 2.2 times, and low sheets open round Lumi). Reduced motion slows and thins everything.

## The file

- `first_rest`, `rests` [from, to]: seconds of calm before the first spell and between spells.
- `from_hexes` (optional): no spell comes before the save has cleaned this many hexes (Verdance: the guided start).
- `layers`: what the air can carry. Each is one draw that moves in its shader.
  - `kind` "drift": small pieces. `count`, `box` half extents round the camera (m), `size` (m), `stretch` (seconds of path a piece is drawn out to; 0 round), `sway` / `sway_speed`, `above` (m: the middle of the box stays this high over the ground, not at the camera), `shape` (0 grain, 1 tumbling leaf), `drift` [x, up, z] m/s, `alpha`(`_clean`), `color` / `color_b` (`_clean`), `glow` + `glow_color` + `glow_day` (own light; night only unless `glow_day`), `glint` (lit from behind toward a low sun).
  - `kind` "veil": wide thin upright sheets. `count`, `box`, `card` [w, h] m, `clear_m` (none nearer than this), `ribbon` (0 soft banks, 1 low streamers), `rise` (m climbed in a life: steam), `drift`, `alpha`, `color`, `glint`, `low_sun` [light, alpha] (either kind: what is left of both when the sun is low, for pale sheets over dark ground).
  - `shader` (optional): a planet's own shader for the layer, with the uniforms of its kind. `weather_verdance_mist.gdshader` (kind "veil", count 8): flat stacked sheets for streets, where upright cards are cut by the walls. `box` y is the top sheet's height, `card` is not used.
- `extra`: a node script for a moment with its own rules; it gets `weather` and is added under PlanetWeather. Ochre's one rain is one (`planet/weather/ochre_first_rain.gd`, its numbers in `first_rain`): once per save, `flags.ochre_first_rain` holds the time left, 0 when it is over.
- `spells`: `id`, `when` (any, day, night, low_sun, after_rain), `sun_height` [from, to] (optional: the sine of the sun's height decides instead of the clock; use it with low_sun on a planet whose start is far from the equator), `weight`, `amount`, `lasts` [from, to] s, `layers` {layer: share 0..1}, `air` {`fog` colour, `fog_mix`, `fog_mult`, `sun`, `ambient`; each may have a `_clean` twin; `ambient_tint` [r, g, b] colours the fill light}, `sky` {sky shader number: value it eases toward}, and what others read with `PlanetWeather.eased()`: `wind` (0.7 to 1.5; plants, cloth, wind sound) and `lamps` (1 to 1.6; robot lamps). Two more, both optional: `leaves` ("sand", "snow", "ash" or "wet": what sticks to Lumi) and `"lovely": true` (worth a look up when it begins).

On Tidewell the `rain_mist` spell lifts `tide_wet`: on a healed planet a rainbow stands opposite the sun while the steam lasts (planet/orbit/sky_tidewell.gdshaderinc).

## A storm

A spell with a `storm` block is a storm (`planet/weather/wind_storm.gd`; only Ochre's `sand_drift` has one). It is announced `PlanetWeather.WARN_S` before it starts: the sign "Strong winds" (`storm_sign.gd`) and, once Juno works, one of his five lines. While it blows it pushes Lumi, on foot and only while he walks: slower against it, a little faster with it, a little sideways across it. No push on the sled, on top of something, in a film or a menu. While he scoops it only holds him back.

- `push`: the share of his walking speed a full storm takes from him head on. `dust`: how much dust it raises in the whole sky on dirty land. `calm` [from, to]: seconds without another storm afterwards.
- No storm starts while a race runs, and one that blows dies down.
- `--wind-walk` measures the walk in still air and in a storm (`tools/wind_walk.gd`).

## Who takes notice

`planet/weather/weather_reactions.gd`, a child of PlanetWeather, works five times a second and puts everything back when the planet is left:

- **Plants and cloth** follow `wind`; rain and snow add a little. A new swaying material joins with one line where it is made: `FloraKit.sways(material, "its sway number", its normal value)`.
- **Robot headlights** follow `lamps`. Far robots have no headlights drawn, so they don't change.
- **Lumi**, only while he stands idle: lids a little lower in sand and ash; at most once in 90 s he shakes off what the spell `leaves` (rain: a flick of the fin); one look up when a `lovely` spell begins.
- **One near robot** nods now and then in sand, snow or ash. Work goes on at the same pace.
- Reduced motion: no shake, look or nod, and never more wind than normal. Juno is left alone: his squint is tied to his lamp.

Reading it from other code: `PlanetWeather.of(world)`, then `.spell` (id or ""), `.level()` (0..1, how strong it shows now), `.says(key)` (anything else in the spell's block), signals `spell_began(id)` and `spell_ended(id)`. `lend(id)` brings a spell for a while, `lend("")` sends it away again (races).

## Looking at it

`--weather=SPELL[,AMOUNT]` holds a spell, `--weather-clean=0..1` says how healed the planet is, `--no-weather`, `--weather-log`. Many pictures from one start, without the globe:

`godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/sky_preview.tscn -- --fresh --quality=1 --preview-planet=ochre --orbit-clouds=0.3 "--weather-sheet=sand_drift@0@0.5;gold_dust@1@0.74" --sheet-out=/abs/prefix`
