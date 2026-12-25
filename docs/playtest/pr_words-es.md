Requested by Lucas

# Spanish, read from beginning to end (job C2)

State: **needs a review**, not READY. All 8916 live texts of `locale/es.po` were read once, next to the English, and 206 were repaired.

## What was wrong

- Two broken words ("Apuntal barco", "miral barco"), a birthday cake that was a bullet instead of a bale, and one text whose last sentence was missing.
- Two or three names for one thing: goal (objetivo and meta), ferry (ferri and transbordador), mine memos (comunicado, memorando, circular), the robot crew (equipo and cuadrilla), outposts, solar farms, mangroves.
- Letters that spoke to the same people in two ways (digáis and digan).
- Stiff or wrong sentences where a word had been carried over letter by letter.

## What changed

Only translated lines in `locale/es.po`. No English text, no order, no placeholder, no other language.

One name for each thing now:

| English | Spanish |
|---|---|
| goal | objetivo |
| robot crew / human crew | equipo / cuadrilla |
| Bot Fabricator | Fabricador de robots |
| Locker | Taquilla |
| robot topper / hat | adorno / sombrero |
| outpost online | puesto activo |
| claim (a request) | cobrar |
| ferry on Tidewell / ferry on Rime | ferri / transbordador (it is part of a place name there) |
| mangroves you plant | mangles |
| mine memo | aviso |
| weather balloon, weather box | globo meteorológico, caja meteorológica |
| solar farm | parque solar |
| hover | flotación |
| plough of the train | cuña |

Lumi and Juno say "tú". Letters to several people say "vosotros". Only head office says "ustedes".

## Ten examples

| English | Before | After |
|---|---|---|
| The cake is a bale with a candle. | El pastel es una **bala** con una vela. | El pastel es una **paca** con una vela. |
| Point the boat at it | **Apuntal** barco hacia allí | **Apunta el** barco hacia allí |
| A plug of ice stops the warmth. | Un tapón de hielo **para el calor**. | Un tapón de hielo **corta el paso al calor**. |
| The crew's bench. They sent it up as men aboard. I think they were joking. Half. | El banco del equipo. Lo subieron como «gente a bordo». | El banco de la cuadrilla. Lo subieron como «gente a bordo». Creo que era broma. A medias. |
| The trash blew a long way from town. | El viento **trajo** la basura muy lejos de la ciudad. | El viento **se llevó** la basura muy lejos de la ciudad. |
| Your builder is ready. Start it at the Bot Bay. | Tu robot constructor está listo. Actívalo en la Bahía de robots. | Tu Fabricador de robots está listo. Ponlo en marcha en la Bahía de robots. |
| Bales sell for +%d%% | Las pacas se venden por +%d%% | Las pacas dan un +%d%% |
| Hold forward and let the plough do the work. | Mantén adelante y deja que el arado haga el trabajo. | Mantén pulsado adelante y deja que la cuña haga el trabajo. |
| Follow the weather balloons | Sigue los globos **del tiempo** | Sigue los globos **meteorológicos** |
| Keep up to %d looks. … then press Wear look. | … pulsa Llevar aspecto. | … pulsa «Usar aspecto». (the button's real name) |

## The 20 worst lines, now repaired

1. "El pastel es una bala con una vela": the cake was a bullet.
2. "Apuntal barco hacia allí": broken word.
3. "Ha abierto un ojo y miral barco": broken word.
4. "Un tapón de hielo para el calor": read as "a plug of ice for the heat".
5. "El banco del equipo…": the joke at the end was missing.
6. "El viento trajo la basura muy lejos": the wind brought it instead of taking it away.
7. "Tu robot constructor está listo": it is the Fabricator, not a robot.
8. "La Pista de hielo" for the Ice Run: a skating rink, now "La Bajada de hielo".
9. "C A J A   D E L   T I E M P O" for the weather box: a time capsule.
10. "Casa: combustible": it is the fuel for the flight home, now "Regreso".
11. "Lagos" on a robot job: now "Limpiar lagos".
12. "Fijar meta" and "a la próxima meta": now "objetivo", as everywhere else.
13. "Llevar aspecto": a button that does not exist.
14. "Volver a contratar" in the Bot Bay: now "Reanudar producción".
15. "Las pacas se venden por +%d%%": not a sentence.
16. "JI", "JD" for the two sticks of a controller: now "LS", "RS", as printed on it.
17. "Un transbordador" for the shuttle on Tidewell: now "una lanzadera", so it is not mixed up with the lost ferry.
18. "Hasta que sea bastante grande": "fairly big" instead of "big enough".
19. "Cuando florecen suficientes flores": now "Cuando haya suficientes flores abiertas".
20. "En este equipo aún hay una partida": "equipo" is the robot crew here, now "ordenador".

## How it was tested

- A script compared every repaired text with its English: placeholders, colour marks, key names at the start, line breaks, spaces at the ends. No differences.
- `test_l10n`, `test_l10n_fmt`: not run yet.

## UNTESTED

- No native speaker has read the Spanish.
- Nothing was looked at in the drawn game, so the fit of the longer texts on buttons and cards is not seen.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
