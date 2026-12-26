# Weather

**Showers and snow** follow cloud cover. `planet/sky_director.gd` reads `weather` in
`data/globe_skies/<planet>.json`. The drops in `planet/rainfall.gd` take their colour, softness and
speed from `rain_tint`, `rain_soft` and `rain_fall`. Rime's snow leaves the ground dry.

**Spells** bring sand, sea fog, diamond dust, warm ash or seeds in the evening light.
`planet/weather/planet_weather.gd` draws one at a time from `data/weather/<planet>.json`. Allow 24
seconds to reach full strength and another 24 to fade away. The first 24 count towards `lasts`. Rain
or snow above 0.3 keeps a spell out or ends it early unless it allows `"with_rain": true`. A rain
shower event counts as full rain.

Every five seconds of the ordinary weather clock and whenever a draw advances the generator, the game
updates `flags.weather_<planet>`. It keeps the spell, warning, strength, time left, storm cooldown
and random state (`roll`, stored as text). Continue can find a spell partway through a fade or a
warning. It doesn't repeat Juno's spoken warning.

## The file

- Set `first_rest` in seconds and `rests` to a range in seconds between spells. Optional `from_hexes`
  reads the save's `hexes_cleaned` (one for Verdance). A draw blocked by this limit, a race or a
  nearby world event waits 30 seconds. If no spell fits, try again in 20 seconds.
- For each `id` in `spells`, set relative `weight`, peak `amount` (0 to 1), `lasts` (a range in
  seconds) and `layers` (a share per layer). Values move towards `weight_clean` and `amount_clean` as
  the sky clears. The blend uses 80% sky clarity and 20% clear air (`1 - haze`).
- `when` accepts `any`, `day` (daylight above 0.6), `night` (below 0.25), `low_sun` (within 0.07 of
  0.25 or 0.75 on the day clock) and `after_rain` (wetness above 0.25 with precipitation below 0.2).
  A `sun_height` range takes precedence where the sun and player position are known. Use the sine of
  the sun's height for places far from the equator.
- In `air`, `fog` colour, `fog_mult`, `sun` and `ambient` accept a second value ending in `_clean`.
  Set one `fog_mix` and one RGB `ambient_tint`. The fog multiplier stays between 0.3 and 2.2 and
  contributes less extra fog when a storm already fills the distance. In `sky`, give each shader
  number its target value.
- The optional `extra` script gets a `weather` reference and runs under PlanetWeather. On Ochre,
  `planet/weather/ochre_first_rain.gd` starts rain once, after 30 clear seconds near midday with
  clarity at least 0.85 and no imminent event. The `first_rain` settings allow 90 seconds of rain and
  150 of mist. `flags.ochre_first_rain` holds the remaining time and stays at zero when done.

On Tidewell, `rain_mist` raises `tide_wet`. Look opposite a low sun for a rainbow when the sky allows
it. High sun cuts it out even while the mist lasts (`planet/orbit/sky_tidewell.gdshaderinc`).

## Layers

Each entry in `layers` gives `planet/weather/weather_layer.gd` one MultiMesh. Set `count`, `box`
(half extents in metres), `drift` ([x, up, z] in m/s), `alpha`, `color` and `glint` for backlighting.
Both kinds accept `alpha_clean`, `color_clean` and `low_sun` (light and alpha at low sun). Reduced
motion scales drift to 40% and alpha to 60% without changing the count.

- For `kind` **drift**, give small pieces a `size` in metres, `stretch` in seconds of travel (zero
  for round pieces), `sway`, `sway_speed` and `shape`. Use `above` to centre the box at a height
  above ground. Options include `color_b`, `color_b_clean`, `glow`, `glow_color` and the share of
  glow left in daylight, `glow_day`.
- For `kind` **veil**, `card` gives width and height in metres. `clear_m` opens a space round Lumi.
  Set `ribbon` from 0 for soft banks to 1 for low streamers. `rise` is the distance steam climbs in
  one lifetime.
- A custom `shader` takes the uniforms of its kind. Verdance uses `weather_verdance_piece.gdshader`
  for seeds, petals and scraps. Its `weather_verdance_mist.gdshader` uses eight flat sheets so walls
  don't cut through upright cards. The top sheet takes its height from the y component of `box` and
  ignores `card`.

## A storm

Only Ochre's `sand_drift` has a `storm` block. The “Strong winds” sign appears for a 14-second
warning and the first 12 seconds of the storm. The warning waits for focus and a clear view. Screens,
a hidden HUD and races hide the sign. After Juno's repair he has five warning lines in rotation.

- `player/patch.gd` calls `WindStorm.push` in `planet/weather/wind_storm.gd` as Lumi walks. The
  headwind takes `push` (0.26) of walking speed times the spell level and gust (0.75 to 1.25). A
  tailwind gives 60% of that push and a crosswind 35%. While scooping he feels only the headwind.
  Standing still, riding, perching, disabled input and films are exempt.
- `dust` (0.5) scales the dust in the whole sky by the spell level and the share of dirty air. After
  the storm, `calm` keeps another out for 240 to 420 seconds.
- While `Races.running` is true, including during a yard game, a natural storm cannot start or push
  Lumi. An active one dies down. Sandstorm Run borrows `race_storm` for its look. It has zero draw
  weight and no warning or push.
- `--wind-walk` measures the walk in still air and in a storm (`tools/wind_walk.gd`).

## Who takes notice

`planet/weather/weather_reactions.gd` checks about five times a second. Plants and cloth follow
`wind` with a little extra for rain and snow (combined target 0.5 to 1.6). Register a material with
`FloraKit.sways(material, parameter_name, normal_value)`. Robot headlights follow `lamps` (1 to 1.6).
Both return to normal on leaving the planet.

Lumi lowers his lids in sand or ash. At rest he can shake off what a spell `leaves` (sand, snow, ash
or wet) at most once in 90 seconds. Rain can prompt a flick of his fin. He has the first 90 seconds
of a `lovely` spell to look up once. A nearby robot can nod in sand, snow or ash without slowing
work. Reduced motion suppresses new shakes, looks and nods and caps the sway target at normal.

## Reading or borrowing a spell

Call `PlanetWeather.of(world)` and check for null. Read `.spell` (id or empty), `.level()` (visible
strength, 0 to 1), `.says(key)` (raw value) or `.eased(key, rest)`. Listen for `storm_coming(id)`,
`spell_began(id)` and `spell_ended(id)`. For a race, `lend(id)` brings a spell in over seven seconds.
`lend("")` sends it away over ten. The loan isn't saved. The previous spell can resume unless a storm
or its warning was set aside.

## Looking at it

`--weather=SPELL[,AMOUNT]` holds a spell at a point in its fade, still subject to the spell's peak
amount. Use `--weather=-` to hold clear air, `--weather-clean=0..1` to set the blend, `--no-weather`
to skip PlanetWeather or `--weather-log` to log changes. For several pictures from one start use
`SPELL@CLEAN@TIME` in the sky preview.

`godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/sky_preview.tscn -- --fresh --quality=1 --preview-planet=ochre --orbit-clouds=0.3 "--weather-sheet=sand_drift@0@0.5;gold_dust@1@0.74" --sheet-out=/abs/prefix`
